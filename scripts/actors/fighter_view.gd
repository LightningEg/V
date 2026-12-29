extends Node3D
## The figure of one fighter that is not the hero: an infected or a guard. The sim moves ten times a second; this
## draws every frame: it walks between the last two places, turns gradually, strikes with the arms while the legs go
## on (attack_layer.gd), flinches when hit and falls when dead. It reads its unit and never changes it.
const ActorModel := preload("res://scripts/view/actor_model.gd")
const PeopleLook := preload("res://scripts/view/look/people_look.gd")
const GearLook := preload("res://scripts/view/look/gear_look.gd")
const FoeLook := preload("res://scripts/view/look/foe_look.gd")
const Unit := preload("res://scripts/sim/sim_unit.gd")
const Combat := preload("res://scripts/sim/sim_combat.gd")
## Seconds a fallen one stays on the ground.
const LIES := 1.6
## Seconds a figure walks on after its attack is over, and how long it takes to go.
const LEAVES := 3.6
const FADES := 0.5
## Of a wind-up, the part after which a spit is in the air, and after which a stomp comes down.
const SPAT := 0.5
const DROPS := 0.92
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
var _up_again := false
var _lying := 0.0
## Seconds a Guard who is down stays down (world_combat.gd).
var lies_for := 20.0
# Infected with a special blow (foe_pose.gd): "lob", "slam" or "".
var _special := ""
const SPECIALS := ["lob", "slam", "quake", "leap", "hook", "burst", "howl", "charge"]
## How high a Leaper is in the air, followed so that it lands softly.
const LEAPS := 1.35
var _high := 0.0
var _part := 0.0
var _up := 0.0
var _press := 0.0
var _bow := 0.0
var _swell := 1.0
var _laden := false
var _stone := false # it wears its crust (sim_crust.gd)
var _mouths: Array = [] # where the spit in the air left the body
## Heavy ones roll as they walk, do not flinch and drop where they stand.
var heavy := false
## A heavy foot came down in this frame (world_combat.gd: dust and a little shake).
var stepped := false
var _stride := -1
## Seconds since its attack was over and it walks off, -1 while it fights.
var leaving := -1.0
var _off := Vector3.ZERO

## It has a thick hide (sim_hides.gd). Set before it is shown.
var thick := false

func grow_hide(kind: String) -> void:
	if guard or thick or unit == null or unit.kind != kind:
		return
	thick = true
	if figure != null:
		FoeLook.thick(figure)

func bind(source: Unit, is_guard: bool, tall: float) -> void:
	unit = source
	guard = is_guard
	height = tall
	_from = unit.position
	_to = unit.position
	_hp = unit.hp
	heavy = unit.radius >= 0.5
	position = unit.position

