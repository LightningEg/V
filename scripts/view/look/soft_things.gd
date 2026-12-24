extends RefCounted
## Parts the rounded buildings share, and the smaller things of the new look: palisade, gate, scrap heap,
## lamps, balls, boards. Drawn with round_kit.gd; every model is one mesh. View only.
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

# --- parts every house shares ---------------------------------------------------------------------
const WALL := "#f3e3c0"
const BEAM := "#8d5f3c"
const STONE := "#a59c8d"
const EARTH := "#94815f"

## A house: stone foot, thick walls, corner posts and a soft vaulted roof in strips with a thick ridge along X.
## `at` = the middle of its floor, `size` = width, wall height, depth. Returns the top of the ridge.
static func hut(k: MeshKit, at: Vector3, size: Vector3, wall: Color, tile: Color, tile2: Color, strips: int = 7, rise: float = 1.0) -> float:
	var beam := Round.paint(BEAM)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	Round.block(k, at + Vector3(0, 0.15, 0), Vector3(size.x + 0.14, 0.34, size.z + 0.14), 0.1, Round.paint(STONE))
	Round.block(k, at + Vector3(0, size.y * 0.5 + 0.1, 0), Vector3(size.x, size.y, size.z), 0.16, wall)
	for sx in [-1.0, 1.0]:
		Round.slab(k, turned(at + Vector3(sx * (hx - 0.11), size.y, 0), PI * 0.5), Round.rounded(Vector2(size.z * 0.84, rise * 1.1), rise * 0.5, 4), 0.18, 0.0, wall.darkened(0.05))
		for sz in [-1.0, 1.0]:
			Round.beam(k, at + Vector3(sx * hx * 0.97, 0.1, sz * hz * 0.95), at + Vector3(sx * hx * 0.97, size.y + 0.08, sz * hz * 0.95), 0.09, beam, 7)
	Round.beam(k, at + Vector3(-hx, size.y, hz * 0.98), at + Vector3(hx, size.y, hz * 0.98), 0.08, beam, 7)
	Round.roof(k, turned(at + Vector3(0, size.y, 0)), Vector3(size.x + 0.44, rise, size.z + 0.5), 0.18, tile, tile2, strips)
	Round.beam(k, at + Vector3(-hx - 0.24, size.y + rise - 0.02, 0), at + Vector3(hx + 0.24, size.y + rise - 0.02, 0), 0.1, tile.darkened(0.25), 7)
	return at.y + size.y + rise + 0.08

## A warm window in the wall that looks to +Z; `flowers` puts a box under it.
static func window(k: MeshKit, at: Vector3, size: float = 0.5, flowers: bool = false, yaw: float = 0.0) -> void:
	var beam := Round.paint(BEAM)
	var turn := turned(at, yaw)
	Round.box(k, turn, Vector3(size + 0.15, size + 0.15, 0.13), 0.05, beam)
	Round.box(k, turn * turned(Vector3(0, 0, 0.05)), Vector3(size, size, 0.09), 0.03, lamp("#ffd988", 0.55))
	Round.box(k, turn * turned(Vector3(0, 0, 0.1)), Vector3(0.05, size, 0.03), 0.012, beam)
	Round.box(k, turn * turned(Vector3(0, 0, 0.1)), Vector3(size, 0.05, 0.03), 0.012, beam)
	if flowers:
		Round.box(k, turn * turned(Vector3(0, -size * 0.5 - 0.15, 0.12)), Vector3(size + 0.2, 0.17, 0.2), 0.05, beam.lightened(0.08))
		for i in 4:
			var spot: Vector3 = turn * Vector3((i - 1.5) * size * 0.3, -size * 0.5 - 0.02, 0.14)
			ball(k, spot, 0.09, Round.paint("#5f9a46"), 6, 4)
			ball(k, spot + Vector3(0, 0.08, 0.03), 0.05, Round.paint(["#f2718a", "#ffd35c", "#f7f0dc"][i % 3]), 6, 3)

## A round-topped door, its threshold at `at`.
static func door(k: MeshKit, at: Vector3, color: Color, tall: float = 1.2, wide: float = 0.62) -> void:
	for row in [[wide + 0.2, 0.0, 0.16, Round.paint(BEAM)], [wide, 0.07, 0.12, color]]:
		var r: float = row[0] * 0.5
		var arch := PackedVector2Array([Vector2(-r, 0.0), Vector2(r, 0.0)])
		for i in 9:
			arch.append(Vector2(0, tall - wide * 0.5) + Vector2.from_angle(PI * i / 8.0) * r)
		Round.slab(k, turned(at + Vector3(0, 0, row[1])), arch, row[2], 0.03, row[3])
	ball(k, at + Vector3(wide * 0.3, tall * 0.5, 0.15), 0.045, Round.paint("#e6c06a"), 6, 4)
	Round.block(k, at + Vector3(0, -0.08, 0.3), Vector3(wide + 0.35, 0.16, 0.42), 0.06, Round.paint(STONE).lightened(0.08))

