extends RefCounted
## SMELTER: a tall round furnace with a glowing tap, a hopper on top and bars of metal in front.
##  L1 the furnace.  L2 a bellows house and a second hoop of iron.  L3 the steel converter, tipped and glowing.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var brick := Round.paint("#9c5a4a")
	var iron := Round.paint("#58606a")
	var steel := Round.paint("#b4bec5")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint("#857a6a"))
	var at := Vector3(-0.6, 0.06, -0.6)
	Round.lathe(k, Things.turned(at), [[1.05, 0.0], [1.05, 0.3], [0.94, 0.34], [0.86, 1.1], [0.62, 1.8], [0.62, 2.1], [0.78, 2.3], [0.78, 2.42], [0.5, 2.42], [0.45, 2.2], [0.0, 2.2]], [iron, iron, brick, brick, brick.lightened(0.06), brick, iron, iron, iron, iron.darkened(0.5), iron.darkened(0.5)], 16)
	for y in ([0.85] if level == 1 else [0.62, 1.12, 1.62]):
		var r := lerpf(0.97, 0.7, (y - 0.4) / 1.4)
		Round.lathe(k, Things.turned(at), [[r - 0.08, y - 0.07], [r, y - 0.05], [r - 0.02, y + 0.05], [r - 0.1, y + 0.07]], iron.lightened(0.08), 16)
	# The tap: a dark arch, molten metal running down a channel into moulds.
	Round.block(k, at + Vector3(0, 0.5, 0.86), Vector3(0.62, 0.6, 0.34), 0.12, iron)
	Round.block(glow, at + Vector3(0, 0.42, 1.03), Vector3(0.34, 0.32, 0.06), 0.03, Color("#ff9a3c"))
	Round.block(k, at + Vector3(0, 0.2, 1.42), Vector3(0.34, 0.16, 0.84), 0.06, iron.darkened(0.2))
	Round.block(glow, at + Vector3(0, 0.27, 1.42), Vector3(0.18, 0.06, 0.8), 0.02, Color("#ffb347"))
	for i in [3, 5, 6][level - 1]: # bars
		var row := 0 if i < 3 else (1 if i < 5 else 2)
		var x: float = 0.72 + 0.34 * (i - [0, 3, 5][row]) + 0.17 * row
		Round.block(k, Vector3(x, 0.18 + 0.17 * row, 1.35), Vector3(0.28, 0.16, 0.62), 0.05, steel.darkened(0.06 * (i % 2)))
	Round.pile(k, Vector3(1.15, 0.06, -1.15), Vector2(0.62, 0.55), 0.5, Round.paint("#8a5a40"), Round.paint("#a5643f"), 3.0, 0.2, 12, 4)
	if level >= 2:
		Round.block(k, Vector3(0.95, 0.62, -0.15), Vector3(0.95, 1.05, 0.8), 0.12, Round.paint("#3f7fa8"))
		Round.roof(k, Things.turned(Vector3(0.95, 1.12, -0.15)), Vector3(1.2, 0.35, 1.05), 0.1, Round.paint("#e0a63c"), Round.paint("#f1ddb0"), 4)
		Round.tube(k, [Vector3(0.5, 0.8, -0.2), Vector3(0.25, 0.8, -0.3), Vector3(0.15, 0.7, -0.4)], 0.13, iron, 8)
	if level >= 3:
		Round.lathe(k, Things.turned(Vector3(1.05, 1.62, 0.6), 0.0, 0.7), [[0.0, -0.4], [0.3, -0.34], [0.42, 0.0], [0.34, 0.36], [0.24, 0.46], [0.18, 0.4], [0.0, 0.4]], [iron, iron, iron, iron.lightened(0.1), iron.lightened(0.1), Things.lamp("#ff9a3c", 1.0), Things.lamp("#ffd35c", 1.0)], 12)
		for sx in [-0.5, 0.5]:
			Round.beam(k, Vector3(1.05 + sx, 0.05, 0.6), Vector3(1.05 + sx, 1.68, 0.6), 0.08, iron, 7)
	return {"height": 2.6, "smoke": at + Vector3(0, 2.45, 0), "work": Vector3(-0.6, 0.5, 1.1), "flag": Vector3(-1.55, 0.1, 0.9)}
