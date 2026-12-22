extends RefCounted
## CAMP: the gatherers' camp. A steep A-shaped shelter with crossed poles above its ridge; in front a drying rack,
## baskets of finds, firewood and a chopping block.
##  L1 a canvas tent and a camp fire with a kettle.  L2 an A-frame hut with a blue-grey board roof and a plank front.
##  L3 a log cabin with a steep roof, a stone chimney, a round window and a lantern.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var blue: Color = Pal.color("storage_bluegrey")
	var canvas: Color = Pal.color("cream").darkened(0.16)
	var stone: Color = Pal.color("concrete_light").darkened(0.14)
	var ink: Color = Pal.color("ink")
	var out := {"work": Vector3(0.1, 0.6, hz - 0.45)}
	# The shelter fills the back of the plot, its ridge running front to back.
	var back := -hz + 0.18
	var front: float = [0.1, 0.12, 0.05][level - 1]
	var mid := (back + front) * 0.5
	var long := front - back
	var ridge: float = [1.8, 2.25, 2.75][level - 1]
	var foot := Vector2(hx - 0.02, [0.04, 0.12, 0.86][level - 1])
	if level == 1:
		k.block(Vector3(0, 0.03, mid), Vector3(size.x - 0.1, 0.06, long - 0.06), dark)
		for i in 4:
			var c := canvas if i % 2 == 0 else blue.lightened(0.12)
			for sx in [-1.0, 1.0]:
				_slab(k, Vector2(sx * foot.x, foot.y), Vector2(0, ridge), back + long * (i + 0.5) / 4.0, long / 4.0, 0.05, c)
		_wall(k, back + 0.1, foot, ridge - 0.05, canvas.darkened(0.15))
		# Bedroll inside, flaps tied open.
		k.log_x(Vector3(0.3, 0.2, front - 0.45), 0.14, 0.62, Pal.color("rust"), PI * 0.5)
		for sx in [-1.0, 1.0]:
			_beam(k, Vector3(sx * (foot.x - 0.13), 0.06, front - 0.02), Vector3(sx * 0.1, ridge - 0.22, front - 0.02), 0.1, canvas.darkened(0.08))
	else:
		k.block(Vector3(0, 0.07, mid), Vector3(size.x - 0.14, 0.14, long + 0.06), stone if level == 3 else dark)
		var inset := 0.14
		for i in 4:
			var c := blue.darkened(0.11 * (i % 2))
			for sx in [-1.0, 1.0]:
				_slab(k, Vector2(sx * foot.x, foot.y), Vector2(0, ridge), back + long * (i + 0.5) / 4.0, long / 4.0, 0.08, c)
		k.block(Vector3(0, ridge + 0.04, mid), Vector3(0.14, 0.09, long + 0.04), blue.darkened(0.35))
		var walls := wood.lightened(0.05)
		if level == 3:
			# Low log walls under the eaves.
			for sx in [-1.0, 1.0]:
				for i in 3:
					k.log_x(Vector3(sx * (foot.x - 0.16), 0.27 + 0.25 * i, mid), 0.14, long - 0.1, light.darkened(0.1 + 0.08 * i), PI * 0.5)
			for z in [back + inset, front - inset]:
				k.block(Vector3(0, 0.51, z), Vector3((foot.x - 0.12) * 2.0, 0.78, 0.12), walls)
		_wall(k, back + inset, Vector2(foot.x - 0.1, maxf(foot.y, 0.14)), ridge - 0.14, walls)
		_wall(k, front - inset, Vector2(foot.x - 0.1, maxf(foot.y, 0.14)), ridge - 0.14, walls)
		# Door and window.
		var face := front - inset + 0.06
		k.block(Vector3(-0.02, 0.62, face + 0.02), Vector3(0.62, 1.0, 0.06), canvas.darkened(0.05))
		k.block(Vector3(-0.02, 0.6, face + 0.045), Vector3(0.48, 0.92, 0.06), dark if level == 2 else blue.darkened(0.25))
		k.block(Vector3(0.14, 0.6, face + 0.085), Vector3(0.06, 0.08, 0.04), Pal.color("lamp_yellow"))
		var wy := 1.42 if level == 2 else 1.6
		var ring := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.02, wy, face + 0.02))
		k.cylinder(ring, 0.24, 0.24, 0.08, canvas.darkened(0.05), 8)
		panes.cylinder(Transform3D(ring.basis, ring.origin + Vector3(0, 0, 0.04)), 0.17, 0.17, 0.04, Color.WHITE, 8)
	# Crossed poles at both ends: the mark of the camp.
	var over: float = [0.42, 0.42, 0.4][level - 1]
	for z in [back + 0.02, front + 0.04]:
		for sx in [-1.0, 1.0]:
			var a := Vector3(sx * (foot.x - 0.04), foot.y + 0.08, z + sx * 0.03)
			var b := Vector3(0, ridge + 0.08, z + sx * 0.03)
			_beam(k, a, b + (b - a).normalized() * over, 0.085, light)
	out["height"] = ridge + 0.48
	if level == 3:
		var pipe := Vector3(-hx + 0.26, 0, back + 0.62)
		var top := 3.15
		k.block(pipe + Vector3(0, 0.55, 0), Vector3(0.5, 1.1, 0.62), stone.darkened(0.06))
		k.block(pipe + Vector3(0.02, top * 0.5, 0), Vector3(0.4, top, 0.42), stone)
		k.block(pipe + Vector3(0.02, top, 0), Vector3(0.5, 0.12, 0.52), stone.darkened(0.3))
		out["smoke"] = pipe + Vector3(0, top + 0.2, 0)
		out["height"] = top + 0.06
		k.block(Vector3(0.44, 1.02, front + 0.02), Vector3(0.16, 0.05, 0.2), dark)
		glow.block(Vector3(0.44, 0.9, front + 0.02), Vector3(0.11, 0.18, 0.13), Pal.color("lamp_yellow"))
	# The drying rack along the left side.
	var rx := -hx + 0.22
	var r0 := front + 0.3
	var r1 := hz - 0.2
	for z in [r0, r1]:
		for sx in [-1.0, 1.0]:
			_beam(k, Vector3(rx + sx * 0.16, 0.012, z), Vector3(rx - sx * 0.06, 1.3, z), 0.06, light)
	k.block(Vector3(rx, 1.2, (r0 + r1) * 0.5), Vector3(0.06, 0.06, r1 - r0 + 0.2), wood)
	var hung := [Pal.color("leaf"), Pal.color("rust_light"), Pal.color("lamp_yellow").darkened(0.1), Pal.color("housing_red")]
	for i in 4:
		var z := lerpf(r0 + 0.17, r1 - 0.17, i / 3.0)
		k.cylinder(Transform3D(Basis(), Vector3(rx, 0.92, z)), 0.15, 0.04, 0.5, hung[i], 5)
	# Firewood at the right wall of the yard.
	var stack := Vector3(hx - 0.3, 0, front + 0.42)
	for i in 5:
		var row := 0 if i < 3 else 1
		k.log_x(stack + Vector3(0, 0.09 + 0.155 * row, (i - 1) * 0.18 if row == 0 else (i - 3.5) * 0.18), 0.09, 0.46, light.darkened(0.09 * (i % 3)))
	# Baskets of finds at the front.
	_basket(k, Vector3(hx - 0.27, 0, hz - 0.26), light, Pal.color("housing_red"))
	_basket(k, Vector3(hx - 0.25, 0, hz - 0.72), light.darkened(0.1), Pal.color("leaf"))
	if level == 1:
		# Camp fire with a kettle on a tripod.
		var fire := Vector3(-0.02, 0, hz - 0.62)
		for i in 5:
			var a := TAU * i / 5.0
			k.block(fire + Vector3(cos(a) * 0.23, 0.06, sin(a) * 0.23), Vector3(0.14, 0.12, 0.12), stone, -a)
		glow.cylinder(Transform3D(Basis(), fire + Vector3(0, 0.15, 0)), 0.12, 0.0, 0.28, Color("#ffb347"), 5)
		for i in 3:
			var a := TAU * i / 3.0 + 0.5
			_beam(k, fire + Vector3(cos(a) * 0.3, 0.02, sin(a) * 0.3), fire + Vector3(0, 0.95, 0), 0.04, dark)
		k.cylinder(Transform3D(Basis(), fire + Vector3(0, 0.48, 0)), 0.09, 0.13, 0.18, ink, 6)
		out["smoke"] = fire + Vector3(0, 1.0, 0)
	else:
		# Chopping block with an axe.
		var block := Vector3(-0.06, 0, hz - 0.5)
		k.post(block, 0.17, 0.3, wood, 7)
		_beam(k, block + Vector3(0.02, 0.36, 0), block + Vector3(0.34, 0.74, 0.12), 0.045, light)
		k.block(block + Vector3(0.03, 0.37, 0), Vector3(0.1, 0.18, 0.05), Pal.color("concrete"), 0.3)
	return out

