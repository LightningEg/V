extends RefCounted
## The special places of a run (data/land.json): one small landmark each. View only. One mesh for the place, one more
## where something shines, and a mark over it until it has been found or claimed. Each fits in 4 x 4 m.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Props := preload("res://scripts/view/look/world_props.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const WOOD := Color("#7d5e3e")
const WOOD_OLD := Color("#6b6152")
const ROCK := Color("#85807a")
const STONE := Color("#9b958a")
const RUST := Color("#8e4a2c")
const CANVAS := Color("#6f7350")
const GOLD := Color("#ffe4a8")
## Kind -> [height of the mark, ground colour, darker ground colour].
const LOOKS := {
	"vein": [3.0, Color("#6f6456"), Color("#4d463e")], "soil": [2.5, Color("#3b2d22"), Color("#271d16")],
	"outcrop": [3.5, Color("#7c7564"), Color("#5a5548")], "tower": [5.1, Color("#6a5c44"), Color("#4c4434")],
	"crossroads": [3.6, Color("#8b7552"), Color("#6b5a40")], "camp": [3.2, Color("#6d6043"), Color("#4f4835")],
	"foundations": [2.5, Color("#7a7466"), Color("#5a564b")], "bunker": [2.9, Color("#5b5f45"), Color("#434733")],
	"truck": [3.3, Color("#5f5342"), Color("#443c30")], "purse": [2.6, Color("#5d5a3c"), Color("#45452f")],
	"clinic": [3.5, Color("#7b7568"), Color("#5c584e")],
}
static var _disc: GradientTexture2D
static var _shared := {}

static func make(kind: String, icon: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Place_" + kind
	var look: Array = LOOKS.get(kind, LOOKS["foundations"])
	var ground := MeshInstance3D.new()
	ground.name = "PlaceGround"
	var plane := PlaneMesh.new()
	plane.size = Vector2(5.4, 5.4)
	ground.mesh = plane
	ground.material_override = Props._soft(look[1], look[2], 0.45, true)
	ground.position.y = 0.045
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ground)
	if not _shared.has(kind):
		var k := MeshKit.new()
		var g := MeshKit.new()
		_draw(kind, k, g)
		_shared[kind] = [k.commit(), g.commit() if g.count > 0 else null]
	for i in 2:
		if _shared[kind][i] != null:
			var body := MeshInstance3D.new()
			body.name = ["Body", "Shine"][i]
			body.mesh = _shared[kind][i]
			body.material_override = MeshKit.glow_material() if i == 1 else MeshKit.material()
			if i == 1:
				body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(body)
	root.add_child(_mark(icon, float(look[0])))
	return root

## A dark badge with the picture of the place, so it is seen from afar.
static func _mark(icon: String, height: float) -> Node3D:
	if _disc == null:
		_disc = GradientTexture2D.new()
		_disc.width = 64
		_disc.height = 64
		_disc.fill = GradientTexture2D.FILL_RADIAL
		_disc.fill_from = Vector2(0.5, 0.5)
		_disc.fill_to = Vector2(1.0, 0.5)
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.80, 0.84, 0.94, 1.0])
		ramp.colors = PackedColorArray([Color("#14241d"), Color("#14241d"), GOLD, GOLD, Color(GOLD, 0.0)])
		_disc.gradient = ramp
	var mark := Node3D.new()
	mark.name = "Mark"
	mark.position.y = height
	for row in [[_disc, 0.0145, 0], [Kit.texture(icon), 0.022, 1]]:
		var s := Sprite3D.new()
		s.texture = row[0]
		s.pixel_size = row[1]
		s.render_priority = row[2]
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.no_depth_test = true
		if row[2] == 1:
			s.modulate = GOLD
		mark.add_child(s)
	return mark

static func _tilt(p: Vector3, x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(x, y, z)), p)

