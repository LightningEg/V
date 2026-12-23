extends RefCounted
## SHELTER: a canvas roof over a plank floor, two bedrolls and a lantern. For the first two people.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, _level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var canvas := Round.paint("#d9a24c")
	var post := Round.paint("#9b6b42")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.4, Round.paint(Things.EARTH))
	for i in 7: # the floor
		Round.block(k, Vector3(0, 0.14, -hz + 0.4 + 0.36 * i), Vector3(size.x - 0.3, 0.1, 0.33), 0.04, Round.paint("#c99a62").darkened(0.06 * (i % 3)))
	var top := Things.shed(k, Vector3(0, 0.1, -0.35), Vector3(size.x - 0.5, 1.25, size.y - 1.3), canvas, Round.paint("#f1ddb0"), 5, 0.75)
	Round.block(k, Vector3(0, 0.7, -hz + 0.32), Vector3(size.x - 0.42, 1.0, 0.09), 0.04, canvas.darkened(0.12))
	for sx in [-0.36, 0.36]: # bedrolls
		Round.block(k, Vector3(sx, 0.28, -0.5), Vector3(0.52, 0.18, 1.35), 0.08, Round.paint("#4f7f9a" if sx < 0.0 else "#b0503f"))
		Round.block(k, Vector3(sx, 0.4, -1.02), Vector3(0.44, 0.14, 0.28), 0.06, Round.paint("#f3e3c0"))
	Round.beam(k, Vector3(hx - 0.3, 0.05, hz - 0.45), Vector3(hx - 0.3, 1.15, hz - 0.45), 0.055, post, 6)
	Things.ball(k, Vector3(hx - 0.3, 1.22, hz - 0.45), 0.12, Things.lamp("#ffd070", 0.8), 8, 5)
	Things.crate(k, Vector3(-hx + 0.4, 0.08, hz - 0.45), 0.42, Round.paint("#c08d55"), 0.2)
	return {"height": top}
