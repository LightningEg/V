extends PanelContainer
## Read-only info card for the tapped worker, building or resource node.
var label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 14
	offset_right = -190
	offset_top = -316
	offset_bottom = -248
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.17, 0.14, 0.92)
	style.border_color = Color("#a9b895")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 18)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	visible = false

func show_text(text: String) -> void:
	visible = not text.is_empty()
	if label != null:
		label.text = text
