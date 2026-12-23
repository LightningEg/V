extends Node3D
## HQ after it was overrun: it caves in, lies there in pieces and smokes until it is mended, then stands up again.
## View only: the collider, the pad and every rule stay. Two ruins (the camp and the concrete post), each one mesh
## from the same parts and colours as the whole HQ, made when first needed.
const HqLook := preload("res://scripts/view/look/hq_look.gd")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const MachineLife := preload("res://scripts/view/look/machine_life.gd")
const Fx := preload("res://scripts/view/look/fx.gd")
const DUST := Color("#a69a7c")
const SMOKE := {"colour": Color(0.24, 0.23, 0.23, 0.75), "amount": 16, "size": 0.62, "speed": 1.25, "life": 3.0, "gravity": Vector3(0.35, 0.3, 0.0), "spread": 12.0, "top": true}
const SOOT := Color("#3b3733")
const MIDDLE := Vector3(0, 0, -2)
const SHAKE := 0.35
const CAVE := 0.75
const RISE := 0.45
## What is shown: the whole HQ, a ruin, or on the way from one to the other.
enum {WHOLE, FALLING, DOWN, RISING}
var state := WHOLE
var world
var _level := 0
var _time := 0.0
var _ruins: Dictionary = {} # camp or post -> its node
var _smoke: CPUParticles3D
## The parts of the whole HQ: [node, its own transform].
var _parts: Array = []

func setup(owner_world) -> void:
	world = owner_world
	name = "HQRuin"

## Every HUD tick and after a load. `now`: no falling and no rising, only how it is.
func show_as(down: bool, level: int, now: bool = false) -> void:
	if _level != level:
		_level = level
		if state != WHOLE:
			_show_ruin(_ruin().visible)
	if state == WHOLE:
		HqLook.apply(world, level)
	if now:
		_settle(DOWN if down else WHOLE)
		if down:
			_smoke.preprocess = _smoke.lifetime # it smokes already
			_smoke.restart()
			_smoke.preprocess = 0.0
	elif down and state in [WHOLE, RISING]:
		_settle(WHOLE)
		_begin(FALLING)
	elif not down and state == DOWN:
		_settle(WHOLE)
		_begin(RISING)
		_dust(14, 1.6)

## Overrun again before it was mended.
func struck() -> void:
	world.sound.feedback("boom")
	_dust(16, 3.0)

func _begin(what: int) -> void:
	state = what
	_time = 0.0
	_parts = []
	var body: Node = world.get_node_or_null("HQ")
	var nodes: Array = body.get_children().filter(func(n): return n is MeshInstance3D) if body != null else []
	for path in ["HQRoof", "HQDetails", HqLook.ROOT + "/L1", HqLook.ROOT + "/L2", HqLook.ROOT + "/L3"]:
		nodes.append(world.get_node_or_null(path))
	for node in nodes:
		if node != null and node.visible:
			_parts.append([node, node.transform])
	_pose()

## Every frame.
func tick(delta: float) -> void:
	if state != FALLING and state != RISING:
		return
	var before := _time
	_time += delta
	if state == FALLING:
		if before < SHAKE and _time >= SHAKE:
			world.sound.feedback("boom")
			world.camera_kick(0.22)
			_dust(16, 3.0)
		var half := SHAKE + CAVE * 0.55
		if before < half and _time >= half:
			_show_ruin(true)
			_dust(18, 2.2)
		if _time >= SHAKE + CAVE:
			_settle(DOWN)
			return
	elif _time >= RISE:
		_settle(WHOLE)
		return
	_pose()

