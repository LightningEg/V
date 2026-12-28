extends RefCounted
## SALT PAN: flat basins of sea water with white rims, and heaps of salt raked together beside them.
##  L1 two basins and a heap.  L2 a third basin and a wheel that lifts the water.  L3 a roof over the sacks.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var salt := Round.paint("#f7f4ea")
	var shade := Round.paint("#d5dfe4")
	var water := Round.paint("#6fc3d6")
	var wood := Round.paint("#b57f4c")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint("#d8cba6"))
	var basins := [[-0.85, -0.85, 1.5, 1.4], [0.85, -0.85, 1.5, 1.4], [-0.85, 0.7, 1.5, 1.2]]
	for i in 2 if level == 1 else 3:
		var row: Array = basins[i]
		var at := Vector3(row[0], 0.1, row[1])
		Round.block(k, at + Vector3(0, 0.05, 0), Vector3(row[2], 0.2, row[3]), 0.09, salt)
		Round.block(k, at + Vector3(0, 0.13, 0), Vector3(row[2] - 0.26, 0.08, row[3] - 0.26), 0.03, water.lightened(0.12 * i))
		Round.pile(k, at + Vector3(0.3 - 0.25 * i, 0.12, 0.2), Vector2(0.2, 0.17), 0.13, salt, shade, 2.0 + i, 0.2, 9, 3)
	# the heaps, bigger with every level
	for i in [2, 3, 4][level - 1]:
		var big := 0.36 + 0.07 * level if i == 0 else 0.26
		var spot := [Vector3(1.0, 0.06, 0.65), Vector3(1.45, 0.06, 1.35), Vector3(0.45, 0.06, 1.4), Vector3(0.3, 0.06, 0.6)][i] as Vector3
		Round.pile(k, spot, Vector2(big, big), big * 1.25, salt, Color.WHITE, 5.0 + i, 0.14, 12, 5)
	# the rake
	Round.beam(k, Vector3(-1.5, 0.12, 1.5), Vector3(-0.3, 0.42, 1.62), 0.035, wood, 6)
	Round.block(k, Vector3(-0.26, 0.4, 1.62), Vector3(0.08, 0.1, 0.42), 0.03, wood.darkened(0.12))
	var out := {"height": 0.9, "smoke": Vector3(0, 0.6, 0), "work": Vector3(-0.2, 0.35, -0.2), "flag": Vector3(1.6, 0.1, -1.6)}
	if level >= 2: # it turns where the first two basins meet
		var hub := Vector3(0.0, 0.62, -1.45)
		for sz in [-0.18, 0.18]:
			Round.beam(k, hub + Vector3(-0.28, -0.56, sz), hub + Vector3(0, 0.02, sz), 0.045, wood, 6)
			Round.beam(k, hub + Vector3(0.28, -0.56, sz), hub + Vector3(0, 0.02, sz), 0.045, wood, 6)
		var wheel := MeshKit.new()
		wheel.grounded = false
		for n in 6:
			var a := TAU * n / 6.0
			Round.beam(wheel, Vector3.ZERO, Vector3(cos(a) * 0.46, sin(a) * 0.46, 0), 0.035, wood, 5)
			Round.block(wheel, Vector3(cos(a) * 0.5, sin(a) * 0.5, 0), Vector3(0.16, 0.16, 0.24), 0.04, Round.paint("#3f7fa8"))
		out["spin"] = {"kit": wheel, "at": hub, "axis": Vector3.BACK, "speed": 0.8 if level == 2 else 1.1}
		out["height"] = 1.3
	if level >= 3:
		var top := Things.shed(k, Vector3(1.0, 0.05, 1.2), Vector3(1.4, 1.2, 1.0), Round.paint("#3f7fa8"), Round.paint("#f1ddb0"), 5, 0.4)
		out["height"] = maxf(1.4, top)
	return out
