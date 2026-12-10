extends "res://scripts/ui/v2_sheet.gd"
## V2 "Explore" tab: the map of the valley and the frontier beyond it, and expeditions.
## Tap a section on the map. Frontier land next to anything known can be scouted: a party walks
## there, reveals the land around it, fights the nest if there is one (with a prediction first),
## picks up the find, and opens trade with a village living there. Scouted land with something to
## gather can be claimed as a holding (coins) and sends goods home every dawn. A valley nest you
## have found can be cleared the same way. Every change goes through {cmd:"expedition"|"frontier"}.
const Frontier = preload("res://scripts/sim/sim_frontier.gd")
const Valley = preload("res://scripts/core/valley.gd")
const TYPE_COLOURS := {"forest": Color("#3f6b3a"), "scrap": Color("#7a6a58"), "farm": Color("#a08a3c"), "hills": Color("#8a7f70"), "meadow": Color("#7fa05a"), "ruins": Color("#6b5b6b"), "open": Color("#9a9a72")}
var summary: Label
var map: MapView
var card: Label
var squad_label: Label
var preview_label: Label
var send_button: Button
var claim_button: Button
var parties_label: Label
var reports_label: Label
var selected := Vector2i(1, -2)
var squad := 2
var _preview_key := ""

## The map: one square per section. The valley is in the middle; frontier land you have not seen
## is dark, land you can scout next is outlined.
class MapView extends Control:
	signal picked(section: Vector2i)
	var cells: Dictionary = {}
	var low := Vector2i(-4, -4)
	var span := 12
	var selected := Vector2i.ZERO
	func _cell_size() -> float:
		return size.x / float(span)
	func _draw() -> void:
		var c := _cell_size()
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0d1511"))
		for s in cells:
			var d: Dictionary = cells[s]
			var r := Rect2(Vector2(s - low) * c + Vector2(1, 1), Vector2(c - 2, c - 2))
			draw_rect(r, d["colour"])
			if d.get("outline", false):
				draw_rect(r, Color("#e8c681", 0.6), false, 1.5)
			if d.get("holding", false):
				draw_rect(r.grow(-2), Color("#e8c681"), false, 2.5)
			var mid := r.get_center()
			if d.get("hq", false):
				draw_rect(Rect2(mid - Vector2(c, c) * 0.18, Vector2(c, c) * 0.36), Color("#f3ead2"))
			if d.has("village"):
				draw_circle(mid, c * 0.2, Color("#e8c681") if d["village"] else Color("#f3ead2", 0.7))
			if d.has("nest"):
				var k := c * 0.2
				var col: Color = Color("#d9534f") if d["nest"] else Color("#6f6f6f")
				draw_line(mid + Vector2(-k, -k), mid + Vector2(k, k), col, 3.0)
				draw_line(mid + Vector2(-k, k), mid + Vector2(k, -k), col, 3.0)
			if d.get("party", false):
				draw_circle(r.position + Vector2(c * 0.8, c * 0.2), c * 0.1, Color("#8fd3ff"))
		var sel := Rect2(Vector2(selected - low) * c, Vector2(c, c))
		draw_rect(sel, Color.WHITE, false, 2.5)
	func _gui_input(event: InputEvent) -> void:
		var pressed: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)
		if pressed:
			var cell := Vector2i((event.position / _cell_size()).floor())
			picked.emit(low + cell)
			accept_event()

func _ready() -> void:
	_build("EXPLORE")
	summary = _label(column, "", 15)
	map = MapView.new()
	map.custom_minimum_size = Vector2(300, 300)
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map.mouse_filter = Control.MOUSE_FILTER_STOP
	map.picked.connect(func(s): selected = s)
	map.resized.connect(func(): map.custom_minimum_size.y = map.size.x)
	column.add_child(map)
	_label(column, "Square = town · dot = village (gold: trading) · red X = nest · gold frame = your holding · outline = you can scout it.", 13)
	card = _label(column, "", 15)
	_heading(column, "EXPEDITION")
	squad_label = _stepper(column, func(d): squad = maxi(1, squad + d), 1)
	preview_label = _label(column, "", 14)
	send_button = _button(column, "Send", func(): command.emit({"cmd": "expedition", "action": "send", "fighters": _squad_ids(), "section": selected}))
	claim_button = _button(column, "Claim this land", func(): command.emit({"cmd": "frontier", "action": "claim", "section": selected}))
	_make_message()
	_heading(column, "OUT NOW")
	parties_label = _label(column, "", 14)
	_heading(column, "REPORTS")
	reports_label = _label(column, "", 14)

var _ready_ids: Array = []
func _squad_ids() -> Array:
	return _ready_ids.slice(0, mini(squad, _ready_ids.size()))

static func _valley_nest(sim, s: Vector2i) -> Dictionary:
	for nest in sim.nests.nests:
		if nest["section"] == s:
			return nest
	return {}

