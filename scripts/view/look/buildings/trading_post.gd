extends RefCounted
## TRADING POST: a striped market tent with big brass scales standing on its king pole, a banner at the corner and
## open crates of different goods along the front.
##  L1 a slanting striped canvas on poles, a trestle and hand scales on a post.  L2 a plank store under the big tent,
##  the scales on top.  L3 a stone floor, a second counter with its own awning on the side, lamps and lit windows.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const BRASS := Color("#c9922e")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var rust: Color = Pal.color("rust")
	var cream: Color = Pal.color("cream").darkened(0.16)
	var stone: Color = Pal.color("concrete_light").darkened(0.22)
	var height := 3.3
	# Where the shop stands: right of the side strip (goods, later the second counter).
	var shop := Vector3(hx - 1.43, 0.0, -0.4)
	var w := 1.36
	var d := hz - 0.45
	k.block(shop + Vector3(0, 0.06, 0.05), Vector3(w * 2.0 - 0.1, 0.12, d * 2.0 + 0.1), stone if level >= 3 else wood.darkened(0.12))
	if level == 1:
		# Four poles and one slanting striped sheet, high at the front.
		for sx in [-1.0, 1.0]:
			k.post(shop + Vector3(sx * (w - 0.14), 0.1, d - 0.12), 0.06, 2.3, light)
			k.post(shop + Vector3(sx * (w - 0.14), 0.1, -d + 0.2), 0.06, 1.42, light)
		var lean := atan2(0.88, d * 2.0 - 0.32)
		for i in 7:
			var strip := (w * 2.0) / 7.0
			k.box(Transform3D(Basis(Vector3.RIGHT, -lean), shop + Vector3(-w + strip * (i + 0.5), 2.02, 0.03)), Vector3(strip, 0.06, d * 2.0 + 0.28), rust if i % 2 == 0 else cream)
		# A stack of bales at the back.
		k.block(shop + Vector3(-0.5, 0.42, -d + 0.5), Vector3(0.9, 0.6, 0.6), Color("#b59a63"))
		k.block(shop + Vector3(0.55, 0.34, -d + 0.5), Vector3(0.7, 0.44, 0.6), Pal.color("storage_bluegrey"))
	else:
		var eave := 1.8 if level == 2 else 1.98
		# The plank store at the back, open shop floor in front of it.
		var room := shop + Vector3(0, 0, -d * 0.5 + 0.1)
		var rd := d - 0.05
		k.block(room + Vector3(0, 0.95, 0), Vector3(w * 2.0 - 0.36, 1.7, rd), light if level == 2 else cream.darkened(0.06))
		k.block(room + Vector3(0, 0.33, 0), Vector3(w * 2.0 - 0.28, 0.46, rd + 0.08), wood if level == 2 else stone)
		for sx in [-1.0, 1.0]:
			k.block(room + Vector3(sx * (w - 0.18), 0.95, -rd * 0.5), Vector3(0.13, 1.72, 0.13), dark)
			k.post(shop + Vector3(sx * (w - 0.16), 0.1, d - 0.14), 0.065, eave - 0.05, dark)
		k.block(room + Vector3(0.62, 1.2, -rd * 0.5 - 0.02), Vector3(0.72, 0.6, 0.06), dark)
		panes.block(room + Vector3(0.62, 1.2, -rd * 0.5 - 0.06), Vector3(0.58, 0.46, 0.03), Color.WHITE)
		k.block(room + Vector3(-0.55, 0.72, -rd * 0.5 - 0.02), Vector3(0.66, 1.2, 0.06), dark)
		panes.block(room + Vector3(0.1, 0.9, rd * 0.5 + 0.02), Vector3(1.7, 0.56, 0.03), Color.WHITE)
		# The big tent and the scales on its king pole.
		var top := 2.95 + 0.25 * (level - 2)
		_tent(k, shop, Vector2(w, d + 0.02), eave, top, rust, cream)
		k.post(shop + Vector3(0, top - 0.25, 0), 0.07, 1.4, dark)
		_scales(k, shop + Vector3(0, top + 1.0, 0), 0.84, 0.72, 0.31, BRASS, 0.09)
		height = top + 1.3
		k.cylinder(Transform3D(Basis(), shop + Vector3(0, top + 1.2, 0)), 0.12, 0.0, 0.22, BRASS, 6)
	# The front counter with the day's wares.
	var bar := shop + Vector3(0.1, 0.0, d - 0.12)
	k.block(bar + Vector3(0, 0.7, 0), Vector3(1.9, 0.09, 0.46), light)
	if level >= 2:
		for i in 5:
			k.block(bar + Vector3(-0.74 + 0.37 * i, 0.4, 0.16), Vector3(0.36, 0.54, 0.05), rust if i % 2 == 0 else cream)
	else:
		for sx in [-0.8, 0.8]:
			k.block(bar + Vector3(sx, 0.38, 0), Vector3(0.09, 0.62, 0.38), wood)
	k.block(bar + Vector3(-0.6, 0.84, 0), Vector3(0.36, 0.18, 0.3), Pal.color("water"))
	k.block(bar + Vector3(0.62, 0.84, 0.02), Vector3(0.3, 0.2, 0.26), BRASS)
	k.post(bar + Vector3(0.12, 0.74, 0.02), 0.11, 0.24, Pal.color("housing_red"), 6)
	# Crates of different goods on the ground in front.
	var front := hz - 0.3
	_crate(k, Vector3(hx - 0.36, 0, front), 0.5, light, Color("#b8402c"), 0.06)
	_crate(k, Vector3(hx - 0.98, 0, front), 0.5, wood, Color("#d9a93f"), -0.05)
	if level >= 2:
		_crate(k, Vector3(hx - 1.6, 0, front), 0.5, light, Color("#6f8f3e"), 0.04)
	if level == 1:
		# Hand scales on their own post.
		var stand := Vector3(-hx + 0.75, 0, hz - 0.95)
		k.block(stand + Vector3(0, 0.05, 0), Vector3(0.5, 0.1, 0.5), dark)
		k.post(stand, 0.07, 2.0, dark)
		_scales(k, stand + Vector3(0, 1.95, 0), 0.5, 0.62, 0.23, BRASS, 0.1)
	# The banner pole at the corner.
	var pole := Vector3(-hx + 0.16, 0, -hz + 0.2)
	var tall := 3.2 + 0.25 * (level - 1)
	k.post(pole, 0.055, tall, dark)
	k.block(pole + Vector3(0.3, tall - 0.12, 0), Vector3(0.72, 0.06, 0.06), dark)
	k.block(pole + Vector3(0.34, tall - 0.62, 0), Vector3(0.52, 0.94, 0.04), rust)
	k.block(pole + Vector3(0.34, tall - 0.62, 0), Vector3(0.18, 0.94, 0.09), cream)
	k.cylinder(Transform3D(Basis(), pole + Vector3(0, tall + 0.07, 0)), 0.09, 0.0, 0.16, BRASS, 5)
	# The side strip: barrel and bales, later the second counter.
	var side := Vector3(-hx + 0.42, 0, -0.35 if level < 3 else 0.2)
	if level < 3:
		k.cylinder(Transform3D(Basis(), side + Vector3(0, 0.36, 0.35)), 0.27, 0.27, 0.72, wood, 8)
		k.cylinder(Transform3D(Basis(), side + Vector3(0, 0.36, 0.35)), 0.295, 0.295, 0.1, dark, 8)
		if level == 2:
			k.block(side + Vector3(0.02, 0.26, -0.5), Vector3(0.62, 0.52, 0.7), Color("#b59a63"))
			k.block(side + Vector3(0.02, 0.62, -0.5), Vector3(0.46, 0.2, 0.52), Pal.color("storage_bluegrey"))
	else:
		k.block(side + Vector3(-0.08, 0.62, 0), Vector3(0.44, 0.09, 1.9), light)
		k.block(side + Vector3(-0.08, 0.34, 0), Vector3(0.32, 0.5, 1.7), rust)
		# Its awning leans on the tent and leaves the front half of the wares in the open.
		for i in 3:
			k.box(Transform3D(Basis(Vector3.BACK, 0.5), side + Vector3(0.12, 1.66, -0.8 + 0.4 * i)), Vector3(0.8, 0.05, 0.4), cream if i % 2 == 0 else rust)
		for sz in [-0.88, 0.1]:
			k.post(side + Vector3(-0.16, 0, sz), 0.04, 1.5, dark, 5)
		for i in 3:
			k.log_x(side + Vector3(-0.06, 0.76, -0.25 + 0.24 * i), 0.11, 0.42, [Pal.color("water"), Pal.color("housing_red"), Pal.color("sage")][i])
		k.block(side + Vector3(-0.06, 0.77, 0.66), Vector3(0.32, 0.2, 0.34), BRASS)
		for sx in [-1.0, 1.0]:
			glow.block(shop + Vector3(sx * (w - 0.16), 1.42, d - 0.02), Vector3(0.14, 0.2, 0.14), Color("#ffc65c"))
	return {"height": maxf(height, tall + 0.15), "work": Vector3(0.45, 0.95, hz - 0.35)}

