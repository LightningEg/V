extends RefCounted
## The special places of a run (data/land.json): one small landmark each. View only. One mesh for the place, one more
## where something shines, and a mark over it until it has been found or claimed. Each fits in 4 x 4 m.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Baked = preload("res://scripts/view/baked.gd")
const Props := preload("res://scripts/view/look/world_props.gd")
const Kit := preload("res://scripts/ui/kit.gd")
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
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = Baked.mesh("place_" + kind, draw.bind(kind))
	body.material_override = MeshKit.material()
	load("res://scripts/view/building_model.gd").of_land(body)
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
	for row in [[_disc, 0.0145, 0], [_line_sign(icon), 0.022, 1]]:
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

## A line sign: it is drawn in gold on the dark disc.
static func _line_sign(icon: String) -> Texture2D:
	var art := Kit.glyph(icon)
	return art if art != null else Kit.texture(icon)

static func draw(kind: String) -> Mesh:
	var k := MeshKit.new()
	match kind:
		"vein":
			_vein(k)
		"soil":
			_soil(k)
		"outcrop":
			_outcrop(k)
		"tower":
			_tower(k)
		"crossroads":
			_crossroads(k)
		"camp":
			_camp(k)
		"bunker":
			_bunker(k)
		"truck":
			_truck(k)
		"purse":
			_purse(k)
		"clinic":
			_clinic(k)
		_:
			_foundations(k)
	return k.commit()

static func _wood() -> Color:
	return Round.paint("#b57f4c")

static func _old() -> Color:
	return Round.paint("#8d7a66")

## A round boulder; `top` = the colour of its crown.
static func _rock(k: MeshKit, p: Vector3, r: float, h: float, turn: float, color: Color, top: Color) -> void:
	Round.lathe(k, Things.turned(p, turn, 0.07 * sin(turn * 3.0), 0.07 * cos(turn * 5.0)), [[r, 0.0], [r * 1.04, h * 0.25], [r * 0.92, h * 0.6], [r * 0.6, h * 0.92], [r * 0.25, h], [0.0, h]], [color.darkened(0.18), color.darkened(0.06), color, top, top, top], 8)

## Split rock with bright ore in it, an old pick beside it.
static func _vein(k: MeshKit) -> void:
	var rock := Round.paint("#8f8c88")
	for row in [[-0.35, -0.3, 1.05, 1.6, 0.4], [0.85, -0.1, 0.75, 1.05, 1.7], [-1.1, 0.75, 0.55, 0.7, 2.6], [0.35, 0.95, 0.42, 0.45, 0.9]]:
		_rock(k, Vector3(row[0], 0, row[1]), row[2], row[3], row[4], rock.darkened(0.04 * row[4]), rock.lightened(0.1))
	for row in [[-0.35, 0.85, 0.6, 0.24], [0.15, 1.15, 0.35, 0.19], [-0.85, 0.75, 0.45, 0.2], [1.05, 0.6, 0.55, 0.2], [-1.05, 0.45, 1.22, 0.15], [0.42, 0.3, 1.3, 0.12], [-0.1, 0.4, 0.75, 0.15]]:
		var at := Vector3(row[0], row[1], row[2])
		Round.lathe(k, Round.along(at - Vector3(0, 0, 0.12), Vector3(row[0] * 0.4, 0.6, 1.0)), [[row[3], 0.0], [row[3] * 1.05, row[3] * 0.6], [row[3] * 0.5, row[3] * 1.5], [0.0, row[3] * 1.7]], [Things.lamp("#f0a040", 0.35), Things.lamp("#ffc050", 0.5), Things.lamp("#ffe08a", 0.6), Things.lamp("#ffe08a", 0.6)], 6)
	Round.beam(k, Vector3(1.25, 0.05, 1.0), Vector3(1.6, 1.15, 0.7), 0.05, _wood(), 7)
	Round.tube(k, [Vector3(1.2, 1.0, 0.95), Vector3(1.6, 1.2, 0.72), Vector3(2.0, 0.98, 0.5)], 0.07, Round.paint("#8a949c"), 6)

