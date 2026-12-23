extends RefCounted
## VILLAGE STYLES (master §8.1.4, A11–A14; owner request 2026-12-20). Each neighbour village gets its own look
## instead of three plain boxes, so it is recognisable from the map and the follow camera:
##  Timberhold  log cabins with stone chimneys, stacked timber, a sawhorse and pines; green canvas stall.
##  Greenrow    whitewashed cottages with thick thatch and green shutters, garden beds and a picket fence;
##              cream and green striped stall with baskets.
##  Ashforge    dark stone houses with slate roofs and tall chimneys with embers, a forge with a glowing
##              hearth and an anvil; rust and cream stall with metal bars.
## View only (the sim blocks the 6 x 6 m footprint; dressing may spill a little past it, without collision).
## Each village is one merged mesh plus one glow mesh (MeshKit). Houses face south, toward the stall and the camera.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
## House spots relative to the village centre (x, z) and their yaw.
const SPOTS := [[Vector3(-1.6, 0, -1.4), 0.0], [Vector3(1.55, 0, -1.25), 0.0], [Vector3(-0.1, 0, 1.25), 0.0]]

static func build(village: Node3D, id: String, c: Vector3, post: Vector3) -> void:
	var k := MeshKit.new()
	var g := MeshKit.new()
	match id:
		"timberhold":
			_timberhold(k, g, c)
		"greenrow":
			_greenrow(k, g, c)
		"ashforge":
			_ashforge(k, g, c)
		"stonewatch":
			_ashforge(k, g, c)
			_towers(k, g, c, Color("#8d8a80"), 1)
		"highfort":
			_ashforge(k, g, c)
			_towers(k, g, c, Color("#76767a"), 4)
		"lastport":
			_timberhold(k, g, c)
			_towers(k, g, c, Color("#a06a3c"), 2)
		_:
			_greenrow(k, g, c)
	_stall(k, id, post)
	var body := k.instance("VillageMesh")
	body.set_meta("parts", k.count)
	village.add_child(body)
	if g.count > 0:
		village.add_child(g.instance("VillageGlow", true))

## The towns in the rim keep watch: round towers at the corners with a light on top and a banner.
static func _towers(k, g, c: Vector3, color: Color, many: int) -> void:
	for i in many:
		var at: Vector3 = c + [Vector3(-3.4, 0, -3.4), Vector3(3.4, 0, -3.4), Vector3(-3.4, 0, 3.2), Vector3(3.4, 0, 3.2)][i]
		k.cylinder(Transform3D(Basis(), at + Vector3(0, 1.7, 0)), 0.85, 0.7, 3.4, color, 9)
		k.cylinder(Transform3D(Basis(), at + Vector3(0, 3.55, 0)), 0.95, 0.95, 0.4, color.darkened(0.2), 9)
		k.cylinder(Transform3D(Basis(), at + Vector3(0, 4.4, 0)), 1.05, 0.05, 0.9, Color("#7c3b33"), 9)
		g.block(at + Vector3(0, 3.0, 0.76), Vector3(0.24, 0.34, 0.05), Color("#ffc870"))
		k.block(at + Vector3(0.62, 2.1, 0.62), Vector3(0.5, 1.1, 0.05), Color("#c9a24a"), 0.7)

# --- Timberhold: logs and timber ---------------------------------------------------------------------------

