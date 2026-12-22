extends RefCounted
## Nests (owner, 2026-12-22: item 4, beauty): each of the four has its own place instead of a grey plate with six
## boxes. View only. Everything stands 2.7 m or more from the middle, where the infected and the Guards are.
## One mesh, one glowing mesh and a soft patch of spoiled ground per nest.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Props := preload("res://scripts/view/look/world_props.gd")
const CHAR := Color("#3a3432")
const DEAD := Color("#5d5048")
const GROUND := [[Color("#4b4a35"), Color("#33352a")], [Color("#57504b"), Color("#383331")], [Color("#575349"), Color("#3f3a33")], [Color("#4a3f4c"), Color("#2f2934")]]

static func build(root: Node3D, index: int, c: Vector3) -> void:
	var kind := posmod(index, 4)
	var plane := MeshInstance3D.new()
	plane.name = "NestGround"
	var pm := PlaneMesh.new()
	pm.size = Vector2(11, 11)
	plane.mesh = pm
	plane.material_override = Props._soft(GROUND[kind][0], GROUND[kind][1], 0.4, true)
	plane.position = c + Vector3(0, 0.05, 0)
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(plane)
	var k := MeshKit.new()
	var g := MeshKit.new()
	match kind:
		0:
			_rotwood(k, g)
		1:
			_ashpit(k, g)
		2:
			_hollow(k, g)
		_:
			_blight(k, g)
	var body := k.instance("NestMesh")
	body.position = c
	root.add_child(body)
	var glow := g.instance("NestGlow", true)
	glow.position = c
	root.add_child(glow)

static func _at(angle: float, radius: float, y: float = 0.0) -> Vector3:
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)

static func _dead_tree(k, p: Vector3, height: float, color: Color) -> void:
	k.cylinder(Transform3D(Basis(Vector3.BACK, 0.08), p + Vector3(0, height * 0.5, 0)), 0.2, 0.08, height, color)
	for i in 4:
		var turn := Basis(Vector3.UP, 1.7 * float(i)) * Basis(Vector3.BACK, 0.95)
		k.cylinder(Transform3D(turn, p + Vector3(0, height * (0.5 + 0.12 * i), 0) + turn * Vector3(0, 0.42, 0)), 0.07, 0.02, 0.85, color.darkened(0.06 * i), 5)

static func _barrel(k, p: Vector3, color: Color, lying: bool = false, yaw: float = 0.0) -> void:
	if lying:
		k.log_x(p + Vector3(0, 0.28, 0), 0.28, 0.8, color, yaw)
	else:
		k.post(p, 0.28, 0.8, color, 8)
		k.post(p + Vector3(0, 0.36, 0), 0.3, 0.07, color.darkened(0.25), 8)

## Rotten trunks, dead trees and pale mushrooms.
static func _rotwood(k, g) -> void:
	k.log_x(_at(3.6, 3.4, 0.34), 0.36, 3.4, DEAD, 0.9)
	k.log_x(_at(3.75, 3.7, 0.86), 0.25, 2.2, DEAD.darkened(0.12), 0.5)
	k.log_x(_at(0.35, 3.6, 0.3), 0.32, 2.6, DEAD.lightened(0.05), 1.4)
	_dead_tree(k, _at(4.9, 3.9), 3.3, DEAD)
	_dead_tree(k, _at(5.8, 4.2), 2.5, DEAD.darkened(0.1))
	_dead_tree(k, _at(2.5, 4.3), 2.2, DEAD)
	for i in 14:
		var p := _at(0.1 + 0.45 * i, 2.9 + 0.35 * float(i % 4))
		var h := 0.22 + 0.09 * float(i % 3)
		k.post(p, 0.05, h, Color("#d8d0b4"))
		g.cylinder(Transform3D(Basis(), p + Vector3(0, h + 0.06, 0)), 0.17 + 0.04 * float(i % 2), 0.02, 0.14, Color("#b7d66a") if i % 3 else Color("#e8c95c"), 7)

## Burnt tents, poles and heaps of ash that still glow.
static func _ashpit(k, g) -> void:
	for spot in [[3.9, 3.5, 0.5], [5.4, 3.6, -0.4]]:
		var p := _at(spot[0], spot[1])
		k.gable(Transform3D(Basis(Vector3.UP, spot[2]), p + Vector3(0, 0.6, 0)), Vector3(1.9, 1.2, 1.7), Color("#6b5a4d"))
		k.box(Transform3D(Basis(Vector3.UP, spot[2]) * Basis(Vector3.RIGHT, 0.2), p + Vector3(0.2, 0.75, 0.75)), Vector3(0.9, 0.7, 0.05), CHAR)
	for i in 6:
		var p := _at(0.2 + 1.05 * i, 3.1 + 0.4 * float(i % 2))
		k.cylinder(Transform3D(Basis(), p + Vector3(0, 0.16, 0)), 0.55, 0.12, 0.34, Color("#77706a") if i % 2 else CHAR, 8)
		g.cylinder(Transform3D(Basis(), p + Vector3(0, 0.35, 0)), 0.13, 0.03, 0.08, Color("#ff7a33"), 6)
	for i in 5:
		var p := _at(0.8 + 1.2 * i, 4.0)
		k.cylinder(Transform3D(Basis(Vector3.BACK, 0.12 * float(i % 3 - 1)), p + Vector3(0, 0.75, 0)), 0.09, 0.05, 1.5, CHAR, 5)
	_barrel(k, _at(1.9, 3.3), Color("#8e4a2c"))
	g.cylinder(Transform3D(Basis(), _at(1.9, 3.3, 0.98)), 0.22, 0.0, 0.5, Color("#ff9d3d"), 6)