## Dark ridges of earth with first shoots, a fork stuck in the ground.
static func _soil(k: MeshKit) -> void:
	for i in 5:
		var z := -1.4 + 0.7 * i
		Round.block(k, Vector3(0, 0.1, z), Vector3(3.4 - 0.25 * absf(i - 2), 0.3, 0.5), 0.14, Round.paint("#6b4630").lightened(0.05 * (i % 2)))
		for j in 6:
			for side in [-1.0, 1.0]:
				Round.lathe(k, Round.along(Vector3(-1.3 + 0.52 * j + 0.1 * (i % 2), 0.22, z), Vector3(0.55 * side, 1.0, 0.2 * side)), [[0.02, 0.0], [0.075, 0.14], [0.0, 0.3]], Round.paint("#78c04a").lightened(0.05 * (j % 3)), 5)
	Round.beam(k, Vector3(1.75, 0.5, 0.35), Vector3(1.75, 1.45, 0.35), 0.045, _wood(), 7)
	Round.beam(k, Vector3(1.55, 1.47, 0.35), Vector3(1.95, 1.47, 0.35), 0.05, _wood(), 7)
	for sx in [-0.15, 0.0, 0.15]:
		Round.beam(k, Vector3(1.75 + sx, 0.05, 0.35), Vector3(1.75 + sx, 0.52, 0.35), 0.03, Round.paint("#8a949c"), 5)
	Round.beam(k, Vector3(1.57, 0.52, 0.35), Vector3(1.93, 0.52, 0.35), 0.04, Round.paint("#8a949c"), 5)

## A round grey crag; somebody took stone here before.
static func _outcrop(k: MeshKit) -> void:
	var stone := Round.paint("#a5a19a")
	for row in [[-0.2, -0.5, 1.2, 2.2, 0.7], [0.95, -0.35, 0.85, 1.5, 2.1], [-1.25, 0.1, 0.75, 1.15, 1.2], [0.2, 0.75, 0.8, 0.8, 0.2], [1.35, 0.85, 0.42, 0.45, 2.9], [-0.95, 1.2, 0.36, 0.35, 1.4]]:
		_rock(k, Vector3(row[0], 0, row[1]), row[2], row[3], row[4], stone.darkened(0.05 * row[4]), stone.lightened(0.12))
	Round.block(k, Vector3(0.35, 0.18, 1.6), Vector3(0.62, 0.36, 0.42), 0.06, Round.paint("#d8cdb4"), 0.3)
	Round.block(k, Vector3(-0.35, 0.16, 1.68), Vector3(0.5, 0.32, 0.4), 0.06, Round.paint("#d8cdb4").darkened(0.05), -0.2)

## Four old legs, a torn roof, a ladder: the tower that comes with the land.
static func _tower(k: MeshKit) -> void:
	var old := _old()
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			Round.beam(k, Vector3(x * 0.95, 0, z * 0.95), Vector3(x * 0.72, 2.7, z * 0.72), 0.1, old, 8)
			Round.beam(k, Vector3(x * 0.95, 2.6, z * 0.95), Vector3(x * 0.95, 3.75, z * 0.95), 0.06, old, 6)
		Round.beam(k, Vector3(-0.9, 0.35 if x > 0 else 1.75, x * 0.86), Vector3(0.9, 1.75 if x > 0 else 0.35, x * 0.86), 0.055, old.darkened(0.15), 6)
		Round.beam(k, Vector3(x * 0.86, 0.35, -0.9), Vector3(x * 0.86, 1.75, 0.9), 0.055, old.darkened(0.15), 6)
		Round.beam(k, Vector3(-1.0, 3.1, x), Vector3(1.0, 3.1, x), 0.045, old, 6)
		Round.beam(k, Vector3(x, 3.1, -1.0), Vector3(x, 3.1, 1.0), 0.045, old, 6)
		Round.beam(k, Vector3(x * 0.27, 0.0, 1.65), Vector3(x * 0.27, 2.75, 1.0), 0.045, _wood(), 6)
	for i in 5:
		Round.block(k, Vector3(-0.88 + 0.44 * i, 2.62, 0), Vector3(0.41, 0.12, 2.1 - 0.35 * float(i % 2)), 0.045, _wood().darkened(0.08 * (i % 2)))
	for i in 6:
		var y := 0.3 + 0.42 * i
		Round.beam(k, Vector3(-0.27, y, 1.65 - 0.236 * y), Vector3(0.27, y, 1.65 - 0.236 * y), 0.035, _wood(), 5)
	Round.roof(k, Things.turned(Vector3(0.05, 3.7, 0), 0.0, 0.0, 0.06), Vector3(2.4, 0.7, 2.4), 0.12, Round.paint("#6f8048"), Round.paint("#86985a"), 5)

