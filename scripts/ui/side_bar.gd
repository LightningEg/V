extends PanelContainer
## The bar for walls by side: a picture of the land from above. Every open side of every square is a line to tap, the
## same as on the ground; below it the price of the picked one and one button. A single wall or gate is one tap away.
const Art = preload("res://scripts/ui/art.gd")
signal side_picked(id: String)
## "close", "place", "all" (every open side), "undo", "wall" or "gate" (one piece by hand), "tower:<kind>" (what the side comes with, "" = none).
signal command(action: String)
const Kit = preload("res://scripts/ui/kit.gd")

class LandPicture extends Control:
	signal tapped(id: String)
	const COLORS := {"": Color("#ffc13d"), "waits": Color("#ee8a3c"), "stands": Color("#7f8c94")}
	var land: Array = []
	var sides: Array = [] # sim_walls.list
	var states: Dictionary = {}
	var picked := ""

	func _layout() -> Dictionary:
		var low := Vector2i(99, 99)
		var high := Vector2i(-99, -99)
		for s in land:
			low = Vector2i(mini(low.x, s.x), mini(low.y, s.y))
			high = Vector2i(maxi(high.x, s.x), maxi(high.y, s.y))
		var cells := Vector2(high - low + Vector2i.ONE)
		var step := minf(110.0, minf((size.x - 16.0) / cells.x, (size.y - 16.0) / cells.y))
		return {"low": low, "step": step, "corner": (size - cells * step) * 0.5}

	## The two ends of a side in the picture.
	func ends(one: Dictionary) -> Array:
		var l := _layout()
		var step: float = l["step"]
		var middle: Vector2 = l["corner"] + (Vector2(one["section"] - l["low"]) + Vector2(0.5, 0.5) + Vector2(one["way"]) * 0.5) * step
		var half := Vector2(absf(one["way"].y), absf(one["way"].x)) * (step * 0.5 - 3.0)
		return [middle - half, middle + half]

	func _draw() -> void:
		if land.is_empty():
			return
		var l := _layout()
		var step: float = l["step"]
		for s in land:
			draw_rect(Rect2(l["corner"] + Vector2(s - l["low"]) * step, Vector2(step, step)).grow(-1.0), Color("#a5d38f"))
		draw_circle(l["corner"] + (Vector2(Vector2i(1, 1) - l["low"]) + Vector2(0.5, 0.5)) * step, maxf(3.0, step * 0.1), Color("#c0392b"))
		for one in sides:
			var e := ends(one)
			if one["id"] == picked:
				draw_line(e[0], e[1], Kit.PICKED_EDGE, 15.0)
			draw_line(e[0], e[1], COLORS[states.get(one["id"], "")], 7.0)

	func _gui_input(event: InputEvent) -> void:
		if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			return
		var best := ""
		var away := 44.0
		for one in sides:
			var e := ends(one)
			var d: float = Geometry2D.get_closest_point_to_segment(event.position, e[0], e[1]).distance_to(event.position)
			if d < away:
				away = d
				best = one["id"]
		if best != "":
			tapped.emit(best)
		accept_event()

var picture: LandPicture
var price_row: HFlowContainer
var tower_row: HBoxContainer
var tower_note: Label
var _towers: Array = []
var count: Label
var go: Button
var undo: Button
var all: Button
var all_price: HFlowContainer
var all_row: HBoxContainer
var _shown: Array = []
var _all_shown: Array = []

func _init() -> void:
	name = "SideBar"
	add_theme_stylebox_override("panel", Kit.plate(12, Kit.LIP, Kit.PAPER, 22))
	var column := Kit.column(self, 8)
	var head := Kit.row(column, 10)
	Kit.picture(head, Kit.texture("brick-wall"), 34)
	count = Kit.title(head, "", 22)
	price_row = Kit.flow(head, 10)
	price_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.alignment = FlowContainer.ALIGNMENT_END
	picture = LandPicture.new()
	picture.name = "Land"
	picture.custom_minimum_size.y = 150
	picture.tapped.connect(func(id: String): side_picked.emit(id))
	column.add_child(picture)
	tower_row = Kit.row(column, 8)
	tower_row.name = "Towers"
	tower_note = Kit.label(column, "", 16, Kit.TEXT, true)
	tower_note.name = "TowerNote"
	var foot := Kit.row(column, 8)
	Kit.close_button(foot, func(): command.emit("close"), 56)
	for one in ["wall", "gate"]:
		var b := Kit.button(foot, "", func(): command.emit(one), false, Art.of("res://assets/ui/thumbs/%s.png" % one), 60)
		b.name = "One_" + one
		b.tooltip_text = "One %s" % one
		b.add_theme_constant_override("icon_max_width", 40)
	undo = Kit.button(foot, "", func(): command.emit("undo"), false, Kit.texture("undo-2"), 56)
	undo.name = "Undo"
	undo.tooltip_text = "Undo"
	go = Kit.button(foot, "Build", func(): command.emit("place"), true, Kit.texture("check"))
	go.name = "Go"
	for b in foot.get_children():
		b.custom_minimum_size.y = 58
	# Every side in one go: its price stands beside it.
	all_row = Kit.row(column, 10)
	all_row.name = "AllRow"
	all = Kit.button(all_row, "", func(): command.emit("all"), false, null, 190)
	all.name = "All"
	all.custom_minimum_size.y = 54
	all_price = Kit.flow(all_row, 10)
	all_price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all_price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	all_row.hide()

