extends CanvasLayer
## Build mode bar (Phase 3, owner request: "choose where each building goes on the grid").
## Holds the build-mode state the world reads (kind, anchor, rotated, valid, reason) and shows
## the bottom bar: what you are placing, its cost, why a spot is invalid, and Rotate / Cancel /
## Place. The world owns the 3D ghost and grid and runs every placement through the normal
## preview and place commands, so nothing is paid until Place.
const SafeArea = preload("res://scripts/ui/safe_area.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const SideBar = preload("res://scripts/ui/side_bar.gd")
const RecentRow = preload("res://scripts/ui/recent_row.gd")
signal command(action: String)
signal kind_picked(kind: String)
var active := false
## Walls by side (world_sides.gd): the other bar shows, and there is no single ghost.
var siding := false
var side_bar: SideBar
## The last buildings, right here: the next one needs no Build page.
var recent: RecentRow
## Their order stays while the bar is open.
var recent_now: Array = []
## How many of this kind were placed in this go.
var placed := 0
var kind := ""
var anchor := Vector2i(-1, -1)
var rotated := false
var valid := false
var reason := ""
var panel: PanelContainer
var title: Label
var info: Label
## What the building does (BuildingInfo), so the choice still makes sense while you place it.
var purpose: Label
var camp_reach: Label
var trip_tag: Button
var trip_dot: Label
var trip_details: Label
var _details_open := false
var place_button: Button
var rotate_button: Button
var cost_row: HBoxContainer
var _cost_key := ""

func _ready() -> void:
	layer = 4
	panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.14, 0.12, 0.95)
	style.border_color = Color("#a9b895")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	recent = RecentRow.new()
	recent.picked.connect(func(one: String): kind_picked.emit(one))
	column.add_child(recent)
	side_bar = SideBar.new()
	add_child(side_bar)
	side_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	side_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	side_bar.hide()
	var head := Kit.row(column, 10)
	title = _label(head, "", 19)
	Kit.space(head)
	cost_row = Kit.row(head, 8)
	cost_row.name = "Cost"
	purpose = _label(column, "", 15)
	purpose.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	purpose.add_theme_color_override("font_color", Color("#c9d3c4"))
	info = _label(column, "", 15)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	camp_reach = _label(column, "", 15)
	camp_reach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	camp_reach.hide()
	trip_details = _label(column, "", 15)
	trip_details.hide()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	for one in [["close", "cancel", "Cancel"], ["refresh-cw", "rotate", "Rotate"], ["target", "nearest", "Best spot"]]:
		var b := Kit.button(row, "" if one[1] != "nearest" else str(one[2]), func(): command.emit(one[1]), false, Kit.texture(one[0]), 56)
		b.name = str(one[1]).capitalize()
		b.tooltip_text = one[2]
		b.custom_minimum_size.y = 52
		if one[1] == "rotate":
			rotate_button = b
	place_button = Kit.button(row, "Place", func(): command.emit("place"), true, Kit.texture("check"))
	place_button.name = "Place"
	place_button.custom_minimum_size.y = 52
	place_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trip_tag = Button.new()
	trip_tag.custom_minimum_size = Vector2(160, 48)
	trip_tag.focus_mode = Control.FOCUS_NONE
	trip_tag.add_theme_font_size_override("font_size", 15)
	trip_tag.pressed.connect(func():
		_details_open = not _details_open
		trip_details.visible = _details_open)
	add_child(trip_tag)
	trip_dot = Label.new()
	trip_dot.text = "●"
	trip_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trip_tag.add_child(trip_dot)
	trip_dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	trip_dot.offset_left = -27
	trip_dot.offset_top = -9
	trip_tag.hide()
	panel.visible = false
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _label(parent: Control, text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("#e7e7db"))
	parent.add_child(label)
	return label

