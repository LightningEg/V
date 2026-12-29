extends RefCounted
## VILLAGES: each neighbour has a look of its own, known from afar by its roofs, and a striped stall with its goods.
##  Timberhold  log cabins, moss green roofs, stacked logs, pines.     Lastport   the same with blue roofs, watch towers, a boat.
##  Greenrow    white cottages under straw, flower boxes, garden beds.
##  Ashforge    grey stone, dark roofs, chimneys and a glowing forge.  Stonewatch, Highfort   the same with towers.
## View only (the sim blocks 6 x 6 m). One mesh for a village and one for what glows, made once per village.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Baked = preload("res://scripts/view/baked.gd")
## The houses round the middle: place, yaw.
const SPOTS := [[Vector3(-1.75, 0, -1.55), 0.06], [Vector3(1.7, 0, -1.4), -0.08], [Vector3(-0.2, 0, 1.35), 0.0]]
## Roof, second roof colour, door, the two colours of the stall.
const LOOKS := {
	"timberhold": ["#5f8f55", "#74a566", "#c8452f", "#4f8a58", "#f5efdf"],
	"greenrow": ["#e0bd62", "#ecd084", "#4f9a63", "#f5efdf", "#78b25a"],
	"ashforge": ["#4a4f5c", "#5f6675", "#c8452f", "#f5efdf", "#c8542f"],
	"stonewatch": ["#4f7391", "#648aa8", "#f0bd45", "#f5efdf", "#4f7391"],
	"highfort": ["#7a3f58", "#925570", "#f0bd45", "#f0bd45", "#7a3f58"],
	"lastport": ["#2f7f96", "#469ab0", "#f0bd45", "#f5efdf", "#2f7f96"],
}

static func build(village: Node3D, id: String, c: Vector3, post: Vector3) -> void:
	if not LOOKS.has(id):
		id = "greenrow"
	var body := MeshInstance3D.new()
	body.name = "VillageMesh"
	body.mesh = Baked.mesh("village_" + id, draw.bind(id, post - c))
	body.material_override = MeshKit.material()
	load("res://scripts/view/building_model.gd").of_land(body)
	body.position = c
	village.add_child(body)

static func draw(id: String, post: Vector3) -> Mesh:
	var k := MeshKit.new()
	var look: Array = LOOKS[id].map(func(hex): return Round.paint(hex))
	match id:
		"timberhold", "lastport":
			_timber(k, look, id == "lastport")
		"greenrow":
			_green(k, look)
		_:
			_forge(k, look)
	match id:
		"stonewatch":
			_tower(k, Vector3(-3.3, 0, -3.3), look)
		"lastport":
			for x in [-3.3, 3.4]:
				_tower(k, Vector3(x, 0, -3.4), look)
		"highfort":
			for at in [Vector3(-3.4, 0, -3.4), Vector3(3.4, 0, -3.4), Vector3(-3.5, 0, 3.1)]:
				_tower(k, at, look)
	_stall(k, id, post + Vector3(0, 0, -0.9), look)
	return k.commit()

static func _place(k: MeshKit, spot: Array) -> void:
	k.frame = Transform3D(Basis(Vector3.UP, spot[1]), spot[0])

## A round watch tower with a pointed roof and a lit window.
static func _tower(k: MeshKit, at: Vector3, look: Array) -> void:
	var stone := Round.paint("#b3aa9b")
	Things.drum(k, at, 0.98, 0.92, 0.4, stone.darkened(0.15), 12)
	Things.drum(k, at + Vector3(0, 0.35, 0), 0.86, 0.7, 3.1, stone, 12)
	Things.drum(k, at + Vector3(0, 3.4, 0), 0.8, 0.96, 0.5, stone.lightened(0.08), 12)
	Round.lathe(k, Things.turned(at + Vector3(0, 3.86, 0)), [[0.0, 0.0], [1.14, 0.0], [1.16, 0.08], [0.62, 0.62], [0.12, 1.35], [0.0, 1.5]], [look[0], look[0], look[0], look[1], look[0], look[0]], 12)
	Things.ball(k, at + Vector3(0, 5.4, 0), 0.12, Round.paint("#f0bd45"), 7, 4)
	Things.window(k, at + Vector3(0, 2.4, 0.76), 0.42)
	Things.banner(k, at + Vector3(0.72, 0, 0.8), 2.3, look[0], 0.42)

