extends RefCounted
## What trips leave in the world: a small camp where Guards left the valley, and the found part beside its machine.
## View only: read from sim.trips, made new only when something changed. One mesh per part kind, shared.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Baked = preload("res://scripts/view/baked.gd")
const Recruit := preload("res://scripts/actors/recruit.gd")
static var _part_mesh: Dictionary = {}

# --- the camp at the edge -------------------------------------------------------------------------
static func camp(world: Node, trip: Dictionary) -> void:
	var node := world.get_node_or_null("TripCamp") as Node3D
	if trip.is_empty():
		if node != null:
			node.hide()
		return
	if node == null:
		node = Node3D.new()
		node.name = "TripCamp"
		var mi := MeshInstance3D.new()
		mi.mesh = Baked.mesh("trip_camp", draw_camp)
		mi.material_override = MeshKit.material()
		node.add_child(mi)
		world.add_child(node)
	node.position = trip["exit"]
	node.show()

## A flag, a tent, a fire with a log to sit on, and a pack.
static func draw_camp() -> Mesh:
	var k := MeshKit.new()
	Things.banner(k, Vector3(-1.5, 0, -0.9), 2.7, Round.paint("#c8452f"), 0.6)
	Things.tent(k, Vector3(1.4, 0, -1.1), Vector3(1.7, 1.4, 1.9), Round.paint("#6f8048"), Round.paint("#86985a"), -0.3, 4)
	Things.fire(k, Vector3(0, 0, 0.9), 0.38)
	Things.flame(k, Vector3(0, 0.1, 0.9), 0.2, 0.55)
	Round.trunk(k, Vector3(-0.95, 0.17, 0.6), Vector3(-0.95, 0.17, 1.6), 0.18, Round.paint("#84644c"), Round.paint("#e8c48b"), 9)
	Round.block(k, Vector3(0.95, 0.24, 0.6), Vector3(0.42, 0.46, 0.3), 0.12, Round.paint("#b0704a"), 0.4)
	Round.beam(k, Vector3(0.75, 0.53, 0.68), Vector3(1.15, 0.53, 0.52), 0.1, Round.paint("#dcc48c"), 8)
	return k.commit()

# --- parts on machines ----------------------------------------------------------------------------
static func parts(sim, building_root: Node) -> void:
	if building_root == null:
		return
	for id in sim.stations:
		var group := building_root.get_node_or_null(NodePath(id))
		if group == null:
			continue
		var part := str(sim.trips.fitted.get(id, ""))
		if str(group.get_meta("part", "")) == part:
			_turn(group, sim.stations[id].state == "working")
			continue
		group.set_meta("part", part)
		var old := group.get_node_or_null("Part")
		if old != null:
			group.remove_child(old)
			old.queue_free()
		if part != "":
			var station = sim.stations[id]
			group.add_child(_make(part, Recruit.seen_rects.get(station.anchor, station.footprint), station.point))

## The fan of a Motor turns while the machine works.
static func _turn(group: Node, working: bool) -> void:
	var fan := group.get_node_or_null("Part/Fan") as Node3D
	if fan != null and working:
		fan.rotation.z += 0.9

static func _make(part: String, rect: Rect2, door: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Part"
	# At the front corner away from the door, where the camera sees it.
	var right := door.x <= rect.get_center().x
	root.position = Vector3(rect.end.x - 0.3 if right else rect.position.x + 0.3, 0.0, rect.end.y + 0.12)
	if not _part_mesh.has(part):
		_part_mesh[part] = _build_part(part)
	for i in _part_mesh[part].size():
		var mi := MeshInstance3D.new()
		mi.mesh = _part_mesh[part][i]
		mi.material_override = MeshKit.material()
		if i == 1:
			mi.name = "Fan"
			mi.position = Vector3(0, 0.42, 0.3)
		root.add_child(mi)
	return root

static func _build_part(part: String) -> Array:
	var k := MeshKit.new()
	var steel := Round.paint("#a9b3ba")
	var dark := Round.paint("#4a5058")
	var brass := Round.paint("#e6b545")
	match part:
		"motor":
			Round.block(k, Vector3(0, 0.08, 0), Vector3(0.7, 0.16, 0.56), 0.06, dark)
			Round.block(k, Vector3(0, 0.44, 0), Vector3(0.6, 0.58, 0.46), 0.14, Round.paint("#e08038"))
			Round.block(k, Vector3(0, 0.75, -0.04), Vector3(0.44, 0.1, 0.3), 0.04, dark)
			Round.lathe(k, Things.turned(Vector3(0.22, 0.7, -0.12)), [[0.06, 0.0], [0.06, 0.4], [0.1, 0.45], [0.08, 0.52], [0.0, 0.5]], steel, 8)
			Round.lathe(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.42, 0.2)), [[0.28, 0.0], [0.28, 0.08], [0.23, 0.08], [0.22, 0.04], [0.0, 0.04]], [steel, steel, steel, dark, dark], 12)
			var fan := MeshKit.new()
			fan.grounded = false
			for i in 4:
				var a := PI * 0.5 * i
				Round.box(fan, Transform3D(Basis(Vector3.BACK, a) * Basis(Vector3.RIGHT, 0.5), Vector3(cos(a), sin(a), 0) * 0.11), Vector3(0.18, 0.1, 0.025), 0.01, Round.paint("#f5efdf"))
			Things.ball(fan, Vector3.ZERO, 0.05, Round.paint("#c8452f"), 7, 4)
			return [k.commit(), fan.commit()]
		"solar":
			Round.beam(k, Vector3.ZERO, Vector3(0, 1.52, 0), 0.06, steel, 7)
			var tilt := Transform3D(Basis(Vector3.RIGHT, 0.62), Vector3(0, 1.55, 0))
			Round.box(k, tilt, Vector3(1.28, 0.07, 0.84), 0.03, steel)
			for x in 3:
				for z in 2:
					Round.box(k, tilt * Things.turned(Vector3(-0.4 + 0.4 * x, 0.04, -0.19 + 0.38 * z)), Vector3(0.37, 0.04, 0.35), 0.015, Round.paint("#3a7fd0").lightened(0.08 * ((x + z) % 2)))
			Round.block(k, Vector3(0, 0.3, 0.12), Vector3(0.32, 0.38, 0.2), 0.07, Round.paint("#f0bd45"))
		_:
			Round.block(k, Vector3(0, 0.06, 0), Vector3(0.46, 0.14, 0.36), 0.05, dark)
			Round.beam(k, Vector3(0, 0.1, 0), Vector3(0, 0.8, 0), 0.06, steel, 7)
			var face := Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.25), Vector3(0, 0.98, -0.05))
			Round.lathe(k, face, [[0.0, 0.0], [0.34, 0.0], [0.36, 0.05], [0.34, 0.15], [0.28, 0.15], [0.27, 0.12], [0.0, 0.12]], [brass, brass, brass, brass, brass, Round.paint("#f8f1de"), Round.paint("#f8f1de")], 14)
			Round.box(k, Transform3D(Basis(Vector3.RIGHT, -0.25) * Basis(Vector3.BACK, -0.7), Vector3(0.05, 1.03, 0.12)), Vector3(0.05, 0.26, 0.03), 0.01, Round.paint("#c8452f"))
	return [k.commit()]
