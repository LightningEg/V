extends RefCounted
## GUARD TOWER: a tall lookout with an open deck; its shooter stands on it (world_combat.gd puts them there).
##  L1 four leaning poles and a ladder.  L2 a round brick shaft.  L3 a pale round tower with steel rings and a searchlight.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

const DECK := [2.5, 2.9, 3.4]

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, _size: Vector2) -> Dictionary:
	var deck: float = DECK[level - 1]
	var wood := Round.paint("#a5764a")
	var light := Round.paint("#d9a868")
	var dark := Round.paint(Things.BEAM)
	var steel := Round.paint("#5f7f94")
	var r := 0.82
	match level:
		1:
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					Round.beam(k, Vector3(sx * 0.72, 0, sz * 0.72), Vector3(sx * 0.56, deck, sz * 0.56), 0.095, wood, 8)
				Round.beam(k, Vector3(sx * 0.7, 0.4, -0.7), Vector3(sx * 0.6, deck - 0.4, 0.6), 0.05, dark, 6)
				Round.beam(k, Vector3(-0.7 * sx, 0.4, -0.7), Vector3(0.6 * sx, deck - 0.4, -0.6), 0.05, dark, 6)
				Round.beam(k, Vector3(sx * 0.18, 0, 0.88), Vector3(sx * 0.18, deck, 0.7), 0.04, light, 6)
			for i in 7:
				var y := 0.3 + 0.33 * i
				Round.beam(k, Vector3(-0.18, y, 0.88 - 0.18 * y / deck), Vector3(0.18, y, 0.88 - 0.18 * y / deck), 0.032, light, 5)
		2:
			var brick := Round.paint("#b0604a")
			Things.drum(k, Vector3.ZERO, 0.8, 0.76, 0.34, Round.paint(Things.STONE), 14)
			Things.drum(k, Vector3(0, 0.3, 0), 0.7, 0.58, deck - 0.3, brick, 14)
			for y in [1.15, 2.0]:
				Things.drum(k, Vector3(0, y, 0), 0.68 - 0.04 * y, 0.68 - 0.04 * y, 0.12, brick.lightened(0.14), 14)
			Things.door(k, Vector3(0, 0.28, 0.62), dark, 0.95, 0.5)
			Things.window(k, Vector3(0, 1.72, 0.62), 0.3)
		_:
			Things.drum(k, Vector3.ZERO, 0.84, 0.8, 0.4, Round.paint("#8d9296"), 14)
			Things.drum(k, Vector3(0, 0.36, 0), 0.68, 0.56, deck - 0.36, Round.paint("#d9dbd6"), 14)
			for i in 3:
				Things.drum(k, Vector3(0, 0.95 + 0.85 * i, 0), 0.68 - 0.03 * i, 0.68 - 0.03 * i, 0.16, steel, 14)
			Things.door(k, Vector3(0, 0.34, 0.62), Round.paint("#c8452f"), 0.95, 0.5)
			Things.window(k, Vector3(0, 1.85, 0.62), 0.3)
			var lamp := Vector3(-0.6, deck, -0.6)
			Round.beam(k, lamp, lamp + Vector3(0, 1.65, 0), 0.05, steel.darkened(0.25), 6)
			Round.lathe(k, Round.along(lamp + Vector3(-0.08, 1.68, -0.08), Vector3(0.7, -0.35, 0.7)), [[0.0, 0.0], [0.12, 0.02], [0.2, 0.3], [0.17, 0.3], [0.0, 0.26]], [steel, steel, steel, Things.lamp("#fff0b8", 1.0), Things.lamp("#fff0b8", 1.0)], 10)
	# The deck and what the shooter hides behind.
	Things.drum(k, Vector3(0, deck - 0.12, 0), 0.66, 0.9, 0.23, [light, Round.paint(Things.STONE), Round.paint("#c3c8c8")][level - 1], 14)
	var shield: Color = [wood, Round.paint("#c6bca9"), steel][level - 1]
	for i in 12:
		var a := TAU * i / 12.0
		var out := Vector3(cos(a), 0, sin(a)) * r
		if level == 1:
			Things.pale(k, out + Vector3(0, deck, 0), 0.115, 0.42 + 0.06 * (i % 2), 0.04 * (i % 3))
		else:
			Round.block(k, out + Vector3(0, deck + 0.28 + 0.05 * (i % 2), 0), Vector3(0.16, 0.42 + 0.1 * (i % 2), 0.45), 0.06, shield.lightened(0.06 * (i % 2)), -a)
	if level == 1:
		Round.lathe(k, Things.turned(Vector3(0, deck + 0.24, 0)), [[r + 0.09, 0.0], [r + 0.13, 0.04], [r + 0.09, 0.08], [r + 0.05, 0.04], [r + 0.09, 0.0]], dark, 14)
	return {"height": deck + 1.6, "stand": Vector3(0, deck + 0.11, 0)}
