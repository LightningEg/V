extends RefCounted
## AMMO BENCH: a sturdy bench with a press, brass shells in rows and a crate with a red stripe.
##  L1 the bench.  L2 a little roof.  L3 a second press and a stack of full crates.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var olive := Round.paint("#6f8a4a")
	var brass := Round.paint("#e0b03c")
	var iron := Round.paint("#58606a")
	var wood := Round.paint("#b98850")
	Round.pad(k, size - Vector2(0.04, 0.04), 0.08, 0.4, Round.paint(Things.EARTH))
	Round.block(k, Vector3(0, 0.66, 0.02), Vector3(1.42, 0.13, 0.7), 0.05, wood)
	for sx in [-0.58, 0.58]:
		Round.block(k, Vector3(sx, 0.34, 0.02), Vector3(0.16, 0.6, 0.58), 0.05, wood.darkened(0.2))
	for sx in ([-0.42] if level < 3 else [-0.48, -0.08]):
		Round.block(k, Vector3(sx, 0.8, -0.08), Vector3(0.28, 0.18, 0.3), 0.05, iron)
		Round.beam(k, Vector3(sx, 0.86, -0.08), Vector3(sx, 1.2, -0.08), 0.07, iron.lightened(0.1), 8)
		Round.beam(k, Vector3(sx, 1.16, -0.08), Vector3(sx + 0.1, 1.3, 0.24), 0.035, Round.paint("#c8452f"), 6)
	for i in 5:
		Round.lathe(k, Things.turned(Vector3(0.12 + 0.12 * i, 0.72, 0.18)), [[0.042, 0.0], [0.042, 0.15], [0.02, 0.24], [0.0, 0.25]], [brass, brass, Round.paint("#c86f4a"), Round.paint("#c86f4a")], 7)
	for i in level:
		var at := Vector3(0.38 - 0.4 * (i % 2), 0.08 + 0.3 * float(i / 2), 0.62)
		Round.block(k, at + Vector3(0, 0.15, 0), Vector3(0.38, 0.28, 0.28), 0.05, olive)
		Round.block(k, at + Vector3(0, 0.15, 0), Vector3(0.1, 0.3, 0.3), 0.03, Round.paint("#c8452f"))
	var top := 1.3
	if level >= 2:
		top = Things.shed(k, Vector3(0, 0.05, -0.2), Vector3(1.3, 1.45, 0.75), olive, Round.paint("#f1ddb0"), 5, 0.35)
	return {"height": top, "work": Vector3(-0.2, 0.9, 0.2)}
