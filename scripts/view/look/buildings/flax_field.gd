extends RefCounted
## FLAX FIELD: long beds of green flax with blue flowers, watched by a scarecrow; dried sheaves wait at the front.
##  L1 three beds, a rope fence and a water barrel.  L2 taller flax and a rack where bundles dry in the wind.
##  L3 a stone channel brings water between the beds and a small lean-to keeps the tools.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var straw := Color("#c79f4c")
	var stone: Color = Pal.color("concrete_light").darkened(0.16)
	var water: Color = Pal.color("water").darkened(0.05)
	var soil := dark.darkened(0.12)
	k.block(Vector3(0, 0.03, 0), Vector3(size.x - 0.1, 0.06, size.y - 0.1), dark.lightened(0.14))
	# Beds and flax.
	var tall := 0.5 + 0.1 * level
	var rows := [1.0, 0.1, -0.8] if level < 3 else [1.14, 0.0, -0.84]
	var guard := Vector3.ZERO
	for r in 3:
		var z: float = rows[r]
		var right := hx - (1.35 if r == 0 else 0.35)
		var left := -hx + (0.35 if level < 3 or r == 2 else 0.8)
		if r == 2 and level >= 3:
			right = hx - 2.05
		k.block(Vector3((left + right) * 0.5, 0.1, z), Vector3(right - left, 0.16, 0.56), soil)
		var step := 0.62
		var n := int((right - left - 0.1) / step)
		for i in n:
			var x := left + (right - left) * (i + 0.5) / n
			if r == 1 and i == n / 2 + 1:
				guard = Vector3(x, 0.1, z)
				continue # the scarecrow stands here, right of the drying rack
			_flax(k, Vector3(x, 0.17, z + 0.07 * ((i * 2 + r) % 3 - 1)), tall * (0.9 + 0.1 * ((i * 5 + r * 3) % 4) / 1.5), i + r)
	_scarecrow(k, guard, light, straw, 1.2 + 0.08 * level)
	# Rope fence: back and sides.
	var posts := [Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0)]
	var ex := hx - 0.1
	var ez := hz - 0.1
	for p in posts:
		k.block(Vector3(p.x * ex, 0.3, p.y * ez), Vector3(0.12, 0.6, 0.12), light)
	k.block(Vector3(0, 0.42, -ez), Vector3(ex * 2, 0.07, 0.05), wood)
	k.block(Vector3(-ex, 0.42, 0), Vector3(0.05, 0.07, ez * 2), wood)
	k.block(Vector3(ex, 0.42, -ez * 0.5), Vector3(0.05, 0.07, ez), wood)
	# Sheaves at the front right.
	for i in mini(1 + level, 3) if level < 3 else 2:
		_sheaf(k, Vector3(hx - 1.12 + 0.42 * i, 0.05, hz - 0.45 - 0.42 * (i % 2)), 0.9, straw, Pal.color("rust"))
	# Water barrel.
	var barrel := Vector3(-hx + 0.45, 0.05, -hz + 0.42 if level < 3 else 0.55)
	k.post(barrel, 0.27, 0.62, wood, 6)
	k.post(barrel + Vector3(0, 0.61, 0), 0.22, 0.03, water, 6)
	var high := 2.6
	if level >= 2:
		# The drying rack.
		var a := -hx + 1.0
		var b := a + (2.6 if level == 2 else 2.2)
		for x in [a, b]:
			k.block(Vector3(x, 0.79, -hz + 0.36), Vector3(0.08, 1.58, 0.08), light)
		k.block(Vector3((a + b) * 0.5, 1.55, -hz + 0.36), Vector3(b - a + 0.3, 0.1, 0.1), wood)
		for i in 4:
			var x := a + (b - a) * (i + 0.5) / 4.0
			k.cylinder(Transform3D(Basis(), Vector3(x, 1.22, -hz + 0.36)), 0.24, 0.08, 0.7, straw.lightened(0.05 * (i % 2)), 4)
	if level >= 3:
		# The channel between the first two beds.
		k.block(Vector3(0.3, 0.12, 0.56), Vector3(size.x - 0.8, 0.18, 0.46), stone)
		k.block(Vector3(0.3, 0.21, 0.56), Vector3(size.x - 0.9, 0.04, 0.27), water)
		k.block(barrel + Vector3(0.36, 0.3, 0), Vector3(0.3, 0.06, 0.12), dark)
		# Lean-to for the tools.
		var shed := Vector3(hx - 0.95, 0, -hz + 0.72)
		k.block(shed + Vector3(0, 0.8, -0.48), Vector3(1.5, 1.5, 0.08), wood)
		for sx in [-0.7, 0.7]:
			k.block(shed + Vector3(sx, 0.68, 0.02), Vector3(0.08, 1.26, 0.92), wood)
		k.box(Transform3D(Basis(Vector3.RIGHT, 0.38), shed + Vector3(0, 1.6, 0.05)), Vector3(1.7, 0.09, 1.3), Pal.color("storage_bluegrey"))
		for sx in [-0.42, 0.42]:
			k.box(Transform3D(Basis(Vector3.RIGHT, 0.38), shed + Vector3(sx, 1.66, 0.07)), Vector3(0.1, 0.06, 1.31), Pal.color("storage_bluegrey").darkened(0.25))
	return {"height": high, "work": Vector3(0.6, 0.5, hz - 0.35)}