## A crate, open at the top, heaped with its goods.
static func _crate(k: MeshKit, at: Vector3, s: float, wood: Color, goods: Color, yaw: float) -> void:
	k.block(at + Vector3(0, s * 0.4, 0), Vector3(s, s * 0.8, s), wood, yaw)
	k.block(at + Vector3(0, s * 0.82, 0), Vector3(s * 0.8, s * 0.12, s * 0.8), goods.darkened(0.15), yaw)
	for i in 3:
		k.block(at + Vector3((i - 1) * s * 0.24, s * 0.92, (0.5 - (i % 2)) * s * 0.3), Vector3.ONE * s * 0.27, goods, yaw + 0.5 * i)

## Scales: a tilted beam at `at`, `arm` long to each side, a loaded pan hanging `drop` below each end.
static func _scales(k: MeshKit, at: Vector3, arm: float, drop: float, pan: float, metal: Color, tilt: float) -> void:
	k.box(Transform3D(Basis(Vector3.BACK, tilt), at), Vector3(arm * 2.0 + 0.1, 0.09, 0.09), metal)
	for sx in [-1.0, 1.0]:
		var end: Vector3 = at + Vector3(sx * arm * cos(tilt), sx * arm * sin(tilt), 0)
		for sz in [-1.0, 1.0]:
			k.box(Transform3D(Basis(Vector3.BACK, sz * atan2(pan * 0.85, drop)), end + Vector3(sz * pan * 0.42, -drop * 0.5, 0)), Vector3(0.035, drop * 1.06, 0.035), metal.darkened(0.3))
		k.cylinder(Transform3D(Basis(), end + Vector3(0, -drop, 0)), pan * 0.6, pan, 0.12, metal, 8)
		if sx > 0.0:
			k.block(end + Vector3(0, -drop + 0.13, 0), Vector3.ONE * pan * 0.8, Color("#b59a63"), 0.5)
		else:
			k.block(end + Vector3(0, -drop + 0.1, 0), Vector3(pan * 1.0, 0.1, pan * 0.55), Color("#8f979b"))

