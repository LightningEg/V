extends RefCounted
## CANNON TOWER: a round bastion of two by two cells with one big gun on a turntable. The gun is a part of its own
## ("gun"): world_combat.gd turns it to whoever comes and lets it kick back.
##  L1 a low brick ring with sandbags and an iron gun on a wooden carriage.  L2 a higher one with battlements, the gun
##  behind a shield.  L3 concrete and steel with an armoured turret and a long barrel.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const DECK := [0.95, 1.5, 1.95]
const BRICK := Color("#9c5440")
const IRON := Color("#34383a")
const BAG := Color("#c4ad7c")
const BRASS := Color("#d8a33c")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var deck: float = DECK[level - 1]
	var r := size.x * 0.5 - 0.12
	var wood: Color = Pal.color("wood")
	var light: Color = Pal.color("wood_light")
	var stone: Color = Pal.color("concrete_light").darkened(0.15)
	var steel: Color = Pal.color("storage_bluegrey")
	var wall: Color = [BRICK, BRICK, Pal.color("concrete").lightened(0.05)][level - 1]
	_drum(k, 0.0, 0.24, r, r - 0.03, stone if level < 3 else Pal.color("concrete_dark"), 8)
	_drum(k, 0.24, deck - 0.24, r - 0.12, r - 0.24, wall, 8)
	_drum(k, deck - 0.06, 0.14, r - 0.1, r - 0.1, stone if level < 3 else steel, 8)
	_drum(k, deck + 0.05, 0.05, r - 0.42, r - 0.42, light if level < 3 else Pal.color("concrete_light"), 8)
	for i in 8:
		var yaw := TAU * i / 8.0
		var out := Vector3(sin(yaw), 0, cos(yaw))
		var edge := out * (r - 0.3) + Vector3(0, deck, 0)
		match level:
			1: # sandbags, open at the back where the steps are
				if i != 0:
					for s in [-0.27, 0.27]:
						k.block(edge + Vector3(cos(yaw), 0, -sin(yaw)) * s + Vector3(0, 0.17, 0), Vector3(0.5, 0.2, 0.32), BAG.darkened(0.07 * float((i + int(s > 0)) % 3)), yaw)
					k.block(edge + Vector3(0, 0.34, 0), Vector3(0.52, 0.18, 0.28), BAG.lightened(0.05), yaw)
			2:
				if i != 0:
					k.block(edge + Vector3(0, 0.26, 0), Vector3(0.62, 0.4, 0.34), BRICK.lightened(0.04), yaw)
					k.block(edge + Vector3(0, 0.49, 0), Vector3(0.7, 0.09, 0.42), stone, yaw)
				k.block(out.rotated(Vector3.UP, PI / 8.0) * (r - 0.16) + Vector3(0, deck * 0.45, 0), Vector3(0.26, deck * 0.9, 0.24), BRICK.darkened(0.2), yaw + PI / 8.0)
			_:
				if i != 0:
					k.box(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.25), edge + Vector3(0, 0.24, 0.0)), Vector3(0.94, 0.4, 0.16), steel.darkened(0.08))
				k.block(out.rotated(Vector3.UP, PI / 8.0) * (r - 0.15) + Vector3(0, deck * 0.5, 0), Vector3(0.22, deck, 0.22), steel.darkened(0.25), yaw + PI / 8.0)
	if level == 3:
		_drum(k, 0.95, 0.16, r - 0.12, r - 0.14, Color("#c2432f"), 8)
	# Steps and a door side at the front, and what it is fed with.
	if level == 1:
		for i in 3:
			k.block(Vector3(0, 0.16 + 0.3 * i, r - 0.02 - 0.24 * i), Vector3(0.9, 0.32, 0.3), wood.lightened(0.05 * i))
	else:
		k.block(Vector3(0, 0.62, r - 0.17), Vector3(0.86, 1.05, 0.14), stone if level == 2 else steel.darkened(0.3))
		k.block(Vector3(0, 0.58, r - 0.12), Vector3(0.6, 0.92, 0.12), Pal.color("wood_dark") if level == 2 else IRON)
		for s in [-1.0, 1.0]:
			glow.block(Vector3(s * 0.56, 1.02, r - 0.12), Vector3(0.12, 0.16, 0.1), Color("#ffd98a"))
	k.block(Vector3(-r + 0.42, deck + 0.2, 0.62) * Vector3(0.62, 1, 1), Vector3(0.44, 0.26, 0.3), wood, 0.4)
	for i in 3:
		_shell(k, Vector3(0.62 + 0.16 * i, deck + 0.1, 0.74 - 0.14 * i))
	var gun := MeshKit.new()
	var long := _gun(gun, level)
	return {"height": deck + [1.0, 1.15, 1.35][level - 1], "gun": {"kit": gun, "at": Vector3(0, deck + 0.1, 0), "long": long}}

