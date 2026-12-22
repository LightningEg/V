extends RefCounted
## ARMOURY: a squat strongroom with battlements and one very large shield over the door; an anvil and a rack of
## spears stand in the yard before it.
##  L1 a stockade of sharpened logs under olive canvas.  L2 thick sloping stone with battlements and an olive roof.
##  L3 fire bowls on the front corners, crossed swords behind the shield and lit slits.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const STEEL := Color("#98a3a8")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var olive: Color = Pal.color("military_olive").darkened(0.18)
	var stone: Color = Pal.color("concrete").darkened(0.05)
	var iron: Color = Pal.color("concrete_dark").darkened(0.25)
	# The strongroom fills the back, the yard the front.
	var half := Vector2(hx - 0.1, 1.28)
	var c := Vector3(0, 0, -hz + 0.1 + half.y)
	var face := c.z + half.y
	var height := 0.0
	k.block(Vector3(0, 0.03, hz - 0.7), Vector3(size.x - 0.1, 0.06, 1.35), stone.lightened(0.1) if level >= 2 else dark.lightened(0.1))
	if level == 1:
		var r := 0.17
		for i in 9:
			var x := lerpf(-half.x + r, half.x - r, i / 8.0)
			_stake(k, Vector3(x, 0, c.z - half.y + r), r, 1.75 + 0.12 * (i % 2), wood)
			if i < 3 or i > 5:
				_stake(k, Vector3(x, 0, face - r), r, 1.45 + 0.12 * (i % 2), wood.lightened(0.04))
		for sx in [-1.0, 1.0]:
			k.block(Vector3(sx * (half.x - r), 0.75, c.z), Vector3(0.24, 1.5, half.y * 2.0 - 0.5), wood)
		# Planks behind the logs, so nothing shows through.
		for z in [c.z - half.y + 0.34, face - 0.36]:
			k.block(Vector3(0, 0.75, z), Vector3(half.x * 2.0 - 0.5, 1.5, 0.08), dark)
		k.block(Vector3(0, 0.72, face - 0.26), Vector3(1.24, 1.44, 0.1), dark)
		k.block(Vector3(0, 0.75, face - 0.18), Vector3(0.9, 1.1, 0.08), light)
		k.gable(Transform3D(Basis(), Vector3(0, 1.8, c.z)), Vector3(half.x * 2.0 - 0.44, 0.64, half.y * 2.0 - 0.72), olive.lightened(0.08))
		height = 2.3
	else:
		# Sloping stone body.
		var wall := 1.75
		_slope(k, c, half, half - Vector2(0.17, 0.17), wall, stone)
		var rim := half - Vector2(0.12, 0.12)
		k.block(c + Vector3(0, wall + 0.06, 0), Vector3(rim.x * 2.0, 0.16, rim.y * 2.0), stone.darkened(0.12))
		# Battlements.
		var teeth := wall + 0.14 + 0.22
		for i in 4:
			var x := lerpf(-rim.x + 0.24, rim.x - 0.24, i / 3.0)
			for sz in [-1.0, 1.0]:
				k.block(c + Vector3(x, teeth, sz * (rim.y - 0.14)), Vector3(0.48, 0.44, 0.28), stone.lightened(0.05))
		for sx in [-1.0, 1.0]:
			k.block(c + Vector3(sx * (rim.x - 0.14), teeth, 0), Vector3(0.28, 0.44, 0.6), stone.lightened(0.05))
		_slope(k, c + Vector3(0, wall + 0.14, 0), rim - Vector2(0.34, 0.34), Vector2(0.55, 0.16), 0.62, olive)
		# Single stones standing proud of the walls.
		var proud := stone.darkened(0.16)
		for p in [Vector3(-1.2, 0.32, 1), Vector3(-0.85, 1.42, 1), Vector3(1.2, 1.42, 1), Vector3(-1.1, 0.4, -1), Vector3(0.2, 0.85, -1), Vector3(1.0, 1.35, -1)]:
			k.block(Vector3(p.x, p.y, c.z + p.z * (half.y - 0.097 * p.y - 0.06)), Vector3(0.5, 0.24, 0.2), proud)
		for p in [Vector3(1, 0.8, -0.5), Vector3(1, 0.8, 0.6), Vector3(-1, 0.8, 0.5), Vector3(-1, 0.8, -0.6)]:
			k.block(Vector3(p.x * (half.x - 0.097 * p.y - 0.06), p.y, c.z + p.z), Vector3(0.2, 0.24, 0.5), proud)
		# Door with iron bands.
		k.block(Vector3(0, 0.62, face - 0.08), Vector3(1.05, 1.24, 0.16), stone.darkened(0.3))
		k.block(Vector3(0, 0.58, face + 0.0), Vector3(0.76, 1.1, 0.1), wood)
		for y in [0.3, 0.85]:
			k.block(Vector3(0, y, face + 0.05), Vector3(0.78, 0.09, 0.06), iron)
		height = wall + 0.8
	# The great shield over the door, leaning back so it shows from above.
	var lean := Basis(Vector3.RIGHT, -0.45)
	var hang := Vector3(0, 2.05, face + 0.02) if level == 1 else Vector3(0, 2.3, face - 0.02)
	var big := 1.0 if level == 1 else 1.25
	_shield(k, Transform3D(lean, hang), big)
	if level == 1:
		# Two poles and a beam carry it.
		for sx in [-0.3, 0.3]:
			k.post(Vector3(sx * 2.2, 0, face - 0.1), 0.07, 2.2, dark)
		k.block(hang + Vector3(0, 0.02, -0.12), Vector3(1.5, 0.12, 0.16), dark)
	else:
		k.block(hang + Vector3(0, -0.5, 0.0), Vector3(0.3, 0.14, 0.5), iron)
	if level >= 3:
		# Crossed swords behind the shield.
		for sx in [-1.0, 1.0]:
			var turn := Transform3D(lean, hang) * Transform3D(Basis(Vector3.BACK, sx * 0.85), Vector3(0, 0.05, -0.06 - 0.03 * sx))
			k.box(turn * Transform3D(Basis(), Vector3(0, 0.1, 0)), Vector3(0.13, 1.9, 0.05), STEEL.lightened(0.1))
			k.box(turn * Transform3D(Basis(), Vector3(0, -0.78, 0)), Vector3(0.46, 0.1, 0.1), Color("#c9922e"))
			k.box(turn * Transform3D(Basis(), Vector3(0, -0.95, 0)), Vector3(0.1, 0.3, 0.09), dark)
		for sx in [-1.0, 1.0]:
			# Fire bowls on the front corners, lit slits beside the door.
			var bowl := Vector3(sx * (half.x - 0.36), 2.33, face - 0.26)
			k.cylinder(Transform3D(Basis(), bowl + Vector3(0, 0.12, 0)), 0.12, 0.25, 0.26, iron, 7)
			glow.cylinder(Transform3D(Basis(), bowl + Vector3(0, 0.4, 0)), 0.19, 0.0, 0.42, Color("#ff9a3a"), 5)
			k.block(Vector3(sx * 0.98, 0.98, face - 0.09), Vector3(0.3, 0.66, 0.1), stone.darkened(0.35))
			panes.block(Vector3(sx * 0.98, 0.98, face - 0.02), Vector3(0.14, 0.5, 0.05), Color.WHITE)
		height = 2.95
	# Yard: the anvil on its stump, and the rack of spears.
	var stump := Vector3(-hx + 0.62, 0, hz - 0.5)
	k.cylinder(Transform3D(Basis(), stump + Vector3(0, 0.22, 0)), 0.3, 0.26, 0.44, dark, 8)
	k.block(stump + Vector3(0, 0.5, 0), Vector3(0.36, 0.12, 0.26), iron)
	k.block(stump + Vector3(0, 0.6, 0), Vector3(0.22, 0.14, 0.18), iron)
	k.block(stump + Vector3(0.04, 0.73, 0), Vector3(0.62, 0.16, 0.28), iron.lightened(0.12))
	k.cylinder(Transform3D(Basis(Vector3.BACK, PI * 0.5), stump + Vector3(-0.39, 0.74, 0)), 0.1, 0.0, 0.26, iron.lightened(0.12), 6)
	var rack := Vector3(hx - 0.72, 0, hz - 0.55)
	for sx in [-0.55, 0.55]:
		k.block(rack + Vector3(sx, 0.5, 0), Vector3(0.1, 1.0, 0.1), dark)
	k.block(rack + Vector3(0, 0.92, 0), Vector3(1.24, 0.09, 0.12), light)
	k.block(rack + Vector3(0, 0.3, 0.06), Vector3(1.24, 0.09, 0.2), light)
	for i in 3 + mini(level, 2) - 1:
		var x := -0.38 + (0.38 if level == 1 else 0.253) * i
		k.box(Transform3D(Basis(Vector3.RIGHT, -0.16), rack + Vector3(x, 0.85, 0.1)), Vector3(0.06, 1.6, 0.06), light)
		k.cylinder(Transform3D(Basis(Vector3.RIGHT, -0.16), rack + Vector3(x, 1.78, -0.05)), 0.1, 0.0, 0.32, STEEL, 4)
	return {"height": height, "work": stump + Vector3(0, 0.9, 0.1)}