## A stone chimney with a clay pot; returns where its smoke leaves.
static func chimney(k: MeshKit, foot: Vector3, tall: float, wide: float = 0.42) -> Vector3:
	var stone := Round.paint(STONE)
	Round.block(k, foot + Vector3(0, tall * 0.5, 0), Vector3(wide, tall, wide), 0.07, stone)
	Round.block(k, foot + Vector3(0, tall, 0), Vector3(wide + 0.14, 0.13, wide + 0.14), 0.05, stone.darkened(0.15))
	var r := wide * 0.36
	Round.lathe(k, turned(foot + Vector3(0, tall + 0.04, 0)), [[r, 0.0], [r * 0.85, 0.22], [r * 1.1, 0.24], [r * 1.1, 0.3], [r * 0.7, 0.3], [r * 0.5, 0.2], [0.0, 0.2]], Round.paint("#b0503f"), 9)
	return foot + Vector3(0, tall + 0.35, 0)

## An open shed: four posts and a round striped roof. `at` = the middle of its floor. Returns the top.
static func shed(k: MeshKit, at: Vector3, size: Vector3, color: Color, second: Color, strips: int = 7, rise: float = 0.7) -> float:
	var post := Round.paint("#9b6b42")
	for sx in [-0.5, 0.5]:
		for sz in [-0.5, 0.5]:
			Round.beam(k, at + Vector3(sx * size.x, 0, sz * size.z), at + Vector3(sx * size.x, size.y, sz * size.z), 0.09, post, 7)
		Round.beam(k, at + Vector3(sx * size.x, size.y - 0.04, -size.z * 0.55), at + Vector3(sx * size.x, size.y - 0.04, size.z * 0.55), 0.075, post, 7)
	Round.roof(k, turned(at + Vector3(0, size.y - 0.02, 0)), Vector3(size.x + 0.5, rise, size.z + 0.5), 0.15, color, second, strips)
	return at.y + size.y + rise

static func crate(k: MeshKit, at: Vector3, size: float, wood: Color, yaw: float = 0.0) -> void:
	Round.block(k, at + Vector3(0, size * 0.5, 0), Vector3(size, size, size) * 0.94, size * 0.07, wood, yaw)
	var turn := turned(at, yaw)
	for sx in [-0.5, 0.5]:
		for sz in [-0.5, 0.5]:
			Round.box(k, turn * turned(Vector3(sx * size * 0.88, size * 0.5, sz * size * 0.88)), Vector3(size * 0.15, size, size * 0.15), size * 0.04, wood.darkened(0.2))
	for y in [0.07, 0.93]:
		Round.box(k, turn * turned(Vector3(0, size * y, 0)), Vector3(size * 1.02, size * 0.13, size * 1.02), size * 0.04, wood.darkened(0.12))

## A filled sack standing on `at`.
static func sack(k: MeshKit, at: Vector3, r: float, cloth: Color, tie: Color) -> void:
	Round.lathe(k, turned(at, at.x * 3.0), [[0.0, 0.0], [r * 0.8, 0.02], [r, r * 0.5], [r * 0.9, r * 1.2], [r * 0.35, r * 1.65], [r * 0.32, r * 1.75], [r * 0.5, r * 2.0], [0.0, r * 1.95]], [cloth, cloth, cloth, cloth, tie, tie, cloth, cloth], 9)

## A house whose gable looks to the front: like `hut`, but its ridge runs along Z. `size` = width, wall height, depth.
static func hall(k: MeshKit, at: Vector3, size: Vector3, wall: Color, tile: Color, tile2: Color, strips: int = 7, rise: float = 1.0) -> float:
	var kept := k.frame
	k.frame = kept * turned(at, PI * 0.5)
	hut(k, Vector3.ZERO, Vector3(size.z, size.y, size.x), wall, tile, tile2, strips, rise)
	k.frame = kept
	return at.y + size.y + rise + 0.08

