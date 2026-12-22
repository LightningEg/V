extends RefCounted
## QUARRY: a rock face cut in steps, grass still on top, with sawn blocks at the front and a timber hoist over the pit.
##  L1 a bare cut and a three-legged hoist with a hand wheel.  L2 a deeper cut and a mast crane driven by a big
##  treadwheel.  L3 a taller braced crane, a roof over the wheel, a cart on rails and a lamp.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var iron: Color = Pal.color("ink").lightened(0.08)
	var rust: Color = Pal.color("rust")
	var rock: Color = Pal.color("concrete").darkened(0.38)
	var cut: Color = Color("#a3957c") # sawn faces are warm, the weathered rock is dark
	var grass: Color = Pal.color("olive_dark").lightened(0.02) # darker than the lawn, or the tops look cut away
	var rope := Color("#cbb27a")
	# Dusty pit floor.
	k.block(Vector3(0, 0.04, 0), Vector3(size.x - 0.06, 0.08, size.y - 0.06), Color("#8d7a5e"))
	# The rock face round the back and the left: rough outside, sawn steps inside.
	var up: float = [0.0, 0.3, 0.55][level - 1]
	_rock(k, Vector3(-0.72, 0, -hz + 0.66), Vector2(1.1, 0.64), 1.7 + up, rock, grass, 1.05)
	_rock(k, Vector3(0.62, 0, -hz + 0.6), Vector2(0.86, 0.58), 1.15 + up, rock.darkened(0.08), grass.darkened(0.1), 0.0)
	_rock(k, Vector3(hx - 0.52, 0, -hz + 0.62), Vector2(0.5, 0.56), 0.62 + up * 0.5, rock.lightened(0.05), grass, 0.4)
	_rock(k, Vector3(-hx + 0.5, 0, -0.1), Vector2(0.48, 0.92), 0.95 + up * 0.5, rock.darkened(0.05), grass.lightened(0.04), 0.0)
	k.block(Vector3(-0.45, 0.55, -0.55), Vector3(1.25, 1.02, 0.75), cut)
	k.block(Vector3(0.35, 0.33, -0.42), Vector3(0.75, 0.58, 0.7), cut.lightened(0.08))
	k.block(Vector3(-0.68, 0.28, 0.08), Vector3(0.72, 0.48, 0.62), cut.darkened(0.07))
	if level >= 2:
		k.block(Vector3(-0.6, 1.3, -0.72), Vector3(0.8, 0.52, 0.5), cut.lightened(0.05))
	# Saw lines in the big step.
	for i in 3:
		k.block(Vector3(-0.85 + 0.4 * i, 0.72, -0.165), Vector3(0.04, 0.56, 0.03), rock.darkened(0.35))
	# Blocks ready to go.
	var yard := Vector3(-hx + 0.8, 0.08, hz - 0.52)
	if level < 3:
		for i in 3:
			k.block(yard + Vector3(-0.42 + 0.42 * i, 0.05, 0), Vector3(0.1, 0.1, 0.8), dark)
	else:
		# The blocks ride a low cart on rails along the front.
		for sz in [-0.26, 0.26]:
			k.block(Vector3(-0.1, 0.11, yard.z + sz), Vector3(size.x - 0.3, 0.06, 0.07), iron)
		for i in 4:
			k.block(Vector3(-hx + 0.4 + 0.95 * i, 0.09, yard.z), Vector3(0.12, 0.04, 0.8), dark)
		yard.y += 0.24
		k.block(yard + Vector3(0, 0.03, 0), Vector3(1.36, 0.12, 0.7), rust.darkened(0.15))
		for sx in [-0.42, 0.42]:
			k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), yard + Vector3(sx, -0.03, 0)), 0.15, 0.15, 0.62, iron, 7)
	k.block(yard + Vector3(-0.33, 0.31, 0), Vector3(0.56, 0.4, 0.6), cut.lightened(0.12))
	k.block(yard + Vector3(0.3, 0.31, 0.02), Vector3(0.56, 0.4, 0.6), cut)
	if level >= 2:
		k.block(yard + Vector3(0.0, 0.71, 0), Vector3(0.56, 0.38, 0.56), cut.lightened(0.06), 0.12)
	var info := {}
	var hook := Vector3.ZERO
	var top := 0.0
	var wheel := MeshKit.new()
	if level == 1:
		# Three legs, a pulley and a hand wheel on the right leg.
		var apex := Vector3(0.62, 3.0, 0.3)
		for foot in [Vector3(hx - 0.2, 0.05, -0.35), Vector3(-0.25, 0.05, 0.72), Vector3(hx - 0.35, 0.05, hz - 0.3)]:
			_beam(k, foot, apex + (apex - foot).normalized() * 0.3, 0.13, light)
		k.block(apex + Vector3(0, -0.05, 0), Vector3(0.24, 0.2, 0.24), rope)
		hook = apex + Vector3(0, -0.2, 0)
		top = 3.35
		var hub := Vector3(hx - 0.3, 0.95, 0.42)
		_beam(k, hub, apex + Vector3(0, -0.25, 0), 0.035, rope)
		k.block(Vector3(hub.x, 0.5, 0.42), Vector3(0.12, 0.95, 0.12), wood)
		_wheel(wheel, 0.42, 0.12, 8, wood, dark, false)
		info["spin"] = {"kit": wheel, "at": hub + Vector3(0, 0, 0.14), "axis": Vector3(0, 0, 1), "speed": 1.6}
	else:
		# Mast crane: mast at the right, arm reaching over the pit, treadwheel in front of the mast.
		var tall := 3.1 if level == 2 else 3.65
		var foot := Vector3(hx - 0.55, 0.0, -0.25)
		var head := foot + Vector3(0, tall, 0)
		var tip := Vector3(-0.3, tall + 0.55, 0.62)
		k.block(foot + Vector3(0, tall * 0.5, 0), Vector3(0.2, tall, 0.2), light)
		for far in [Vector3(hx - 0.12, 0.05, -1.0), Vector3(0.75, 0.05, -0.5), Vector3(hx - 0.12, 0.05, 0.3)]:
			_beam(k, far, foot + Vector3(0, 1.9, 0), 0.11, wood)
		_beam(k, foot + Vector3(0.0, tall - 0.55, 0) + (foot + Vector3(0, tall - 0.55, 0) - tip).normalized() * 0.35, tip, 0.17, light)
		_beam(k, foot + Vector3(0, tall - 1.4, 0), (foot + Vector3(0, tall - 0.55, 0)).lerp(tip, 0.5), 0.11, wood)
		k.block(head, Vector3(0.3, 0.14, 0.3), iron)
		_beam(k, head, tip, 0.04, rope)
		hook = tip + Vector3(0, -0.08, 0)
		top = tip.y + 0.15
		k.block(tip, Vector3(0.24, 0.24, 0.24), iron)
		var hub := Vector3(hx - 0.88, 0.98, 0.62)
		_wheel(wheel, 0.82, 0.4, 10, light, wood, true)
		k.block(hub + Vector3(0, -0.46, -0.33), Vector3(0.16, 1.02, 0.12), dark)
		k.block(hub + Vector3(0, -0.46, 0.33), Vector3(0.16, 1.02, 0.12), dark)
		k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub), 0.08, 0.08, 0.84, iron, 6)
		_beam(k, hub + Vector3(0, 0.05, -0.36), head, 0.035, rope)
		info["spin"] = {"kit": wheel, "at": hub, "axis": Vector3(0, 0, 1), "speed": 0.9}
	# Rope and the block on its way up.
	var load_y: float = [1.55, 2.3, 2.6][level - 1]
	k.block(Vector3(hook.x, (hook.y + load_y + 0.3) * 0.5, hook.z), Vector3(0.04, hook.y - load_y - 0.3, 0.04), rope)
	k.block(Vector3(hook.x, load_y, hook.z), Vector3(0.56, 0.4, 0.46), cut.lightened(0.1), 0.25)
	k.block(Vector3(hook.x, load_y, hook.z), Vector3(0.1, 0.46, 0.5), rope, 0.25)
	if level >= 3:
		# A narrow rust roof keeps the wheel dry; a lamp on the mast for the late shift.
		var ridge := Vector3(hx - 0.9, 2.2, 0.62)
		for sx in [-0.86, 0.8]:
			k.block(Vector3(ridge.x + sx, 1.05, ridge.z - 0.31 * signf(sx)), Vector3(0.1, 2.0, 0.1), dark) # clear of the turning wheel
		k.gable(Transform3D(Basis(), ridge), Vector3(1.86, 0.36, 0.86), rust)
		k.block(ridge + Vector3(0, 0.18, 0), Vector3(1.88, 0.07, 0.13), rust.darkened(0.25))
		glow.block(Vector3(hx - 0.55, 2.75, -0.08), Vector3(0.18, 0.2, 0.14), Pal.color("lamp_yellow"))
	info["height"] = top
	info["work"] = Vector3(-0.45, 0.55, 0.62)
	return info

