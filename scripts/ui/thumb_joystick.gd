extends Control
const SafeArea=preload("res://scripts/ui/safe_area.gd")
signal moved(value: Vector2)
const RADIUS := 66.0
## The stick lives in this square and stays there (owner, 2026-12-23: a tap beside it is a tap on the world, it never
## makes the hero walk). A thumb that started in it may slide out.
const HALF := 84.0
const DEAD_ZONE := 0.14
var finger := -1
var origin := Vector2.ZERO
var knob := Vector2.ZERO
var value := Vector2.ZERO
var enabled := true
var bottom_inset := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(queue_redraw)

func pad() -> Rect2:
	return Rect2(rest_center() - Vector2(HALF, HALF), Vector2(HALF, HALF) * 2.0)

## The middle of the square: about halfway between the left edge and the middle of the screen, so that a thumb has
## room to pull left (owner, 2026-12-23: at the very edge it had none).
func rest_center() -> Vector2:
	return Vector2(clampf(size.x*0.27,HALF,HALF*2.0)+SafeArea.margins(get_viewport()).x,size.y-96.0-SafeArea.margins(get_viewport()).w-bottom_inset)

## True while a card, the menu or a dialog covers the middle of the square: it is not drawn and takes no touch.
var rest_covered := false

func _process(_delta: float) -> void:
	var covered := finger == -1 and enabled and over_ui(rest_center(), 27.0)
	if covered != rest_covered:
		rest_covered = covered
		queue_redraw()

static var _skin: StyleBoxFlat
static func _square() -> StyleBoxFlat:
	if _skin == null:
		_skin = StyleBoxFlat.new()
		_skin.bg_color = Color(1.0, 0.95, 0.84, 0.32)
		_skin.border_color = Color(1.0, 0.97, 0.88, 0.8)
		_skin.set_border_width_all(2)
		_skin.set_corner_radius_all(30)
	return _skin

func _draw() -> void:
	if not enabled or (finger == -1 and rest_covered):
		return
	var center := rest_center()
	draw_style_box(_square(),pad().grow(-6.0))
	draw_circle(center,RADIUS-8.0,Color(0.1,0.2,0.17,0.2),true,-1.0,true)
	draw_circle(center+knob+Vector2(0,3),29.0,Color(0.55,0.42,0.2,0.75),true,-1.0,true)
	draw_circle(center+knob,28.0,Color(1.0,0.99,0.95,0.95),true,-1.0,true)
	draw_circle(center+knob,28.0,Color(0.72,0.58,0.32,0.9),false,2.0,true)

## Controls that sit over the thumb zone (the building card, the menu, the top bar) join this
## group; a touch on one of them belongs to that control, not to the joystick.
const BLOCKER_GROUP := "blocks_joystick"

func begin_drag(id: int, point: Vector2) -> bool:
	if not enabled or finger != -1 or not pad().has_point(point):
		return false
	if over_ui(point) or over_ui(rest_center(), 27.0):
		return false
	finger = id
	origin = rest_center()
	update_drag(id,point)
	return true

## True when a visible blocker or an open dialog is under the touch (Stage 1 fix: the
## joystick read touches in _input before the building card's Upgrade button could).
func over_ui(point: Vector2, radius: float = 0.0) -> bool:
	for window in get_viewport().get_embedded_subwindows():
		if window.visible:
			return true
	for node in get_tree().get_nodes_in_group(BLOCKER_GROUP):
		var control := node as Control
		if control != null and control.is_visible_in_tree() and control.get_global_rect().grow(radius).has_point(point):
			return true
	return false

func update_drag(id: int, point: Vector2) -> void:
	if id != finger or finger == -1:
		return
	knob = (point-origin).limit_length(RADIUS)
	var raw := knob/RADIUS
	value = Vector2.ZERO if raw.length() < DEAD_ZONE else raw.normalized() * ((raw.length()-DEAD_ZONE)/(1.0-DEAD_ZONE))
	moved.emit(value)
	queue_redraw()

func end_drag(id: int) -> void:
	if id != finger:
		return
	cancel()

func cancel() -> void:
	finger = -1
	knob = Vector2.ZERO
	value = Vector2.ZERO
	moved.emit(value)
	queue_redraw()

func set_enabled(on: bool) -> void:
	if enabled == on:
		return
	enabled = on
	if not enabled:
		cancel()
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		if event.canceled and event.index==finger:
			end_drag(event.index)
			get_viewport().set_input_as_handled()
		elif event.pressed and not event.canceled and begin_drag(event.index,event.position):
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == finger:
			end_drag(event.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == finger:
		update_drag(event.index,event.position)
		get_viewport().set_input_as_handled()
	elif not OS.has_feature("mobile"):
		# Mouse dragging previews the same thumb interaction on desktop.
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and begin_drag(-2,event.position):
				get_viewport().set_input_as_handled()
			elif not event.pressed and finger == -2:
				end_drag(-2)
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion and finger == -2:
			update_drag(-2,event.position)
			get_viewport().set_input_as_handled()