static func _timber(k: MeshKit, look: Array, port: bool) -> void:
	var log := Round.paint("#b57f4c")
	var cut := Round.paint("#e8c48b")
	for spot in SPOTS:
		_place(k, spot)
		var top := Things.hut(k, Vector3(0, 0.05, 0), Vector3(2.3, 1.45, 1.8), log.darkened(0.12), look[0], look[1], 7, 0.95)
		for i in 5:
			for sz in [-0.92, 0.92]:
				Round.trunk(k, Vector3(-1.3, 0.22 + 0.29 * i, sz), Vector3(1.3, 0.22 + 0.29 * i, sz), 0.145, log.darkened(0.07 * (i % 2)), cut, 7)
		Things.door(k, Vector3(-0.45, 0.1, 1.04), look[2], 1.15, 0.62)
		Things.window(k, Vector3(0.55, 0.92, 1.05), 0.44)
		Things.chimney(k, Vector3(0.75, 1.5, -0.45), top - 1.0, 0.4)
	k.frame = Transform3D.IDENTITY
	for row in 3:
		for i in 4 - row:
			var at := Vector3(3.55, 0.17 + 0.27 * row, -0.6 + 0.32 * i + 0.16 * row)
			Round.trunk(k, at - Vector3(0.8, 0, 0), at + Vector3(0.8, 0, 0), 0.16, Round.paint("#84644c"), cut, 8)
	if port: # a boat waits for the river
		var hull := Things.turned(Vector3(-3.7, 0.3, 0.6), 0.2)
		Round.lathe(k, hull * Transform3D(Basis.from_scale(Vector3(0.62, 0.55, 1.5)), Vector3.ZERO), [[0.0, -0.45], [0.55, -0.4], [0.95, 0.1], [1.0, 0.45], [0.86, 0.45], [0.7, 0.0], [0.0, -0.2]], [look[0], look[0], look[0], cut, cut, log, log], 12)
		for z in [-0.4, 0.4]:
			Round.box(k, hull * Things.turned(Vector3(0, 0.16, z)), Vector3(1.0, 0.07, 0.24), 0.03, cut)
	for t in [Vector3(-3.7, 0, -2.3), Vector3(-2.2, 0, -3.7), Vector3(2.6, 0, -3.8)]:
		if not port or t.x < 0.0 and t.z < -3.0:
			_pine(k, t, 1.0 + 0.12 * absf(t.x - t.z))

static func _pine(k: MeshKit, at: Vector3, s: float) -> void:
	var green := Round.paint("#4f8f58")
	Round.beam(k, at, at + Vector3(0, 0.7, 0) * s, 0.13 * s, Round.paint("#84644c"), 7)
	for row in [[0.45, 0.85, 1.0, 0.0], [1.0, 0.66, 0.95, 0.06], [1.5, 0.45, 0.95, 0.12]]:
		Round.lathe(k, Things.turned(at + Vector3(0, row[0] * s, 0), row[0]), [[0.0, 0.0], [row[1] * s, 0.0], [row[1] * s * 0.96, 0.14 * s], [row[1] * s * 0.4, row[2] * s * 0.7], [0.0, row[2] * s]], green.lightened(row[3]), 9)

static func _green(k: MeshKit, look: Array) -> void:
	var white := Round.paint("#f8f1de")
	var flowers := [Round.paint("#e8654a"), Round.paint("#f0bd45"), Round.paint("#b87fd0"), Round.paint("#f5efdf")]
	for spot in SPOTS:
		_place(k, spot)
		var top := Things.hut(k, Vector3(0, 0.05, 0), Vector3(2.3, 1.4, 1.8), white, look[0], look[1], 5, 1.15)
		Things.door(k, Vector3(-0.45, 0.2, 0.92), look[2], 1.1, 0.6)
		Things.window(k, Vector3(0.55, 0.95, 0.92), 0.48, true)
		Things.chimney(k, Vector3(-0.7, 1.5, -0.4), top - 1.05, 0.36)
	k.frame = Transform3D.IDENTITY
	for side in [-1.0, 1.0]:
		var bed := Vector3(side * 3.75, 0.0, -0.3)
		Round.block(k, bed + Vector3(0, 0.1, 0), Vector3(1.5, 0.24, 2.7), 0.12, Round.paint("#7d5a3e"))
		for r in 3:
			for j in 5:
				var at := bed + Vector3(-0.45 + 0.45 * r, 0.3, -1.05 + 0.52 * j)
				if (r + int(side > 0.0)) % 2 == 0:
					Things.ball(k, at, 0.19, Round.paint("#78b25a").lightened(0.05 * (j % 3)), 7, 4)
				else:
					Things.ball(k, at + Vector3(0, 0.06, 0), 0.13, flowers[(j + r) % 4], 6, 4)
	for i in 12: # the fence behind
		var x := -3.6 + 0.65 * i
		Round.slab(k, Things.turned(Vector3(x, 0.36, -3.4)), PackedVector2Array([Vector2(-0.1, -0.36), Vector2(0.1, -0.36), Vector2(0.1, 0.22), Vector2(0.0, 0.36), Vector2(-0.1, 0.22)]), 0.07, 0.0, white)
	for y in [0.24, 0.5]:
		Round.bar(k, Vector3(-3.75, y, -3.46), Vector3(3.7, y, -3.46), 0.07, white.darkened(0.08))

