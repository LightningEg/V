extends RefCounted
## WAREHOUSE: the biggest store in town. A long barn hall under a broken (gambrel) blue-grey roof whose ridge runs out
## over the wide front doors as a hood; a hoist beam hangs a crate from it. Goods stand on the dock.
##  L1 an open yard: a canvas roof on posts at the back, crate stacks and a timber crane in front.
##  L2 the plank barn with sliding doors, a loft hatch, the hood and its hoist.
##  L3 stone walls and dock, framed skylights, lamps and a glazed lantern on the ridge.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	if level == 1:
		return _yard(k, size)
	return _barn(k, glow, panes, level, size)

## L1: canvas hall at the back, open yard with a crane in front.
static func _yard(k: MeshKit, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var canvas: Color = Pal.color("storage_bluegrey").lightened(0.1)
	# Deck of broad planks.
	for i in 5:
		var z := -hz + 0.1 + (size.y - 0.2) * (i + 0.5) / 5.0
		k.block(Vector3(0, 0.06, z), Vector3(size.x - 0.16, 0.12, (size.y - 0.2) / 5.0 - 0.03), wood.darkened(0.25 + 0.07 * (i % 2)))
	# Posts, plates and a canvas roof in four cloths.
	var back := -hz + 0.25
	var front := 0.55
	var eave := 2.0
	var ridge := 3.05
	var px := hx - 0.3
	for sx in [-1.0, 1.0]:
		for i in 3:
			k.block(Vector3(sx * px, eave * 0.5 + 0.08, lerpf(back, front, i * 0.5)), Vector3(0.15, eave - 0.06, 0.15), light)
		k.block(Vector3(sx * px, eave, (back + front) * 0.5), Vector3(0.13, 0.13, front - back + 0.2), wood)
		k.block(Vector3(sx * px, 0.62, (back + front) * 0.5), Vector3(0.07, 0.7, front - back), wood)
	for z in [back, front]:
		k.block(Vector3(0, eave, z), Vector3(px * 2.0, 0.13, 0.13), wood)
		k.block(Vector3(0, (eave + ridge) * 0.5, z), Vector3(0.1, ridge - eave, 0.1), light)
	for i in 3:
		k.block(Vector3(0, 0.45 + 0.46 * i, back), Vector3(px * 2.0, 0.42, 0.07), wood.darkened(0.1 * (i % 2)))
	k.block(Vector3(0, ridge + 0.02, (back + front) * 0.5), Vector3(0.12, 0.12, front - back + 0.6), dark)
	var cloth := (front - back + 0.36) / 4.0
	for i in 4:
		var z := back - 0.18 + cloth * (i + 0.5)
		for sx in [-1.0, 1.0]:
			_slab(k, Vector2(sx * hx, eave - 0.08), Vector2(sx * 0.02, ridge + 0.04), z, cloth, 0.06, canvas.darkened(0.14 * (i % 2)))
	# Goods under the roof and in the yard.
	for p in [Vector3(-0.95, 0.12, -1.6), Vector3(-0.95, 0.84, -1.6), Vector3(0.9, 0.12, -1.6), Vector3(0.0, 0.12, -1.7), Vector3(-0.95, 0.12, -0.2)]:
		_crate(k, p, 0.72, light.darkened(0.06), 0.05)
	_crate(k, Vector3(-1.25, 0.12, 1.25), 0.78, light, 0.08)
	_crate(k, Vector3(-1.2, 0.9, 1.25), 0.62, light.darkened(0.1), -0.25)
	_crate(k, Vector3(-0.5, 0.12, 1.15), 0.6, light.darkened(0.06), -0.1)
	_crate(k, Vector3(-1.3, 0.12, 2.15), 0.56, light.lightened(0.05), 0.2)
	_sacks(k, Vector3(-0.55, 0.12, 2.2))
	# The crane: mast, brace, jib and the hanging crate.
	var mast := Vector3(1.3, 0.1, 1.35)
	var top := 3.45
	k.block(mast + Vector3(0, 0.12, 0), Vector3(0.6, 0.24, 0.6), dark)
	k.block(mast + Vector3(0, top * 0.5, 0), Vector3(0.18, top, 0.18), light)
	var tip := mast + Vector3(-1.1, top - 0.12, 0.75)
	_beam(k, mast + Vector3(0.24, top - 0.12, -0.16), tip, 0.15, light)
	_beam(k, mast + Vector3(-0.02, top - 1.1, 0.02), mast + Vector3(-0.72, top - 0.18, 0.49), 0.1, wood)
	k.block(Vector3(tip.x, 2.6, tip.z), Vector3(0.05, 1.6, 0.05), dark)
	_crate(k, Vector3(tip.x, 1.3, tip.z), 0.58, light, 0.4)
	return {"height": top + 0.1, "work": Vector3(0.2, 0.7, hz - 0.45)}

static func _barn(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var fine := level >= 3
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var roof: Color = Pal.color("storage_bluegrey").darkened(0.12 if fine else 0.04)
	var stone: Color = Pal.color("concrete_light").darkened(0.2)
	var iron: Color = Pal.color("concrete_dark")
	var cream: Color = Pal.color("cream").darkened(0.1)
	var wall_color := stone.darkened(0.06) if fine else wood.lightened(0.04)
	var board := wood.lightened(0.04)
	var base := 0.3 if fine else 0.18
	# Dock and floor.
	k.block(Vector3(0, base * 0.5, 0), Vector3(size.x - 0.1, base, size.y - 0.1), stone if fine else dark)
	# Walls: back, sides, and a front with a wide opening.
	var w := hx - 0.32
	var back := -hz + 0.2
	var front := hz - 1.3
	var length := front - back
	var mid := (front + back) * 0.5
	var eave := base + 1.85
	var knee := Vector2(hx - 0.62, eave + 1.0)
	var ridge := eave + 1.5
	var door := 0.92 # half the opening
	var wall_h := eave - base
	k.block(Vector3(0, base + wall_h * 0.5, back), Vector3(w * 2.0, wall_h, 0.12), wall_color)
	for sx in [-1.0, 1.0]:
		k.block(Vector3(sx * w, base + wall_h * 0.5, mid), Vector3(0.12, wall_h, length), wall_color)
		k.block(Vector3(sx * (w + door) * 0.5, base + wall_h * 0.5, front), Vector3(w - door, wall_h, 0.12), wall_color)
		for i in ([0, 3] if fine else [0, 1, 2, 3]):
			k.block(Vector3(sx * (w + 0.05), base + wall_h * 0.5, lerpf(back, front, i / 3.0)), Vector3(0.16, wall_h - 0.04, 0.2), dark)
	k.block(Vector3(0, eave - 0.12, front), Vector3(door * 2.0, 0.24, 0.12), wall_color)
	_gable_end(k, front, 1.0, w, knee, eave, ridge, board.lightened(0.05))
	_gable_end(k, back, -1.0, w, knee, eave, ridge, board)
	# Battens on the back wall, from the floor (or the stone) up to the roof.
	var foot := eave if fine else base
	for i in 3:
		var x := (i - 1) * w * 0.55
		var top := lerpf(ridge, knee.y, absf(x) / knee.x) - 0.12
		k.block(Vector3(x, (foot + top) * 0.5, back - 0.07), Vector3(0.08, top - foot, 0.05), board.darkened(0.28))
	k.block(Vector3(0, eave, back - 0.07), Vector3(w * 2.0, 0.1, 0.07), dark)
	# Roof in bays, each a little lighter or darker, with the upper slope run out over the doors.
	var bays := 4 if fine else 5
	var bay := (length + 0.3) / bays
	for i in bays:
		var z := back - 0.15 + bay * (i + 0.5)
		var c := roof.darkened(0.1 * (i % 2))
		for sx in [-1.0, 1.0]:
			_slab(k, Vector2(sx * (hx - 0.02), eave - 0.22), Vector2(sx * knee.x, knee.y), z, bay, 0.09, c.darkened(0.1))
			_slab(k, Vector2(sx * (knee.x + 0.06), knee.y), Vector2(0, ridge + 0.03), z, bay, 0.09, c.lightened(0.05))
	if fine:
		# Skylights over the hall.
		var run := atan2(ridge + 0.03 - knee.y, knee.x + 0.06)
		for sx in [-1.0, 1.0]:
			for i in 2:
				var z := lerpf(back, front, 0.12 + 0.76 * i)
				var spot := Vector3(sx * 0.62, lerpf(ridge + 0.03, knee.y, 0.62 / (knee.x + 0.06)), z)
				var tilt := Basis(Vector3.BACK, -sx * run)
				k.box(Transform3D(tilt, spot + tilt.y * 0.06), Vector3(0.7, 0.08, 0.66), cream)
				panes.box(Transform3D(tilt, spot + tilt.y * 0.1), Vector3(0.56, 0.05, 0.52), Color.WHITE)
	var hood_end := hz - 0.42
	var hood_start := back + length + 0.15
	for sx in [-1.0, 1.0]:
		_slab(k, Vector2(sx * 0.72, lerpf(ridge + 0.03, knee.y, 0.72 / (knee.x + 0.06))), Vector2(0, ridge + 0.03), (hood_start + hood_end) * 0.5, hood_end - hood_start, 0.09, roof.lightened(0.02))
	k.block(Vector3(0, ridge + 0.07, (back - 0.15 + hood_end) * 0.5), Vector3(0.2, 0.1, hood_end - back + 0.2), roof.darkened(0.35))
	# The hoist: beam, wheel block, rope and its crate.
	var beam_y := ridge - 0.2
	k.block(Vector3(0, beam_y, (front + hood_end) * 0.5), Vector3(0.14, 0.16, hood_end - front - 0.06), dark)
	for sx in [-1.0, 1.0]:
		_beam(k, Vector3(sx * 0.1, beam_y - 0.6, front + 0.08), Vector3(sx * 0.42, beam_y - 0.02, hood_end - 0.1), 0.08, dark)
	var hang := Vector3(0, 0, hood_end - 0.2)
	k.block(hang + Vector3(0, beam_y - 0.16, 0), Vector3(0.16, 0.2, 0.2), iron)
	k.block(hang + Vector3(0, (beam_y + base + 1.5) * 0.5, 0), Vector3(0.045, beam_y - base - 1.5, 0.045), dark)
	_crate(k, hang + Vector3(0, base + 0.95, 0), 0.56, light, 0.35)
	# Loft hatch.
	k.block(Vector3(0, eave + 0.55, front + 0.075), Vector3(0.8, 0.72, 0.05), cream)
	if fine:
		panes.block(Vector3(0, eave + 0.55, front + 0.11), Vector3(0.62, 0.54, 0.04), Color.WHITE)
	else:
		k.block(Vector3(0, eave + 0.55, front + 0.1), Vector3(0.62, 0.54, 0.05), Pal.color("ink"))
	# Sliding doors, pushed open, on their rail.
	k.block(Vector3(0, eave - 0.05, front + 0.13), Vector3(w * 2.0 + 0.1, 0.09, 0.09), iron)
	for sx in [-1.0, 1.0]:
		var leaf := Vector3(sx * (door + 0.3), base + 0.88, front + 0.13)
		k.block(leaf, Vector3(0.66, 1.68, 0.08), roof.darkened(0.12))
		for dy in ([-0.78, 0.78] if fine else [-0.78, 0.0, 0.78]):
			k.block(leaf + Vector3(0, dy, 0.05), Vector3(0.66, 0.1, 0.05), cream)
		if fine:
			_beam(k, leaf + Vector3(-sx * 0.26, -0.72, 0.045), leaf + Vector3(sx * 0.26, 0.72, 0.045), 0.08, cream)
		else:
			_beam(k, leaf + Vector3(-0.26, -0.72, 0.045), leaf + Vector3(0.26, -0.06, 0.045), 0.07, cream)
			_beam(k, leaf + Vector3(-0.26, 0.72, 0.045), leaf + Vector3(0.26, 0.06, 0.045), 0.07, cream)
	# Goods in the doorway and on the dock.
	_crate(k, Vector3(-0.45, base, front - 0.55), 0.7, light.darkened(0.05), 0.0)
	_crate(k, Vector3(0.45, base, front - 0.75), 0.7, light, 0.0)
	var dock := front + 0.75
	_crate(k, Vector3(-hx + 0.5, base, dock), 0.66, light, 0.1)
	_crate(k, Vector3(-hx + 0.48, base + 0.66, dock), 0.5, light.darkened(0.1), -0.3)
	_barrel(k, Vector3(hx - 0.42, base, dock - 0.24), Pal.color("wood_light").darkened(0.12), iron)
	_barrel(k, Vector3(hx - 0.6, base, dock + 0.24), Pal.color("rust"), iron)
	var height := ridge + 0.15
	if fine:
		# Glazed lantern on the ridge.
		var at := Vector3(0, ridge, mid - 0.2)
		k.block(at + Vector3(0, 0.08, 0), Vector3(1.0, 0.3, 1.3), cream)
		panes.block(at + Vector3(0, 0.38, 0), Vector3(0.78, 0.32, 1.08), Color.WHITE)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				k.block(at + Vector3(sx * 0.4, 0.38, sz * 0.54), Vector3(0.09, 0.34, 0.09), cream)
		k.gable(Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(0, 0.7, 0)), Vector3(1.4, 0.32, 1.06), roof.darkened(0.12))
		height = ridge + 0.86
		# Lamps beside the doors.
		for sx in [-1.0, 1.0]:
			k.block(Vector3(sx * (w + 0.02), eave - 0.24, front + 0.2), Vector3(0.2, 0.06, 0.24), iron)
			glow.block(Vector3(sx * (w + 0.02), eave - 0.36, front + 0.2), Vector3(0.13, 0.18, 0.15), Pal.color("lamp_yellow"))
	else:
		_sacks(k, Vector3(-hx + 1.12, base, dock + 0.2))
	return {"height": height, "work": Vector3(0, base + 0.5, hz - 0.3)}

## The five-sided wall under the broken roof (facing = 1 front, -1 back).
static func _gable_end(k: MeshKit, z: float, facing: float, w: float, knee: Vector2, eave: float, ridge: float, color: Color) -> void:
	var p := [Vector3(-w, eave, 0), Vector3(w, eave, 0), Vector3(knee.x - 0.04, knee.y - 0.04, 0), Vector3(0, ridge - 0.04, 0), Vector3(-knee.x + 0.04, knee.y - 0.04, 0)]
	for side in [1.0, -1.0]:
		var xf := Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(0, 0, z + side * 0.06))
		for i in [1, 2, 3]:
			k._tri(xf, p[0], p[i], p[i + 1], color if side == facing else color.darkened(0.3))

