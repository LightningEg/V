extends Node
## Every list of the game follows the finger (owner, 2026-12-23: "I cannot scroll, it is not smooth"). Our lists are
## made of buttons, and a button keeps the finger to itself: a drag that began on a card moved nothing. One place
## for all lists: whatever stands in a list hands the finger on, the list moves with it once each picture, rolls on
## when let go, and stops under the next touch. A finger that moved a list never taps what lies under it.
## How far a finger may tremble and still tap.
const SLOP := 10.0
## The speed left after a second of rolling is e^-ROLL of what it was.
const ROLL := 2.3
const FASTEST := 4500.0
const SLOWEST := 24.0
## The last moments of a drag say how fast it was let go.
const MEMORY := 0.1

## A finger rests on a list, or a list moves. Pages keep their rows as they are meanwhile: a row made anew would
## slip away under the finger.
static var touched := false
## A list moves with the finger or rolls on.
static var moving := false
## The finger now down (or just lifted) moved or stopped a list: no tap.
static var dragged := false
## The button the finger pressed, and the one under a second finger while the first walks (mobile_controls.gd).
static var holds: Control
static var second: Control

## A finger rests on something inside `node`: it must not be made anew until the finger is up, or the tap is lost.
static func finger_on(node: Node) -> bool:
	return (touched and is_instance_valid(holds) and node.is_ancestor_of(holds)) or (is_instance_valid(second) and node.is_ancestor_of(second))

var _lists: Array = [] # under the finger, the innermost first
var _list: ScrollContainer
var _down := false
var _sideways := false
var _start := Vector2.ZERO
var _now := Vector2.ZERO
var _from := 0.0
var _value := 0.0
var _speed := 0.0
var _caught := false
var _time := 0.0
var _trail: Array = [] # [time, place of the finger]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_meet)
	for node in get_tree().root.find_children("*", "Control", true, false):
		_meet(node)

func _exit_tree() -> void:
	_stop()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_stop()

func _meet(node: Node) -> void:
	if not node is Control:
		return
	if node is BaseButton and not node.button_down.is_connected(_on_button):
		node.button_down.connect(_on_button.bind(node))
	if node is ScrollContainer and not node.gui_input.is_connected(_on_list):
		node.gui_input.connect(_on_list.bind(node))
	elif node.mouse_filter == Control.MOUSE_FILTER_STOP and _hands_on(node):
		var above := node.get_parent()
		while above is Control:
			if above is ScrollContainer:
				node.mouse_filter = Control.MOUSE_FILTER_PASS
				return
			above = above.get_parent()

## What is dragged or written in itself keeps the finger.
static func _hands_on(node: Control) -> bool:
	return not (node is Range or node is LineEdit or node is TextEdit or node is ScrollContainer or node.has_method("_get_drag_data") or node.has_method("_gui_input"))

## Any button, in a list or not: what is shown waits until the finger is up.
func _on_button(b: BaseButton) -> void:
	if _down:
		holds = b
		touched = true

func _on_list(event: InputEvent, list: ScrollContainer) -> void:
	if event is InputEventMouseMotion:
		list.accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		list.accept_event()
		if not event.pressed or not _down or not _lists.is_empty():
			return
		var above: Node = list
		while above is Control:
			if above is ScrollContainer:
				_lists.append(above)
			above = above.get_parent()
		touched = true
		if _caught: # the touch that stops a rolling list opens nothing
			dragged = true
			list.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_caught = moving and absf(_speed) > SLOWEST * 4.0
			_stop()
			dragged = false
			_down = true
			_start = event.position
			_now = event.position
			_trail = [[_time, _now]]
		elif _down:
			_now = event.position
			_let_go()
	elif event is InputEventMouseMotion and _down:
		_now = event.position
		if _list == null and not _lists.is_empty():
			_begin()

func _begin() -> void:
	var way := (_now - _start).abs()
	if maxf(way.x, way.y) < SLOP:
		return
	_sideways = way.x > way.y
	for list in _lists:
		if is_instance_valid(list) and _room(list) > 0.0:
			_list = list
			break
	if _list == null: # nothing to move this way
		_lists.clear()
		return
	moving = true
	dragged = true
	_start = _now
	_from = _at()
	_value = _from
	_list.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)

func _bar(list: ScrollContainer) -> ScrollBar:
	return list.get_h_scroll_bar() if _sideways else list.get_v_scroll_bar()

func _room(list: ScrollContainer) -> float:
	if (list.horizontal_scroll_mode if _sideways else list.vertical_scroll_mode) == ScrollContainer.SCROLL_MODE_DISABLED:
		return 0.0
	var bar := _bar(list)
	return bar.max_value - bar.page

func _at() -> float:
	return float(_list.scroll_horizontal if _sideways else _list.scroll_vertical)

func _put(value: float) -> void:
	_value = clampf(value, 0.0, maxf(0.0, _room(_list)))
	if _sideways:
		_list.scroll_horizontal = roundi(_value)
	else:
		_list.scroll_vertical = roundi(_value)

func _place(p: Vector2) -> float:
	return p.x if _sideways else p.y

func _let_go() -> void:
	_down = false
	if _list == null:
		_stop()
		return
	_put(_from + _place(_start) - _place(_now))
	while _trail.size() > 1 and _time - float(_trail[0][0]) > MEMORY:
		_trail.pop_front()
	var seconds: float = _time - float(_trail[0][0])
	_speed = clampf((_place(_trail[0][1]) - _place(_now)) / maxf(seconds, 0.016), -FASTEST, FASTEST) if seconds < MEMORY * 1.5 else 0.0
	_lists.clear()
	if absf(_speed) < SLOWEST * 2.0:
		_stop()

func _process(delta: float) -> void:
	_time += delta
	if _list == null:
		return
	if not is_instance_valid(_list) or not _list.is_visible_in_tree():
		_stop()
		return
	if _down:
		_put(_from + _place(_start) - _place(_now))
		_trail.append([_time, _now])
		while _trail.size() > 2 and _time - float(_trail[1][0]) > MEMORY:
			_trail.pop_front()
		return
	if absf(_at() - _value) > 1.5: # somebody else moved the list
		_stop()
		return
	var step := minf(delta, 0.05)
	_put(_value + _speed * step)
	_speed *= exp(-ROLL * step)
	if absf(_speed) < SLOWEST or _value <= 0.0 and _speed < 0.0 or _value >= _room(_list) and _speed > 0.0:
		_stop()

func _stop() -> void:
	if _list != null and is_instance_valid(_list) and _list.is_inside_tree():
		_list.propagate_notification(Control.NOTIFICATION_SCROLL_END)
	_list = null
	_lists.clear()
	_trail.clear()
	_down = false
	_speed = 0.0
	touched = false
	holds = null
	moving = false
