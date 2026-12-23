extends RefCounted
## Master 6.11 camera rig. Follow mode: perspective, FOV 38 deg (horizontal, the camera keeps
## the width on a portrait phone), ~50 deg pitch, 14.5 m from the hero, yaw 0 so screen-up is
## world -Z (the joystick stays screen-relative). The look point sits `focus_ahead` m in front
## of the hero so he stands a little below screen centre, clear of the HUD bars and the
## joystick. A small, smoothed lead in the walking direction; zoom (distance) eases over
## `zoom_ease_seconds`. Overview: blend pitch to straight down and the distance to the height
## whose view matches the overview width, then flip to the orthographic top-down map at the
## top (no pop on the ground plane). Pure view state: it never touches the sim.
## The orthographic map camera hovers this high above the ground (any height above the roofs works).
const OVERVIEW_HEIGHT := 90.0
## Near/far planes. The follow view's top edge meets the ground ~30-45 m away, the widest overview
## blend (the whole valley) sits ~195 m up and the map camera at 90 m, so 230 m covers every pose with a tight depth range
## (GL Compatibility depth precision on phones). At the default 50 deg pitch the top screen edge looks
## 12-19 deg below the horizon on portrait phones, so the horizon is never in frame.
const NEAR := 0.2
const FAR := 230.0

var fov := 38.0
var pitch := 50.0
## Wanted follow distance (zoom target) and its bounds.
var distance := 14.5
var distance_min := 9.0
var distance_max := 18.0
var focus_ahead := 1.3
var lead_metres := 1.0
var ease_seconds := 0.2
var transition_seconds := 0.35
var move_speed := 5.0

## Live, eased state.
var view_distance := 14.5
var lead := Vector3.ZERO
## 0 = follow, 1 = overview; advances linearly and is shaped with smoothstep.
var blend := 0.0
var ov_focus := Vector3.ZERO
var ov_size := 30.0
## Leaning toward a fight and pulling back a little (fight_camera.gd).
const FightCamera := preload("res://scripts/world/fight_camera.gd")
var fight := FightCamera.new()

func configure(cam: Dictionary, player_speed: float) -> void:
	fov = float(cam.get("fov", 38.0))
	var height := float(cam.get("height", 14.0))
	var back := float(cam.get("offset_z", 14.0))
	pitch = float(cam.get("pitch", rad_to_deg(atan2(height, back))))
	distance = float(cam.get("distance", Vector2(back, height).length()))
	distance_min = float(cam.get("distance_min", distance * 0.7))
	distance_max = float(cam.get("distance_max", distance * 1.4))
	focus_ahead = float(cam.get("focus_ahead", 1.3))
	lead_metres = float(cam.get("lead", 1.0))
	ease_seconds = float(cam.get("zoom_ease_seconds", 0.2))
	transition_seconds = float(cam.get("transition_seconds", 0.35))
	move_speed = maxf(player_speed, 0.1)
	ov_size = float(cam.get("overview_size", 30.0))
	view_distance = distance

## Follow camera position relative to the hero at a given distance (no lead).
func follow_offset(dist: float) -> Vector3:
	var p := deg_to_rad(pitch)
	return Vector3(0.0, sin(p), cos(p)) * dist + Vector3(0.0, 0.0, -focus_ahead)

## Ground width the follow view shows at the hero (KEEP_WIDTH horizontal FOV).
func follow_width(dist: float = -1.0) -> float:
	return 2.0 * (view_distance if dist < 0.0 else dist) * tan(deg_to_rad(fov) * 0.5)

## Perspective distance whose view of the ground is as wide as an orthographic size.
func overview_distance(size: float) -> float:
	return size / (2.0 * tan(deg_to_rad(fov) * 0.5))

func at_farthest() -> bool:
	return distance >= distance_max - 0.001

## Follow zoom by a factor (>1 zooms in). Returns true when the player asks to go farther
## than the farthest follow distance: the caller switches to the overview map.
func zoom(factor: float) -> bool:
	if factor <= 0.0 or is_equal_approx(factor, 1.0):
		return false
	var pulled := fight.take_over()
	distance = clampf(distance + pulled, distance_min, distance_max)
	view_distance += pulled
	if factor < 1.0 and at_farthest():
		return true
	distance = clampf(distance / factor, distance_min, distance_max)
	return false

## Advance the eased state. delta < 0 settles everything at once.
func step(delta: float, hero_velocity: Vector3, overview_active: bool, overview_focus: Vector3, overview_size: float) -> void:
	var snap := delta < 0.0
	var k := 1.0 if snap else 1.0 - exp(-delta * 3.0 / maxf(ease_seconds, 0.01))
	view_distance = lerpf(view_distance, distance, k)
	var planar := Vector3(hero_velocity.x, 0.0, hero_velocity.z)
	var lead_target := Vector3.ZERO
	if not overview_active and planar.length() > 0.05:
		lead_target = planar.normalized() * lead_metres * clampf(planar.length() / move_speed, 0.0, 1.0)
	lead = lead_target if snap else lead.lerp(lead_target, 1.0 - exp(-delta * 2.5))
	var wanted_blend := 1.0 if overview_active else 0.0
	if overview_active:
		var focus := Vector3(overview_focus.x, 0.0, overview_focus.z)
		if snap or blend <= 0.0:
			ov_focus = focus
			ov_size = overview_size
		else:
			ov_focus = ov_focus.lerp(focus, 1.0 - exp(-12.0 * delta))
			ov_size = lerpf(ov_size, overview_size, k)
	fight.step(maxf(delta, 0.0), distance)
	blend = wanted_blend if snap else move_toward(blend, wanted_blend, delta / maxf(transition_seconds, 0.01))

func in_overview_projection() -> bool:
	return blend >= 1.0

## Apply the current pose to the camera. hero_view is the hero's drawn position.
func apply(camera: Camera3D, hero_view: Vector3) -> void:
	camera.near = NEAR
	camera.far = FAR
	if in_overview_projection():
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = ov_size
		camera.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), ov_focus + Vector3.UP * OVERVIEW_HEIGHT)
		return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = fov
	var s := smoothstep(0.0, 1.0, blend)
	var pivot := (hero_view + lead + fight.lean + Vector3(0.0, 0.0, -focus_ahead)).lerp(ov_focus, s)
	var p := deg_to_rad(lerpf(pitch, 90.0, s))
	var d := exp(lerpf(log(maxf(view_distance + fight.pull, 0.1)), log(maxf(overview_distance(ov_size), 0.1)), s))
	var basis := Basis(Vector3.RIGHT, -p)
	camera.transform = Transform3D(basis, pivot + basis.z * d)
