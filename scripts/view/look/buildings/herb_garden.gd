extends RefCounted
## HERB GARDEN: raised beds full of flowers and herbs in front of a round glasshouse.
##  L1 beds and a potting table.  L2 the glasshouse.  L3 a still that makes medicine from the leaves.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var wood := Round.paint("#a8764a")
	var soil := Round.paint("#6d4d35")
	var green := Round.paint("#5f9a46")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH))
	var petals := ["#f2718a", "#b48be0", "#ffd35c", "#f7f0dc"]
	for b in 4:
		var at := Vector3(-0.85 if b % 2 == 0 else 0.85, 0.08, 0.35 + 0.95 * float(b / 2))
		Round.block(k, at + Vector3(0, 0.14, 0), Vector3(1.45, 0.3, 0.74), 0.07, wood.darkened(0.05 * b))
		Round.block(k, at + Vector3(0, 0.26, 0), Vector3(1.28, 0.12, 0.58), 0.05, soil)
		for i in 8:
			var p := at + Vector3(-0.51 + 0.34 * (i % 4), 0.38, -0.14 + 0.28 * float(i / 4))
			Things.ball(k, p, 0.13, green.lightened(0.05 * (i % 3)), 7, 4)
			if b != 1:
				Things.ball(k, p + Vector3(0.02, 0.12, 0.03), 0.07, Round.paint(petals[b]), 6, 4)
	var top := 1.7
	if level == 1:
		Round.block(k, Vector3(0, 0.7, -1.15), Vector3(2.4, 0.12, 0.62), 0.05, wood.lightened(0.1))
		for sx in [-1.05, 1.05]:
			Round.beam(k, Vector3(sx, 0.05, -1.15), Vector3(sx, 0.7, -1.15), 0.08, wood, 7)
		for i in 4:
			var at := Vector3(-0.85 + 0.55 * i, 0.76, -1.15)
			Round.lathe(k, Things.turned(at), [[0.1, 0.0], [0.15, 0.2], [0.17, 0.2], [0.17, 0.26], [0.0, 0.26]], Round.paint("#c86f4a"), 9)
			Things.ball(k, at + Vector3(0, 0.36, 0), 0.16, green, 7, 5)
	else:
		var glass := Round.paint("#a9dbe0")
		var frame := Round.paint("#f1ead4")
		Round.block(k, Vector3(0, 0.3, -1.0), Vector3(3.0, 0.46, 1.4), 0.08, Round.paint(Things.STONE))
		Round.block(k, Vector3(0, 0.9, -1.0), Vector3(2.8, 0.9, 1.2), 0.1, glass)
		Round.roof(k, Things.turned(Vector3(0, 1.3, -1.0)), Vector3(3.0, 0.75, 1.45), 0.1, glass, frame, 11)
		for i in 6:
			Round.beam(k, Vector3(-1.4 + 0.56 * i, 0.45, -0.38), Vector3(-1.4 + 0.56 * i, 1.36, -0.38), 0.045, frame, 6)
		Round.beam(k, Vector3(-1.45, 1.34, -0.38), Vector3(1.45, 1.34, -0.38), 0.055, frame, 6)
		Things.door(k, Vector3(0, 0.12, -0.36), green, 1.05, 0.5)
		top = 2.15
	if level >= 3:
		Round.lathe(k, Things.turned(Vector3(1.4, 0.08, -0.05)), [[0.2, 0.0], [0.28, 0.12], [0.3, 0.42], [0.14, 0.62], [0.1, 0.8], [0.0, 0.82]], Round.paint("#d08a4e"), 11)
		Round.tube(k, [Vector3(1.4, 0.86, -0.05), Vector3(1.4, 1.02, 0.05), Vector3(1.2, 1.02, 0.3), Vector3(1.05, 0.8, 0.42)], 0.045, Round.paint("#e0a860"), 7)
	return {"height": top, "work": Vector3(0, 0.6, 1.2), "flag": Vector3(-1.45, 1.35, -0.6)}
