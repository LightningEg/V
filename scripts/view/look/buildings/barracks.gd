extends RefCounted
## BARRACKS: a long olive hut with its round end to the front, a drill yard beside it: camp beds, a straw dummy, a flag.
##  L1 a long tent.  L2 the hut with a stove.  L3 a stone foot, sandbags, lamps and a longer flag.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var olive := Round.paint("#6f8048")
	var olive2 := olive.lightened(0.12)
	var dark := Round.paint(Things.BEAM)
	var straw := Round.paint("#e6c873")
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.5, Round.paint(Things.EARTH))
	var at := Vector3(-0.68, 0.05, -0.45)
	var out := {}
	if level == 1:
		Things.tent(k, at, Vector3(1.95, 1.7, 4.0), olive, olive2, 0.0, 9)
		out["height"] = 2.1
	else:
		var foot := 0.05 if level == 2 else 0.2
		if level == 3:
			Round.block(k, at + Vector3(0, 0.1, 0), Vector3(2.15, 0.3, 4.2), 0.1, Round.paint(Things.STONE))
		var tall := 0.95
		var top := Things.hall(k, Vector3(at.x, foot, at.z), Vector3(1.85, tall, 3.9), Round.paint("#d9b583" if level == 2 else Things.WALL), olive, olive2, 9, 1.15)
		var f := at.z + 1.95
		Things.door(k, Vector3(at.x, foot + 0.15, f), Round.paint("#c8452f"), 1.15, 0.66)
		Things.window(k, Vector3(at.x, foot + 1.55, f - 0.02), 0.34)
		for sz in [-1.3, -0.2, 0.9]:
			Things.window(k, Vector3(at.x + 0.93, foot + 0.68, at.z + sz), 0.34, false, PI * 0.5)
		var pipe := Vector3(at.x + 0.45, foot + tall + 0.6, at.z - 1.0)
		Round.lathe(k, Things.turned(pipe), [[0.11, 0.0], [0.11, 0.85], [0.18, 0.87], [0.14, 1.0], [0.0, 1.05]], Round.paint("#565d66"), 9)
		out["smoke"] = pipe + Vector3(0, 1.1, 0)
		out["height"] = top + 0.3
		if level == 3:
			for sx in [-0.55, 0.55]:
				Things.ball(k, Vector3(at.x + sx, 1.3, f + 0.12), 0.09, Things.lamp("#ffd070", 0.8), 8, 5)
			for i in 4:
				for s in [-1.0, 1.0]:
					Round.block(k, Vector3(at.x + s * 0.95, 0.17 + 0.16 * (i / 2), f + 0.35 + 0.42 * (i % 2)), Vector3(0.26, 0.17, 0.42), 0.075, Round.paint("#d8c08a").darkened(0.05 * (i % 2)))
	# the yard: beds, the dummy, the flag
	for i in level:
		var bed := Vector3(hx - 0.55, 0.1, -hz + 0.62 + 0.95 * i)
		Round.block(k, bed + Vector3(0, 0.16, 0), Vector3(0.8, 0.1, 0.56), 0.04, dark)
		Round.block(k, bed + Vector3(0.1, 0.26, 0), Vector3(0.6, 0.14, 0.54), 0.06, [Round.paint("#c8452f"), Round.paint("#3f6f9a"), Round.paint("#f0bd45")][i])
		Round.block(k, bed + Vector3(-0.28, 0.27, 0), Vector3(0.22, 0.14, 0.46), 0.06, Round.paint("#f5efdf"))
	var dummy := Vector3(hx - 0.62, 0.05, 1.05)
	Round.beam(k, dummy, dummy + Vector3(0, 1.5, 0), 0.055, dark, 6)
	Round.lathe(k, Things.turned(dummy + Vector3(0, 0.6, 0)), [[0.0, 0.0], [0.2, 0.03], [0.26, 0.3], [0.16, 0.62], [0.0, 0.66]], [straw, straw, Round.paint("#c8452f"), straw, straw], 9)
	Things.ball(k, dummy + Vector3(0, 1.42, 0), 0.18, straw.lightened(0.05), 9, 6)
	Round.beam(k, dummy + Vector3(-0.45, 1.08, 0), dummy + Vector3(0.45, 1.08, 0), 0.05, dark, 6)
	Round.slab(k, Things.turned(dummy + Vector3(0.0, 0.92, 0.28)), Round.rounded(Vector2(0.3, 0.3), 0.15, 4), 0.05, 0.015, Round.paint("#f5efdf"))
	Things.ball(k, dummy + Vector3(0, 0.92, 0.3), 0.07, Round.paint("#c8452f"), 7, 4)
	Things.crate(k, Vector3(hx - 1.1, 0.08, hz - 0.45), 0.46, olive, 0.2)
	Things.banner(k, Vector3(hx - 0.32, 0.05, hz - 0.35), [2.1, 2.4, 2.8][level - 1], Round.paint("#c8452f"), 0.5, PI)
	out["work"] = dummy + Vector3(0, 1.0, 0.5)
	out["flag"] = Vector3(at.x + 0.9, 1.0, at.z + 1.9)
	return out
