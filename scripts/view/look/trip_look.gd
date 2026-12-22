extends RefCounted
## What trips leave in the world: a small camp where Guards left the valley, and the found part beside its machine.
## View only: read from sim.trips, made new only when something changed. One mesh per part kind, shared.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const Recruit := preload("res://scripts/actors/recruit.gd")
const STEEL := Color("#8b979b")
const DARK := Color("#3f4a4c")
const BRASS := Color("#d6a84a")
static var _part_mesh: Dictionary = {}
static var _camp_mesh: Array = []

# --- the camp at the edge -------------------------------------------------------------------------
static func camp(world: Node, trip: Dictionary) -> void:
	var node := world.get_node_or_null("TripCamp") as Node3D
	if trip.is_empty():
		if node != null:
			node.hide()
		return
	if node == null:
		if _camp_mesh.is_empty():
			_camp_mesh = _build_camp()
		node = Node3D.new()
		node.name = "TripCamp"
		for i in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = _camp_mesh[i]
			mi.material_override = MeshKit.glow_material() if i == 1 else MeshKit.material()
			if i == 1:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mi)
		world.add_child(node)
	node.position = trip["exit"]
	node.show()

static func _build_camp() -> Array:
	var k := MeshKit.new()
	var g := MeshKit.new()
	var wood: Color = Color("#6e5134")
	# A pole with a pennant, a signpost, a fire with two logs to sit on, a pack and a tent.
	k.post(Vector3(-1.5, 0, -0.9), 0.05, 2.6, wood)
	k.gable(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-1.08, 2.3, -0.9)), Vector3(0.05, 0.8, 0.5), Color("#c9543f"))
	k.gable(Transform3D(Basis(Vector3.UP, 0.35), Vector3(1.5, 0.6, -1.2)), Vector3(1.9, 1.2, 1.7), Color("#8a9a6b"))
	k.block(Vector3(1.23, 0.4, -0.37), Vector3(0.5, 0.75, 0.05), DARK, 0.35)
	for i in 7:
		var a := TAU * float(i) / 7.0
		k.block(Vector3(cos(a) * 0.36, 0.07, 0.9 + sin(a) * 0.36), Vector3(0.17, 0.14, 0.15), Color("#77746b"), a)
	k.log_x(Vector3(0, 0.1, 0.9), 0.06, 0.5, wood, 0.5)
	k.log_x(Vector3(0, 0.14, 0.9), 0.06, 0.5, wood, -0.7)
	g.cylinder(Transform3D(Basis(), Vector3(0, 0.36, 0.9)), 0.17, 0.0, 0.45, Color("#ff9d3d"), 6)
	g.cylinder(Transform3D(Basis(), Vector3(0.05, 0.27, 0.95)), 0.1, 0.0, 0.3, Color("#ffe08a"), 5)
	k.log_x(Vector3(-0.95, 0.16, 1.1), 0.16, 1.0, wood.lightened(0.08), PI * 0.5)
	k.block(Vector3(0.9, 0.2, 0.5), Vector3(0.36, 0.4, 0.26), Color("#a3683f"), 0.4)
	k.block(Vector3(0.9, 0.44, 0.5), Vector3(0.4, 0.1, 0.3), Color("#d9c9a0"), 0.4)
	return [k.commit(), g.commit()]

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
	match part:
		"motor":
			k.block(Vector3(0, 0.08, 0), Vector3(0.7, 0.16, 0.56), DARK)
			k.block(Vector3(0, 0.44, 0), Vector3(0.6, 0.56, 0.46), Color("#c9733a"))
			k.block(Vector3(0, 0.75, -0.04), Vector3(0.44, 0.08, 0.3), DARK)
			k.post(Vector3(0.22, 0.72, -0.12), 0.06, 0.5, STEEL)
			k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.42, 0.24)), 0.25, 0.25, 0.06, STEEL, 10)
			var fan := MeshKit.new()
			for i in 4:
				fan.box(Transform3D(Basis(Vector3.BACK, PI * 0.25 * float(i)), Vector3.ZERO), Vector3(0.4, 0.07, 0.03), Color("#f0e6c8"))
			return [k.commit(), fan.commit()]
		"solar":
			k.post(Vector3(0, 0, 0), 0.06, 1.5, STEEL)
			var tilt := Basis(Vector3.RIGHT, 0.62)
			k.box(Transform3D(tilt, Vector3(0, 1.55, 0)), Vector3(1.25, 0.06, 0.8), STEEL)
			for x in 3:
				for z in 2:
					k.box(Transform3D(tilt, Vector3(0, 1.55, 0) + tilt * Vector3(-0.4 + 0.4 * x, 0.05, -0.19 + 0.38 * z)), Vector3(0.36, 0.03, 0.34), Color("#2f5f96") if (x + z) % 2 else Color("#3b75b0"))
			k.block(Vector3(0, 0.3, 0.12), Vector3(0.3, 0.36, 0.16), Color("#d9c9a0"))
		_:
			k.block(Vector3(0, 0.06, 0), Vector3(0.44, 0.12, 0.34), DARK)
			k.post(Vector3(0, 0.1, 0), 0.06, 0.7, STEEL)
			var face := Basis(Vector3.RIGHT, PI * 0.5 - 0.25)
			k.cylinder(Transform3D(face, Vector3(0, 0.98, 0)), 0.34, 0.34, 0.14, BRASS, 12)
			k.cylinder(Transform3D(face, Vector3(0, 0.99, 0.08)), 0.26, 0.26, 0.04, Color("#f4ecd4"), 12)
			k.box(Transform3D(Basis(Vector3.RIGHT, -0.25) * Basis(Vector3.BACK, -0.7), Vector3(0.05, 1.03, 0.12)), Vector3(0.04, 0.24, 0.03), Color("#b43c2f"))
			k.post(Vector3(-0.2, 0.1, 0), 0.03, 0.55, BRASS)
	return [k.commit()]
