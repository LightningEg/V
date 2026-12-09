extends Node3D
const Valley = preload("res://scripts/core/valley.gd")
## Draws every resource node (Phase 3) with a handful of MultiMeshes: one per model part, so a
## map of ~100 trees, scrap piles and bushes costs about eight draw calls. Live trees, stumps,
## piles, full and picked bushes are separate parts; a hidden instance is scaled to zero.
## Presentation only: reads sim.fields and sim.resource_nodes, never changes them.
const Pal = preload("res://scripts/view/outpost_palette.gd")
var _parts: Dictionary = {}
var _shown_revision := -1
var _shown_fog := -1
var _shown_count := -1

func _ready() -> void:
	name = "ResourceNodes"
	_part("trunk", _cylinder(0.17, 0.22, 1.2, 6), Color("#765039"))
	_part("crown", _cylinder(0.02, 0.86, 1.7, 7), Color("#48694d"))
	_part("crown_top", _cylinder(0.02, 0.62, 1.15, 7), Color("#6d8d59"))
	_part("stump", _cylinder(0.24, 0.28, 0.32, 6), Color("#9d794e"))
	_part("scrap_plate", _box(Vector3(0.82, 0.3, 0.66)), Color("#66757a"))
	_part("scrap_pipe", _cylinder(0.12, 0.12, 0.75, 6), Color("#aa7959"))
	_part("bush", _cylinder(0.32, 0.5, 0.62, 7), Color("#5a8052"))
	_part("berries", _box(Vector3(0.5, 0.16, 0.5)), Color("#c4536a"))

func _part(id: String, mesh: Mesh, color: Color) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	var holder := MultiMeshInstance3D.new()
	holder.name = "Part_" + id
	holder.multimesh = multi
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Pal.snap(color)
	mat.roughness = 1.0
	holder.material_override = mat
	add_child(holder)
	_parts[id] = holder

static func _cylinder(top: float, bottom: float, height: float, sides: int) -> Mesh:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 1
	return shape

static func _box(size: Vector3) -> Mesh:
	var shape := BoxMesh.new()
	shape.size = size
	return shape

## Redraw when the node set changed (cheap check; call every frame).
func refresh(sim) -> void:
	if sim == null or sim.fields == null:
		return
	# Phase A: nodes under the fog are not drawn; the fog count changes when a section is revealed.
	var fog_key: int = sim.settlement.revealed.size()
	if sim.fields.revision == _shown_revision and sim.fields.order.size() == _shown_count and fog_key == _shown_fog:
		return
	_shown_revision = sim.fields.revision
	_shown_count = sim.fields.order.size()
	_shown_fog = fog_key
	var per_part: Dictionary = {}
	for id in _parts:
		per_part[id] = []
	var hidden := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -50, 0))
	for id in sim.fields.order:
		var node: Dictionary = sim.fields.nodes[id]
		var p: Vector3 = node["point"]
		if not sim.settlement.is_revealed(Valley.section_at(p)):
			continue
		var live: bool = int(node["units"]) > 0
		# A stable per-node turn and size so the scattered forest does not look stamped.
		var h := absi(hash(id))
		var turn := Basis(Vector3.UP, float(h % 628) / 100.0)
		var size := 0.85 + float((h / 7) % 30) / 100.0
		var basis := turn.scaled(Vector3(size, size, size))
		match str(node["kind"]):
			"wood":
				if live:
					per_part["trunk"].append(Transform3D(basis, p + Vector3(0, 0.6 * size, 0)))
					per_part["crown"].append(Transform3D(basis, p + Vector3(0, 1.85 * size, 0)))
					per_part["crown_top"].append(Transform3D(basis, p + Vector3(0, 2.6 * size, 0)))
				else:
					per_part["stump"].append(Transform3D(basis, p + Vector3(0, 0.16, 0)))
			"scrap":
				if live:
					per_part["scrap_plate"].append(Transform3D(basis, p + Vector3(0, 0.15, 0)))
					per_part["scrap_pipe"].append(Transform3D(basis * Basis(Vector3.FORWARD, PI / 2.0), p + Vector3(0, 0.42, 0)))
			"food":
				per_part["bush"].append(Transform3D(basis, p + Vector3(0, 0.31, 0)))
				if live:
					per_part["berries"].append(Transform3D(basis, p + Vector3(0, 0.66 * size, 0)))
	for id in _parts:
		var multi: MultiMesh = _parts[id].multimesh
		var list: Array = per_part[id]
		multi.instance_count = maxi(1, list.size())
		if list.is_empty():
			multi.set_instance_transform(0, hidden)
		for i in range(list.size()):
			multi.set_instance_transform(i, list[i])

## Instances drawn per part (tests and the facts screen).
func counts() -> Dictionary:
	var out := {}
	for id in _parts:
		var multi: MultiMesh = _parts[id].multimesh
		var visible_count := 0
		for i in range(multi.instance_count):
			if multi.get_instance_transform(i).basis.get_scale().x > 0.001:
				visible_count += 1
		out[id] = visible_count
	return out