func _pose() -> void:
	var pose := Transform3D.IDENTITY
	if state == FALLING:
		var early := clampf(_time / SHAKE, 0.0, 1.0)
		var u := clampf((_time - SHAKE) / CAVE, 0.0, 1.0)
		var shake := sin(_time * 70.0) * 0.045 * early * (1.0 - u)
		# The roof goes first and to one side, then everything follows it down.
		pose = Transform3D(Basis(Vector3(0.35, 0, 1).normalized(), u * u * 0.2).scaled(Vector3(1.0 + 0.06 * u, 1.0 - 0.55 * u * u, 1.0 + 0.06 * u)), Vector3(shake, -2.4 * u * u, shake * 0.6))
	else:
		var u := clampf(_time / RISE, 0.0, 1.0)
		var grown := 1.0 + 2.2 * pow(u - 1.0, 3.0) + 1.2 * pow(u - 1.0, 2.0) # past full height, then back
		pose.basis = Basis.from_scale(Vector3(1.0, maxf(0.05, grown), 1.0))
	var whole := Transform3D(Basis(), MIDDLE) * pose * Transform3D(Basis(), -MIDDLE)
	for row in _parts:
		var under: Transform3D = (row[0].get_parent() as Node3D).global_transform
		row[0].transform = under.affine_inverse() * whole * under * row[1]

func _settle(what: int) -> void:
	for row in _parts:
		row[0].transform = row[1]
	_parts = []
	state = what
	_show_ruin(what == DOWN)
	world.set_meta("hq_level", -1)
	HqLook.apply(world, _level)
	if what == DOWN:
		var body: Node = world.get_node_or_null("HQ")
		for child in body.get_children():
			if child is MeshInstance3D:
				child.visible = false
		for path in ["HQRoof", "HQDetails", HqLook.ROOT + "/L1", HqLook.ROOT + "/L2", HqLook.ROOT + "/L3"]:
			world.get_node(path).visible = false

func _dust(amount: int, speed: float) -> void:
	for i in 5:
		Fx.puff(self, Vector3(sin(i * 1.26) * 1.9, 0.5 + 0.35 * float(i % 2), -2.0 + cos(i * 1.26) * 1.5), DUST, amount, 0.26, speed, 1.1)

# --- the ruins --------------------------------------------------------------------------------------
func _show_ruin(on: bool) -> void:
	for key in _ruins:
		_ruins[key].visible = false
	if on:
		_ruin().visible = true
	if _smoke == null and on:
		_smoke = MachineLife._make(SMOKE)
		_smoke.name = "Smoke"
		_smoke.position = Vector3(0.5, 0.9, -2.3)
		_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_smoke.emission_box_extents = Vector3(0.6, 0.1, 0.4)
		add_child(_smoke)
	if _smoke != null:
		_smoke.emitting = on

func _ruin() -> Node3D:
	var key := "camp" if _level <= 1 else "post"
	if not _ruins.has(key):
		var node := Node3D.new()
		node.name = "Ruin_" + key
		node.visible = false
		add_child(node)
		if key == "camp":
			_camp(node)
		else:
			_post(node)
		_ruins[key] = node
	return _ruins[key]

static func _turned(at: Vector3, yaw: float, pitch: float, roll: float) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), at)

## Glowing bits between the pieces: they carry the ruin at night.
static func _embers(parent: Node3D, places: Array) -> void:
	var g := MeshKit.new()
	for i in places.size():
		g.block(places[i], Vector3(0.2, 0.07, 0.13) * (1.0 + 0.3 * float(i % 3)), Color("#ff8a3c") if i % 2 == 0 else Color("#ffb454"), 0.7 * i)
	parent.add_child(g.instance("Embers", true))

