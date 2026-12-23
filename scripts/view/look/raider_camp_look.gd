extends RefCounted
## A raiders' camp on a trade road: two patched tents, a fire, a stake with a skull and the crates they took. View only.
## The road goes through the middle, so everything stands a little beside it.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const CLOTH := [Color("#8e4a3a"), Color("#6f5a45")]
const WOOD := Color("#5f4632")

static func build(root: Node3D, c: Vector3, turn: float) -> void:
	var k := MeshKit.new()
	var g := MeshKit.new()
	for i in 2:
		var at := Vector3(-3.0 + 6.0 * i, 0, -1.2 + 1.6 * i)
		var lean := Basis(Vector3.UP, 0.5 - 1.1 * i)
		k.gable(Transform3D(lean, at + Vector3(0, 0.75, 0)), Vector3(2.1, 1.5, 2.3), CLOTH[i])
		k.gable(Transform3D(lean, at + Vector3(0, 0.6, 0) + lean * Vector3(0, 0, 1.0)), Vector3(1.0, 1.1, 0.5), Color("#241c18"))
		k.block(at + Vector3(0, 1.5, 0), Vector3(0.1, 0.35, 0.1), WOOD)
	for i in 7:
		var a := TAU * i / 7.0
		k.block(Vector3(cos(a) * 0.55, 0.1, 2.9 + sin(a) * 0.55), Vector3(0.26, 0.2, 0.22), Color("#6d6a64"), a)
	k.log_x(Vector3(0, 0.16, 2.9), 0.09, 0.8, WOOD, 0.5)
	k.log_x(Vector3(0, 0.2, 2.9), 0.09, 0.8, WOOD, 2.0)
	g.cylinder(Transform3D(Basis(), Vector3(0, 0.45, 2.9)), 0.26, 0.02, 0.7, Color("#ff9a48"), 6)
	k.post(Vector3(-1.7, 0, 2.6), 0.07, 1.9, WOOD, 5)
	k.block(Vector3(-1.7, 1.95, 2.6), Vector3(0.34, 0.32, 0.34), Color("#e6dcc4"))
	k.block(Vector3(-1.7, 1.55, 2.6), Vector3(0.7, 0.07, 0.07), WOOD)
	for spot in [Vector3(2.0, 0.28, 2.5), Vector3(2.65, 0.28, 2.7), Vector3(2.3, 0.82, 2.6)]:
		k.block(spot, Vector3(0.58, 0.54, 0.54), Color("#a37a4a"), spot.x)
		k.block(spot, Vector3(0.62, 0.1, 0.57), Color("#7a5836"), spot.x)
	for made in [k.instance("Camp"), g.instance("CampFire", true)]:
		made.position = c
		made.rotation.y = turn
		root.add_child(made)
