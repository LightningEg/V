extends RefCounted
## SULPHUR PIT: warm round vents with yellow crusts, a plank walk and baskets of yellow lumps.
##  L1 two vents and a hoist.  L2 a third vent and a roof over the baskets.  L3 iron hoods over the vents, a cart.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var yellow := Round.paint("#e8c53a")
	var pale := Round.paint("#f3e08a")
	var crust := Round.paint("#b89a52")
	var wood := Round.paint("#b57f4c")
	var iron := Round.paint("#565d66")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint("#c9b06a"))
	var vents := [[-0.75, -0.75, 0.72, 0.62], [0.8, -0.95, 0.5, 0.42], [1.05, 0.2, 0.42, 0.34]]
	for i in 2 if level == 1 else 3:
		var row: Array = vents[i]
		var at := Vector3(row[0], 0.05, row[1])
		var r: float = row[2]
		var tall: float = row[3]
		Round.lathe(k, Things.turned(at, i * 1.3), [[r * 1.15, 0.0], [r * 1.05, tall * 0.35], [r * 0.8, tall * 0.7], [r * 0.62, tall], [r * 0.42, tall * 0.96], [r * 0.34, tall * 0.7], [0.0, tall * 0.7]], [crust, crust.lightened(0.05), yellow, pale, yellow, crust.darkened(0.4), crust.darkened(0.5)], 13)
		Things.drum(glow, at + Vector3(0, tall * 0.68, 0), r * 0.3, r * 0.28, 0.05, Color("#ffd24a"), 9, 0.01)
		for n in 4:
			var a := i * 2.1 + n * 1.7
			Things.ball(k, at + Vector3(cos(a) * r * 1.15, 0.08, sin(a) * r * 1.1), 0.12 + 0.03 * (n % 2), yellow.lightened(0.05 * (n % 3)), 7, 4)
		if level >= 3 and i < 2: # a hood that catches the steam
			for s in 3:
				var a := TAU * s / 3.0 + 0.4
				Round.beam(k, at + Vector3(cos(a) * r, 0.05, sin(a) * r), at + Vector3(cos(a) * r * 0.55, tall + 0.62, sin(a) * r * 0.55), 0.045, iron, 6)
			Round.lathe(k, Things.turned(at + Vector3(0, tall + 0.55, 0)), [[r * 0.85, 0.0], [r * 0.87, 0.08], [r * 0.4, 0.42], [0.16, 0.5], [0.16, 0.95], [0.1, 0.95], [0.0, 0.9]], Round.paint("#7f9aaa"), 13)
	# the walk along the front, where the lumps are carried out
	for i in 6:
		Round.block(k, Vector3(-1.35 + 0.46 * i, 0.13, 0.72), Vector3(0.4, 0.09, 0.66), 0.03, wood.lightened(0.05 * (i % 2)), 0.04 * (i % 3 - 1))
	for i in [2, 3, 4][level - 1]:
		var at := Vector3(-1.3 + 0.62 * i, 0.06, 1.4)
		Round.lathe(k, Things.turned(at), [[0.0, 0.0], [0.2, 0.0], [0.26, 0.34], [0.22, 0.34], [0.0, 0.3]], wood.darkened(0.08), 9)
		Round.pile(k, at + Vector3(0, 0.3, 0), Vector2(0.23, 0.23), 0.2, yellow, pale, 1.0 + i, 0.2, 9, 3)
	# the hoist
	var foot := Vector3(-1.45, 0.05, 0.3)
	var top := foot + Vector3(0, 1.75, 0)
	Round.beam(k, foot, top, 0.08, wood, 8)
	Round.beam(k, top - Vector3(0, 0.1, 0), Vector3(-0.7, 1.75, -0.3), 0.06, wood, 7)
	Round.beam(k, Vector3(-0.7, 1.72, -0.3), Vector3(-0.7, 1.15, -0.3), 0.02, Round.paint("#e0cf9c"), 5)
	Round.lathe(k, Things.turned(Vector3(-0.7, 0.9, -0.3)), [[0.0, 0.0], [0.14, 0.0], [0.2, 0.26], [0.15, 0.26], [0.0, 0.2]], iron, 9)
	if level >= 2:
		Things.shed(k, Vector3(0.75, 0.05, 1.32), Vector3(1.5, 1.15, 0.8), Round.paint("#c8452f"), Round.paint("#f1ddb0"), 5, 0.4)
	if level >= 3:
		Round.block(k, Vector3(1.45, 0.4, 0.95), Vector3(0.5, 0.34, 0.6), 0.07, Round.paint("#3f7fa8"))
		for sz in [0.76, 1.14]:
			Round.tyre(k, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(1.74, 0.2, sz)), 0.13, 0.07, iron, Round.paint("#a9b3ba"))
		Round.pile(k, Vector3(1.45, 0.54, 0.95), Vector2(0.2, 0.25), 0.2, yellow, pale, 4.0, 0.2, 9, 3)
	return {"height": 1.95 if level < 3 else 2.2, "smoke": Vector3(-0.75, 0.8 if level < 3 else 1.7, -0.75), "work": Vector3(-0.2, 0.5, 0.8), "flag": Vector3(1.55, 0.1, -1.5)}
