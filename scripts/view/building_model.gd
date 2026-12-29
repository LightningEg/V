extends Node3D
## A building: drawn in code (look/made_buildings.gd) or, for the few kinds without a script, from a file (`assets/models/buildings/<kind>_l<level>.glb`, `<kind>_site_frame.glb`).
## Same runtime-GLTF approach as `actor_model.gd` (importer "keep"), shared .tres materials per surface.
## Purely visual: collision, footprint and access stay with the existing building code. If no model exists for a
## kind/level, `create()` returns null and callers keep the procedural box look.
const ROOT := "res://assets/models/buildings/"
const Baked := preload("res://scripts/view/baked.gd")
const MadeBuildings := preload("res://scripts/view/look/made_buildings.gd")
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
## Outside "detail" a building takes its lighter versions (tools/assets/lighter.gd) at a third of the usual distance:
## side by side in the follow camera the two look the same.
const GROUP := "building_model"
const TOWN_FINE := 0.3
static var fine := 1.0
## The same for what is no building: villages, nests, camps, places, trees, piles.
const LAND_GROUP := "land_model"
static func of_land(mesh: GeometryInstance3D) -> void:
	mesh.add_to_group(LAND_GROUP)
	mesh.lod_bias = fine

static var _parsed: Dictionary = {}
static var _materials: Dictionary = {}
var kind := ""
var level := 1
var blade: Node3D
var height := 0.0
## Buildings drawn in code: where smoke leaves and where people work (local), and the part that turns.
var info: Dictionary = {}
var spin: Node3D
var spin_axis := Vector3.FORWARD
var spin_speed := 0.0
## A crane arm goes to and fro instead of round: this far to each side (radians), 0 = round and round.
var spin_swing := 0.0
var _swung := 0.0

func _take_made(scene: Node3D) -> void:
	info = scene.get_meta("info", {})
	spin = scene.get_node_or_null("Spin") as Node3D
	if spin != null:
		spin_axis = (info["spin"]["axis"] as Vector3).normalized()
		spin_speed = float(info["spin"]["speed"])
		spin_swing = float(info["spin"].get("swing", 0.0))

## A point of the building script in world space (the building's own scale is 1 and stands on the ground).
func spot(name: String) -> Vector3:
	return transform * (info[name] as Vector3) if info.has(name) else Vector3.INF

## Levels with a model of their own; a higher one wears the last with a golden pennant for each level more,
## from level 6 on two pennants and a golden star for each.
const DRAWN_LEVELS := 3
static func path_for(kind_id: String, level_id: int) -> String:
	return ROOT + ("%s_site_frame.glb" % kind_id if level_id <= 0 else "%s_l%d.glb" % [kind_id, mini(level_id, DRAWN_LEVELS)])

static func has_model(kind_id: String, level_id: int) -> bool:
	return FileAccess.file_exists(path_for(kind_id, level_id))

## Place the model for kind/level (level 0 = construction frame) inside rect, facing the access point.
## The authored footprint is measured from the model itself (rounded up to 2 m cells), so a 1x2 building authored
## with its long side as the front still fits a plot whose entry is on either the long or the short side: only
## rotations that fit the plot's proportions are used, and among those the one facing the entry best wins.
static func create(parent: Node3D, kind_id: String, level_id: int, rect: Rect2, access: Vector3, cells: Vector2i, base: int = 0) -> Node3D:
	var made := MadeBuildings.has(kind_id)
	var scene := MadeBuildings.scene(kind_id, level_id, cells, base) if made else _instance(path_for(kind_id, level_id))
	if scene == null:
		return null
	var view := (load("res://scripts/view/building_model.gd") as GDScript).new() as Node3D
	view.name = "Model"
	view.kind = kind_id
	view.level = level_id
	var center := rect.get_center()
	view.position = Vector3(center.x, 0.0, center.y)
	var bounds := _bounds(scene)
	var authored := Vector2(cells.x, cells.y) * CELL_METRES
	if not made and bounds.size.x > 0.01 and bounds.size.z > 0.01:
		authored = Vector2(ceilf((bounds.size.x + 0.15) / CELL_METRES), ceilf((bounds.size.z + 0.15) / CELL_METRES)) * CELL_METRES
	var dir := Vector2(access.x - center.x, access.z - center.y)
	dir = dir.normalized() if dir.length() > 0.01 else Vector2(0, 1)
	var plot_aspect := rect.size.x / maxf(rect.size.y, 0.01)
	var best_yaw := 0.0
	var best_score := -INF
	for yaw in [0.0, PI / 2.0, PI, -PI / 2.0]:
		var dims := authored if absf(sin(yaw)) < 0.5 else Vector2(authored.y, authored.x)
		var fits := absf(dims.x / maxf(dims.y, 0.01) - plot_aspect) < 0.2
		var score := Vector2(sin(yaw), cos(yaw)).dot(dir) + (10.0 if fits else 0.0)
		if score > best_score:
			best_score = score
			best_yaw = yaw
	var placed := authored if absf(sin(best_yaw)) < 0.5 else Vector2(authored.y, authored.x)
	var s := 1.0 if made else minf(rect.size.x / maxf(placed.x, 0.01), rect.size.y / maxf(placed.y, 0.01))
	view.rotation.y = best_yaw
	scene.scale = Vector3.ONE * s
	view.add_child(scene)
	parent.add_child(view)
	if made:
		view._take_made(scene)
	else:
		_apply_materials(scene)
	if level_id > DRAWN_LEVELS:
		view._add_pennants(level_id - DRAWN_LEVELS, maxf(bounds.end.y, 1.0) * s, authored)
	view.blade = scene.find_child("saw_blade", true, false) as Node3D
	view.height = maxf(bounds.end.y, 0.0) * s
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		if (mesh as MeshInstance3D).name.ends_with("-colonly"):
			(mesh as MeshInstance3D).visible = false
	view.add_to_group(GROUP)
	view.refine()
	return view