## A signpost with three arms and a milestone where two old roads meet.
static func _crossroads(k: MeshKit) -> void:
	for turn in [0.35, 0.35 + PI * 0.5]:
		var b := Basis(Vector3.UP, turn)
		for i in 7:
			var p: Vector3 = b * Vector3(-1.8 + 0.6 * i, 0.04, 0.12 * sin(i * 2.4))
			Round.lathe(k, Things.turned(p, i) * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.25)), Vector3.ZERO), [[0.3, 0.0], [0.28, 0.06], [0.0, 0.08]], Round.paint("#b9aa90").darkened(0.05 * (i % 3)), 8)
	Round.beam(k, Vector3(0, 0, -0.15), Vector3(0, 2.6, -0.15), 0.11, _wood(), 8)
	Things.ball(k, Vector3(0, 2.66, -0.15), 0.16, Round.paint("#f0bd45"), 8, 5)
	var y := 2.24
	for row in [[0.35, "#c8452f"], [2.1, "#f0bd45"], [3.6, "#3f8a86"]]:
		Round.slab(k, Things.turned(Vector3(0, y, -0.15), row[0]), PackedVector2Array([Vector2(0.05, -0.15), Vector2(1.0, -0.15), Vector2(1.24, 0.0), Vector2(1.0, 0.15), Vector2(0.05, 0.15)]), 0.1, 0.025, Round.paint(row[1]))
		y -= 0.36
	Round.slab(k, Things.turned(Vector3(1.15, 0.36, 1.05), 0.4), Round.rounded(Vector2(0.46, 0.76), 0.21, 4), 0.28, 0.05, Round.paint("#a5a19a"))
	Things.crate(k, Vector3(-1.2, 0, 1.1), 0.5, _wood(), 0.7)

## Two tents round a fire, a crate and a flag.
static func _camp(k: MeshKit) -> void:
	var olive := Round.paint("#6f8048")
	Things.tent(k, Vector3(-1.0, 0, -0.55), Vector3(1.5, 1.35, 1.7), olive, olive.lightened(0.14), 0.35, 4)
	Things.tent(k, Vector3(1.0, 0, -0.5), Vector3(1.4, 1.2, 1.6), Round.paint("#c08a4a"), Round.paint("#d8a86a"), -0.35, 4)
	Things.fire(k, Vector3(0, 0, 1.05), 0.4)
	Things.flame(k, Vector3(0, 0.1, 1.05), 0.2, 0.55)
	Round.trunk(k, Vector3(-1.25, 0.17, 1.0), Vector3(-0.8, 0.17, 1.75), 0.18, Round.paint("#84644c"), Round.paint("#e8c48b"), 9)
	Things.crate(k, Vector3(1.35, 0, 1.0), 0.52, olive, 0.3)
	Things.banner(k, Vector3(0.0, 0, -1.4), 2.4, Round.paint("#c8452f"), 0.6)

