extends RefCounted
## Gives a mesh its lighter versions (levels of detail). The engine picks one by itself as long as the difference on the
## screen is about a pixel. Corners that are the same are also stored once, so the graphics chip does each only once.
## Used by bake_models.gd: too slow for a running game.
const LEAST := 150 # triangles: below this it is not worth it
static var before := 0
static var after := 0 # triangles of the lightest versions

static func everything(what: Resource, seen: Dictionary) -> void:
	if what is ArrayMesh:
		of(what, seen)
	elif what is PackedScene:
		var node: Node = what.instantiate()
		for part in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
			if part.mesh is ArrayMesh:
				of(part.mesh, seen)
		node.free()
	elif what != null and what.has_meta("set"):
		_inside(what.get_meta("set"), seen)

static func _inside(value: Variant, seen: Dictionary) -> void:
	if value is ArrayMesh:
		of(value, seen)
	elif value is Array:
		for one in value:
			_inside(one, seen)
	elif value is Dictionary:
		for key in value:
			_inside(value[key], seen)

## The mesh stays the same object; only its surfaces are stored anew.
static func of(mesh: ArrayMesh, seen: Dictionary) -> void:
	if seen.has(mesh):
		return
	seen[mesh] = true
	if mesh.get_blend_shape_count() > 0:
		return
	var rows := []
	for i in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return
		rows.append([mesh.surface_get_arrays(i), mesh.surface_get_material(i), mesh.surface_get_name(i), mesh.surface_get_format(i)])
	mesh.clear_surfaces()
	for row in rows:
		var arrays: Array = row[0]
		if arrays[Mesh.ARRAY_INDEX] == null:
			var st := SurfaceTool.new()
			st.create_from_arrays(arrays)
			st.index()
			st.optimize_indices_for_cache()
			arrays = st.commit_to_arrays()
		var full: int = arrays[Mesh.ARRAY_INDEX].size() / 3
		var lods := _lods(arrays) if full >= LEAST else {}
		before += full
		var least := full
		for error in lods:
			least = mini(least, lods[error].size() / 3)
		after += least
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, int(row[3]) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		var at := mesh.get_surface_count() - 1
		mesh.surface_set_material(at, row[1])
		mesh.surface_set_name(at, row[2])

static func _lods(arrays: Array) -> Dictionary:
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
		shape[slot] = arrays[slot]
	if arrays[Mesh.ARRAY_NORMAL] == null:
		return {}
	# The engine keeps corners apart whose place in the picture differs, not those whose colour does: told as a place.
	if arrays[Mesh.ARRAY_COLOR] != null:
		var places := PackedVector2Array()
		for c in arrays[Mesh.ARRAY_COLOR]:
			places.append(Vector2(c.r + c.g * 7.0, c.b + c.a * 7.0))
		shape[Mesh.ARRAY_TEX_UV] = places
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, shape)
	maker.generate_lods(60.0, 25.0, [])
	var lods := {}
	for i in maker.get_surface_lod_count(0):
		lods[maker.get_surface_lod_size(0, i)] = maker.get_surface_lod_indices(0, i)
	return lods
