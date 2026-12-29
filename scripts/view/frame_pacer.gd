extends Node
## Keeps the picture smooth on any phone ("balanced" display only): when 60 pictures a second are too many, the 3D
## world is drawn at a lower resolution (the UI stays sharp), step by step and only as far as it helps. When even
## that is not enough, the picture gets plainer (no grass and small things, coarser models), and only then comes an even 30, which
## is calmer to look at than something between 35 and 55. View only.
const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
const GOAL := 60
const CALM := 30
const LOWEST := 0.6
const STEP := 0.1
## Points of the 3D world drawn to begin with, and at most: a phone of 1080 x 2400 has 2.6 million, and starting there
## meant six slow seconds before the first steps down had helped. A smaller screen gets every point it has.
const FIRST := 1200000.0
const MOST := 1800000.0
## Seconds of play one judgement is based on.
const WINDOW := 1.5
## Seconds of smooth play before a higher resolution is tried again, longer after each try that failed.
const TRY_UP := 20.0
## The same at a calm 30, before 60 is tried again: longer, because that try is seen.
const TRY_GOAL := 60.0
const LONGEST := 600.0
## The same before the grass comes back: that is seen by everybody.
const TRY_FULL := 300.0
var on := false
var scale := 1.0
var top := 1.0
var goal := GOAL
var _time := 0.0
var _frames := 0
var _smooth := 0.0
var _smooth_full := 0.0
var _wait := TRY_UP
var _before := 0.0 # milliseconds a frame took before the last step down
var _no_use := false # fewer pixels did not make it faster
## No grass and coarser models (owner, 2026-12-27: "fps drops heavily"): in a big town the pixels are not what
## takes the time, and going straight from 60 to 30 was the drop everybody saw.
var plain := false
## Told when that changes: func(plain).
var when_plain := Callable()
var _plain_no_use := false
var _tried_plain := false # the last thing tried
var _told_plain := false
var _late := 0 # late judgements in a row
var _list_moves := false

func start(wanted: bool) -> void:
	on = wanted
	top = _share(MOST)
	scale = _share(FIRST) if wanted else 1.0
	goal = GOAL
	_time = 0.0
	_frames = 0
	_smooth = 0.0
	_wait = TRY_UP
	_before = 0.0
	_no_use = false
	plain = false
	_plain_no_use = false
	_tried_plain = false
	_told_plain = false # whoever starts it has just set the full picture
	_late = 0
	_apply()
	set_process(on)

func _share(points: float) -> float:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return 1.0
	var window := get_window().size
	return clampf(sqrt(points / maxf(1.0, float(window.x) * float(window.y))), LOWEST, 1.0)

func _process(delta: float) -> void:
	if get_viewport().disable_3d: # a page covers the world: that says nothing about the world
		_time = 0.0
		_frames = 0
		return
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

## One judgement: `ms` is what a frame took on average. Every change of the resolution or the pace is itself a hitch,
## so what did not help once is not tried again and again: that looks like twitching.
func judge(ms: float) -> void:
	var late := ms > 1000.0 / goal * 1.12
	if not late:
		_before = 0.0
		_late = 0
		_smooth += WINDOW
		_smooth_full += WINDOW
		if _smooth >= _wait:
			_smooth = 0.0
			if goal == CALM:
				goal = GOAL
				_wait = minf(_wait * 2.0, LONGEST)
			elif scale < top - 0.01:
				scale = minf(top, scale + STEP)
				_wait = minf(_wait * 1.5, LONGEST)
			elif plain:
				if _smooth_full < maxf(TRY_FULL, _wait):
					return
				plain = false
				_smooth_full = 0.0
				_wait = LONGEST
			else:
				return
			_apply()
		return
	_smooth = 0.0
	_smooth_full = 0.0
	_late += 1
	var far := goal == GOAL and ms > 1000.0 / GOAL * 1.25
	if _before > 0.0 and ms > _before * 0.96:
		# It did not help, so that is not what takes the time: give it back, for good.
		if _tried_plain:
			plain = false
			_plain_no_use = true
		else:
			scale = minf(top, scale + STEP)
			_no_use = true
		_before = 0.0
		if far:
			_less(ms)
	elif not _no_use and scale > LOWEST + 0.01:
		_before = ms
		_tried_plain = false
		scale = maxf(LOWEST, scale - STEP)
	elif _late > 1 and (far or not plain and not _plain_no_use):
		_less(ms)
	else:
		return
	_apply()

func _less(ms: float) -> void:
	if plain or _plain_no_use:
		_calm()
		return
	plain = true
	_tried_plain = true
	_before = ms

func _calm() -> void:
	goal = CALM
	_before = 0.0
	_wait = maxf(_wait, TRY_GOAL)

func _apply() -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	if plain != _told_plain and when_plain.is_valid():
		_told_plain = plain
		when_plain.call(plain)
	if get_viewport().scaling_3d_scale != scale: # makes the picture's memory anew
		get_viewport().scaling_3d_scale = scale
	if on:
		Engine.max_fps = goal
