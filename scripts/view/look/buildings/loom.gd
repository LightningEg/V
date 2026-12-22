extends RefCounted
## LOOM: a man-high weaving frame leans in the yard, half warp threads, half finished striped cloth; behind it a mill
## with a saw-tooth roof.
##  L1 the frame, a canvas canopy on posts and thread cones.  L2 a plank mill with two roof teeth and a warping reel
##  that turns while the loom works.  L3 three teeth with glass, plaster on a stone base, a wider frame, a lamp.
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
	var teal: Color = Pal.color("water").darkened(0.18)
	var red: Color = Pal.color("housing_red")
	var yellow: Color = Pal.color("lamp_yellow").darkened(0.2)
	var dyes := [teal, yellow, red, cream, Pal.color("sage")]
	k.block(Vector3(0, 0.05, 0), Vector3(size.x - 0.1, 0.1, size.y - 0.1), stone if level >= 3 else dark.lightened(0.08))
	# The mill along the back.
	var back := -hz + 0.12
	var front := -0.2
	var mid := (back + front) * 0.5
	var deep := front - back
	var wide := size.x - 0.3
	var wall := 1.35 + 0.15 * level
	var high := wall
	if level == 1:
		for sx in [-1.0, 1.0]:
			k.post(Vector3(sx * (wide * 0.5 - 0.1), 0.1, back + 0.1), 0.08, 1.86, light)
			k.post(Vector3(sx * (wide * 0.5 - 0.1), 0.1, front - 0.05), 0.08, 1.36, light)
		k.block(Vector3(0, 0.55, back + 0.08), Vector3(wide - 0.2, 0.9, 0.08), wood)
		# Canvas in four lengths, sewn from left-over cloth.
		var slope := atan2(0.55, deep)
		for i in 4:
			k.box(Transform3D(Basis(Vector3.RIGHT, slope), Vector3(wide * (-0.375 + 0.25 * i), 1.78, mid)),
				Vector3(wide * 0.25, 0.06, deep + 0.3), Color("#c9b27c") if i % 2 == 0 else rust.darkened(0.1))
		high = 2.15
	else:
		k.block(Vector3(0, 0.1 + wall * 0.5, mid), Vector3(wide, wall, deep), cream if level >= 3 else wood)
		k.block(Vector3(0, 0.3, mid), Vector3(wide + 0.08, 0.42, deep + 0.08), stone.darkened(0.1) if level >= 3 else dark)
		for sx in [-1.0, 1.0]:
			k.block(Vector3(sx * wide * 0.5, 0.1 + wall * 0.5, front), Vector3(0.14, wall - 0.04, 0.14), dark)
		var teeth := level
		var rise := 0.85
		var step := wide / teeth
		for i in teeth:
			_tooth(k, panes, Vector3(-wide * 0.5 + step * i, wall + 0.1, mid), step, rise, deep, rust, cream if level >= 3 else wood, dark)
		high = wall + rise + 0.2
		# The back: posts between the bays, at level 3 a window in each.
		for i in teeth + 1:
			k.block(Vector3(-wide * 0.5 + step * i, 0.1 + wall * 0.5, back - 0.01), Vector3(0.12, wall, 0.1), dark)
		for i in teeth:
			var x := -wide * 0.5 + step * (i + 0.5)
			k.block(Vector3(x, 1.1, back - 0.01), Vector3(0.62, 0.6, 0.06), dark)
			panes.block(Vector3(x, 1.1, back - 0.05), Vector3(0.48, 0.46, 0.03), Color.WHITE)
		# A door and a window beside the frame.
		k.block(Vector3(1.22, 0.75, front + 0.03), Vector3(0.62, 1.25, 0.08), dark)
		k.block(Vector3(1.22, 0.73, front + 0.06), Vector3(0.48, 1.12, 0.06), teal.darkened(0.25))
	# The great frame.
	var w := 1.75 + 0.15 * level
	var at_x := -hx + 0.22 + w * 0.5
	var low := Vector3(at_x, 0.5, hz - 0.42)
	var top := Vector3(at_x, 2.15 + 0.3 * level, 0.22)
	var dir := (top - low).normalized()
	var long := low.distance_to(top)
	var lean := Basis(Vector3.RIGHT, dir, Vector3.RIGHT.cross(dir))
	for sx in [-1.0, 1.0]:
		var side := Vector3(sx * (w * 0.5 + 0.02), 0, 0)
		k.box(Transform3D(lean, (low + top) * 0.5 + side), Vector3(0.14, long + 0.5, 0.16), light)
		k.block(Vector3(side.x + at_x, (top.y - 0.1) * 0.5 + 0.05, top.z - 0.06), Vector3(0.12, top.y - 0.1, 0.12), wood)
		k.block(Vector3(side.x + at_x, 0.42, (low.z + top.z) * 0.5), Vector3(0.1, 0.12, low.z - top.z), wood)
	k.log_x(top, 0.17, w - 0.12, cream)                # threads still to be woven
	k.log_x(low, 0.19, w - 0.12, teal)                 # finished cloth
	k.box(Transform3D(lean, top + dir * 0.27), Vector3(w + 0.36, 0.13, 0.2), dark)
	# Woven part: bands of colour; above it the bare warp.
	var bands := [[teal, 0.24], [yellow, 0.07], [cream, 0.2], [red, 0.07], [cream, 0.07], [red, 0.07], [cream, 0.14], [yellow, 0.07]]
	var woven := long * 0.58
	var y := 0.0
	for band in bands:
		var h: float = woven * band[1]
		k.box(Transform3D(lean, low + dir * (y + h * 0.5) + lean.z * 0.05), Vector3(w - 0.2, h, 0.05), band[0])
		y += h
	for i in 7:
		k.box(Transform3D(lean, low + dir * (woven + (long - woven) * 0.5) + lean.z * 0.05 + Vector3((w - 0.32) * (i / 6.0 - 0.5), 0, 0)),
			Vector3(0.07, long - woven, 0.035), cream)
	k.box(Transform3D(lean, low + dir * (woven + 0.02) + lean.z * 0.1), Vector3(w + 0.3, 0.15, 0.12), dark)
	k.box(Transform3D(lean, low + dir * (woven + 0.38) + lean.z * 0.1), Vector3(w + 0.1, 0.08, 0.1), wood)
	# The goods at the right front: cones of thread over rolls of cloth.
	var bar := Vector3(hx - 0.62, 0.0, hz - 0.5)
	k.block(bar + Vector3(0, 0.62, -0.12), Vector3(1.0, 0.08, 0.42), light)
	for sx in [-0.44, 0.44]:
		k.block(bar + Vector3(sx, 0.34, -0.12), Vector3(0.08, 0.5, 0.36), wood)
	for i in 3:
		k.cylinder(Transform3D(Basis(), bar + Vector3(-0.32 + 0.32 * i, 0.89, -0.12)), 0.15, 0.05, 0.46, dyes[i], 6)
	k.log_x(bar + Vector3(0, 0.26, 0.24), 0.16, 0.95, red)
	if level >= 2:
		k.log_x(bar + Vector3(0, 0.26, -0.1), 0.16, 0.9, yellow)
	var info := {"height": maxf(high, top.y + 0.45), "work": low + Vector3(0, 0.45, 0.1)}
	if level == 1:
		for i in 3:
			k.log_x(Vector3(hx - 0.62, 0.28 if i < 2 else 0.56, 0.2 + 0.36 * i if i < 2 else 0.38), 0.18, 1.0, dyes[i])
	else:
		# The warping reel: a drum wound with thread between two stands.
		var hub := Vector3(hx - 0.62, 1.0, 0.5)
		for sx in [-0.48, 0.48]:
			k.block(hub + Vector3(sx, -0.42, 0), Vector3(0.08, 1.02, 0.2), wood)
		var reel := MeshKit.new()
		reel.log_x(Vector3.ZERO, 0.06, 0.94, dark)
		for i in 6:
			var turn := Basis(Vector3.RIGHT, TAU * i / 6.0)
			reel.box(Transform3D(turn, turn * Vector3(0, 0.3, 0)), Vector3(0.72, 0.1, 0.33), teal if i % 2 == 0 else cream)
		for sx in [-0.39, 0.39]:
			reel.log_x(Vector3(sx, 0, 0), 0.45, 0.07, light)
		info["spin"] = {"kit": reel, "at": hub, "axis": Vector3.RIGHT, "speed": 1.6}
	if level >= 3:
		k.block(Vector3(1.6, 1.68, front + 0.12), Vector3(0.08, 0.08, 0.3), dark)
		glow.block(Vector3(1.6, 1.52, front + 0.22), Vector3(0.16, 0.22, 0.16), Color("#ffcf6b"))
	return info

