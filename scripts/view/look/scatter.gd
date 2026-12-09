extends RefCounted
## Ground scatter: grass tufts, dry tufts and pebbles in two cheap batches (MultiMesh).
## Looks only: no collision, no gameplay. Skips your starting land so building tiles stay clean.
## Tune COUNT and the colours; set COUNT to 0 to turn it off.
const COUNT := 700
const TOWN_HALF := 8.3          # half-size of the home section (m); scatter stays outside it
const SEED := 7341

static func build(world: Node) -> void:
	if world.get_node_or_null("LookScatter") != null or COUNT <= 0:
		return
	var ground := world.get_node_or_null("Ground") as Node3D
	var half := 48.0
	var centre := Vector3.ZERO
	if ground:
		var meshes := ground.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty():
			var box := (meshes[0] as MeshInstance3D).get_aabb()
			half = box.size.x * 0.5 - 1.0
			centre = ground.global_position
	var root := Node3D.new()
	root.name = "LookScatter"
	world.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var tufts: Array[Transform3D] = []
	var tuft_colours: Array[Color] = []
	var stones: Array[Transform3D] = []
	for i in range(COUNT):
		var p := Vector3(centre.x + rng.randf_range(-half, half), 0.0, centre.z + rng.randf_range(-half, half))
		if absf(p.x) < TOWN_HALF and absf(p.z) < TOWN_HALF:
			continue
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		if rng.randf() < 0.8:
			var s := rng.randf_range(0.7, 1.4)
			tufts.append(Transform3D(basis.scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), p))
			tuft_colours.append(Color("#5f6b3d") if rng.randf() < 0.6 else Color("#8f8650"))
		else:
			var s2 := rng.randf_range(0.08, 0.22)
			stones.append(Transform3D(basis.scaled(Vector3(s2 * 1.4, s2 * 0.6, s2)), p + Vector3(0, s2 * 0.2, 0)))
	root.add_child(_batch("Tufts", _tuft_mesh(), tufts, tuft_colours))
	var grey: Array[Color] = []
	for i in range(stones.size()):
		grey.append(Color("#7d7a70") if i % 3 else Color("#615f58"))
	root.add_child(_batch("Pebbles", _stone_mesh(), stones, grey))

static func _batch(name: String, mesh: Mesh, items: Array[Transform3D], colours: Array[Color]) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in range(items.size()):
		mm.set_instance_transform(i, items[i])
		mm.set_instance_color(i, colours[i])
	var inst := MultiMeshInstance3D.new()
	inst.name = name
	inst.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst

static func _tuft_mesh() -> Mesh:
	# Five thin blades leaning outwards: reads as grass from the game camera.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		var a := float(i) * TAU / 5.0
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x) * 0.035
		var tip := dir * 0.12 + Vector3(0, 0.28 + 0.06 * float(i % 2), 0)
		st.set_normal(Vector3.UP)
		st.add_vertex(-side)
		st.set_normal(Vector3.UP)
		st.add_vertex(side)
		st.set_normal(Vector3.UP)
		st.add_vertex(tip)
	return st.commit()

static func _stone_mesh() -> Mesh:
	var m := SphereMesh.new()
	m.radial_segments = 6
	m.rings = 3
	m.radius = 1.0
	m.height = 2.0
	return m
