extends RefCounted
## WALL: one strong post with a cap. The stretches between neighbouring posts, gates and towers are drawn together by
## wall_runs.gd, so a row of walls reads as one line.
##  L1 a palisade of logs.  L2 brick with a stone cap.  L3 concrete and steel.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const HEIGHT := [1.35, 1.6, 1.85]

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, _size: Vector2) -> Dictionary:
	var h: float = HEIGHT[level - 1]
	match level:
		1:
			for p in [Vector2(-0.17, -0.12), Vector2(0.17, -0.14), Vector2(-0.16, 0.18), Vector2(0.18, 0.16)]:
				Things.pale(k, Vector3(p.x, 0, p.y), 0.19, h + 0.16 - absf(p.x + p.y) * 0.4, 0.1 * absf(p.x - p.y))
			Things.drum(k, Vector3(0, 0.42, 0.02), 0.42, 0.42, 0.1, Round.paint("#d8c08a"), 10, 0.03)
			Things.drum(k, Vector3(0, 0.95, 0.02), 0.41, 0.41, 0.1, Round.paint("#d8c08a"), 10, 0.03)
		2:
			Things.drum(k, Vector3.ZERO, 0.48, 0.45, 0.26, Round.paint("#a59c8d"), 11)
			Things.drum(k, Vector3(0, 0.22, 0), 0.41, 0.38, h - 0.22, Round.paint("#b0604a"), 11)
			Things.drum(k, Vector3(0, h - 0.02, 0), 0.47, 0.44, 0.17, Round.paint("#c6bca9"), 11)
			Things.ball(k, Vector3(0, h + 0.24, 0), 0.2, Round.paint("#c6bca9"), 9, 5)
		_:
			Things.drum(k, Vector3.ZERO, 0.5, 0.47, 0.28, Round.paint("#8d9296"), 11)
			Things.drum(k, Vector3(0, 0.24, 0), 0.42, 0.4, h - 0.24, Round.paint("#d9dbd6"), 11)
			Things.drum(k, Vector3(0, h * 0.5 - 0.08, 0), 0.45, 0.45, 0.17, Round.paint("#5f7f94"), 11)
			Things.drum(k, Vector3(0, h - 0.02, 0), 0.49, 0.44, 0.2, Round.paint("#5f7f94"), 11)
	return {"height": h + 0.3}
