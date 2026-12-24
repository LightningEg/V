extends RefCounted
## WAREHOUSE: the biggest store in town: a long blue-roofed hall with its gable to the front and a hoist over the doors.
##  L1 an open shed with a crane in the yard.  L2 the hall.  L3 a dock, a lantern on the ridge and lamps.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var tile := Round.paint("#4f7fa8")
	var tile2 := tile.lightened(0.1)
	var wood := Round.paint("#c08d55")
	var dark := Round.paint(Things.BEAM)
	var iron := Round.paint("#565d66")
	var rope := Round.paint("#e0cf9c")
	var hz := size.y * 0.5
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.5, Round.paint(Things.EARTH))
	if level == 1:
		var top := Things.shed(k, Vector3(0, 0.05, -1.35), Vector3(3.0, 1.75, 2.3), tile, tile2, 7, 0.95)
		for i in 3:
			Round.block(k, Vector3(0, 0.4 + 0.42 * i, -2.5), Vector3(2.95, 0.38, 0.1), 0.05, wood.darkened(0.12 + 0.06 * (i % 2)))
		for row in [[-1.0, 0.08, -1.6, 0.72], [-0.2, 0.08, -1.7, 0.72], [-0.6, 0.78, -1.65, 0.66], [0.85, 0.08, -1.7, 0.6]]:
			Things.crate(k, Vector3(row[0], row[1], row[2]), row[3], wood.lightened(0.03 * row[3]), row[0] * 0.2)
		for i in 2:
			Round.barrel(k, Things.turned(Vector3(0.75 + 0.5 * i, 0.08, -0.7)), 0.24, 0.62, Round.paint("#a87245"), Round.paint("#8a5c36"))
		# the crane: a mast, an arm, a crate on its rope
		var foot := Vector3(-1.25, 0.05, 1.5)
		Round.beam(k, foot, foot + Vector3(0, 2.3, 0), 0.1, dark, 8)
		Round.beam(k, foot + Vector3(-0.1, 2.15, 0), foot + Vector3(1.6, 2.5, 0), 0.075, dark, 7)
		Round.beam(k, foot + Vector3(0, 1.3, 0), foot + Vector3(0.85, 2.3, 0), 0.05, dark, 6)
		Round.beam(k, foot + Vector3(1.5, 2.45, 0), foot + Vector3(1.5, 1.4, 0), 0.025, rope, 5)
		Things.crate(k, foot + Vector3(1.5, 0.75, 0), 0.62, wood, 0.25)
		Things.boards(k, Vector3(0.95, 0.1, 1.5), 1.2, 4, 3, Round.paint("#e8c48b"), PI * 0.5)
		for i in 3:
			Things.sack(k, Vector3(-0.35 + 0.36 * i, 0.08, 2.25), 0.2, Round.paint("#dcc48c"), rope.darkened(0.3))
		return {"height": maxf(top, 2.6), "work": Vector3(0.2, 0.7, hz - 0.45), "flag": Vector3(1.5, 1.4, -0.15)}
	var tall: float = 2.15 if level == 2 else 2.5
	var base := 0.05 if level == 2 else 0.2
	if level == 3:
		Round.block(k, Vector3(0, 0.16, 0.35), Vector3(3.3, 0.3, 4.7), 0.1, Round.paint(Things.STONE))
	var wall := Round.paint("#d9b583" if level == 2 else Things.WALL)
	var z := -0.5
	var top := Things.hall(k, Vector3(0, base, z), Vector3(3.05, tall, 4.0), wall, tile, tile2, 9, 1.35)
	var f := z + 2.0
	# the wide doors, one half open on stacked goods
	Round.slab(k, Things.turned(Vector3(0, base + 0.95, f)), Round.rounded(Vector2(1.75, 1.9), 0.35), 0.14, 0.03, dark)
	Round.block(k, Vector3(0.36, base + 0.85, f + 0.03), Vector3(0.76, 1.6, 0.1), 0.05, Round.paint("#4a3626"))
	Things.crate(k, Vector3(0.4, base + 0.08, f - 0.05), 0.5, wood)
	Things.crate(k, Vector3(0.36, base + 0.56, f - 0.06), 0.42, wood.lightened(0.08), 0.2)
	for sx in [-0.4, 1.22]:
		Round.block(k, Vector3(sx, base + 0.86, f + 0.1), Vector3(0.8, 1.66, 0.1), 0.05, tile.darkened(0.05))
		Round.bar(k, Vector3(sx - 0.33, base + 0.15, f + 0.16), Vector3(sx + 0.33, base + 1.56, f + 0.16), 0.07, tile2)
	Round.beam(k, Vector3(-1.0, base + 1.82, f + 0.13), Vector3(1.62, base + 1.82, f + 0.13), 0.045, iron, 6)
	# the hoist over them
	var hook := Vector3(0, base + tall + 0.72, f)
	Round.block(k, hook + Vector3(0, -0.12, 0.02), Vector3(0.62, 0.66, 0.1), 0.05, Round.paint("#4a3626"))
	Round.beam(k, hook + Vector3(0, 0.36, -0.2), hook + Vector3(0, 0.36, 0.95), 0.08, dark, 7)
	Round.beam(k, hook + Vector3(0, 0.34, 0.8), hook + Vector3(0, -0.5, 0.8), 0.025, rope, 5)
	Things.crate(k, hook + Vector3(0, -1.0, 0.8), 0.5, wood, 0.3)
	for sz in [-1.4, 0.0, 1.2]:
		for sx in [-1.0, 1.0]:
			Things.window(k, Vector3(sx * 1.53, base + 1.25, z + sz), 0.46, false, sx * PI * 0.5)
	for i in 2:
		Round.barrel(k, Things.turned(Vector3(-1.4 + 0.1 * i, base + 0.04, f + 0.42 + 0.5 * i)), 0.23, 0.6, Round.paint("#a87245"), Round.paint("#8a5c36"))
	Things.sack(k, Vector3(1.35, base + 0.04, f + 0.62), 0.21, Round.paint("#dcc48c"), rope.darkened(0.3))
	Things.sack(k, Vector3(1.0, base + 0.04, f + 0.85), 0.19, Round.paint("#cdb27a"), rope.darkened(0.3))
	if level == 3:
		for sx in [-1.12, 1.55]:
			Things.lantern(k, Vector3(sx, base + 1.95, f + 0.12), 1.1)
		Round.block(k, Vector3(0, top - 0.02, z), Vector3(0.75, 0.42, 1.9), 0.09, Round.paint(Things.WALL))
		for sz in [-0.6, 0.0, 0.6]:
			for sx in [-1.0, 1.0]:
				Round.block(k, Vector3(sx * 0.37, top + 0.02, z + sz), Vector3(0.06, 0.24, 0.36), 0.03, Things.lamp("#ffd988", 0.55))
		Round.roof(k, Things.turned(Vector3(0, top + 0.18, z), PI * 0.5), Vector3(2.2, 0.36, 1.1), 0.1, tile, tile2, 5)
		top += 0.55
		Things.crate(k, Vector3(-0.35, 0.08, hz - 0.36), 0.42, Round.paint("#c8452f"), 0.2)
	return {"height": top, "work": Vector3(0, base + 0.5, hz - 0.3), "flag": Vector3(1.5, base + tall, f - 0.2)}