## A triangular wall (both faces), its foot at `foot` and its point at `ridge`.
static func _wall(k: MeshKit, z: float, foot: Vector2, ridge: float, color: Color) -> void:
	for turn in [0.0, PI]:
		var xf := Transform3D(Basis(Vector3.UP, turn), Vector3(0, 0, z + (0.06 if turn == 0.0 else -0.06)))
		k._tri(xf, Vector3(-foot.x, foot.y, 0), Vector3(foot.x, foot.y, 0), Vector3(0, ridge, 0), color)
	# Seams between the boards (none on canvas).
	for i in (0 if foot.y < 0.1 else 3):
		var t := 0.05 + 0.24 * i
		k.block(Vector3(0, lerpf(foot.y, ridge, t), z), Vector3(foot.x * 2.0 * (1.0 - t) - 0.08, 0.04, 0.17), color.darkened(0.3))

## A roof slab between two points of the XY plane, `depth` long along Z.
static func _slab(k: MeshKit, a: Vector2, b: Vector2, z: float, depth: float, thick: float, color: Color) -> void:
	var lo := a if a.x < b.x else b
	var hi := b if a.x < b.x else a
	var d := hi - lo
	k.box(Transform3D(Basis(Vector3.BACK, d.angle()), Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z)), Vector3(d.length(), thick, depth), color)

static func _beam(k: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	k.box(Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5), Vector3(thick, thick, a.distance_to(b)), color)

static func _basket(k: MeshKit, at: Vector3, color: Color, goods: Color) -> void:
	k.cylinder(Transform3D(Basis(), at + Vector3(0, 0.13, 0)), 0.14, 0.2, 0.26, color, 7)
	k.cylinder(Transform3D(Basis(), at + Vector3(0, 0.31, 0)), 0.17, 0.07, 0.1, goods, 6)
