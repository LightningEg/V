extends RefCounted
const Valley = preload("res://scripts/core/valley.gd")
## Headless hero unit. Joystick/keyboard intent arrives as a plain direction;
## movement is kinematic on the plane against axis-aligned colliders, so no
## physics body is involved. Y is constant (the hero stands on flat ground).
var position := Vector3(0, 0.8, 4)
var spawn := Vector3(0, 0.8, 4)
var facing := Vector3(0, 0, -1)
var velocity := Vector3.ZERO
var move_speed := 5.0
var radius := 0.35
var hp := 100
var max_hp := 100
## Attack pipeline: idle -> windup -> (impact) -> recovery -> idle.
var attack_phase := "idle"
var attack_timer := 0.0
## Seconds until a new attack may begin (windup + recovery of the last one).
var attack_cooldown := 0.0
var attack_held := false
var auto_attack := false
var target_id := -1
## Walking factor while winding up or recovering (balance: attack_move_factor).
var attack_move_factor := 0.7
var dash_distance := 3.0
var dash_seconds := 0.2
var dash_cooldown_length := 2.0
var dash_cooldown := 0.0
var dash_time := 0.0
var dash_direction := Vector3.ZERO
## Desired planar direction (length <= 1), already combining manual and guided input.
var direction := Vector3.ZERO
## Guided walk: waypoints followed exactly when there is no manual input.
var route: Array[Vector3] = []
## Playable half-extent of the home town (kept for older callers) and the valley bounds the hero
## is clamped to (Phase A: the valley's walls' inner face minus the body radius).
var limit := 23.0
var lo := -23.0
var hi := 23.0

func configure(spawn_point: Vector3, speed: float, half_extent: float) -> void:
	spawn = spawn_point
	position = spawn_point
	move_speed = speed
	limit = half_extent
	var margin := 24.0 - half_extent
	lo = Valley.WORLD_MIN + margin
	hi = Valley.WORLD_MAX - margin

func attacking() -> bool:
	return attack_phase != "idle"

## Invulnerable for the whole dash.
func invulnerable() -> bool:
	return dash_time > 0.0

## Start a dash if off cooldown. Direction defaults to the facing.
func start_dash(toward: Vector3) -> bool:
	if dash_cooldown > 0.0 or dash_time > 0.0:
		return false
	var flat := Vector3(toward.x, 0, toward.z)
	dash_direction = flat.normalized() if flat.length_squared() > 0.0001 else facing
	dash_time = dash_seconds
	dash_cooldown = dash_cooldown_length
	face(dash_direction)
	return true

func face(toward: Vector3) -> void:
	var flat := Vector3(toward.x, 0, toward.z)
	if flat.length_squared() > 0.0001:
		facing = flat.normalized()

func reset() -> void:
	position = spawn
	velocity = Vector3.ZERO
	direction = Vector3.ZERO
	route.clear()
	attack_phase = "idle"
	attack_timer = 0.0
	target_id = -1
	dash_time = 0.0
	facing = Vector3(0, 0, -1)

func teleport(point: Vector3) -> void:
	position = point
	velocity = Vector3.ZERO

## One fixed step. Axes move separately so the hero slides along walls.
func step(delta: float, colliders: Array) -> void:
	var before := position
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	var dir := Vector3(direction.x, 0, direction.z).limit_length(1.0)
	if dir.length_squared() > 0.001:
		# Attacks do not root the hero; they slow walking (attack_move_factor).
		if attacking():
			dir *= attack_move_factor
		if dash_time <= 0.0:
			face(dir)
	if dash_time > 0.0:
		var span := minf(delta, dash_time)
		dash_time -= span
		position.x += dash_direction.x * dash_distance / dash_seconds * span
		position = _resolve(position, colliders)
		position.z += dash_direction.z * dash_distance / dash_seconds * span
		position = _resolve(position, colliders)
	elif dir.length_squared() <= 0.001 and not route.is_empty():
		_follow_route(delta, colliders)
	else:
		position.x += dir.x * move_speed * delta
		position = _resolve(position, colliders)
		position.z += dir.z * move_speed * delta
		position = _resolve(position, colliders)
	velocity = Vector3((position.x - before.x) / delta, 0, (position.z - before.z) / delta) if delta > 0.0 else Vector3.ZERO

func _follow_route(delta: float, colliders: Array) -> void:
	var travel := move_speed * delta
	while not route.is_empty() and travel > 0.00001:
		var offset := Vector3(route[0].x - position.x, 0, route[0].z - position.z)
		var distance := offset.length()
		if distance <= 0.18:
			route.pop_front()
			continue
		var heading := offset / distance
		face(heading)
		var move := minf(travel, distance)
		position.x += heading.x * move
		position.z += heading.z * move
		position = _resolve(position, colliders)
		travel -= move
		if move < distance:
			break
	if not route.is_empty() and Vector3(route[0].x - position.x, 0, route[0].z - position.z).length() <= 0.18:
		route.pop_front()

func _resolve(point: Vector3, colliders: Array) -> Vector3:
	point.x = clampf(point.x, lo, hi)
	point.z = clampf(point.z, lo, hi)
	for pass_index in range(2):
		for rect in colliders:
			var r: Rect2 = rect
			var nearest := Vector2(clampf(point.x, r.position.x, r.end.x), clampf(point.z, r.position.y, r.end.y))
			var offset := Vector2(point.x, point.z) - nearest
			var distance := offset.length()
			if distance >= radius:
				continue
			if distance > 0.0001:
				var pushed := nearest + offset / distance * radius
				point.x = pushed.x
				point.z = pushed.y
			else:
				# Centre inside the rect: leave through the nearest face.
				var left := point.x - r.position.x
				var right := r.end.x - point.x
				var top := point.z - r.position.y
				var bottom := r.end.y - point.z
				var least := minf(minf(left, right), minf(top, bottom))
				if least == left:
					point.x = r.position.x - radius
				elif least == right:
					point.x = r.end.x + radius
				elif least == top:
					point.z = r.position.y - radius
				else:
					point.z = r.end.y + radius
	return point
