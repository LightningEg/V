extends RefCounted
## BARRACKS: a long round-backed hut in olive, its short end to the front, with a drill yard along one side:
## camp beds in the open, a straw training dummy and a tall flag.
##  L1 a long canvas tent, open at the front.  L2 the ribbed round roof with a plank front, a stove pipe and roof lights.
##  L3 a stone footing and cream front, ridge vents, sandbags, lamps and a longer flag.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var olive: Color = Pal.color("military_olive").darkened(0.18)
	var stone: Color = Pal.color("concrete_light").darkened(0.22)
	var sand := Color("#a8905f")
	# The hut fills the left of the plot, the yard the right.
	var half := 1.2
	var cx := -hx + half + 0.05
	var back := -hz + 0.1
	var front := hz - 1.15
	var mid := (back + front) * 0.5
	var long := front - back
	var out := {}
	k.block(Vector3(hx - 0.6, 0.03, 0), Vector3(1.15, 0.06, size.y - 0.1), sand.darkened(0.12))
	if level == 1:
		var rise := 2.15
		k.block(Vector3(cx, 0.05, mid), Vector3(half * 2.0 - 0.2, 0.1, long), wood.darkened(0.1))
		var slope := atan2(rise, half)
		var run := sqrt(rise * rise + half * half)
		var canvas: Color = Pal.color("military_olive").lightened(0.2)
		for sx in [-1.0, 1.0]:
			for i in 3:
				var part := long / 3.0
				k.box(Transform3D(Basis(Vector3.BACK, -sx * slope), Vector3(cx + sx * half * 0.5, rise * 0.5 + 0.05, back + part * (i + 0.5))), Vector3(run, 0.06, part), canvas.darkened(0.2 * (i % 2)))
			# Ropes and pegs.
			for z in [back + 0.4, front - 0.2]:
				k.block(Vector3(cx + sx * (half + 0.0), 0.08, z), Vector3(0.09, 0.16, 0.09), light)
		k.gable(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(cx, rise * 0.5, back + 0.1)), Vector3(0.06, rise - 0.12, half * 2.0 - 0.2), canvas.darkened(0.1))
		k.block(Vector3(cx, rise + 0.08, mid), Vector3(0.09, 0.09, long + 0.12), light)
		k.post(Vector3(cx, 0, front - 0.03), 0.06, rise + 0.3, light)
		k.post(Vector3(cx, 0, back + 0.03), 0.06, rise + 0.3, light)
		_bed(k, Vector3(cx - 0.55, 0.06, front + 0.1), olive, false)
		_bed(k, Vector3(cx + 0.55, 0.06, front + 0.1), Pal.color("rust"), false)
		out["height"] = rise + 0.4
		# A seat of logs and a kit chest in the yard.
		for z in [-0.2, 0.12]:
			k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(hx - 0.36 - z * 0.9, 0.17, -0.35)), 0.14, 0.14, 1.1, wood, 6)
		k.block(Vector3(hx - 0.5, 0.26, -1.75), Vector3(0.6, 0.42, 0.9), light)
		k.block(Vector3(hx - 0.5, 0.51, -1.75), Vector3(0.66, 0.1, 0.96), olive)
	else:
		var foot := 0.55
		var rise := 1.75
		var plank := light if level == 2 else Pal.color("cream").darkened(0.2)
		k.block(Vector3(cx, foot * 0.5, mid), Vector3(half * 2.0 - 0.06, foot, long - 0.2), stone if level >= 3 else wood)
		_vault(k, cx, foot, half, rise, back, front, 0.1, olive)
		var ribs := 4
		for i in ribs + 1:
			var z := lerpf(back + 0.08, front - 0.08, float(i) / ribs)
			_vault(k, cx, foot, half + 0.05, rise + 0.05, z - 0.07, z + 0.07, 0.1, olive.darkened(0.3))
		_arch_wall(k, cx, foot, half - 0.09, rise - 0.09, front - 0.16, 1.0, plank)
		_arch_wall(k, cx, foot, half - 0.09, rise - 0.09, back + 0.16, -1.0, plank.darkened(0.1))
		# Door, step and two windows at the front.
		k.block(Vector3(cx, 0.86, front - 0.13), Vector3(0.78, 1.6, 0.08), dark)
		k.block(Vector3(cx, 0.84, front - 0.07), Vector3(0.6, 1.44, 0.06), Pal.color("rust"))
		k.block(Vector3(cx, 0.08, front + 0.12), Vector3(1.0, 0.16, 0.5), stone)
		for sx in [-1.0, 1.0]:
			k.block(Vector3(cx + sx * 0.72, 1.1, front - 0.13), Vector3(0.4, 0.46, 0.06), dark)
			panes.block(Vector3(cx + sx * 0.72, 1.1, front - 0.09), Vector3(0.3, 0.36, 0.03), Color.WHITE)
			# Roof lights between the ribs.
			for i in [0, 2]:
				var z := lerpf(back + 0.08, front - 0.08, (i + 0.5) / ribs)
				var a: float = PI * 0.5 - sx * 0.72
				var at := Vector3(cx + cos(a) * half, foot + sin(a) * rise, z)
				var turn := Basis(Vector3.BACK, -sx * 0.86)
				k.box(Transform3D(turn, at), Vector3(0.6, 0.12, 0.62), dark)
				panes.box(Transform3D(turn, at + turn.y * 0.07), Vector3(0.46, 0.03, 0.48), Color.WHITE)
		# Stove pipe.
		var pipe := Vector3(cx - 0.35, foot + rise - 0.25, back + 0.95)
		k.post(pipe, 0.11, 1.1, Pal.color("concrete_dark"))
		k.cylinder(Transform3D(Basis(), pipe + Vector3(0, 1.17, 0)), 0.2, 0.05, 0.16, Pal.color("concrete_dark").darkened(0.2), 6)
		out["smoke"] = pipe + Vector3(0, 1.4, 0)
		out["height"] = foot + rise + 0.95
		_bed(k, Vector3(hx - 0.52, 0.06, -hz + 0.95), Pal.color("rust"), true)
		_bed(k, Vector3(hx - 0.52, 0.06, -0.15), olive, true)
	# The training dummy: straw on a post, arms out, a helmet on top.
	var dummy := Vector3(hx - 0.68, 0.0, hz - 0.72)
	var straw := Color("#c79f4c")
	k.block(dummy + Vector3(0, 0.1, 0), Vector3(0.5, 0.12, 0.5), dark)
	k.post(dummy, 0.07, 1.5, wood)
	k.cylinder(Transform3D(Basis(), dummy + Vector3(0, 1.02, 0)), 0.2, 0.29, 0.66, straw, 7)
	k.log_x(dummy + Vector3(0, 1.2, 0), 0.08, 1.05, wood)
	k.block(dummy + Vector3(0, 1.5, 0), Vector3(0.28, 0.28, 0.28), straw.lightened(0.08))
	k.cylinder(Transform3D(Basis(), dummy + Vector3(0, 1.7, 0)), 0.23, 0.1, 0.18, Pal.color("concrete"), 7)
	k.block(dummy + Vector3(0, 1.05, 0.27), Vector3(0.26, 0.26, 0.05), Pal.color("housing_red"))
	# The flag.
	var pole := Vector3(hx - 0.22, 0, hz - 1.75)
	var tall := 3.5 + 0.35 * (level - 1)
	k.block(pole + Vector3(0, 0.12, 0), Vector3(0.34, 0.24, 0.34), stone)
	k.post(pole, 0.055, tall, light)
	k.cylinder(Transform3D(Basis(), pole + Vector3(0, tall + 0.06, 0)), 0.09, 0.05, 0.12, Pal.color("lamp_yellow").darkened(0.15), 6)
	var wide := 1.0 + 0.15 * (level - 1)
	# Two bands, bent once by the wind; the lower band is shorter.
	var gold: Color = Pal.color("lamp_yellow").darkened(0.2)
	var red: Color = Pal.color("housing_red")
	k.block(pole + Vector3(-wide * 0.25 - 0.04, tall - 0.3, 0.03), Vector3(wide * 0.5, 0.36, 0.05), red, 0.16)
	k.block(pole + Vector3(-wide * 0.74 - 0.03, tall - 0.33, 0.03), Vector3(wide * 0.5, 0.34, 0.05), red.darkened(0.12), -0.18)
	k.block(pole + Vector3(-wide * 0.25 - 0.04, tall - 0.62, 0.03), Vector3(wide * 0.5, 0.28, 0.05), gold, 0.16)
	k.block(pole + Vector3(-wide * 0.62 - 0.03, tall - 0.64, 0.05), Vector3(wide * 0.26, 0.27, 0.05), gold.darkened(0.12), -0.18)
	if level >= 3:
		# A low wall of sandbags to the left of the door, and vents along the ridge.
		for i in 4:
			var row := i / 3
			k.block(Vector3(cx - 0.8, 0.12 + 0.2 * row, front + 0.2 + 0.31 * row + 0.31 * (i % 3)), Vector3(0.36, 0.21, 0.3), sand.lightened(0.08 * (i % 2)), 0.08 * (i % 2))
		for i in 2:
			k.block(Vector3(cx, 2.36, lerpf(back, front, 0.5 + 0.25 * i)), Vector3(0.4, 0.26, 0.62), Pal.color("concrete"))
			k.block(Vector3(cx, 2.51, lerpf(back, front, 0.5 + 0.25 * i)), Vector3(0.56, 0.07, 0.76), Pal.color("concrete_dark"))
		for sx in [-1.0, 1.0]:
			glow.block(Vector3(cx + sx * 0.5, 1.72, front - 0.02), Vector3(0.13, 0.18, 0.13), Color("#ffc65c"))
	out["work"] = dummy + Vector3(0, 1.0, 0.5)
	return out

