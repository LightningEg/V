extends CanvasLayer
## Build mode bar (Phase 3, owner request: "choose where each building goes on the grid").
## Holds the build-mode state the world reads (kind, anchor, rotated, valid, reason) and shows
## the bottom bar: what you are placing, its cost, why a spot is invalid, and Rotate / Cancel /
## Place. The world owns the 3D ghost and grid and runs every placement through the normal
## preview and place commands, so nothing is paid until Place.
const SafeArea = preload("res://scripts/ui/safe_area.gd")
signal command(action: String)
var active := false
var kind := ""
var anchor := Vector2i(-1, -1)
var rotated := false
var valid := false
var reason := ""
var panel: PanelContainer
var title: Label
var info: Label
var camp_reach: Label
var place_button: Button
var rotate_button: Button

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
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	title = _label(column, "", 19)
	info = _label(column, "", 15)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	camp_reach = _label(column, "", 15)
	camp_reach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	camp_reach.hide()
	_label(column, "Drag the outline or tap the ground to move it.", 15).modulate = Color(1, 1, 1, 0.75)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	rotate_button = _button(row, "↻ Rotate", "rotate")
	_button(row, "Suggested spot", "nearest")
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	column.add_child(row2)
	_button(row2, "✕ Cancel", "cancel")
	place_button = _button(row2, "✓ Place", "place")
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

func _button(parent: Control, text: String, action: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 18)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(func(): command.emit(action))
	parent.add_child(button)
	return button

func show_state(name_text: String, cost_text: String, can_rotate: bool) -> void:
	panel.visible = active
	title.text = "Place: %s" % name_text
	info.text = ("Cost %s · " % cost_text if cost_text != "" else "") + ("Good spot." if valid else reason)
	info.add_theme_color_override("font_color", Color("#bfe3a4") if valid else Color("#f0b49a"))
	place_button.disabled = not valid
	rotate_button.disabled = not can_rotate

func show_camp_reach(counts: Dictionary) -> void:
	camp_reach.visible = not counts.is_empty()
	if not camp_reach.visible:
		return
	var parts: PackedStringArray = []
	for key in ["trees", "bushes", "piles"]:
		if int(counts.get(key, 0)) > 0:
			parts.append("%d %s" % [counts[key], "scrap " + key if key == "piles" else key])
	camp_reach.text = "In reach: " + (", ".join(parts) if not parts.is_empty() else "no fields")

func hide_bar() -> void:
	panel.visible = false

func _apply_safe_area() -> void:
	var m := SafeArea.margins(get_viewport())
	panel.offset_left = 10 + m.x
	panel.offset_right = -10 - m.z
	panel.offset_top = -250 - m.w
	panel.offset_bottom = -10 - m.w
