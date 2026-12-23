extends RefCounted
## FARM: round beds of cabbages, corn and pumpkins round a little red barn.
##  L1 the barn and four beds.  L2 a scarecrow and taller corn.  L3 a windmill and a bread oven.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var soil := Round.paint("#7a5638")
	var leaf := Round.paint("#8dbb55")
	var red := Round.paint("#b8452f")
	var cream := Round.paint(Things.WALL)
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.7, Round.paint(Things.EARTH))
	var top := Things.hut(k, Vector3(-hx + 1.25, 0.05, -hz + 1.15), Vector3(1.9, 1.45, 1.6), red, Round.paint("#6b5a52"), Round.paint("#7a675d"), 5, 0.95)
	Things.door(k, Vector3(-hx + 1.25, 0.2, -hz + 1.96), cream, 1.15, 0.72)
	# --- beds: rows across the field, each with its own crop ---
	for r in 4:
		var z := -hz + 0.75 + 0.62 * r if r < 2 else 0.55 + 0.85 * (r - 2)
		var from := 0.0 if r < 2 else -hx + 0.55
		var to := hx - 0.5
		Round.pile(k, Vector3((from + to) * 0.5, 0.06, z), Vector2((to - from) * 0.5 + 0.1, 0.34), 0.2, soil, soil.lightened(0.1), float(r), 0.05, 14, 3)
		var many := roundi((to - from) / 0.46)
		for i in many:
			var at := Vector3(from + 0.25 + (to - from - 0.5) * i / maxf(many - 1, 1), 0.24, z)
			match r:
				0, 1: # corn
					var h := (0.75 + 0.15 * level) * (0.92 + 0.08 * ((i * 3 + r) % 3))
					Round.beam(k, at, at + Vector3(0.02, h, 0), 0.035, leaf.darkened(0.1), 5)
					Round.beam(k, at + Vector3(0.06, h * 0.55, 0.03), at + Vector3(0.1, h * 0.86, 0.05), 0.065, Round.paint("#f2c14e"), 6)
					for s in [-1.0, 1.0]:
						Round.beam(k, at + Vector3(0, h * 0.35, 0), at + Vector3(0.17 * s, h * 0.7, 0.05 * s), 0.035, leaf, 5)
				2: # cabbages
					Things.ball(k, at, 0.17, leaf if i % 2 == 0 else Round.paint("#a5c96a"), 8, 5)
				_: # pumpkins
					Round.lathe(k, Things.turned(at - Vector3(0, 0.1, 0), i), [[0.0, 0.0], [0.13, 0.02], [0.19, 0.12], [0.13, 0.23], [0.0, 0.2]], Round.paint("#e08a2c"), 9)
					Round.beam(k, at + Vector3(0, 0.1, 0), at + Vector3(0.03, 0.2, 0), 0.025, leaf.darkened(0.3), 5)
	if level >= 2: # a scarecrow
		var at := Vector3(0.2, 0.1, 0.98)
		Round.beam(k, at, at + Vector3(0, 1.25, 0), 0.05, Round.paint(Things.BEAM), 6)
		Round.beam(k, at + Vector3(-0.42, 0.85, 0), at + Vector3(0.42, 0.85, 0), 0.05, Round.paint(Things.BEAM), 6)
		Round.block(k, at + Vector3(0, 0.75, 0), Vector3(0.44, 0.5, 0.2), 0.08, Round.paint("#3f7fa8"))
		Things.ball(k, at + Vector3(0, 1.2, 0), 0.17, Round.paint("#ecca8c"), 9, 6)
		Round.lathe(k, Things.turned(at + Vector3(0, 1.28, 0), 0.0, 0.1), [[0.32, 0.0], [0.17, 0.04], [0.13, 0.22], [0.0, 0.24]], Round.paint("#e0b45a"), 10)
	var out := {"height": top, "work": Vector3(0, 0.6, hz - 0.8), "flag": Vector3(-hx + 0.45, 1.5, -hz + 1.7)}
	if level >= 3: # a wind wheel on the barn, an oven beside it
		var wheel := MeshKit.new()
		wheel.grounded = false
		for i in 4:
			var turn := Things.turned(Vector3.ZERO, 0.0, 0.0, PI * 0.5 * i)
			Round.box(wheel, turn * Things.turned(Vector3(0.1, 0.55, 0)), Vector3(0.28, 0.85, 0.05), 0.02, cream.darkened(0.05 * (i % 2)))
			Round.box(wheel, turn * Things.turned(Vector3(0, 0.45, 0.02)), Vector3(0.07, 0.95, 0.07), 0.02, Round.paint(Things.BEAM))
		Things.ball(wheel, Vector3(0, 0, 0.05), 0.12, red, 8, 5)
		out["spin"] = {"kit": wheel, "at": Vector3(-hx + 1.25, 2.1, -hz + 2.18), "axis": Vector3.BACK, "speed": 1.3}
		Round.lathe(k, Things.turned(Vector3(hx - 0.7, 0.06, hz - 0.7)), [[0.42, 0.0], [0.44, 0.3], [0.3, 0.6], [0.0, 0.7]], Round.paint("#c98a63"), 11)
		Round.block(k, Vector3(hx - 0.7, 0.28, hz - 0.32), Vector3(0.32, 0.28, 0.12), 0.06, Things.lamp("#ff9a3c", 0.9))
	return out