## A camp bed: a frame, a blanket and a pillow; its head at the back.
static func _bed(k: MeshKit, at: Vector3, blanket: Color, bunk: bool) -> void:
	var wood: Color = Pal.color("wood_dark")
	var linen := Color("#c9bfa6")
	k.block(at + Vector3(0, 0.27, 0), Vector3(0.78, 0.1, 1.52), wood)
	for sz in [-0.7, 0.7]:
		k.block(at + Vector3(0, 0.2, sz), Vector3(0.8, 0.4, 0.09), wood)
	k.block(at + Vector3(0, 0.36, -0.1), Vector3(0.66, 0.12, 1.24), linen)
	k.block(at + Vector3(0, 0.39, 0.17), Vector3(0.72, 0.13, 0.86), blanket)
	k.block(at + Vector3(0, 0.46, -0.5), Vector3(0.46, 0.12, 0.26), linen.lightened(0.15))
	if bunk:
		k.block(at + Vector3(0, 0.36, -0.7), Vector3(0.8, 0.7, 0.08), wood)

const ARC := 8

static func _arc(cx: float, y: float, rx: float, ry: float, i: int, z: float) -> Vector3:
	var a := PI * i / ARC
	return Vector3(cx + cos(a) * rx, y + sin(a) * ry, z)