## A tent: cloth over a ridge along Z, its front open and dark, two crossed poles at each end. `size` = width, height, depth.
static func tent(k: MeshKit, at: Vector3, size: Vector3, cloth: Color, cloth2: Color, yaw: float = 0.0, strips: int = 4) -> void:
	var turn := turned(at, yaw)
	var pole := Round.paint(BEAM)
	Round.roof(k, turn * turned(Vector3(0, 0.05, 0), PI * 0.5), Vector3(size.z, size.y, size.x), 0.09, cloth, cloth2, strips)
	Round.slab(k, turn * turned(Vector3(0, size.y * 0.42, size.z * 0.5 - 0.2)), Round.rounded(Vector2(size.x * 0.62, size.y * 0.8), size.x * 0.26, 4), 0.06, 0.0, Round.paint("#3a2c22"))
	Round.slab(k, turn * turned(Vector3(0, size.y * 0.42, -size.z * 0.5 + 0.12)), Round.rounded(Vector2(size.x * 0.8, size.y * 0.8), size.x * 0.3, 4), 0.06, 0.0, cloth.darkened(0.2))
	for z in [-size.z * 0.5 - 0.02, size.z * 0.5 + 0.02]:
		for sx in [-1.0, 1.0]:
			Round.beam(k, turn * Vector3(sx * size.x * 0.42, 0, z), turn * Vector3(-sx * 0.14, size.y + 0.32, z), 0.045, pole, 6)

## A ring of stones with crossed logs; the flame is its own light.
static func fire(k: MeshKit, at: Vector3, r: float = 0.36) -> void:
	for i in 7:
		var a := TAU * i / 7.0
		ball(k, at + Vector3(cos(a) * r, 0.05, sin(a) * r), r * 0.3, Round.paint("#8f887c").darkened(0.06 * (i % 3)), 6, 4)
	for a in [0.4, 2.0]:
		Round.beam(k, at + Vector3(cos(a), 0.0, sin(a)) * r * 0.8 + Vector3(0, 0.07, 0), at - Vector3(cos(a), 0.0, sin(a)) * r * 0.8 + Vector3(0, 0.14, 0), r * 0.15, Round.paint("#6b4a33"), 6)
	flame(k, at + Vector3(0, 0.08, 0), r * 0.62, r * 1.7)

static func flame(k: MeshKit, at: Vector3, r: float, tall: float) -> void:
	Round.lathe(k, turned(at), [[0.0, 0.0], [r * 0.8, tall * 0.1], [r, tall * 0.3], [r * 0.55, tall * 0.62], [0.0, tall]], lamp("#ff8a35", 0.9), 7)
	Round.lathe(k, turned(at + Vector3(r * 0.25, 0, r * 0.3)), [[0.0, 0.0], [r * 0.6, tall * 0.12], [r * 0.5, tall * 0.34], [0.0, tall * 0.72]], lamp("#ffdc6a", 1.0), 6)

## A pole with a cloth that hangs from an arm and ends in a point.
static func banner(k: MeshKit, at: Vector3, tall: float, cloth: Color, wide: float = 0.5, yaw: float = 0.0) -> void:
	var pole := Round.paint(BEAM)
	var turn := turned(at, yaw)
	Round.beam(k, at, at + Vector3(0, tall, 0), 0.05, pole, 6)
	ball(k, at + Vector3(0, tall + 0.05, 0), 0.085, Round.paint("#e6c06a"), 7, 4)
	Round.beam(k, turn * Vector3(-0.05, tall - 0.12, 0), turn * Vector3(wide + 0.1, tall - 0.12, 0), 0.035, pole, 5)
	Round.slab(k, turn * turned(Vector3(0.05 + wide * 0.5, tall - 0.16, 0)), PackedVector2Array([Vector2(-wide * 0.5, 0), Vector2(-wide * 0.5, -wide * 1.35), Vector2(0, -wide * 1.8), Vector2(wide * 0.5, -wide * 1.35), Vector2(wide * 0.5, 0)]), 0.045, 0.0, cloth)

## A round course of a tower or oven, standing at height `low`.
static func drum(k: MeshKit, at: Vector3, bottom: float, top: float, tall: float, color: Color, sides: int = 14, soft: float = 0.05) -> void:
	Round.lathe(k, turned(at), [[0.0, 0.0], [bottom - soft, 0.0], [bottom, soft], [top, tall - soft], [top - soft, tall], [0.0, tall]], color, sides)

## A lantern standing on `at`.
static func lantern(k: MeshKit, at: Vector3, s: float = 1.0) -> void:
	var iron := Round.paint("#565d66")
	Round.block(k, at + Vector3(0, 0.03, 0) * s, Vector3(0.2, 0.06, 0.2) * s, 0.025 * s, iron)
	Round.block(k, at + Vector3(0, 0.17, 0) * s, Vector3(0.15, 0.22, 0.15) * s, 0.04 * s, lamp("#ffd070", 0.8))
	Round.lathe(k, turned(at + Vector3(0, 0.27, 0) * s), [[0.13 * s, 0.0], [0.1 * s, 0.05 * s], [0.0, 0.11 * s]], iron, 7)

## A small ball.
static func ball(k: MeshKit, at: Vector3, r: float, color: Color, sides: int = 8, rows: int = 5) -> void:
	var out: Array = []
	for i in rows + 1:
		var a := -PI * 0.5 + PI * i / rows
		out.append([cos(a) * r, sin(a) * r])
	Round.lathe(k, turned(at), out, color, sides)

