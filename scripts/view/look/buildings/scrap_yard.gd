extends RefCounted
## SCRAP YARD: scrap comes from here by itself. A heap of old iron and a yellow crane whose magnet swings from the
## heap to the bin and back. Rounded style (round_kit.gd).
##  L1 a low heap, a small crane, a low bin, tyres.  L2 a higher heap with an old car, a crane with a driver's cab.
##  L3 a mountain, a tall lattice crane with a lamp, a big bin and pressed bales.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hz := size.y * 0.5
	var ground := Round.paint("#7d8187")
	var yellow := Round.paint("#e3a51c")
	var dark := Round.paint("#525a63")
	var steel := Round.paint("#8d98a3")
	var rust := Round.paint("#a5512f")
	var blue := Round.paint("#3f6f96")
	var teal := Round.paint("#4f9a93")
	var rubber := Round.paint("#55585f")
	var red := Round.paint("#c8452f")
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, ground)
	# --- the heap ---
	var heap := {"at": Vector3(-0.72, 0.08, -0.66), "half": [Vector2(0.88, 0.88), Vector2(1.0, 1.02), Vector2(1.1, 1.12)][level - 1], "tall": [0.6, 1.1, 1.65][level - 1]}
	Round.pile(k, heap["at"], heap["half"], heap["tall"], Round.paint("#75605a"), Round.paint("#a8785c"), 2.0, 0.14, 18, 7)
	var things: Array = [ # [what, degrees round the heap, how far out, size, colour]
		["gear", 75, 0.52, 0.42, steel], ["tyre", 20, 0.62, 0.34, rubber], ["plate", 125, 0.5, 0.62, blue],
		["pipe", 160, 0.35, 0.95, steel], ["gear", -60, 0.45, 0.34, rust], ["plate", 45, 0.22, 0.5, rust.lightened(0.1)],
		["plate", -120, 0.5, 0.7, teal], ["tyre", 200, 0.6, 0.34, rubber], ["pipe", 95, 0.8, 0.7, rust]]
	if level >= 2:
		things.append_array([["drum", 48, 0.7, 0.24, red], ["pipe", 10, 0.4, 0.7, teal], ["gear", 140, 0.72, 0.3, yellow.darkened(0.15)], ["plate", 100, 0.32, 0.55, steel]])
	if level >= 3:
		things.append_array([["tyre", 118, 0.62, 0.36, rubber], ["gear", 35, 0.42, 0.36, steel], ["pipe", -30, 0.3, 1.0, steel], ["plate", 70, 0.76, 0.5, teal.darkened(0.1)]])
	for i in things.size():
		_thing(k, heap, things[i], i)
	if level >= 2:
		var up: float = heap["tall"]
		_car(k, Transform3D(Basis.from_euler(Vector3(0.22, 0.5, -0.16)), heap["at"] + Vector3(-0.02, up - 0.04, 0.0)), teal, dark, steel)
	# --- the crane: a foot that stands, and everything above it that swings ---
	var foot := Vector3(0.98, 0.08, -0.98)
	var tall: float = [0.42, 0.62, 0.95][level - 1]
	Round.block(k, foot + Vector3(0, 0.08, 0), Vector3(1.05, 0.18, 1.05), 0.07, dark)
	Round.lathe(k, Transform3D(Basis(), foot), [[0.42, 0.1], [0.34, 0.24], [0.3, tall - 0.1], [0.38, tall - 0.06], [0.38, tall], [0.0, tall]], yellow.darkened(0.18), 14)
	var arm := MeshKit.new()
	arm.grounded = false
	arm.frame = Transform3D(Basis(Vector3.UP, -PI * 0.25), Vector3.ZERO) # at rest it looks between the heap and the bin
	var reach := 1.72
	var peak: float = [1.55, 2.0, 2.45][level - 1]
	var tip := Vector3(0, peak, reach)
	if level == 1:
		Round.block(arm, Vector3(0, 0.22, -0.05), Vector3(0.56, 0.42, 0.72), 0.12, yellow)
		Round.block(arm, Vector3(0, 0.26, -0.46), Vector3(0.6, 0.36, 0.26), 0.09, dark)
		Round.bar(arm, Vector3(0, 0.3, 0.2), tip, 0.17, yellow)
		Round.beam(arm, Vector3(0, 0.36, -0.3), Vector3(0, peak * 0.86, 0.1), 0.05, dark, 6)
		Round.tube(arm, [Vector3(0, peak * 0.86, 0.1), tip], 0.02, dark, 5)
	else:
		# The driver's cab to one side, the machine house behind, two rails with rungs for the arm.
		Round.block(arm, Vector3(0, 0.24, -0.12), Vector3(0.92, 0.42, 0.95), 0.12, yellow)
		Round.block(arm, Vector3(0, 0.34, -0.56), Vector3(0.96, 0.5, 0.28), 0.1, dark)
		Round.block(arm, Vector3(-0.27, 0.72, 0.12), Vector3(0.42, 0.66, 0.5), 0.1, yellow.lightened(0.12))
		Round.block(arm, Vector3(-0.27, 0.8, 0.2), Vector3(0.45, 0.36, 0.4), 0.06, Round.paint("#3f6478"))
		for sx in [-0.08, 0.36]:
			Round.beam(arm, Vector3(sx, 0.36, 0.1), Vector3(0.14 + (sx - 0.14) * 0.35, peak, reach), 0.07, yellow, 6)
		for i in range(1, 3 + level):
			var t := i / (3.0 + level)
			var mid := Vector3(0.14, 0.36, 0.1).lerp(Vector3(0.14, peak, reach), t)
			var half := 0.2 * lerpf(1.0, 0.35, t)
			Round.beam(arm, mid - Vector3(half, 0.04, 0.04), mid + Vector3(half, 0.04, 0.04), 0.035, dark, 5)
		tip.x = 0.14
		Round.beam(arm, Vector3(0.14, 0.4, -0.35), Vector3(0.14, peak * 0.92, -0.1), 0.055, dark, 6)
		Round.tube(arm, [Vector3(0.14, peak * 0.92, -0.1), tip], 0.022, dark, 5)
		Round.tube(arm, [Vector3(0.14, peak * 0.92, -0.1), Vector3(0.14, 0.5, -0.6)], 0.022, dark, 5)
	Round.lathe(arm, Transform3D(Basis(Vector3.BACK, PI * 0.5), tip + Vector3(0.09, 0, 0)), [[0.0, 0.0], [0.15, 0.0], [0.17, 0.03], [0.12, 0.09], [0.17, 0.15], [0.15, 0.18], [0.0, 0.18]], dark, 12)
	# The magnet and what sticks to it.
	var low: float = [1.3, 2.05, 2.6][level - 1] - tall - foot.y
	var m: float = [0.32, 0.37, 0.42][level - 1]
	var hang := Vector3(tip.x, low, reach)
	Round.tube(arm, [tip, hang + Vector3(0, 0.4, 0)], 0.022, dark, 5)
	for i in 3:
		var a := TAU * i / 3
		Round.tube(arm, [hang + Vector3(0, 0.42, 0), hang + Vector3(cos(a) * m * 0.7, 0.18, sin(a) * m * 0.7)], 0.018, dark, 4)
	Round.lathe(arm, Transform3D(Basis(), hang), [[0.0, 0.0], [m * 0.92, 0.0], [m, 0.03], [m, 0.08], [m, 0.08], [m, 0.16], [m, 0.16], [m * 0.9, 0.2], [m * 0.4, 0.22], [m * 0.3, 0.28], [0.0, 0.28]],
		[steel, steel, steel, steel, red, red, red, red, dark, dark, dark], 14)
	Round.gear(arm, Transform3D(Basis.from_euler(Vector3(1.2, 0.3, 0.2)), hang + Vector3(-0.12, -0.12, 0.08)), m * 0.6, 0.07, 9, steel)
	Round.box(arm, Transform3D(Basis.from_euler(Vector3(0.3, 0.7, 0.9)), hang + Vector3(0.16, -0.12, -0.05)), Vector3(0.34, 0.05, 0.22), 0.02, rust.lightened(0.1))
	if level >= 2:
		Round.beam(arm, hang + Vector3(-0.3, -0.05, -0.16), hang + Vector3(0.1, -0.26, -0.2), 0.045, teal, 6)
	# --- the bin at the front right ---
	var bin := Vector3([1.12, 1.03, 1.0][level - 1], 0.1, [1.12, 1.03, 0.98][level - 1])
	var box: Vector3 = [Vector3(1.1, 0.36, 0.9), Vector3(1.3, 0.56, 1.1), Vector3(1.42, 0.8, 1.2)][level - 1]
	var lip := blue.lightened(0.15)
	for s in [-1.0, 1.0]:
		var side := Vector3(0, 0, s * (box.z * 0.5 - 0.05))
		var end := Vector3(s * (box.x * 0.5 - 0.05), 0, 0)
		k.block(bin + side + Vector3(0, box.y * 0.5, 0), Vector3(box.x, box.y, 0.1), blue)
		k.block(bin + end + Vector3(0, box.y * 0.5, 0), Vector3(0.1, box.y, box.z - 0.02), blue)
		for x in [-0.3, 0.0, 0.3]:
			k.block(bin + side + Vector3(x * box.x, box.y * 0.46, s * 0.06), Vector3(0.09, box.y * 0.8, 0.05), blue.darkened(0.15))
		Round.beam(k, bin + side + Vector3(-box.x * 0.5, box.y, 0), bin + side + Vector3(box.x * 0.5, box.y, 0), 0.06, lip, 6)
		Round.beam(k, bin + end + Vector3(0, box.y, -box.z * 0.5), bin + end + Vector3(0, box.y, box.z * 0.5), 0.06, lip, 6)
	var load := {"at": bin + Vector3(0, box.y * 0.45, 0), "half": Vector2(box.x * 0.47, box.z * 0.47), "tall": 0.2 + box.y * 0.45}
	Round.pile(k, load["at"], load["half"], load["tall"], rust.darkened(0.3), rust, 5.0, 0.2, 12, 4)
	_thing(k, load, ["gear", 80, 0.35, 0.24, steel], 3)
	_thing(k, load, ["plate", 200, 0.4, 0.4, yellow.darkened(0.1)], 5)
	_thing(k, load, ["pipe", 320, 0.3, 0.6, teal], 6)
	# --- the front left: tyres, a drum, later pressed bales ---
	var corner := Vector3(-1.22, 0.1, hz - 0.62)
	for i in (level + 1 if level < 3 else 2):
		Round.tyre(k, Transform3D(Basis(Vector3.UP, i * 0.9), corner + Vector3(0.04 * sin(i * 2.0), 0.11 + 0.2 * i, 0.05 * cos(i * 2.0))), 0.36, 0.2, rubber, Color(0, 0, 0, 0))
	if level < 3:
		Round.barrel(k, Transform3D(Basis(), Vector3(-0.5, 0.1, hz - 0.45)), 0.22, 0.6, red, dark)
	else:
		for row in [[-0.55, 0.0, 0.0, teal], [-0.12, 0.0, 0.1, rust], [-0.35, 0.46, 0.25, steel.darkened(0.15)]]:
			_bale(k, Vector3(row[0] + 0.02, 0.32 + row[1], hz - 0.5), row[2], row[3], dark)
		# A lamp on the crane's foot for the night shift.
		glow.block(foot + Vector3(0, tall - 0.3, 0.33), Vector3(0.24, 0.14, 0.06), Pal.color("lamp_yellow"))
	return {"height": foot.y + tall + peak + 0.17, "work": bin + Vector3(-0.1, box.y + 0.35, 0),
		"flag": bin + Vector3(box.x * 0.5 - 0.15, box.y, box.z * 0.5 - 0.05),
		"spin": {"kit": arm, "at": foot + Vector3(0, tall + 0.01, 0), "axis": Vector3.UP, "speed": 0.9, "swing": 0.8}}

