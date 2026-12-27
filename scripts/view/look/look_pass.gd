extends RefCounted
## LOOK PASS: the world's look in one file. Lighting, colour grading, haze, textured ground,
## region tints, quiet grid lines, ground scatter and icon bubbles. No gameplay effect.
## Hook (bootstrap_world.gd, after display_profile.apply(self)):  LookPass.install(self)
## Tune the numbers in this file; nothing else needs to change.
const Valley := preload("res://scripts/core/valley.gd")
const Scatter := preload("res://scripts/view/look/scatter.gd")
const Bubbles := preload("res://scripts/view/look/label_bubbles.gd")
const SoftNoise := preload("res://scripts/view/look/soft_noise.gd")
const Props := preload("res://scripts/view/look/world_props.gd")
## Daytime light. The day/night code in bootstrap_world.gd reads these instead of its old numbers.
const SUN_COLOR := Color("#ffe3b4")      # a warm sun, not too low
const SUN_ENERGY := 1.28
## Without shadows the engine adds the sun in another way and the same land comes out darker (142 against 166 of 255 on
## sunlit ground): so much stronger it looks the same again. Set by display_profile.gd.
const SUN_WITHOUT_SHADOWS := 1.8
static var sun_gain := 1.0
const AMBIENT_COLOR := Color("#c4d6ec")  # a clear soft sky: shade is blue-green and light, never black
const AMBIENT_ENERGY := 0.60