## A rough stone: a tapered, turned prism with few sides.
static func _rock(k, p: Vector3, r: float, h: float, turn: float, color: Color, sides: int = 6) -> void:
	k.cylinder(_tilt(p + Vector3(0, h * 0.42, 0), 0.12 * sin(turn * 3.0), turn, 0.1 * cos(turn * 5.0)), r, r * 0.55, h, color, sides)

static func _draw(kind: String, k, g) -> void:
	match kind:
		"vein":
			_vein(k, g)
		"soil":
			_soil(k)
		"outcrop":
			_outcrop(k)
		"tower":
			_tower(k)
		"crossroads":
			_crossroads(k)
		"camp":
			_camp(k, g)
		"foundations":
			_foundations(k)
		"bunker":
			_bunker(k, g)
		"truck":
			_truck(k)
		"purse":
			_purse(k, g)
		"clinic":
			_clinic(k)

## Split rock with bright ore in the cracks, an old pick beside it.
static func _vein(k, g) -> void:
	_rock(k, Vector3(-0.35, 0, -0.3), 1.05, 1.5, 0.4, ROCK.darkened(0.16))
	_rock(k, Vector3(0.85, 0, -0.1), 0.75, 1.0, 1.7, ROCK.darkened(0.06))
	_rock(k, Vector3(-1.1, 0, 0.75), 0.55, 0.65, 2.6, ROCK)
	_rock(k, Vector3(0.35, 0, 0.95), 0.4, 0.42, 0.9, ROCK.lightened(0.05))
	for row in [[Vector3(-0.3, 0.75, 0.48), 0.4, 0.2, 0.7], [Vector3(0.15, 1.05, 0.12), 0.8, -0.3, 0.5], [Vector3(-0.85, 0.7, 0.2), 0.2, 0.6, 0.55], [Vector3(1.0, 0.6, 0.45), 0.5, 0.2, 0.5], [Vector3(-1.0, 0.4, 1.12), 0.6, -0.2, 0.34], [Vector3(0.4, 0.3, 1.25), 0.3, 0.5, 0.26]]:
		g.box(_tilt(row[0], row[1], row[2], row[1] + 0.5), Vector3(0.12, row[3], 0.1), Color("#ffc46b"))
		g.box(_tilt(row[0] + Vector3(0.14, -0.1, 0.0), row[1], row[2], -0.6), Vector3(0.09, row[3] * 0.6, 0.09), Color("#e58f45"))
	k.box(_tilt(Vector3(1.35, 0.5, 0.95), 0.0, 0.5, -0.5), Vector3(0.07, 1.15, 0.07), WOOD)
	k.box(_tilt(Vector3(1.6, 0.98, 0.83), 0.0, 0.5, -0.5), Vector3(0.66, 0.1, 0.1), Color("#5a5d60"))

## Dark ridges of earth with first shoots, a fork stuck in the ground.
static func _soil(k) -> void:
	for i in 5:
		var z := -1.4 + 0.7 * i
		k.gable(Transform3D(Basis(), Vector3(0, 0.13, z)), Vector3(3.4 - 0.25 * absf(i - 2), 0.26, 0.56), Color("#4a3626").darkened(0.08 * (i % 2)))
		for j in 6:
			var p := Vector3(-1.3 + 0.52 * j + 0.1 * (i % 2), 0.26, z)
			for side in [-1.0, 1.0]:
				k.box(_tilt(p + Vector3(0.05 * side, 0.09, 0), 0.0, 0.4 * j, -0.6 * side), Vector3(0.05, 0.22, 0.13), Color("#83b24a").lightened(0.04 * (j % 3)))
	k.post(Vector3(1.75, 0.1, 0.35), 0.035, 1.25, WOOD, 5)
	k.block(Vector3(1.75, 1.36, 0.35), Vector3(0.3, 0.07, 0.07), WOOD)
	k.block(Vector3(1.75, 0.3, 0.35), Vector3(0.3, 0.06, 0.06), Color("#6d7073"))

