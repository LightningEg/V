extends PanelContainer
## The bar for walls by side: four big buttons, each with a small picture of the land and that side lit up, the price
## of the whole side and one button. A wall or a gate by itself is one tap away.
signal side_picked(side: String)
## "close", "place", "undo", "wall" or "gate" (one piece by hand).
signal command(action: String)
const Kit = preload("res://scripts/ui/kit.gd")
const SIDES := {"north": Vector2i.UP, "east": Vector2i.RIGHT, "south": Vector2i.DOWN, "west": Vector2i.LEFT}

## The owned land from above; the side this button is for is a thick line, built parts of every side are pale.
class LandPicture extends Control:
	var land: Array = []
	var way := Vector2i.ZERO
	var state := "" # "": to build, "waits", "stands"
	var picked := false

	func _draw() -> void:
		if land.is_empty():
			return
		var low := Vector2i(99, 99)
		var high := Vector2i(-99, -99)
		for s in land:
			low = Vector2i(mini(low.x, s.x), mini(low.y, s.y))
			high = Vector2i(maxi(high.x, s.x), maxi(high.y, s.y))
		var cells := Vector2(high - low + Vector2i.ONE)
		var step := minf((size.x - 8.0) / cells.x, (size.y - 8.0) / cells.y)
		var corner := (size - cells * step) * 0.5
		for s in land:
			draw_rect(Rect2(corner + Vector2(s - low) * step, Vector2(step, step)).grow(-0.75), Color("#6f8f63") if picked else Color("#55704f"))
		draw_circle(corner + (Vector2(Vector2i(1, 1) - low) + Vector2(0.5, 0.5)) * step, maxf(2.5, step * 0.12), Color("#ffe4a8"))
		var tint := Color("#d9ded0") if state == "stands" else (Color("#ffc98a") if state == "waits" else Color("#ffd75e"))
		for s in land:
			if land.has(s + way):
				continue
			var middle := corner + (Vector2(s - low) + Vector2(0.5, 0.5) + Vector2(way) * 0.5) * step
			var half := Vector2(absf(way.y), absf(way.x)) * step * 0.5
			draw_line(middle - half, middle + half, tint, 5.0)

var tiles: Dictionary = {}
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
	var row := Kit.row(column, 6)
	for side in SIDES:
		var b := Kit.button(row, "", func(): side_picked.emit(side))
		b.name = "Side_" + side
		b.custom_minimum_size = Vector2(96, 92)
		b.toggle_mode = true
		for state in ["normal", "hover"]:
			b.add_theme_stylebox_override(state, Kit.skin(Kit.CARD, Kit.CARD_EDGE))
		for state in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, Kit.skin(Kit.PICKED, Kit.PICKED_EDGE, 10, 3))
		var c := Kit.column(b, 0)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		var picture := LandPicture.new()
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		picture.custom_minimum_size.y = 48
		picture.way = SIDES[side]
		c.add_child(picture)
		var foot := Kit.row(c, 4)
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		Kit.label(foot, Kit.words(side), 15)
		var tick := Kit.picture(foot, Kit.texture("check"), 16, Kit.GOOD)
		c.minimum_size_changed.connect(func(): b.custom_minimum_size.y = maxf(92.0, c.get_combined_minimum_size().y + 8.0))
		tiles[side] = {"button": b, "picture": picture, "tick": tick}
	var foot := Kit.row(column, 8)
	var close := Kit.button(foot, "", func(): command.emit("close"), false, Kit.texture("close"), 52)
	close.name = "Close"
	close.tooltip_text = "Close"
	for one in ["wall", "gate"]:
		var b := Kit.button(foot, "", func(): command.emit(one), false, load("res://assets/ui/thumbs/%s.png" % one), 60)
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

## `views`: side -> sim_walls.view; `have`: good -> what can be spent.
func show_side(side: String, views: Dictionary, land: Array, have: Dictionary, can_undo: bool) -> void:
	var v: Dictionary = views[side]
	var raising: bool = v["missing"].is_empty() and v["waits"].is_empty() and not v["raise"]["anchors"].is_empty()
	var price: Dictionary = v["raise"]["price"] if raising else v["price"]
	var key := [side, views, land, have, can_undo]
	if key == _shown:
		return
	_shown = key.duplicate(true)
	for s in tiles:
		var missing: bool = not views[s]["missing"].is_empty()
		var waits: bool = not views[s]["waits"].is_empty() or int(views[s]["rising"]) > 0
		tiles[s]["button"].set_pressed_no_signal(s == side)
		var picture: LandPicture = tiles[s]["picture"]
		picture.land = land
		picture.picked = s == side
		picture.state = "" if missing else ("waits" if waits else "stands")
		picture.queue_redraw()
		tiles[s]["tick"].visible = not missing and not waits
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