const GROUND_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform vec3 grass : source_color = vec3(0.37, 0.52, 0.25);
uniform vec3 dry : source_color = vec3(0.47, 0.58, 0.28);
uniform vec3 dark : source_color = vec3(0.27, 0.44, 0.24);
uniform vec3 dirt : source_color = vec3(0.66, 0.54, 0.34);
uniform float worn = 0.0;
// One point per section of the valley: what kind of land it is (alpha = how strong).
uniform sampler2D land : source_color, filter_nearest, repeat_disable;
uniform float land_mix = 0.0;
// Metres from the edge of the valley to the origin, and lands in a row (Valley).
uniform float land_from = 56.0;
uniform float land_across = 8.0;
// The same points: which type it is (red: 0 woods, 1/3 scrap, 2/3 farm, 1 open).
uniform sampler2D land_type : filter_nearest, repeat_disable;
uniform float winter = 0.0;
varying vec3 wpos;
NOISE
void vertex(){ wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec2 p = wpos.xz;
	float big = fbm(p * 0.11);
	float mid = fbm(p * 0.34 + 7.3);
	float fine = noise(p * 2.3);
	// Large soft patches with a clear edge, as if laid on with a brush.
	vec3 c = mix(dark, grass, smoothstep(0.30, 0.44, big + 0.10 * mid));
	c = mix(c, dry, smoothstep(0.50, 0.60, mid + 0.12 * big) * 0.75);
	float bare = smoothstep(0.74, 0.86, fbm(p * 0.12 + 19.0));
	c = mix(c, dirt, clamp(bare * 0.6 + worn * (0.55 + 0.45 * mid), 0.0, 1.0));
	// A region's colour fades out in a ragged band towards the edge of its 16 m tile: no ruler-straight seams.
	if (land_mix > 0.0) {
		vec2 tile = (p + land_from) / 16.0;
		vec2 local = abs(fract(tile) - 0.5) * 16.0;
		float inside = 8.0 - max(local.x, local.y);
		vec4 tint = textureLod(land, tile / land_across, 0.0);
		float here = land_mix * smoothstep(0.3, 3.4, inside + 3.0 * (big - 0.5) + 1.6 * (mid - 0.5));
		vec3 soil = tint.rgb * (0.72 + 0.56 * mid);
		float type = textureLod(land_type, tile / land_across, 0.0).r * 3.0;
		if (type < 0.5) { // needles and moss in soft patches
			soil = mix(soil, vec3(0.36, 0.25, 0.14), 0.55 * smoothstep(0.50, 0.70, fbm(p * 0.45 + 3.0)));
		} else if (type < 1.5) { // gravel, and dark spots of oil
			soil *= 0.90 + 0.22 * smoothstep(0.35, 0.75, noise(p * 9.0));
			soil = mix(soil, vec3(0.13, 0.12, 0.13), 0.6 * smoothstep(0.70, 0.78, fbm(p * 0.5 + 11.0)));
		} else if (type < 2.5) { // furrows of an old field
			float furrow = 0.5 + 0.5 * sin((p.x + 0.25 * sin(p.y * 0.5)) * 6.2832);
			soil = mix(soil * 0.74, soil * 1.14, smoothstep(0.2, 0.8, furrow));
		} else { // short pale grass, worn to stone here and there
			soil = mix(soil, vec3(0.62, 0.59, 0.50), 0.55 * smoothstep(0.60, 0.72, fbm(p * 0.6 + 27.0)));
		}
		c = mix(c, soil, tint.a * here);
	}
	// Meadow patches: clover and long grass, so open land is never one flat colour.
	float meadow = smoothstep(0.52, 0.66, fbm(p * 0.34 + 41.0));
	c = mix(c, mix(dark, grass, fine) * 1.08, meadow * 0.38);
	c = mix(c, vec3(0.80, 0.82, 0.82), winter * (0.55 + 0.25 * fine));
	c *= 0.97 + fine * 0.06;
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

## Another material that lies on the ground and is snowed over with it.
static func add_ground(world: Node, mat: ShaderMaterial) -> void:
	world.get_meta("ground_materials", []).append(mat)
	mat.set_shader_parameter("winter", maxf(0.0, world.get_meta("snow_amount", 0.0)))

static func _ground_material(world: Node, worn: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	if _ground_shader == null:
		_ground_shader = SoftNoise.shader(GROUND_SHADER)
	mat.shader = _ground_shader
	mat.set_shader_parameter("worn", worn)
	world.get_meta("ground_materials").append(mat)
	return mat

## The colours of the land, a picture of one point per section: the ground is drawn once, with no tile per section on top.
static func paint_land(world: Node, colours: Image, types: Image) -> void:
	if not world.has_meta("valley_ground"):
		return
	# Claimed land keeps the look of what it is, a little more trodden.
	var pictures := [ImageTexture.create_from_image(colours), ImageTexture.create_from_image(types)]
	for row in [["valley_ground", 1.0], ["own_land", 0.8]]:
		if world.has_meta(row[0]):
			var mat: ShaderMaterial = world.get_meta(row[0])
			mat.set_shader_parameter("land_from", -Valley.WORLD_MIN)
			mat.set_shader_parameter("land_across", float(colours.get_width()))
			mat.set_shader_parameter("land", pictures[0])
			mat.set_shader_parameter("land_type", pictures[1])
			mat.set_shader_parameter("land_mix", row[1])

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
		env.background_color = Color("#cfd8b0")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = AMBIENT_COLOR
		env.ambient_light_energy = AMBIENT_ENERGY
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 0.95
		env.tonemap_white = 6.0
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.0
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.0
		env.fog_enabled = true
		env.fog_light_color = Color("#e6dcb4")     # light haze toward the distance
		env.fog_light_energy = 1.0
		env.fog_density = 0.0035
		env.fog_sky_affect = 0.0
	var sun := world.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.rotation_degrees = Vector3(-47, -38, 0)
		sun.light_color = SUN_COLOR
		sun.light_energy = SUN_ENERGY
		sun.shadow_blur = 2.4
		sun.shadow_opacity = 0.86
	var ground := world.get_node_or_null("Ground")
	if ground:
		var mat := _ground_material(world)
		world.set_meta("valley_ground", mat)
		for m in ground.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = mat
	# What kind of land a section is shows as a soft tint in the ground itself (paint_land, world_land.gd). The hex
	# flecks are replaced by the shader's own variation.
	for name in ["RegionTerrain", "RegionGroundPatches", "GroundFlecks"]:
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
