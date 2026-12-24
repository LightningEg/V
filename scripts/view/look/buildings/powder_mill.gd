extends RefCounted
## POWDER MILL: a stout stone house with a red-and-cream roof and two big millstones that turn outside, kegs in front.
##  L1 the house and one stone.  L2 a second stone and a chimney.  L3 an iron drum, a stack of kegs and a lamp.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var stone := Round.paint("#c9c2b4")
	var dark := Round.paint("#8f8c88")
	var wood := Round.paint("#a5764a")
	var iron := Round.paint("#565d66")
	var red := Round.paint("#c8452f")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint("#a99b80"))
	# the house, thick walls and a buttress on each side: what is made here may blow up
	var top := Things.hut(k, Vector3(-0.35, 0.05, -0.65), Vector3(2.3, 1.45, 1.7), stone, red, Round.paint("#f1ddb0"), 6, 0.85)
	Things.door(k, Vector3(-0.35, 0.08, 0.24), wood, 1.1, 0.66)
	for sx in [-1.38, 0.68]:
		Round.block(k, Vector3(sx, 0.5, 0.2), Vector3(0.3, 0.95, 0.34), 0.08, dark)
	Round.block(panes, Vector3(-1.02, 0.98, 0.215), Vector3(0.3, 0.32, 0.04), 0.03, Color.WHITE)
	Round.block(panes, Vector3(0.32, 0.98, 0.215), Vector3(0.3, 0.32, 0.04), 0.03, Color.WHITE)
	# the trough where the stones run round their post
	var hub := Vector3(1.0, 0.05, 1.0)
	Round.lathe(k, Things.turned(hub), [[0.0, 0.0], [0.74, 0.0], [0.76, 0.24], [0.66, 0.26], [0.62, 0.14], [0.0, 0.14]], dark, 16)
	Round.lathe(k, Things.turned(hub + Vector3(0, 0.13, 0)), [[0.6, 0.0], [0.4, 0.04], [0.0, 0.03]], Round.paint("#3c4146"), 14)
	var wheel := MeshKit.new()
	wheel.grounded = false
	Round.beam(wheel, Vector3.ZERO, Vector3(0, 0.95, 0), 0.06, wood, 7)
	for s in [1.0] if level == 1 else [1.0, -1.0]:
		Round.tyre(wheel, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.4, 0.42, 0)), 0.34, 0.2, stone.lightened(0.05), dark)
	Round.beam(wheel, Vector3(-0.62 if level > 1 else -0.1, 0.42, 0), Vector3(0.68, 0.42, 0), 0.045, iron, 6)
	# kegs, a yellow band on each
	for i in [3, 4, 6][level - 1]:
		var row := 0 if i < 4 else 1
		var at := Vector3(-1.45 + 0.44 * (i - 4 * row) + 0.22 * row, 0.06 + 0.46 * row, 1.35)
		Round.barrel(k, Things.turned(at), 0.2, 0.46, wood.lightened(0.04 * (i % 2)), Round.paint("#3c4146"))
		Things.drum(k, at + Vector3(0, 0.19, 0), 0.215, 0.215, 0.07, Round.paint("#e8c53a"), 12, 0.01)
	var smoke := Vector3(-0.35, top + 0.1, -0.65)
	if level >= 2:
		smoke = Things.chimney(k, Vector3(1.15, 0.05, -1.1), 2.35)
	if level >= 3:
		Round.lathe(k, Things.turned(Vector3(1.2, 0.55, -0.2), 0.0, 0.0, PI * 0.5), [[0.0, -0.5], [0.38, -0.46], [0.42, 0.0], [0.38, 0.46], [0.0, 0.5]], Round.paint("#5f7f94"), 14)
		Things.lantern(k, Vector3(0.68, 0.98, 0.2), 1.1)
	return {"height": top + 0.1, "smoke": smoke, "work": Vector3(0.6, 0.5, 1.2), "spin": {"kit": wheel, "at": hub + Vector3(0, 0.05, 0), "axis": Vector3.UP, "speed": [0.9, 1.1, 1.4][level - 1]}, "flag": Vector3(-1.6, 0.1, 0.6)}
