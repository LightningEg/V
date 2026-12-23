extends RefCounted
## LUMBER YARD: wood comes from here by itself. Young trees in a row, a pile of round logs and a big saw blade that
## turns in front of a green machine. Rounded style (round_kit.gd).
##  L1 two saplings, three logs, an open saw with a small engine.  L2 taller trees, six logs, a green machine shed.
##  L3 a small wood, ten logs, a bigger shed with a sawdust silo and a log crane.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var earth := Round.paint("#8a7858")
	var dust := Round.paint("#d3a766")
	var bark := Round.paint("#7c6250")
	var wood := Round.paint("#e2bd84")
	var green := Round.paint("#2c7454")
	var cream := Round.paint("#cdbf9c")
	var steel := Round.paint("#9ba6ae")
	var dark := Round.paint("#555c63")
	var red := Round.paint("#c8452f")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, earth)
	# --- the wood at the back left ---
	var trees: Array = [
		[[-1.2, -1.1, 1.55], [-0.35, -1.35, 1.15]],
		[[-1.2, -1.15, 2.3], [-0.4, -1.3, 1.75], [-0.85, -0.5, 1.15]],
		[[-1.12, -1.1, 3.1], [-0.36, -1.2, 2.45], [-1.36, -0.42, 1.75], [-0.66, -0.46, 1.25]]][level - 1]
	for i in trees.size():
		_tree(k, Vector3(trees[i][0], 0.08, trees[i][1]), trees[i][2], bark, float(i))
	# --- the log pile, sawn ends to the front ---
	var rows: int = level + 1
	var r: float = [0.25, 0.235, 0.215][level - 1]
	var long: float = [1.25, 1.45, 1.55][level - 1]
	var mid: float = [-0.98, -0.95, -0.93][level - 1]
	var n := 0
	for row in rows:
		for i in rows - row:
			if level == 1 and row == 2:
				continue
			var x := mid + (i - (rows - row - 1) * 0.5) * r * 2.02
			var out := 0.07 * sin(n * 2.4)
			var at := Vector3(x, 0.1 + r + row * r * 1.74, hz - 0.2 + out)
			Round.trunk(k, at, at - Vector3(0, 0, long), r * (1.0 - 0.05 * (n % 3)), bark.lightened(0.05 * (n % 3)), wood.darkened(0.05 * (n % 2)))
			n += 1
	for sx in [-1.0, 1.0]:
		for z in [hz - 0.5, hz - 0.1 - long * 0.8]:
			var foot := Vector3(mid + sx * (rows * r + 0.05), 0.05, z)
			if absf(foot.x) < hx - 0.08:
				Round.beam(k, foot, foot + Vector3(0, 0.5 + 0.12 * level, 0), 0.05, green.darkened(0.3), 6)
	# --- the saw: a bench along the front right, a log on it, the blade standing in the cut ---
	var blade_r: float = [0.52, 0.62, 0.7][level - 1]
	var saw := Vector3(0.98, 0.78, 0.42)
	Round.pile(k, saw + Vector3(0.1, -0.7, 0.3), Vector2(0.72, 0.42), 0.16 + 0.05 * level, dust.darkened(0.12), dust, 1.0, 0.2, 12, 4)
	Round.beam(k, saw + Vector3(-0.76, -0.2, 0.21), saw + Vector3(0.76, -0.2, 0.21), 0.075, green)
	Round.beam(k, saw + Vector3(-0.76, -0.2, -0.21), saw + Vector3(0.76, -0.2, -0.21), 0.075, green)
	for sx in [-0.62, 0.62]:
		Round.block(k, saw + Vector3(sx, -0.24, 0), Vector3(0.14, 0.14, 0.5), 0.05, dark)
		for sz in [-0.2, 0.2]:
			Round.beam(k, saw + Vector3(sx * 1.05, -0.72, sz * 1.25), saw + Vector3(sx, -0.2, sz), 0.055, dark, 6)
	Round.trunk(k, saw + Vector3(-0.78, 0.06, 0), saw + Vector3(0.74, 0.06, 0), 0.19, bark, wood)
	k.block(saw + Vector3(-0.38, 0.235, 0), Vector3(0.7, 0.05, 0.05), wood) # the cut behind the blade
	var blade := MeshKit.new()
	blade.grounded = false
	Round.saw(blade, blade_r, 0.05, 14, steel, red, dark)
	# --- the machine behind it ---
	var top := 1.6
	if level == 1:
		Round.block(k, Vector3(1.0, 0.52, -0.55), Vector3(1.0, 0.7, 0.66), 0.16, green)
		Round.block(k, Vector3(1.0, 0.92, -0.55), Vector3(0.7, 0.16, 0.5), 0.07, cream)
		Round.tube(k, [Vector3(1.3, 0.9, -0.72), Vector3(1.3, 1.35, -0.72), Vector3(1.34, 1.47, -0.72), Vector3(1.46, 1.52, -0.72)], 0.065, dark, 7, true)
		Round.lathe(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.75, 0.55, -0.2)), [[0.0, 0.0], [0.24, 0.0], [0.27, 0.03], [0.27, 0.08], [0.24, 0.11], [0.1, 0.11], [0.1, 0.15], [0.0, 0.15]], cream, 12)
		top = 1.65
	else:
		var wall := Vector3(1.5, 1.25 if level == 2 else 1.5, 0.95)
		var at := Vector3(1.0, 0.08, -1.15)
		Round.block(k, at + Vector3(0, wall.y * 0.5, 0), wall, 0.14, cream)
		Round.block(k, at + Vector3(0, 0.22, 0), wall * Vector3(1.0, 0.0, 1.0) + Vector3(0.06, 0.44, 0.06), 0.1, green.darkened(0.1))
		for sx in [-0.42, 0.3]:
			k.block(at + Vector3(sx, wall.y - 0.38, wall.z * 0.5), Vector3(0.46, 0.42, 0.07), green.darkened(0.1))
			panes.block(at + Vector3(sx, wall.y - 0.38, wall.z * 0.5 + 0.03), Vector3(0.34, 0.3, 0.03), Color.WHITE)
		Round.roof(k, Transform3D(Basis(), at + Vector3(0, wall.y - 0.08, 0)), Vector3(1.72, 0.5, 1.26), 0.1, green, cream, 5)
		top = wall.y + 0.55
		# The belt housing between the shed and the blade.
		Round.block(k, Vector3(1.0, 0.62, -0.2), Vector3(0.34, 0.5, 0.95), 0.1, dark)
	if level >= 3:
		# Sawdust is blown through a pipe into a silo beside the shed.
		var silo := Vector3(0.02, 0.0, -0.66)
		for i in 3:
			var a := TAU * i / 3 + 0.5
			Round.beam(k, silo + Vector3(cos(a) * 0.3, 0.05, sin(a) * 0.3), silo + Vector3(cos(a) * 0.27, 1.2, sin(a) * 0.27), 0.045, dark, 6)
		# a hopper below, a straight drum with two hoops, a flat cone for a lid
		var out: Array = [[0.0, 0.72], [0.12, 0.72], [0.12, 0.72], [0.42, 1.14], [0.42, 1.14]]
		var tint: Array = [dark, dark, dark, green, cream]
		for y in [1.3, 1.78]:
			out.append_array([[0.42, y], [0.42, y], [0.45, y + 0.02], [0.45, y + 0.07], [0.42, y + 0.09], [0.42, y + 0.09]])
			tint.append_array([cream, green, green, green, green, cream])
		out.append_array([[0.42, 2.0], [0.42, 2.0], [0.48, 2.0], [0.48, 2.04], [0.12, 2.22], [0.0, 2.22]])
		tint.append_array([cream, green, green, green, green, green])
		Round.lathe(k, Transform3D(Basis(), silo), out, tint, 14)
		Round.tube(k, [Vector3(0.95, 0.75, 0.2), Vector3(0.62, 1.0, -0.1), Vector3(0.56, 1.7, -0.28), Vector3(0.5, 2.25, -0.4), Vector3(0.34, 2.5, -0.52), Vector3(0.1, 2.46, -0.64), Vector3(0.02, 2.2, -0.66)], 0.085, steel, 8)
		glow.block(Vector3(0.62, 1.44, -0.65), Vector3(0.16, 0.16, 0.06), Pal.color("lamp_yellow"))
	# A chopping block with the axe still in it.
	var stump := Vector3(0.42, 0.06, hz - 0.36)
	Round.trunk(k, stump, stump + Vector3(0, 0.34, 0), 0.2, bark, wood)
	Round.beam(k, stump + Vector3(0.0, 0.42, 0.02), stump + Vector3(0.38, 0.72, 0.1), 0.028, wood.darkened(0.2), 6)
	Round.box(k, Transform3D(Basis(Vector3.BACK, 0.65), stump + Vector3(0.02, 0.42, 0.02)), Vector3(0.1, 0.22, 0.06), 0.025, red)
	for t in trees:
		top = maxf(top, t[2] + 0.1)
	var flag := Vector3(1.5, 0.9, -0.55) if level == 1 else Vector3(1.5, 0.08 + 0.42 + (1.25 if level == 2 else 1.5) - 0.1, -1.15)
	return {"height": top, "flag": flag, "work": saw + Vector3(-0.2, 0.35, 0.1),
		"spin": {"kit": blade, "at": saw + Vector3(0.05, 0.2, 0), "axis": Vector3(0, 0, -1), "speed": 7.0}}