## One log of a palisade: round, bark below, a pale soft point.
static func pale(k: MeshKit, at: Vector3, r: float, tall: float, shade: float = 0.0) -> void:
	var bark := Round.paint("#a5764a").darkened(shade)
	var cut := Round.paint("#ecca92")
	Round.lathe(k, turned(at, at.x + at.z), [[r * 1.08, 0.0], [r, tall], [r, tall], [r * 0.72, tall + r * 0.7], [r * 0.25, tall + r * 1.15], [0.0, tall + r * 1.2]], [bark, bark, cut.darkened(0.12), cut, cut, cut], 8)

## A gate round its own origin, the way through along Z: two stout posts with lanterns, a round beam with a sign, two
## leaves that stand open. `level` 1 wood, 2 brick, 3 steel.
static func gate(k: MeshKit, level: int, h: float) -> void:
	var post := Round.paint(["#8d5f3c", "#9c5440", "#aeb4b4"][level - 1])
	var leaf := Round.paint(["#c08d55", "#a8764a", "#5f7f94"][level - 1])
	var beam := Round.paint(["#9b6b42", "#8d5f3c", "#5f7f94"][level - 1])
	var iron := Round.paint("#565d66")
	for sx in [-1.0, 1.0]:
		var p := Vector3(sx * 0.76, 0, 0)
		Round.lathe(k, turned(p), [[0.23, 0.0], [0.2, 0.3], [0.19, h], [0.25, h + 0.02], [0.25, h + 0.11], [0.16, h + 0.23], [0.0, h + 0.28]], [post.darkened(0.15), post, post, iron, iron, iron, iron], 10)
		Round.beam(k, p + Vector3(0, 1.5, 0.15), p + Vector3(0, 1.5, 0.34), 0.03, iron, 6)
		Round.block(k, p + Vector3(0, 1.34, 0.34), Vector3(0.17, 0.22, 0.17), 0.05, lamp("#ffd070", 0.8))
		var turn := turned(Vector3(sx * 0.6, 0, 0.16), -sx * 1.2)
		for i in 2:
			Round.box(k, turn * turned(Vector3(-sx * (0.13 + 0.26 * i), 0.75 + 0.05 * i, 0)), Vector3(0.25, 1.3 + 0.1 * i, 0.1), 0.045, leaf.darkened(0.08 * i))
		for y in [0.4, 1.1]:
			Round.box(k, turn * turned(Vector3(-sx * 0.27, y, 0)), Vector3(0.56, 0.09, 0.15), 0.03, iron)
	var up := Vector3(0, h - 0.16, 0)
	Round.tube(k, [up + Vector3(-0.76, 0, 0), up + Vector3(-0.42, 0.16, 0), up + Vector3(0, 0.22, 0), up + Vector3(0.42, 0.16, 0), up + Vector3(0.76, 0, 0)], 0.11, beam, 8)
	Round.slab(k, turned(up + Vector3(0, 0.02, 0.14)), Round.rounded(Vector2(0.56, 0.4), 0.13), 0.07, 0.02, Round.paint("#e0b45a"))
	Round.slab(k, turned(up + Vector3(0, 0.02, 0.18), 0.0, 0.0, PI * 0.25), Round.rounded(Vector2(0.16, 0.16), 0.04), 0.05, 0.015, Round.paint("#c8452f"))

## SCRAP HEAP: a wheel, a cog, an oil drum, a bent pipe and a car door on a low heap of rust.
static func scrap(k: MeshKit) -> void:
	var steel := Round.paint("#a9b3ba")
	Round.pile(k, Vector3.ZERO, Vector2(0.92, 0.78), 0.34, Round.paint("#8a6a4a"), Round.paint("#a5643f"), 2.0, 0.10, 26, 5)
	Round.tyre(k, turned(Vector3(-0.42, 0.27, 0.36), 0.3, 1.05), 0.33, 0.2, Round.paint("#474747"), steel)
	Round.gear(k, turned(Vector3(0.12, 0.5, 0.26), 0.25, -0.5), 0.32, 0.1, 8, Round.paint("#e0a63c"))
	Round.barrel(k, turned(Vector3(0.5, 0.16, 0.12), 0.3, 0.35, -0.9), 0.2, 0.58, Round.paint("#c8452f"), Round.paint("#8a2f22"))
	Round.box(k, turned(Vector3(-0.2, 0.52, -0.16), 0.5, 0.75, 0.2), Vector3(0.72, 0.52, 0.08), 0.035, Round.paint("#4f9fa8"))
	Round.tube(k, [Vector3(0.05, 0.2, -0.3), Vector3(0.1, 0.75, -0.32), Vector3(0.2, 0.95, -0.3), Vector3(0.42, 1.0, -0.26)], 0.075, steel, 7, true)
