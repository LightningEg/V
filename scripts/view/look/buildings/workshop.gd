extends RefCounted
## WORKSHOP: a teal-doored shop with a big gear over the front and a workbench outside.
##  L1 the shop and a bench.  L2 a chimney and a tool wall.  L3 an upper floor with a hoist.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var tile := Round.paint("#d99a3a")
	var steel := Round.paint("#a9b3ba")
	var wood := Round.paint("#c08d55")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH))
	var tall: float = [1.55, 1.7, 2.5][level - 1]
	var z := -0.62
	var top := Things.hut(k, Vector3(0, 0.05, z), Vector3(3.0, tall, 1.75), Round.paint("#e6d2a6"), tile, tile.lightened(0.1), 7, 0.9)
	var f := z + 0.88
	Things.door(k, Vector3(-0.85, 0.22, f), Round.paint("#3f8a86"), 1.15, 0.8)
	Things.window(k, Vector3(0.75, 1.1, f + 0.01), 0.52)
	Round.gear(k, Things.turned(Vector3(0.05, tall + 0.32, f + 0.2)), 0.42, 0.14, 9, steel)
	# --- the bench outside: a vice, a hammer, a box of parts ---
	Round.block(k, Vector3(0.55, 0.68, 0.98), Vector3(1.9, 0.13, 0.62), 0.05, wood)
	for sx in [-0.25, 1.35]:
		Round.block(k, Vector3(sx, 0.35, 0.98), Vector3(0.14, 0.6, 0.5), 0.05, wood.darkened(0.2))
	Round.block(k, Vector3(1.2, 0.85, 1.0), Vector3(0.24, 0.24, 0.3), 0.06, Round.paint("#3f7fa8"))
	Round.beam(k, Vector3(1.2, 0.86, 1.1), Vector3(1.2, 0.86, 1.36), 0.035, steel, 6)
	Round.beam(k, Vector3(0.2, 0.79, 0.85), Vector3(0.62, 0.79, 1.05), 0.03, wood.darkened(0.3), 6)
	Round.block(k, Vector3(0.62, 0.82, 1.05), Vector3(0.12, 0.13, 0.26), 0.04, steel, 0.45)
	Things.crate(k, Vector3(-1.35, 0.08, 1.15), 0.5, Round.paint("#c8452f"), 0.2)
	Round.tyre(k, Things.turned(Vector3(-0.8, 0.2, 1.35)), 0.28, 0.18, Round.paint("#474747"), steel)
	var out := {"height": top, "work": Vector3(0.7, 0.85, 1.0), "flag": Vector3(-1.45, tall + 0.3, z + 0.6)}
	if level >= 2:
		out["smoke"] = Things.chimney(k, Vector3(1.0, tall + 0.3, z - 0.3), 0.95)
		for i in 3:
			Round.beam(k, Vector3(-0.2 + 0.18 * i, 0.95, f + 0.08), Vector3(-0.2 + 0.18 * i, 1.4 - 0.08 * i, f + 0.08), 0.035, [steel, wood, steel][i], 6)
	if level >= 3:
		Round.beam(k, Vector3(-1.45, 1.68, f), Vector3(1.45, 1.68, f), 0.07, Round.paint(Things.BEAM), 7)
		for sx in [-0.85, 0.85]:
			Things.window(k, Vector3(sx, 2.12, f + 0.01), 0.42)
		Round.beam(k, Vector3(0.05, 2.02, f - 0.1), Vector3(0.05, 2.02, f + 0.75), 0.06, wood.darkened(0.2), 6)
		Round.beam(k, Vector3(0.05, 1.98, f + 0.68), Vector3(0.05, 1.45, f + 0.68), 0.02, Round.paint("#e0cf9c"), 5)
		Things.crate(k, Vector3(0.05, 1.1, f + 0.68), 0.36, wood)
	return out