func refine() -> void:
	for mesh in find_children("*", "MeshInstance3D", true, false):
		mesh.lod_bias = 2.0 if spin != null and (mesh == spin or spin.is_ancestor_of(mesh)) else fine # thin sails would vanish

## Bounds of the visible meshes in the scene's own space (collision boxes excluded).
static func _bounds(scene: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mesh in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		if mi.name.ends_with("-colonly") or mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var node: Node = mi
		while node != null and node != scene:
			if node is Node3D:
				xf = (node as Node3D).transform * xf
			node = node.get_parent()
		var box := xf * mi.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out

## The ground the visible machine takes up, in world space (flat ground pieces left out); no area when unknown.
func seen_rect() -> Rect2:
	var out := Rect2()
	for mesh in find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		if mi.name.ends_with("-colonly") or mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var node: Node = mi
		while node is Node3D:
			xf = (node as Node3D).transform * xf
			if node == self:
				break
			node = node.get_parent()
		var box := xf * mi.mesh.get_aabb()
		if box.end.y < 0.35:
			continue
		var flat := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		out = flat if not out.has_area() else out.merge(flat)
	return out

## Spin moving parts while the station works (view only; call every frame).
func animate(delta: float, working: bool) -> void:
	if spin != null and working:
		if spin_swing > 0.0:
			_swung = fmod(_swung + spin_speed * delta, TAU)
			spin.basis = Basis(spin_axis, sin(_swung) * spin_swing)
		else:
			spin.rotate(spin_axis, spin_speed * delta)
	if blade != null and working:
		blade.rotate_object_local(Vector3.FORWARD, BLADE_SPIN * delta)

static var _pennants: Dictionary = {}
func _add_pennants(many: int, top: float, size: Vector2) -> void:
	if not _pennants.has(many):
		var k := preload("res://scripts/view/look/mesh_kit.gd").new()
		for i in mini(many, 2):
			var x := -0.34 * i
			k.block(Vector3(x, 0.55, 0), Vector3(0.06, 1.1, 0.06), Color("#5b4632"))
			k.block(Vector3(x + 0.17, 0.92, 0), Vector3(0.3, 0.28, 0.04), Color("#e8b83a"))
			k.block(Vector3(x, 1.14, 0), Vector3(0.12, 0.1, 0.12), Color("#ffe08a"))
		for i in many - 2:
			var at := Vector3(-0.17 + 0.42 * (float(i) - float(many - 3) * 0.5), 1.5, 0)
			for turn in 2: # two crossed squares: a star with eight points
				k.box(Transform3D(Basis(Vector3.BACK, PI * 0.25 * turn), at), Vector3(0.25, 0.25, 0.07), Color("#ffd24a"))
		_pennants[many] = k.commit()
	var flags := MeshInstance3D.new()
	flags.name = "Pennants"
	flags.mesh = _pennants[many]
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	flags.material_override = paint
	flags.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flags.position = info.get("flag", Vector3(size.x * 0.5 - 0.45, top * 0.72, size.y * 0.5 - 0.35))
	add_child(flags)

## The key of a model's file (baked.gd): [kind, level, cells] or [path].
static func key_of(row: Array) -> String:
	if row.size() == 3 and MadeBuildings.has(row[0]):
		return MadeBuildings.key_of(row[0], row[1], row[2], 0)
	return (str(row[0]) if row.size() == 1 else path_for(row[0], row[1])).trim_prefix("res://assets/models/")

## Reads one model ahead: [kind, level, cells] or [path]. False when that cost nothing (known already, or no file).
static func warm(row: Array) -> bool:
	if row.size() == 3 and MadeBuildings.has(row[0]):
		var known := MadeBuildings._made.size()
		MadeBuildings.made(row[0], row[1], row[2])
		return MadeBuildings._made.size() > known
	var path: String = row[0] if row.size() == 1 else path_for(row[0], row[1])
	if _parsed.has(path):
		return false
	var scene := _instance(path)
	if scene == null:
		return false
	scene.free()
	return true

static func _instance(path: String) -> Node3D:
	if not _parsed.has(path):
		_parsed[path] = Baked.scene(path) # every building of a kind shares its meshes, and putting one up makes no new ones
	var kept: Variant = _parsed[path]
	return (kept as PackedScene).instantiate() as Node3D if kept != null else null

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
