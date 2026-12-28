extends RefCounted
## FISH HOUSE: a blue-roofed hut by the sea, racks of fish drying in front and a boat turned over beside it.
##  L1 the hut and one rack.  L2 a second rack and a smoking chimney.  L3 a stack of barrels and a lamp.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func _fish(k: MeshKit, at: Vector3, skin: Color) -> void:
	Round.lathe(k, Things.turned(at), [[0.0, 0.0], [0.05, -0.05], [0.09, -0.16], [0.07, -0.28], [0.025, -0.36], [0.0, -0.36]], skin, 7)
	Round.block(k, at + Vector3(0, -0.41, 0), Vector3(0.15, 0.09, 0.03), 0.015, skin.darkened(0.12))

static func build(k: MeshKit, _glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var wall := Round.paint("#e9e1cd")
	var blue := Round.paint("#3f7fa8")
	var wood := Round.paint("#b57f4c")
	var skin := Round.paint("#7fb3cb")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint("#d8cba6"))
	var top := Things.hut(k, Vector3(-0.45, 0.05, -0.7), Vector3(2.2, 1.3, 1.6), wall, blue, Round.paint("#f1ddb0"), 6, 0.9)
	Things.door(k, Vector3(-0.45, 0.08, 0.14), wood, 1.05, 0.64)
	for sx in [-1.12, 0.22]:
		Round.block(panes, Vector3(sx, 0.9, 0.115), Vector3(0.3, 0.32, 0.04), 0.03, Color.WHITE)
	# the racks
	for i in 1 if level == 1 else 2:
		var x := -0.75 + 1.5 * i
		for sx in [-0.62, 0.62]:
			Round.beam(k, Vector3(x + sx, 0.05, 1.15), Vector3(x + sx, 1.1, 1.15), 0.05, wood, 7)
		Round.beam(k, Vector3(x - 0.7, 1.05, 1.15), Vector3(x + 0.7, 1.05, 1.15), 0.045, wood.lightened(0.06), 7)
		for n in 4:
			_fish(k, Vector3(x - 0.45 + 0.3 * n, 1.02, 1.15), skin.lightened(0.08 * (n % 2)))
	# the boat, keel up
	var hull := Things.turned(Vector3(1.25, 0.06, -0.75))
	hull.basis = hull.basis * Basis.from_scale(Vector3(0.42, 0.42, 1.0))
	Round.lathe(k, hull, [[0.95, 0.0], [0.98, 0.14], [0.82, 0.6], [0.45, 0.95], [0.0, 1.05]], [Round.paint("#c8452f"), Round.paint("#f1ddb0"), Round.paint("#c8452f"), Round.paint("#c8452f"), Round.paint("#b23c28")], 14)
	for i in [1, 2, 4][level - 1]: # salt barrels
		var row := 0 if i < 3 else 1
		var at := Vector3(1.55 - 0.02 * i, 0.06 + 0.46 * row, 0.35 + 0.44 * (i - 3 * row) + 0.4 * row)
		Round.barrel(k, Things.turned(at), 0.19, 0.44, wood, Round.paint("#f7f4ea"))
	var smoke := Vector3(-0.45, top + 0.1, -0.7)
	if level >= 2:
		smoke = Things.chimney(k, Vector3(-1.5, 0.05, -1.2), 2.2)
	if level >= 3:
		Things.lantern(k, Vector3(0.62, 0.95, 0.12), 1.1)
	return {"height": top + 0.1, "smoke": smoke, "work": Vector3(-0.2, 0.6, 1.1), "flag": Vector3(-1.6, 0.1, 0.5)}