## A stepped grey crag.
static func _outcrop(k) -> void:
	_rock(k, Vector3(-0.2, 0, -0.5), 1.25, 2.1, 0.7, STONE.darkened(0.08))
	_rock(k, Vector3(0.95, 0, -0.35), 0.85, 1.45, 2.1, STONE)
	_rock(k, Vector3(-1.25, 0, 0.1), 0.75, 1.1, 1.2, STONE.lightened(0.04))
	_rock(k, Vector3(0.2, 0, 0.75), 0.8, 0.75, 0.2, STONE.darkened(0.14))
	_rock(k, Vector3(1.35, 0, 0.85), 0.42, 0.42, 2.9, STONE.lightened(0.05))
	_rock(k, Vector3(-0.95, 0, 1.2), 0.36, 0.32, 1.4, STONE)
	# Cut blocks: somebody took stone here before.
	k.block(Vector3(0.35, 0.18, 1.6), Vector3(0.62, 0.36, 0.42), STONE.lightened(0.12), 0.3)
	k.block(Vector3(-0.35, 0.16, 1.68), Vector3(0.5, 0.32, 0.4), STONE.lightened(0.08), -0.2)

## Four old legs, a torn roof, a ladder: the tower that comes with the land.
static func _tower(k) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			k.box(_tilt(Vector3(x * 0.82, 1.35, z * 0.82), 0.07 * z, 0.0, -0.07 * x), Vector3(0.17, 2.8, 0.17), WOOD_OLD)
	for side in [-1.0, 1.0]:
		k.box(_tilt(Vector3(0, 1.0, side * 0.9), 0, 0, 0.75 * side), Vector3(2.2, 0.1, 0.08), WOOD_OLD.darkened(0.15))
		k.box(_tilt(Vector3(side * 0.9, 1.0, 0), 0.75 * side, 0, 0), Vector3(0.08, 0.1, 2.2), WOOD_OLD.darkened(0.15))
	for i in 5:
		k.block(Vector3(-0.88 + 0.44 * i, 2.62, 0), Vector3(0.4, 0.1, 2.1 - 0.35 * float(i % 2)), WOOD.darkened(0.1 * (i % 2)))
	for side in [-1.0, 1.0]:
		k.block(Vector3(0, 3.1, side), Vector3(2.0, 0.1, 0.07), WOOD_OLD)
		k.block(Vector3(side, 3.1, 0), Vector3(0.07, 0.1, 2.0), WOOD_OLD)
		for z in [-1.0, 1.0]:
			k.post(Vector3(side * 0.98, 2.65, z * 0.98), 0.06, 1.15, WOOD_OLD, 5)
	k.gable(_tilt(Vector3(0.05, 4.0, 0), 0, 0, 0.06), Vector3(2.5, 0.65, 2.5), CANVAS.darkened(0.12))
	for i in 6:
		k.box(_tilt(Vector3(0, 0.3 + 0.42 * i, 1.55 - 0.1 * i), -0.23, 0, 0), Vector3(0.5, 0.06, 0.06), WOOD)
	for side in [-1.0, 1.0]:
		k.box(_tilt(Vector3(side * 0.27, 1.32, 1.3), -0.23, 0, 0), Vector3(0.07, 2.75, 0.07), WOOD)

