extends RefCounted
## One small shared effect: a puff of particles. Used for dust, wood chips, stone chips and hit puffs.
## CPU particles work on every renderer (Compatibility / mobile). Each puff frees itself.
const DUST := Color("#a69a7c")
const CHIPS_WOOD := Color("#b48a5a")
const CHIPS_STONE := Color("#8a8a84")
const HIT := Color("#d8d2c0")
static var _mesh: Mesh
static var _mat: Material

static func box_mesh() -> Mesh:
	if _mesh == null:
		_mesh = BoxMesh.new()
		(_mesh as BoxMesh).size = Vector3.ONE
	return _mesh

static func material() -> Material:
	if _mat == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat = m
	return _mat

static func puff(parent: Node, pos: Vector3, color: Color, amount: int = 6, size: float = 0.05, speed: float = 0.8, life: float = 0.5) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.9
	p.mesh = box_mesh()
	p.material_override = material()
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -2.5, 0)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
