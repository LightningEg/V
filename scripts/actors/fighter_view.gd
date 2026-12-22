extends Node3D
## The figure of one fighter that is not the hero: an infected or a guard. The sim moves ten times a second; this
## draws every frame: it walks between the last two places, turns gradually, strikes with the arms while the legs go
## on (attack_layer.gd), flinches when hit and falls when dead. It reads its unit and never changes it.
const ActorModel := preload("res://scripts/view/actor_model.gd")
const PeopleLook := preload("res://scripts/view/look/people_look.gd")
const GearLook := preload("res://scripts/view/look/gear_look.gd")
const Unit := preload("res://scripts/sim/sim_unit.gd")
## Seconds a fallen one stays on the ground.
const LIES := 1.6
const GUARD_HEIGHT := {"shooter": 1.45, "tank": 1.8, "ranger": 1.45, "breaker": 1.65, "medic": 1.42}
var unit: Unit
var guard := false
var height := 1.5
var figure: ActorModel
## Seconds since it died, -1 while it lives.
var fallen := -1.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _tick := -1
var _state := ""
var _flash := 0.0
var _pace := 0.0
var _blows := 0
var _weapon := ""
var _white := false
var _hp := 0

func bind(source: Unit, is_guard: bool, tall: float) -> void:
	unit = source
	guard = is_guard
	height = tall
	_from = unit.position
	_to = unit.position
	_hp = unit.hp
	position = unit.position

func _ready() -> void:
	var preset := "shambler"
	if guard:
		preset = "survivor_a" if unit.id % 2 == 0 else "survivor_b"
	figure = ActorModel.create(self, preset, height, 0.0) as ActorModel
	if figure == null:
		return
	if guard:
		GearLook.guard(figure, unit.kind)
	else:
		figure.skin(unit.kind)
	rotation.y = atan2(unit.facing.x, unit.facing.z)
	_play_idle()

func hold(weapon: String) -> void:
	if figure == null or weapon == _weapon:
		return
	_weapon = weapon
	figure.set_meta("weapon", weapon)
	PeopleLook.refresh(figure)

## Once a frame. `tick` is the sim's step, `part` how far time is into the next one (0..1).
func frame(tick: int, part: float, delta: float, rule: Dictionary) -> void:
	if tick != _tick:
		_step(tick, rule)
	if fallen >= 0.0:
		fallen += delta
		if fallen > LIES - 0.5:
			position.y -= delta * 1.2 # sinks away
		return
	position = _from.lerp(_to, clampf(part, 0.0, 1.0))
	if figure == null:
		return
	var speed := Vector2(_to.x - _from.x, _to.z - _from.z).length() / 0.1
	_pace = lerpf(_pace, speed, 1.0 - exp(-delta * 14.0))
	rotation.y = lerp_angle(rotation.y, atan2(unit.facing.x, unit.facing.z), 1.0 - exp(-delta * 13.0))
	_flash = maxf(0.0, _flash - delta)
	if _white != (_flash > 0.0):
		_white = _flash > 0.0
		figure.flash(_white)
	if unit.state == "down":
		figure.play("knocked_out")
	elif _pace > 0.35:
		_play_walk(Vector2(_to.x - _from.x, _to.z - _from.z).dot(Vector2(unit.facing.x, unit.facing.z)) < -0.01)
	else:
		_play_idle()

func _step(tick: int, rule: Dictionary) -> void:
	# After a long step (or a jump, like coming home from a trip) there is nothing to walk between.
	_from = _to if tick == _tick + 1 else unit.position
	_tick = tick
	_to = unit.position
	if _from.distance_to(_to) > 2.5:
		_from = _to
	if not unit.is_alive() and unit.state != "down":
		if fallen < 0.0:
			fallen = 0.0
			if figure != null:
				figure.flash(false)
				figure.play("knocked_out", 1.4)
		return
	if figure == null:
		return
	if unit.hp < _hp:
		_flash = 0.09
		var push := unit.push if unit.push.length_squared() > 0.01 else -unit.facing
		if unit.kind != "brute":
			figure.arms().flinch(push.rotated(Vector3.UP, -rotation.y), 1.0)
	_hp = unit.hp
	if unit.state != _state:
		if unit.state == "windup":
			_blow(rule)
		_state = unit.state

func _blow(rule: Dictionary) -> void:
	_blows += 1
	var arms = figure.arms()
	var clip := "attack_ranged" if guard and _weapon in ["rifle", "shotgun"] else "attack_melee"
	var back := clip == "attack_melee" and _blows % 2 == 0 and unit.kind != "brute"
	arms.lean = {"brute": 32.0, "walker": 16.0}.get(unit.kind, 0.0) if not guard else 0.0
	arms.strike(clip, unit.remaining, float(rule.get("recover", 0.8)), back, 0.0 if clip == "attack_ranged" else (-0.7 if back else 0.7))

func _play_walk(backward: bool) -> void:
	if guard or unit.kind == "runner":
		var way: Array = figure.locomotion(_pace, false)
		figure.play(way[0], -way[1] if backward else way[1])
	else:
		figure.play("walk_shamble", clampf(_pace / (1.43 * figure.scale_factor), 0.5, 1.9))

func _play_idle() -> void:
	figure.play("idle" if guard else "idle_shamble")

## Where a gun's barrel ends.
func muzzle() -> Vector3:
	var ahead := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	return (figure.hand() if figure != null else global_position + Vector3(0.0, 0.62 * height, 0.0)) + ahead * 0.55 + Vector3(0, 0.06, 0)