static func _timberhold(k, g, c: Vector3) -> void:
	var log := Color("#8a6844")
	var log_dark := Color("#6e5134")
	var roof := Color("#5b4a3a")
	var stone := Color("#8d8a80")
	for spot in SPOTS:
		var p: Vector3 = c + spot[0]
		# Walls of stacked logs, alternating shades, with log ends poking out at the corners.
		for i in range(5):
			var y := 0.17 + 0.3 * i
			var col := log if i % 2 == 0 else log_dark
			k.log_x(p + Vector3(0, y, 0.9), 0.15, 2.5, col)
			k.log_x(p + Vector3(0, y, -0.9), 0.15, 2.5, col)
			k.log_x(p + Vector3(-1.05, y + 0.15, 0), 0.15, 2.1, col.darkened(0.05), PI * 0.5)
			k.log_x(p + Vector3(1.05, y + 0.15, 0), 0.15, 2.1, col.darkened(0.05), PI * 0.5)
		k.gable(Transform3D(Basis(), p + Vector3(0, 2.0, 0)), Vector3(2.8, 0.95, 2.4), roof)
		k.block(p + Vector3(0, 0.62, 1.06), Vector3(0.6, 1.05, 0.06), Color("#3e3024"))   # door
		k.block(p + Vector3(0.75, 0.95, 1.06), Vector3(0.42, 0.36, 0.05), Color("#2c3436"))   # window
		k.block(p + Vector3(-0.9, 2.1, -0.4), Vector3(0.42, 1.6, 0.42), stone)          # chimney
		k.block(p + Vector3(-0.9, 2.92, -0.4), Vector3(0.5, 0.08, 0.5), stone.darkened(0.2))
	# Timber stacks and a sawhorse east of the village, pines to the north.
	for row in range(3):
		for i in range(4 - row):
			k.log_x(c + Vector3(3.6 + 0.22 * row, 0.16 + 0.27 * row, -0.6 + 0.3 * i + 0.15 * row), 0.14, 1.6, log if (i + row) % 2 == 0 else log_dark, PI * 0.5)
	k.block(c + Vector3(3.5, 0.45, 1.3), Vector3(1.2, 0.08, 0.18), log_dark)
	for dx in [-0.45, 0.45]:
		k.block(c + Vector3(3.5 + dx, 0.22, 1.3), Vector3(0.07, 0.45, 0.45), log_dark, 0.0)
	k.log_x(c + Vector3(3.5, 0.62, 1.3), 0.12, 1.4, log)
	for t in [Vector3(-3.6, 0, -2.6), Vector3(-2.4, 0, -3.5), Vector3(3.2, 0, -3.2), Vector3(-3.9, 0, 0.8)]:
		_pine(k, c + t, 1.0 + 0.15 * absf(t.x - t.z) / 4.0)

static func _pine(k, base: Vector3, s: float) -> void:
	k.post(base, 0.12 * s, 0.7 * s, Color("#6b4f34"), 5)
	k.cylinder(Transform3D(Basis(), base + Vector3(0, 1.1 * s, 0)), 0.85 * s, 0.0, 1.3 * s, Color("#3f5f45"), 7)
	k.cylinder(Transform3D(Basis(), base + Vector3(0, 1.85 * s, 0)), 0.62 * s, 0.0, 1.1 * s, Color("#4c6e4e"), 7)

# --- Greenrow: whitewash, thatch and gardens ---------------------------------------------------------------

