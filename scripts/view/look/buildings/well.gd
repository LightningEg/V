extends RefCounted
## WELL: a round stone well with a little roof, a winch and a bucket.
##  L1 stone and wood.  L2 a blue tiled roof and a full trough.  L3 a pump with a big wheel.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var stone := Round.paint("#b3aa9a")
	var post := Round.paint("#9b6b42")
	var roof := Round.paint(["#b98a4e", "#3f7fa8", "#3f7fa8"][level - 1])
	var steel := Round.paint("#8d979d")
	var water := Round.paint("#58b4d6")
	Round.pad(k, size - Vector2(0.04, 0.04), 0.08, 0.5, Round.paint(Things.EARTH))
	Round.lathe(k, Things.turned(Vector3(0, 0.05, -0.1)), [[0.62, 0.0], [0.6, 0.5], [0.66, 0.52], [0.66, 0.66], [0.46, 0.66], [0.46, 0.5], [0.46, 0.5], [0.0, 0.5]], [stone.darkened(0.12), stone, stone.lightened(0.12), stone.lightened(0.12), stone.lightened(0.05), stone.darkened(0.4), water, water], 14)
	for i in 10:
		var a := TAU * i / 10.0
		Round.block(k, Vector3(cos(a) * 0.6, 0.2 + 0.2 * (i % 2), -0.1 + sin(a) * 0.6), Vector3(0.12, 0.15, 0.28), 0.05, stone.darkened(0.12 + 0.06 * (i % 3)), -a)
	for sx in [-0.62, 0.62]:
		Round.beam(k, Vector3(sx, 0.05, -0.1), Vector3(sx, 1.55, -0.1), 0.07, post, 7)
	Round.roof(k, Things.turned(Vector3(0, 1.45, -0.1)), Vector3(1.62, 0.5, 1.2), 0.12, roof, roof.lightened(0.14), 5)
	Round.trunk(k, Vector3(-0.56, 1.16, -0.1), Vector3(0.56, 1.16, -0.1), 0.09, post, Round.paint("#e8c48b"), 8)
	Round.beam(k, Vector3(0.05, 1.1, -0.1), Vector3(0.05, 0.86, -0.1), 0.02, Round.paint("#e0cf9c"), 5)
	Round.barrel(k, Things.turned(Vector3(0.05, 0.6, -0.1)), 0.13, 0.26, Round.paint("#a87245"), water)
	if level >= 2:
		Round.block(k, Vector3(-0.36, 0.2, 0.62), Vector3(0.8, 0.26, 0.3), 0.07, post)
		Round.block(k, Vector3(-0.36, 0.3, 0.62), Vector3(0.66, 0.1, 0.18), 0.04, water)
	var out := {"height": 2.0, "work": Vector3(0, 0.75, 0.3)}
	if level >= 3:
		var wheel := MeshKit.new()
		wheel.grounded = false
		Round.gear(wheel, Things.turned(Vector3.ZERO), 0.34, 0.08, 10, Round.paint("#c8452f"))
		out["spin"] = {"kit": wheel, "at": Vector3(0.52, 0.86, 0.44), "axis": Vector3.BACK, "speed": 2.4}
		Round.beam(k, Vector3(0.52, 0.05, 0.36), Vector3(0.52, 0.9, 0.36), 0.08, steel, 8)
	return out
