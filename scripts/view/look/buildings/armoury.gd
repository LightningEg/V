extends RefCounted
## ARMOURY: a squat round strongroom with one very large shield over the door; an anvil and spears before it.
##  L1 a stockade.  L2 stone with battlements.  L3 fire bowls and crossed swords.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var steel := Round.paint("#b4bec4")
	var dark := Round.paint("#4a5058")
	var wood := Round.paint("#c08d55")
	var red := Round.paint("#c8452f")
	var gold := Round.paint("#e6b545")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH))
	var at := Vector3(0, 0.05, -0.55)
	var r := 1.25
	var tall: float = [1.45, 1.75, 2.0][level - 1]
	var height := tall + 0.95
	if level == 1:
		for i in 15:
			var a := TAU * i / 15.0
			if absf(angle_difference(a, PI * 0.5)) > 0.35:
				Things.pale(k, at + Vector3(cos(a) * r, 0, sin(a) * r * 0.86), 0.25, tall - 0.1 + 0.12 * (i % 2), 0.05 * (i % 3))
		Round.lathe(k, Things.turned(at + Vector3(0, tall - 0.05, 0)), [[1.12, 0.0], [1.06, 0.16], [0.6, 0.55], [0.0, 0.72]], [Round.paint("#6f8048"), Round.paint("#6f8048"), Round.paint("#86985a"), Round.paint("#6f8048")], 14)
	else:
		var stone := Round.paint("#b3aa9b" if level == 2 else "#a4a9ad")
		Things.drum(k, at, r + 0.16, r + 0.08, 0.3, stone.darkened(0.15), 16)
		Things.drum(k, at + Vector3(0, 0.25, 0), r + 0.04, r - 0.08, tall - 0.25, stone, 16)
		Things.drum(k, at + Vector3(0, tall, 0), r + 0.06, r + 0.06, 0.2, stone.lightened(0.08), 16)
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			Round.block(k, at + Vector3(cos(a) * (r - 0.1), tall + 0.34, sin(a) * (r - 0.1)), Vector3(0.3, 0.34, 0.5), 0.08, stone.lightened(0.05), -a)
		Round.lathe(k, Things.turned(at + Vector3(0, tall + 0.16, 0)), [[0.95, 0.0], [0.7, 0.3], [0.0, 0.62]], Round.paint("#6f8048"), 14)
	var f := at.z + r * (0.86 if level == 1 else 1.0)
	Things.door(k, Vector3(0, 0.2, f), wood, 1.0, 0.7)
	# the shield
	var s := Things.turned(Vector3(0, tall + 0.08, f + 0.2), 0.0, -0.12)
	if level >= 3:
		for sx in [-1.0, 1.0]:
			var sword := s * Things.turned(Vector3(0, 0.05, -0.06), 0.0, 0.0, sx * 0.85)
			Round.box(k, sword, Vector3(0.12, 1.75, 0.05), 0.02, steel.lightened(0.1))
			Round.box(k, sword * Things.turned(Vector3(0, -0.62, 0)), Vector3(0.42, 0.09, 0.09), 0.035, gold)
			Things.ball(k, sword * Vector3(0, -0.92, 0), 0.08, gold, 7, 4)
	for row in [[1.0, 0.0, 0.12, steel], [0.84, 0.05, 0.1, red], [0.0, 0, 0, red]]:
		if row[0] > 0.0:
			Round.slab(k, s * Things.turned(Vector3(0, 0, row[1])), _shield(row[0]), row[2], 0.03, row[3])
	Round.slab(k, s * Things.turned(Vector3(0, 0.02, 0.11)), PackedVector2Array([Vector2(-0.32, -0.08), Vector2(0, -0.3), Vector2(0.32, -0.08), Vector2(0.32, 0.12), Vector2(0, -0.1), Vector2(-0.32, 0.12)]), 0.05, 0.0, gold)
	# the yard
	var stump := Vector3(0.95, 0.08, 1.12)
	Round.trunk(k, stump, stump + Vector3(0, 0.42, 0), 0.24, Round.paint("#84644c"), Round.paint("#e8c48b"), 10)
	Round.block(k, stump + Vector3(0, 0.48, 0), Vector3(0.22, 0.13, 0.2), 0.04, dark)
	Round.block(k, stump + Vector3(0, 0.61, 0), Vector3(0.54, 0.15, 0.24), 0.05, steel)
	for sx in [-1.5, -0.55]:
		Round.beam(k, Vector3(sx, 0.05, 1.15), Vector3(sx, 0.9, 1.0), 0.05, wood.darkened(0.3), 6)
	Round.beam(k, Vector3(-1.55, 0.72, 1.02), Vector3(-0.5, 0.72, 1.02), 0.04, wood.darkened(0.3), 6)
	for i in level + 2:
		var x := -1.4 + 0.19 * i
		Round.beam(k, Vector3(x, 0.08, 1.36), Vector3(x, 1.3, 0.94), 0.03, wood, 5)
		Round.lathe(k, Round.along(Vector3(x, 1.28, 0.95), Vector3(0, 1.22, -0.42)), [[0.03, 0.0], [0.075, 0.08], [0.0, 0.28]], steel, 6)
	if level >= 3:
		for sx in [-1.35, 1.35]:
			Round.lathe(k, Things.turned(Vector3(sx, 0.05, 0.45)), [[0.2, 0.0], [0.08, 0.15], [0.07, 0.75], [0.24, 0.95], [0.2, 0.98], [0.0, 0.9]], dark, 9)
			Things.flame(k, Vector3(sx, 0.95, 0.45), 0.19, 0.5)
	return {"height": height, "work": stump + Vector3(0, 0.9, 0.1), "flag": Vector3(1.2, tall, at.z + 0.6)}

## A shield with a round top corner each side and a point below, `s` = its width.
static func _shield(s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 6: # the right side, up from the point
		var u := i / 5.0
		out.append(Vector2(sin(u * PI * 0.5) * 0.5, -0.62 + 0.72 * u * u) * s)
	out.append(Vector2(0.5, 0.42) * s)
	out.append(Vector2(0.25, 0.5) * s)
	out.append(Vector2(0.0, 0.47) * s)
	out.append(Vector2(-0.25, 0.5) * s)
	out.append(Vector2(-0.5, 0.42) * s)
	for i in range(5, 0, -1):
		var u := i / 5.0
		out.append(Vector2(-sin(u * PI * 0.5) * 0.5, -0.62 + 0.72 * u * u) * s)
	return out
