extends RefCounted
## ART SAMPLE: the one material of the new look and its light. Every model carries its colours and its soft corner
## shade in its corners (vertex colours), so a whole building, tree or person is one draw call and needs no picture.
## Works in GL Compatibility; nothing here needs more than one light and one shadow picture.
const SoftNoise := preload("res://scripts/view/look/soft_noise.gd")

## Light runs softly round a shape; turned-away sides get a warm glow from the ground, edges a thin light rim.
## The alpha of a colour under 1 means: it shines by itself (lamps, eyes of the infected).
const SOFT := """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
uniform float rim = 0.10;
uniform vec3 bounce : source_color = vec3(0.62, 0.50, 0.30);
varying float up;
void vertex(){ up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y; }
void fragment(){
	vec3 c = COLOR.rgb;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = 0.45;
	EMISSION = c * bounce * 0.16 * clamp(0.5 - 0.5 * up, 0.0, 1.0) + (c * 0.6 + 0.08) * rim * edge * edge * edge + c * (1.0 - COLOR.a) * 0.9;
}
"""
static var _soft: ShaderMaterial
static var _people: ShaderMaterial

static func material() -> ShaderMaterial:
	if _soft == null:
		_soft = _made(0.10)
	return _soft

static func people() -> ShaderMaterial:
	if _people == null:
		_people = _made(0.55)
	return _people

static func _made(rim: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = SOFT
	mat.set_shader_parameter("rim", rim)
	return mat

# --- the light ------------------------------------------------------------------------------------
## A warm sun not too low, a clear soft sky in the shade: shadows are blue-green and light, never black.
static func light(environment: Environment, sun: DirectionalLight3D) -> void:
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#cfd8b0")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c4d6ec")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 0.95
	environment.tonemap_white = 6.0
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.10
	environment.adjustment_saturation = 1.10
	environment.fog_enabled = true
	environment.fog_light_color = Color("#e6dcb4")
	environment.fog_density = 0.0035
	environment.fog_sky_affect = 0.0
	sun.rotation_degrees = Vector3(-47, -38, 0)
	sun.light_color = Color("#ffe3b4")
	sun.light_energy = 1.28
	sun.shadow_blur = 2.4
	sun.shadow_opacity = 0.86

# --- the ground -----------------------------------------------------------------------------------
## One plane, painted in large soft patches. A small picture ("marks", four points a metre) says where paths run (red),
## what stands close by and takes light away (green) and where the grass is worn (blue): paths, their edges and the
## soft shade round everything cost no draw call and no second layer.
const GROUND := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform vec3 grass : source_color = vec3(0.37, 0.52, 0.25);
uniform vec3 light_grass : source_color = vec3(0.47, 0.58, 0.28);
uniform vec3 deep_grass : source_color = vec3(0.27, 0.44, 0.24);
uniform vec3 sand : source_color = vec3(0.71, 0.55, 0.35);
uniform vec3 sand_dark : source_color = vec3(0.60, 0.44, 0.27);
uniform sampler2D marks : filter_linear, repeat_disable;
uniform vec4 area = vec4(-24.0, -24.0, 48.0, 48.0);
varying vec3 wpos;
NOISE
void vertex(){ wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = wpos.xz;
	float big = fbm(p * 0.11);
	float mid = fbm(p * 0.34 + 7.3);
	float fine = noise(p * 2.3);
	vec3 m = texture(marks, (p - area.xy) / area.zw).rgb;
	vec3 c = mix(deep_grass, grass, smoothstep(0.30, 0.44, big + 0.10 * mid));
	c = mix(c, light_grass, smoothstep(0.50, 0.60, mid + 0.12 * big) * 0.75);
	c *= 0.97 + 0.06 * fine;
	float wob = (mid - 0.44) * 0.95 + (fine - 0.5) * 0.18;
	c = mix(c, mix(light_grass, sand, 0.55), 0.8 * smoothstep(0.35, 0.75, m.b + wob));
	float way = m.r + wob;
	c = mix(c, deep_grass * 0.92, 0.55 * smoothstep(0.26, 0.44, way)); // a darker rim of grass, as if drawn with a brush
	vec3 s = mix(sand_dark, sand, smoothstep(0.46, 0.80, way + 0.2 * (fine - 0.5)));
	s = mix(s, sand * 1.10, smoothstep(0.66, 0.74, noise(p * 3.1 + 5.0)) * 0.6);
	c = mix(c, s, smoothstep(0.43, 0.51, way));
	c *= mix(vec3(1.0), vec3(0.50, 0.56, 0.56), m.g); // the shade of things that stand here, cool and never black
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""

static func ground(marks: Image, area: Rect2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SoftNoise.shader(GROUND)
	mat.set_shader_parameter("marks", ImageTexture.create_from_image(marks))
	mat.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	return mat

## `ways`: [from, to, half width]; `spots`: [middle, half size, round corner, how dark]; `worn`: [middle, radius].
static func marks(area: Rect2, ways: Array, spots: Array, worn: Array, points: int = 4) -> Image:
	var size := Vector2i(area.size * points)
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for y in size.y:
		for x in size.x:
			var p := area.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / points
			var c := Color(0, 0, 0)
			for w in ways:
				var near := Geometry2D.get_closest_point_to_segment(p, w[0], w[1])
				c.r = maxf(c.r, 1.0 - smoothstep(float(w[2]) - 0.55, float(w[2]) + 0.55, p.distance_to(near)))
			for s in spots:
				var q: Vector2 = (p - s[0]).abs() - (s[1] as Vector2) + Vector2(s[2], s[2])
				var d := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - float(s[2])
				c.g = maxf(c.g, (1.0 - smoothstep(-0.25, 0.55, d)) * float(s[3]))
			for w in worn:
				c.b = maxf(c.b, 1.0 - smoothstep(float(w[1]) * 0.45, float(w[1]), p.distance_to(w[0])))
			out.set_pixel(x, y, c)
	return out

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
