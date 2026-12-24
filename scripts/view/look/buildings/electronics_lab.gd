extends RefCounted
## ELECTRONICS LAB: a turning dish on the roof beside a tall mast, a glowing bench outside.
##  L1 an open shed with the dish on a pole.  L2 a teal cabin.  L3 a big dish, a second mast light and solar panels.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var tile := Round.paint("#3f8a86")
	var steel := Round.paint("#b4bec4")
	var dark := Round.paint("#4f5862")
	var white := Round.paint("#f2f0e6")
	var red := Round.paint("#c8452f")
	var screen := Things.lamp("#7fe3d0", 0.8)
	var hz := size.y * 0.5
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH))
	var z := -0.6
	var tall: float = [1.5, 1.6, 1.85][level - 1]
	var top := 0.0
	if level == 1:
		top = Things.shed(k, Vector3(-0.3, 0.05, z), Vector3(2.3, tall, 1.6), tile, tile.lightened(0.1), 7, 0.6)
		Round.block(k, Vector3(-0.3, 0.75, z - 0.78), Vector3(2.3, 1.3, 0.1), 0.05, Round.paint("#c08d55"))
	else:
		top = Things.hut(k, Vector3(-0.3, 0.05, z), Vector3(2.4, tall, 1.65), Round.paint("#dfe6df"), tile, tile.lightened(0.1), 7, 0.65)
		Things.door(k, Vector3(-1.05, 0.2, z + 0.82), red, 1.1, 0.6)
		Things.window(k, Vector3(0.1, 1.05, z + 0.83), 0.5)
		Round.block(k, Vector3(0.62, 1.05, z + 0.84), Vector3(0.36, 0.46, 0.1), 0.05, dark)
		Round.block(k, Vector3(0.62, 1.05, z + 0.89), Vector3(0.26, 0.34, 0.05), 0.02, screen)
	# the bench: screens, a coil, a lamp
	Round.block(k, Vector3(0.35, 0.66, 0.98), Vector3(1.9, 0.12, 0.6), 0.05, Round.paint("#c08d55"))
	for sx in [-0.45, 1.15]:
		Round.block(k, Vector3(sx, 0.34, 0.98), Vector3(0.12, 0.58, 0.5), 0.05, dark)
	for i in level:
		var at := Vector3(-0.15 + 0.5 * i, 0.93, 0.86)
		Round.box(k, Things.turned(at, 0.15 * (i - 1), -0.12), Vector3(0.42, 0.36, 0.14), 0.05, dark)
		Round.box(k, Things.turned(at, 0.15 * (i - 1), -0.12) * Things.turned(Vector3(0, 0, 0.07)), Vector3(0.32, 0.26, 0.04), 0.03, screen)
	for i in 4:
		Round.lathe(k, Things.turned(Vector3(-0.38, 0.75 + 0.07 * i, 1.0)), [[0.0, 0.0], [0.13, 0.0], [0.15, 0.035], [0.13, 0.07], [0.0, 0.07]], Round.paint("#e08a45").darkened(0.12 * (i % 2)), 9)
	Things.crate(k, Vector3(-1.35, 0.08, 1.2), 0.5, Round.paint("#8fb7d6"), 0.2)
	# the mast with its cables
	var mast := Vector3(1.42, 0.05, -1.2)
	var high: float = [2.7, 3.1, 3.6][level - 1]
	for i in 3:
		var a := TAU * i / 3.0
		Round.beam(k, mast + Vector3(cos(a) * 0.28, 0, sin(a) * 0.28), mast + Vector3(0, high, 0), 0.04, red if i == 0 else white, 6)
	for i in 3:
		Round.lathe(k, Things.turned(mast + Vector3(0, high * (0.35 + 0.22 * i), 0)), [[0.2 - 0.045 * i, 0.0], [0.24 - 0.045 * i, 0.03], [0.2 - 0.045 * i, 0.06], [0.14 - 0.045 * i, 0.03], [0.2 - 0.045 * i, 0.0]], red, 9)
	Things.ball(k, mast + Vector3(0, high + 0.06, 0), 0.1, Things.lamp("#ff5a3c", 0.9), 8, 5)
	Round.tube(k, [mast + Vector3(0, high * 0.8, 0), Vector3(1.0, high * 0.62, -0.95), Vector3(0.5, top + 0.1, z)], 0.025, dark, 5)
	if level >= 3:
		for i in 2: # panels that drink the sun
			var at := Vector3(-0.98 + 0.68 * i, tall + 0.62, z + 0.5)
			Round.box(k, Things.turned(at, 0.0, 0.75), Vector3(0.6, 0.06, 0.72), 0.025, Round.paint("#2f4f86"))
			Round.box(k, Things.turned(at + Vector3(0, 0.03, 0.03), 0.0, 0.75), Vector3(0.03, 0.04, 0.72), 0.01, white)
			Round.box(k, Things.turned(at + Vector3(0, 0.03, 0.03), 0.0, 0.75), Vector3(0.6, 0.04, 0.03), 0.01, white)
		Things.lantern(k, Vector3(-1.45, 1.1, z + 0.95), 1.0)
	var dish := MeshKit.new()
	dish.grounded = false
	var r: float = [0.55, 0.62, 0.8][level - 1]
	var hub := Vector3(-0.75 if level == 1 else -0.8, top + 0.02, z - (0.0 if level < 3 else 0.35))
	Round.beam(k, hub - Vector3(0, 0.45, 0), hub, 0.075, dark, 7)
	Things.ball(dish, Vector3.ZERO, 0.14, dark, 8, 5)
	var tilt := Things.turned(Vector3(0, 0.12, 0.1), 0.0, 0.8)
	Round.lathe(dish, tilt, [[0.0, 0.0], [r * 0.55, r * 0.12], [r, r * 0.45], [r * 0.96, r * 0.5], [r * 0.5, r * 0.2], [0.0, r * 0.1]], [white, white, white, red, white, steel], 16)
	Round.beam(dish, tilt * Vector3(0, r * 0.1, 0), tilt * Vector3(0, r * 0.85, 0), 0.03, dark, 6)
	Things.ball(dish, tilt * Vector3(0, r * 0.88, 0), 0.08, red, 7, 4)
	return {"height": maxf(high + 0.15, hub.y + r), "work": Vector3(0.9, 0.9, hz - 0.35), "flag": Vector3(-1.45, tall, z + 0.8),
		"spin": {"kit": dish, "at": hub, "axis": Vector3.UP, "speed": 0.7}}
