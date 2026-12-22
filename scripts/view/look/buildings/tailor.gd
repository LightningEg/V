extends RefCounted
## TAILOR: a giant spool of thread with a needle through it stands on the roof; beside the shop, shirts on a line.
##  L1 a cutting table under a square canvas, the spool on top of it.  L2 a plaster shop with a hipped roof
##  that carries the spool.  L3 a stone base, a striped awning, a button sign and a second line of clothes.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var rust: Color = Pal.color("rust")
	var cream: Color = Pal.color("cream").darkened(0.2)
	var stone: Color = Pal.color("concrete_light").darkened(0.24)
	var teal: Color = Pal.color("water").darkened(0.15)
	var red: Color = Pal.color("housing_red")
	var yellow: Color = Pal.color("lamp_yellow").darkened(0.2)
	var canvas := Color("#c9b27c")
	var w := 2.1
	var d := 2.1
	var room := Vector3(-hx + 0.2 + w * 0.5, 0.0, -hz + 0.2 + d * 0.5)
	var face := room.z + d * 0.5
	var wall := 1.5 + 0.2 * (level - 1)
	var ground := 0.0
	if level >= 3:
		ground = 0.1
		k.block(Vector3(0, 0.05, 0), Vector3(size.x - 0.1, 0.1, size.y - 0.1), stone)
	else:
		# A trodden yard, then the floor of the shop.
		k.block(Vector3(0, 0.03, 0), Vector3(size.x - 0.1, 0.06, size.y - 0.1), Color("#7d6a50"))
		k.block(room + Vector3(0, 0.06, 0.1), Vector3(w + 0.25, 0.12, d + 0.35), dark)
	var spool: Vector3
	if level == 1:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				k.post(room + Vector3(sx * (w * 0.5 - 0.08), 0.1, sz * (d * 0.5 - 0.08)), 0.07, wall, light)
		k.block(room + Vector3(0, 0.6, -d * 0.5 + 0.08), Vector3(w - 0.2, 0.9, 0.07), wood)
		_hip(k, room + Vector3(0, wall + 0.1, 0), Vector2(w + 0.2, d + 0.2), 0.5, 0.3, canvas)
		k.block(room + Vector3(0, wall + 0.06, d * 0.5 + 0.09), Vector3(w + 0.16, 0.2, 0.05), rust)
		k.block(room + Vector3(w * 0.5 + 0.09, wall + 0.06, 0), Vector3(0.05, 0.2, d + 0.16), rust)
		spool = room + Vector3(0, wall + 0.6, 0)
		for i in 3:
			k.log_x(room + Vector3(0.1, 0.26 if i < 2 else 0.5, -0.55 + 0.32 * i if i < 2 else -0.4), 0.15, 1.3, [yellow, teal, red][i])
	else:
		k.block(room + Vector3(0, 0.1 + wall * 0.5, 0), Vector3(w, wall, d), cream)
		k.block(room + Vector3(0, 0.32, 0), Vector3(w + 0.08, 0.44, d + 0.08), stone.darkened(0.1) if level >= 3 else wood)
		for sx in [-1.0, 1.0]:
			k.block(room + Vector3(sx * w * 0.5, 0.1 + wall * 0.5, d * 0.5), Vector3(0.13, wall - 0.04, 0.13), dark)
		k.block(room + Vector3(0, 1.15, -d * 0.5 - 0.02), Vector3(0.86, 0.66, 0.06), dark)
		panes.block(room + Vector3(0, 1.15, -d * 0.5 - 0.06), Vector3(0.7, 0.5, 0.03), Color.WHITE)
		_hip(k, room + Vector3(0, wall + 0.1, 0), Vector2(w + 0.4, d + 0.4), 0.72, 0.42, rust)
		k.block(room + Vector3(0, wall + 0.09, 0), Vector3(w + 0.44, 0.1, d + 0.44), rust.darkened(0.25))
		k.block(room + Vector3(0, wall + 0.84, 0), Vector3(1.12, 0.1, 1.12), dark)
		spool = room + Vector3(0, wall + 0.88, 0)
		# Shop window and door.
		k.block(Vector3(room.x - 0.32, 1.06, face + 0.03), Vector3(1.16, 0.9, 0.08), dark)
		panes.block(Vector3(room.x - 0.32, 1.06, face + 0.08), Vector3(0.98, 0.72, 0.03), Color.WHITE)
		k.block(Vector3(room.x + 0.66, 0.78, face + 0.03), Vector3(0.56, 1.3, 0.08), dark)
		k.block(Vector3(room.x + 0.66, 0.76, face + 0.06), Vector3(0.42, 1.18, 0.06), teal if level == 2 else wood)
	_spool(k, spool, 0.72 + 0.12 * level, teal, light, Pal.color("concrete_light"), yellow)
	# Clothes on a line at the right.
	var near := Vector3(hx - 0.12, 0.0, 0.0)
	var from := room.x + w * 0.5 + 0.12
	var lines := 2 if level >= 3 else 1
	for n in lines:
		var z := -0.15 - 1.1 * n if lines == 2 else -0.4
		var y := 1.85 + 0.3 * n
		k.post(Vector3(near.x, 0, z), 0.06, y + 0.12, light, 4)
		k.post(Vector3(from, 0, z), 0.06, y + 0.12, light, 4)
		k.block(Vector3((near.x + from) * 0.5, y, z), Vector3(near.x - from, 0.04, 0.04), dark)
		for i in 2:
			var tone: Color = [red, yellow, teal, cream][(i + 2 * n) % 4]
			_shirt(k, Vector3(from + 0.32 + 0.58 * i, y - 0.03, z), tone, 0.3 + 0.12 * ((i + n) % 2))
	# The cutting table with folded cloth, and the dress form.
	var bar := Vector3(room.x - 0.1, 0.0, hz - 0.42)
	k.block(bar + Vector3(0, 0.64, 0), Vector3(1.5, 0.08, 0.56), light)
	for sx in [-0.62, 0.62]:
		k.block(bar + Vector3(sx, 0.32, 0), Vector3(0.09, 0.6, 0.44), wood)
	k.log_x(bar + Vector3(-0.32, 0.78, -0.1), 0.11, 0.7, red)
	k.block(bar + Vector3(-0.25, 0.7, 0.14), Vector3(0.6, 0.05, 0.26), red.lightened(0.08))
	for i in 2 + level:
		k.block(bar + Vector3(0.45, 0.73 + 0.09 * i, 0), Vector3(0.36, 0.09, 0.36), [teal, cream, yellow, rust, teal][i], 0.12 * (i % 2))
	_form(k, Vector3(hx - 0.55, ground, hz - 0.55), red, yellow, dark, 1.08)
	if level >= 3:
		for i in 5:
			k.box(Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(room.x - 0.86 + 0.27 * i, 1.72, face + 0.3)), Vector3(0.27, 0.05, 0.62), rust if i % 2 == 0 else cream)
		k.block(Vector3(room.x + 0.76, 2.06, face + 0.22), Vector3(0.07, 0.07, 0.46), dark)
		_button(k, Vector3(room.x + 0.76, 1.82, face + 0.38), 0.33, teal, cream)
		glow.block(Vector3(room.x + 1.18, 1.35, face + 0.14), Vector3(0.13, 0.2, 0.13), Color("#ffcf6b"))
	return {"height": spool.y + 1.25 + 0.12 * level, "work": bar + Vector3(0, 0.8, 0.1)}