## The camp: posts snapped off, the canvas down over the deck, table and crates thrown about.
static func _camp(parent: Node3D) -> void:
	var k := MeshKit.new()
	var burnt := HqLook.WOOD_DARK.lerp(SOOT, 0.55)
	k.block(Vector3(0, 0.08, -2), Vector3(4.2, 0.16, 3.2), burnt)
	for row in [[-1.9, -0.65, 0.7], [1.9, -0.65, 1.25], [-1.9, -3.35, 1.5], [1.9, -3.35, 0.55]]:
		k.post(Vector3(row[0], 0.16, row[1]), 0.1, row[2], HqLook.WOOD)
	# What stands of the plank walls.
	for i in 3:
		var shade: Color = (HqLook.PLANK if i % 2 == 0 else HqLook.PLANK.darkened(0.12)).lerp(SOOT, 0.12 * i)
		k.block(Vector3(-0.95 - 0.25 * i, 0.38 + 0.3 * i, -3.35), Vector3(1.8 - 0.5 * i, 0.27, 0.1), shade)
	k.block(Vector3(1.9, 0.38, -2.3), Vector3(0.1, 0.27, 2.0), HqLook.PLANK.darkened(0.2))
	k.box(_turned(Vector3(1.3, 0.35, -3.6), 0.2, -0.9, 0.05), Vector3(1.4, 0.27, 0.1), HqLook.PLANK.darkened(0.12))
	# The canvas: one half hangs from the back posts, the other lies over the table.
	k.box(_turned(Vector3(-0.85, 0.95, -2.35), 0.12, 0.42, 0.2), Vector3(2.5, 0.07, 2.1), HqLook.CANVAS.lerp(SOOT, 0.3))
	k.box(_turned(Vector3(1.0, 0.62, -1.75), -0.22, 0.2, -0.24), Vector3(2.1, 0.07, 2.2), HqLook.CANVAS.lerp(SOOT, 0.55))
	k.box(_turned(Vector3(-0.1, 0.3, -0.45), 0.1, 0.06, 0.0), Vector3(2.4, 0.06, 0.8), HqLook.CANVAS_LIGHT.lerp(SOOT, 0.3))
	# Burnt through: dark holes on the canvas.
	k.box(_turned(Vector3(-0.35, 1.13, -2.45), 0.5, 0.42, 0.2), Vector3(0.75, 0.05, 0.6), SOOT)
	k.box(_turned(Vector3(1.2, 0.68, -1.45), 0.15, 0.2, -0.24), Vector3(0.8, 0.05, 0.65), SOOT)
	k.box(_turned(Vector3(0.25, 1.02, -2.2), 0.5, 0.0, 0.3), Vector3(4.0, 0.15, 0.15), burnt)
	k.box(_turned(Vector3(-0.9, 0.5, -0.7), -0.55, 0.0, -0.16), Vector3(2.2, 0.13, 0.13), HqLook.WOOD)
	k.box(_turned(Vector3(0.9, 0.3, -0.1), 0.35, 0.5, 0.0), Vector3(1.3, 0.08, 0.6), HqLook.PLANK)
	k.box(_turned(Vector3(1.6, 0.17, 0.45), 0.9, 0.0, 0.5), Vector3(0.48, 0.28, 0.32), HqLook.OLIVE.darkened(0.35))
	_scattered(k, HqLook.PLANK, HqLook.WOOD_DARK)
	# The flag came down with its pole.
	k.box(_turned(Vector3(2.5, 0.75, -2.3), 1.25, 0.0, 0.38), Vector3(3.4, 0.09, 0.09), HqLook.WOOD)
	k.box(_turned(Vector3(2.95, 0.12, -0.75), 0.4, 0.0, 0.05), Vector3(0.62, 0.04, 0.4), HqLook.CANVAS_LIGHT)
	k.box(_turned(Vector3(2.95, 0.15, -0.75), 0.4, 0.0, 0.05), Vector3(0.62, 0.04, 0.12), HqLook.RUST)
	parent.add_child(k.instance("CampRuin"))
	_embers(parent, [Vector3(0.1, 0.22, -1.2), Vector3(-1.5, 0.2, -1.0), Vector3(1.6, 0.2, -2.9), Vector3(0.35, 0.2, -2.95)])

