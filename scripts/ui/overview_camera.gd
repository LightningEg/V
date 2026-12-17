extends RefCounted
## Follow-cam stays the default. The overview map is an optional free orthographic
## view (pan, zoom, tap to select) unlocked after `camera.overview_unlock_seconds`
## of sim time. Pinching in past the minimum size, moving the hero, or tapping the
## hero snaps back. Pure input/state logic; the world applies it to the Camera3D.
## Master 6.11: the follow view is a perspective camera (scripts/world/camera_rig.gd) that
## eases up into this orthographic, straight-down map; `size` is the map's width in metres
## and `follow_size` the ground width the follow view shows at the hero (kept by the rig).
var active := false
var focus := Vector3.ZERO
var size := 30.0
var follow_size := 13.2
var cfg: Dictionary = {}
## Stage 2: extra zoom-out room (m) for the frontier ring once its release opens (0 in R1).
var extra_max_size := 0.0
var _touches: Dictionary = {}
var _pinch_last := 0.0
var _drag_origin := Vector2.ZERO
var _dragging := false

func configure(camera_config: Dictionary, base_size: float) -> void:
	cfg = camera_config
	follow_size = base_size
	size = float(cfg["overview_size"])

func unlocked(sim_seconds: float) -> bool:
	return sim_seconds >= float(cfg["overview_unlock_seconds"])

func enter(hero_position: Vector3) -> void:
	active = true
	focus = Vector3(hero_position.x, 0.0, hero_position.z)
	size = clampf(size, float(cfg["overview_min_size"]), max_size())

func leave() -> void:
	active = false
	_touches.clear()
	_dragging = false

## Zoom by a factor (>1 zooms in). Zooming in past the minimum leaves overview.
func zoom(factor: float) -> void:
	if not active or factor <= 0.0:
		return
	var next := size / factor
	if next < float(cfg["overview_min_size"]) - 0.001 and factor > 1.0 and size <= float(cfg["overview_min_size"]) + 0.001:
		leave()
		return
	size = clampf(next, float(cfg["overview_min_size"]), max_size())

## The widest the map zooms out to (the data bound, plus the frontier ring once it is open).
func max_size() -> float:
	return float(cfg["overview_max_size"]) + extra_max_size

func pan(world_delta: Vector3) -> void:
	if active:
		focus += Vector3(world_delta.x, 0.0, world_delta.z)

## Ground width to show: the map's ortho size, or the follow view's width at the hero.
func view_size() -> float:
	return size if active else follow_size

## Track two touches for pinch. Returns a zoom factor (1.0 when none).
func touch_event(event: InputEvent) -> float:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_pinch_last = 0.0
		if _touches.size() == 2:
			var points: Array = _touches.values()
			_pinch_last = (points[0] as Vector2).distance_to(points[1])
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index] = event.position
		if _touches.size() == 2 and _pinch_last > 1.0:
			var points: Array = _touches.values()
			var now: float = (points[0] as Vector2).distance_to(points[1])
			var factor := now / _pinch_last
			_pinch_last = now
			return factor
	return 1.0

func pinching() -> bool:
	return _touches.size() >= 2
