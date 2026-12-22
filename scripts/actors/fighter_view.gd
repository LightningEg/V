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
const GUNS := ["rifle", "shotgun", "sniper"]
var unit: Unit
var guard := false
## The weapon in hand (kept by world_combat.gd, looked up once a step).
var weapon_rule: Dictionary = {}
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
# The movement of the whole body, on top of the clips.
var _jolt := 0.0        # 1 when just hit, back to 0
var _slide := Vector3.ZERO # where the last blow throws a dying one (m/s)
var _blow_time := -1.0  # seconds since the blow began, -1 without one
var _blow_windup := 0.0
var _blow_recover := 0.0
var _turned := 0.0      # radians turned a second, smoothed
var _busy_with := ""    # get_up or cheer, played to the end
var _busy_left := 0.0
var _was_down := false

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
		position += _slide * delta
		_slide *= exp(-delta * 5.0)
		if figure != null and _slide.length_squared() > 0.04:
			rotation.y = lerp_angle(rotation.y, atan2(-_slide.x, -_slide.z), 1.0 - exp(-delta * 20.0))
		if fallen > LIES - 0.5:
			position.y -= delta * 1.2 # sinks away
		return
	position = _from.lerp(_to, clampf(part, 0.0, 1.0))
	if figure == null:
		return
	var speed := Vector2(_to.x - _from.x, _to.z - _from.z).length() / 0.1
	_pace = lerpf(_pace, speed, 1.0 - exp(-delta * 14.0))
	var before := rotation.y
	rotation.y = lerp_angle(rotation.y, atan2(unit.facing.x, unit.facing.z), 1.0 - exp(-delta * 13.0))
	_pose_whole(delta, angle_difference(before, rotation.y) / maxf(delta, 0.001))
	_flash = maxf(0.0, _flash - delta)
	if _white != (_flash > 0.0):
		_white = _flash > 0.0
		figure.flash(_white)
	_busy_left -= delta
	if unit.state == "down":
		figure.play("knocked_out")
		_was_down = true
		_busy_left = 0.0
	elif _was_down:
		_was_down = false
		perform("get_up", 1.9)
	elif _pace > 0.35:
		_busy_left = 0.0
		_play_walk(Vector2(_to.x - _from.x, _to.z - _from.z).dot(Vector2(unit.facing.x, unit.facing.z)) < -0.01)
	elif _busy_left > 0.0:
		figure.play(_busy_with, figure.player.speed_scale)
	else:
		_play_idle()

## Something played once to its end unless it has to walk (getting up, a cheer).
func perform(clip: String, speed: float = 1.0) -> void:
	if figure == null or figure.player == null or not figure.player.has_animation(clip) or fallen >= 0.0:
		return
	_busy_with = clip
	_busy_left = figure.player.get_animation(clip).length / speed
	figure.clip = "" # also when it is the second cheer in a row
	figure.play(clip, speed)

## Leans into the way and the turns, draws back before a blow and goes in with it, gives way under a hit.
func _pose_whole(delta: float, turning: float) -> void:
	if not figure.awake:
		return
	_jolt = maxf(0.0, _jolt - delta * 5.0)
	_turned = lerpf(_turned, clampf(turning, -6.0, 6.0), 1.0 - exp(-delta * 8.0))
	var heavy := unit.kind == "brute"
	var lean := clampf(_pace * (0.05 if unit.kind == "runner" else 0.025), 0.0, 0.24)
	var roll := -_turned * clampf(_pace, 0.0, 3.0) * 0.012
	if heavy and _pace > 0.35: # rolls from one foot to the other
		roll += sin(float(Time.get_ticks_msec()) * 0.0052 + float(unit.id)) * 0.07
	var ahead := 0.0
	if _blow_time >= 0.0:
		_blow_time += delta
		var shooting := guard and _weapon in GUNS
		if _blow_time < _blow_windup:
			var u := _blow_time / _blow_windup
			ahead = -0.16 * sin(u * PI * 0.5) if not shooting else 0.0
			lean -= 0.10 * sin(u * PI * 0.5) if not shooting else 0.0
		else:
			var v := clampf((_blow_time - _blow_windup) / minf(_blow_recover, 0.45), 0.0, 1.0)
			var out := sin(minf(1.0, v * 3.0 + 0.35) * PI * 0.5) * (1.0 - smoothstep(0.35, 1.0, v))
			ahead = (-0.09 if shooting else (0.42 if heavy else 0.3)) * out
			lean += (-0.07 if shooting else 0.2) * out
			if v >= 1.0:
				_blow_time = -1.0
	var hit := _jolt * _jolt
	figure.pose_body(lean - hit * (0.06 if heavy else 0.16), roll, ahead - hit * 0.08, hit * (0.05 if heavy else 0.12))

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
			var thrown := unit.push if unit.push.length_squared() > 0.01 else -unit.facing
			# Each a little different; the heavy one just drops.
			var spread := float((unit.id * 37) % 100) / 100.0
			_slide = thrown.normalized().rotated(Vector3.UP, (spread - 0.5) * 0.7) * (0.6 if unit.kind == "brute" else 2.2 + 1.6 * spread)
			if figure != null:
				figure.flash(false)
				figure.pose_body(0.0, 0.0)
				figure.play("knocked_out", (0.95 if unit.kind == "brute" else 1.25) + 0.35 * spread)
		return
	if figure == null:
		return
	if unit.hp < _hp:
		_flash = 0.09
		_jolt = 1.0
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
	_blow_time = 0.0
	_blow_windup = maxf(0.05, unit.remaining)
	_blow_recover = maxf(0.12, float(rule.get("recover", 0.8)))
	_busy_left = 0.0
	var arms = figure.arms()
	var clip := "attack_ranged" if guard and _weapon in GUNS else "attack_melee"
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
	return (figure.hand() if figure != null else global_position + Vector3(0.0, 0.62 * height, 0.0)) + ahead * (1.15 if _weapon == "sniper" else 0.55) + Vector3(0, 0.06, 0)
