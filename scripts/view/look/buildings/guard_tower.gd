extends RefCounted
## GUARD TOWER: a tall lookout with an open deck; its shooter stands on it (world_combat.gd puts them there).
##  L1 four leaning poles with cross braces and a ladder.  L2 a brick shaft with slits.  L3 a steel and concrete tower
##  with a searchlight.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const DECK := [2.5, 2.9, 3.4]
const BRICK := Color("#9c5440")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var deck: float = DECK[level - 1]
	var hx := size.x * 0.5 - 0.06
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var steel: Color = Pal.color("storage_bluegrey")
	var top := 0.72
	match level:
		1:
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_beam(k, Vector3(sx * hx * 0.95, 0, sz * hx * 0.95), Vector3(sx * top * 0.86, deck, sz * top * 0.86), 0.15, wood)
			for s in [-1.0, 1.0]:
				_beam(k, Vector3(-hx * 0.88, 0.45, s * hx * 0.88), Vector3(top * 0.9, deck - 0.45, s * top * 0.9), 0.08, dark)
				_beam(k, Vector3(s * hx * 0.88, 0.45, hx * 0.88), Vector3(s * top * 0.9, deck - 0.45, -top * 0.9), 0.08, dark)
			for i in 7:
				k.block(Vector3(0, 0.3 + 0.34 * i, lerpf(hx, top, float(i) / 7.0) + 0.02), Vector3(0.42, 0.06, 0.06), light)
			for sx in [-0.2, 0.2]:
				_beam(k, Vector3(sx, 0, hx + 0.05), Vector3(sx, deck, top + 0.04), 0.06, wood)
		2:
			k.block(Vector3(0, 0.16, 0), Vector3(1.5, 0.32, 1.5), Pal.color("concrete_light").darkened(0.2))
			k.block(Vector3(0, deck * 0.5, 0), Vector3(1.28, deck, 1.28), BRICK)
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					k.block(Vector3(sx * 0.6, deck * 0.5, sz * 0.6), Vector3(0.22, deck, 0.22), BRICK.darkened(0.18))
			k.block(Vector3(0, 0.75, 0.65), Vector3(0.5, 1.0, 0.06), dark)
			for s in [-1.0, 1.0]:
				panes.block(Vector3(s * 0.645, deck * 0.66, 0), Vector3(0.03, 0.5, 0.14), Color.WHITE)
				panes.block(Vector3(0, deck * 0.66, s * 0.645), Vector3(0.14, 0.5, 0.03), Color.WHITE)
			top = 0.8
		_:
			k.block(Vector3(0, 0.2, 0), Vector3(1.56, 0.4, 1.56), Pal.color("concrete_dark"))
			k.block(Vector3(0, deck * 0.5, 0), Vector3(1.2, deck, 1.2), Pal.color("concrete"))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					k.block(Vector3(sx * 0.58, deck * 0.5, sz * 0.58), Vector3(0.18, deck, 0.18), steel.darkened(0.25))
			for i in 3:
				k.block(Vector3(0, 0.95 + 0.85 * i, 0), Vector3(1.28, 0.1, 1.28), steel)
			k.block(Vector3(0, 0.8, 0.61), Vector3(0.52, 1.0, 0.06), steel.darkened(0.35))
			top = 0.84
			_beam(k, Vector3(-0.68, deck, -0.68), Vector3(-0.68, deck + 1.75, -0.68), 0.08, steel.darkened(0.3))
			k.block(Vector3(-0.6, deck + 1.72, -0.6), Vector3(0.3, 0.24, 0.3), steel.darkened(0.2), PI * 0.25)
			glow.block(Vector3(-0.49, deck + 1.72, -0.49), Vector3(0.2, 0.17, 0.04), Color("#ffe9a8"), PI * 0.25)
	# The deck and what the shooter hides behind.
	var floor_color: Color = [light, light, Pal.color("concrete_light")][level - 1]
	var shield: Color = [wood, Pal.color("concrete_light").darkened(0.12), steel][level - 1]
	k.block(Vector3(0, deck + 0.05, 0), Vector3(top * 2.0 + 0.1, 0.12, top * 2.0 + 0.1), floor_color)
	for s in [-1.0, 1.0]:
		k.block(Vector3(s * top, deck + 0.3, 0), Vector3(0.1, 0.42, top * 2.0 + 0.1), shield)
		k.block(Vector3(0, deck + 0.3, s * top), Vector3(top * 2.0 + 0.1, 0.42, 0.1), shield.darkened(0.08))
		for t in [-1.0, 1.0]:
			k.block(Vector3(s * top, deck + 0.4, t * top), Vector3(0.18, 0.66, 0.18), shield.darkened(0.25))
	return {"height": deck + 1.6, "stand": Vector3(0, deck + 0.11, 0)}

static func _beam(k: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD).normalized() if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	k.box(Transform3D(Basis(side, up, side.cross(up)), (a + b) * 0.5), Vector3(thick, a.distance_to(b), thick), color)