static func _forge(k: MeshKit, look: Array) -> void:
	var stone := Round.paint("#94979c")
	var iron := Round.paint("#4a5058")
	for spot in SPOTS:
		_place(k, spot)
		var top := Things.hut(k, Vector3(0, 0.05, 0), Vector3(2.3, 1.5, 1.8), stone, look[0], look[1], 7, 0.9)
		for row in [[-0.95, 0.4], [-0.1, 0.72], [0.95, 0.35], [-0.95, 1.2]]:
			Round.block(k, Vector3(row[0], row[1], 0.9), Vector3(0.36, 0.2, 0.07), 0.03, stone.lightened(0.12))
		Things.door(k, Vector3(-0.45, 0.2, 0.92), look[2], 1.15, 0.62)
		Things.window(k, Vector3(0.55, 1.0, 0.92), 0.48)
		Things.chimney(k, Vector3(0.7, 1.4, -0.45), top - 0.5, 0.5)
	# The forge: hearth, hood, anvil, coal.
	k.frame = Transform3D(Basis(), Vector3(3.65, 0, 0.3))
	Round.block(k, Vector3(0, 0.45, 0), Vector3(1.35, 0.9, 1.15), 0.12, Round.paint("#b0604a"))
	Round.pile(k, Vector3(0, 0.88, 0.1), Vector2(0.5, 0.38), 0.2, Things.lamp("#ff8a35", 1.0), Things.lamp("#ffdc6a", 1.0), 1.0, 0.25, 10, 3)
	for sx in [-0.55, 0.55]:
		Round.beam(k, Vector3(sx, 0.85, -0.35), Vector3(sx, 1.6, -0.35), 0.07, iron, 6)
	Round.lathe(k, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 1.5, -0.15)), [[0.78, 0.0], [0.82, 0.08], [0.3, 0.7], [0.26, 1.9], [0.34, 1.95], [0.3, 2.1], [0.0, 2.05]], [iron, iron, iron, iron, look[2], look[2], iron], 10)
	Round.trunk(k, Vector3(0, 0, 1.25), Vector3(0, 0.45, 1.25), 0.24, Round.paint("#84644c"), Round.paint("#e8c48b"), 9)
	Round.block(k, Vector3(0, 0.56, 1.25), Vector3(0.7, 0.2, 0.28), 0.06, Round.paint("#b4bec4"))
	Round.pile(k, Vector3(-1.0, 0.0, 1.35), Vector2(0.5, 0.4), 0.4, iron.darkened(0.2), iron, 2.0, 0.3, 10, 3)
	k.frame = Transform3D.IDENTITY

## The stall with its striped roof and its goods.
static func _stall(k: MeshKit, id: String, at: Vector3, look: Array) -> void:
	var wood := Round.paint("#b57f4c")
	var light := Round.paint("#d9a868")
	Things.shed(k, at + Vector3(0, 0, 0.05), Vector3(2.0, 1.6, 1.1), look[3], look[4], 7, 0.5)
	Round.block(k, at + Vector3(0, 0.42, 0.1), Vector3(1.6, 0.8, 0.62), 0.08, wood)
	Round.block(k, at + Vector3(0, 0.86, 0.14), Vector3(1.85, 0.1, 0.82), 0.04, light)
	match id:
		"timberhold", "lastport":
			for i in 3:
				Round.trunk(k, at + Vector3(-0.7 + 0.2 * (i % 2) + 0.1 * (i / 2), 1.0 + 0.16 * (i / 2), -0.1), at + Vector3(-0.7 + 0.2 * (i % 2) + 0.1 * (i / 2), 1.0 + 0.16 * (i / 2), 0.45), 0.09, Round.paint("#84644c"), light, 7)
			Things.boards(k, at + Vector3(0.4, 0.92, 0.15), 0.7, 2, 2, Round.paint("#e8c48b"))
		"greenrow":
			for i in 4:
				var b := at + Vector3(-0.66 + 0.44 * i, 0.91, 0.18)
				Round.lathe(k, Things.turned(b), [[0.0, 0.0], [0.13, 0.0], [0.18, 0.13], [0.0, 0.1]], wood.lightened(0.15), 8)
				for j in 3:
					Things.ball(k, b + Vector3(cos(j * 2.1) * 0.08, 0.16, sin(j * 2.1) * 0.08), 0.08, [Round.paint("#e8453a"), Round.paint("#f0bd45"), Round.paint("#78b25a"), Round.paint("#f08a3c")][i], 6, 4)
		_:
			for i in 4:
				Round.block(k, at + Vector3(-0.6 + 0.2 * i, 0.96, 0.2), Vector3(0.15, 0.1, 0.44), 0.03, Round.paint("#b4bec4").darkened(0.08 * (i % 2)))
			Round.gear(k, Things.turned(at + Vector3(0.5, 1.12, 0.2), 0.0, -0.4), 0.2, 0.09, 8, Round.paint("#f0bd45"))
