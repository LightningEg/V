extends RefCounted
## DROP POINT: a low round-cornered platform that says "put it down here": a bright ring and arrow on the deck, a few
## goods at the back, a pole with a yellow banner.  L1 planks.  L2 a raised stage with rails.  L3 stone and a lamp.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var yellow := Round.paint("#f0bd45")
	var wood := Round.paint("#c08d55")
	var dark := Round.paint(Things.BEAM)
	var deck: float = [0.14, 0.24, 0.3][level - 1]
	var half := size.x * 0.5 - 0.04
	Round.pad(k, size - Vector2(0.06, 0.06), deck, 0.34, [Round.paint(Things.EARTH), dark, Round.paint(Things.STONE)][level - 1])
	if level < 3:
		for i in 5:
			Round.block(k, Vector3(-0.6 + 0.3 * i, deck + 0.02, 0), Vector3(0.28, 0.08, size.y - 0.16), 0.03, wood.darkened(0.06 * (i % 2)))
	else:
		for i in 9:
			Round.block(k, Vector3(-0.5 + 0.5 * (i % 3), deck + 0.01, -0.5 + 0.5 * (i / 3)), Vector3(0.47, 0.07, 0.47), 0.05, Round.paint("#c6bca9").darkened(0.05 * ((i * 5) % 3)))
	var y := deck + 0.06
	# the arrow: down here
	Round.block(k, Vector3(0, y, 0.16), Vector3(0.22, 0.035, 0.46), 0.015, yellow)
	Round.slab(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y + 0.01, 0.5)), PackedVector2Array([Vector2(-0.3, -0.08), Vector2(0.3, -0.08), Vector2(0, 0.28)]), 0.04, 0.0, yellow)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			Round.block(k, Vector3(sx * (half - 0.2), y, sz * (half - 0.09)), Vector3(0.32, 0.05, 0.1), 0.02, yellow)
			Round.block(k, Vector3(sx * (half - 0.09), y, sz * (half - 0.2)), Vector3(0.1, 0.05, 0.32), 0.02, yellow)
	Things.crate(k, Vector3(-0.42, y, -0.45), 0.44, wood, 0.15)
	Things.sack(k, Vector3(0.05, y, -0.5), 0.17, Round.paint("#dcc48c"), Round.paint("#a88a5a"))
	var tall: float = [1.75, 1.95, 2.15][level - 1]
	Things.banner(k, Vector3(0.62, deck, -0.62), tall, yellow, 0.44, PI)
	if level >= 2:
		for sx in [-1.0, 1.0]:
			for sz in [-0.72, 0.1]:
				Round.beam(k, Vector3(sx * half, deck, sz), Vector3(sx * half, deck + 0.42, sz), 0.05, dark, 6)
			Round.beam(k, Vector3(sx * half, deck + 0.36, -0.76), Vector3(sx * half, deck + 0.36, 0.14), 0.04, dark, 6)
		Round.barrel(k, Things.turned(Vector3(0.42, y, -0.32)), 0.18, 0.46, Round.paint("#a87245"), Round.paint("#8a5c36"))
	if level >= 3:
		Things.crate(k, Vector3(-0.4, y + 0.44, -0.47), 0.36, Round.paint("#c8452f"), 0.5)
		for sx in [-1.0, 1.0]:
			Things.lantern(k, Vector3(sx * (half - 0.1), deck + 0.02, half - 0.1), 1.1)
	return {"height": deck + tall + 0.13, "work": Vector3(0, deck + 0.15, half * 0.4)}
