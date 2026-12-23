extends RefCounted
## ART SAMPLE: Sawmill, House, palisade, gate and scrap heap in the rounded style, drawn with our own kit
## (scripts/view/look/round_kit.gd). Same plots as today: a building 4 x 4 m, front +Z. One mesh each.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")

## A colour that shines by itself (soft_look.gd reads the alpha).
static func lamp(hex: String, glow: float = 1.0) -> Color:
	var c := Round.paint(hex)
	c.a = 1.0 - glow
	return c

static func turned(at: Vector3, yaw: float = 0.0, lean: float = 0.0, roll: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(lean, yaw, roll)), at)

## A stack of boards, crosswise strips between the layers.
static func boards(k: MeshKit, at: Vector3, long: float, wide: int, high: int, wood: Color, yaw: float = 0.0) -> void:
	var turn := turned(at, yaw)
	for y in high:
		for i in wide:
			var tone := wood.darkened(0.07 * ((y * 3 + i * 5) % 4))
			var slip := 0.05 * sin(y * 2.3 + i * 4.1)
			Round.box(k, turn * turned(Vector3(slip, 0.06 + y * 0.135, (i - (wide - 1) * 0.5) * 0.2)), Vector3(long, 0.1, 0.18), 0.028, tone)

## SAWMILL: a round striped roof on four posts, logs come in on the left, boards go out on the right.
static func sawmill(k: MeshKit) -> Dictionary:
	var earth := Round.paint("#94815f")
	var bark := Round.paint("#84644c")
	var wood := Round.paint("#e8c48b")
	var post := Round.paint("#9b6b42")
	var roof := Round.paint("#d9702c")
	var cream := Round.paint("#f1ddb0")
	var steel := Round.paint("#a9b3ba")
	var dark := Round.paint("#58606a")
	var teal := Round.paint("#3f8a86")
	var red := Round.paint("#c8452f")
	Round.pad(k, Vector2(3.64, 3.64), 0.1, 0.55, earth)
	# --- the shed at the back: open in front, boards behind ---
	for sx in [-1.45, 1.45]:
		Round.beam(k, Vector3(sx, 0.05, -1.5), Vector3(sx, 1.62, -1.5), 0.1, post, 8)
		Round.beam(k, Vector3(sx, 0.05, -0.1), Vector3(sx, 1.62, -0.1), 0.1, post, 8)
		Round.beam(k, Vector3(sx, 1.2, -0.12), Vector3(sx * 0.76, 1.56, -0.12), 0.055, post, 6)
	Round.beam(k, Vector3(-1.62, 1.6, -0.1), Vector3(1.62, 1.6, -0.1), 0.095, post, 8)
	for i in 3:
		Round.block(k, Vector3(0, 0.36 + 0.4 * i, -1.5), Vector3(2.75, 0.36, 0.12), 0.05, wood.darkened(0.22 + 0.06 * (i % 2)))
	Round.roof(k, turned(Vector3(0, 1.56, -0.78), 0.0, 0.10), Vector3(3.62, 0.72, 2.2), 0.15, roof, cream, 7)
	# The engine under it, with a chimney through the roof.
	Round.block(k, Vector3(0.95, 0.5, -0.95), Vector3(0.95, 0.8, 0.7), 0.16, teal)
	Round.lathe(k, turned(Vector3(1.02, 1.9, -1.1)), [[0.12, 0.0], [0.12, 0.72], [0.12, 0.72], [0.17, 0.72], [0.17, 0.84], [0.11, 0.84], [0.08, 0.76], [0.0, 0.76]], [dark, dark, red, red, red, dark, dark, dark], 10)
	# --- the bench across the front, a log on it, the blade in the middle ---
	var y := 0.74
	for sz in [0.46, 0.94]:
		Round.beam(k, Vector3(-1.72, y - 0.14, sz), Vector3(1.66, y - 0.14, sz), 0.075, teal, 8)
	for sx in [-1.5, -0.5, 0.5, 1.45]:
		for sz in [0.42, 0.98]:
			Round.beam(k, Vector3(sx, 0.05, sz + (sz - 0.7) * 0.2), Vector3(sx, y - 0.12, sz), 0.055, dark, 6)
		Round.beam(k, Vector3(sx, y - 0.06, 0.4), Vector3(sx, y - 0.06, 1.0), 0.06, steel, 7)
	Round.trunk(k, Vector3(-1.75, y + 0.19, 0.7), Vector3(-0.02, y + 0.19, 0.7), 0.21, bark, wood, 11)
	for i in 3: # what has gone through the blade is boards already
		Round.box(k, turned(Vector3(0.92, y + 0.06 + 0.12 * i, 0.7)), Vector3(1.42 - 0.12 * i, 0.09, 0.36), 0.03, wood.darkened(0.05 * i))
	var blade := MeshKit.new()
	blade.grounded = false
	Round.saw(blade, 0.6, 0.06, 14, steel, red, dark)
	Round.block(k, Vector3(0.06, y - 0.3, 0.7), Vector3(0.5, 0.34, 0.5), 0.1, dark)
	# --- logs waiting on the left, boards ready on the right, sawdust below ---
	for i in 3:
		var at := Vector3(-1.32 + [0.0, 0.42, 0.21][i], 0.3 + (0.34 if i == 2 else 0.0), -0.28)
		Round.trunk(k, at, at - Vector3(0, 0, 1.1), 0.2, bark.lightened(0.05 * i), wood, 10)
	boards(k, Vector3(1.12, 0.1, 1.45), 1.15, 3, 3, wood)
	Round.pile(k, Vector3(-0.05, 0.08, 1.28), Vector2(0.62, 0.36), 0.2, Round.paint("#d3a766"), Round.paint("#ecca8c"), 1.0, 0.2, 12, 4)
	return {"spin": {"kit": blade, "at": Vector3(0.06, y + 0.12, 0.7)}}