## `v`: sim_walls.all, or {price, sides: how many pieces, raising, level}; {} hides it.
func show_all(v: Dictionary, have: Dictionary) -> void:
	all_row.visible = not v.is_empty()
	var key := [v, have] if not v.is_empty() else []
	if key == _all_shown or v.is_empty():
		_all_shown = key
		return
	_all_shown = key.duplicate(true)
	all.text = "All to level %d" % int(v["level"]) if v.get("raising", false) else "Build all %d sides" % int(v["sides"])
	Kit.clear(all_price)
	for good in v["price"]:
		var there := int(have.get(good, 0))
		Kit.good_amount(all_price, good, "%d/%d" % [there, int(v["price"][good])], Kit.TEXT if there >= int(v["price"][good]) else Kit.WARN)

## `v`: sim_walls.view of the picked side; `have`: good -> what can be spent.
func show_side(id: String, v: Dictionary, sides: Array, states: Dictionary, land: Array, have: Dictionary, can_undo: bool, towers: Array = [], tower: String = "", note: String = "") -> void:
	var raising: bool = v["missing"].is_empty() and v["waits"].is_empty() and not v["raise"]["anchors"].is_empty()
	var price: Dictionary = v["raise"]["price"] if raising else v["price"]
	var key := [id, v, states, land, have, can_undo, towers, tower, note]
	if key == _shown:
		return
	_shown = key.duplicate(true)
	_show_towers(towers, tower)
	tower_note.text = note
	picture.land = land
	picture.sides = sides
	picture.states = states
	picture.picked = id
	picture.queue_redraw()
	var many: int = v["raise"]["anchors"].size() if raising else v["missing"].size()
	count.text = "×%d" % many if many > 0 else ""
	Kit.clear(price_row)
	var short := false
	for good in price:
		var there := int(have.get(good, 0))
		var enough: bool = there >= int(price[good])
		short = short or not enough
		Kit.good_amount(price_row, good, "%d/%d" % [there, int(price[good])], Kit.TEXT if enough else Kit.WARN)
	if many == 0:
		if not v["waits"].is_empty() or int(v["rising"]) > 0:
			Kit.amount(price_row, Kit.texture("hourglass"), "%d" % (v["waits"].size() + int(v["rising"])), Kit.WARN)
		else:
			Kit.amount(price_row, Kit.texture("check"), "Done", Kit.GOOD, 17, 22, Kit.GOOD)
	go.visible = many > 0
	go.text = "Upgrade" if raising else ("Build later" if price.keys().all(func(g): return int(have.get(g, 0)) < 2) else "Build")
	Kit.set_icon(go, Kit.texture("taller" if raising else "check"))
	go.disabled = false # what cannot be paid yet stands in line
	undo.visible = can_undo

## Which towers the side comes with: one button for each kind, the first for none.
func _show_towers(towers: Array, tower: String) -> void:
	if towers != _towers or tower_row.get_child_count() == 0:
		_towers = towers.duplicate()
		Kit.clear(tower_row)
		for kind in [""] + towers:
			var b := Kit.tile(tower_row, Kit.texture("brick-wall") if kind == "" else Art.of("res://assets/ui/thumbs/%s.png" % kind), "None" if kind == "" else Kit.words(kind).trim_suffix(" tower"), kind == tower, func(): command.emit("tower:" + kind))
			b.name = "Tower_" + ("none" if kind == "" else kind)
			b.custom_minimum_size.x = 0
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.set_meta("kind", kind)
	for b in tower_row.get_children():
		if b.has_meta("kind"):
			b.set_pressed_no_signal(b.get_meta("kind") == tower)