## A hipped roof with a flat top (share `top` of its width).
static func _hip(k: MeshKit, at: Vector3, size: Vector2, rise: float, top: float, color: Color) -> void:
	var b := Basis.from_scale(Vector3(size.x, 1, size.y)) * Basis(Vector3.UP, PI * 0.25)
	k.cylinder(Transform3D(b, at + Vector3(0, rise * 0.5, 0)), sqrt(0.5), sqrt(0.5) * top, rise, color, 4)

## The sign of the house: a spool standing on `at`, a needle stuck through it, thread running to its eye.
static func _spool(k: MeshKit, at: Vector3, h: float, thread: Color, wood: Color, steel: Color, tail: Color) -> void:
	var r := h * 0.5
	k.cylinder(Transform3D(Basis(), at + Vector3(0, 0.07, 0)), r * 1.15, r * 1.15, 0.14, wood, 8)
	for i in 3:
		var part := (h - 0.28) / 3.0
		k.cylinder(Transform3D(Basis(), at + Vector3(0, 0.14 + part * (i + 0.5), 0)), r * (0.82 + 0.06 * (i % 2)), r * (0.82 + 0.06 * (i % 2)), part, thread.darkened(0.2 * (i % 2)), 8)
	k.cylinder(Transform3D(Basis(), at + Vector3(0, h - 0.07, 0)), r * 1.15, r * 1.15, 0.14, wood, 8)
	k.post(at + Vector3(0, h, 0), r * 0.32, 0.02, wood.darkened(0.6), 5)
	var tilt := Basis(Vector3.BACK, -0.75)
	var mid := at + Vector3(0, h * 0.62, r * 0.98)
	k.cylinder(Transform3D(tilt, mid), 0.06, 0.06, 1.5, steel, 5)
	k.cylinder(Transform3D(tilt * Basis(Vector3.RIGHT, PI), mid - tilt.y * 0.89), 0.06, 0.0, 0.28, steel, 5)
	for sx in [-0.06, 0.06]:
		k.box(Transform3D(tilt, mid + tilt.y * 0.86 + tilt.x * sx), Vector3(0.045, 0.26, 0.07), steel)
	k.box(Transform3D(tilt, mid + tilt.y * 1.0), Vector3(0.165, 0.06, 0.07), steel)