## A piece of the rock face: wide, many-sided, stepped back half-way up, grass on top. `half` = half its width and depth.
static func _rock(k: MeshKit, at: Vector3, half: Vector2, tall: float, color: Color, grass: Color, turn: float) -> void:
	var wide := Basis.from_scale(Vector3(half.x, 1.0, half.y))
	var b := wide * Basis(Vector3.UP, turn)
	k.cylinder(Transform3D(b, at + Vector3(0, tall * 0.29, 0)), 1.0, 0.92, tall * 0.58, color, 6)
	var back := at + Vector3(-0.08 if at.x < 0.0 else 0.1, 0, -0.04)
	k.cylinder(Transform3D(b * Basis(Vector3.UP, 0.55), back + Vector3(0, tall * 0.76, 0)), 0.84, 0.66, tall * 0.48, color.lightened(0.08), 6)
	k.cylinder(Transform3D(b * Basis(Vector3.UP, 0.55), back + Vector3(0, tall + 0.05, 0)), 0.75, 0.56, 0.14, grass, 6)
	if half.y < 0.6 and half.x < 0.6:
		return
	# A tuft of grass where the lower step juts out.
	k.cylinder(Transform3D(b * Basis(Vector3.UP, 1.3), at + Vector3(half.x * 0.5, tall * 0.58 + 0.03, half.y * 0.25)), 0.42, 0.3, 0.1, grass.darkened(0.12), 5)

## A square beam from a to b.
static func _beam(k: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var d := b - a
	k.box(Transform3D(Basis.looking_at(d, Vector3.RIGHT if absf(d.normalized().y) > 0.95 else Vector3.UP), (a + b) * 0.5), Vector3(thick, thick, d.length()), color)

## A wheel round its own origin, turning about Z: rim, spokes and (for walking in) treads.
static func _wheel(k: MeshKit, radius: float, wide: float, parts: int, rim: Color, spoke: Color, treads: bool) -> void:
	var piece := TAU * radius / parts * 1.04
	for i in parts:
		var b := Basis(Vector3.BACK, TAU * i / parts)
		k.box(Transform3D(b, b * Vector3(0, radius - 0.06, 0)), Vector3(piece, 0.09, wide), rim.darkened(0.1 * (i % 2)))
	for i in (4 if treads else 3):
		var b := Basis(Vector3.BACK, PI * i / (4 if treads else 3))
		for z in ([-wide * 0.5 + 0.03, wide * 0.5 - 0.03] if treads else [0.0]):
			k.box(Transform3D(b, Vector3(0, 0, z + 0.004 * i)), Vector3(0.08, radius * 2.0 - 0.18, 0.06), spoke)