## HOUSE: thick cream walls, a big soft red roof, a round door, lit windows with flowers under them.
static func house(k: MeshKit) -> Dictionary:
	var earth := Round.paint("#94815f")
	var wall := Round.paint("#f3e3c0")
	var beam := Round.paint("#8d5f3c")
	var stone := Round.paint("#a59c8d")
	var tile := Round.paint("#b0503f")
	var tile2 := Round.paint("#bd604a")
	var door := Round.paint("#3f8a86")
	var lit := lamp("#ffd988", 0.55)
	Round.pad(k, Vector2(3.64, 3.64), 0.1, 0.55, earth)
	var z := -0.45
	Round.block(k, Vector3(0, 0.22, z), Vector3(3.0, 0.4, 2.3), 0.12, stone)
	Round.block(k, Vector3(0, 1.18, z), Vector3(2.84, 1.85, 2.14), 0.2, wall)
	# The gable under the round roof.
	for sx in [-1.0, 1.0]:
		var side := Round.rounded(Vector2(1.9, 1.3), 0.6, 5)
		Round.slab(k, turned(Vector3(sx * 1.32, 2.0, z), PI * 0.5), side, 0.18, 0.0, wall.darkened(0.04))
		for sz in [-1.0, 1.0]:
			Round.beam(k, Vector3(sx * 1.36, 0.2, z + sz * 1.0), Vector3(sx * 1.36, 2.1, z + sz * 1.0), 0.1, beam, 8)
	Round.beam(k, Vector3(-1.42, 2.02, z + 1.04), Vector3(1.42, 2.02, z + 1.04), 0.085, beam, 8)
	# --- the roof: a soft vault in rows of tiles, a thick ridge ---
	Round.roof(k, turned(Vector3(0, 2.02, z), 0.0, 0.0), Vector3(3.4, 1.16, 2.7), 0.2, tile, tile2, 9)
	Round.beam(k, Vector3(-1.76, 3.16, z), Vector3(1.76, 3.16, z), 0.12, Round.paint("#8c3d31"), 8)
	# A chimney with a pot.
	Round.block(k, Vector3(0.86, 3.15, z - 0.42), Vector3(0.46, 1.0, 0.46), 0.08, stone)
	Round.block(k, Vector3(0.86, 3.66, z - 0.42), Vector3(0.6, 0.14, 0.6), 0.06, stone.darkened(0.15))
	Round.lathe(k, turned(Vector3(0.86, 3.7, z - 0.42)), [[0.15, 0.0], [0.13, 0.24], [0.17, 0.26], [0.17, 0.32], [0.10, 0.32], [0.08, 0.2], [0.0, 0.2]], tile, 9)
	# --- the front: a round door with a step and a roof of its own, two windows ---
	var f := z + 1.07
	var arch := PackedVector2Array([Vector2(-0.33, 0.0), Vector2(0.33, 0.0)])
	var frame := PackedVector2Array([Vector2(-0.44, 0.0), Vector2(0.44, 0.0)])
	for i in 9:
		arch.append(Vector2(0, 0.88) + Vector2.from_angle(PI * i / 8.0) * 0.33)
		frame.append(Vector2(0, 0.88) + Vector2.from_angle(PI * i / 8.0) * 0.44)
	Round.slab(k, turned(Vector3(0, 0.3, f + 0.03)), frame, 0.18, 0.04, beam)
	Round.slab(k, turned(Vector3(0, 0.3, f + 0.10)), arch, 0.12, 0.03, door)
	Round.lathe(k, turned(Vector3(0.2, 0.95, f + 0.17), 0.0, PI * 0.5), [[0.05, 0.0], [0.05, 0.04], [0.0, 0.06]], Round.paint("#e6c06a"), 8)
	Round.block(k, Vector3(0, 0.16, f + 0.34), Vector3(1.0, 0.18, 0.5), 0.07, stone.lightened(0.08))
	for sx in [-0.92, 0.92]:
		Round.block(k, Vector3(sx, 1.36, f + 0.01), Vector3(0.66, 0.66, 0.14), 0.06, beam)
		Round.block(k, Vector3(sx, 1.36, f + 0.06), Vector3(0.5, 0.5, 0.1), 0.04, lit)
		Round.block(k, Vector3(sx, 1.36, f + 0.115), Vector3(0.05, 0.52, 0.03), 0.012, beam)
		Round.block(k, Vector3(sx, 1.36, f + 0.115), Vector3(0.52, 0.05, 0.03), 0.012, beam)
		Round.block(k, Vector3(sx, 0.94, f + 0.13), Vector3(0.72, 0.18, 0.22), 0.06, beam.lightened(0.08))
		for i in 4:
			var at := Vector3(sx - 0.24 + 0.16 * i, 1.08, f + 0.14 + 0.03 * (i % 2))
			ball(k, at, 0.095, Round.paint("#5f9a46"), 7, 4)
			ball(k, at + Vector3(0.01, 0.08, 0.03), 0.055, Round.paint(["#f2718a", "#ffd35c", "#f7f0dc"][(i + int(sx > 0.0)) % 3]), 6, 3)
	# --- the yard: stepping stones, a rain barrel, a small bed of cabbages behind a fence ---
	for i in 2:
		Round.lathe(k, turned(Vector3(0.06 * i, 0.08, f + 0.82 + 0.42 * i), i * 0.7), [[0.24, 0.0], [0.24, 0.05], [0.20, 0.075], [0.0, 0.08]], stone.lightened(0.05), 9)
	Round.barrel(k, turned(Vector3(1.5, 0.08, f + 0.3)), 0.25, 0.66, Round.paint("#a87245"), Round.paint("#5fa8c4"))
	for i in 3:
		var at := Vector3(-1.38 + 0.42 * i, 0.16, f + 0.74)
		Round.pile(k, at - Vector3(0, 0.09, 0), Vector2(0.23, 0.34), 0.13, Round.paint("#6d4d35"), Round.paint("#7f5c40"), float(i), 0.1, 9, 2)
		ball(k, at + Vector3(0, 0.09, 0), 0.15, Round.paint("#8dbb55"), 8, 5)
	for i in 5:
		Round.beam(k, Vector3(-1.66 + 0.3 * i, 0.06, f + 1.12), Vector3(-1.66 + 0.3 * i, 0.5, f + 1.12), 0.048, wall, 6)
	Round.beam(k, Vector3(-1.72, 0.34, f + 1.12), Vector3(-0.4, 0.34, f + 1.12), 0.036, wall, 6)
	return {}

