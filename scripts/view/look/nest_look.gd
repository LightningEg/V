extends RefCounted
## Nests (owner, 2026-12-22: item 4, beauty): each of the four has its own place instead of a grey plate with six
## boxes. View only. Everything stands 2.7 m or more from the middle, where the infected and the Guards are.
## One mesh, one glowing mesh and a soft patch of spoiled ground per nest.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Baked = preload("res://scripts/view/baked.gd")
const Props := preload("res://scripts/view/look/world_props.gd")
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
	var body := MeshInstance3D.new()
	body.name = "NestMesh"
	body.mesh = Baked.mesh("nest_%d" % kind, draw.bind(kind))
	body.material_override = MeshKit.material()
	load("res://scripts/view/building_model.gd").of_land(body)
	body.position = c
	root.add_child(body)

static func draw(kind: int) -> Mesh:
	var k := MeshKit.new()
	match kind:
		0:
			_rotwood(k)
		1:
			_ashpit(k)
		2:
			_hollow(k)
		_:
			_blight(k)
	return k.commit()

static func _at(angle: float, radius: float, y: float = 0.0) -> Vector3:
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)

static func _dead_tree(k: MeshKit, p: Vector3, height: float, color: Color) -> void:
	var top := p + Vector3(0.12 * height, height, 0.05 * height)
	Round.tube(k, [p, p.lerp(top, 0.5) + Vector3(-0.12, 0, 0.05), top], 0.15, color, 7)
	Round.lathe(k, Things.turned(p), [[0.36, 0.0], [0.22, 0.15], [0.14, 0.45], [0.0, 0.5]], color.darkened(0.08), 8)
	for i in 4:
		var from := p.lerp(top, 0.45 + 0.15 * i)
		var out := _at(1.7 * i + p.x, 0.75 - 0.08 * i, 0.5)
		Round.lathe(k, Round.along(from, out), [[0.075, 0.0], [0.05, 0.5], [0.0, 0.95 - 0.1 * i]], color.lightened(0.05 * i), 6)

## Rotten trunks, dead trees and mushrooms that shine.
static func _rotwood(k: MeshKit) -> void:
	var dead := Round.paint("#8a7462")
	var cut := Round.paint("#c9ab7c")
	for row in [[3.6, 3.5, 0.36, 3.3, 0.9, 0.36], [3.75, 3.8, 0.27, 2.2, 0.5, 0.94], [0.35, 3.7, 0.33, 2.6, 1.4, 0.33]]:
		var mid := _at(row[0], row[1], row[5])
		var d := _at(-row[4], row[3] * 0.5)
		Round.trunk(k, mid - d, mid + d, row[2], dead, cut, 10)
	_dead_tree(k, _at(4.9, 3.9), 3.2, dead)
	_dead_tree(k, _at(5.8, 4.2), 2.5, dead.darkened(0.12))
	_dead_tree(k, _at(2.5, 4.3), 2.2, dead)
	for i in 14:
		var p := _at(0.1 + 0.45 * i, 2.9 + 0.35 * float(i % 4))
		var s := 0.85 + 0.3 * float(i % 3)
		var cap := Things.lamp("#b4e05a", 0.55) if i % 3 else Things.lamp("#f0c040", 0.55)
		Round.lathe(k, Things.turned(p), [[0.08 * s, 0.0], [0.05 * s, 0.2 * s], [0.06 * s, 0.32 * s], [0.0, 0.33 * s]], Round.paint("#f0e6cf"), 6)
		Round.lathe(k, Things.turned(p + Vector3(0, 0.26 * s, 0)), [[0.0, 0.04], [0.22 * s, 0.0], [0.24 * s, 0.05 * s], [0.15 * s, 0.17 * s], [0.0, 0.22 * s]], cap, 8)

## Burnt tents, poles and heaps of ash that still glow.
static func _ashpit(k: MeshKit) -> void:
	var coal := Round.paint("#4c4644")
	var ash := Round.paint("#a39a90")
	for spot in [[3.9, 3.8, 0.5], [5.4, 3.9, -0.4]]:
		Things.tent(k, _at(spot[0], spot[1]), Vector3(1.9, 1.4, 1.7), Round.paint("#8a7260"), coal, spot[2], 4)
	for i in 6:
		var p := _at(0.2 + 1.05 * i, 3.1 + 0.4 * float(i % 2))
		Round.pile(k, p, Vector2(0.62, 0.55), 0.36, ash if i % 2 else coal, ash.lightened(0.1) if i % 2 else coal, i, 0.2, 10, 4)
		Things.ball(k, p + Vector3(0.05, 0.33, 0.05), 0.13, Things.lamp("#ff7a2a", 1.0), 7, 4)
		Things.ball(k, p + Vector3(-0.22, 0.2, 0.18), 0.09, Things.lamp("#ffb03a", 1.0), 6, 4)
	for i in 5:
		var p := _at(0.8 + 1.2 * i, 4.1)
		Round.lathe(k, Things.turned(p, 0.0, 0.0, 0.12 * float(i % 3 - 1)), [[0.12, 0.0], [0.09, 1.1], [0.0, 1.6]], [coal, coal, Things.lamp("#ff7a2a", 0.6)], 7)
	var at := _at(1.9, 3.3)
	Round.barrel(k, Things.turned(at), 0.3, 0.82, Round.paint("#b8553b"), coal)
	Things.flame(k, at + Vector3(0, 0.78, 0), 0.24, 0.7)

