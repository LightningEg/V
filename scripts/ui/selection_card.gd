extends PanelContainer
## Read-only info card for the tapped worker, building or resource node.
signal priority_cycle
signal cancel_requested
signal action(id: String)
var actions: HFlowContainer
var _actions_key := ""
var cancel_button: Button
var label: Label
var priority_button: Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 14
	offset_right = -190
	offset_top = -548
	offset_bottom = -374
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.17, 0.14, 0.92)
	style.border_color = Color("#a9b895")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 17)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(label)
	priority_button = Button.new()
	priority_button.custom_minimum_size = Vector2(0, 48)
	priority_button.focus_mode = Control.FOCUS_NONE
	priority_button.add_theme_font_size_override("font_size", 16)
	priority_button.pressed.connect(func(): priority_cycle.emit())
	priority_button.visible = false
	column.add_child(priority_button)
	cancel_button = Button.new()
	cancel_button.custom_minimum_size = Vector2(0, 48)
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.add_theme_font_size_override("font_size", 16)
	cancel_button.pressed.connect(func(): cancel_requested.emit())
	cancel_button.visible = false
	column.add_child(cancel_button)
	actions = HFlowContainer.new()
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_theme_constant_override("h_separation", 6)
	actions.add_theme_constant_override("v_separation", 6)
	column.add_child(actions)
	visible = false

func show_text(text: String, priority_caption: String = "", cancel_caption: String = "") -> void:
	visible = not text.is_empty()
	if label != null:
		label.text = text
		priority_button.visible = not priority_caption.is_empty()
		priority_button.text = priority_caption
		cancel_button.visible = not cancel_caption.is_empty()
		cancel_button.text = cancel_caption

## Extra card buttons (WO-08): [{"id","caption","disabled"}]. Each press emits exactly one action id;
## the world turns it into exactly one sim command and shows the result text.
func set_actions(items: Array) -> void:
	var key := var_to_str(items)
	if key == _actions_key:
		return
	_actions_key = key
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()
	for item in items:
		var b := Button.new()
		b.text = str(item["caption"])
		b.disabled = bool(item.get("disabled", false))
		b.custom_minimum_size = Vector2(56 if b.text.length() <= 3 else 120, 48)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		var id := str(item["id"])
		b.pressed.connect(func(): action.emit(id))
		actions.add_child(b)
