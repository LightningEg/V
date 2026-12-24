extends PanelContainer
## The bar for walls by side: a picture of the land from above. Every open side of every square is a line to tap, the
## same as on the ground; below it the price of the picked one and one button. A single wall or gate is one tap away.
const Art = preload("res://scripts/ui/art.gd")
signal side_picked(id: String)
## "close", "place", "undo", "wall" or "gate" (one piece by hand).
signal command(action: String)
const Kit = preload("res://scripts/ui/kit.gd")

class LandPicture extends Control:
	signal tapped(id: String)
	const COLORS := {"": Color("#ffd75e"), "waits": Color("#e09a55"), "stands": Color("#d9ded0")}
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
			draw_rect(Rect2(l["corner"] + Vector2(s - l["low"]) * step, Vector2(step, step)).grow(-1.0), Color("#55704f"))
		draw_circle(l["corner"] + (Vector2(Vector2i(1, 1) - l["low"]) + Vector2(0.5, 0.5)) * step, maxf(3.0, step * 0.1), Color("#ffe4a8"))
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
var count: Label
var go: Button
var undo: Button
var _shown: Array = []

func _init() -> void:
	name = "SideBar"
	add_theme_stylebox_override("panel", Kit.skin(Color(0.09, 0.14, 0.12, 0.95), Color("#a9b895"), 12, 2))
	var column := Kit.column(self, 8)
	var head := Kit.row(column, 10)
	Kit.picture(head, Kit.texture("brick-wall"), 24, Kit.TITLE)
	count = Kit.label(head, "", 19, Kit.TITLE)
	price_row = Kit.flow(head, 10)
	price_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	price_row.alignment = FlowContainer.ALIGNMENT_END
	picture = LandPicture.new()
	picture.name = "Land"
	picture.custom_minimum_size.y = 150
	picture.tapped.connect(func(id: String): side_picked.emit(id))
	column.add_child(picture)
	var foot := Kit.row(column, 8)
	var close := Kit.button(foot, "", func(): command.emit("close"), false, Kit.texture("close"), 52)
	close.name = "Close"
	close.tooltip_text = "Close"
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
		b.custom_minimum_size.y = 52

## `v`: sim_walls.view of the picked side; `have`: good -> what can be spent.
func show_side(id: String, v: Dictionary, sides: Array, states: Dictionary, land: Array, have: Dictionary, can_undo: bool) -> void:
	var raising: bool = v["missing"].is_empty() and v["waits"].is_empty() and not v["raise"]["anchors"].is_empty()
	var price: Dictionary = v["raise"]["price"] if raising else v["price"]
	var key := [id, v, states, land, have, can_undo]
	if key == _shown:
		return
	_shown = key.duplicate(true)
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
	go.icon = Kit.texture("taller" if raising else "check")
	go.disabled = raising and price.keys().any(func(g): return int(have.get(g, 0)) < ceili(float(price[g]) / float(maxi(1, many))))
	undo.visible = can_undo
