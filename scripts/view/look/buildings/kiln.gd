extends RefCounted
## KILN: a round clay oven with a glowing mouth and a tall chimney, wood stacked beside it.
##  L1 the oven.  L2 iron hoops and a roof over the wood.  L3 a second oven for bricks.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var clay := Round.paint("#c98a63")
	var brick := Round.paint("#a85a42")
	var iron := Round.paint("#565d66")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH))
	var ovens: Array = [[Vector3(-0.55, 0.06, -0.55), 1.0]]
	if level >= 3:
		ovens.append([Vector3(1.05, 0.06, 0.35), 0.62])
	var smoke := Vector3.ZERO
	for o in ovens:
		var at: Vector3 = o[0]
		var s: float = o[1]
		Round.lathe(k, Things.turned(at), [[1.12 * s, 0.0], [1.12 * s, 0.24 * s], [1.0 * s, 0.26 * s], [1.02 * s, 0.7 * s], [0.84 * s, 1.2 * s], [0.42 * s, 1.55 * s], [0.0, 1.6 * s]], [brick.darkened(0.2), brick.darkened(0.2), clay, clay, clay.lightened(0.05), clay.lightened(0.1), clay.lightened(0.1)], 18)
		if level >= 2:
			for y in [0.5, 0.95]:
				Round.lathe(k, Things.turned(at), [[1.0 * s, y * s - 0.05], [(1.07 if y < 0.8 else 1.0) * s, y * s - 0.04], [(1.07 if y < 0.8 else 0.98) * s, y * s + 0.04], [0.9 * s, y * s + 0.05]], iron, 18)
		# The mouth: a brick arch, fire inside.
		for i in 7:
			var a := PI * i / 6.0
			Round.box(k, Things.turned(at + Vector3(cos(a) * 0.4 * s, 0.42 * s + sin(a) * 0.36 * s, 1.0 * s), 0.0, 0.0, a), Vector3(0.18, 0.17, 0.3) * s, 0.04, brick.lightened(0.05 * (i % 2)))
		Round.block(k, at + Vector3(0, 0.38 * s, 0.93 * s), Vector3(0.6, 0.62, 0.2) * s, 0.08, Round.paint("#3a2620"))
		Things.ball(glow, at + Vector3(0, 0.27 * s, 0.98 * s), 0.17 * s, Color("#ff9a3c"), 8, 5)
		Things.ball(glow, at + Vector3(0.12 * s, 0.22 * s, 1.02 * s), 0.1 * s, Color("#ffd35c"), 7, 4)
		var out := Things.chimney(k, at + Vector3(0, 1.35 * s, -0.25 * s), 1.0 * s, 0.46 * s)
		if s == 1.0:
			smoke = out
	# --- wood for the fire ---
	var wood := Round.paint("#e8c48b")
	var bark := Round.paint("#84644c")
	for i in [3, 5, 6][level - 1]:
		var row := 0 if i < 3 else (1 if i < 5 else 2)
		var x: float = 0.95 + 0.3 * (i - [0, 3, 5][row]) + 0.15 * row
		Round.trunk(k, Vector3(x, 0.24 + 0.26 * row, -1.5), Vector3(x, 0.24 + 0.26 * row, -0.5), 0.15, bark, wood, 8)
	if level >= 2:
		Things.shed(k, Vector3(1.22, 0.06, -1.0), Vector3(0.95, 1.35, 1.1), Round.paint("#c8452f"), Round.paint("#f1ddb0"), 4, 0.4)
	if level >= 3:
		for i in 6:
			Round.block(k, Vector3(-1.35 + 0.34 * (i % 3), 0.16 + 0.15 * float(i / 3), 1.35), Vector3(0.31, 0.14, 0.4), 0.03, brick.lightened(0.06 * (i % 2)))
	return {"height": 2.7, "smoke": smoke, "work": Vector3(-0.55, 0.5, 0.7), "flag": Vector3(-1.5, 0.1, 0.9)}
