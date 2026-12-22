extends RefCounted
## FIRE TOWER: a stout stove of a tower with a ring of nozzles round its head and its fuel barrels beside it. The
## flames are drawn by arms_fx.gd when it burns ("nozzle" = how high they start).
##  L1 a brick oven with an iron bowl of embers.  L2 taller, an iron burner ring under a hood.  L3 concrete and steel,
##  two rings, big tanks and red bands.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const HEAD := [1.75, 2.15, 2.6]
const BRICK := Color("#9c5440")
const IRON := Color("#3f4345")
const HOT := Color("#ff8a2e")
const TANK := Color("#c2432f")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, _size: Vector2) -> Dictionary:
	var head: float = HEAD[level - 1]
	var stone: Color = Pal.color("concrete_light").darkened(0.15)
	var steel: Color = Pal.color("storage_bluegrey")
	match level:
		1:
			_drum(k, 0.0, 0.26, 0.74, 0.72, stone, 8)
			_drum(k, 0.26, head - 0.42, 0.62, 0.47, BRICK, 8)
			_drum(k, 0.9, 0.12, 0.6, 0.58, IRON, 8)
			_door(k, glow, 0.62, 0.34)
			_barrel(k, Vector3(0.62, 0, 0.42), 0.19, 0.58, TANK)
			_pipe(k, Vector3(0.62, 0.55, 0.42), Vector3(0.4, head - 0.12, 0.26))
		2:
			_drum(k, 0.0, 0.3, 0.8, 0.77, stone, 8)
			_drum(k, 0.3, head - 0.45, 0.6, 0.5, BRICK, 8)
			for i in 2:
				_drum(k, 0.8 + 0.62 * i, 0.12, 0.61 - 0.03 * i, 0.61 - 0.03 * i, IRON, 8)
			_door(k, glow, 0.68, 0.36)
			_barrel(k, Vector3(0.64, 0, 0.44), 0.2, 0.62, TANK)
			_barrel(k, Vector3(-0.64, 0, 0.44), 0.2, 0.62, TANK.darkened(0.12))
			_pipe(k, Vector3(0.64, 0.6, 0.44), Vector3(0.42, head - 0.1, 0.28))
			_pipe(k, Vector3(-0.64, 0.6, 0.44), Vector3(-0.42, head - 0.1, 0.28))
		_:
			k.block(Vector3(0, 0.17, 0), Vector3(1.6, 0.34, 1.6), Pal.color("concrete_dark"))
			k.block(Vector3(0, 0.34 + (head - 0.5) * 0.5, 0), Vector3(1.0, head - 0.5, 1.0), Pal.color("concrete").lightened(0.06))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					k.block(Vector3(sx * 0.48, 0.34 + (head - 0.5) * 0.5, sz * 0.48), Vector3(0.18, head - 0.5, 0.18), steel.darkened(0.2))
			for i in 2:
				k.block(Vector3(0, 1.0 + 0.85 * i, 0), Vector3(1.08, 0.16, 1.08), TANK)
			_door(k, glow, 0.52, 0.3)
			for sx in [-1.0, 1.0]:
				_barrel(k, Vector3(sx * 0.68, 0.1, 0.1), 0.24, 1.25, TANK)
				_pipe(k, Vector3(sx * 0.68, 1.35, 0.1), Vector3(sx * 0.42, head - 0.12, 0.05))
	# The bowl, its embers, and the nozzles the flames come out of.
	var wide: float = [0.62, 0.68, 0.72][level - 1]
	_drum(k, head - 0.2, 0.24, wide * 0.72, wide, IRON, 8)
	_drum(k, head + 0.02, 0.1, wide + 0.05, wide + 0.05, [Pal.color("rust"), steel.darkened(0.1), steel][level - 1], 8)
	_drum(glow, head + 0.1, 0.05, wide - 0.14, wide - 0.2, HOT, 8)
	_drum(glow, head + 0.14, 0.05, wide * 0.42, wide * 0.2, Color("#ffd76a"), 6)
	var many: int = [6, 8, 8][level - 1]
	for i in many:
		var yaw := TAU * (i + 0.5) / many
		var out := Vector3(sin(yaw), 0, cos(yaw))
		k.cylinder(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5 - 0.15), out * (wide + 0.12) + Vector3(0, head + 0.05, 0)), 0.05, 0.085, 0.26, IRON, 5)
		glow.block(out * (wide + 0.245) + Vector3(0, head + 0.07, 0), Vector3(0.08, 0.08, 0.03), HOT, yaw)
	var top := head + 0.2
	if level >= 2: # a hood on four legs keeps the rain out
		for i in 4:
			var yaw := TAU * (i + 0.5) / 4.0
			k.post(Vector3(sin(yaw), 0, cos(yaw)) * (wide - 0.12) + Vector3(0, head + 0.05, 0), 0.04, 0.62, IRON, 4)
		_drum(k, head + 0.62, 0.3, wide + 0.06, 0.16, [IRON, BRICK.darkened(0.25), steel][level - 1], 8)
		_drum(k, head + 0.9, 0.16, 0.13, 0.13, IRON, 6)
		top = head + 1.06
	if level == 3:
		_drum(k, head - 0.52, 0.1, 0.7, 0.7, IRON, 8)
		glow.block(Vector3(0, head + 1.12, 0), Vector3(0.13, 0.13, 0.13), Color("#ffb14a"))
	return {"height": top, "nozzle": head + 0.08}

## A round course standing at `low`.
static func _drum(k: MeshKit, low: float, tall: float, bottom: float, top: float, color: Color, sides: int) -> void:
	k.cylinder(Transform3D(Basis(Vector3.UP, PI / sides), Vector3(0, low + tall * 0.5, 0)), bottom, top, tall, color, sides)

static func _door(k: MeshKit, glow: MeshKit, at: float, wide: float) -> void:
	k.block(Vector3(0, 0.56, at - 0.03), Vector3(wide + 0.14, 0.5, 0.1), IRON)
	glow.block(Vector3(0, 0.54, at + 0.03), Vector3(wide - 0.06, 0.26, 0.03), Color("#ff7a26"))
	for i in 3:
		k.block(Vector3((i - 1) * wide * 0.3, 0.54, at + 0.05), Vector3(0.035, 0.3, 0.03), IRON)

static func _barrel(k: MeshKit, at: Vector3, radius: float, tall: float, color: Color) -> void:
	k.post(at, radius, tall, color, 7)
	for share in [0.22, 0.78]:
		k.cylinder(Transform3D(Basis(), at + Vector3(0, tall * share, 0)), radius + 0.02, radius + 0.02, 0.05, color.darkened(0.35), 7)

static func _pipe(k: MeshKit, a: Vector3, b: Vector3) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD).normalized()
	k.box(Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5), Vector3(0.07, a.distance_to(b), 0.07), IRON)