## A signpost with four arms and a milestone where two old roads meet.
static func _crossroads(k) -> void:
	for turn in [0.35, 0.35 + PI * 0.5]:
		for i in 7:
			var b := Basis(Vector3.UP, turn)
			var p: Vector3 = b * Vector3(-1.8 + 0.6 * i, 0.05, 0.12 * sin(i * 2.4))
			k.box(Transform3D(b * Basis(Vector3.UP, 0.2 * sin(i * 4.0)), p), Vector3(0.52, 0.08, 0.8 - 0.12 * (i % 2)), Color("#a09078").darkened(0.05 * (i % 3)))
	k.post(Vector3(0.0, 0, -0.15), 0.1, 2.5, WOOD, 6)
	k.post(Vector3(0.0, 2.5, -0.15), 0.14, 0.12, WOOD.darkened(0.2), 6)
	var y := 2.2
	for row in [[0.35, Color("#b98a4e")], [2.1, Color("#a9793f")], [3.6, Color("#c49a5e")]]:
		var b := Basis(Vector3.UP, row[0])
		k.box(Transform3D(b, Vector3(0, y, -0.15) + b * Vector3(0.55, 0, 0)), Vector3(1.0, 0.26, 0.07), row[1])
		k.box(Transform3D(b * Basis(Vector3.BACK, PI * 0.25), Vector3(0, y, -0.15) + b * Vector3(1.05, 0, 0)), Vector3(0.185, 0.185, 0.068), row[1])
		y -= 0.34
	k.block(Vector3(1.15, 0.32, 1.05), Vector3(0.42, 0.64, 0.3), STONE, 0.4)
	k.block(Vector3(1.15, 0.68, 1.05), Vector3(0.32, 0.12, 0.24), STONE.lightened(0.08), 0.4)
	k.block(Vector3(-1.2, 0.2, 1.1), Vector3(0.6, 0.4, 0.5), WOOD, 0.7)

## Two tents round a fire, a crate and a flag.
static func _camp(k, g) -> void:
	for row in [[Vector3(-0.95, 0.66, -0.6), -1.25, CANVAS], [Vector3(1.0, 0.58, -0.45), -1.95, CANVAS.darkened(0.16)]]:
		var b := Basis(Vector3.UP, row[1])
		k.gable(Transform3D(b, row[0]), Vector3(1.8, row[0].y * 2.0, 1.5), row[2])
		k.gable(Transform3D(b, row[0] + b * Vector3(0.02, -0.14, 0)), Vector3(1.8, row[0].y * 1.7, 0.75), Color("#23261c"))
		k.box(Transform3D(b, row[0] + Vector3(0, row[0].y, 0)), Vector3(2.0, 0.06, 0.06), WOOD)
	for i in 7:
		var a := TAU * i / 7.0
		_rock(k, Vector3(cos(a) * 0.42, 0, 0.95 + sin(a) * 0.42), 0.13, 0.17, a, ROCK)
	k.log_x(Vector3(0, 0.13, 0.95), 0.07, 0.6, WOOD, 0.5)
	k.log_x(Vector3(0, 0.17, 0.95), 0.07, 0.6, WOOD.darkened(0.2), 2.0)
	g.cylinder(Transform3D(Basis(), Vector3(0, 0.36, 0.95)), 0.17, 0.0, 0.5, Color("#ffb04a"), 5)
	g.cylinder(Transform3D(Basis(), Vector3(0.07, 0.3, 1.0)), 0.1, 0.0, 0.3, Color("#ffe08a"), 5)
	k.log_x(Vector3(-0.95, 0.17, 1.3), 0.17, 0.95, WOOD_OLD, 1.1)
	k.block(Vector3(1.35, 0.24, 0.95), Vector3(0.62, 0.48, 0.48), Color("#5c6544"), 0.3)
	k.block(Vector3(1.35, 0.5, 0.95), Vector3(0.66, 0.06, 0.52), Color("#4a5237"), 0.3)
	k.post(Vector3(0.1, 0, -1.35), 0.05, 2.3, WOOD, 5)
	k.block(Vector3(0.52, 2.02, -1.35), Vector3(0.8, 0.46, 0.04), Color("#b8553b"))
	k.block(Vector3(0.52, 2.02, -1.35), Vector3(0.8, 0.12, 0.05), Color("#e9ddbd"))

