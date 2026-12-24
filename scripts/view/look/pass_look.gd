extends RefCounted
## The pass out of the valley: the mountain on both sides, a gate of beams and iron between them, and the two holes the
## Warden's brood comes out of. View only. All of it is drawn round the middle of the land; +Z is out of the valley.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Baked := preload("res://scripts/view/baked.gd")
const Camp := preload("res://scripts/view/look/raider_camp_look.gd")
## Where the gate stands, and half the width of the way through.
const GATE := 6.9
const WIDE := 2.6

static func _shown(root: Node3D, key: String, make: Callable) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.name = key.to_pascal_case()
	out.mesh = Baked.mesh(key, make)
	out.material_override = MeshKit.material()
	root.add_child(out)
	return out

static func rocks(root: Node3D) -> MeshInstance3D:
	return _shown(root, "pass_rocks", draw_rocks)

## One wing of the gate: it hangs on its post and turns there.
static func wing(root: Node3D) -> MeshInstance3D:
	return _shown(root, "pass_wing", draw_wing)

static func hole(root: Node3D) -> MeshInstance3D:
	return _shown(root, "pass_hole", draw_hole)

static func draw_rocks() -> Mesh:
	var k := MeshKit.new()
	var stone := [Round.paint("#7c868b"), Round.paint("#6a747a"), Round.paint("#8d9598")]
	var moss := Round.paint("#7a9455")
	for side in [-1.0, 1.0]:
		for row in [[4.3, 6.9, 2.7, 4.6], [6.4, 7.3, 2.6, 5.9], [7.9, 5.6, 1.7, 3.4], [3.6, 7.9, 1.6, 3.2]]:
			var i := int(row[0] * 7.0) % 3
			var at := Vector3(side * row[0], 0, row[1])
			Round.lathe(k, Things.turned(at, row[0] + side), [[row[2] * 1.0, 0.0], [row[2] * 0.92, row[3] * 0.35], [row[2] * 0.66, row[3] * 0.72], [row[2] * 0.3, row[3] * 0.96], [0.0, row[3]]], stone[i], 7)
			Round.lathe(k, Things.turned(at + Vector3(0, row[3] * 0.72, 0), row[0]), [[row[2] * 0.68, 0.0], [row[2] * 0.5, row[3] * 0.1], [0.0, row[3] * 0.14]], moss, 7)
		for i in 4: # what fell down
			var p := Vector3(side * (3.4 + 1.25 * i), 0.0, 5.3 - 0.35 * float(i % 2))
			Round.block(k, p + Vector3(0, 0.22, 0), Vector3(0.6 + 0.14 * (i % 3), 0.5, 0.55), 0.12, stone[i % 3], 0.6 * i)
		# the posts, with what the Warden left of others on them
		var post := Vector3(side * (WIDE + 0.25), 0, GATE)
		Round.block(k, post + Vector3(0, 1.75, 0), Vector3(0.62, 3.5, 0.62), 0.1, Round.paint("#6b4f35"))
		for y in [0.6, 1.8, 3.0]:
			Round.block(k, post + Vector3(0, y, 0), Vector3(0.72, 0.2, 0.72), 0.05, Round.paint("#555c60"))
		Camp.skull(k, post + Vector3(0, 3.8, 0), 0.32, Round.paint("#f0e6cf"), Round.paint("#3f3a3c"))
	Round.beam(k, Vector3(-WIDE - 0.6, 3.35, GATE), Vector3(WIDE + 0.6, 3.35, GATE), 0.22, Round.paint("#7a5a3c"), 8)
	return k.commit()

static func draw_wing() -> Mesh:
	var k := MeshKit.new()
	var wood := Round.paint("#8a6238")
	for i in 5:
		Round.block(k, Vector3(0.26 + 0.5 * i, 1.45 + 0.08 * float(i % 2), 0), Vector3(0.44, 2.8 + 0.16 * float(i % 2), 0.2), 0.06, wood.darkened(0.08 * float(i % 3)))
	for y in [0.55, 2.3]:
		Round.block(k, Vector3(1.26, y, -0.13), Vector3(2.5, 0.24, 0.1), 0.03, Round.paint("#4a4d4f"))
	Round.beam(k, Vector3(0.15, 0.6, -0.16), Vector3(2.35, 2.25, -0.16), 0.09, Round.paint("#b5562b"), 6)
	return k.commit()

static func draw_hole() -> Mesh:
	var k := MeshKit.new()
	var earth := Round.paint("#6b5648")
	Round.lathe(k, Things.turned(Vector3.ZERO), [[1.75, 0.0], [1.5, 0.3], [1.15, 0.34], [1.02, 0.1], [0.0, 0.06]], [earth, earth, earth.darkened(0.12), Round.paint("#241d1f"), Round.paint("#171214")], 12)
	for i in 6: # ribs round it
		var a := TAU * float(i) / 6.0
		var foot := Vector3(cos(a) * 1.35, 0.2, sin(a) * 1.35)
		Round.tube(k, [foot, foot + Vector3(cos(a) * 0.15, 0.55, sin(a) * 0.15), foot + Vector3(-cos(a) * 0.45, 0.95, -sin(a) * 0.45)], 0.09, Round.paint("#e8dcc0"), 6)
	return k.commit()
