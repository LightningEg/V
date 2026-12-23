extends RefCounted
## BASTION: what a tower on the wall stands on: the wall itself, grown wide enough to carry it. Its material is the
## level of the wall below ("base"); the stretches to the neighbours are drawn by wall_runs.gd in the same material.
##  L1 a crib of logs with a plank deck and a ladder.  L2 brick with a stone rim.  L3 concrete with steel corners.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const Wall := preload("res://scripts/view/look/buildings/wall.gd")
## Half its width, and how far it stands over the wall beside it.
const HALF := 0.84
const OVER := 0.22

static func high(level: int) -> float:
	return float(Wall.HEIGHT[clampi(level, 1, 3) - 1]) + OVER

static func build(k: MeshKit, level: int) -> void:
	var h := high(level)
	match level:
		1:
			k.block(Vector3(0, h * 0.5, 0), Vector3(HALF * 1.5, h * 0.96, HALF * 1.5), Pal.color("wood_dark"))
			for i in 5:
				var at := lerpf(-HALF + 0.14, HALF - 0.14, i / 4.0)
				var tone: Color = Pal.color("wood").darkened(0.07 * float((i * 3) % 4))
				for s in [-1.0, 1.0]:
					k.post(Vector3(at, 0, s * (HALF - 0.12)), 0.17, h - 0.05, tone, 8)
					if i > 0 and i < 4:
						k.post(Vector3(s * (HALF - 0.12), 0, at), 0.17, h - 0.05, tone, 8)
			for s in [-1.0, 1.0]:
				k.block(Vector3(0, h * 0.62, s * HALF), Vector3(HALF * 2.05, 0.11, 0.12), Pal.color("wood_dark"))
				k.block(Vector3(s * HALF, h * 0.62, 0), Vector3(0.12, 0.11, HALF * 2.05), Pal.color("wood_dark"))
			for i in 4:
				k.block(Vector3(-0.66 + 0.44 * i, h, 0), Vector3(0.42, 0.1, HALF * 2.12), Pal.color("wood_light").darkened(0.05 * (i % 2)))
		2:
			k.block(Vector3(0, h * 0.5, 0), Vector3(HALF * 1.9, h, HALF * 1.9), Wall.BRICK)
			k.block(Vector3(0, 0.15, 0), Vector3(HALF * 2.1, 0.3, HALF * 2.1), Pal.color("concrete_light").darkened(0.2))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					k.block(Vector3(sx * HALF * 0.9, h * 0.5, sz * HALF * 0.9), Vector3(0.24, h, 0.24), Wall.BRICK.darkened(0.18))
			k.block(Vector3(0, h, 0), Vector3(HALF * 2.14, 0.14, HALF * 2.14), Pal.color("concrete_light").darkened(0.08))
		_:
			k.block(Vector3(0, h * 0.5, 0), Vector3(HALF * 1.86, h, HALF * 1.86), Pal.color("concrete").lightened(0.05))
			k.block(Vector3(0, 0.18, 0), Vector3(HALF * 2.1, 0.36, HALF * 2.1), Pal.color("concrete_dark"))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					k.block(Vector3(sx * HALF * 0.9, h * 0.5, sz * HALF * 0.9), Vector3(0.2, h, 0.2), Pal.color("storage_bluegrey").darkened(0.2))
			k.block(Vector3(0, h * 0.55, 0), Vector3(HALF * 1.96, 0.16, HALF * 1.96), Pal.color("storage_bluegrey").darkened(0.12))
			k.block(Vector3(0, h, 0), Vector3(HALF * 2.14, 0.14, HALF * 2.14), Pal.color("storage_bluegrey"))
	if level == 1:
		for sx in [-0.17, 0.17]:
			k.block(Vector3(sx, h * 0.5, HALF + 0.1), Vector3(0.06, h, 0.06), Pal.color("wood_light"))
		for i in 5:
			k.block(Vector3(0, 0.2 + 0.28 * i, HALF + 0.1), Vector3(0.36, 0.05, 0.05), Pal.color("wood_light"))
