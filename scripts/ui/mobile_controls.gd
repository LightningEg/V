extends CanvasLayer
const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Kit=preload("res://scripts/ui/kit.gd")
const AskCard=preload("res://scripts/ui/ask_card.gd")
const Joystick = preload("res://scripts/ui/thumb_joystick.gd")
signal moved(value: Vector2)
signal command(action: String)
var joystick: Joystick
## Stop a walk, or what the place offers (Trade).
var return_button: Button
var manage_button: Button
var site_button: Button
## Phase 3: at HQ or a warehouse, take what your stations are short of into the backpack.
var fetch_button: Button
var supplies_button: Button
## At a store: take what an accepted village order still needs.
var order_button: Button
## Owner, 2026-12-17: cargo goes into storage only on this tap (HQ pad or a depot).
var deposit_button: Button
var _buttons: VBoxContainer
## Buttons of the HUD a second finger may press while the first one holds the stick: the quick strip, the attack chip.
var others: Array[Button]=[]
var _touches: Dictionary={}
var _navigation_inset := 0.0
var _context_action := "retreat"

func _ready() -> void:
	layer = 3
	joystick = Joystick.new()
	add_child(joystick)
	joystick.moved.connect(func(value: Vector2): moved.emit(value))
	_buttons = VBoxContainer.new()
	add_child(_buttons)
	_buttons.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_buttons.offset_left = -134
	_buttons.offset_right = -14
	_buttons.offset_top = -302
	_buttons.offset_bottom = -18
	_buttons.add_theme_constant_override("separation",8)
	return_button = _button("Stop walk", "")
	return_button.pressed.connect(func(): command.emit(_context_action))
	manage_button = _button("Manage","manage")
	site_button=_button("Explore site","site")
	site_button.add_theme_font_size_override("font_size",16)
	fetch_button=_button("Take","fetch","hand")
	order_button=_button("Order","fetch_order","package")
	supplies_button=_button("Return","return_supplies","undo-2")
	deposit_button=_button("Store","deposit","download")
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _button(caption: String, action: String, art: String="") -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(120,60)
	if art!="":
		Kit.set_icon(button,Kit.texture(art),30)
	button.clip_text=true
	button.add_theme_font_size_override("font_size",18)
	button.focus_mode = Control.FOCUS_NONE
	# What this place is for is gold like every main button; what else you may do here is light.
	if action in ["","manage","site","deposit"]:
		Kit.painted(button,Kit.PRIMARY,Kit.PRIMARY_LIP,Kit.INK)
	else:
		Kit.painted(button,Kit.CARD,Kit.LIP,Kit.TEXT)
	_buttons.add_child(button)
	if not action.is_empty():
		button.pressed.connect(func(): command.emit(action))
	return button

## An open page of the menu reaches down to these buttons: they give way.
var covered := false
func buttons_top() -> float:
	var top := INF
	for b in _buttons.get_children():
		if b.visible:
			top = minf(top, b.global_position.y)
	return top

func refresh(safe: bool, blocked: bool, site: String="", walking: bool=false, fetch: bool=false, deposit: bool=false, supplies: bool=false, order: bool=false) -> void:
	joystick.set_enabled(not blocked)
	_buttons.visible = not blocked and not covered
	if blocked:
		_touches.clear()
	# No button walks the hero to a place (owner, 2026-12-17); a walk that runs can be stopped.
	return_button.visible = walking
	return_button.text = "Stop walk"
	return_button.icon = null
	return_button.disabled = false
	_context_action = "retreat"
	manage_button.visible = safe and not walking
	site_button.visible=not site.is_empty()
	fetch_button.visible=fetch and not walking
	order_button.visible=order and not walking
	# The world offers Deposit exactly when the sim command would accept it.
	deposit_button.visible=deposit
	supplies_button.visible=supplies and not walking
	# Stage 0: the button names the site, since Relaxed shows no caption over it.
	site_button.text={"Supply cache":"Collect cache","Stranded survivor":"Help survivor","Traveling trader":"Meet trader"}.get(site,"Inspect site")

## Is a button of the right-hand column on the screen?
func any_button() -> bool:
	return _buttons.is_visible_in_tree() and _buttons.get_children().any(func(b): return b.visible)

## The store in reach is full: the button says so in orange, a tap shows the way to the next one.
func show_full(full: bool) -> void:
	if full == (deposit_button.text == "Full"):
		return
	deposit_button.text = "Full" if full else "Store"
	for part in ["font_color", "font_pressed_color", "font_hover_color"]:
		deposit_button.add_theme_color_override(part, Kit.BAD if full else Kit.INK)

func show_context(action: String, caption: String, art: String = "", available: bool = true) -> void:
	return_button.show()
	if art != "":
		Kit.set_icon(return_button, Kit.texture(art), 30)
	else:
		return_button.icon = null
	return_button.text = caption
	return_button.disabled = not available
	_context_action = action

func cancel() -> void:
	joystick.cancel()
	_touches.clear()
	TouchScroll.second=null

func set_navigation_inset(value: float) -> void:
	if _navigation_inset == value:
		return
	_navigation_inset = value
	joystick.bottom_inset = value
	joystick.queue_redraw()
	_apply_safe_area()

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	_buttons.offset_left=-120-m.z
	_buttons.offset_right=-m.z
	_buttons.offset_top=-270-m.w-_navigation_inset
	_buttons.offset_bottom=-m.w-_navigation_inset

# Explicit touch dispatch lets a second finger press a button while the
# first controls the joystick. Mouse-emulated duplicates are swallowed only
# over the gameplay action buttons; ordinary menu controls remain unaffected.
func _button_at(point: Vector2) -> Button:
	if AskCard.front(get_tree())!=null:
		return null
	if _buttons.visible:
		for child in _buttons.get_children():
			var b:=child as Button
			if b!=null and b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(point):
				return b
	for b in others:
		if b.is_visible_in_tree() and b.get_global_rect().has_point(point) and not joystick.over_ui(point):
			return b
	return null

## Android turns only the first finger into a mouse: while that one walks, the buttons of these cards take the second.
var cards: Array[Control] = []
func _card_button(point: Vector2) -> Button:
	if AskCard.front(get_tree())!=null:
		return null
	for card in cards:
		if card.is_visible_in_tree() and card.get_global_rect().has_point(point):
			for b in card.find_children("*","Button",true,false):
				if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(point):
					return b
	return null

func touch_action(index: int,point: Vector2,pressed: bool) -> bool:
	if pressed:
		if _touches.has(index):
			return true
		var b:=_button_at(point)
		if b==null and joystick.finger!=-1 and joystick.finger!=index:
			b=_card_button(point)
			TouchScroll.second=b
		if b==null:
			return false
		_touches[index]=b
		return true
	if not _touches.has(index):
		return false
	var held: Variant=_touches[index]
	_touches.erase(index)
	if not is_instance_valid(held):
		return true
	var b: Button=held
	if TouchScroll.second==b:
		TouchScroll.second=null
	if b.is_visible_in_tree() and not b.disabled and b.get_global_rect().has_point(point):
		b.pressed.emit()
	return true

func cancel_touch(index: int) -> bool:
	if not _touches.has(index):
		return false
	_touches.erase(index)
	TouchScroll.second=null
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.canceled and cancel_touch(event.index):
			get_viewport().set_input_as_handled()
			return
		if touch_action(event.index,event.position,event.pressed):
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device==InputEvent.DEVICE_ID_EMULATION and _button_at(event.position)!=null:
		get_viewport().set_input_as_handled()
