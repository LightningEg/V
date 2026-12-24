extends RefCounted
## LOOM: a big weaving frame in the yard with a half finished striped cloth; the mill stands behind it.
##  L1 an awning.  L2 the mill, and a reel that turns.  L3 a wider mill with two dormers and a lamp.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var tile := Round.paint("#8a5fae")
	var wood := Round.paint("#c08d55")
	var dark := Round.paint(Things.BEAM)
	var cream := Round.paint("#f5e8c8")
	var cols := [Round.paint("#c8452f"), Round.paint("#f0bd45"), Round.paint("#3f8a86")]
	var hz := size.y * 0.5
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH))
	var z := -0.75
	var tall: float = [1.55, 1.6, 1.85][level - 1]
	var high := 0.0
	if level == 1:
		high = Things.shed(k, Vector3(0, 0.05, z), Vector3(2.8, tall, 1.5), tile, tile.lightened(0.14), 7, 0.6)
		Round.block(k, Vector3(0, 0.7, z - 0.74), Vector3(2.8, 1.25, 0.1), 0.05, wood.darkened(0.12))
	else:
		high = Things.hut(k, Vector3(0, 0.05, z), Vector3(2.9, tall, 1.5), Round.paint(Things.WALL), tile, tile.lightened(0.14), 7, 0.8)
		Things.door(k, Vector3(-1.0, 0.2, z + 0.76), Round.paint("#3f8a86"), 1.1, 0.6)
		Things.window(k, Vector3(0.95, 1.1, z + 0.76), 0.5, true)
	# the frame, leaning back a little
	var wide: float = [1.5, 1.7, 1.95][level - 1]
	var frame := Things.turned(Vector3(-0.2, 0.08, 0.72), 0.0, -0.16)
	var up := 1.55
	for sx in [-0.5, 0.5]:
		Round.beam(k, frame * Vector3(sx * wide, 0, 0), frame * Vector3(sx * wide, up, 0), 0.075, dark, 7)
		Round.beam(k, frame * Vector3(sx * wide, up * 0.8, 0), Vector3(-0.2 + sx * wide, 0.05, 0.05), 0.05, dark, 6)
		Things.ball(k, frame * Vector3(sx * wide, up + 0.05, 0), 0.1, Round.paint("#e6c06a"), 7, 4)
	for y in [0.16, up - 0.12]:
		Round.beam(k, frame * Vector3(-0.5 * wide - 0.08, y, 0), frame * Vector3(0.5 * wide + 0.08, y, 0), 0.085, wood, 8)
	for i in 5: # the cloth so far
		Round.box(k, frame * Things.turned(Vector3(0, 0.26 + 0.14 * i, 0.03)), Vector3(wide - 0.24, 0.142, 0.07), 0.025, [cols[0], cream, cols[1], cream, cols[2]][i])
	for i in 9: # the threads above it
		var x := (float(i) / 8.0 - 0.5) * (wide - 0.3)
		Round.beam(k, frame * Vector3(x, 0.9, 0.03), frame * Vector3(x, up - 0.14, 0.03), 0.014, cream, 4)
	Round.box(k, frame * Things.turned(Vector3(0.2, 0.96, 0.09), 0.0, 0.0, 0.05), Vector3(wide * 0.5, 0.07, 0.07), 0.03, wood.lightened(0.1))
	# baskets of yarn
	for i in level + 1:
		var at := Vector3(-0.95 + 0.46 * i, 0.08, 1.45)
		Round.lathe(k, Things.turned(at), [[0.0, 0.0], [0.14, 0.0], [0.19, 0.16], [0.0, 0.13]], Round.paint("#c79a5a"), 8)
		Things.ball(k, at + Vector3(0, 0.19, 0), 0.145, (cols + [cream])[i], 9, 6)
	var info := {"height": high, "work": Vector3(-0.2, 0.55, 1.05), "flag": Vector3(1.45, tall, z + 0.7)}
	if level >= 2:
		var hub := Vector3(1.32, 0.78, 0.75)
		for sz in [-0.24, 0.24]:
			Round.beam(k, Vector3(hub.x - 0.3, 0.05, hub.z + sz), hub + Vector3(0, 0, sz), 0.045, dark, 6)
			Round.beam(k, Vector3(hub.x + 0.3, 0.05, hub.z + sz), hub + Vector3(0, 0, sz), 0.045, dark, 6)
		var reel := MeshKit.new()
		reel.grounded = false
		Round.beam(reel, Vector3(0, 0, -0.28), Vector3(0, 0, 0.28), 0.045, wood, 6)
		for i in 6:
			var a := TAU * i / 6.0
			var out := Vector3(cos(a), sin(a), 0) * 0.42
			for sz in [-0.16, 0.16]:
				Round.beam(reel, Vector3(0, 0, sz), out + Vector3(0, 0, sz), 0.026, wood, 5)
			Round.beam(reel, out + Vector3(0, 0, -0.2), out + Vector3(0, 0, 0.2), 0.055, cols[i % 3], 6)
		info["spin"] = {"kit": reel, "at": hub, "axis": Vector3.BACK, "speed": 1.6}
	if level >= 3:
		for sx in [-0.75, 0.75]:
			Round.block(k, Vector3(sx, tall + 0.42, z + 0.52), Vector3(0.7, 0.66, 0.7), 0.1, Round.paint(Things.WALL))
			Round.roof(k, Things.turned(Vector3(sx, tall + 0.66, z + 0.5), PI * 0.5), Vector3(0.95, 0.34, 0.95), 0.1, tile, tile.lightened(0.14), 3)
			Things.window(k, Vector3(sx, tall + 0.46, z + 0.87), 0.34)
		Things.ball(k, Vector3(-0.52, 1.35, z + 0.9), 0.09, Things.lamp("#ffd070", 0.8), 8, 5)
	return info
