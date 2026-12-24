extends RefCounted
## BASTION: what a tower on the wall stands on: the wall itself, grown wide enough to carry it. Its material is the
## level of the wall below ("base"); the stretches to the neighbours are drawn by wall_runs.gd in the same material.
##  L1 a ring of round logs with a plank deck and a ladder.  L2 round brick with a stone rim.  L3 pale stone and steel.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

const Wall := preload("res://scripts/view/look/buildings/wall.gd")
## Half its width, and how far it stands over the wall beside it.
const HALF := 0.84
const OVER := 0.22

static func high(level: int) -> float:
	return float(Wall.HEIGHT[clampi(level, 1, 3) - 1]) + OVER

static func build(k: MeshKit, level: int) -> void:
	var h := high(level)
	if level == 1:
		var light := Round.paint("#d9a868")
		for i in 14:
			var a := TAU * i / 14.0
			Round.beam(k, Vector3(cos(a), 0, sin(a)) * (HALF - 0.1), Vector3(cos(a), 0, sin(a)) * (HALF - 0.1) + Vector3(0, h - 0.02, 0), 0.185, Round.paint("#a5764a").darkened(0.05 * ((i * 3) % 4)), 7)
		Things.drum(k, Vector3(0, h * 0.58, 0), HALF + 0.09, HALF + 0.09, 0.12, Round.paint(Things.BEAM), 14)
		Things.drum(k, Vector3(0, h - 0.06, 0), HALF + 0.05, HALF + 0.05, 0.11, light, 16, 0.03)
		for sx in [-0.17, 0.17]:
			Round.beam(k, Vector3(sx, 0, HALF + 0.22), Vector3(sx, h, HALF + 0.1), 0.035, light, 6)
		for i in 5:
			var y := 0.2 + 0.28 * i
			Round.beam(k, Vector3(-0.17, y, HALF + 0.22 - 0.12 * y / h), Vector3(0.17, y, HALF + 0.22 - 0.12 * y / h), 0.028, light, 5)
		return
	var body := Round.paint("#b0604a") if level == 2 else Round.paint("#d9dbd6")
	var rim := Round.paint("#c6bca9") if level == 2 else Round.paint("#5f7f94")
	Things.drum(k, Vector3.ZERO, HALF + 0.1, HALF + 0.05, 0.32, Round.paint(Things.STONE), 16)
	Things.drum(k, Vector3(0, 0.26, 0), HALF, HALF - 0.05, h - 0.26, body, 16)
	Things.drum(k, Vector3(0, h * 0.55, 0), HALF + 0.02, HALF + 0.02, 0.14, body.lightened(0.14) if level == 2 else rim, 16)
	Things.drum(k, Vector3(0, h - 0.1, 0), HALF + 0.08, HALF + 0.08, 0.17, rim, 16, 0.04)
