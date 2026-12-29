extends RefCounted
## Ground scatter: grass tufts, dry tufts and pebbles in two cheap batches (MultiMesh).
## Looks only: no collision, no gameplay. Skips your starting land so building tiles stay clean.
## Tune COUNT and the colours; set COUNT to 0 to turn it off.
## All three counts are for the whole valley (128 m across).
const COUNT := 1245
const TOWN_HALF := 8.3          # half-size of the home section (m); scatter stays outside it
const SEED := 7341
## Beauty pass (2026-12-20): wildflowers among the tufts, and grass that sways in a light wind (vertex shader,
## no extra draw calls). Flowers keep the town's muted palette: cream, butter, coral and dusty lilac.
const FLOWERS := 744
## Item 4 (2026-12-22): tall grass, ferns and field stones in loose groups on open land.
const CLUMPS := 712
const FLOWER_COLOURS := [Color("#fbf4e0"), Color("#ffd35c"), Color("#f2718a"), Color("#b48be0"), Color("#ffb46a")]
const SoftLook := preload("res://scripts/view/look/soft_look.gd")
const SWAY_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform float sway = 0.18;
void vertex(){
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float gust = 0.6 + 0.4 * sin(TIME * 0.35 + w.x * 0.05);
	VERTEX.x += sin(TIME * 1.7 + w.x * 0.8 + w.z * 0.5) * sway * h * gust;
	VERTEX.z += cos(TIME * 1.3 + w.z * 0.7) * sway * 0.5 * h * gust;
}
void fragment(){ ALBEDO = COLOR.rgb; ROUGHNESS = 1.0; }
"""
static var _sway_shader: Shader

static func build(world: Node) -> void:
	if world.get_node_or_null("LookScatter") != null or COUNT <= 0:
		return
	var ground := world.get_node_or_null("Ground") as Node3D
	var half := Vector2(48, 48)
	var centre := Vector3.ZERO
	if ground:
		var meshes := ground.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty():
			var box := (meshes[0] as MeshInstance3D).get_aabb()
			half = Vector2(box.size.x, box.size.z) * 0.5 - Vector2.ONE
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
		var p := Vector3(centre.x + rng.randf_range(-half.x, half.x), 0.0, centre.z + rng.randf_range(-half.y, half.y))
		if absf(p.x) < TOWN_HALF and absf(p.z) < TOWN_HALF:
			continue
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		if rng.randf() < 0.8:
			var s := rng.randf_range(0.7, 1.4)
			tufts.append(Transform3D(basis.scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), p))
			tuft_colours.append(Color("#5f8f3c") if rng.randf() < 0.6 else Color("#9aab4c"))
		else:
			var s2 := rng.randf_range(0.08, 0.22)
			stones.append(Transform3D(basis.scaled(Vector3(s2 * 1.4, s2 * 0.6, s2)), p + Vector3(0, s2 * 0.2, 0)))
	_batches(root, "Tufts", _tuft_mesh(), tufts, tuft_colours)
	var grey: Array[Color] = []
	for i in range(stones.size()):
		grey.append(Color("#a59f90") if i % 3 else Color("#837f74"))
	_batches(root, "Pebbles", _stone_mesh(), stones, grey)
	# Wildflowers: a short stem tuft plus a coloured head, in loose drifts (a few seeds, flowers near each).
	var stems: Array[Transform3D] = []
	var stem_colours: Array[Color] = []
	var heads: Array[Transform3D] = []
	var head_colours: Array[Color] = []
	var drift := Vector3.ZERO
	var drift_colour := Color.WHITE
	for i in range(FLOWERS):
		if i % 12 == 0:
			drift = Vector3(centre.x + rng.randf_range(-half.x, half.x), 0.0, centre.z + rng.randf_range(-half.y, half.y))
			drift_colour = FLOWER_COLOURS[rng.randi() % FLOWER_COLOURS.size()]
		var p2 := drift + Vector3(rng.randf_range(-2.2, 2.2), 0.0, rng.randf_range(-2.2, 2.2))
		if absf(p2.x) < TOWN_HALF and absf(p2.z) < TOWN_HALF:
			continue
		var b2 := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		var hs := rng.randf_range(0.75, 1.15)
		stems.append(Transform3D(b2.scaled(Vector3(0.45, hs, 0.45)), p2))
		stem_colours.append(Color("#5f9440"))
		var hr := rng.randf_range(0.045, 0.07)
		heads.append(Transform3D(b2.scaled(Vector3(hr, hr * 0.7, hr)), p2 + Vector3(0, 0.3 * hs, 0)))
		head_colours.append(drift_colour if rng.randf() < 0.85 else FLOWER_COLOURS[rng.randi() % FLOWER_COLOURS.size()])
	_batches(root, "FlowerStems", _tuft_mesh(), stems, stem_colours)
	_batches(root, "FlowerHeads", _stone_mesh(5, 1), heads, head_colours, false)
	var clumps: Array[Transform3D] = []
	var clump_colours: Array[Color] = []
	var boulders: Array[Transform3D] = []
	var boulder_colours: Array[Color] = []
	var spot := Vector3.ZERO
	for i in range(CLUMPS):
		if i % 8 == 0:
			spot = Vector3(centre.x + rng.randf_range(-half.x, half.x), 0.0, centre.z + rng.randf_range(-half.y, half.y))
		var p3 := spot + Vector3(rng.randf_range(-1.5, 1.5), 0.0, rng.randf_range(-1.5, 1.5))
		if absf(p3.x) < TOWN_HALF and absf(p3.z) < TOWN_HALF:
			continue
		var b3 := Basis(Vector3.UP, rng.randf_range(0.0, TAU))
		if i % 8 < 7:
			var s3 := rng.randf_range(0.8, 1.35)
			clumps.append(Transform3D(b3.scaled(Vector3(s3, s3, s3)), p3))
			clump_colours.append([Color("#d8f0c0"), Color("#ffffff"), Color("#f3f0b0")][rng.randi() % 3])
		else:
			var s4 := rng.randf_range(0.14, 0.3)
			boulders.append(Transform3D(b3.scaled(Vector3(s4 * 1.3, s4 * 0.75, s4)), p3 + Vector3(0, s4 * 0.3, 0)))
			boulder_colours.append(Color.WHITE.darkened(rng.randf_range(0.0, 0.15)))
	_batches(root, "Clumps", SoftLook.model("res://assets/models/plants/grass.glb"), clumps, clump_colours)
	_batches(root, "Boulders", SoftLook.model("res://assets/models/plants/stone_b.glb"), boulders, boulder_colours, false)

## One batch for each square of the valley: only what is near is drawn (owner, 2026-12-27: "fps drops heavily"). All of
## it in one batch was 70,000 triangles in every picture, wherever the hero stood.
const SQUARE := 32.0
static func _batches(root: Node3D, name: String, mesh: Mesh, items: Array[Transform3D], colours: Array[Color], sways: bool = true) -> void:
	var squares := {}
	for i in items.size():
		var at := Vector2i(floori(items[i].origin.x / SQUARE), floori(items[i].origin.z / SQUARE))
		if not squares.has(at):
			squares[at] = [[] as Array[Transform3D], [] as Array[Color]]
		squares[at][0].append(items[i])
		squares[at][1].append(colours[i])
	var paint: Material = null
	for at in squares:
		var one := _batch(name, mesh, squares[at][0], squares[at][1], sways)
		if paint == null:
			paint = one.material_override
		one.material_override = paint
		root.add_child(one, true)

static func _batch(name: String, mesh: Mesh, items: Array[Transform3D], colours: Array[Color], sways: bool = true) -> MultiMeshInstance3D:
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
	if sways and name != "Pebbles":
		if _sway_shader == null:
			_sway_shader = Shader.new()
			_sway_shader.code = SWAY_SHADER
		var sm := ShaderMaterial.new()
		sm.shader = _sway_shader
		inst.material_override = sm
	else:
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

static func _stone_mesh(sides: int = 6, rings: int = 3) -> Mesh:
	var m := SphereMesh.new()
	m.radial_segments = sides
	m.rings = rings
	m.radius = 1.0
	m.height = 2.0
	return m
