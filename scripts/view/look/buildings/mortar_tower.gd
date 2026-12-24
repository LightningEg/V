extends RefCounted
## MORTAR TOWER: a fat short barrel that looks at the sky, on a round deck. The barrel is a part of its own ("gun"):
## world_combat.gd turns it to where it throws and lets it kick.
##  L1 sandbags and a wooden bed.  L2 a stone ring and an iron bed.  L3 a steel ring, a wider barrel, a rack of shells.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const DECK := [0.75, 1.05, 1.35]
## How steep the barrel looks up.
const LEAN := 0.62

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var deck: float = DECK[level - 1]
	var r := size.x * 0.5 - 0.12
	var stone := Round.paint(Things.STONE)
	var green := Round.paint("#6d7f63")
	var steel := Round.paint("#5f7f94")
	var yellow := Round.paint("#e8c53a")
	var bag := Round.paint("#dcc48c")
	Things.drum(k, Vector3.ZERO, r, r - 0.05, 0.3, stone.darkened(0.08), 20, 0.08)
	Things.drum(k, Vector3(0, 0.24, 0), r - 0.1, r - 0.2, deck - 0.24, green if level < 3 else Round.paint("#d9dbd6"), 20, 0.08)
	Things.drum(k, Vector3(0, deck - 0.06, 0), r - 0.08, r - 0.08, 0.16, stone if level < 3 else steel, 20, 0.06)
	Things.drum(k, Vector3(0, deck - 0.3, 0), r - 0.1, r - 0.12, 0.14, yellow, 20, 0.02)
	Things.drum(k, Vector3(0, deck + 0.06, 0), r - 0.42, r - 0.42, 0.06, Round.paint("#8a6b4a"), 18, 0.02)
	for i in 10:
		if i == 0:
			continue # where they climb up
		var a := TAU * i / 10.0 + PI * 0.5
		var out := Vector3(cos(a), 0, sin(a)) * (r - 0.27)
		if level == 1:
			Round.block(k, out + Vector3(0, deck + 0.2, 0), Vector3(0.36, 0.26, 0.8), 0.11, bag.darkened(0.06 * (i % 3)), -a)
		else:
			Round.block(k, out + Vector3(0, deck + 0.24, 0), Vector3(0.34, 0.4, 0.62), 0.1, (stone if level == 2 else steel).lightened(0.05), -a)
	for i in 3:
		Round.block(k, Vector3(0, 0.14 + 0.22 * i, r - 0.05 - 0.22 * i), Vector3(0.9, 0.28, 0.32), 0.07, Round.paint("#c08d55").lightened(0.04 * i))
	for i in 3 if level < 3 else 5: # shells standing ready, yellow noses
		var at := Vector3(-0.95 + 0.27 * i, deck + 0.1, -0.86 - 0.03 * (i % 2))
		Round.lathe(k, Things.turned(at), [[0.0, 0.0], [0.11, 0.0], [0.12, 0.26], [0.08, 0.38], [0.0, 0.46]], [Round.paint("#4a5058"), Round.paint("#4a5058"), Round.paint("#4a5058"), yellow, yellow], 8)
	var gun := MeshKit.new()
	gun.grounded = false
	var iron := Round.paint("#4f5862")
	var wood := Round.paint("#a5764a")
	Things.drum(gun, Vector3.ZERO, 0.66, 0.66, 0.13, iron, 14)
	for s in [-1.0, 1.0]:
		Round.block(gun, Vector3(s * 0.46, 0.36, 0.02), Vector3(0.16, 0.5, 0.72), 0.06, wood if level == 1 else steel.darkened(0.15))
		Things.ball(gun, Vector3(s * 0.56, 0.5, 0.02), 0.1, Round.paint("#e6b545"), 8, 5)
	var wide: float = [0.32, 0.35, 0.41][level - 1]
	var long: float = [1.15, 1.25, 1.35][level - 1]
	Round.lathe(gun, Transform3D(Basis(Vector3.RIGHT, LEAN), Vector3(0, 0.45, -0.1)), [[0.0, -0.32], [wide * 0.8, -0.24], [wide, 0.0], [wide, long * 0.45], [wide * 1.1, long * 0.47], [wide * 1.1, long * 0.6], [wide, long * 0.62], [wide * 0.98, long * 0.88], [wide * 1.16, long * 0.9], [wide * 1.16, long], [wide * 0.74, long], [0.0, long * 0.6]], [iron, iron, iron, iron, yellow, yellow, iron, iron, iron, iron, iron.darkened(0.55), iron.darkened(0.65)], 14)
	return {"height": deck + 1.6, "gun": {"kit": gun, "at": Vector3(0, deck + 0.08, 0), "long": sin(LEAN) * long}}