func _map_cells(sim) -> void:
	var fr = sim.frontier
	var reach := 3
	for s in fr.known_sections():
		reach = maxi(reach, Frontier.ring(s) + 1)
	reach = mini(reach, fr.limit())
	map.low = Vector2i(Valley.MIN_SECTION - reach, Valley.MIN_SECTION - reach)
	map.span = Valley.MAX_SECTION - Valley.MIN_SECTION + 1 + 2 * reach
	map.selected = selected
	var targets := {}
	for p in sim.expeditions.parties:
		targets[p["target"]] = true
	var cells := {}
	for y in range(map.span):
		for x in range(map.span):
			var s := map.low + Vector2i(x, y)
			var d := {"colour": Color("#121c17")}
			if Valley.valid_section(s):
				var seen: bool = sim.settlement.is_revealed(s)
				d["colour"] = Color("#4f7a5a") if seen else Color("#24342b")
				if sim.settlement.owned.has(s):
					d["colour"] = Color("#5f8f68")
				d["hq"] = s == Vector2i(1, 1)
				var nest := _valley_nest(sim, s)
				if not nest.is_empty() and seen:
					d["nest"] = not nest["cleared"]
				for id in sim.neighbors.order:
					if sim.neighbors.places[id]["section"] == s and sim.neighbors.is_valley(id) and seen:
						d["village"] = sim.neighbors.found(id)
			elif fr.known(s):
				d["colour"] = TYPE_COLOURS.get(fr.section_type(s), Color("#555555"))
				var v: Dictionary = fr.village_at(s)
				if not v.is_empty():
					d["village"] = sim.neighbors.found(str(v["id"]))
				var spec: Dictionary = fr.nest_spec(s)
				if not spec.is_empty():
					d["nest"] = fr.has_live_nest(s)
				d["holding"] = fr.holdings.has(s)
			elif fr.reachable(s):
				d["colour"] = Color("#1f2d25")
				d["outline"] = true
			d["party"] = targets.has(s)
			cells[s] = d
	map.cells = cells
	map.queue_redraw()

func _card_text(sim, s: Vector2i) -> String:
	var fr = sim.frontier
	if Valley.valid_section(s):
		var text := "Valley section %d,%d" % [s.x, s.y]
		if s == Vector2i(1, 1):
			text = "Your town"
		var nest := _valley_nest(sim, s)
		if not nest.is_empty() and sim.settlement.is_revealed(s):
			text += " · %s%s" % [str(nest["name"]), " (cleared)" if nest["cleared"] else " — send fighters to clear it"]
		return text
	if not fr.in_frontier(s):
		return "Beyond the edge of the map (%d rings out)." % fr.limit()
	var info: Dictionary = fr.info(s)
	if not bool(info["known"]):
		return "Unknown land · %.0f sections away%s" % [float(info["distance"]), " · send a party to scout it" if bool(info["reachable"]) else " · scout the land next to it first"]
	var parts: Array = ["%s (%s) · %.0f sections away" % [str(info["name"]), str(info["type"]), float(info["distance"])]]
	var v: Dictionary = info["village"]
	if not v.is_empty():
		var opened: bool = sim.neighbors.found(str(v["id"]))
		parts.append("Village: %s, %s%s" % [str(v["name"]), str(sim.config["content"]["trade"]["types"][str(v["type"])]["name"]).to_lower(), " · trading" if opened else " · send a party to open trade"])
	var nest: Dictionary = info["nest"]
	if not nest.is_empty():
		parts.append("Nest: cleared" if bool(nest["cleared"]) else "Nest: %d infected (%d hp each)" % [int(nest["count"]), int(nest["hp"])])
	if bool(info["find"]):
		parts.append("Something is lying here to find.")
	var y: Dictionary = info["yield"]
	if bool(info["holding"]):
		parts.append("Your holding: sends %s every dawn." % _goods_text(y))
	elif not y.is_empty() and v.is_empty():
		parts.append("As a holding it would send %s every dawn." % _goods_text(y))
	return "\n".join(parts)

func refresh(world, show_panel: bool) -> void:
	panel.visible = show_panel
	if not show_panel:
		return
	var sim = world.sim
	var fr = sim.frontier
	_ready_ids = sim.army.ready_ids()
	summary.text = "%d sections scouted · %d holdings · %d ready fighters · %d coins." % [fr.scouted.size(), fr.holdings.size(), _ready_ids.size(), sim.neighbors.coins]
	_map_cells(sim)
	card.text = _card_text(sim, selected)
	var ids := _squad_ids()
	squad_label.text = "squad of %d (of %d ready)" % [ids.size(), _ready_ids.size()]
	var problem: String = sim.expeditions.send_problem(ids, selected)
	var key := "%s|%s|%s|%d" % [str(selected), str(ids), str(sim.army.rows()), sim.expeditions.parties.size()]
	if key != _preview_key:
		_preview_key = key
		var p: Dictionary = sim.expeditions.preview(ids, selected)
		var text := "There and back in about %d s." % roundi(float(p["seconds"]))
		if not (p["fight"] as Dictionary).is_empty():
			text += " %d infected. %s" % [int(p["fight"]["enemies"]), str(p["fight"]["text"])]
		preview_label.text = text if problem == "" else problem
	send_button.disabled = problem != ""
	var claim: String = fr.holding_problem(selected) if not Valley.valid_section(selected) else "Valley land is claimed on the Build tab."
	claim_button.visible = not Valley.valid_section(selected) and fr.known(selected)
	claim_button.disabled = claim != ""
	claim_button.text = "Claim this land (%d coins)" % fr.holding_cost() if claim == "" else "Claim — " + claim
	var out: Array = []
	for p in sim.expeditions.parties:
		out.append("Party %d · %d fighters · %s %s · %d s" % [int(p["id"]), (p["fighters"] as Array).size(), "going to" if p["state"] == "out" else "back from", fr.section_name(p["target"]) if not Valley.valid_section(p["target"]) else "the valley nest", ceili(float(p["left"]))])
	parties_label.text = "\n".join(out) if not out.is_empty() else "No party is out."
	reports_label.text = _tail(sim.expeditions.reports, 5) if not sim.expeditions.reports.is_empty() else "No reports yet."