## A small ball.
static func ball(k: MeshKit, at: Vector3, r: float, color: Color, sides: int = 8, rows: int = 5) -> void:
	var out: Array = []
	for i in rows + 1:
		var a := -PI * 0.5 + PI * i / rows
		out.append([cos(a) * r, sin(a) * r])
	Round.lathe(k, turned(at), out, color, sides)

const LOG := 0.4
## PALISADE from a to b: thick round logs with soft points, two ropes and a beam behind.
static func palisade(k: MeshKit, a: Vector3, b: Vector3, high: float = 1.45) -> void:
	var way := b - a
	var many := maxi(2, roundi(way.length() / LOG))
	var bark := Round.paint("#a5764a")
	var cut := Round.paint("#ecca92")
	for i in many:
		var p := a + way * ((i + 0.5) / many)
		var h := high + 0.09 * sin(p.x * 5.1 + p.z * 3.3)
		var c := bark.darkened(0.10 * (i % 3))
		Round.lathe(k, turned(p, i * 0.9), [[0.225, 0.0], [0.205, h], [0.205, h], [0.15, h + 0.15], [0.05, h + 0.25], [0.0, h + 0.26]], [c, c, cut.darkened(0.12), cut, cut, cut], 8)
	var side := way.normalized().cross(Vector3.UP)
	for y in [0.45, 1.05]:
		for s in [-1.0, 1.0]:
			Round.beam(k, a + Vector3(0, y, 0) + side * 0.20 * s, b + Vector3(0, y, 0) + side * 0.20 * s, 0.055, Round.paint("#d8c08a"), 6)

