extends RefCounted
## HOUSE: thick cream walls, a big soft roof, a round door, lit windows with flowers under them.
##  L1 a cottage with a cabbage bed.  L2 a second floor.  L3 a wing with a round window, lanterns, a hedge.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var wall := Round.paint(Things.WALL)
	var tile := Round.paint(["#b0503f", "#a8483c", "#3f6f9a"][level - 1])
	var tile2 := tile.lightened(0.09)
	var stone := Round.paint(Things.STONE)
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH))
	var z := -0.42
	var tall: float = [1.85, 2.75, 2.9][level - 1]
	var top := Things.hut(k, Vector3(0, 0.05, z), Vector3(2.8, tall, 2.1), wall, tile, tile2, 9, 1.1)
	var smoke := Things.chimney(k, Vector3(0.86, tall + 0.4, z - 0.42), 1.0)
	var f := z + 1.05
	Things.door(k, Vector3(0, 0.24, f), Round.paint(["#3f8a86", "#3f8a86", "#c8452f"][level - 1]))
	for sx in [-0.92, 0.92]:
		Things.window(k, Vector3(sx, 1.25, f + 0.01), 0.5, true)
	if level >= 2:
		Round.beam(k, Vector3(-1.4, 1.82, f), Vector3(1.4, 1.82, f), 0.07, Round.paint(Things.BEAM), 7)
		for sx in [-0.85, 0.0, 0.85]:
			Things.window(k, Vector3(sx, 2.35, f + 0.01), 0.44, sx == 0.0)
	if level >= 3:
		Round.block(k, Vector3(0, tall + 0.62, z + 0.75), Vector3(0.95, 0.9, 0.9), 0.14, wall)
		Round.roof(k, Things.turned(Vector3(0, tall + 0.95, z + 0.72), PI * 0.5), Vector3(1.3, 0.5, 1.25), 0.12, tile, tile2, 3)
		Things.window(k, Vector3(0, tall + 0.62, z + 1.2), 0.42)
		for sx in [-0.5, 0.5]:
			Things.ball(k, Vector3(sx, 1.5, f + 0.16), 0.09, Things.lamp("#ffd070", 0.8), 8, 5)
	for i in 2:
		Round.lathe(k, Things.turned(Vector3(0.06 * i, 0.08, f + 0.72 + 0.36 * i), i * 0.7), [[0.24, 0.0], [0.24, 0.05], [0.20, 0.075], [0.0, 0.08]], stone.lightened(0.05), 9)
	Round.barrel(k, Things.turned(Vector3(1.5, 0.08, f + 0.3)), 0.25, 0.66, Round.paint("#a87245"), Round.paint("#5fa8c4"))
	for i in 3:
		var at := Vector3(-1.38 + 0.42 * i, 0.16, f + 0.7)
		if level >= 3: # a hedge
			Things.ball(k, at + Vector3(0, 0.1, 0.1), 0.25, Round.paint("#6fa548"), 9, 6)
		else:
			Round.pile(k, at - Vector3(0, 0.09, 0), Vector2(0.23, 0.34), 0.13, Round.paint("#6d4d35"), Round.paint("#7f5c40"), float(i), 0.1, 9, 2)
			Things.ball(k, at + Vector3(0, 0.09, 0), 0.15, Round.paint("#8dbb55"), 8, 5)
	for i in 5:
		Round.beam(k, Vector3(-1.66 + 0.3 * i, 0.06, f + 1.1), Vector3(-1.66 + 0.3 * i, 0.5, f + 1.1), 0.048, wall, 6)
	Round.beam(k, Vector3(-1.72, 0.34, f + 1.1), Vector3(-0.4, 0.34, f + 1.1), 0.036, wall, 6)
	return {"height": top, "smoke": smoke, "flag": Vector3(1.35, tall + 0.6, z + 0.5)}