## The gun, +Z the way it shoots, its pivot on the deck. Returns how far ahead the muzzle is.
static func _gun(k: MeshKit, level: int) -> float:
	var steel: Color = Pal.color("storage_bluegrey")
	var wood: Color = Pal.color("wood_dark")
	var high: float = [0.62, 0.7, 0.68][level - 1]
	k.post(Vector3.ZERO, [0.52, 0.56, 0.74][level - 1], 0.12, IRON, 8)
	match level:
		1:
			for s in [-1.0, 1.0]:
				k.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(s * 0.25, 0.38, -0.06)), Vector3(0.12, 0.42, 1.0), wood)
				k.cylinder(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.36, 0.28, 0.16)), 0.24, 0.24, 0.1, wood.lightened(0.2), 8)
			_tube(k, high, -0.5, 1.25, 0.21, 0.15, IRON)
			_tube(k, high, 1.16, 1.34, 0.2, 0.2, IRON.lightened(0.12))
			_tube(k, high, 0.2, 0.32, 0.22, 0.22, BRASS)
			_tube(k, high, -0.7, -0.5, 0.09, 0.2, IRON.lightened(0.12))
			return 1.38
		2:
			for s in [-1.0, 1.0]:
				k.block(Vector3(s * 0.3, 0.42, -0.05), Vector3(0.13, 0.62, 0.8), steel.darkened(0.25))
			k.box(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.76, 0.42)), Vector3(1.05, 0.74, 0.09), steel)
			k.box(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 1.14, 0.35)), Vector3(1.09, 0.08, 0.13), Color("#c2432f"))
			_tube(k, high, -0.6, 1.5, 0.2, 0.15, IRON)
			_tube(k, high, 1.38, 1.6, 0.21, 0.21, IRON.lightened(0.12))
			_tube(k, high, 0.72, 0.84, 0.21, 0.21, BRASS)
			return 1.64
	# A turret with sloping sides.
	k.cylinder(Transform3D(Basis(Vector3.UP, PI / 6.0), Vector3(0, 0.5, -0.12)), 0.82, 0.56, 0.78, steel, 6)
	k.cylinder(Transform3D(Basis(Vector3.UP, PI / 6.0), Vector3(0, 0.92, -0.12)), 0.46, 0.4, 0.1, steel.lightened(0.12), 6)
	k.post(Vector3(-0.2, 0.95, -0.24), 0.17, 0.12, IRON, 6)
	k.block(Vector3(0, high, 0.55), Vector3(0.52, 0.42, 0.34), steel.darkened(0.25))
	k.block(Vector3(0, 0.36, -0.12), Vector3(1.32, 0.09, 1.24), Color("#c2432f"))
	_tube(k, high, 0.5, 1.95, 0.17, 0.14, IRON)
	_tube(k, high, 0.72, 1.12, 0.21, 0.2, IRON.lightened(0.12))
	k.block(Vector3(0, high, 1.98), Vector3(0.42, 0.3, 0.3), IRON.lightened(0.1))
	return 2.16

## A round length of barrel from z = a to z = b.
static func _tube(k: MeshKit, high: float, a: float, b: float, back: float, front: float, color: Color) -> void:
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, high, (a + b) * 0.5)), back, front, b - a, color, 8)

static func _shell(k: MeshKit, at: Vector3) -> void:
	k.post(at, 0.07, 0.24, BRASS, 6)
	k.cylinder(Transform3D(Basis(), at + Vector3(0, 0.3, 0)), 0.07, 0.01, 0.13, Color("#c2432f"), 6)

static func _drum(k: MeshKit, low: float, tall: float, bottom: float, top: float, color: Color, sides: int) -> void:
	k.cylinder(Transform3D(Basis(Vector3.UP, PI / sides), Vector3(0, low + tall * 0.5, 0)), bottom, top, tall, color, sides)