## GATE: two stout posts with lanterns, a round beam with a sign, two leaves that stand open. The way through runs along Z.
static func gate(k: MeshKit, at: Vector3) -> void:
	var post := Round.paint("#8d5f3c")
	var leaf := Round.paint("#c08d55")
	var iron := Round.paint("#565d66")
	var h := 2.25
	k.frame = Transform3D(Basis(), at)
	Round.pad(k, Vector2(1.5, 1.5), 0.05, 0.4, Round.paint("#94815f"))
	k.frame = Transform3D.IDENTITY
	for sx in [-1.0, 1.0]:
		var p := at + Vector3(sx * 0.98, 0, 0)
		Round.lathe(k, turned(p), [[0.27, 0.0], [0.24, 0.3], [0.23, h], [0.29, h + 0.02], [0.29, h + 0.12], [0.18, h + 0.26], [0.0, h + 0.32]], [post.darkened(0.15), post, post, iron, iron, iron, iron], 10)
		# A lantern in front of each post.
		Round.beam(k, p + Vector3(0, 1.72, 0.2), p + Vector3(0, 1.72, 0.42), 0.035, iron, 6)
		Round.block(k, p + Vector3(0, 1.52, 0.42), Vector3(0.2, 0.26, 0.2), 0.06, lamp("#ffd070", 0.8))
		Round.block(k, p + Vector3(0, 1.67, 0.42), Vector3(0.26, 0.07, 0.26), 0.03, iron)
		# The open leaf: four round-topped boards and two iron bands.
		var turn := turned(at + Vector3(sx * 0.80, 0, 0.18), -sx * 1.2)
		for i in 3:
			Round.box(k, turn * turned(Vector3(-sx * (0.13 + 0.25 * i), 0.86 + 0.05 * i, 0)), Vector3(0.24, 1.5 + 0.1 * i, 0.11), 0.05, leaf.darkened(0.08 * (i % 2)))
		for y in [0.45, 1.25]:
			Round.box(k, turn * turned(Vector3(-sx * 0.38, y, 0)), Vector3(0.78, 0.1, 0.16), 0.03, iron)
	var up := at + Vector3(0, h - 0.18, 0)
	Round.tube(k, [up + Vector3(-1.0, 0, 0), up + Vector3(-0.55, 0.20, 0), up + Vector3(0, 0.28, 0), up + Vector3(0.55, 0.20, 0), up + Vector3(1.0, 0, 0)], 0.13, post.lightened(0.05), 8)
	Round.slab(k, turned(up + Vector3(0, 0.02, 0.16)), Round.rounded(Vector2(0.72, 0.5), 0.16), 0.08, 0.025, Round.paint("#e0b45a"))
	Round.slab(k, turned(up + Vector3(0, 0.02, 0.21), 0.0, 0.0, PI * 0.25), Round.rounded(Vector2(0.2, 0.2), 0.05), 0.05, 0.015, Round.paint("#c8452f"))