## A stone floor with the feet of its walls still standing.
static func _foundations(k: MeshKit) -> void:
	var stone := Round.paint("#a5a19a")
	Round.pad(k, Vector2(3.3, 2.7), 0.12, 0.2, stone.darkened(0.15))
	for x in 4:
		for z in 3:
			if (x * 5 + z * 3) % 7 != 0:
				Round.block(k, Vector3(-1.2 + 0.8 * x, 0.13, -0.85 + 0.85 * z), Vector3(0.72, 0.1, 0.76), 0.04, stone.lightened(0.05 * ((x + z) % 3)))
	var brick := Round.paint("#b0604a")
	for row in [[-1.55, -1.25, 0.9], [-0.95, -1.25, 0.72], [-0.35, -1.25, 0.42], [0.95, -1.25, 0.3], [1.55, -1.25, 0.55], [-1.55, -0.65, 0.66], [-1.55, -0.05, 0.36], [-1.55, 1.2, 0.3], [1.55, 0.6, 0.28], [1.55, 1.2, 0.5], [0.95, 1.2, 0.28]]:
		Round.block(k, Vector3(row[0], 0.08 + row[2] * 0.5, row[1]), Vector3(0.62, row[2], 0.32) if absf(row[1]) > 1.0 else Vector3(0.32, row[2], 0.62), 0.07, brick.darkened(0.1 * absf(sin(row[0] * 7.0 + row[1]))))
	for i in 3:
		Round.block(k, Vector3(0.2 + 0.36 * (i % 2), 0.27 + 0.17 * (i / 2), 0.35), Vector3(0.34, 0.17, 0.21), 0.04, brick.lightened(0.08), 0.15 * i)

## A grassy hump with a round steel door.
static func _bunker(k: MeshKit) -> void:
	var turf := Round.paint("#6fa04c")
	var wall := Round.paint("#a9a79f")
	var steel := Round.paint("#5f7f94")
	Round.lathe(k, Transform3D(Basis.from_scale(Vector3(1.15, 1, 1)), Vector3(0, 0, -0.45)), [[1.85, 0.0], [1.7, 0.5], [1.3, 1.0], [0.7, 1.35], [0.0, 1.45]], [turf.darkened(0.15), turf, turf, turf.lightened(0.08), turf.lightened(0.08)], 14)
	Round.slab(k, Things.turned(Vector3(0, 0.72, 0.95)), Round.rounded(Vector2(2.0, 1.5), 0.55, 5), 0.6, 0.08, wall)
	for side in [-1.0, 1.0]:
		Round.block(k, Vector3(side * 1.15, 0.38, 1.3), Vector3(0.28, 0.8, 1.0), 0.1, wall.darkened(0.08), 0.35 * side)
	Round.slab(k, Things.turned(Vector3(0, 0.66, 1.26)), Round.rounded(Vector2(1.15, 1.2), 0.5, 5), 0.12, 0.04, steel)
	for y in [0.36, 0.94]:
		Round.block(k, Vector3(0, y, 1.34), Vector3(1.0, 0.11, 0.07), 0.03, steel.lightened(0.15))
	for i in 6:
		var a := TAU * i / 6.0
		Round.beam(k, Vector3(0, 0.66, 1.38), Vector3(cos(a) * 0.2, 0.66 + sin(a) * 0.2, 1.38), 0.03, Round.paint("#c8452f"), 5)
	Round.lathe(k, Things.turned(Vector3(-0.8, 0.95, -0.7)), [[0.11, 0.0], [0.11, 0.85], [0.2, 0.9], [0.15, 1.05], [0.0, 1.1]], Round.paint("#8a949c"), 9)
	Things.ball(k, Vector3(0.72, 1.2, 1.28), 0.1, Things.lamp("#ffcf4a", 0.9), 8, 5)
	for i in 3:
		Round.block(k, Vector3(1.5, 0.12 + 0.18 * (i / 2), 1.75 - 0.42 * (i % 2)), Vector3(0.52, 0.21, 0.38), 0.09, Round.paint("#dcc48c").darkened(0.05 * i), 0.2)