## One clump: five slender stems fanning out along the bed, four of them in blue flower.
static func _flax(k: MeshKit, at: Vector3, h: float, n: int) -> void:
	var xf := Transform3D(Basis(), at)
	var green: Color = Pal.color("leaf")
	var blue := Color("#3166c6").lightened(0.1 * (n % 2))
	for i in 5:
		var side := -0.23 + 0.115 * i
		var deep := 0.09 * (1 - 2 * ((i + n) % 2))
		var foot := Vector3(side, 0, deep)
		var tip := Vector3(side * 1.35, h * (1.0 - 0.13 * ((i * 2 + n) % 3)), deep * 1.9)
		var tone := green.darkened(0.1 * ((i + n) % 3))
		for j in 3:
			var d0 := Vector3(cos(TAU * j / 3.0 + 0.5), 0, sin(TAU * j / 3.0 + 0.5))
			var d1 := Vector3(cos(TAU * (j + 1) / 3.0 + 0.5), 0, sin(TAU * (j + 1) / 3.0 + 0.5))
			k._tri(xf, foot + d1 * 0.115, foot + d0 * 0.115, tip, tone)
			if i != n % 5:
				k._tri(xf, tip + d1 * 0.125 - Vector3(0, 0.05, 0), tip + d0 * 0.125 - Vector3(0, 0.05, 0), tip + Vector3(0, 0.07, 0), blue)
	k.count += 1

## A sheaf of dried flax, tied in the middle.
static func _sheaf(k: MeshKit, at: Vector3, h: float, color: Color, band: Color) -> void:
	k.cylinder(Transform3D(Basis(), at + Vector3(0, h * 0.25, 0)), 0.22, 0.1, h * 0.5, color, 5)
	k.cylinder(Transform3D(Basis(), at + Vector3(0, h * 0.72, 0)), 0.1, 0.23, h * 0.45, color.lightened(0.08), 5)
	k.block(at + Vector3(0, h * 0.5, 0), Vector3(0.22, 0.08, 0.22), band)

## The mark of the field, `s` times man-high: a rust shirt on crossed poles, a sack head and a wide straw hat.
static func _scarecrow(k: MeshKit, at: Vector3, pole: Color, straw: Color, s: float) -> void:
	var rust: Color = Pal.color("rust")
	k.block(at + Vector3(0, 0.75, 0) * s, Vector3(0.09, 1.5, 0.09) * s, pole)
	k.block(at + Vector3(0, 1.1, 0) * s, Vector3(1.35, 0.08, 0.08) * s, pole)
	k.block(at + Vector3(0, 0.93, 0) * s, Vector3(0.44, 0.6, 0.24) * s, rust)
	for sx in [-1.0, 1.0]:
		k.block(at + Vector3(sx * 0.38, 1.1, 0) * s, Vector3(0.36, 0.2, 0.2) * s, rust.darkened(0.12))
	k.block(at + Vector3(0, 1.4, 0) * s, Vector3(0.3, 0.3, 0.28) * s, Color("#b89a62"))
	k.cylinder(Transform3D(Basis(), at + Vector3(0, 1.57, 0) * s), 0.42 * s, 0.38 * s, 0.05 * s, straw.darkened(0.1), 7)
	k.cylinder(Transform3D(Basis(), at + Vector3(0, 1.72, 0) * s), 0.2 * s, 0.09 * s, 0.27 * s, straw.darkened(0.18), 5)
