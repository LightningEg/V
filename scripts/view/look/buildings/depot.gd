extends RefCounted
## DEPOT: a low store with an open front: crates, sacks and drums under a blue roof.
##  L1 a few crates.  L2 shelves up to the roof.  L3 stone walls and more of everything.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var roof := Round.paint("#3f7fa8")
	var wood := Round.paint("#c08d55")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.4, Round.paint(Things.EARTH))
	var tall: float = [1.4, 1.65, 1.8][level - 1]
	var top := Things.shed(k, Vector3(0, 0.08, -0.4), Vector3(size.x - 0.45, tall, size.y - 1.3), roof, Round.paint("#f1ddb0"), 5, 0.6)
	var wall := wood.darkened(0.2) if level < 3 else Round.paint(Things.STONE)
	Round.block(k, Vector3(0, tall * 0.42, -hz + 0.3), Vector3(size.x - 0.4, tall * 0.8, 0.12), 0.05, wall)
	for sx in [-1.0, 1.0]:
		Round.block(k, Vector3(sx * (hx - 0.24), 0.4, -0.5), Vector3(0.1, 0.62, size.y - 1.6), 0.04, wall.lightened(0.05))
	for row in [[-0.3, -1.15, 0.6, 0.1], [0.36, -1.05, 0.5, -0.2], [-0.32, -0.35, 0.5, 0.0], [-0.3, -1.12, 0.42, 0.4]].slice(0, level + 1):
		var on := 0.08 if row[3] != 0.4 else 0.66
		Things.crate(k, Vector3(row[0], on, row[1]), row[2], wood.lightened(0.06 * row[2]), row[3])
	Round.barrel(k, Things.turned(Vector3(0.36, 0.08, -0.3)), 0.23, 0.62, Round.paint("#c8452f"), Round.paint("#8a2f22"))
	Things.sack(k, Vector3(-0.42, 0.08, 1.05), 0.24, Round.paint("#dcc08a"), Round.paint("#8d5f3c"))
	Things.sack(k, Vector3(-0.05, 0.08, 1.3), 0.21, Round.paint("#d3b47a"), Round.paint("#8d5f3c"))
	if level >= 2:
		Things.crate(k, Vector3(0.42, 0.08, 1.15), 0.46, Round.paint("#5f9a86"), 0.25)
	return {"height": top}