## A shirt hanging from its line, blown forward a little.
static func _shirt(k: MeshKit, at: Vector3, color: Color, blow: float) -> void:
	var b := Basis(Vector3.RIGHT, -blow)
	k.box(Transform3D(b, at + b * Vector3(0, -0.36, 0)), Vector3(0.36, 0.68, 0.07), color)
	for sx in [-1.0, 1.0]:
		var arm := b * Basis(Vector3.BACK, sx * 0.45)
		k.box(Transform3D(arm, at + b * Vector3(sx * 0.21, -0.2, 0)), Vector3(0.13, 0.36, 0.12), color.darkened(0.1))

## A dress form on its stand: wide skirt, belt, narrow waist, shoulders and a wooden knob for a neck.
static func _form(k: MeshKit, at: Vector3, dress: Color, belt: Color, stand: Color, s: float) -> void:
	k.block(at + Vector3(0, 0.05, 0), Vector3(0.36, 0.08, 0.36), stand, 0.4)
	k.post(at, 0.04, 0.4 * s, stand, 4)
	k.cylinder(Transform3D(Basis(), at + Vector3(0, 0.56 * s, 0)), 0.36 * s, 0.13 * s, 0.6 * s, dress, 7)
	k.cylinder(Transform3D(Basis(), at + Vector3(0, 0.89 * s, 0)), 0.15 * s, 0.15 * s, 0.08 * s, belt, 6)
	var chest := Basis.from_scale(Vector3(1.25, 1, 0.85))
	k.cylinder(Transform3D(chest, at + Vector3(0, 1.08 * s, 0)), 0.12 * s, 0.2 * s, 0.32 * s, dress.darkened(0.08), 6)
	k.cylinder(Transform3D(chest, at + Vector3(0, 1.28 * s, 0)), 0.2 * s, 0.07 * s, 0.09 * s, dress, 6)
	k.post(at + Vector3(0, 1.31 * s, 0), 0.06, 0.16, stand.lightened(0.25), 4)

## A round button with four holes, facing the front.
static func _button(k: MeshKit, at: Vector3, r: float, color: Color, hole: Color) -> void:
	var b := Basis(Vector3.RIGHT, PI * 0.5)
	k.cylinder(Transform3D(b, at), r, r * 0.86, 0.12, color, 10)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			k.block(at + Vector3(sx * r * 0.24, sy * r * 0.24, 0.07), Vector3(0.09, 0.09, 0.05), hole)