## A sharpened log.
static func _stake(k: MeshKit, at: Vector3, r: float, tall: float, color: Color) -> void:
	k.post(at, r, tall, color, 5)
	k.cylinder(Transform3D(Basis(), at + Vector3(0, tall + 0.14, 0)), r, 0.0, 0.28, color.lightened(0.25), 5)

## A block with sloping sides: half sizes at the bottom and at the top.
static func _slope(k: MeshKit, at: Vector3, low: Vector2, high: Vector2, tall: float, color: Color) -> void:
	var xf := Transform3D(Basis(), at)
	var ring := [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in 4:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % 4]
		k._quad(xf, Vector3(a.x * low.x, 0, a.y * low.y), Vector3(b.x * low.x, 0, b.y * low.y), Vector3(b.x * high.x, tall, b.y * high.y), Vector3(a.x * high.x, tall, a.y * high.y), color)
	k._quad(xf, Vector3(-high.x, tall, high.y), Vector3(high.x, tall, high.y), Vector3(high.x, tall, -high.y), Vector3(-high.x, tall, -high.y), color.lightened(0.06))
	k.count += 1

## A heater shield in the XY plane: steel rim, red field and two yellow chevrons.
static func _shield(k: MeshKit, xf: Transform3D, s: float) -> void:
	_plate(k, xf, s, 0.0, 0.12, STEEL)
	_plate(k, xf, s * 0.84, 0.12, 0.05, Pal.color("housing_red").darkened(0.16))
	# Two chevrons: the fighters' mark.
	for y in [0.2, -0.08]:
		for sx in [-1.0, 1.0]:
			k.box(xf * Transform3D(Basis(Vector3.BACK, -sx * 0.62), Vector3(sx * 0.145, y, (0.17 + 0.012 * sx) / s) * s), Vector3(0.37, 0.12, 0.05) * s, Pal.color("lamp_yellow").darkened(0.12))

static func _plate(k: MeshKit, xf: Transform3D, s: float, z: float, t: float, color: Color) -> void:
	var p := [Vector2(-0.5, 0.5), Vector2(-0.5, 0.0), Vector2(-0.34, -0.36), Vector2(0, -0.65), Vector2(0.34, -0.36), Vector2(0.5, 0.0), Vector2(0.5, 0.5)]
	var n := p.size()
	for i in n:
		var a: Vector2 = p[i] * s
		var b: Vector2 = p[(i + 1) % n] * s
		var f := Vector3(0, 0, z + t)
		k._tri(xf, f, Vector3(a.x, a.y, z + t), Vector3(b.x, b.y, z + t), color)
		k._tri(xf, Vector3(0, 0, z), Vector3(b.x, b.y, z), Vector3(a.x, a.y, z), color.darkened(0.3))
		k._quad(xf, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, b.y, z + t), Vector3(a.x, a.y, z + t), color.darkened(0.2))
	k.count += 1