## A wrecked car, tyres, drums and a torn fence.
static func _hollow(k, g) -> void:
	var turn := Basis(Vector3.UP, 0.45)
	var p := _at(4.4, 3.7)
	var rust := Color("#9a5b3c")
	k.box(Transform3D(turn, p + Vector3(0, 0.5, 0)), Vector3(2.7, 0.5, 1.2), rust)
	k.box(Transform3D(turn, p + turn * Vector3(-0.15, 0.95, 0)), Vector3(1.4, 0.45, 1.05), rust.darkened(0.15))
	k.box(Transform3D(turn, p + turn * Vector3(-0.15, 0.95, 0.02)), Vector3(1.15, 0.3, 1.08), Color("#2f3a40"))
	k.box(Transform3D(turn * Basis(Vector3.BACK, 0.5), p + turn * Vector3(1.05, 0.95, 0)), Vector3(0.8, 0.06, 1.1), rust.lightened(0.08))
	for x in [-0.85, 0.85]:
		k.cylinder(Transform3D(turn * Basis(Vector3.RIGHT, PI * 0.5), p + turn * Vector3(x, 0.28, 0.6)), 0.28, 0.28, 0.2, Color("#2b2b2b"), 9)
	g.box(Transform3D(turn, p + turn * Vector3(1.36, 0.55, 0.4)), Vector3(0.04, 0.14, 0.22), Color("#ffd98a"))
	for i in 3:
		k.cylinder(Transform3D(Basis(Vector3.RIGHT, 0.05 * i), _at(0.3, 3.4, 0.11 + 0.21 * i)), 0.36, 0.36, 0.2, Color("#33322f") if i % 2 else Color("#3f3d39"), 9)
	k.cylinder(Transform3D(Basis(Vector3.BACK, 1.2), _at(0.65, 3.8, 0.3)), 0.36, 0.36, 0.2, Color("#33322f"), 9)
	_barrel(k, _at(2.2, 3.5), Color("#5a6b5e"))
	_barrel(k, _at(2.45, 3.6), Color("#8e4a2c"))
	_barrel(k, _at(1.8, 3.8), Color("#b38a3e"), true, 0.6)
	for i in 6:
		var a := 2.9 + 0.2 * float(i)
		var post := _at(a, 4.3)
		k.post(post, 0.06, 1.1 + 0.15 * float(i % 2), Color("#77746b"))
		if i % 3 != 2:
			k.block((post + _at(a + 0.2, 4.3)) * 0.5 + Vector3(0, 0.8, 0), Vector3(0.06, 0.08, 0.86), Color("#8b979b"), -a - 0.1)
	k.block(_at(5.7, 3.4, 0.2), Vector3(0.9, 0.4, 0.5), Color("#6f6c66"), 0.7)

## Swollen pods, old ribs and purple roots.
static func _blight(k, g) -> void:
	var skin := Color("#6d5470")
	for i in 8:
		var p := _at(0.35 + 0.78 * i, 3.2 + 0.45 * float(i % 3))
		var s := 0.75 + 0.2 * float(i % 3)
		k.cylinder(Transform3D(Basis(), p + Vector3(0, 0.25 * s, 0)), 0.36 * s, 0.5 * s, 0.5 * s, skin, 8)
		k.cylinder(Transform3D(Basis(), p + Vector3(0, 0.72 * s, 0)), 0.5 * s, 0.2 * s, 0.45 * s, skin.lightened(0.08), 8)
		g.cylinder(Transform3D(Basis(), p + Vector3(0, 0.98 * s, 0)), 0.2 * s, 0.05, 0.1, Color("#d77be0") if i % 2 else Color("#a6e06a"), 7)
	for i in 4:
		for side in [-1.0, 1.0]:
			var lean := Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.45 * side)
			k.cylinder(Transform3D(lean, _at(4.6, 4.0) + Basis(Vector3.UP, 0.4) * Vector3(0.55 * side, 0.65, -0.9 + 0.6 * i)), 0.1, 0.04, 1.4, Color("#d6cbb0"), 5)
	for i in 7:
		var a := 0.9 * float(i)
		k.log_x(_at(a, 2.9, 0.07), 0.1, 1.5, skin.darkened(0.25), -a + 0.35)
	_dead_tree(k, _at(5.7, 4.2), 2.8, Color("#4f434f"))