## A round roof with real thickness `t`, running along Z.
static func _vault(k: MeshKit, cx: float, y: float, rx: float, ry: float, z0: float, z1: float, t: float, color: Color) -> void:
	var xf := Transform3D.IDENTITY
	for i in ARC:
		var o0 := _arc(cx, y, rx, ry, i, z1)
		var o1 := _arc(cx, y, rx, ry, i + 1, z1)
		var n0 := _arc(cx, y, rx - t, ry - t, i, z1)
		var n1 := _arc(cx, y, rx - t, ry - t, i + 1, z1)
		var dz := Vector3(0, 0, z0 - z1)
		k._quad(xf, o0, o0 + dz, o1 + dz, o1, color)
		k._quad(xf, o0, o1, n1, n0, color.darkened(0.3))
		k._quad(xf, o1 + dz, o0 + dz, n0 + dz, n1 + dz, color.darkened(0.3))
	k.count += 1

## The end wall under a round roof, facing +Z (side 1) or -Z (side -1).
static func _arch_wall(k: MeshKit, cx: float, y: float, rx: float, ry: float, z: float, side: float, color: Color) -> void:
	for i in ARC:
		var p0 := _arc(cx, y, rx, ry, i, z)
		var p1 := _arc(cx, y, rx, ry, i + 1, z)
		var c := Vector3(cx, y, z)
		if side > 0.0:
			k._tri(Transform3D.IDENTITY, c, p0, p1, color)
		else:
			k._tri(Transform3D.IDENTITY, c, p1, p0, color)
	k.count += 1
