extends RefCounted
## The one material of the look (2026-12-23, owner: "rounded, functional over pretty"). Every model carries its colours and its soft corner
## shade in its corners (vertex colours), so a whole building, tree or person is one draw call and needs no picture.
## Works in GL Compatibility; nothing here needs more than one light and one shadow picture.

const Baked := preload("res://scripts/view/baked.gd")
## Light runs softly round a shape; turned-away sides get a warm glow from the ground, edges a thin light rim.
## The alpha of a colour under 1 means: it shines by itself (lamps, eyes of the infected).
const SOFT := """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabledMODE;
uniform float rim = 0.10;
uniform vec3 tint = vec3(1.0);
uniform float dye = 0.0; // how far the colours give way to the tint (skins of the infected)
uniform vec3 bounce : source_color = vec3(0.62, 0.50, 0.30);
varying float up;
void vertex(){ up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y; }
void fragment(){
	vec3 c = COLOR.rgb;
	c = mix(c, (dot(c, vec3(0.35, 0.5, 0.15)) * 1.1 + 0.02) * tint, dye * step(0.95, COLOR.a));
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = 0.45;
	EMISSION = c * bounce * 0.16 * clamp(0.5 - 0.5 * up, 0.0, 1.0) + (c * 0.6 + 0.08) * rim * edge * edge * edge + c * (1.0 - COLOR.a) * 0.9;
END}
"""
static var _soft: ShaderMaterial
static var _people: Dictionary = {}
static var _ghosts: Dictionary = {}
static var _shaders: Dictionary = {}

static func material() -> ShaderMaterial:
	if _soft == null:
		_soft = made(0.10)
	return _soft

## Figures have a stronger rim, so they stand out from the ground. `tint`: the skin of one kind of infected.
static func people(tint: Color = Color.WHITE) -> ShaderMaterial:
	if not _people.has(tint):
		_people[tint] = made(0.55)
		_people[tint].set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
		_people[tint].set_shader_parameter("dye", 0.0 if tint == Color.WHITE else 0.8)
	return _people[tint]

## The see-through twin of one of these materials (null for any other material).
static func ghost(from: Material, alpha: float) -> ShaderMaterial:
	if not from is ShaderMaterial or from.shader != _shaders.get(false):
		return null
	if not _ghosts.has(from):
		var made := made(float(from.get_shader_parameter("rim")), true)
		made.render_priority = 3 # after the danger rings on the ground, or it would cut a hole into them
		_ghosts[from] = made
	_ghosts[from].set_shader_parameter("alpha", alpha)
	return _ghosts[from]

static func made(rim: float, clear: bool = false) -> ShaderMaterial:
	if not _shaders.has(clear):
		_shaders[clear] = Shader.new()
		_shaders[clear].code = SOFT.replace("MODE;", ", depth_draw_always;\nuniform float alpha = 0.3;" if clear else ";").replace("END", "\tALPHA = alpha;\n" if clear else "")
	var mat := ShaderMaterial.new()
	mat.shader = _shaders[clear]
	mat.set_shader_parameter("rim", rim)
	return mat

# --- files ----------------------------------------------------------------------------------------
static var _meshes: Dictionary = {}
## The one mesh of a model file (assets/models/plants/*.glb), read once.
static func model(path: String) -> Mesh:
	if not _meshes.has(path):
		_meshes[path] = Baked.mesh("mesh_" + path.get_file(), _read.bind(path))
	return _meshes[path]

static func _read(path: String) -> Mesh:
	var packed := Baked.scene(path)
	if packed == null:
		return null
	var found: Mesh = null
	var scene := packed.instantiate()
	for node in [scene] + scene.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D:
			found = node.mesh
	scene.free()
	return found

# --- soft shade in the corners, worked out once ---------------------------------------------------
const CELL := 0.11
const LOOKS := 18
## Darkens the corners of a mesh by what stands close to them. Done once a model (about 0.05 s on a desktop): the finished game would
## keep the result in a file.
static func shaded(source: Mesh, strength: float = 0.62) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var corners: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var box := source.get_aabb().grow(CELL * 2.0)
	var size := Vector3i((box.size / CELL).ceil())
	var full := PackedByteArray()
	full.resize(size.x * size.y * size.z)
	for i in range(0, corners.size(), 3):
		var a := points[corners[i]]
		var u := points[corners[i + 1]] - a
		var v := points[corners[i + 2]] - a
		var steps := clampi(ceili(maxf(u.length(), maxf(v.length(), (u - v).length())) / (CELL * 0.8)), 1, 40)
		for s in steps + 1:
			for t in steps + 1 - s:
				var c := Vector3i((a + u * (float(s) / steps) + v * (float(t) / steps) - box.position) / CELL)
				full[(c.y * size.z + c.z) * size.x + c.x] = 1
	var ways: Array[Vector3] = []
	for i in LOOKS: # spread evenly over a ball
		var h := 1.0 - 2.0 * (i + 0.5) / LOOKS
		ways.append(Vector3(cos(2.39996 * i) * sqrt(1.0 - h * h), h, sin(2.39996 * i) * sqrt(1.0 - h * h)))
	for i in points.size():
		if colors[i].a < 0.9:
			continue
		var from := points[i] + normals[i] * CELL * 1.7
		var all := 0.0
		var hidden := 0.0
		for w in ways:
			var weight := w.dot(normals[i]) + 0.15
			if weight <= 0.0:
				continue
			all += weight
			for s in [0.13, 0.27, 0.45, 0.7]:
				var p: Vector3 = from + w * s
				if p.y < 0.0:
					hidden += weight * 0.45 # the ground takes light too, but it is bright
					break
				var c := Vector3i((p - box.position) / CELL)
				if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= size.x or c.y >= size.y or c.z >= size.z:
					break
				if full[(c.y * size.z + c.z) * size.x + c.x] == 1:
					hidden += weight * (1.0 - s * 0.75)
					break
		var light := 1.0 - strength * hidden / maxf(all, 0.001)
		var now := colors[i]
		colors[i] = Color(now.r * light, now.g * light, now.b * light * (0.9 + 0.1 * light), now.a)
	arrays[Mesh.ARRAY_COLOR] = colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out
