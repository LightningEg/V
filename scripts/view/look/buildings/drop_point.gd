extends RefCounted
## DROP POINT: a low open platform that says "put it down here": bright corner marks and an arrow on the deck, a few
## crates at the back and a slim pole with a yellow pointed banner. No walls, no roof, the front always free.
##  L1 a pallet deck on the ground.  L2 a raised plank stage with a ramp and rails.  L3 a stone stage with iron
##  corners, a lamp on the pole and more goods.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var blue: Color = Pal.color("storage_bluegrey")
	var stone: Color = Pal.color("concrete_light").darkened(0.16)
	var iron: Color = Pal.color("concrete_dark")
	var mark: Color = Color("#d98f1f") # amber: plain yellow bleaches to lemon in the sun
	var deck: float = [0.14, 0.3, 0.34][level - 1]
	var ramp := 0.0 if level == 1 else 0.42
	var z0 := -hz + 0.06
	var z1 := hz - 0.06 - ramp
	var depth := z1 - z0
	var mid := (z0 + z1) * 0.5
	var width := size.x - 0.12
	# The stage.
	if level >= 3:
		k.block(Vector3(0, deck * 0.5, mid), Vector3(width, deck, depth), stone)
		for sx in [-1.0, 1.0]:
			for z in [z0 + 0.09, z1 - 0.09]:
				k.block(Vector3(sx * (width * 0.5 - 0.08), deck * 0.5 + 0.02, z), Vector3(0.22, deck + 0.04, 0.22), iron)
	else:
		for sx in [-1.0, 0.0, 1.0]:
			k.block(Vector3(sx * (width * 0.5 - 0.1), (deck - 0.06) * 0.5, mid), Vector3(0.14, deck - 0.06, depth - 0.06), dark)
		for i in 5:
			var pw := width / 5.0
			k.block(Vector3(-width * 0.5 + pw * (i + 0.5), deck - 0.035, mid), Vector3(pw - 0.03, 0.07, depth), wood.lightened(0.05).darkened(0.1 * (i % 2)))
	if ramp > 0.0:
		var angle := atan2(deck - 0.04, ramp)
		k.box(Transform3D(Basis(Vector3.RIGHT, angle), Vector3(0, deck * 0.5 - 0.004, z1 + ramp * 0.5 - 0.01)), Vector3(width * 0.62, 0.06, Vector2(ramp, deck - 0.04).length() - 0.04), light if level == 2 else iron.lightened(0.15))
	# The mark: corners and an arrow pointing down into the bay.
	var mz := mid + depth * 0.14
	var m := Vector2(width * 0.5 - 0.24, depth * 0.36 - 0.06)
	var y := deck + 0.015
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.block(Vector3(sx * (m.x - 0.1), y, mz + sz * m.y), Vector3(0.28, 0.03, 0.08), mark)
			k.block(Vector3(sx * m.x, y, mz + sz * (m.y - 0.14)), Vector3(0.08, 0.03, 0.2), mark)
	# An arrow on the deck, its point toward the goods.
	k.block(Vector3(0, y, mz + 0.2), Vector3(0.15, 0.03, 0.22), mark)
	k.cylinder(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, y, mz + 0.01)), 0.24, 0.24, 0.03, mark, 3)
	if level >= 3:
		# A striped edge along the front.
		for i in 5:
			k.block(Vector3((i - 2) * (width - 0.4) / 5.0, deck - 0.05, z1), Vector3((width - 0.4) / 5.0, 0.14, 0.05), mark if i % 2 == 0 else Pal.color("ink"))
	# Goods along the back.
	var row := z0 + 0.3
	_crate(k, Vector3(-width * 0.5 + 0.32, deck, row), 0.44, light, 0.08)
	_crate(k, Vector3(-width * 0.5 + 0.8, deck, row - 0.02), 0.38, light.darkened(0.1), -0.12)
	if level >= 2:
		_crate(k, Vector3(-width * 0.5 + 0.36, deck + 0.44, row), 0.34, light.lightened(0.08), -0.2)
		# Low rails at the back and the sides; the front stays open.
		for sx in [-1.0, 1.0]:
			var rx: float = sx * (width * 0.5 - 0.05)
			for z in [z0 + 0.06, z1 - 0.12]:
				k.block(Vector3(rx, deck + 0.27, z), Vector3(0.1, 0.54, 0.1), dark if level == 2 else iron)
			k.block(Vector3(rx, deck + 0.46, mid - 0.03), Vector3(0.06, 0.1, depth - 0.2), blue)
		k.block(Vector3(0, deck + 0.46, z0 + 0.06), Vector3(width - 0.1, 0.1, 0.06), blue)
	# The pole with its pointed banner: seen from afar.
	var pole := Vector3(width * 0.5 - 0.22, deck, z0 + 0.24)
	var tall := 1.95 + 0.2 * level
	k.block(pole + Vector3(0, 0.07, 0), Vector3(0.28, 0.14, 0.28), dark if level < 3 else iron)
	k.post(pole, 0.045, tall, light if level < 3 else iron.lightened(0.1), 6)
	k.post(pole + Vector3(0, tall, 0), 0.075, 0.09, mark, 6)
	var bw := 0.56
	var bar := pole + Vector3(-bw * 0.5 + 0.06, tall - 0.12, 0.07)
	k.block(bar, Vector3(bw + 0.14, 0.06, 0.06), dark)
	_banner(k, bar + Vector3(0, -0.03, 0.0), bw, 0.42, 0.34, mark, blue)
	if level >= 3:
		var lamp := pole + Vector3(0, 0.98, 0.14)
		k.block(lamp + Vector3(0, 0.13, -0.02), Vector3(0.2, 0.05, 0.22), iron)
		glow.block(lamp, Vector3(0.13, 0.2, 0.13), mark)
		k.post(Vector3(0.16, deck, row - 0.02), 0.15, 0.42, Pal.color("rust"), 8)
		k.post(Vector3(0.16, deck + 0.27, row - 0.02), 0.165, 0.06, iron, 8)
	else:
		k.block(Vector3(0.17, deck + 0.13, row), Vector3(0.3, 0.26, 0.34), Pal.color("cream").darkened(0.22), 0.2)
	return {"height": deck + tall + 0.09, "work": Vector3(0, deck + 0.15, mz)}