## The concrete post: broken walls, the roof caved in between them in two pieces, rubble and bent steel.
static func _post(parent: Node3D) -> void:
	var k := MeshKit.new()
	var wall := HqLook.CONCRETE
	k.block(Vector3(0, 0.06, -2), Vector3(4.2, 0.12, 3.2), SOOT)
	# Back wall, left and right side, the front beside the door: every piece as high as it broke.
	var i := 0
	for high in [1.95, 1.6, 0.95, 1.3, 1.75]:
		k.block(Vector3(-1.6 + 0.8 * i, high * 0.5, -3.4), Vector3(0.8, high, 0.2), wall.darkened(0.04 * (i % 2)))
		i += 1
	i = 0
	for high in [1.7, 1.15, 0.6]:
		k.block(Vector3(-1.9, high * 0.5, -2.85 + 0.9 * i), Vector3(0.2, high, 0.9), wall.darkened(0.08 + 0.04 * (i % 2)))
		i += 1
	i = 0
	for high in [1.45, 0.7, 0.95]:
		k.block(Vector3(1.9, high * 0.5, -2.85 + 0.9 * i), Vector3(0.2, high, 0.9), wall.darkened(0.08 + 0.04 * (i % 2)))
		i += 1
	k.block(Vector3(-1.45, 0.5, -0.55), Vector3(0.9, 1.0, 0.2), wall)
	k.block(Vector3(-0.85, 0.24, -0.55), Vector3(0.4, 0.48, 0.2), wall.darkened(0.06))
	k.block(Vector3(1.5, 0.36, -0.55), Vector3(0.8, 0.72, 0.2), wall)
	k.block(Vector3(-1.75, 0.6, -0.42), Vector3(0.24, 1.2, 0.11), Color("#809080"))
	# The roof.
	k.box(_turned(Vector3(-0.95, 1.0, -2.05), 0.08, 0.1, -0.55), Vector3(2.2, 0.2, 2.7), HqLook.BLUEGREY.lerp(SOOT, 0.25))
	k.box(_turned(Vector3(0.95, 0.72, -1.95), -0.14, 0.16, 0.42), Vector3(2.1, 0.2, 2.5), HqLook.BLUEGREY.lerp(SOOT, 0.5))
	k.box(_turned(Vector3(-0.6, 1.03, -2.0), 0.08, 0.1, -0.55), Vector3(0.6, 0.08, 0.9), Color("#3b535c"))
	k.box(_turned(Vector3(1.2, 0.98, -1.7), -0.14, 0.16, 0.42), Vector3(0.6, 0.08, 0.9), Color("#3b535c"))
	# The door, the awning and the mast on the ground in front.
	k.box(_turned(Vector3(0.25, 0.14, 0.15), 0.35, -1.45, 0.0), Vector3(0.93, 1.58, 0.07), Color("#243330"))
	k.box(_turned(Vector3(-1.0, 0.2, 0.05), -0.4, 0.3, 0.12), Vector3(1.6, 0.1, 0.5), Color("#46594e"))
	k.box(_turned(Vector3(2.5, 0.55, -1.7), 1.15, 0.0, 0.3), Vector3(3.2, 0.09, 0.09), HqLook.STEEL)
	k.box(_turned(Vector3(2.75, 0.45, -1.15), 0.4, 0.3, 0.2), Vector3(0.6, 0.05, 0.05), HqLook.STEEL.darkened(0.2))
	for bar in [Vector3(-1.2, 2.0, -3.4), Vector3(0.8, 1.45, -3.4), Vector3(-1.9, 1.3, -1.9)]:
		k.box(_turned(bar, 0.3, 0.2, 0.35), Vector3(0.04, 0.5, 0.04), HqLook.RUST)
	_scattered(k, wall, wall.darkened(0.25))
	parent.add_child(k.instance("PostRuin"))
	_embers(parent, [Vector3(0.05, 0.42, -1.1), Vector3(0.4, 0.2, -0.75), Vector3(-0.3, 0.2, -0.85), Vector3(1.0, 0.2, -3.0), Vector3(-1.5, 0.2, -1.2)])

## Pieces that lie about, always the same ones.
static func _scattered(k: MeshKit, color: Color, dark: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 13:
		var turn := TAU * float(i) / 13.0 + rng.randf_range(-0.2, 0.2)
		var size := rng.randf_range(0.18, 0.46)
		var at := Vector3(cos(turn) * rng.randf_range(2.1, 3.0), size * 0.3, -1.9 + sin(turn) * rng.randf_range(1.5, 2.1))
		k.box(_turned(at, rng.randf_range(0.0, 3.0), rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.3)), Vector3(size * 1.3, size * 0.7, size), color.lerp(SOOT, rng.randf_range(0.0, 0.35)) if i % 3 != 0 else dark)