## One tooth of the mill roof: a slope rising to the right, ending in an upright band of glass.
static func _tooth(k: MeshKit, panes: MeshKit, at: Vector3, w: float, rise: float, deep: float, roof: Color, wall: Color, frame: Color) -> void:
	var z := deep * 0.5
	var xf := Transform3D(Basis(), at)
	var r := w - 0.1
	k._tri(xf, Vector3(0, 0, z), Vector3(r, 0, z), Vector3(r, rise, z), wall)
	k._tri(xf, Vector3(r, 0, -z), Vector3(0, 0, -z), Vector3(r, rise, -z), wall)
	k._quad(xf, Vector3(r, 0, z), Vector3(r, 0, -z), Vector3(r, rise, -z), Vector3(r, rise, z), frame)
	k.count += 1
	panes.block(at + Vector3(r + 0.02, rise * 0.55, 0), Vector3(0.03, rise * 0.55, deep - 0.3), Color.WHITE)
	var angle := atan2(rise, r)
	var tilt := Basis(Vector3.BACK, angle)
	k.box(Transform3D(tilt, at + Vector3(r * 0.5, rise * 0.5, 0) + tilt.y * 0.05), Vector3(Vector2(r, rise).length() + 0.12, 0.1, deep + 0.24), roof)
	k.block(at + Vector3(r + 0.01, rise + 0.07, 0), Vector3(0.16, 0.12, deep + 0.28), roof.darkened(0.25))
	# A round-topped light in the front of the tooth.
	k.block(at + Vector3(r * 0.72, rise * 0.3, z + 0.01), Vector3(r * 0.36, rise * 0.46, 0.05), frame)
	panes.block(at + Vector3(r * 0.72, rise * 0.3, z + 0.045), Vector3(r * 0.27, rise * 0.34, 0.03), Color.WHITE)
