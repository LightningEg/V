extends RefCounted
## Headless nest enemy. Combat state only; the hero position is a plain input.
const Rules = preload("res://scripts/core/slice_rules.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
var id := 0
var position := Vector3.ZERO
var home := Vector3.ZERO
var hp := 40
var max_hp := 40
var speed := 2.2
var reach := 1.35
var windup := 0.65
var recovery := 0.9
var state := "idle"
var remaining := 0.0
var active := false
var flash := 0.0
var stagger := 0.0
## Phase D: valley nest infected stay inside their own area (empty = the arena).
var bounds := Rect2()

func configure(index: int, values: Dictionary, start: Vector3) -> void:
	id = index
	home = start
	position = home
	max_hp = int(values["walker_hp"])
	hp = max_hp
	speed = float(values["walker_speed"])
	reach = float(values["walker_range"])
	windup = float(values["walker_windup"])
	recovery = float(values["walker_recovery"])
func _clamp(p: Vector3) -> Vector3:
	if not bounds.has_area():
		return Layout.clamp_arena(p)
	return Vector3(clampf(p.x, bounds.position.x, bounds.end.x), p.y, clampf(p.z, bounds.position.y, bounds.end.y))

func is_alive() -> bool:
	return hp > 0

func set_engaged(value: bool) -> void:
	active = value and is_alive()
	if not is_alive():
		state = "dead"
	elif active:
		state = "recover" if stagger > 0.0 else "chase"
		remaining = stagger
	else:
		state = "return" if position.distance_to(home) > 0.08 else "idle"
		remaining = 0.0

func returning() -> bool:
	return is_alive() and state == "return"

func return_step(delta: float) -> void:
	flash = maxf(0.0, flash - delta)
	if returning():
		position = position.move_toward(home, speed * delta)
		if position.distance_to(home) <= 0.08:
			position = home
			state = "idle"

func damage(amount: int) -> bool:
	if not is_alive() or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	flash = 0.16
	if not is_alive():
		active = false
		state = "dead"
	return true

func step(delta: float, target: Vector3, neighbors: Array) -> bool:
	# Returns a strike request once per completed telegraph. Session checks consent and safety.
	flash = maxf(0.0, flash - delta)
	if not active or not is_alive():
		return false
	var offset := Rules.planar_delta(position, target)
	var distance := offset.length()
	# Soft separation avoids trapping the player; coincident positions get a stable direction.
	if distance < 0.62:
		var away := -offset.normalized() if distance > 0.0001 else Vector3.RIGHT
		position += away * minf(0.62 - distance, speed * delta)
		position=_clamp(position)
		offset = Rules.planar_delta(position, target)
		distance = offset.length()
	if state == "windup":
		remaining -= delta
		if remaining <= 0.0:
			state = "recover"
			remaining = recovery
			return distance <= reach
	elif state == "recover":
		remaining -= delta
		if remaining <= 0.0:
			state = "chase"
	elif distance <= reach:
		state = "windup"
		remaining = windup
	else:
		var heading := offset.normalized()
		var separation := Vector3.ZERO
		for neighbor in neighbors:
			if neighbor == self or not neighbor.is_alive():
				continue
			var away := Rules.planar_delta(neighbor.position, position)
			if away.length_squared() <= 0.0001:
				separation += Vector3.RIGHT if id < neighbor.id else Vector3.LEFT
			elif away.length_squared() < 0.8 * 0.8:
				separation += away.normalized() * (0.8 - away.length())
		var direction := (heading + separation * 1.2).normalized()
		var travel := minf(speed * delta, maxf(0.0, distance - reach * 0.8))
		position += direction * travel
		# The fixed arena contains no solid obstacles and cannot be left by walkers.
		position = _clamp(position)
	return false
func reset_practice() -> void:
	hp=max_hp
	position=home
	state="idle"
	active=false
	remaining=0.0
	flash=0.0

func restore_health(value: int) -> void:
	hp=clampi(value,0,max_hp)
	if hp==0:
		state="dead"
		active=false