## A stone floor with the feet of its walls still standing.
static func _foundations(k) -> void:
	k.block(Vector3(0, 0.07, 0), Vector3(3.3, 0.14, 2.7), STONE.darkened(0.14))
	for x in 4:
		for z in 3:
			if (x * 5 + z * 3) % 7 != 0:
				k.block(Vector3(-1.2 + 0.8 * x, 0.15, -0.85 + 0.85 * z), Vector3(0.74, 0.06, 0.78), STONE.darkened(0.03 * ((x + z) % 3)))
	var brick := Color("#a4684c")
	for row in [[-1.55, -1.25, 0.9], [-0.95, -1.25, 0.72], [-0.35, -1.25, 0.42], [0.95, -1.25, 0.3], [1.55, -1.25, 0.55], [-1.55, -0.65, 0.66], [-1.55, -0.05, 0.36], [-1.55, 1.2, 0.3], [1.55, 0.6, 0.28], [1.55, 1.2, 0.5], [0.95, 1.2, 0.28]]:
		k.block(Vector3(row[0], 0.1 + row[2] * 0.5, row[1]), Vector3(0.6, row[2], 0.3) if absf(row[1]) > 1.0 else Vector3(0.3, row[2], 0.6), brick.darkened(0.1 * absf(sin(row[0] * 7.0 + row[1]))))
	for i in 3:
		k.block(Vector3(0.2 + 0.36 * (i % 2), 0.28 + 0.17 * (i / 2), 0.35), Vector3(0.33, 0.16, 0.2), brick.lightened(0.06), 0.15 * i)
	k.block(Vector3(-0.7, 0.2, 1.75), Vector3(0.36, 0.17, 0.2), brick, 0.8)

## A grassy hump with a steel door.
static func _bunker(k, g) -> void:
	var turf := Color("#5f7040")
	k.cylinder(Transform3D(Basis().scaled(Vector3(1.15, 1, 1)), Vector3(0, 0.45, -0.45)), 1.75, 1.15, 0.9, turf, 9)
	k.cylinder(Transform3D(Basis().scaled(Vector3(1.15, 1, 1)), Vector3(0, 1.08, -0.45)), 1.15, 0.45, 0.4, turf.lightened(0.07), 9)
	var wall := Color("#8a8880")
	k.block(Vector3(0, 0.65, 0.85), Vector3(1.9, 1.3, 0.6), wall)
	k.block(Vector3(0, 1.38, 0.88), Vector3(2.2, 0.2, 0.8), wall.darkened(0.12))
	for side in [-1.0, 1.0]:
		k.block(Vector3(side * 1.15, 0.38, 1.3), Vector3(0.24, 0.76, 1.0), wall.darkened(0.08), 0.35 * side)
	k.block(Vector3(0, 0.55, 1.17), Vector3(0.95, 1.1, 0.08), Color("#3f4a45"))
	for y in [0.25, 0.85]:
		k.block(Vector3(0, y, 1.23), Vector3(0.95, 0.09, 0.05), Color("#5c6a62"))
	k.cylinder(_tilt(Vector3(0.22, 0.56, 1.25), PI * 0.5, 0, 0), 0.16, 0.16, 0.07, Color("#a9643a"), 8)
	k.post(Vector3(-0.8, 1.1, -0.7), 0.1, 0.85, Color("#6d7069"), 6)
	k.block(Vector3(-0.8, 1.98, -0.64), Vector3(0.3, 0.16, 0.34), Color("#6d7069"))
	g.block(Vector3(0.68, 1.12, 1.18), Vector3(0.14, 0.14, 0.06), Color("#ffcf4a"))
	for i in 3:
		k.box(_tilt(Vector3(1.5, 0.12 + 0.18 * (i / 2), 1.75 - 0.42 * (i % 2)), 0, 0.2, 0), Vector3(0.5, 0.2, 0.36), Color("#a5946c").darkened(0.06 * i))