## A square tent with a flared edge: 4 stripes a side running up to the king pole, and a hanging hem.
static func _tent(k: MeshKit, at: Vector3, half: Vector2, eave: float, top: float, a: Color, b: Color) -> void:
	var xf := Transform3D(Basis(), at)
	var apex := Vector3(0, top, 0)
	var knee := eave + (top - eave) * 0.34
	var corners := [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for side in 4:
		var c0: Vector2 = corners[side]
		var c1: Vector2 = corners[(side + 1) % 4]
		for i in 4:
			var p0 := c0.lerp(c1, i / 4.0) * half
			var p1 := c0.lerp(c1, (i + 1) / 4.0) * half
			var o0 := Vector3(p0.x, eave, p0.y)
			var o1 := Vector3(p1.x, eave, p1.y)
			var m0 := Vector3(p0.x * 0.55, knee, p0.y * 0.55)
			var m1 := Vector3(p1.x * 0.55, knee, p1.y * 0.55)
			var shade := a if i % 2 == 0 else b
			k._quad(xf, o0, o1, m1, m0, shade)
			k._tri(xf, m0, m1, apex, shade)
			var fall := Vector3(0, -0.24, 0)
			k._quad(xf, o0 + fall, o1 + fall, o1, o0, shade.darkened(0.1))
			k._quad(xf, o1 + fall, o0 + fall, o0, o1, shade.darkened(0.4))
	k._quad(xf, Vector3(-half.x, eave, -half.y), Vector3(half.x, eave, -half.y), Vector3(half.x, eave, half.y), Vector3(-half.x, eave, half.y), b.darkened(0.45))
	k.count += 1