func _ready() -> void:
	var preset := "shambler"
	if guard:
		preset = "survivor_b" # no hat: every guard wears a helmet
	figure = ActorModel.create(self, preset, height, 0.0) as ActorModel
	if figure == null:
		return
	if guard:
		GearLook.guard(figure, unit.kind)
	else:
		figure.skin(unit.kind)
		FoeLook.dress(figure, unit.kind)
		_stone = unit.kind == "stoneback"
		if thick:
			FoeLook.thick(figure)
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
	_part = clampf(part, 0.0, 1.0)
	stepped = false
	if leaving >= 0.0:
		_walk_off(delta)
		return
	if tick != _tick:
		_step(tick, rule)
	if fallen >= 0.0:
		fallen += delta
		_let_go(delta)
		position += _slide * delta
		_slide *= exp(-delta * 5.0)
		if _high > 0.0: # struck down in the air
			var drop := minf(_high, delta * 6.0)
			_high -= drop
			position.y -= drop
		if figure != null and _slide.length_squared() > 0.04:
			rotation.y = lerp_angle(rotation.y, atan2(-_slide.x, -_slide.z), 1.0 - exp(-delta * 20.0))
		if fallen > lies() - 0.5:
			position.y -= delta * 0.85 * height # sinks away
		if figure != null:
			var sunk := maxf(0.0, fallen - lies() + 0.5) * 2.0
			figure.spot_under(smoothstep(0.1, 0.4, fallen), minf(sunk, 0.98), -position.y)
		return
	# Told to the engine only when it is another place or turn: each time goes through every part of the figure.
	var here := _from.lerp(_to, _part)
	if position != here:
		position = here
	if _high > 0.0 or (unit.state == "rush" and unit.flight > 0.0):
		_frame_leap(delta)
	if figure == null:
		return
	if not figure.awake and not _was_down and not _white and unit.state != "down": # nobody sees it: it only has to be in the right place
		var faces := atan2(unit.facing.x, unit.facing.z)
		if absf(angle_difference(rotation.y, faces)) > 0.0005:
			rotation.y = faces
		_pace = Vector2(_to.x - _from.x, _to.z - _from.z).length() / 0.1
		_flash = maxf(0.0, _flash - delta)
		_busy_left -= delta
		return
	var speed := Vector2(_to.x - _from.x, _to.z - _from.z).length() / 0.1
	_pace = lerpf(_pace, speed, 1.0 - exp(-delta * 14.0))
	var before := rotation.y
	var after := atan2(unit.facing.x, unit.facing.z)
	if absf(angle_difference(before, after)) > 0.0005:
		after = lerp_angle(before, after, 1.0 - exp(-delta * 13.0))
		rotation.y = after
	else:
		after = before
	_pose_whole(delta, angle_difference(before, after) / maxf(delta, 0.001))
	_flash = maxf(0.0, _flash - delta)
	if _white != (_flash > 0.0):
		_white = _flash > 0.0
		figure.flash(_white, heavy)
	_busy_left -= delta
	if unit.state == "down":
		if not _was_down:
			_was_down = true
			_up_again = false
			_busy_left = 0.0
			_lying = 0.0
			if unit.remaining < lies_for - 1.0:
				figure.lie_at_once() # a loaded game
				_lying = 1.0
		# The last second of it is getting up, where it lies.
		if unit.remaining - _part * 0.1 <= Combat.RISE:
			if not _up_again:
				_up_again = true
				figure.get_up(maxf(0.2, unit.remaining - _part * 0.1))
			_lying = maxf(0.0, _lying - delta / Combat.RISE)
		else:
			figure.play("knocked_out")
			_lying = minf(1.0, _lying + delta * 3.0)
		figure.spot_under(_lying)
	elif _was_down:
		_was_down = false
		figure.stop_rising()
		figure.spot_under(0.0)
		_play_idle()
	elif _pace > 0.35 and (guard or not _knocked()):
		_busy_left = 0.0
		_play_walk(_backward())
	elif _busy_left > 0.0:
		figure.play(_busy_with, figure.player.speed_scale)
	else:
		_play_idle()

## What it does now: one of a boss's blows, or its own row in data/combat.json.
func now_of(rule: Dictionary) -> Dictionary:
	return unit.move if not guard and not unit.move.is_empty() else rule

## Its arc through the air.
func _frame_leap(delta: float) -> void:
	var up := 0.0
	if unit.state == "rush" and unit.flight > 0.0:
		var t := clampf(1.0 - (unit.remaining + (1.0 - _part) * 0.1) / unit.flight, 0.0, 1.0)
		up = 4.0 * LEAPS * t * (1.0 - t)
	_high = lerpf(_high, up, 1.0 - exp(-delta * 28.0))
	if up == 0.0 and _high < 0.02:
		_high = 0.0
	position.y += _high

func _backward() -> bool:
	return Vector2(_to.x - _from.x, _to.z - _from.z).dot(Vector2(unit.facing.x, unit.facing.z)) < -0.01

## Pushed by a hit: it slides, it does not walk.
func _knocked() -> bool:
	return unit.stagger > 0.0 or _backward()

func lies() -> float:
	return LIES + 0.9 if height > 2.4 else LIES

## The attack is over (paid off, HQ fell, it has its loot): it turns round and goes, and is gone before anybody
## wonders where to. The sim has forgotten it already.
func walk_off(way: Vector3) -> void:
	leaving = 0.0
	_off = Vector3(way.x, 0, way.z).normalized() if Vector2(way.x, way.z).length() > 0.1 else -unit.facing
	_blow_time = -1.0
	_white = false
	if figure != null:
		figure.flash(false)
		figure.arms().stop()

func gone() -> bool:
	return leaving > LEAVES or fallen > lies()

