extends RefCounted
## Gives a mesh its lighter versions (levels of detail). The engine picks one by itself as long as the difference on the
## screen is about a pixel. Corners that are the same are also stored once, so the graphics chip does each only once.
## Used by bake_models.gd: too slow for a running game.
const LEAST := 150 # triangles: below this it is not worth it
## The sun draws everything a second time for its shadow (owner, 2026-12-27: "fps drops heavily"; that was four tenths of
## the picture of a big town). For that a rough shape is enough: no small parts (window frames, flower pots), and the
## outline may be this far off, in metres.
const SHADOW_PART := 0.4
const SHADOW_OFF := 0.2
static var shadows := 0 # triangles of the shapes for the shadow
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
	var shade := ArrayMesh.new()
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
		if shade != null and arrays[Mesh.ARRAY_BONES] == null:
			_shade(shade, arrays, lods)
		else: # what bends with bones keeps its own shape
			shade = null
	if shade != null:
		mesh.shadow_mesh = shade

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

## One more surface of the shape for the shadow. The engine asks it for the same lighter version as the mesh itself, so
## it has as many of them (all the same).
static func _shade(shade: ArrayMesh, arrays: Array, lods: Dictionary) -> void:
	var rough := rough_shape(arrays)
	var corners: PackedInt32Array = rough[Mesh.ARRAY_INDEX]
	var same := {}
	for error in lods:
		same[error] = corners
	shadows += corners.size() / 3
	# A lighter version has to be smaller than the first: that one gets a triangle without any size.
	rough[Mesh.ARRAY_INDEX] = corners + PackedInt32Array([0, 0, 0])
	shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, rough, [], same)

static func rough_shape(arrays: Array) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Corners in the same place are one; what hangs together is one part.
	var known := {}
	var place := PackedInt32Array()
	place.resize(points.size())
	var spots := PackedVector3Array()
	var up := PackedInt32Array()
	for i in points.size():
		var key := Vector3i((points[i] * 500.0).round())
		if not known.has(key):
			known[key] = spots.size()
			up.append(spots.size())
			spots.append(points[i])
		place[i] = known[key]
	for t in range(0, corners.size(), 3):
		var first := _top(up, place[corners[t]])
		for j in [1, 2]:
			up[_top(up, place[corners[t + j]])] = first
	var boxes := {}
	for i in spots.size():
		var part := _top(up, i)
		boxes[part] = (boxes[part] as AABB).expand(spots[i]) if boxes.has(part) else AABB(spots[i], Vector3.ZERO)
	var kept := PackedInt32Array()
	for t in range(0, corners.size(), 3):
		if (boxes[_top(up, place[corners[t]])] as AABB).get_longest_axis_size() >= SHADOW_PART:
			for j in 3:
				kept.append(place[corners[t + j]])
	if kept.is_empty(): # small things keep their shadow
		for i in corners:
			kept.append(place[i])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in kept:
		st.add_vertex(spots[i])
	st.index()
	st.generate_normals()
	var shape := st.commit_to_arrays()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = shape[Mesh.ARRAY_VERTEX]
	out[Mesh.ARRAY_INDEX] = shape[Mesh.ARRAY_INDEX]
	if kept.size() / 3 >= LEAST:
		var maker := ImporterMesh.new()
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, shape)
		maker.generate_lods(180.0, 180.0, [])
		for i in maker.get_surface_lod_count(0):
			if maker.get_surface_lod_size(0, i) <= SHADOW_OFF and maker.get_surface_lod_indices(0, i).size() < out[Mesh.ARRAY_INDEX].size():
				out[Mesh.ARRAY_INDEX] = maker.get_surface_lod_indices(0, i)
	return out

static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		up[i] = up[up[i]]
		i = up[i]
	return i