static func _greenrow(k, g, c: Vector3) -> void:
	var white := Color("#e6e0cf")
	var thatch := Color("#c4a25c")
	var shutter := Color("#5e8a5a")
	var beam := Color("#7a5d40")
	for spot in SPOTS:
		var p: Vector3 = c + spot[0]
		k.block(p + Vector3(0, 0.78, 0), Vector3(2.3, 1.56, 1.9), white)
		k.block(p + Vector3(0, 0.06, 0), Vector3(2.4, 0.12, 2.0), Color("#9a9384"))   # plinth
		for x in [-1.12, 1.12]:
			k.block(p + Vector3(x, 0.78, 0.96), Vector3(0.1, 1.56, 0.05), beam)
		# Thick thatch with a low overhang and a ridge cap.
		k.gable(Transform3D(Basis(), p + Vector3(0, 2.05, 0)), Vector3(2.9, 1.05, 2.6), thatch)
		k.block(p + Vector3(0, 2.56, 0), Vector3(2.95, 0.1, 0.22), thatch.darkened(0.25))
		k.block(p + Vector3(-0.35, 0.58, 0.97), Vector3(0.55, 1.0, 0.05), Color("#6d5038"))   # door
		k.block(p + Vector3(0.55, 1.0, 0.97), Vector3(0.42, 0.38, 0.05), Color("#3a4a4c"))     # window
		for dx in [-0.31, 0.31]:
			k.block(p + Vector3(0.55 + dx, 1.0, 0.98), Vector3(0.16, 0.42, 0.04), shutter)
		k.block(p + Vector3(0.55, 0.72, 1.06), Vector3(0.6, 0.14, 0.16), Color("#7a5d40"))     # flower box
		for i in range(4):
			g.block(p + Vector3(0.36 + 0.13 * i, 0.83, 1.08), Vector3(0.09, 0.08, 0.09), [Color("#e48f74"), Color("#e9c96a"), Color("#efe6cf"), Color("#b9a3c9")][i])
	# Garden beds with rows of crops, west and east; a picket fence along the north.
	for side in [-1.0, 1.0]:
		var bed := c + Vector3(side * 3.7, 0, -0.2)
		k.block(bed + Vector3(0, 0.07, 0), Vector3(1.6, 0.14, 2.6), Color("#6b5238"))
		for r in range(4):
			for j in range(5):
				var crop := bed + Vector3(-0.55 + 0.37 * r, 0.24, -1.0 + 0.5 * j)
				k.cylinder(Transform3D(Basis(), crop), 0.14, 0.04, 0.26, Color("#7fa05a") if r % 2 == 0 else Color("#a5b35f"), 5)
	for i in range(14):
		var x := -3.4 + 0.52 * i
		k.block(c + Vector3(x, 0.32, -3.3), Vector3(0.09, 0.64, 0.05), Color("#ddd6c2"))
	k.block(c + Vector3(0, 0.45, -3.31), Vector3(7.0, 0.06, 0.04), Color("#cfc7b1"))
	k.block(c + Vector3(0, 0.22, -3.31), Vector3(7.0, 0.06, 0.04), Color("#cfc7b1"))

# --- Ashforge: dark stone, chimneys and embers --------------------------------------------------------------

static func _ashforge(k, g, c: Vector3) -> void:
	var stone := Color("#5a5a5e")
	var stone_lt := Color("#76767a")
	var slate := Color("#3b3f47")
	for spot in SPOTS:
		var p: Vector3 = c + spot[0]
		k.block(p + Vector3(0, 0.85, 0), Vector3(2.2, 1.7, 1.9), stone)
		for i in range(3):
			k.block(p + Vector3(0, 0.3 + 0.55 * i, 0.955), Vector3(2.2, 0.05, 0.02), stone_lt)
		k.block(p + Vector3(-1.1, 0.85, 0.95), Vector3(0.14, 1.7, 0.14), stone_lt)
		k.block(p + Vector3(1.1, 0.85, 0.95), Vector3(0.14, 1.7, 0.14), stone_lt)
		k.gable(Transform3D(Basis(), p + Vector3(0, 2.05, 0)), Vector3(2.5, 0.7, 2.2), slate)
		k.block(p + Vector3(0.3, 0.6, 0.96), Vector3(0.6, 1.05, 0.05), Color("#2b2622"))    # door
		g.block(p + Vector3(-0.55, 1.05, 0.97), Vector3(0.38, 0.34, 0.04), Color("#e8a45a"))   # warm window
		# A tall chimney with glowing embers at the top.
		k.block(p + Vector3(0.75, 2.4, -0.45), Vector3(0.46, 2.2, 0.46), stone_lt.darkened(0.1))
		k.block(p + Vector3(0.75, 3.52, -0.45), Vector3(0.56, 0.1, 0.56), stone.darkened(0.2))
		g.block(p + Vector3(0.75, 3.6, -0.45), Vector3(0.3, 0.08, 0.3), Color("#ff8a3c"))
	# The forge: an open hearth with a glowing bed, a hood, an anvil and a coal heap.
	var f := c + Vector3(3.6, 0, 0.4)
	k.block(f + Vector3(0, 0.45, 0), Vector3(1.4, 0.9, 1.2), stone_lt)
	k.block(f + Vector3(0, 1.8, -0.2), Vector3(1.2, 0.5, 0.8), stone)
	k.block(f + Vector3(0, 2.6, -0.3), Vector3(0.45, 1.3, 0.45), stone)
	for x in [-0.55, 0.55]:
		k.block(f + Vector3(x, 1.25, -0.2), Vector3(0.12, 0.7, 0.12), stone.darkened(0.2))
	g.block(f + Vector3(0, 0.93, 0.05), Vector3(1.0, 0.06, 0.8), Color("#ff7a30"))
	g.block(f + Vector3(0, 3.28, -0.3), Vector3(0.3, 0.06, 0.3), Color("#ff9a48"))
	k.block(f + Vector3(0, 0.3, 1.3), Vector3(0.35, 0.6, 0.3), Color("#3a3634"))
	k.block(f + Vector3(0, 0.66, 1.3), Vector3(0.75, 0.14, 0.3), Color("#5d6166"))
	for i in range(5):
		k.cylinder(Transform3D(Basis(), f + Vector3(-0.9 + 0.18 * (i % 3), 0.12 + 0.1 * (i / 3), 1.5 + 0.12 * (i % 2))), 0.22, 0.05, 0.3, Color("#2a2a2c"), 5)
	for t in [Vector3(-3.6, 0, -2.4), Vector3(-3.3, 0, 1.6)]:
		k.post(c + t, 0.09, 1.5, Color("#3e3732"), 4)        # dead tree
		k.block(c + t + Vector3(0.25, 1.15, 0), Vector3(0.6, 0.06, 0.06), Color("#3e3732"), 0.5)

