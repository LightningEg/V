extends Node3D
## Building view from the art pipeline (`assets/models/buildings/<kind>_l<level>.glb`, `<kind>_site_frame.glb`).
## Same runtime-GLTF approach as `actor_model.gd` (importer "keep"), shared .tres materials per surface.
## Purely visual: collision, footprint and access stay with the existing building code. If no model exists for a
## kind/level, `create()` returns null and callers keep the procedural box look.
const ROOT := "res://assets/models/buildings/"
const MATERIALS := {
	"palette": "res://assets/materials/palette.tres",
	"palette_emissive": "res://assets/materials/palette_emissive.tres",
	"shadow": "res://assets/materials/shadow.tres",
	"glow": "res://assets/materials/glow.tres",
}
## Models are authored for a footprint of (cells * CELL_METRES) metres, origin at the footprint centre, front +Z.
const CELL_METRES := 2.0
## Radians per second for animated parts while the station is working.
const BLADE_SPIN := 14.0
static var _parsed: Dictionary = {}
static var _materials: Dictionary = {}
var kind := ""
var level := 1
var blade: Node3D
var height := 0.0

static func path_for(kind_id: String, level_id: int) -> String:
	return ROOT + ("%s_site_frame.glb" % kind_id if level_id <= 0 else "%s_l%d.glb" % [kind_id, level_id])

static func has_model(kind_id: String, level_id: int) -> bool:
	return FileAccess.file_exists(path_for(kind_id, level_id))

## Place the model for kind/level (level 0 = construction frame) inside rect, facing the access point.
static func create(parent: Node3D, kind_id: String, level_id: int, rect: Rect2, access: Vector3, cells: Vector2i) -> Node3D:
	var scene := _instance(path_for(kind_id, level_id))
	if scene == null:
		return null
	var view := (load("res://scripts/view/building_model.gd") as GDScript).new() as Node3D
	view.name = "Model"
	view.kind = kind_id
	view.level = level_id
	var center := rect.get_center()
	view.position = Vector3(center.x, 0.0, center.y)
	# Front (+Z) faces the access point; footprint scale maps authored cells onto the placed rect.
	var dir := Vector2(access.x - center.x, access.z - center.y)
	var yaw := atan2(dir.x, dir.y) if dir.length() > 0.01 else 0.0
	var turned := absf(sin(yaw)) > 0.7
	var authored := Vector2(cells.x, cells.y) * CELL_METRES
	if turned:
		authored = Vector2(authored.y, authored.x)
	var s := minf(rect.size.x / maxf(authored.x, 0.01), rect.size.y / maxf(authored.y, 0.01))
	view.rotation.y = snappedf(yaw, PI / 2.0)
	scene.scale = Vector3.ONE * s
	view.add_child(scene)
	parent.add_child(view)
	_apply_materials(scene)
	view.blade = scene.find_child("saw_blade", true, false) as Node3D
	var top := 0.0
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		if mi.name.ends_with("-colonly"):
			mi.visible = false
			continue
		top = maxf(top, mi.get_aabb().end.y * s)
	view.height = top
	return view

## Spin moving parts while the station works (view only; call every frame).
func animate(delta: float, working: bool) -> void:
	if blade != null and working:
		blade.rotate_object_local(Vector3.FORWARD, BLADE_SPIN * delta)

static func _instance(path: String) -> Node3D:
	if not _parsed.has(path):
		_parsed[path] = null
		if FileAccess.file_exists(path):
			var document := GLTFDocument.new()
			var state := GLTFState.new()
			if document.append_from_file(path, state) == OK:
				_parsed[path] = [document, state]
	var pair: Variant = _parsed[path]
	if pair == null:
		return null
	return (pair[0] as GLTFDocument).generate_scene(pair[1]) as Node3D

static func _material(name: String) -> Material:
	if not _materials.has(name):
		_materials[name] = load(MATERIALS[name]) if MATERIALS.has(name) and ResourceLoader.exists(MATERIALS[name]) else null
	return _materials[name]

static func _apply_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		if mesh != null:
			for i in range(mesh.get_surface_count()):
				var source := mesh.surface_get_material(i)
				var shared := _material(source.resource_name) if source != null else null
				if shared != null:
					(node as MeshInstance3D).set_surface_override_material(i, shared)
	for child in node.get_children():
		_apply_materials(child)
