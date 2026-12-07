extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Joystick = preload("res://scripts/ui/thumb_joystick.gd")
signal moved(value: Vector2)
signal command(action: String)
signal attack_changed(held: bool)
var joystick: Joystick
var action_button: Button
var auto_button: Button
var attack_button: Button
var return_button: Button
var manage_button: Button
var practice_button: Button
var site_button: Button
var _buttons: VBoxContainer

func _ready() -> void:
	layer = 3
	joystick = Joystick.new()
	add_child(joystick)
	joystick.moved.connect(func(value: Vector2): moved.emit(value))
	_buttons = VBoxContainer.new()
	add_child(_buttons)
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_buttons.offset_left = -184
	_buttons.offset_right = -14
	_buttons.offset_top = -238
	_buttons.offset_bottom = -18
	_buttons.add_theme_constant_override("separation",8)
	action_button = _button("Engage", "engage")
	auto_button = _button("Auto attack", "auto")
	attack_button = _button("Hold attack","")
	attack_button.button_down.connect(func(): attack_changed.emit(true))
	attack_button.button_up.connect(func(): attack_changed.emit(false))
	return_button = _button("Retreat","retreat")
	manage_button = _button("Manage HQ","manage")
	practice_button=_button("Practice fight","practice")
	site_button=_button("Explore site","site")
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _button(caption: String, action: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(165,54)
	button.clip_text=true
	button.add_theme_font_size_override("font_size",20)
	button.focus_mode = Control.FOCUS_NONE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13,0.22,0.17,0.94)
	style.border_color = Color("#a9b895")
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	button.add_theme_stylebox_override("normal",style)
	var pressed := style.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#687d4d")
	button.add_theme_stylebox_override("pressed",pressed)
	_buttons.add_child(button)
	if not action.is_empty():
		button.pressed.connect(func(): command.emit(action))
	return button

func refresh(safe: bool, available: bool, fighting: bool, auto: bool, blocked: bool,practice: bool=false,site: String="",walking: bool=false) -> void:
	joystick.set_enabled(not blocked)
	_buttons.visible = not blocked
	action_button.visible = available and not fighting
	auto_button.visible = fighting
	auto_button.text = "Auto ON" if auto else "Auto OFF"
	if attack_button.visible and (not fighting or auto or blocked):
		attack_changed.emit(false)
	attack_button.visible = fighting and not auto
	return_button.visible = fighting or walking or (not safe and not available and not practice and site.is_empty())
	return_button.text="Retreat" if fighting else ("Stop walk" if walking else "Return HQ")
	manage_button.visible = safe and not fighting and not walking
	practice_button.visible=practice and not fighting
	site_button.visible=not site.is_empty() and not fighting
	site_button.text="Patrol…" if site=="Infected patrol" else ("Collect cache" if site=="Supply cache" else "Inspect site")

func cancel() -> void:
	joystick.cancel()
	attack_changed.emit(false)

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	_buttons.offset_left=-170-m.z
	_buttons.offset_right=-m.z
	_buttons.offset_top=-220-m.w
	_buttons.offset_bottom=-m.w