## One piece of scrap lying on a heap, leaning with its side.
static func _thing(k: MeshKit, heap: Dictionary, row: Array, salt: int) -> void:
	var a := deg_to_rad(row[1])
	var out: float = row[2]
	var y: float = heap["tall"] * Round.heap_height(out)
	var at: Vector3 = heap["at"] + Vector3(cos(a) * out * heap["half"].x, y, sin(a) * out * heap["half"].y)
	var n := Vector3(cos(a), 0.75, sin(a)).normalized() # what points away from the slope
	var lie := Round.along(at + n * 0.05, n) # its Y looks away from the heap
	lie.basis = lie.basis * Basis(Vector3.UP, salt * 1.7)
	var big: float = row[3]
	var color: Color = row[4]
	match row[0]:
		"gear":
			Round.gear(k, lie * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.12), Vector3.ZERO), big, big * 0.32, 8, color)
		"tyre":
			Round.tyre(k, lie, big, big * 0.55, color, Round.paint("#8d98a3"))
		"plate":
			k.box(lie * Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3.ZERO), Vector3(big, 0.06, big * 0.7), color)
		"pipe":
			var side := lie.basis.x * 0.5 + lie.basis.y * 0.85
			Round.tube(k, [at - side * 0.1, at + side * big * 0.55, at + side * big * 0.68 + lie.basis.z * big * 0.06, at + side * big * 0.72 + lie.basis.z * big * 0.24], big * 0.085, color, 8, true)
		"drum":
			Round.barrel(k, lie * Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3(0, 0.1, -big)), big, big * 2.5, color, color.darkened(0.3))

