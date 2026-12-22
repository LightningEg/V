extends Node3D
const Valley = preload("res://scripts/core/valley.gd")
## Draws every resource node (Phase 3) with a handful of MultiMeshes: one per model part, so a
## map of ~100 trees, scrap piles and bushes costs about eight draw calls. Live trees, stumps,
## piles, full and picked bushes are separate parts; a hidden instance is scaled to zero.
## Presentation only: reads sim.fields and sim.resource_nodes, never changes them.
const Pal = preload("res://scripts/view/outpost_palette.gd")
const MeshKit = preload("res://scripts/view/look/mesh_kit.gd")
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
	_part("scrap_plate", _scrap_heap(), Color.WHITE)
	_part("scrap_pipe", _scrap_top(), Color.WHITE)
	_part("bush", _bush(), Color.WHITE)
	_part("berries", _berries(), Color.WHITE)

func _part(id: String, mesh: Mesh, color: Color) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	var holder := MultiMeshInstance3D.new()
	holder.name = "Part_" + id
	holder.multimesh = multi
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Pal.snap(color) if color != Color.WHITE else color
	mat.vertex_color_use_as_albedo = true # drawn heaps carry their colours; trees get a shade each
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

## A heap of sheet metal, an engine block and a wheel (item 4, 2026-12-22: no more plain plates).
static func _scrap_heap() -> Mesh:
	var k := MeshKit.new()
	k.cylinder(Transform3D(Basis(), Vector3(0, -0.06, 0)), 0.62, 0.42, 0.18, Color("#5b5a52"), 6)
	k.box(Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.35), Vector3(-0.18, 0.1, 0.05)), Vector3(0.75, 0.06, 0.55), Color("#7d8d93"))
	k.box(Transform3D(Basis(Vector3.UP, -0.6) * Basis(Vector3.RIGHT, 0.4), Vector3(0.2, 0.12, -0.12)), Vector3(0.6, 0.06, 0.5), Color("#a2643f"))
	k.box(Transform3D(Basis(Vector3.UP, 0.8), Vector3(0.22, 0.12, 0.24)), Vector3(0.34, 0.3, 0.28), Color("#5c6a70"))
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35), Vector3(-0.3, 0.12, 0.34)), 0.21, 0.21, 0.12, Color("#34332f"), 7)
	return k.commit()

## What sticks out of it: a bent pipe, a beam and a cog. (The part is laid on its side by refresh.)
static func _scrap_top() -> Mesh:
	var k := MeshKit.new()
	k.cylinder(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.05, 0.05, 0.0)), 0.07, 0.07, 0.8, Color("#c08457"), 4)
	k.cylinder(Transform3D(Basis(Vector3.BACK, 1.3), Vector3(0.02, -0.2, 0.12)), 0.05, 0.05, 0.6, Color("#8fa0a6"), 4)
	k.box(Transform3D(Basis(Vector3.BACK, -0.6), Vector3(-0.1, 0.12, -0.18)), Vector3(0.1, 0.7, 0.1), Color("#d2a24a"))
	return k.commit()

static func _bush() -> Mesh:
	var k := MeshKit.new()
	for lump in [[Vector3(0, -0.02, 0), 0.42, 0.6], [Vector3(-0.3, -0.12, 0.12), 0.3, 0.4], [Vector3(0.28, -0.1, 0.16), 0.32, 0.44], [Vector3(0.08, -0.1, -0.28), 0.32, 0.42]]:
		var tone := Color("#5a8052").lightened(0.06 * float(lump[1] * 10.0 - 3.0))
		k.cylinder(Transform3D(Basis(), lump[0] - Vector3(0, lump[2] * 0.12, 0)), lump[1] * 0.8, lump[1], lump[2] * 0.5, tone.darkened(0.08), 5)
		k.cylinder(Transform3D(Basis(), lump[0] + Vector3(0, lump[2] * 0.32, 0)), lump[1], lump[1] * 0.4, lump[2] * 0.4, tone, 5)
	return k.commit()

static func _berries() -> Mesh:
	var k := MeshKit.new()
	for i in 8:
		var a := 2.4 * float(i)
		var r := 0.12 + 0.034 * float(i)
		k.block(Vector3(cos(a) * r, -0.02 - 0.75 * r * r, sin(a) * r), Vector3(0.1, 0.1, 0.1), Color("#d4526b") if i % 3 else Color("#e8836f"), a)
	return k.commit()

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
			# Every tree a little lighter, darker or warmer than the next.
			var p: Vector3 = list[i].origin
			var h := absi(hash(Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0))))
			var light := 0.86 + float(h % 29) / 100.0
			multi.set_instance_color(i, Color(light * (1.0 + float(h / 31 % 14) / 100.0), light, light * 0.97))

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
