extends RefCounted
## A raiders' camp on a trade road: two patched tents, a fire, a red banner with a skull and the crates they took.
## View only. The road goes through the middle, so everything stands a little beside it.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Baked = preload("res://scripts/view/baked.gd")

static func build(root: Node3D, c: Vector3, turn: float) -> void:
	var made := MeshInstance3D.new()
	made.name = "Camp"
	made.mesh = Baked.mesh("raider_camp", draw)
	made.material_override = MeshKit.material()
	load("res://scripts/view/building_model.gd").of_land(made)
	made.position = c
	made.rotation.y = turn
	root.add_child(made)

static func draw() -> Mesh:
	var k := MeshKit.new()
	var red := Round.paint("#b8402f")
	var bone := Round.paint("#f0e6cf")
	var dark := Round.paint("#3f3a3c")
	Things.tent(k, Vector3(-3.0, 0, -1.3), Vector3(2.1, 1.6, 2.4), red, red.darkened(0.18), 0.5, 5)
	Things.tent(k, Vector3(3.0, 0, 0.3), Vector3(2.1, 1.6, 2.4), Round.paint("#6b5648"), Round.paint("#826a58"), -0.6, 5)
	Round.block(k, Vector3(-2.55, 1.1, -0.9), Vector3(0.5, 0.4, 0.06), 0.02, Round.paint("#d8c08a"), 1.1)
	Things.fire(k, Vector3(0, 0, 2.9), 0.5)
	Things.flame(k, Vector3(0, 0.12, 2.9), 0.27, 0.8)
	for row in [[-1.1, 3.4, 0.6], [1.0, 3.6, -0.5]]:
		var d := Vector3(cos(row[2]), 0, -sin(row[2])) * 0.5
		var at := Vector3(row[0], 0.17, row[1])
		Round.trunk(k, at - d, at + d, 0.18, Round.paint("#84644c"), Round.paint("#e8c48b"), 9)
	# the banner and its skull
	var pole := Vector3(-1.8, 0, 2.3)
	Things.banner(k, pole, 2.9, red, 0.85)
	skull(k, pole + Vector3(0, 3.0, 0), 0.24, bone, dark)
	for spot in [Vector3(2.0, 0, 2.5), Vector3(2.72, 0, 2.75), Vector3(2.35, 0.56, 2.6)]:
		Things.crate(k, spot, 0.58, Round.paint("#c08d55"), spot.x)
	Things.sack(k, Vector3(1.5, 0, 3.0), 0.24, Round.paint("#dcc48c"), red)
	for i in 5: # sharpened stakes towards the outside
		var a := 3.6 + 0.42 * i
		var out := Vector3(cos(a), 0, sin(a))
		Round.lathe(k, Round.along(out * 3.4 + Vector3(0, 0, 0.2), Vector3(out.x, 1.1, out.z)), [[0.11, 0.0], [0.1, 1.0], [0.0, 1.4]], [Round.paint("#84644c"), Round.paint("#84644c"), Round.paint("#e8c48b")], 7)
	return k.commit()

static func skull(k: MeshKit, at: Vector3, r: float, bone: Color, dark: Color) -> void:
	Things.ball(k, at, r, bone, 10, 7)
	Round.block(k, at + Vector3(0, -r * 0.8, r * 0.25), Vector3(r * 1.0, r * 0.6, r * 0.9), r * 0.2, bone.darkened(0.06))
	for sx in [-0.38, 0.38]:
		Things.ball(k, at + Vector3(sx * r, -r * 0.05, r * 0.82), r * 0.27, dark, 7, 5)