## A lorry on its last wheels with part of its load beside it.
static func _truck(k) -> void:
	var b := Basis(Vector3.UP, 0.32) * Basis(Vector3.RIGHT, 0.09)
	var at := func(p: Vector3) -> Transform3D: return Transform3D(b, b * p)
	var paint := Color("#4f7079")
	k.box(at.call(Vector3(0.1, 0.55, 0)), Vector3(3.5, 0.18, 1.1), Color("#3b3733"))
	k.box(at.call(Vector3(1.25, 1.1, 0)), Vector3(1.0, 1.0, 1.35), paint)
	k.box(at.call(Vector3(1.86, 0.86, 0)), Vector3(0.35, 0.5, 1.3), paint.darkened(0.1))
	k.box(at.call(Vector3(1.76, 1.32, 0)), Vector3(0.05, 0.4, 1.1), Color("#26302f"))
	for side in [-1.0, 1.0]:
		k.box(at.call(Vector3(1.28, 1.32, side * 0.68)), Vector3(0.6, 0.38, 0.03), Color("#26302f"))
		k.box(at.call(Vector3(1.5, 0.72, side * 0.69)), Vector3(0.5, 0.3, 0.03), RUST)
	k.box(at.call(Vector3(-0.65, 0.72, 0)), Vector3(2.2, 0.12, 1.4), WOOD_OLD)
	k.box(at.call(Vector3(-0.65, 1.0, -0.68)), Vector3(2.2, 0.5, 0.07), RUST)
	k.box(at.call(Vector3(-1.72, 1.0, -0.2)), Vector3(0.07, 0.5, 1.0), RUST.darkened(0.1))
	for x in [-1.4, -0.65, 0.15]:
		k.box(at.call(Vector3(x, 1.32, -0.68)), Vector3(0.07, 1.1, 0.07), RUST.darkened(0.25))
	k.box(at.call(Vector3(-0.9, 1.0, -0.2)), Vector3(0.6, 0.45, 0.55), Color("#a57c4b"))
	k.box(at.call(Vector3(-0.2, 0.95, -0.28)), Vector3(0.5, 0.36, 0.5), Color("#8f6a3f"))
	for p in [Vector3(1.35, 0.36, 0.62), Vector3(1.35, 0.36, -0.62), Vector3(-1.05, 0.36, -0.62)]:
		k.cylinder(Transform3D(b * Basis(Vector3.RIGHT, PI * 0.5), b * p), 0.37, 0.37, 0.22, Color("#2a2927"), 9)
	k.cylinder(_tilt(Vector3(-0.75, 0.13, 1.65), 0.1, 0, 0), 0.37, 0.37, 0.22, Color("#2a2927"), 9)
	k.cylinder(_tilt(Vector3(-0.75, 0.25, 1.66), 0.1, 0, 0), 0.16, 0.16, 0.04, Color("#77756e"), 7)
	k.block(Vector3(0.45, 0.22, 1.55), Vector3(0.5, 0.44, 0.44), Color("#a57c4b"), 0.6)
	for i in 3:
		k.block(Vector3(1.35, 0.06 + 0.07 * i, 1.55), Vector3(1.1, 0.06, 0.17), WOOD.lightened(0.06 * i), 0.3 + 0.35 * i)

