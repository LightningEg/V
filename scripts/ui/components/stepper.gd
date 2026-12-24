extends HBoxContainer
## U1 stepper: [−] value [+]. A view only: it emits `stepped(+1|-1)`; the owner sends the command.
const Kit = preload("res://scripts/ui/kit.gd")
signal stepped(delta: int)
var minus: Button
var plus: Button
var value_label: Label

func _init() -> void:
	add_theme_constant_override("separation", 6)
	minus = _button("−", -1)
	value_label = Label.new()
	value_label.custom_minimum_size = Vector2(56, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", 20)
	value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(value_label)
	plus = _button("+", 1)

func _button(caption: String, delta: int) -> Button:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(56, 48)
	b.focus_mode = Control.FOCUS_NONE
	Kit.head(b, 24)
	b.pressed.connect(func(): stepped.emit(delta))
	add_child(b)
	return b

func set_value(text: String, can_minus: bool = true, can_plus: bool = true) -> void:
	value_label.text = text
	minus.disabled = not can_minus
	plus.disabled = not can_plus