# --- The stall, styled per village, with its goods on display ------------------------------------------------

static func _stall(k, id: String, post: Vector3) -> void:
	var stripes := {"timberhold": [Color("#4f6b4a"), Color("#3f5a3c")], "greenrow": [Color("#efe6cf"), Color("#6f9a5e")], "ashforge": [Color("#efe6cf"), Color("#a0522d")], "stonewatch": [Color("#cfc8b4"), Color("#5f6f80")], "highfort": [Color("#d6b04a"), Color("#7c3b33")], "lastport": [Color("#e6dfc4"), Color("#2f5f74")]}
	var cols: Array = stripes.get(id, stripes["greenrow"])
	var base := post + Vector3(0, 0, -0.9)
	k.block(base + Vector3(0, 0.45, 0), Vector3(1.8, 0.9, 0.8), Color("#6b5038"))
	k.block(base + Vector3(0, 0.92, 0.05), Vector3(1.95, 0.06, 0.95), Color("#8a6a48"))
	for x in [-0.92, 0.92]:
		k.post(base + Vector3(x, 0.9, 0.42), 0.05, 0.85, Color("#5a4129"))
	for i in range(6):
		k.block(base + Vector3(-0.83 + 0.333 * i, 1.78, 0.1), Vector3(0.333, 0.08, 1.15), cols[i % 2], 0.0)
	k.block(base + Vector3(0, 1.72, 0.7), Vector3(2.0, 0.14, 0.04), cols[1])
	match id:
		"timberhold":
			for i in range(3):
				k.log_x(base + Vector3(-0.4, 1.05 + 0.13 * (i / 2), 0.1 + 0.24 * (i % 2)), 0.07, 0.8, Color("#8a6844"), PI * 0.5)
			for i in range(3):
				k.block(base + Vector3(0.5, 1.0 + 0.06 * i, 0.15), Vector3(0.7, 0.05, 0.22), Color("#c79f6a"))
		"greenrow":
			for i in range(3):
				var b := base + Vector3(-0.6 + 0.6 * i, 1.03, 0.15)
				k.cylinder(Transform3D(Basis(), b), 0.18, 0.22, 0.18, Color("#9c7a4c"), 7)
				k.block(b + Vector3(0, 0.12, 0), Vector3(0.26, 0.08, 0.26), [Color("#c0503a"), Color("#e9c96a"), Color("#7fa05a")][i])
		"ashforge":
			for i in range(4):
				k.block(base + Vector3(-0.5 + 0.18 * i, 1.0, 0.15), Vector3(0.14, 0.08, 0.45), Color("#9aa3a8"))
			k.block(base + Vector3(0.5, 1.05, 0.15), Vector3(0.4, 0.16, 0.3), Color("#5d6166"))