## A hollow stump with something bright under its roots.
static func _purse(k, g) -> void:
	var bark := Color("#5e4a36")
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.5, -0.2)), 0.78, 0.58, 1.0, bark, 9)
	k.cylinder(Transform3D(Basis(), Vector3(0, 1.0, -0.2)), 0.6, 0.55, 0.08, Color("#b08d5c"), 9)
	k.cylinder(Transform3D(Basis(), Vector3(0, 1.045, -0.2)), 0.3, 0.28, 0.03, Color("#8a6a42"), 7)
	k.box(_tilt(Vector3(-0.38, 1.2, -0.5), 0.2, 0.4, 0.15), Vector3(0.36, 0.7, 0.14), bark.darkened(0.08))
	for i in 6:
		var a := 0.55 + TAU * i / 6.0
		k.box(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.32), Vector3(cos(a) * 0.95, 0.16, -0.2 + sin(a) * 0.95)), Vector3(0.95, 0.22, 0.24), bark.darkened(0.05 * (i % 3)))
	k.block(Vector3(0, 0.32, 0.5), Vector3(0.46, 0.5, 0.16), Color("#1d1712"))
	k.cylinder(Transform3D(Basis(), Vector3(0.12, 0.2, 0.85)), 0.26, 0.15, 0.34, Color("#8a5a36"), 7)
	k.post(Vector3(0.12, 0.36, 0.85), 0.12, 0.05, Color("#c9a24f"), 7)
	k.cylinder(Transform3D(Basis(), Vector3(0.12, 0.48, 0.85)), 0.09, 0.17, 0.13, Color("#8a5a36"), 7)
	for i in 7:
		var a := 0.3 + 0.62 * i
		g.cylinder(_tilt(Vector3(0.12 + cos(a) * (0.36 + 0.09 * (i % 3)), 0.07, 0.95 + sin(a) * 0.27), 0.3 * (i % 2), 0, 0.2), 0.085, 0.085, 0.03, Color("#ffd258"), 8)
	for p in [Vector3(1.3, 0, 0.3), Vector3(-1.25, 0, 0.5), Vector3(-1.0, 0, -1.1)]:
		k.post(p, 0.05, 0.22, Color("#e4dcc4"), 5)
		k.cylinder(Transform3D(Basis(), p + Vector3(0, 0.27, 0)), 0.18, 0.04, 0.14, Color("#b4543a"), 7)

## A small white house with a green cross, half its roof gone.
static func _clinic(k) -> void:
	var wall := Color("#d3cdbd")
	k.block(Vector3(0, 0.06, -0.2), Vector3(3.1, 0.12, 2.5), STONE.darkened(0.1))
	k.block(Vector3(0, 0.95, -1.25), Vector3(2.8, 1.7, 0.16), wall.darkened(0.08))
	k.block(Vector3(-1.32, 0.95, -0.2), Vector3(0.16, 1.7, 2.1), wall.darkened(0.05))
	k.block(Vector3(1.32, 0.6, -0.55), Vector3(0.16, 1.0, 1.4), wall.darkened(0.05))
	k.block(Vector3(-0.85, 0.95, 0.85), Vector3(1.1, 1.7, 0.16), wall)
	k.block(Vector3(0.95, 0.72, 0.85), Vector3(0.9, 1.24, 0.16), wall)
	k.block(Vector3(0.1, 1.66, 0.85), Vector3(0.85, 0.28, 0.16), wall)
	k.box(_tilt(Vector3(0.02, 0.6, 0.98), 0, 0.5, 0), Vector3(0.7, 1.12, 0.07), Color("#4d7d78"))
	var sign := Color("#3d9a63")
	k.block(Vector3(-0.86, 1.2, 0.96), Vector3(0.56, 0.18, 0.06), sign)
	k.block(Vector3(-0.86, 1.2, 0.96), Vector3(0.18, 0.56, 0.06), sign)
	k.box(_tilt(Vector3(-0.62, 1.95, -0.2), 0, 0, 0.12), Vector3(1.9, 0.13, 2.6), Color("#8a5442"))
	k.box(_tilt(Vector3(0.75, 1.55, -0.75), 0.25, 0.1, -0.55), Vector3(1.2, 0.1, 1.2), Color("#79493a"))
	k.block(Vector3(0.5, 0.4, -0.6), Vector3(1.0, 0.16, 0.55), Color("#c9d3cf"))
	k.block(Vector3(0.5, 0.25, -0.6), Vector3(0.9, 0.2, 0.45), Color("#6d7474"))
	k.block(Vector3(1.35, 0.2, 1.25), Vector3(0.5, 0.36, 0.36), Color("#e5e0d2"), 0.4)
	k.block(Vector3(1.35, 0.39, 1.25), Vector3(0.24, 0.03, 0.08), sign, 0.4)
	k.block(Vector3(1.35, 0.391, 1.25), Vector3(0.08, 0.032, 0.24), sign, 0.4)
