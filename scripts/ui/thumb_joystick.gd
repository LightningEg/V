extends Control
const SafeArea=preload("res://scripts/ui/safe_area.gd")
signal moved(value: Vector2)
const RADIUS := 66.0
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

## Where the resting stick is drawn (a drag draws it under the finger instead).
func rest_center() -> Vector2:
	return Vector2(84.0+SafeArea.margins(get_viewport()).x,size.y-96.0-SafeArea.margins(get_viewport()).w-bottom_inset)

## True while a card, the menu or a dialog covers the resting stick: it is not drawn there, since a touch
## on that spot belongs to the card (a drag elsewhere in the thumb zone still shows the stick).
var rest_covered := false

func _process(_delta: float) -> void:
	var covered := finger == -1 and enabled and over_ui(rest_center(), RADIUS)
	if covered != rest_covered:
		rest_covered = covered
		queue_redraw()

func _draw() -> void:
	if not enabled or (finger == -1 and rest_covered):
		return
	var center := origin if finger != -1 else rest_center()
	draw_circle(center,RADIUS,Color(0.05,0.10,0.08,0.35))
	draw_arc(center,RADIUS,0,TAU,48,Color(1,1,1,0.45),2.0,true)
	draw_circle(center+knob,27.0,Color(0.96,0.94,0.83,0.64))
	if finger == -1:
		draw_string(ThemeDB.fallback_font,center+Vector2(-20,5),"MOVE",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#263a31"))

## Controls that sit over the thumb zone (the building card, the menu, the top bar) join this
## group; a touch on one of them belongs to that control, not to the joystick.
const BLOCKER_GROUP := "blocks_joystick"

func begin_drag(id: int, point: Vector2) -> bool:
	if not enabled or finger != -1 or point.x > size.x*0.53 or point.y < size.y*0.55 or point.y > size.y-SafeArea.margins(get_viewport()).w-bottom_inset:
		return false
	if over_ui(point):
		return false
	finger = id
	origin = point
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