## An old car without wheels.
static func _car(k: MeshKit, xf: Transform3D, color: Color, dark: Color, steel: Color) -> void:
	Round.box(k, xf * Transform3D(Basis(), Vector3(0, 0.16, 0)), Vector3(1.35, 0.32, 0.66), 0.13, color)
	Round.box(k, xf * Transform3D(Basis(), Vector3(-0.08, 0.42, 0)), Vector3(0.72, 0.34, 0.56), 0.12, color.lightened(0.08))
	k.box(xf * Transform3D(Basis(), Vector3(-0.08, 0.42, 0)), Vector3(0.5, 0.18, 0.575), dark)
	k.box(xf * Transform3D(Basis(), Vector3(-0.08, 0.42, 0)), Vector3(0.735, 0.18, 0.4), dark)
	for sx in [-0.66, 0.66]:
		Round.beam(k, xf * Vector3(sx, 0.08, -0.35), xf * Vector3(sx, 0.08, 0.35), 0.055, steel, 6)
	for sx in [-0.42, 0.42]:
		for sz in [-0.32, 0.32]:
			Round.lathe(k, xf * Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * signf(sz)), Vector3(sx, 0.06, sz)), [[0.17, 0.03], [0.0, 0.03]], dark, 9)

## A pressed block of scrap with two straps.
static func _bale(k: MeshKit, at: Vector3, yaw: float, color: Color, strap: Color) -> void:
	Round.block(k, at, Vector3(0.42, 0.44, 0.5), 0.07, color, yaw)
	for z in [-0.12, 0.12]:
		k.block(at + Basis(Vector3.UP, yaw) * Vector3(0, 0, z), Vector3(0.44, 0.46, 0.05), strap, yaw)
