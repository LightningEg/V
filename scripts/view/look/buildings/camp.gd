extends RefCounted
## CAMP: the gatherers' camp: a tent, a fire with a kettle, baskets of finds.
##  L1 a canvas tent.  L2 a wooden cabin with a drying rack.  L3 a log house with a stone chimney and lanterns.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var green := Round.paint("#6f9a56")
	var cream := Round.paint("#efe2bd")
	var bark := Round.paint("#a5764a")
	var wood := Round.paint("#e8c48b")
	var dark := Round.paint(Things.BEAM)
	var hz := size.y * 0.5
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.45, Round.paint(Things.EARTH))
	var out := {"work": Vector3(0.1, 0.6, hz - 0.45)}
	var z := -0.75
	if level == 1:
		Things.tent(k, Vector3(0, 0.06, z), Vector3(1.55, 1.35, 1.75), green, cream, 0.0, 5)
		out["height"] = 1.75
	else:
		var tall: float = [0.0, 1.25, 1.5][level - 1]
		if level == 2:
			out["height"] = Things.hall(k, Vector3(0, 0.05, z), Vector3(1.38, tall, 1.75), Round.paint("#d9b583"), green, green.lightened(0.1), 5, 0.95)
		else: # logs laid on each other
			for i in 6:
				var y := 0.2 + 0.25 * i
				for sx in [-1.0, 1.0]:
					Round.trunk(k, Vector3(sx * 0.62, y, z - 0.95), Vector3(sx * 0.62, y, z + 0.95), 0.14, bark.darkened(0.05 * (i % 2)), wood, 8)
				for sz in [-0.82, 0.82]:
					Round.trunk(k, Vector3(-0.8, y + 0.1, z + sz), Vector3(0.8, y + 0.1, z + sz), 0.13, bark.darkened(0.05 * (i % 2)), wood, 8)
			Round.slab(k, Things.turned(Vector3(0, tall + 0.25, z + 0.8)), Round.rounded(Vector2(1.15, 1.1), 0.5, 4), 0.14, 0.0, wood.darkened(0.1))
			Round.roof(k, Things.turned(Vector3(0, tall + 0.14, z), PI * 0.5), Vector3(2.15, 0.95, 1.75), 0.16, green, green.lightened(0.1), 7)
			out["height"] = tall + 1.15
		Things.door(k, Vector3(0, 0.2, z + (0.88 if level == 2 else 0.95)), Round.paint("#c8452f"), 1.0, 0.5)
		Things.window(k, Vector3(0, tall + 0.42, z + (0.86 if level == 2 else 0.9)), 0.3)
		if level == 3:
			out["smoke"] = Things.chimney(k, Vector3(0.42, tall + 0.2, z - 0.55), 1.0, 0.36)
			for sx in [-0.45, 0.45]:
				Things.ball(k, Vector3(sx, 1.12, z + 1.08), 0.08, Things.lamp("#ffd070", 0.8), 7, 4)
	# the fire and its kettle
	var fire := Vector3(-0.32, 0.08, 0.95)
	Things.fire(k, fire, 0.3)
	for sx in [-0.42, 0.42]:
		Round.beam(k, fire + Vector3(sx, 0, 0), fire + Vector3(0, 0.95, 0), 0.03, dark, 5)
	Round.lathe(k, Things.turned(fire + Vector3(0, 0.42, 0)), [[0.0, 0.0], [0.13, 0.03], [0.15, 0.13], [0.11, 0.2], [0.0, 0.2]], Round.paint("#4a4f57"), 8)
	if level < 3:
		out["smoke"] = fire + Vector3(0, 1.0, 0)
	# baskets of finds, a log to sit on, firewood
	for i in level:
		var at := Vector3(0.52 - 0.02 * i, 0.08, 0.5 + 0.42 * i)
		Round.lathe(k, Things.turned(at), [[0.0, 0.0], [0.14, 0.0], [0.19, 0.24], [0.16, 0.24], [0.0, 0.2]], Round.paint("#c79a5a"), 9)
		for b in 3:
			Things.ball(k, at + Vector3(cos(b * 2.1) * 0.08, 0.26, sin(b * 2.1) * 0.08), 0.075, Round.paint(["#c0503a", "#8dbb55", "#8a5fae"][i % 3]), 6, 4)
	Round.trunk(k, Vector3(-0.62, 0.2, 1.52), Vector3(0.28, 0.2, 1.6), 0.13, bark, wood, 8)
	if level >= 2:
		for sz in [-0.05, 0.42]: # what they found dries in the wind
			Round.beam(k, Vector3(-0.68, 0.05, sz), Vector3(-0.68, 0.95, sz), 0.035, dark, 5)
		Round.beam(k, Vector3(-0.68, 0.92, -0.1), Vector3(-0.68, 0.92, 0.47), 0.03, dark, 5)
		for i in 3:
			Things.ball(k, Vector3(-0.68, 0.76, 0.03 + 0.16 * i), 0.08, Round.paint(["#8dbb55", "#c0503a", "#d9a441"][i]), 6, 4)
	out["flag"] = Vector3(0.62, 1.1, z + 0.8)
	return out
