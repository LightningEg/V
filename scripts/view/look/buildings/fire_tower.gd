extends RefCounted
## FIRE TOWER: a round oven of a tower with a ring of nozzles round its bowl and red fuel barrels beside it. The
## flames are drawn by arms_fx.gd when it burns ("nozzle" = how high they start).
##  L1 brick.  L2 taller, under a hood.  L3 pale stone, steel rings and two big tanks.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

const HEAD := [1.75, 2.15, 2.6]

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, _size: Vector2) -> Dictionary:
	var head: float = HEAD[level - 1]
	var brick := Round.paint("#b0604a") if level < 3 else Round.paint("#d9dbd6")
	var iron := Round.paint("#4a5058")
	var red := Round.paint("#d8432c")
	var steel := Round.paint("#5f7f94")
	var hot := Things.lamp("#ff8a35", 1.0)
	Things.drum(k, Vector3.ZERO, 0.8, 0.76, 0.3, Round.paint(Things.STONE), 14)
	Round.lathe(k, Things.turned(Vector3(0, 0.26, 0)), [[0.68, 0.0], [0.7, 0.3], [0.6, head * 0.55], [0.5, head - 0.5], [0.0, head - 0.48]], brick, 14)
	for i in level:
		Things.drum(k, Vector3(0, 1.0 + 0.55 * i, 0), 0.68 - 0.045 * i, 0.68 - 0.045 * i, 0.12, iron if level < 3 else steel, 14)
	# the fire door
	Round.slab(k, Things.turned(Vector3(0, 0.62, 0.66)), Round.rounded(Vector2(0.56, 0.52), 0.24, 4), 0.14, 0.03, iron)
	Round.slab(k, Things.turned(Vector3(0, 0.61, 0.73)), Round.rounded(Vector2(0.4, 0.36), 0.17, 4), 0.05, 0.01, hot)
	for sx in [-0.09, 0.09]:
		Round.beam(k, Vector3(sx, 0.44, 0.77), Vector3(sx, 0.78, 0.77), 0.022, iron, 5)
	# barrels and their pipes
	for i in mini(level, 2):
		var sx := 1.0 if i == 0 else -1.0
		var tall := 0.6 if level < 3 else 1.2
		var at := Vector3(sx * 0.66, 0.04, 0.4 if level < 3 else 0.12)
		Round.barrel(k, Things.turned(at), 0.2 if level < 3 else 0.23, tall, red, red.darkened(0.2))
		Round.tube(k, [at + Vector3(0, tall, 0), at + Vector3(0, tall + 0.25, 0), Vector3(sx * 0.46, head - 0.4, 0.2), Vector3(sx * 0.4, head - 0.15, 0.15)], 0.045, iron, 6)
	# the bowl, its embers, the nozzles
	var wide: float = [0.62, 0.68, 0.72][level - 1]
	var rim: Color = [Round.paint("#c98a3c"), red, steel][level - 1]
	Round.lathe(k, Things.turned(Vector3(0, head - 0.22, 0)), [[0.0, 0.0], [wide * 0.6, 0.0], [wide, 0.2], [wide + 0.07, 0.25], [wide + 0.05, 0.34], [wide - 0.08, 0.34], [wide - 0.14, 0.26]], [iron, iron, iron, rim, rim, rim, iron], 14)
	Round.pile(k, Vector3(0, head + 0.03, 0), Vector2(wide - 0.12, wide - 0.12), 0.14, hot, Things.lamp("#ffdc6a", 1.0), 1.0, 0.25, 10, 3)
	var many: int = [6, 8, 8][level - 1]
	for i in many:
		var a := TAU * (i + 0.5) / many
		var out := Vector3(sin(a), 0.1, cos(a))
		Round.lathe(k, Round.along(out * wide + Vector3(0, head - 0.02, 0), out), [[0.045, 0.0], [0.05, 0.12], [0.085, 0.24], [0.06, 0.24], [0.0, 0.18]], [iron, iron, rim, hot, hot], 6)
	var top := head + 0.2
	if level >= 2: # a hood on four legs keeps the rain out
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			Round.beam(k, Vector3(sin(a) * (wide - 0.06), head, cos(a) * (wide - 0.06)), Vector3(sin(a) * (wide - 0.14), head + 0.68, cos(a) * (wide - 0.14)), 0.035, iron, 5)
		Round.lathe(k, Things.turned(Vector3(0, head + 0.62, 0)), [[0.0, 0.03], [wide, 0.0], [wide + 0.06, 0.05], [wide * 0.55, 0.26], [0.14, 0.36], [0.14, 0.46], [0.0, 0.5]], rim, 14)
		top = head + 1.12
	return {"height": top, "nozzle": head + 0.08}
