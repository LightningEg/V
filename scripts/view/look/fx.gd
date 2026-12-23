extends RefCounted
## One small shared effect: a puff of particles. Used for dust, wood chips, stone chips and hit puffs.
## CPU particles work on every renderer (Compatibility / mobile). A finished puff is kept and used again.
const DUST := Color("#a69a7c")
const CHIPS_WOOD := Color("#b48a5a")
const CHIPS_STONE := Color("#8a8a84")
const HIT := Color("#d8d2c0")
## More at the same time than this and the small ones (up to SMALL bits) are left out.
const MOST := 28
const SMALL := 5
static var _mesh: Mesh
static var _mat: Material

static func box_mesh() -> Mesh:
	if _mesh == null:
		_mesh = BoxMesh.new()
		(_mesh as BoxMesh).size = Vector3.ONE
	return _mesh

## A cloud of dust: round lumps that swell as they thin out.
static var _ball: Mesh
static var _swell: Curve
static func cloud(parent: Node, pos: Vector3, color: Color, amount: int, size: float, speed: float, life: float) -> void:
	if _ball == null:
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 7
		ball.rings = 3
		_ball = ball
		_swell = Curve.new()
		_swell.add_point(Vector2(0.0, 0.35))
		_swell.add_point(Vector2(0.35, 0.85))
		_swell.add_point(Vector2(1.0, 1.0))
	puff(parent, pos, color, amount, size, speed, life, true)

static func material() -> Material:
	if _mat == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat = m
	return _mat

## The puffs live in one node under `parent`: {idle: Array, live: int} is kept as its meta.
static func _home(parent: Node) -> Node3D:
	var home := parent.get_node_or_null("Puffs") as Node3D
	if home == null:
		home = Node3D.new()
		home.name = "Puffs"
		home.top_level = true
		home.set_meta("idle", [])
		home.set_meta("live", 0)
		parent.add_child(home)
	return home

static func puff(parent: Node, pos: Vector3, color: Color, amount: int = 6, size: float = 0.05, speed: float = 0.8, life: float = 0.5, round: bool = false) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var home := _home(parent)
	var live: int = home.get_meta("live")
	if live >= MOST and (amount <= SMALL or live >= MOST * 2):
		return
	home.set_meta("live", live + 1)
	var idle: Array = home.get_meta("idle")
	var p: CPUParticles3D = idle.pop_back() if not idle.is_empty() else _made(home)
	if p.amount != amount:
		p.amount = amount
	p.lifetime = life
	p.mesh = _ball if round else box_mesh()
	p.scale_amount_curve = _swell if round else null
	p.gravity = Vector3(0, 0.25 if round else -2.5, 0)
	p.damping_min = 1.6 if round else 0.0
	p.damping_max = 2.4 if round else 0.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	p.color_ramp.set_color(0, color)
	p.color_ramp.set_color(1, Color(color, 0.0))
	p.global_position = pos
	p.show()
	p.restart()
	p.emitting = true
	p.set_process_internal(true)

static func _made(home: Node3D) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.9
	p.mesh = box_mesh()
	p.material_override = material()
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.direction = Vector3.UP
	p.spread = 70.0
	p.gravity = Vector3(0, -2.5, 0)
	p.color_ramp = Gradient.new()
	home.add_child(p)
	p.finished.connect(func():
		p.hide()
		p.set_process_internal(false) # the engine goes on asking a hidden one in every frame
		home.set_meta("live", int(home.get_meta("live")) - 1)
		home.get_meta("idle").append(p))
	return p