## A wrecked car, tyres, drums and a torn fence.
static func _hollow(k: MeshKit) -> void:
	var rust := Round.paint("#c8703f")
	var dark := Round.paint("#3a3f44")
	var glass := Round.paint("#6f96a8")
	var steel := Round.paint("#9aa6ab")
	k.frame = Transform3D(Basis(Vector3.UP, 0.45), _at(4.4, 3.8))
	Round.block(k, Vector3(0, 0.56, 0), Vector3(2.8, 0.52, 1.25), 0.2, rust)
	Round.block(k, Vector3(-0.2, 1.0, 0), Vector3(1.45, 0.56, 1.08), 0.2, rust.darkened(0.1))
	Round.block(k, Vector3(-0.2, 1.02, 0), Vector3(1.1, 0.34, 1.14), 0.08, glass)
	Round.block(k, Vector3(-0.2, 1.02, 0), Vector3(1.51, 0.32, 0.86), 0.08, glass)
	Round.box(k, Things.turned(Vector3(1.0, 1.08, 0), 0.0, 0.0, 0.6), Vector3(0.85, 0.08, 1.12), 0.035, rust.lightened(0.1))
	for sx in [-0.85, 0.85]:
		for sz in [-0.6, 0.6]:
			if sx < 0.0 or sz > 0.0:
				Round.tyre(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx, 0.3, sz)), 0.31, 0.2, dark, steel)
	for sz in [-0.4, 0.4]:
		Things.ball(k, Vector3(1.38, 0.6, sz), 0.12, Things.lamp("#ffe08a", 0.8 if sz > 0.0 else 0.1), 7, 5)
	k.frame = Transform3D.IDENTITY
	for i in 3:
		Round.tyre(k, Things.turned(_at(0.3, 3.4, 0.12 + 0.23 * i) + Vector3(0.04 * i, 0, 0), i), 0.38, 0.22, dark.lightened(0.04 * i), Color(0, 0, 0, 0))
	Round.tyre(k, Things.turned(_at(0.68, 3.8, 0.34), 0.3, 0.0, 1.25), 0.38, 0.22, dark, Color(0, 0, 0, 0))
	for row in [[2.2, 3.5, "#5a8a7a"], [2.42, 3.75, "#b8402f"]]:
		Round.barrel(k, Things.turned(_at(row[0], row[1])), 0.3, 0.82, Round.paint(row[2]), Round.paint(row[2]).darkened(0.2))
	Round.barrel(k, Things.turned(_at(1.8, 3.8, 0.3), 0.6, PI * 0.5), 0.3, 0.82, Round.paint("#e0b040"), Round.paint("#b08a30"))
	for i in 6:
		var a := 2.9 + 0.2 * float(i)
		var post := _at(a, 4.3)
		Round.beam(k, post, post + Vector3(0.1 * (i % 2), 1.1 + 0.15 * float(i % 2), 0), 0.06, steel, 6)
		if i % 3 != 2:
			for y in [0.45, 0.85]:
				Round.beam(k, post + Vector3(0, y, 0), _at(a + 0.2, 4.3, y - 0.1 * (i % 2)), 0.035, steel.darkened(0.15), 5)

## Swollen pods, old ribs and purple roots.
static func _blight(k: MeshKit) -> void:
	var skin := Round.paint("#8a5f9a")
	var bone := Round.paint("#f0e6cf")
	for i in 8:
		var s := 0.8 + 0.22 * float(i % 3)
		var glow := Things.lamp("#e07af0", 0.8) if i % 2 else Things.lamp("#a8e85a", 0.8)
		Round.lathe(k, Things.turned(_at(0.35 + 0.78 * i, 3.2 + 0.45 * float(i % 3)), i), [[0.3 * s, 0.0], [0.5 * s, 0.25 * s], [0.52 * s, 0.5 * s], [0.34 * s, 0.86 * s], [0.24 * s, 0.94 * s], [0.18 * s, 0.9 * s], [0.0, 0.98 * s]], [skin.darkened(0.2), skin, skin, skin.lightened(0.12), skin.lightened(0.2), glow, glow], 11)
	for i in 4:
		for side in [-1.0, 1.0]:
			var foot := _at(4.6, 4.0) + Basis(Vector3.UP, 0.4) * Vector3(0.75 * side, 0.0, -0.9 + 0.6 * i)
			var tip := _at(4.6, 4.0) + Basis(Vector3.UP, 0.4) * Vector3(0.12 * side, 1.35 - 0.12 * i, -0.9 + 0.6 * i)
			Round.tube(k, [foot, foot.lerp(tip, 0.55) + Vector3(0.28 * side, 0.18, 0), tip], 0.075, bone, 6)
	for i in 7:
		var a := 0.9 * float(i)
		Round.tube(k, [_at(a - 0.25, 2.8, 0.0), _at(a - 0.08, 2.95, 0.16), _at(a + 0.1, 2.85, 0.1), _at(a + 0.26, 3.1, 0.0)], 0.1, skin.darkened(0.25), 6)
	_dead_tree(k, _at(5.7, 4.2), 2.8, Round.paint("#6f5a70"))
