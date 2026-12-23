extends Node
## Keeps the picture smooth on any phone ("balanced" display only): when 60 pictures a second are too many, the 3D
## world is drawn at a lower resolution (the UI stays sharp), step by step and only as far as it helps. When even
## that is not enough, an even 30 is calmer to look at than something between 35 and 55. View only.
const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
const GOAL := 60
const CALM := 30
const LOWEST := 0.6
const STEP := 0.1
## Seconds of play one judgement is based on.
const WINDOW := 1.5
## Seconds of smooth play before a higher resolution is tried again, longer after each try that failed.
const TRY_UP := 20.0
var on := false
var scale := 1.0
var goal := GOAL
var _time := 0.0
var _frames := 0
var _smooth := 0.0
var _wait := TRY_UP
var _before := 0.0 # milliseconds a frame took before the last step down
var _list_moves := false

func start(wanted: bool) -> void:
	on = wanted
	scale = 1.0
	goal = GOAL
	_time = 0.0
	_frames = 0
	_smooth = 0.0
	_wait = TRY_UP
	_before = 0.0
	_apply()
	set_process(on)

func _process(delta: float) -> void:
	# A list under the finger gets every picture the phone can make, also when the world is held at a calm 30.
	if TouchScroll.moving != _list_moves:
		_list_moves = TouchScroll.moving
		if goal != GOAL and DisplayServer.get_name() != "headless":
			Engine.max_fps = GOAL if _list_moves else goal
	if _list_moves:
		return
	if delta > 0.25: # loading, a menu of the system: says nothing about the game
		return
	_time += delta
	_frames += 1
	if _time < WINDOW:
		return
	judge(_time / _frames * 1000.0)
	_time = 0.0
	_frames = 0

## One judgement: `ms` is what a frame took on average.
func judge(ms: float) -> void:
	var late := ms > 1000.0 / goal * 1.12
	if not late:
		_before = 0.0
		_smooth += WINDOW
		if _smooth >= _wait:
			_smooth = 0.0
			if goal == CALM:
				goal = GOAL
				_wait = minf(_wait * 2.0, 240.0)
			elif scale < 1.0:
				scale = minf(1.0, scale + STEP)
				_wait = minf(_wait * 1.5, 240.0)
			_apply()
		return
	_smooth = 0.0
	if goal == CALM:
		return
	if _before > 0.0 and ms > _before * 0.96:
		# Fewer pixels did not help, so the pixels are not what takes the time: give them back.
		scale = minf(1.0, scale + STEP)
		goal = CALM if ms > 1000.0 / GOAL * 1.25 else GOAL
		_before = 0.0
	elif scale > LOWEST + 0.01:
		_before = ms
		scale = maxf(LOWEST, scale - STEP)
	elif ms > 1000.0 / GOAL * 1.25:
		goal = CALM
	_apply()

func _apply() -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	get_viewport().scaling_3d_scale = scale
	if on:
		Engine.max_fps = goal