## A hanging cloth that ends in a point: an arrow that says "here".
static func _banner(k: MeshKit, top: Vector3, w: float, h: float, tip: float, color: Color, trim: Color) -> void:
	k.block(top + Vector3(0, -h * 0.5, 0), Vector3(w, h, 0.04), color)
	k.block(top + Vector3(0, -0.09, 0), Vector3(w + 0.02, 0.1, 0.07), trim)
	var p := [Vector3(-w * 0.5 - 0.1, -h, 0.02), Vector3(0, -h - tip, 0.02), Vector3(w * 0.5 + 0.1, -h, 0.02)]
	var q := []
	for v in p:
		q.append(Vector3(v.x, v.y, -0.02))
	var xf := Transform3D(Basis(), top)
	k._tri(xf, p[0], p[1], p[2], color)
	k._tri(xf, q[2], q[1], q[0], color)
	k._quad(xf, p[2], q[2], q[0], p[0], color.lightened(0.06))
	k._quad(xf, p[1], q[1], q[2], p[2], color.darkened(0.1))
	k._quad(xf, p[0], q[0], q[1], p[1], color.darkened(0.1))

## A crate standing on `at`, with a dark band round it.
static func _crate(k: MeshKit, at: Vector3, s: float, color: Color, yaw: float) -> void:
	k.block(at + Vector3(0, s * 0.5, 0), Vector3(s, s, s), color, yaw)
	k.block(at + Vector3(0, s * 0.5, 0), Vector3(s * 0.2, s + 0.04, s + 0.04), color.darkened(0.42), yaw)
