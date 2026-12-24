extends RefCounted
## FLAX FIELD: beds of green flax with blue flowers, watched by a scarecrow; dried sheaves wait at the front.
##  L1 three beds.  L2 taller flax and a drying rack.  L3 a water channel and a small tool shed.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var soil := Round.paint("#7d5a3e")
	var wood := Round.paint(Things.BEAM)
	var straw := Round.paint("#e6c873")
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	Round.pad(k, size - Vector2(0.06, 0.06), 0.09, 0.45, Round.paint("#a99566"))
	var tall: float = [0.52, 0.64, 0.7][level - 1]
	for row in 3:
		var z := -hz + 0.62 + 0.82 * row
		Round.block(k, Vector3(-0.35, 0.12, z), Vector3(size.x - 1.3, 0.2, 0.52), 0.09, soil)
		for i in 9:
			var x := -hx + 0.62 + 0.51 * i
			var h := tall * (0.9 + 0.16 * sin(i * 2.4 + row * 1.7))
			var green := Round.paint("#6fae4c").lightened(0.06 * ((i + row) % 3))
			var at := Vector3(x, 0.18, z + 0.05 * sin(i * 3.1))
			Round.lathe(k, Things.turned(at, i * 0.9), [[0.09, 0.0], [0.2, h * 0.75], [0.12, h], [0.0, h * 1.02]], [green.darkened(0.2), green, green.lightened(0.08), green.lightened(0.08)], 6)
			for f in 3:
				var a := TAU * (f / 3.0) + i
				Things.ball(k, at + Vector3(cos(a) * 0.12, h + 0.03, sin(a) * 0.12), 0.062, Round.paint("#6f9ff0"), 5, 3)
	# the scarecrow
	var crow := Vector3(hx - 0.62, 0.05, -hz + 0.85)
	Round.beam(k, crow, crow + Vector3(0, 1.65, 0), 0.045, wood, 6)
	Round.beam(k, crow + Vector3(-0.52, 1.15, 0), crow + Vector3(0.52, 1.15, 0), 0.04, wood, 6)
	Round.block(k, crow + Vector3(0, 0.98, 0), Vector3(0.44, 0.52, 0.24), 0.1, Round.paint("#c8452f"))
	for sx in [-0.38, 0.38]:
		Round.beam(k, crow + Vector3(sx * 0.5, 1.15, 0), crow + Vector3(sx * 1.2, 1.12, 0), 0.085, Round.paint("#c8452f"), 7)
		Things.ball(k, crow + Vector3(sx * 1.42, 1.12, 0), 0.08, straw, 6, 4)
	Things.ball(k, crow + Vector3(0, 1.42, 0), 0.18, Round.paint("#efd9a4"), 9, 6)
	Round.lathe(k, Things.turned(crow + Vector3(0, 1.5, 0)), [[0.34, 0.0], [0.34, 0.04], [0.17, 0.07], [0.12, 0.26], [0.0, 0.3]], straw.darkened(0.1), 10)
	# sheaves at the front, a barrel
	for i in level + 1:
		_sheaf(k, Vector3(0.1 + 0.5 * i, 0.07, hz - 0.36), 0.62, straw)
	Round.barrel(k, Things.turned(Vector3(-hx + 0.4, 0.08, hz - 0.36)), 0.22, 0.56, Round.paint("#a87245"), Round.paint("#5fa8c4"))
	var high := 1.85
	if level >= 2: # bundles dry in the wind
		var a := Vector3(-hx + 0.95, 0.05, hz - 0.34)
		for sx in [0.0, 1.15]:
			Round.beam(k, a + Vector3(sx, 0, 0), a + Vector3(sx, 1.15, 0), 0.05, wood, 6)
		Round.beam(k, a + Vector3(-0.12, 1.1, 0), a + Vector3(1.27, 1.1, 0), 0.045, wood, 6)
		for i in 4:
			Round.lathe(k, Things.turned(a + Vector3(0.17 + 0.27 * i, 0.48, 0)), [[0.0, 0.0], [0.12, 0.02], [0.05, 0.45], [0.08, 0.6], [0.0, 0.6]], [straw, straw, Round.paint("#c8452f"), straw, straw], 7)
	if level >= 3:
		var shed := Vector3(hx - 0.62, 0.05, 0.42)
		high = maxf(high, Things.hut(k, shed, Vector3(0.95, 0.95, 0.85), Round.paint("#d9b583"), Round.paint("#6f9a56"), Round.paint("#86b06a"), 4, 0.5))
		Things.door(k, shed + Vector3(0, 0.12, 0.43), Round.paint("#3f8a86"), 0.8, 0.42)
		for row in 2:
			Round.block(k, Vector3(-0.35, 0.13, -hz + 1.03 + 0.82 * row), Vector3(size.x - 1.4, 0.08, 0.15), 0.03, Round.paint("#6fc0dc"))
	return {"height": high, "work": Vector3(0.6, 0.5, hz - 0.35), "flag": Vector3(hx - 0.2, 0.8, hz - 0.2)}

## A sheaf of dried flax, tied in the middle.
static func _sheaf(k: MeshKit, at: Vector3, tall: float, color: Color) -> void:
	Round.lathe(k, Things.turned(at), [[0.19, 0.0], [0.09, tall * 0.5], [0.1, tall * 0.56], [0.2, tall * 0.95], [0.0, tall]], [color.darkened(0.1), Round.paint("#c8452f"), Round.paint("#c8452f"), color, color.lightened(0.1)], 8)