## `cost` and `have`: good -> units; what is short is red.
func show_state(name_text: String, cost: Dictionary, have: Dictionary, can_rotate: bool, funded: bool = true, purpose_text: String = "") -> void:
	panel.visible = active and not siding
	title.text = name_text if placed == 0 else "%s ×%d" % [name_text, placed]
	var key := str([cost, have])
	if key != _cost_key:
		_cost_key = key
		Kit.clear(cost_row)
		for good in cost:
			var enough: bool = int(have.get(good, 0)) >= int(cost[good])
			Kit.amount(cost_row, Kit.good_texture(good), "%d %s" % [int(cost[good]), str(good).replace("_", " ")], Kit.TEXT if enough else Kit.WARN, 15, 20)
	purpose.text = purpose_text
	purpose.visible = purpose_text != "" and placed == 0
	info.text = ("" if funded else "Goods are missing: it waits in line until they are here") if valid else reason
	info.visible = info.text != ""
	info.add_theme_color_override("font_color", Kit.COIN if valid else Color("#f0b49a"))
	place_button.text = "Place" if funded else "Build later"
	place_button.disabled = not valid
	rotate_button.visible = can_rotate

func show_camp_reach(counts: Dictionary) -> void:
	camp_reach.visible = not counts.is_empty()
	if not camp_reach.visible:
		return
	var parts: PackedStringArray = []
	for key in ["trees", "bushes", "piles"]:
		if int(counts.get(key, 0)) > 0:
			parts.append("%d %s" % [counts[key], "scrap " + key if key == "piles" else key])
	camp_reach.text = "In reach: " + (", ".join(parts) if not parts.is_empty() else "no fields")

func show_trip(current: Dictionary, better: Dictionary, compared: bool, point: Vector2, hud_bottom: float) -> void:
	if current.is_empty() or not current.has("storage"):
		trip_tag.hide()
		trip_details.hide()
		return
	var seconds: float = current["total"]
	trip_tag.text = "Round trip %d s     " % roundi(seconds) if is_finite(seconds) else "No route     "
	var difference := 0.0
	if not better.is_empty():
		difference = seconds - float(better["total"])
	var tint := Color("#8baf83") if difference <= 2.0 else (Color("#f0c776") if difference <= 8.0 else Color("#ef8f78"))
	if not compared:
		tint = Color("#a9b895")
	trip_dot.add_theme_color_override("font_color", tint if is_finite(seconds) else Color("#ef8f78"))
	trip_tag.reset_size()
	var margins := SafeArea.margins(get_viewport())
	var width := get_viewport().get_visible_rect().size.x
	var room_top := hud_bottom + 6.0
	var room_bottom := maxf(room_top, panel.position.y - trip_tag.size.y - 8.0)
	trip_tag.position = Vector2(
		clampf(point.x - trip_tag.size.x * 0.5, margins.x, maxf(margins.x, width - margins.z - trip_tag.size.x)),
		clampf(point.y - trip_tag.size.y, room_top, room_bottom))
	trip_tag.show()
	var parts: PackedStringArray = []
	if current["needs_input"]:
		parts.append(_trip_part("Walk to input", current["input"]))
	parts.append(_trip_part("Walk to storage", current["storage"]))
	if current["uses_post"]:
		parts.append(_trip_part("Walk to the Trading post", current["post"]))
	trip_details.text = "\n".join(parts)
	trip_details.visible = _details_open

func _trip_part(label: String, seconds: float) -> String:
	return "%s · %d s" % [label, roundi(seconds)] if is_finite(seconds) else "%s · no route" % label

func hide_bar() -> void:
	panel.hide()
	side_bar.hide()
	siding = false
	placed = 0
	recent_now = []
	trip_tag.hide()
	trip_details.hide()
	_details_open = false

func _apply_safe_area() -> void:
	var m := SafeArea.margins(get_viewport())
	for bar in [panel, side_bar]:
		bar.offset_left = 10 + m.x
		bar.offset_right = -10 - m.z
		bar.offset_top = -10 - m.w # as tall as what is in it
		bar.offset_bottom = -10 - m.w
