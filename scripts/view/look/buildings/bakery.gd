extends RefCounted
## BAKERY: a big golden loaf stands on the roof; beside the house a round clay oven glows under a tall brick chimney,
## and fresh bread lies on the counter.
##  L1 an open shed: posts, a canvas roof, the oven and a trestle.  L2 plaster walls, a tiled roof and a shop window.
##  L3 a stone base, two chimney pots, a striped awning over the counter, a hanging sign and a lamp.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const CRUST := Color("#b8732b")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var rust: Color = Pal.color("rust")
	var cream: Color = Pal.color("cream").darkened(0.18)
	var stone: Color = Pal.color("concrete_light").darkened(0.22)
	var brick: Color = Pal.color("housing_red").lerp(rust, 0.45)
	var clay := Color("#b58259")
	var canvas := Color("#c9b27c")
	# Floor.
	k.block(Vector3(0, 0.06, 0), Vector3(size.x - 0.1, 0.12, size.y - 0.1), stone.darkened(0.08) if level >= 3 else dark.lightened(0.06))
	# The oven stands at the left, its mouth to the front.
	var oven := Vector3(-hx + 1.0, 0.0, 0.15)
	k.block(oven + Vector3(0, 0.35, 0), Vector3(1.6, 0.7, 1.6), stone if level >= 2 else brick.darkened(0.2))
	k.cylinder(Transform3D(Basis(), oven + Vector3(0, 0.95, 0)), 0.8, 0.68, 0.5, clay, 10)
	k.cylinder(Transform3D(Basis(), oven + Vector3(0, 1.33, 0)), 0.68, 0.26, 0.26, clay.lightened(0.06), 10)
	k.block(oven + Vector3(0, 0.98, 0.72), Vector3(0.82, 0.58, 0.26), brick.darkened(0.12))
	glow.block(oven + Vector3(0, 0.95, 0.86), Vector3(0.52, 0.38, 0.03), Color("#ff9a3c"))
	glow.block(oven + Vector3(0, 0.86, 0.885), Vector3(0.34, 0.18, 0.03), Color("#ffd76a"))
	# Chimney behind it.
	var top := 3.0 + 0.35 * (level - 1)
	var pipe := oven + Vector3(0, 0, -0.95)
	k.block(pipe + Vector3(0, top * 0.5, 0), Vector3(0.58, top, 0.58), brick.darkened(0.08))
	k.block(pipe + Vector3(0, 0.8, 0), Vector3(0.84, 1.36, 0.78), brick.darkened(0.16))
	k.block(pipe + Vector3(0, top, 0), Vector3(0.74, 0.14, 0.74), stone)
	if level >= 3:
		k.block(pipe + Vector3(0, top - 0.42, 0), Vector3(0.66, 0.1, 0.66), stone)
		k.post(pipe + Vector3(-0.15, top, 0), 0.11, 0.34, brick)
		k.post(pipe + Vector3(0.16, top, 0), 0.11, 0.25, brick)
	# The bakehouse at the right.
	var room := Vector3(0.75, 0.0, -0.45)
	var w := size.x - 1.75
	var d := size.y - 1.35
	var face := room.z + d * 0.5
	var wall := 1.75
	if level == 1:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				k.post(room + Vector3(sx * (w * 0.5 - 0.1), 0.1, sz * (d * 0.5 - 0.1)), 0.08, wall, light)
		k.block(room + Vector3(0, 0.6, -d * 0.5 + 0.08), Vector3(w - 0.1, 1.0, 0.08), wood)
		# Flour for the day, under the canvas.
		for i in 3:
			_sack(k, room + Vector3(-0.45 + 0.42 * i, 0.12, -0.45 + 0.1 * (i % 2)), cream, 0.3 * i)
	else:
		k.block(room + Vector3(0, wall * 0.5 + 0.1, 0), Vector3(w, wall, d), cream)
		k.block(room + Vector3(0, 0.36, 0), Vector3(w + 0.06, 0.5, d + 0.06), stone.darkened(0.12) if level >= 3 else wood)
		for sx in [-1.0, 1.0]:
			for z in [face, face - d]:
				k.block(Vector3(room.x + sx * w * 0.5, wall * 0.5 + 0.08, z), Vector3(0.12, wall - 0.04, 0.12), dark)
		# Shop window at the front, a door at the back.
		k.block(Vector3(room.x + 0.1, 1.2, face + 0.02), Vector3(1.3, 0.76, 0.06), dark)
		panes.block(Vector3(room.x + 0.1, 1.2, face + 0.06), Vector3(1.14, 0.6, 0.03), Color.WHITE)
		k.block(Vector3(room.x + 0.1, 1.2, face + 0.085), Vector3(0.05, 0.6, 0.02), dark)
		k.block(Vector3(room.x + 0.35, 0.82, face - d - 0.03), Vector3(0.74, 1.36, 0.08), dark)
		k.block(Vector3(room.x + 0.35, 0.8, face - d - 0.06), Vector3(0.58, 1.22, 0.06), wood)
	var roof := rust if level >= 2 else canvas
	var rise := 0.95 if level >= 2 else 0.5
	var ridge := wall + 0.1 + rise
	k.gable(Transform3D(Basis(), room + Vector3(0, ridge - rise * 0.5, 0)), Vector3(w + 0.28, rise, d + 0.4), roof)
	if level >= 2:
		k.block(room + Vector3(0, ridge + 0.02, 0), Vector3(w + 0.31, 0.09, 0.16), roof.darkened(0.25))
		# Tile courses on both slopes.
		var run := atan2(rise, d * 0.5 + 0.2)
		for sz in [-1.0, 1.0]:
			for i in 2:
				var t := 0.34 + 0.34 * i
				k.box(Transform3D(Basis(Vector3.RIGHT, sz * run), room + Vector3(0, ridge - rise * t + 0.02, sz * (d * 0.5 + 0.2) * t)), Vector3(w + 0.3, 0.05, 0.09), roof.darkened(0.2))
	# The loaf on the roof, seen from the whole street.
	var big := 0.8 + 0.2 * level
	var loaf := room + Vector3(0, ridge + 0.12 + 0.3 * big, 0)
	for sx in [-0.24, 0.24]:
		k.block(room + Vector3(sx * big, ridge + 0.05, 0), Vector3(0.1, 0.42, 0.26), dark)
	_loaf(k, loaf, big)
	# The counter in front, with bread to take home.
	var bar := Vector3(0.8, 0.0, hz - 0.42)
	k.block(bar + Vector3(0, 0.62, 0), Vector3(1.75, 0.09, 0.5), light)
	for sx in [-0.72, 0.72]:
		k.block(bar + Vector3(sx, 0.34, 0), Vector3(0.1, 0.5, 0.4), wood)
	for i in 3 + level:
		k.block(bar + Vector3(-0.66 + 0.262 * i, 0.74, 0.04 * (i % 2)), Vector3(0.18, 0.15, 0.36), CRUST.darkened(0.1 * (i % 3)), 0.12 * (i % 2))
	if level >= 3:
		var lift := Basis(Vector3.RIGHT, 0.42)
		for i in 6:
			k.box(Transform3D(lift, Vector3(room.x - 0.8 + 0.32 * i, 1.72, face + 0.36)), Vector3(0.32, 0.05, 0.84), rust if i % 2 == 0 else cream)
		for sx in [-0.82, 0.82]:
			k.block(Vector3(room.x + sx, 0.82, face + 0.66), Vector3(0.07, 1.45, 0.07), dark)
		glow.block(Vector3(oven.x + 0.62, 1.34, oven.z + 0.86), Vector3(0.14, 0.2, 0.14), Pal.color("lamp_yellow"))
		k.block(Vector3(oven.x + 0.62, 0.7, oven.z + 0.86), Vector3(0.07, 1.2, 0.07), dark)
	else:
		_sack(k, Vector3(-0.42, 0.12, hz - 0.42), cream, 0.3)
	return {"height": maxf(top + 0.1, loaf.y + 0.3 * big), "smoke": pipe + Vector3(0, top + 0.25, 0), "work": oven + Vector3(0, 0.9, 0.95)}

