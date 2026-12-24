extends RefCounted
## GUNSMITH: a dark red smithy with a forge under a brick hood, an anvil and a rack of barrels.
##  L1 an open shed.  L2 walls and a rifle sign.  L3 stone, a second chimney collar, lamps and finished guns.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var tile := Round.paint("#6a4a58")
	var steel := Round.paint("#a9b3ba")
	var dark := Round.paint("#4a5058")
	var wood := Round.paint("#c08d55")
	var brick := Round.paint("#b0604a")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH))
	var z := -0.65
	var tall: float = [1.5, 1.6, 1.75][level - 1]
	var top := 0.0
	var house := Vector3(-0.55, 0.05, z)
	if level == 1:
		top = Things.shed(k, house, Vector3(2.0, tall, 1.6), tile, tile.lightened(0.12), 6, 0.65)
		Round.block(k, house + Vector3(0, 0.7, -0.78), Vector3(2.0, 1.3, 0.1), 0.05, wood.darkened(0.15))
	else:
		top = Things.hut(k, house, Vector3(2.15, tall, 1.7), Round.paint("#d9b583" if level == 2 else "#c9c0ae"), tile, tile.lightened(0.12), 6, 0.75)
		Things.door(k, house + Vector3(-0.55, 0.17, 0.85), Round.paint("#c8452f"), 1.1, 0.62)
		Things.window(k, house + Vector3(0.5, 0.95, 0.86), 0.42)
		# the sign: a long rifle over the door
		var sign_at := house + Vector3(0, tall + 0.3, 1.0)
		Round.beam(k, sign_at + Vector3(-0.85, 0, 0), sign_at + Vector3(0.75, 0.0, 0), 0.05, dark, 7)
		Round.box(k, Things.turned(sign_at + Vector3(0.55, -0.07, 0), 0.0, 0.0, -0.18), Vector3(0.62, 0.17, 0.09), 0.05, wood)
		Round.box(k, Things.turned(sign_at + Vector3(0.2, -0.02, 0)), Vector3(0.36, 0.13, 0.1), 0.04, dark)
	# the forge
	var fire := Vector3(1.15, 0.05, z)
	Round.block(k, fire + Vector3(0, 0.36, 0), Vector3(1.05, 0.72, 1.1), 0.1, brick)
	Round.pile(k, fire + Vector3(0, 0.7, 0), Vector2(0.4, 0.42), 0.16, Things.lamp("#ff7a30", 0.9), Things.lamp("#ffd060", 1.0), 1.0, 0.2, 9, 3)
	for sx in [-0.42, 0.42]:
		Round.block(k, fire + Vector3(sx, 1.0, -0.35), Vector3(0.16, 0.7, 0.2), 0.05, brick.darkened(0.12))
	Round.lathe(k, Things.turned(fire + Vector3(0, 1.28, -0.1)), [[0.62, 0.0], [0.62, 0.1], [0.27, 0.55], [0.22, tall + 0.2], [0.29, tall + 0.24], [0.29, tall + 0.36], [0.16, tall + 0.36], [0.0, tall + 0.24]], [dark, dark, brick, brick, dark, dark, dark, dark], 12)
	var smoke := fire + Vector3(0, 1.28 + tall + 0.42, -0.1)
	# the anvil on its stump
	var anvil := Vector3(0.75, 0.08, 0.85)
	Round.trunk(k, anvil, anvil + Vector3(0, 0.42, 0), 0.25, Round.paint("#84644c"), Round.paint("#e8c48b"), 10)
	Round.block(k, anvil + Vector3(0, 0.49, 0), Vector3(0.24, 0.14, 0.2), 0.04, dark)
	Round.block(k, anvil + Vector3(0, 0.62, 0), Vector3(0.56, 0.15, 0.25), 0.05, steel)
	Round.lathe(k, Transform3D(Basis(Vector3.BACK, PI * 0.5), anvil + Vector3(-0.27, 0.63, 0)), [[0.09, 0.0], [0.05, 0.14], [0.0, 0.22]], steel, 7)
	# the rack of barrels
	for sx in [-1.45, -0.35]:
		Round.beam(k, Vector3(sx, 0.05, 1.2), Vector3(sx, 0.85, 1.05), 0.055, wood.darkened(0.25), 6)
	Round.beam(k, Vector3(-1.5, 0.7, 1.07), Vector3(-0.3, 0.7, 1.07), 0.045, wood.darkened(0.25), 6)
	for i in level + 2:
		var x := -1.32 + 0.2 * i
		Round.beam(k, Vector3(x, 0.1, 1.36), Vector3(x, 1.12, 1.02), 0.04, dark if i % 2 == 0 else steel, 6)
		if level >= 3:
			Round.block(k, Vector3(x, 0.24, 1.34), Vector3(0.09, 0.3, 0.12), 0.03, wood)
	Things.crate(k, Vector3(1.4, 0.08, 1.35), 0.42, Round.paint("#6f8048"), 0.3)
	if level >= 3:
		Things.ball(k, house + Vector3(-1.02, 1.25, 1.0), 0.09, Things.lamp("#ffd070", 0.8), 8, 5)
		Things.ball(k, house + Vector3(-0.1, 1.25, 1.0), 0.09, Things.lamp("#ffd070", 0.8), 8, 5)
		Round.barrel(k, Things.turned(Vector3(-1.5, 0.08, 0.55)), 0.2, 0.52, Round.paint("#5f7f94"), Round.paint("#46606f"))
	return {"height": maxf(top, smoke.y), "smoke": smoke, "work": anvil + Vector3(0, 0.8, 0), "flag": house + Vector3(-1.0, tall + 0.1, 0.8)}
