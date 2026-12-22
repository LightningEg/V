extends RefCounted
## LOOK PASS: the world's look in one file. Lighting, colour grading, haze, textured ground,
## region tints, quiet grid lines, ground scatter and icon bubbles. No gameplay effect.
## Hook (bootstrap_world.gd, after display_profile.apply(self)):  LookPass.install(self)
## Tune the numbers in this file; nothing else needs to change.
const Scatter := preload("res://scripts/view/look/scatter.gd")
const Bubbles := preload("res://scripts/view/look/label_bubbles.gd")
const Props := preload("res://scripts/view/look/world_props.gd")
## Daytime light. The day/night code in bootstrap_world.gd reads these instead of its old numbers.
const SUN_COLOR := Color("#ffe2bd")      # warm late-afternoon key
const SUN_ENERGY := 1.35
const AMBIENT_COLOR := Color("#b6c5d6")  # cool fill against the warm sun
const AMBIENT_ENERGY := 0.50

const GROUND_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform vec3 grass : source_color = vec3(0.36, 0.49, 0.32);
uniform vec3 dry : source_color = vec3(0.56, 0.52, 0.33);
uniform vec3 dark : source_color = vec3(0.27, 0.39, 0.26);
uniform vec3 dirt : source_color = vec3(0.50, 0.42, 0.30);
uniform float worn = 0.0;
uniform vec3 tint : source_color = vec3(0.5);
uniform float tint_mix = 0.0;
uniform float winter = 0.0;
varying vec3 wpos;
varying vec2 local;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p){
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}
float fbm(vec2 p){ float v = 0.0; float a = 0.5; for (int i = 0; i < 3; i++){ v += a * noise(p); p *= 2.03; a *= 0.5; } return v; }
void vertex(){ local = VERTEX.xz; wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = wpos.xz;
	float big = fbm(p * 0.06);
	float mid = fbm(p * 0.22 + 7.3);
	float fine = noise(p * 2.7);
	vec3 c = mix(dark, grass, smoothstep(0.30, 0.62, big));
	c = mix(c, dry, smoothstep(0.58, 0.80, mid) * 0.75);
	float bare = smoothstep(0.74, 0.86, fbm(p * 0.12 + 19.0));
	c = mix(c, dirt, clamp(bare * 0.6 + worn * (0.55 + 0.45 * mid), 0.0, 1.0));
	// A region's colour fades out in a ragged band towards the edge of its 16 m tile: no ruler-straight seams.
	float inside = 8.0 - max(abs(local.x), abs(local.y));
	c = mix(c, tint * (0.72 + 0.56 * mid), tint_mix * smoothstep(0.3, 3.4, inside + 3.0 * (big - 0.5) + 1.6 * (mid - 0.5)));
	// Meadow patches: clover and long grass, so open land is never one flat colour.
	float meadow = smoothstep(0.52, 0.66, fbm(p * 0.34 + 41.0));
	c = mix(c, mix(dark, grass, fine) * 1.08, meadow * 0.38);
	c = mix(c, vec3(0.80, 0.82, 0.82), winter * (0.55 + 0.25 * fine));
	c *= 0.92 + fine * 0.12;
	// Beauty pass (2026-12-20): slow cloud shadows drifting across the valley.
	float cloud = fbm(p * 0.022 + vec2(TIME * 0.010, TIME * 0.004));
	c *= 1.0 - 0.11 * smoothstep(0.52, 0.72, cloud);
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
"""

static func install(world: Node) -> void:
	apply(world)
	if world.get_node_or_null("LookBubbles") == null:
		var bubbles := Bubbles.new()
		bubbles.name = "LookBubbles"
		world.add_child(bubbles)
	Scatter.build(world)
	Props.build(world)

static var _ground_shader: Shader

## Seasons: call with 0.0 (none) to 1.0 (full snow) from the existing winter code.
static func set_winter(world: Node, amount: float) -> void:
	if world.get_meta("snow_amount", -1.0) == amount:
		return
	world.set_meta("snow_amount", amount)
	for mat in world.get_meta("ground_materials", []):
		mat.set_shader_parameter("winter", amount)

static func _ground_material(world: Node, worn: float = 0.0, tint: Color = Color(0.5, 0.5, 0.5), tint_mix: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = GROUND_SHADER
	mat.shader = _ground_shader
	mat.set_shader_parameter("worn", worn)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("tint_mix", tint_mix)
	world.get_meta("ground_materials").append(mat)
	return mat

## Claimed land gets the same trodden grass as the first section (it was a flat green slab).
static func own_land(world: Node, land: Node) -> void:
	if not world.has_meta("own_land"):
		return
	for m in [land] + land.find_children("*", "MeshInstance3D", true, false):
		if m is MeshInstance3D:
			m.material_override = world.get_meta("own_land")

static func apply(world: Node) -> void:
	world.set_meta("ground_materials", [])
	world.set_meta("snow_amount", -1.0)
	var env := world.get("_environment") as Environment
	if env:
		env.background_color = Color("#8f8a78")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = AMBIENT_COLOR
		env.ambient_light_energy = AMBIENT_ENERGY
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.05
		env.tonemap_white = 6.0
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.14
		env.adjustment_saturation = 1.0           # beauty pass: a little richer, still weathered
		env.fog_enabled = true
		env.fog_light_color = Color("#b3a88f")     # dusty haze toward the distance
		env.fog_light_energy = 1.0
		env.fog_density = 0.0035
		env.fog_sky_affect = 0.0
	var sun := world.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.rotation_degrees = Vector3(-38, -42, 0)   # lower, longer shadows
		sun.light_color = SUN_COLOR
		sun.light_energy = SUN_ENERGY
		sun.shadow_blur = 1.6
	var ground := world.get_node_or_null("Ground")
	if ground:
		var mat := _ground_material(world)
		for m in ground.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = mat
	# Region tiles keep their identity as a soft tint over the textured ground (no flat slabs).
	var regions := world.find_child("RegionTerrain", true, false)
	if regions:
		for tile in regions.find_children("*", "MeshInstance3D", true, false):
			var mi := tile as MeshInstance3D
			var src := mi.material_override as StandardMaterial3D
			if src == null and mi.mesh and mi.mesh.get_surface_count() > 0:
				src = mi.get_active_material(0) as StandardMaterial3D
			var tint := src.albedo_color if src else Color(0.5, 0.5, 0.5)
			(tile as MeshInstance3D).material_override = _ground_material(world, 0.0, tint, 0.35)
	# The hex flecks are replaced by the shader's own variation.
	for name in ["RegionGroundPatches", "GroundFlecks"]:
		var n := world.find_child(name, true, false)
		if n is Node3D:
			(n as Node3D).visible = false
	var territory := world.get_node_or_null("Territory")
	if territory:
		var line := StandardMaterial3D.new()
		line.albedo_color = Color(0.30, 0.26, 0.17, 0.45)   # grid stays, as quiet worn lines
		line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var worn := _ground_material(world, 0.12)                    # your land: lightly trodden, still green
		world.set_meta("own_land", worn)
		for child in territory.get_children():
			var target: Material = line if String(child.name).begins_with("GridX") else worn
			for m in child.find_children("*", "MeshInstance3D", true, false):
				(m as MeshInstance3D).material_override = target