## SCRAP HEAP: a wheel, a cog, an oil drum, a bent pipe and a car door on a low heap of rust.
static func scrap(k: MeshKit) -> void:
	var steel := Round.paint("#a9b3ba")
	Round.pile(k, Vector3.ZERO, Vector2(0.92, 0.78), 0.34, Round.paint("#8a6a4a"), Round.paint("#a5643f"), 2.0, 0.10, 26, 5)
	Round.tyre(k, turned(Vector3(-0.42, 0.27, 0.36), 0.3, 1.05), 0.33, 0.2, Round.paint("#474747"), steel)
	Round.gear(k, turned(Vector3(0.12, 0.5, 0.26), 0.25, -0.5), 0.32, 0.1, 8, Round.paint("#e0a63c"))
	Round.barrel(k, turned(Vector3(0.5, 0.16, 0.12), 0.3, 0.35, -0.9), 0.2, 0.58, Round.paint("#c8452f"), Round.paint("#8a2f22"))
	Round.box(k, turned(Vector3(-0.2, 0.52, -0.16), 0.5, 0.75, 0.2), Vector3(0.72, 0.52, 0.08), 0.035, Round.paint("#4f9fa8"))
	Round.tube(k, [Vector3(0.05, 0.2, -0.3), Vector3(0.1, 0.75, -0.32), Vector3(0.2, 0.95, -0.3), Vector3(0.42, 1.0, -0.26)], 0.075, steel, 7, true)

## Things in the hand and on the shoulder, in the figure's own measure (grip at the origin, along +Y).
static func axe(k: MeshKit) -> void:
	Round.beam(k, Vector3(0, -0.12, 0), Vector3(0, 0.62, 0), 0.028, Round.paint("#a87245"), 6)
	Round.box(k, turned(Vector3(0.0, 0.52, 0)), Vector3(0.10, 0.12, 0.075), 0.025, Round.paint("#c8452f"))
	Round.slab(k, turned(Vector3(0.05, 0.52, 0)), PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.10, -0.12), Vector2(0.155, -0.09), Vector2(0.17, 0.0), Vector2(0.155, 0.09), Vector2(0.10, 0.12), Vector2(0.0, 0.05)]), 0.045, 0.014, Round.paint("#c3ccd2"))

static func logs(k: MeshKit) -> void:
	for i in 3:
		var at := Vector3(0, [0.0, 0.0, 0.17][i], [-0.1, 0.1, 0.0][i])
		Round.trunk(k, at - Vector3(0.44, 0, 0), at + Vector3(0.44, 0, 0), 0.105, Round.paint("#84644c"), Round.paint("#e8c48b"), 8)
