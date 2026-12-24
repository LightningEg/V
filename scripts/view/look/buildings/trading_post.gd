extends RefCounted
## TRADING POST: a striped market tent with golden scales on top and open crates of goods in front.
##  L1 a canvas stall.  L2 a store under the big tent.  L3 a stone floor, a second stall and lamps.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var red := Round.paint("#c8452f")
	var cream := Round.paint("#f5e8c8")
	var gold := Round.paint("#e6b545")
	var wood := Round.paint("#c08d55")
	var dark := Round.paint(Things.BEAM)
	var hz := size.y * 0.5
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint(Things.EARTH if level < 3 else "#b7ad9b"))
	var z := -0.55
	var tall: float = [1.55, 1.7, 1.85][level - 1]
	var top := 0.0
	if level == 1:
		top = Things.shed(k, Vector3(0, 0.05, z), Vector3(2.7, tall, 1.6), red, cream, 9, 0.7)
		Round.block(k, Vector3(0, 0.7, z - 0.8), Vector3(2.7, 1.2, 0.1), 0.05, wood.darkened(0.15))
	else:
		Things.hut(k, Vector3(0, 0.05, z - 0.15), Vector3(2.7, tall - 0.2, 1.45), Round.paint(Things.WALL), red, cream, 9, 0.5)
		top = tall + 0.5
		Things.door(k, Vector3(-0.75, 0.2, z + 0.6), Round.paint("#3f8a86"), 1.1, 0.6)
		Things.window(k, Vector3(0.0, 1.05, z + 0.6), 0.42)
	# the scales
	var foot := Vector3(0, top - 0.1, z)
	Round.lathe(k, Things.turned(foot), [[0.0, 0.0], [0.2, 0.0], [0.07, 0.14], [0.055, 0.72], [0.1, 0.78], [0.0, 0.88]], gold, 10)
	var lean := 0.1
	Round.beam(k, foot + Vector3(-0.72, 0.72 - lean, 0), foot + Vector3(0.72, 0.72 + lean, 0), 0.045, gold, 7)
	for sx in [-1.0, 1.0]:
		var hang := foot + Vector3(sx * 0.68, 0.72 + sx * lean, 0)
		for e in 3:
			var a := TAU * e / 3.0
			Round.beam(k, hang, hang + Vector3(cos(a) * 0.2, -0.42, sin(a) * 0.2), 0.012, gold.darkened(0.2), 4)
		Round.lathe(k, Things.turned(hang + Vector3(0, -0.52, 0)), [[0.0, 0.0], [0.16, 0.04], [0.25, 0.12], [0.2, 0.12], [0.0, 0.07]], gold, 10)
		Things.ball(k, hang + Vector3(0, -0.38, 0), 0.12, wood if sx < 0.0 else Round.paint("#8dbb55"), 7, 4)
	# the counter and what is for sale
	Round.block(k, Vector3(0.35, 0.72, z + 1.35), Vector3(1.9, 0.12, 0.6), 0.05, wood)
	Round.block(k, Vector3(0.35, 0.36, z + 1.35), Vector3(1.75, 0.6, 0.48), 0.06, dark)
	for i in 4:
		var c: Color = [Round.paint("#c0503a"), Round.paint("#f0bd45"), Round.paint("#8dbb55"), Round.paint("#8fb7d6")][i]
		var at := Vector3(-0.35 + 0.44 * i, 0.78, z + 1.35)
		Round.lathe(k, Things.turned(at), [[0.0, 0.0], [0.13, 0.0], [0.18, 0.13], [0.0, 0.1]], Round.paint("#c79a5a"), 8)
		for b in 3:
			Things.ball(k, at + Vector3(cos(b * 2.1) * 0.08, 0.15, sin(b * 2.1) * 0.08), 0.075, c, 6, 4)
	Things.crate(k, Vector3(-1.35, 0.08, 1.0), 0.52, wood, 0.2)
	Things.sack(k, Vector3(-0.8, 0.08, 1.4), 0.21, Round.paint("#dcc48c"), Round.paint("#a88a5a"))
	Round.barrel(k, Things.turned(Vector3(1.45, 0.08, 1.4)), 0.22, 0.56, Round.paint("#a87245"), Round.paint("#8a5c36"))
	Things.banner(k, Vector3(-1.6, 0.05, -0.1), 2.3, Round.paint("#3f6f9a"), 0.42, PI * 0.5)
	if level >= 3:
		Things.shed(k, Vector3(1.25, 0.05, 0.9), Vector3(0.95, 1.35, 1.1), Round.paint("#3f6f9a"), cream, 5, 0.4)
		Things.crate(k, Vector3(1.2, 0.08, 0.75), 0.46, Round.paint("#c8452f"))
		for sx in [-1.25, 1.25]:
			Things.lantern(k, Vector3(sx, 1.35, z + 0.72), 1.1)
	return {"height": top + 0.85, "work": Vector3(0.45, 0.95, hz - 0.35), "flag": Vector3(1.5, tall - 0.2, z + 0.7)}
