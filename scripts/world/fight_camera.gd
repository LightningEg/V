extends RefCounted
## The follow camera in a fight: it leans toward attackers who would be off the picture and pulls back a little, so a
## spit or a rifle never comes out of nowhere. The picture reaches far to the north anyway, so it leans only to the
## sides and to the south. Calm by design: attackers count more the nearer they are (nobody pops in), small changes are
## let go, the pull only grows while a fight lasts, and everything moves on a soft spring. The player's own pinch always
## wins: what was pulled back becomes his distance and the pull rests until the fight is over. Pure view state.
## Full weight within NEAR metres of the hero, none beyond FAR.
const NEAR := 9.0
const FAR := 13.5
## What the picture shows without leaning (metres from the hero, with some room), and how far it leans at most.
const SEEN_SIDE := 4.0
const SEEN_SOUTH := 2.8
const MOST_SIDE := 2.6
const MOST_SOUTH := 3.0
## Metres it pulls back: for a single one, and for many, a boss or somebody who hits from far; never beyond FARTHEST.
const PULL_FEW := 1.5
const PULL := 3.0
const FARTHEST := 20.5
## Changes of the lean smaller than this are let go, and it goes back only after so many seconds.
const SLACK := 0.5
const HOLD := 1.2
## How quickly the springs follow, out and back.
const QUICK := 3.6
const SLOW := 1.7

var lean := Vector3.ZERO
var pull := 0.0
## Somebody is close: the fight is on (until CALM seconds after the last one).
var on := false
var _goal := Vector3.ZERO
var _pull_goal := 0.0
var _lean_speed := Vector3.ZERO
var _pull_speed := 0.0
var _less := 0.0
var _calm := 0.0
var _own := false # the player has pinched in this fight
const CALM := 2.0

## Once a step of the sim: where the attackers are. `foes` are units (sim_unit.gd).
func look(foes: Array, hero: Vector3, seconds: float) -> void:
	var east := 0.0
	var west := 0.0
	var south := 0.0
	var many := 0
	var far_hitter := false
	for foe in foes:
		if not foe.is_alive():
			continue
		var x: float = foe.position.x - hero.x
		var z: float = foe.position.z - hero.z
		var d := sqrt(x * x + z * z)
		if d >= FAR:
			continue
		var w := 1.0 - smoothstep(NEAR, FAR, d)
		east = maxf(east, w * clampf(x - SEEN_SIDE, 0.0, MOST_SIDE))
		west = maxf(west, w * clampf(-x - SEEN_SIDE, 0.0, MOST_SIDE))
		south = maxf(south, w * clampf(z - SEEN_SOUTH, 0.0, MOST_SOUTH))
		if w > 0.35:
			many += 1
			far_hitter = far_hitter or foe.reach > 3.0 or foe.radius > 0.6
	_calm = 0.0 if many > 0 else _calm + seconds
	on = many > 0 or (on and _calm < CALM)
	if on:
		_pull_goal = maxf(_pull_goal, PULL if far_hitter or many >= 4 else (PULL_FEW + 0.4 * float(many - 1) if many > 0 else 0.0))
	else:
		_pull_goal = 0.0
		_own = false
	var wanted := Vector3(east - west, 0.0, south)
	if wanted.distance_to(_goal) < SLACK and (on or wanted != Vector3.ZERO):
		_less = 0.0
	elif wanted.length() >= _goal.length():
		_less = 0.0
		_goal = wanted
	else:
		_less += seconds
		if _less > HOLD:
			_less = 0.0
			_goal = wanted

func step(delta: float, distance: float) -> void:
	if _goal == Vector3.ZERO and _pull_goal <= 0.0 and lean == Vector3.ZERO and pull <= 0.0:
		return
	var left := minf(delta, 0.25)
	while left > 0.0001:
		var d := minf(left, 0.034)
		left -= d
		var k := QUICK if _goal.length() > lean.length() else SLOW
		_lean_speed += ((_goal - lean) * k * k - _lean_speed * 2.0 * k) * d
		lean += _lean_speed * d
		var aim := 0.0 if _own else clampf(FARTHEST - distance, 0.0, _pull_goal)
		k = QUICK * 0.6 if aim > pull else SLOW
		_pull_speed += ((aim - pull) * k * k - _pull_speed * 2.0 * k) * d
		pull = maxf(0.0, pull + _pull_speed * d)
	if _goal == Vector3.ZERO and lean.length() < 0.004 and _lean_speed.length() < 0.01:
		lean = Vector3.ZERO
		_lean_speed = Vector3.ZERO
	if (_pull_goal <= 0.0 or _own) and pull < 0.004 and absf(_pull_speed) < 0.01:
		pull = 0.0
		_pull_speed = 0.0

## The player zooms: what was pulled back is his from now on. Returns the metres.
func take_over() -> float:
	var had := pull
	if on or pull > 0.0:
		_own = on
		pull = 0.0
		_pull_speed = 0.0
	return had

## At once as if there were no fight (a load, waking at HQ).
func clear() -> void:
	lean = Vector3.ZERO
	pull = 0.0
	on = false
	_goal = Vector3.ZERO
	_pull_goal = 0.0
	_lean_speed = Vector3.ZERO
	_pull_speed = 0.0
	_less = 0.0
	_calm = 0.0
	_own = false
