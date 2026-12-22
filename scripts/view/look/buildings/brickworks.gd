extends RefCounted
## BRICKWORKS: a fat bottle-shaped kiln with an arched glowing mouth, pale clay bricks drying on racks and red ones
## stacked for sale.  L1 a squat clay kiln, open racks under a strip of canvas and a clay heap.  L2 the full brick
## bottle with an iron band and a drying shed.  L3 a stone plinth, a taller banded bottle, a wider yard and lamps.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var rust: Color = Pal.color("rust")
	var stone: Color = Pal.color("concrete_light").darkened(0.32)
	var iron: Color = Pal.color("ink").lightened(0.08)
	var red: Color = Pal.color("housing_red")
	var brick := red.darkened(0.16)
	var clay := Color("#b08a63")
	# Yard.
	var ground := [Color("#7d5b40"), red.darkened(0.55), stone.darkened(0.1)][level - 1] as Color
	k.block(Vector3(0, 0.05, 0), Vector3(size.x - 0.1, 0.1, size.y - 0.1), ground)
	# The bottle kiln, back left.
	var r: float = [0.98, 1.06, 1.06][level - 1]
	var at := Vector3(-hx + 1.16, 0.1, -hz + 1.2)
	var y := at.y
	if level >= 3:
		_ring(k, at, y, 1.14, 1.12, 0.26, stone)
		y += 0.26
	var body := clay.darkened(0.2).lerp(brick, 0.45) if level == 1 else brick
	var drum: float = [0.75, 1.05, 1.1][level - 1]
	var belly: float = [0.85, 1.05, 1.15][level - 1]
	var neck: float = [0.55, 0.95, 1.35][level - 1]
	_ring(k, at, y, r, r * 0.98, drum, body)
	if level >= 2:
		_ring(k, at, y + drum - 0.1, r + 0.03, r + 0.03, 0.12, iron)
	y += drum
	_ring(k, at, y, r * 0.98, r * 0.7, belly * 0.5, body)
	_ring(k, at, y + belly * 0.5, r * 0.7, r * 0.42, belly * 0.5, body)
	if level >= 3:
		_ring(k, at, y + belly * 0.5 - 0.06, r * 0.7 + 0.06, r * 0.7 + 0.02, 0.1, iron)
	y += belly
	_ring(k, at, y, r * 0.42, r * 0.34, neck, body)
	y += neck
	_ring(k, at, y, r * 0.34 + 0.07, r * 0.34 + 0.1, 0.16, iron if level >= 2 else body.darkened(0.2))
	k.cylinder(Transform3D(Basis(), at + Vector3(0, y + 0.07, 0)), r * 0.26, r * 0.26, 0.02, Color("#1c1412"), 8)
	y += 0.18
	# Its arched mouth.
	var face := Vector3(at.x, 0.1, at.z + r + 0.02)
	var frame := stone if level >= 2 else body.lightened(0.1)
	k.block(face + Vector3(0, 0.34, 0), Vector3(0.96, 0.68, 0.4), frame)
	_disc(k, face + Vector3(0, 0.68, 0), 0.48, 0.36, frame, 8)
	glow.block(face + Vector3(0, 0.36, 0.21), Vector3(0.58, 0.64, 0.03), Color("#ff9a3c"))
	_disc(glow, face + Vector3(0, 0.68, 0.195), 0.285, 0.04, Color("#ff9a3c"), 8)
	glow.block(face + Vector3(0, 0.22, 0.235), Vector3(0.4, 0.34, 0.03), Color("#ffd76a"))
	# Drying racks along the right, wet bricks laid in rows.
	var mid := Vector3(hx - 0.68, 0.1, -0.55)
	var deep := 2.35
	for sx in [-0.52, 0.52]:
		for sz in ([-1.0, 1.0] if level >= 2 else [-1.0, 0.0, 1.0]):
			k.block(mid + Vector3(sx, 0.9 if level >= 2 else 0.6, sz * (deep * 0.5 - 0.07)), Vector3(0.1, 1.8 if level >= 2 else 1.2, 0.1), light)
	for s in 2:
		k.block(mid + Vector3(0, 0.36 + 0.46 * s, 0), Vector3(1.12, 0.06, deep), wood)
		for i in 5:
			if level >= 2 and i > 0 and i < 3:
				continue # hidden under the shed roof
			k.block(mid + Vector3(0, 0.48 + 0.46 * s, deep * 0.5 - 0.2 - 0.46 * i), Vector3(0.94, 0.16, 0.26), clay.lightened(0.06 * ((i + s) % 3)))
	if level == 1:
		for i in 3:
			k.box(Transform3D(Basis(Vector3.BACK, [0.45, 0.0, -0.45][i]), mid + Vector3(-0.42 + 0.42 * i, 1.32 + (0.09 if i == 1 else 0.0), -0.62)), Vector3(0.48, 0.05, 1.1), Color("#c9b27c").darkened(0.05 * (i % 2)))
	else:
		# The shed roof: rust tiles in two steps, falling to the right.
		var roof := Transform3D(Basis(Vector3.BACK, -0.32), mid + Vector3(0, 2.0, -0.12))
		k.box(roof, Vector3(1.32, 0.09, deep), rust)
		for i in 4:
			k.box(roof * Transform3D(Basis(), Vector3(0, 0.07, -deep * 0.5 + 0.1 + (deep - 0.2) / 3.0 * i)), Vector3(1.34, 0.07, 0.12), rust.darkened(0.22))
	# Bricks for sale, and what they are made of.
	_stack(k, Vector3(hx - 0.55, 0.1, hz - 0.5), [4, 5, 5][level - 1], red, dark)
	if level >= 2:
		_stack(k, Vector3(hx - 1.4, 0.1, hz - 0.5), 3, red.lerp(rust, 0.35), dark)
	if level < 3:
		k.cylinder(Transform3D(Basis(), Vector3(-hx + 0.55, 0.28, hz - 0.5)), 0.46, 0.12, 0.36, clay, 7)
		k.box(Transform3D(Basis(Vector3.BACK, -0.3), Vector3(-hx + 0.62, 0.7, hz - 0.5)), Vector3(0.06, 0.9, 0.06), light)
	else:
		_stack(k, Vector3(-hx + 0.5, 0.1, hz - 0.5), 1, red.darkened(0.12), dark)
		for x in [face.x - 0.72, face.x + 0.72]:
			k.block(Vector3(x, 0.75, face.z + 0.2), Vector3(0.09, 1.3, 0.09), iron)
			glow.block(Vector3(x, 1.5, face.z + 0.2), Vector3(0.18, 0.22, 0.18), Pal.color("lamp_yellow"))
			k.block(Vector3(x, 1.65, face.z + 0.2), Vector3(0.26, 0.06, 0.26), iron)
	return {"height": y, "smoke": Vector3(at.x, y + 0.1, at.z), "work": Vector3(at.x, 0.8, face.z + 0.45)}

## A round course of the kiln standing on height y.
static func _ring(k: MeshKit, at: Vector3, y: float, low: float, high: float, tall: float, color: Color) -> void:
	k.cylinder(Transform3D(Basis(), Vector3(at.x, y + tall * 0.5, at.z)), low, high, tall, color, 10)

## A round plate facing the front.
static func _disc(k: MeshKit, at: Vector3, radius: float, thick: float, color: Color, sides: int) -> void:
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at), radius, radius, thick, color, sides)

## Bricks on a pallet, every course laid across the one below.
static func _stack(k: MeshKit, at: Vector3, courses: int, color: Color, pallet: Color) -> void:
	k.block(at + Vector3(0, 0.04, 0), Vector3(0.74, 0.08, 0.74), pallet)
	for c in courses:
		for i in 3:
			var off := -0.225 + 0.225 * i
			var across := c % 2 == 0
			k.block(at + Vector3(off if across else 0.0, 0.17 + 0.175 * c, 0.0 if across else off), Vector3(0.2, 0.155, 0.66) if across else Vector3(0.66, 0.155, 0.2), color.darkened(0.09 * ((i + c) % 3)))