## The sign of the house: a long loaf lying along X, `s` metres and a half long, with three pale cuts across its back.
static func _loaf(k: MeshKit, at: Vector3, s: float) -> void:
	var flat := Basis(Vector3.UP, PI / 8.0) # a flat side up
	var b := Basis.from_scale(Vector3(1, 0.86, 1)) * Basis(Vector3.BACK, PI * 0.5) * flat
	k.cylinder(Transform3D(b, at), 0.33 * s, 0.33 * s, 0.7 * s, CRUST, 8)
	for sx in [-1.0, 1.0]:
		var end := Basis.from_scale(Vector3(1, 0.86, 1)) * Basis(Vector3.BACK, -sx * PI * 0.5) * flat
		k.cylinder(Transform3D(end, at + Vector3(sx * 0.49 * s, 0, 0)), 0.33 * s, 0.15 * s, 0.3 * s, CRUST.darkened(0.1), 8)
	for i in 3:
		k.block(at + Vector3((i - 1) * 0.25, 0.258, 0) * s, Vector3(0.09, 0.05, 0.3) * s, Color("#dcb67a"), 0.5)

## A tied flour sack.
static func _sack(k: MeshKit, at: Vector3, color: Color, yaw: float) -> void:
	k.cylinder(Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.2, 0)), 0.2, 0.17, 0.4, color, 6)
	k.cylinder(Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.45, 0)), 0.17, 0.05, 0.1, color.darkened(0.12), 6)
	k.cylinder(Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.53, 0)), 0.05, 0.1, 0.1, color, 5)