## A roof slab from eave to ridge (points in the XY plane), `depth` long along Z.
static func _slab(k: MeshKit, a: Vector2, b: Vector2, z: float, depth: float, thick: float, color: Color) -> void:
	var lo := a if a.x < b.x else b
	var hi := b if a.x < b.x else a
	var d := hi - lo
	k.box(Transform3D(Basis(Vector3.BACK, d.angle()), Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z)), Vector3(d.length(), thick, depth), color)

## A square timber between two points.
static func _beam(k: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	k.box(Transform3D(Basis.looking_at(b - a, Vector3.UP), (a + b) * 0.5), Vector3(thick, thick, a.distance_to(b)), color)

## A crate standing on `at`, with a dark band round it.
static func _crate(k: MeshKit, at: Vector3, s: float, color: Color, yaw: float) -> void:
	k.block(at + Vector3(0, s * 0.5, 0), Vector3(s, s, s), color, yaw)
	k.block(at + Vector3(0, s * 0.5, 0), Vector3(s * 0.2, s + 0.04, s + 0.04), color.darkened(0.42), yaw)

static func _barrel(k: MeshKit, at: Vector3, color: Color, band: Color) -> void:
	k.post(at, 0.23, 0.62, color, 8)
	k.post(at + Vector3(0, 0.4, 0), 0.25, 0.08, band, 8)

static func _sacks(k: MeshKit, at: Vector3) -> void:
	var c: Color = Pal.color("cream").darkened(0.22)
	k.block(at + Vector3(-0.17, 0.15, 0), Vector3(0.34, 0.3, 0.46), c, 0.15)
	k.block(at + Vector3(0.2, 0.14, 0.04), Vector3(0.32, 0.28, 0.44), c.darkened(0.08), -0.2)
	k.block(at + Vector3(0.0, 0.4, 0.0), Vector3(0.46, 0.22, 0.32), c.lightened(0.05), 0.3)
