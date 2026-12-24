extends RefCounted
## CANNON TOWER: a round bastion with one big gun on a turntable. The gun is a part of its own ("gun"):
## world_combat.gd turns it to whoever comes and lets it kick back.
##  L1 a low brick ring with sandbags, an iron gun on a wooden carriage.  L2 battlements, the gun behind a shield.
##  L3 pale stone and steel, a round turret and a long barrel.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

const DECK := [0.95, 1.5, 1.95]

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var deck: float = DECK[level - 1]
	var r := size.x * 0.5 - 0.12
	var wall := Round.paint("#b0604a") if level < 3 else Round.paint("#d9dbd6")
	var stone := Round.paint(Things.STONE)
	var steel := Round.paint("#5f7f94")
	var bag := Round.paint("#dcc48c")
	Things.drum(k, Vector3.ZERO, r, r - 0.05, 0.3, stone.darkened(0.08), 20, 0.08)
	Things.drum(k, Vector3(0, 0.24, 0), r - 0.1, r - 0.24, deck - 0.24, wall, 20, 0.08)
	Things.drum(k, Vector3(0, deck - 0.08, 0), r - 0.08, r - 0.08, 0.2, stone if level < 3 else steel, 20, 0.06)
	Things.drum(k, Vector3(0, deck + 0.08, 0), r - 0.44, r - 0.44, 0.06, Round.paint("#d9a868"), 18, 0.02)
	for i in 10:
		if i == 0:
			continue # the steps
		var a := TAU * i / 10.0 + PI * 0.5
		var out := Vector3(cos(a), 0, sin(a)) * (r - 0.28)
		if level == 1:
			Round.block(k, out + Vector3(0, deck + 0.2, 0), Vector3(0.36, 0.24, 0.8), 0.11, bag.darkened(0.06 * (i % 3)), -a)
			if i % 2 == 0:
				Round.block(k, out + Vector3(0, deck + 0.41, 0), Vector3(0.32, 0.22, 0.66), 0.1, bag.lightened(0.05), -a)
		else:
			Round.block(k, out + Vector3(0, deck + 0.3, 0), Vector3(0.34, 0.5, 0.6), 0.1, (wall if level == 2 else steel).lightened(0.06), -a)
	if level == 1:
		for i in 3:
			Round.block(k, Vector3(0, 0.16 + 0.29 * i, r - 0.05 - 0.24 * i), Vector3(0.95, 0.32, 0.34), 0.07, Round.paint("#c08d55").lightened(0.04 * i))
	else:
		Things.door(k, Vector3(0, 0.26, r - 0.17), Round.paint("#c8452f"), 1.05, 0.72)
		for sx in [-0.62, 0.62]:
			Things.ball(k, Vector3(sx, 1.12, r - 0.2), 0.11, Things.lamp("#ffd070", 0.8), 8, 5)
	if level == 3:
		Things.drum(k, Vector3(0, 0.95, 0), r - 0.1, r - 0.13, 0.2, Round.paint("#c8452f"), 20)
	for i in 3: # what it is fed with
		Things.ball(k, Vector3(-0.86 + 0.24 * i, deck + 0.24, 0.72 - 0.05 * i), 0.13, Round.paint("#4a5058"), 8, 5)
	var gun := MeshKit.new()
	gun.grounded = false
	var long := _gun(gun, level)
	return {"height": deck + [1.0, 1.15, 1.35][level - 1], "gun": {"kit": gun, "at": Vector3(0, deck + 0.1, 0), "long": long}}

## The gun, +Z the way it shoots, its pivot on the deck. Returns how far ahead the muzzle is.
static func _gun(k: MeshKit, level: int) -> float:
	var iron := Round.paint("#4f5862")
	var steel := Round.paint("#5f7f94")
	var brass := Round.paint("#e6b545")
	var wood := Round.paint("#a5764a")
	var red := Round.paint("#c8452f")
	var high: float = [0.62, 0.7, 0.68][level - 1]
	Things.drum(k, Vector3.ZERO, [0.52, 0.56, 0.78][level - 1], [0.52, 0.56, 0.78][level - 1], 0.13, iron, 14)
	var barrel := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, high, 0))
	match level:
		1:
			for s in [-1.0, 1.0]:
				Round.box(k, Things.turned(Vector3(s * 0.25, 0.38, -0.06), 0.0, 0.12), Vector3(0.13, 0.42, 1.0), 0.05, wood)
				Round.tyre(k, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.38, 0.3, 0.16)), 0.25, 0.12, wood.lightened(0.2), iron)
			Round.lathe(k, barrel, [[0.0, -0.74], [0.09, -0.7], [0.08, -0.6], [0.22, -0.52], [0.24, -0.3], [0.21, 0.2], [0.23, 0.22], [0.23, 0.33], [0.19, 0.35], [0.15, 1.14], [0.21, 1.2], [0.21, 1.34], [0.12, 1.36], [0.0, 1.2]], [iron, iron, iron, iron, iron, iron, brass, brass, iron, iron, iron, iron, iron.darkened(0.5), iron.darkened(0.6)], 12)
			return 1.38
		2:
			for s in [-1.0, 1.0]:
				Round.block(k, Vector3(s * 0.31, 0.42, -0.05), Vector3(0.14, 0.62, 0.8), 0.06, steel.darkened(0.2))
			Round.slab(k, Things.turned(Vector3(0, 0.78, 0.44), 0.0, -0.2), Round.rounded(Vector2(1.15, 0.86), 0.3, 4), 0.1, 0.03, steel)
			Round.slab(k, Things.turned(Vector3(0, 1.05, 0.44), 0.0, -0.2), Round.rounded(Vector2(0.7, 0.12), 0.06), 0.08, 0.02, red)
			Round.lathe(k, barrel, [[0.0, -0.66], [0.2, -0.6], [0.22, 0.3], [0.2, 0.72], [0.22, 0.73], [0.22, 0.85], [0.18, 0.86], [0.15, 1.4], [0.22, 1.43], [0.22, 1.6], [0.12, 1.62], [0.0, 1.45]], [iron, iron, iron, iron, brass, brass, iron, iron, iron, iron, iron.darkened(0.5), iron.darkened(0.6)], 12)
			return 1.64
	Round.lathe(k, Transform3D(Basis().scaled(Vector3(1.0, 1.0, 1.05)), Vector3(0, 0.12, -0.12)), [[0.84, 0.0], [0.86, 0.2], [0.74, 0.58], [0.45, 0.8], [0.0, 0.86]], steel, 16)
	Things.drum(k, Vector3(0, 0.2, -0.12), 0.9, 0.9, 0.14, red, 16)
	Things.drum(k, Vector3(-0.2, 0.9, -0.24), 0.2, 0.17, 0.14, iron, 10)
	Round.block(k, Vector3(0, high, 0.6), Vector3(0.52, 0.42, 0.34), 0.12, steel.darkened(0.2))
	Round.lathe(k, barrel, [[0.17, 0.5], [0.22, 0.74], [0.21, 1.12], [0.16, 1.15], [0.14, 1.82], [0.22, 1.86], [0.23, 2.12], [0.13, 2.14], [0.0, 1.95]], [iron, iron, brass, iron, iron, iron, iron, iron.darkened(0.5), iron.darkened(0.6)], 12)
	return 2.16