## A lorry on its last wheels with part of its load beside it.
static func _truck(k: MeshKit) -> void:
	var paint := Round.paint("#4f93a5")
	var rust := Round.paint("#b0603a")
	var glass := Round.paint("#2f4a58")
	var dark := Round.paint("#3a3f44")
	k.frame = Transform3D(Basis(Vector3.UP, 0.32) * Basis(Vector3.RIGHT, 0.07), Vector3(0, 0.02, 0))
	Round.block(k, Vector3(0.1, 0.55, 0), Vector3(3.5, 0.2, 1.1), 0.06, dark)
	Round.block(k, Vector3(1.22, 1.12, 0), Vector3(1.05, 1.1, 1.35), 0.24, paint)
	Round.block(k, Vector3(1.78, 0.82, 0), Vector3(0.6, 0.56, 1.28), 0.2, paint.darkened(0.08))
	Round.block(k, Vector3(1.7, 1.36, 0), Vector3(0.12, 0.42, 1.0), 0.05, glass)
	Round.block(k, Vector3(1.28, 1.36, 0), Vector3(0.56, 0.4, 1.4), 0.08, glass)
	Round.block(k, Vector3(-0.65, 0.74, 0), Vector3(2.2, 0.14, 1.42), 0.05, _old())
	Round.block(k, Vector3(-0.65, 1.0, -0.66), Vector3(2.2, 0.46, 0.1), 0.04, rust)
	Round.block(k, Vector3(-1.7, 1.0, -0.15), Vector3(0.1, 0.46, 1.05), 0.04, rust.darkened(0.1))
	for x in [-1.4, -0.65, 0.12]: # what is left of the hoops
		Round.tube(k, [Vector3(x, 0.8, -0.66), Vector3(x, 1.75, -0.6), Vector3(x, 1.98, -0.1)] + ([Vector3(x, 1.75, 0.55)] if x < -1.0 else []), 0.045, rust.darkened(0.25), 6)
	Things.crate(k, Vector3(-0.95, 0.8, -0.15), 0.5, _wood(), 0.1)
	Things.sack(k, Vector3(-0.3, 0.8, -0.25), 0.22, Round.paint("#dcc48c"), rust)
	for p in [Vector3(1.35, 0.36, 0.62), Vector3(1.35, 0.36, -0.62), Vector3(-1.05, 0.36, -0.62)]:
		Round.tyre(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p), 0.38, 0.24, dark, Round.paint("#a9b3ba"))
	k.frame = Transform3D.IDENTITY
	Round.tyre(k, Things.turned(Vector3(-0.75, 0.13, 1.65), 0.0, 0.1), 0.38, 0.24, dark, Round.paint("#a9b3ba"))
	Things.crate(k, Vector3(0.45, 0, 1.6), 0.48, _wood(), 0.6)
	Things.boards(k, Vector3(1.35, 0, 1.6), 1.1, 2, 1, Round.paint("#e8c48b"), 0.3)

