extends RefCounted
## SAWMILL: a round striped roof on four posts, logs come in on the left, boards go out on the right.
##  L1 the bench and the engine.  L2 a cabin and a lamp over the bench.  L3 furniture beside it.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var earth := Round.paint("#94815f")
	var bark := Round.paint("#84644c")
	var wood := Round.paint("#e8c48b")
	var post := Round.paint("#9b6b42")
	var roof := Round.paint("#d9702c")
	var cream := Round.paint("#f1ddb0")
	var steel := Round.paint("#a9b3ba")
	var dark := Round.paint("#58606a")
	var teal := Round.paint("#3f8a86")
	var red := Round.paint("#c8452f")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, earth)
	# --- the shed at the back: open in front, boards behind ---
	for sx in [-1.45, 1.45]:
		Round.beam(k, Vector3(sx, 0.05, -1.5), Vector3(sx, 1.62, -1.5), 0.1, post, 8)
		Round.beam(k, Vector3(sx, 0.05, -0.1), Vector3(sx, 1.62, -0.1), 0.1, post, 8)
		Round.beam(k, Vector3(sx, 1.2, -0.12), Vector3(sx * 0.76, 1.56, -0.12), 0.055, post, 6)
	Round.beam(k, Vector3(-1.62, 1.6, -0.1), Vector3(1.62, 1.6, -0.1), 0.095, post, 8)
	for i in 3:
		Round.block(k, Vector3(0, 0.36 + 0.4 * i, -1.5), Vector3(2.75, 0.36, 0.12), 0.05, wood.darkened(0.22 + 0.06 * (i % 2)))
	Round.roof(k, Things.turned(Vector3(0, 1.56, -0.78), 0.0, 0.10), Vector3(3.62, 0.72, 2.2), 0.15, roof, cream, 7)
	# The engine under it, with a chimney through the roof.
	Round.block(k, Vector3(0.95, 0.5, -0.95), Vector3(0.95, 0.8, 0.7), 0.16, teal)
	Round.lathe(k, Things.turned(Vector3(1.02, 1.9, -1.1)), [[0.12, 0.0], [0.12, 0.72], [0.12, 0.72], [0.17, 0.72], [0.17, 0.84], [0.11, 0.84], [0.08, 0.76], [0.0, 0.76]], [dark, dark, red, red, red, dark, dark, dark], 10)
	# --- the bench across the front, a log on it, the blade in the middle ---
	var y := 0.74
	for sz in [0.46, 0.94]:
		Round.beam(k, Vector3(-1.72, y - 0.14, sz), Vector3(1.66, y - 0.14, sz), 0.075, teal, 8)
	for sx in [-1.5, -0.5, 0.5, 1.45]:
		for sz in [0.42, 0.98]:
			Round.beam(k, Vector3(sx, 0.05, sz + (sz - 0.7) * 0.2), Vector3(sx, y - 0.12, sz), 0.055, dark, 6)
		Round.beam(k, Vector3(sx, y - 0.06, 0.4), Vector3(sx, y - 0.06, 1.0), 0.06, steel, 7)
	Round.trunk(k, Vector3(-1.75, y + 0.19, 0.7), Vector3(-0.02, y + 0.19, 0.7), 0.21, bark, wood, 11)
	for i in 3: # what has gone through the blade is boards already
		Round.box(k, Things.turned(Vector3(0.92, y + 0.06 + 0.12 * i, 0.7)), Vector3(1.42 - 0.12 * i, 0.09, 0.36), 0.03, wood.darkened(0.05 * i))
	var blade := MeshKit.new()
	blade.grounded = false
	Round.saw(blade, 0.6, 0.06, 14, steel, red, dark)
	Round.block(k, Vector3(0.06, y - 0.3, 0.7), Vector3(0.5, 0.34, 0.5), 0.1, dark)
	# --- logs waiting on the left, boards ready on the right, sawdust below ---
	for i in [2, 3, 3][level - 1]:
		var at := Vector3(-1.32 + [0.0, 0.42, 0.21][i], 0.3 + (0.34 if i == 2 else 0.0), -0.28)
		Round.trunk(k, at, at - Vector3(0, 0, 1.1), 0.2, bark.lightened(0.05 * i), wood, 10)
	Things.boards(k, Vector3(1.12, 0.1, 1.45), 1.15, 3, 3, wood)
	Round.pile(k, Vector3(-0.05, 0.08, 1.28), Vector2(0.62, 0.36), 0.2, Round.paint("#d3a766"), Round.paint("#ecca8c"), 1.0, 0.2, 12, 4)
	if level >= 2: # a cabin for the sharpener, with a lamp over the bench
		Round.block(k, Vector3(-0.75, 0.72, -1.05), Vector3(0.8, 1.2, 0.62), 0.1, teal)
		Things.window(k, Vector3(-0.75, 0.95, -0.72), 0.36)
		Round.beam(k, Vector3(0, 1.6, 0.05), Vector3(0, 1.6, 0.42), 0.03, dark, 6)
		Things.ball(k, Vector3(0, 1.52, 0.44), 0.11, Things.lamp("#ffd070", 0.8), 8, 5)
	if level >= 3: # the second line: furniture
		var seat := Round.paint("#c98a4e")
		for sx in [-0.17, 0.17]:
			for sz in [-0.15, 0.15]:
				Round.beam(k, Vector3(-1.3 + sx, 0.08, 1.45 + sz), Vector3(-1.3 + sx, 0.42 if sz > 0.0 else 0.92, 1.45 + sz), 0.036, seat.darkened(0.15), 6)
		Round.block(k, Vector3(-1.3, 0.44, 1.45), Vector3(0.44, 0.08, 0.42), 0.035, seat)
		Round.block(k, Vector3(-1.3, 0.8, 1.3), Vector3(0.44, 0.22, 0.07), 0.03, red)
	return {"height": 2.3, "work": Vector3(0.1, 0.9, 0.7), "flag": Vector3(1.45, 1.7, -0.1),
		"spin": {"kit": blade, "at": Vector3(0.06, y + 0.12, 0.7), "axis": Vector3.BACK, "speed": -14.0}}