func _walk_off(delta: float) -> void:
	leaving += delta
	if figure == null:
		return
	var before := rotation.y
	rotation.y = lerp_angle(rotation.y, atan2(_off.x, _off.z), 1.0 - exp(-delta * 5.0))
	var ahead := Vector3(sin(rotation.y), 0, cos(rotation.y))
	_pace = lerpf(_pace, unit.speed * smoothstep(0.25, 0.8, leaving), 1.0 - exp(-delta * 8.0))
	position += ahead * _pace * delta
	_pose_whole(delta, angle_difference(before, rotation.y) / maxf(delta, 0.001))
	if _pace > 0.35:
		_play_walk(false)
	else:
		_play_idle()
	scale = Vector3.ONE * maxf(0.02, 1.0 - smoothstep(LEAVES - FADES, LEAVES, leaving))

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
	var lean := clampf(_pace * (0.05 if unit.kind in ["runner", "looter"] else 0.025), 0.0, 0.24)
	var roll := -_turned * clampf(_pace, 0.0, 3.0) * 0.012
	if heavy and _pace > 0.35:
		roll += _stride_roll()
	var ahead := 0.0
	if not guard:
		_pose_foe(delta)
	if _blow_time >= 0.0 and _special == "":
		_blow_time += delta
		var shooting := guard and _weapon in GUNS
		if _blow_time < _blow_windup:
			var u := _blow_time / _blow_windup
			ahead = -0.16 * sin(u * PI * 0.5) if not shooting else 0.0
			lean -= 0.10 * sin(u * PI * 0.5) if not shooting else 0.0
			if not guard: # draws back all the way, straining
				lean -= (0.17 if heavy else 0.13) * smoothstep(0.1, 0.9, u) + 0.012 * u * sin(_blow_time * 42.0)
				_press = 0.07 * smoothstep(0.2, 0.9, u)
		else:
			var v := clampf((_blow_time - _blow_windup) / minf(_blow_recover, 0.45), 0.0, 1.0)
			var out := sin(minf(1.0, v * 3.0 + 0.35) * PI * 0.5) * (1.0 - smoothstep(0.35, 1.0, v))
			ahead = (-0.09 if shooting else (0.42 if heavy else 0.3)) * out
			lean += (-0.07 if shooting else 0.2) * out
			if v >= 1.0:
				_blow_time = -1.0
	var hit := _jolt * _jolt
	_shape[0] = lean - hit * (0.06 if heavy else 0.16)
	_shape[1] = roll
	_shape[2] = ahead - hit * 0.08 + (figure.rise_step(delta) if figure.rising() else 0.0)
	_shape[3] = hit * (0.05 if heavy else 0.12) + _press
	_shape[4] = _up
	figure.pose_body(_shape[0], _shape[1], _shape[2], _shape[3], _shape[4])

## As it falls, whatever it was about to do goes out of it, without a jump.
var _shape: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
func _let_go(delta: float) -> void:
	if figure == null or fallen > 0.5:
		return
	var keep := exp(-delta * 16.0) if fallen < 0.45 else 0.0
	for i in _shape.size():
		_shape[i] *= keep
	figure.pose_body(_shape[0], _shape[1], _shape[2], _shape[3], _shape[4])
	if _special != "" or _laden:
		var pose = figure.foe_pose()
		pose.bow *= keep
		pose.nod *= keep
		pose.arms *= keep
		pose.leg *= keep
		pose.haul *= keep
		pose.active = not pose.at_rest()

## Rolls onto the foot that stands. The shambling clip sets a foot down four times a round, left first.
func _stride_roll() -> float:
	if figure.clip != "walk_shamble" or figure.player.current_animation != "walk_shamble":
		return 0.0
	var phase := figure.player.current_animation_position / figure.player.current_animation_length
	var foot := int(phase * 4.0 + 0.92) % 4
	stepped = foot != _stride and _stride >= 0
	_stride = foot
	return sin(phase * TAU * 2.0 + 0.4) * -0.06

## 0..1 of the wind-up, exact between two steps of the sim: the ring, the glob and the body go by it.
func wound() -> float:
	return clampf(1.0 - (unit.remaining - _part * 0.1) / maxf(_blow_windup, 0.05), 0.0, 1.0)

## Where the spit number `i` in the air came from.
func mouth(i: int) -> Vector3:
	if i >= _mouths.size():
		_mouths = _mouths_now()
	return _mouths[i % _mouths.size()]

func _mouths_now() -> Array:
	var out: Array = []
	for row in FoeLook.MOUTHS.get(unit.kind, []):
		var holder: Node3D = figure.worn(row[0]) if figure != null else null
		out.append(holder.global_transform * (row[1] as Vector3) if holder != null else global_position + Vector3(0, height * 0.8, 0))
	return out if not out.is_empty() else [global_position + Vector3(0, height * 0.8, 0)]