## A young fir: three soft skirts of green on a short stem, in a ring of dug earth.
static func _tree(k: MeshKit, at: Vector3, tall: float, bark: Color, salt: float) -> void:
	var low := Round.paint("#3f7f4c").lerp(Round.paint("#4f8f48"), fmod(salt * 0.4, 1.0))
	var tip := Round.paint("#a5cc6a")
	var r := 0.2 + tall * 0.17
	Round.pile(k, at, Vector2(r * 0.8, r * 0.8), 0.1, bark.darkened(0.2), bark.darkened(0.1), salt, 0.1, 9, 2)
	Round.beam(k, at, at + Vector3(0, tall * 0.3, 0), 0.05 + tall * 0.02, bark, 6)
	var out: Array = [[0.0, tall * 0.2]]
	var tint: Array = [low.darkened(0.4)]
	for i in 3:
		var y := tall * (0.16 + 0.25 * i)
		var wide := r * (1.0 - 0.26 * i)
		out.append_array([[wide * 0.92, y], [wide, y + 0.05], [wide * 0.78, y + tall * 0.10], [wide * 0.42 if i < 2 else 0.03, y + tall * (0.25 if i < 2 else 0.33)]])
		tint.append_array([low.darkened(0.35), low.lerp(tip, 0.25 + 0.2 * i), low.lerp(tip, 0.1 + 0.2 * i), low.darkened(0.15) if i < 2 else tip])
	out.append([0.0, tall * 1.0])
	tint.append(tip)
	Round.lathe(k, Transform3D(Basis(Vector3.UP, salt), at), out, tint, 10)