## A hollow stump with something bright under its roots.
static func _purse(k: MeshKit) -> void:
	var bark := Round.paint("#84644c")
	var cut := Round.paint("#e8c48b")
	Round.trunk(k, Vector3(0, 0, -0.2), Vector3(0, 1.05, -0.2), 0.68, bark, cut, 12)
	for i in 6:
		var a := 0.55 + TAU * i / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		Round.tube(k, [out * 0.45 + Vector3(0, 0.45, -0.2), out * 0.85 + Vector3(0, 0.2, -0.2), out * 1.35 + Vector3(0, 0.0, -0.2)], 0.15, bark.darkened(0.05 * (i % 3)), 7)
	Round.slab(k, Things.turned(Vector3(0, 0.36, 0.47)), Round.rounded(Vector2(0.52, 0.62), 0.25, 4), 0.1, 0.02, Round.paint("#3a2a20"))
	Things.sack(k, Vector3(0.14, 0.0, 0.95), 0.27, Round.paint("#b0704a"), Round.paint("#f0bd45"))
	for i in 7:
		var a := 0.3 + 0.62 * i
		Round.lathe(k, Things.turned(Vector3(0.14 + cos(a) * (0.42 + 0.09 * (i % 3)), 0.04, 1.02 + sin(a) * 0.3), 0.0, 0.25 * (i % 2), 0.15), [[0.0, 0.0], [0.1, 0.0], [0.1, 0.04], [0.0, 0.045]], Things.lamp("#ffd258", 0.6), 9)
	for p in [Vector3(1.4, 0, 0.3), Vector3(-1.35, 0, 0.5), Vector3(-1.0, 0, -1.2)]:
		Round.beam(k, p, p + Vector3(0, 0.24, 0), 0.06, Round.paint("#f0e6cf"), 6)
		Round.lathe(k, Things.turned(p + Vector3(0, 0.2, 0)), [[0.0, 0.03], [0.2, 0.0], [0.22, 0.05], [0.13, 0.17], [0.0, 0.21]], Round.paint("#d8432c"), 9)

## A small white house with a green cross, half its roof gone.
static func _clinic(k: MeshKit) -> void:
	var wall := Round.paint("#f0eadb")
	var green := Round.paint("#3fa868")
	var tile := Round.paint("#4f9a80")
	Round.pad(k, Vector2(3.2, 2.7), 0.14, 0.2, Round.paint("#a5a19a"))
	Round.block(k, Vector3(0, 0.95, -1.15), Vector3(2.8, 1.7, 0.2), 0.08, wall.darkened(0.08))
	Round.block(k, Vector3(-1.3, 0.95, -0.15), Vector3(0.2, 1.7, 2.1), 0.08, wall.darkened(0.04))
	Round.block(k, Vector3(1.3, 0.6, -0.5), Vector3(0.2, 1.0, 1.4), 0.08, wall.darkened(0.04))
	Round.block(k, Vector3(-0.85, 0.95, 0.85), Vector3(1.1, 1.7, 0.2), 0.08, wall)
	Round.block(k, Vector3(0.95, 0.72, 0.85), Vector3(0.9, 1.24, 0.2), 0.08, wall)
	Things.door(k, Vector3(0.1, 0.1, 0.88), green, 1.1, 0.62)
	Round.block(k, Vector3(-0.86, 1.2, 0.98), Vector3(0.6, 0.2, 0.08), 0.03, green)
	Round.block(k, Vector3(-0.86, 1.2, 0.98), Vector3(0.2, 0.6, 0.08), 0.03, green)
	Round.roof(k, Things.turned(Vector3(-0.7, 1.75, -0.15), 0.0, 0.0, 0.04), Vector3(1.7, 0.6, 2.5), 0.12, tile, tile.lightened(0.14), 4)
	for x in [0.35, 0.95]:
		Round.beam(k, Vector3(x, 1.8, -1.15), Vector3(x + 0.1, 2.2, -0.1), 0.05, _old(), 6)
	Round.block(k, Vector3(0.5, 0.36, -0.5), Vector3(1.0, 0.24, 0.55), 0.08, Round.paint("#c8d8dc"))
	Round.block(k, Vector3(0.12, 0.5, -0.5), Vector3(0.26, 0.12, 0.42), 0.05, wall)
	Round.block(k, Vector3(1.35, 0.2, 1.45), Vector3(0.52, 0.38, 0.38), 0.07, wall, 0.4)
	Round.block(k, Vector3(1.35, 0.4, 1.45), Vector3(0.26, 0.04, 0.09), 0.01, green, 0.4)
	Round.block(k, Vector3(1.35, 0.402, 1.45), Vector3(0.09, 0.04, 0.26), 0.01, green, 0.4)