## Rears back and spits; raises arms and foot and stamps; carries the sack. Every value is followed, never set, so
## nothing jumps when a blow is broken off.
func _pose_foe(delta: float) -> void:
	var bow := 0.0
	var nod := 0.0
	var arms := 0.0
	var down := 0.0
	var leg := 0.0
	var up := 0.0
	var press := 0.0
	var swell := 1.0
	var quick := 14.0
	var winding := unit.state in ["windup", "rush"] and leaving < 0.0
	if _blow_time >= 0.0 and _special != "":
		_blow_time = maxf(_blow_time + delta, _blow_windup) if not winding else wound() * _blow_windup * 0.999
		var u := _blow_time / _blow_windup
		var since := _blow_time - _blow_windup
		if _special == "lob":
			if u < SPAT:
				var k := smoothstep(0.0, SPAT * 0.85, u)
				bow = -0.62 * k
				nod = -0.5 * k
				swell = 1.0 + 0.42 * k + 0.05 * k * sin(_blow_time * 40.0)
			else:
				var k := 1.0 - smoothstep(0.62, 1.0, u)
				bow = 0.75 * k
				nod = 0.3 * k
				swell = 0.86 + 0.14 * smoothstep(SPAT, 1.0, u)
				quick = 30.0
		elif _special == "howl":
			# Head and chest thrown back, a long howl into the sky.
			var k := smoothstep(0.0, 0.45, u) * (1.0 - smoothstep(0.35, 0.9, since))
			bow = -0.6 * k
			nod = (-0.75 + 0.06 * sin(_blow_time * 38.0)) * k
			up = 0.06 * k
		elif _special == "burst":
			# Doubles up round its belly, which grows and trembles.
			var k := smoothstep(0.0, 0.8, u)
			bow = 0.35 * k
			arms = 0.55 * k
			down = 0.35
			swell = 1.0 + 0.75 * k + 0.09 * k * sin(_blow_time * (30.0 + 30.0 * u))
			up = 0.03 * k * absf(sin(_blow_time * 30.0))
		elif _special == "charge":
			if unit.state == "rush":
				bow = 0.8
				nod = -0.3
				quick = 30.0
				_blow_time = _blow_windup * 0.999
			elif since < 0.0:
				# Horns down, scraping with one foot.
				var k := smoothstep(0.0, 0.5, u)
				bow = 0.62 * k
				nod = -0.25 * k
				leg = k * maxf(0.0, sin(_blow_time * 9.0)) * 0.7
				press = 0.06 * k
			else: # dazed: hangs its head and sways
				var k := 1.0 - smoothstep(_blow_recover - 0.5, _blow_recover, since)
				bow = (0.45 + 0.08 * sin(since * 5.0)) * k
				nod = 0.5 * k
				press = 0.05 * k
		elif _special == "leap":
			if unit.state == "rush": # stretched out, claws first
				bow = 0.75
				nod = -0.45
				arms = 0.85
				down = 0.45
				quick = 30.0
				_blow_time = _blow_windup * 0.999
			elif since < 0.0:
				# Goes down on its haunches and quivers.
				var k := smoothstep(0.0, 0.45, u)
				bow = 0.5 * k
				nod = -0.5 * k
				press = (0.2 + 0.015 * sin(_blow_time * 50.0)) * k
			else:
				var k := 1.0 - smoothstep(0.1, 0.7, since)
				bow = 0.55 * k
				arms = 0.5 * k
				down = 1.0
				press = 0.18 * k
				quick = 26.0
		elif _special == "hook":
			if since < 0.0:
				# Leans back and swings the hook over its head.
				var k := smoothstep(0.0, 0.5, u)
				bow = (-0.32 + 0.06 * sin(_blow_time * 16.0)) * k
				arms = k
				down = 0.06 + 0.06 * sin(_blow_time * 16.0)
			else: # throws it, and hauls
				var k := 1.0 - smoothstep(0.5, 1.2, since)
				arms = k
				down = 0.62
				bow = lerpf(0.6, -0.25, smoothstep(0.12, 0.45, since)) * k
				quick = 30.0
		else:
			arms = 1.0
			if u < DROPS:
				var k := smoothstep(0.0, DROPS * 0.62, u)
				arms = k
				leg = smoothstep(0.25, 0.7, u)
				bow = -0.42 * k
				nod = -0.25 * k
				up = 0.1 * k + 0.012 * sin(_blow_time * 45.0) * k
				quick = 16.0
			else:
				var k := 1.0 - smoothstep(0.3, minf(1.1, _blow_recover), since)
				arms = k
				down = 1.0
				bow = 0.95 * k
				nod = -0.35 * k
				press = 0.13 * (1.0 - smoothstep(0.0, 0.4, since)) if since >= 0.0 else 0.0
				quick = 34.0 if since < 0.3 else 14.0
		if since > _blow_recover:
			_blow_time = -1.0
	var near := 1.0 - exp(-delta * quick)
	_up = lerpf(_up, up, near)
	_press = lerpf(_press, press, near)
	var pose = figure.foe_pose() if _special != "" or not unit.loot.is_empty() or _laden else null
	if pose == null:
		return
	pose.bow = lerpf(pose.bow, bow, near)
	pose.nod = lerpf(pose.nod, nod, near)
	pose.arms = lerpf(pose.arms, arms, near)
	pose.down = lerpf(pose.down, down, near) if arms > 0.0 or pose.arms > 0.05 else 0.0
	pose.leg = lerpf(pose.leg, leg, near)
	pose.haul = lerpf(pose.haul, 1.0 if _laden else 0.0, near)
	pose.active = not pose.at_rest()
	var part := str(FoeLook.SWELLS.get(unit.kind, ""))
	if part != "":
		_swell = lerpf(_swell, swell, near)
		var holder: Node3D = figure.worn(part)
		if holder != null:
			(holder.get_child(0) as Node3D).scale = Vector3(_swell, 1.0 + (_swell - 1.0) * 0.7, _swell)

func _step(tick: int, rule: Dictionary) -> void:
	# Two or three steps in one frame (a slow phone): on from where it is seen now, no jump. After a long time (or
	# coming home from a trip) there is nothing to walk between.
	_from = _to if tick == _tick + 1 else (position if tick - _tick in [2, 3, 4] else unit.position)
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
			_slide = thrown.normalized().rotated(Vector3.UP, (spread - 0.5) * 0.7) * (0.6 if heavy else 2.2 + 1.6 * spread)
			if figure != null:
				if _laden and unit.loot.is_empty(): # what it took has gone back
					FoeLook.sack(figure, false)
				figure.flash(false)
				figure.play("knocked_out", ((0.7 if height > 2.4 else 0.95) if heavy else 1.25) + 0.35 * spread)
		return
	if figure == null:
		return
	if unit.hp < _hp:
		_flash = 0.09
		_jolt = 1.0
		var push := unit.push if unit.push.length_squared() > 0.01 else -unit.facing
		if not heavy:
			figure.arms().flinch(push.rotated(Vector3.UP, -rotation.y), 1.0)
	_hp = unit.hp
	if _stone != (unit.crust > 0):
		_stone = not _stone
		FoeLook.stone(figure, _stone)
	if _laden != (not unit.loot.is_empty()):
		_laden = not unit.loot.is_empty()
		FoeLook.sack(figure, _laden)
	if unit.state != _state:
		if unit.state == "windup":
			_blow(now_of(rule))
		elif _state == "windup" and unit.state not in ["recover", "rush"]: # stopped by a heavy hit
			_blow_time = -1.0
			figure.arms().stop()
		_state = unit.state

func _blow(rule: Dictionary) -> void:
	_blows += 1
	_blow_time = 0.0
	_blow_windup = maxf(0.05, unit.remaining)
	_blow_recover = maxf(0.12, float(rule.get("recover", 0.8)))
	_busy_left = 0.0
	_mouths = []
	_special = str(rule.get("attack", "")) if not guard and str(rule.get("attack", "")) in SPECIALS else ""
	if _special != "":
		return
	var arms = figure.arms()
	var foe = unit.focus.get("unit") if guard else null
	var clip := "attack_ranged" if guard and _weapon in GUNS and (foe == null or foe.crust <= 0) else "attack_melee"
	var back := clip == "attack_melee" and _blows % 2 == 0 and not heavy
	arms.lean = {"brute": 32.0, "walker": 16.0}.get(unit.kind, 0.0) if not guard else 0.0
	arms.strike(clip, unit.remaining, float(rule.get("recover", 0.8)), back, 0.0 if clip == "attack_ranged" else (-0.7 if back else 0.7))

func _play_walk(backward: bool) -> void:
	if guard or unit.kind in ["runner", "looter", "burster", "leaper"] or unit.state == "rush":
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
