extends Node
## BACKDROP: the world around the playable valley, so a perspective camera never sees a void.
## - a calm gradient sky (sky shader, GL Compatibility safe) in the dusty palette, with depth fog
##   that fades the far land into the horizon colour (perspective cameras only);
## - a low-poly valley rim: a flat grass band past the walls, a ring of low hills, and a far
##   blue ridge, all in one vertex-coloured mesh (one draw call, no collision, no shadows);
## - the unexplored-land haze: soft pale mist cushions over unrevealed sections (meshes cached
##   by which sides are open; one shared material). The sim and fogged_sections() are untouched;
## - the ground grid lines, shown only in build mode.
## Looks only: no gameplay, no save data. Hooks in bootstrap_world.gd: install(), set_daylight(),
## fog_mesh()/fog_material() for the fog covers, set_grid_visible().
const Pal := preload("res://scripts/view/outpost_palette.gd")
const Valley := preload("res://scripts/core/valley.gd")
const SoftNoise := preload("res://scripts/view/look/soft_noise.gd")

## Sky and haze colours (day). The horizon colour is also the distance-fog colour, so far land
## melts into the sky. Derived from the palette: cream / concrete_light toward storage_bluegrey_lt.
const HORIZON := Color("#e2dcb8")
const ZENITH := Color("#9cc3d6")
const NIGHT_HORIZON := Color("#4a5466")
const NIGHT_ZENITH := Color("#1f2838")
## Perspective depth fog, measured past the point the camera looks at: clear over the town,
## thick on the far ridge.
const FOG_BEGIN := 18.0
const FOG_END := 230.0
const FOG_CURVE := 1.5
## Orthographic views wider than this (the overview map) draw without fog.
const ORTHO_FOG_MAX_SIZE := 15.0
## Unexplored-land mist.
const HAZE_HEIGHT := 3.7     # cushion top (m); taller than the resource trees and wrecks
const HAZE_OVERHANG := 1.6   # how far the soft edge spills onto revealed land (m)

const SKY_SHADER := """
shader_type sky;
uniform vec3 horizon : source_color;
uniform vec3 zenith : source_color;
uniform vec3 below : source_color;
void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(horizon, zenith, smoothstep(0.0, 0.62, y));
	// A faint warm band just above the horizon; below it the haze continues into the ground.
	c = mix(c, horizon * 1.04, (1.0 - smoothstep(0.0, 0.12, abs(y - 0.03))) * 0.5);
	c = mix(c, below, smoothstep(0.0, -0.25, y));
	COLOR = c;
}
"""

const RIM_SHADER := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
uniform float winter = 0.0;
varying vec3 wpos;
NOISE
void vertex(){ wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment(){
	vec3 c = COLOR.rgb;
	float n = noise(wpos.xz * 0.09) * 0.6 + noise(wpos.xz * 0.5) * 0.4;
	c *= 0.92 + n * 0.14;
	float snow = winter * clamp(0.45 + wpos.y * 0.04 + n * 0.2, 0.0, 1.0);
	c = mix(c, vec3(0.80, 0.82, 0.83), snow);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	// Flatten the facet contrast a little so the rim stays a quiet backdrop, not a mosaic.
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.75));
}
"""

const HAZE_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 mist : source_color = vec3(0.84, 0.82, 0.76);
uniform vec3 shade : source_color = vec3(0.66, 0.67, 0.64);
uniform float height = 3.7;
uniform float dim = 1.0;
varying vec3 wpos;
varying float edge;
NOISE
void vertex(){
	edge = UV.x;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float billow = fbm(w.xz * 0.16 + TIME * 0.015) - 0.5;
	VERTEX.y = edge * (height + billow * 1.1);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment(){
	float puff = fbm(wpos.xz * 0.21 - TIME * 0.02);
	float top = clamp(wpos.y / height, 0.0, 1.2);
	vec3 c = mix(shade, mist, clamp(0.25 + puff * 0.7 + top * 0.25, 0.0, 1.0));
	ALBEDO = c * dim;
	ALPHA = smoothstep(0.0, 0.5, edge) * (0.93 + puff * 0.06);
}
"""

static var _sky_mat: ShaderMaterial
static var _rim_mat: ShaderMaterial
static var _haze_mat: ShaderMaterial
## The thick middle of the mist hides what is under it: solid, so that nothing below is coloured first.
static var _haze_solid: ShaderMaterial
static var _haze_meshes: Dictionary = {}
static var _grid_line: StandardMaterial3D
static var _last_light := Vector2(-1, -1)

var world: Node
var _env: Environment
var _fog_mode := -1
var _fog_focus := -1.0
var _base_fog := {}

## Call once after LookPass.install(world).
static func install(w: Node) -> void:
	if w.get_node_or_null("Backdrop") != null:
		return
	var node = (load("res://scripts/view/look/backdrop.gd") as GDScript).new()
	node.name = "Backdrop"
	node.world = w
	w.add_child(node)
	node._setup()

func _setup() -> void:
	_env = world.get("_environment") as Environment
	if _env:
		_sky_mat = ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = SKY_SHADER
		_sky_mat.shader = sh
		var sky := Sky.new()
		sky.sky_material = _sky_mat
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		_env.sky = sky
		_env.background_mode = Environment.BG_SKY
		# Lighting stays the explicit colours of LookPass; the sky is only a backdrop.
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		_env.fog_sky_affect = 0.0
		_base_fog = {"color": _env.fog_light_color, "density": _env.fog_density}
	_last_light = Vector2(-1, -1)   # a new world (tests make several) always takes its light
	_apply_light(0.0)
	world.add_child(_build_rim())
	set_grid_visible(world, false)
	_sync_fog_mode(true)

func _process(_delta: float) -> void:
	_sync_fog_mode(false)

## Distance fog follows the camera. Perspective: depth fog that starts a little past the point
## the camera looks at, so the town stays clear at any zoom while the far ridge melts into the
## horizon. Orthographic: the follow view keeps the old faint haze; the zoomed-out map view has
## none (a working tool; depth is the same everywhere there).
func _sync_fog_mode(force: bool) -> void:
	if _env == null:
		return
	var cam := world.get_viewport().get_camera_3d() if world.is_inside_tree() else null
	if cam == null:
		return
	var mode := 0
	var focus := 0.0
	if cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
		# In the street no haze can be seen (it begins far behind the edge of the picture), but every pixel paid for it.
		if world.title_page == null and world.camera_rig != null and world.camera_rig.blend <= 0.0:
			mode = 2
		else:
			mode = 1
			focus = _focus_distance(cam)
	elif cam.size > ORTHO_FOG_MAX_SIZE:
		mode = 2
	if mode == _fog_mode and absf(focus - _fog_focus) < 1.0 and not force:
		return
	_fog_mode = mode
	_fog_focus = focus
	match mode:
		1:
			_env.fog_enabled = true
			_env.fog_mode = Environment.FOG_MODE_DEPTH
			_env.fog_depth_begin = focus + FOG_BEGIN
			_env.fog_depth_end = focus + FOG_END
			_env.fog_depth_curve = FOG_CURVE
			_env.fog_density = 0.9   # the far ridge keeps a faint silhouette
		2:
			_env.fog_enabled = false
		_:
			_env.fog_enabled = true
			_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			_env.fog_density = float(_base_fog.get("density", 0.0035))

## Distance from the camera to the ground point at the centre of the view (capped).
static func _focus_distance(cam: Camera3D) -> float:
	var origin := cam.global_position
	var dir := -cam.global_transform.basis.z
	if dir.y < -0.05:
		return minf(origin.y / -dir.y, 400.0)
	return clampf(origin.y * 3.0, 10.0, 400.0)

## Day/night and winter from bootstrap_world._update_daylight (night 0..1, winter 0..1).
static func set_daylight(w: Node, night: float, winter: float) -> void:
	var node = w.get_node_or_null("Backdrop")
	var key := Vector2(snappedf(night, 0.02), snappedf(winter, 0.05))
	if key == _last_light:
		return
	_last_light = key
	if node:
		node._apply_light(key.x)
	if _rim_mat:
		_rim_mat.set_shader_parameter("winter", key.y)

func _apply_light(night: float) -> void:
	var horizon := HORIZON.lerp(NIGHT_HORIZON, night)
	if _sky_mat:
		_sky_mat.set_shader_parameter("horizon", horizon)
		_sky_mat.set_shader_parameter("zenith", ZENITH.lerp(NIGHT_ZENITH, night))
		_sky_mat.set_shader_parameter("below", horizon * 0.97)
	if _env:
		_env.fog_light_color = horizon
		_env.fog_light_energy = 1.0
	if _haze_mat:
		for mist in [_haze_mat, _haze_solid]:
			mist.set_shader_parameter("dim", lerpf(1.0, 0.42, night))

# --- valley rim -------------------------------------------------------------------------------

## Distance past the valley square of each ring of vertices (m), and the angular resolution.
const RINGS := [0.0, 3.0, 8.0, 13.0, 19.0, 26.0, 34.0, 43.0, 53.0, 64.0, 76.0, 90.0, 106.0, 124.0, 145.0, 168.0, 195.0, 230.0, 280.0]
const SEGMENTS := 112

## Shape of the rim at angle a (radians) and distance d past the valley edge: flat for the first
## 10 m (so a camera behind the hero at the south wall stays in the open), a ring of low hills,
## a shallow dip, then the far ridge.
static func _rim_height(a: float, d: float, jitter: float) -> float:
	var n1 := 0.5 + 0.26 * sin(3.0 * a + 1.1) + 0.15 * sin(7.0 * a + 2.3) + 0.09 * sin(13.0 * a + 0.4)
	var n2 := 0.5 + 0.3 * sin(2.0 * a + 4.0) + 0.14 * sin(5.0 * a + 0.7) + 0.06 * sin(11.0 * a + 1.9)
	var hills := (4.0 + 13.0 * n1) * smoothstep(10.0, 52.0, d) * (1.0 - 0.55 * smoothstep(70.0, 110.0, d))
	var ridge := (16.0 + 30.0 * n2) * smoothstep(110.0, 200.0, d)
	var h := hills + ridge
	return h + jitter * clampf(h * 0.07, 0.0, 1.3)

static func _rim_colour(h: float, d: float, n: float) -> Color:
	var grass := Color(0.40, 0.52, 0.26)
	var dry := Color(0.55, 0.60, 0.32)
	var rock := Color(0.55, 0.53, 0.49)
	var far := Color(0.52, 0.57, 0.60)
	var c := grass.lerp(dry, clampf(n * 0.35 + h * 0.012, 0.0, 0.4))
	c = c.lerp(Color(0.28, 0.43, 0.23), clampf(smoothstep(8.0, 40.0, d) * 0.5 * (1.0 - n), 0.0, 0.5))   # darker scrub on slopes
	c = c.lerp(rock, clampf((h - 9.0) / 10.0, 0.0, 0.6))
	c = c.lerp(far, smoothstep(120.0, 230.0, d) * 0.75)
	return c

func _build_rim() -> MeshInstance3D:
	var c := Valley.center()
	var half := Valley.size() * 0.5
	var wide := maxf(half.x, half.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90211
	# Vertex grid (segment, ring) -> world point and colour noise. Segments wrap.
	var pts: Array = []
	var noise: Array = []
	for s in range(SEGMENTS):
		var a := TAU * float(s) / float(SEGMENTS)
		var dir := Vector2(cos(a), sin(a))
		var edge := 1.0 / maxf(absf(dir.x) / half.x, absf(dir.y) / half.y)
		var row: Array = []
		var nrow: Array = []
		for r in range(RINGS.size()):
			var d: float = RINGS[r]
			var jitter := rng.randf_range(-1.0, 1.0) if r > 0 else 0.0
			# Inner edge hugs the square ground; further out the ring rounds off into a circle.
			var radius: float = lerpf(edge + d, maxf(edge, wide * 1.22) + d, smoothstep(20.0, 120.0, d))
			if r > 1:
				radius += rng.randf_range(-1.2, 1.2) * minf(d * 0.05, 4.0)
			var h := _rim_height(a, d, jitter) if r > 0 else 0.0
			row.append(Vector3(c.x + dir.x * radius, -0.03 + h, c.z + dir.y * radius))
			nrow.append(rng.randf())
		pts.append(row)
		noise.append(nrow)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in range(SEGMENTS):
		var s2 := (s + 1) % SEGMENTS
		for r in range(RINGS.size() - 1):
			var p00: Vector3 = pts[s][r]
			var p10: Vector3 = pts[s2][r]
			var p01: Vector3 = pts[s][r + 1]
			var p11: Vector3 = pts[s2][r + 1]
			# Every corner has its own colour: soft slopes, no mosaic.
			var c00 := _rim_colour(p00.y, RINGS[r], noise[s][r])
			var c10 := _rim_colour(p10.y, RINGS[r], noise[s2][r])
			var c01 := _rim_colour(p01.y, RINGS[r + 1], noise[s][r + 1])
			var c11 := _rim_colour(p11.y, RINGS[r + 1], noise[s2][r + 1])
			_tri(st, p00, p01, p10, c00, c01, c10)
			_tri(st, p10, p01, p11, c10, c01, c11)
	var mesh := st.commit()
	var inst := MeshInstance3D.new()
	inst.name = "ValleyRim"
	inst.mesh = mesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rim_mat = ShaderMaterial.new()
	_rim_mat.shader = SoftNoise.shader(RIM_SHADER)
	inst.material_override = _rim_mat
	return inst

## One flat-shaded triangle facing up. Godot's front faces are wound clockwise as seen by the
## camera, so (b - a) x (c - a) must point down for a face seen from above.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var corners := [[a, ca], [c, cc], [b, cb]] if normal.y > 0.0 else [[a, ca], [b, cb], [c, cc]]
	for corner in corners:
		st.set_color(corner[1])
		st.set_normal(normal if normal.y > 0.0 else -normal)
		st.add_vertex(corner[0])

# --- unexplored-land haze ---------------------------------------------------------------------

## Shared material for every fog cover.
static func fog_material() -> ShaderMaterial:
	if _haze_mat == null:
		_haze_mat = ShaderMaterial.new()
		_haze_mat.shader = SoftNoise.shader(HAZE_SHADER)
		_haze_mat.set_shader_parameter("height", HAZE_HEIGHT)
		_haze_solid = ShaderMaterial.new()
		_haze_solid.shader = SoftNoise.shader(HAZE_SHADER.replace("depth_draw_never, ", "").replace("	ALPHA = smoothstep(0.0, 0.5, edge) * (0.93 + puff * 0.06);\n", ""))
		_haze_solid.set_shader_parameter("height", HAZE_HEIGHT)
	return _haze_mat

## The open sides of a fogged section (bit 0 west, 1 east, 2 north, 3 south): sides whose
## neighbour is revealed or outside the valley get a soft edge; fogged neighbours join seamlessly.
static func open_sides(section: Vector2i, fogged: Callable) -> int:
	var mask := 0
	var dirs := [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for i in range(4):
		var n: Vector2i = section + dirs[i]
		if not Valley.valid_section(n) or not bool(fogged.call(n)):
			mask |= 1 << i
	return mask

## A mist cushion over one section, centred on the origin. UV.x carries the edge factor
## (0 at the outer soft edge, 1 on the plateau); the shader lifts the surface by it.
static func fog_mesh(mask: int) -> Mesh:
	if _haze_meshes.has(mask):
		return _haze_meshes[mask]
	var half := Valley.SECTION_SIZE * 0.5
	var xs := _axis(half.x, (mask & 1) != 0, (mask & 2) != 0)
	var zs := _axis(half.y, (mask & 4) != 0, (mask & 8) != 0)
	fog_material()
	var edge := func(xi: int, zi: int) -> float: return _side_factor(xs[xi], half.x, (mask & 1) != 0, (mask & 2) != 0) * _side_factor(zs[zi], half.y, (mask & 4) != 0, (mask & 8) != 0)
	var mesh: ArrayMesh = null
	for solid in [true, false]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for zi in range(zs.size() - 1):
			for xi in range(xs.size() - 1):
				for tri in [[[0, 0], [1, 0], [0, 1]], [[1, 0], [1, 1], [0, 1]]]:
					if tri.all(func(c): return edge.call(xi + c[0], zi + c[1]) >= 0.5) != solid:
						continue
					any = true
					for c in tri:
						st.set_uv(Vector2(edge.call(xi + c[0], zi + c[1]), 0.0))
						st.add_vertex(Vector3(xs[xi + c[0]], 0.02, zs[zi + c[1]]))
		if any:
			st.index()
			st.set_material(_haze_solid if solid else _haze_mat)
			mesh = st.commit(mesh)
	# The vertex shader lifts the plateau, so the culling box must cover the full cushion.
	mesh.custom_aabb = AABB(Vector3(-half.x - HAZE_OVERHANG, 0.0, -half.y - HAZE_OVERHANG), Vector3(2.0 * (half.x + HAZE_OVERHANG), HAZE_HEIGHT + 1.0, 2.0 * (half.y + HAZE_OVERHANG)))
	_haze_meshes[mask] = mesh
	return mesh

static func _axis(half: float, open_lo: bool, open_hi: bool) -> PackedFloat32Array:
	var inner := [-0.78, -0.58, -0.36, -0.12, 0.12, 0.36, 0.58, 0.78]
	var out := PackedFloat32Array()
	var o := HAZE_OVERHANG
	if open_lo:
		for v in [-half - o, -half - o * 0.6, -half - o * 0.25, -half + 0.15, -half + 0.6]:
			out.append(v)
	else:
		out.append(-half)
	for v in inner:
		out.append(v * half)
	if open_hi:
		for v in [half - 0.6, half - 0.15, half + o * 0.25, half + o * 0.6, half + o]:
			out.append(v)
	else:
		out.append(half)
	return out

static func _side_factor(v: float, half: float, open_lo: bool, open_hi: bool) -> float:
	var f := 1.0
	if open_lo:
		f = minf(f, smoothstep(-HAZE_OVERHANG, 0.6, v + half))
	if open_hi:
		f = minf(f, smoothstep(-HAZE_OVERHANG, 0.6, half - v))
	return f

# --- build-mode grid ---------------------------------------------------------------------------

## The cell lines on owned land (Territory/Grid*, and the per-section lines under the
## territory extras) are a placement tool: visible only while build mode is open.
static func set_grid_visible(w: Node, on: bool) -> void:
	if _grid_line == null:
		_grid_line = StandardMaterial3D.new()
		_grid_line.albedo_color = Color(0.30, 0.26, 0.17, 0.5)
		_grid_line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_grid_line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for root_name in ["Territory", "ClaimedTerritory"]:
		var root := w.get_node_or_null(root_name)
		if root == null:
			continue
		for child in root.get_children():
			if not String(child.name).begins_with("Grid"):
				continue
			(child as Node3D).visible = on
			if on:
				for m in child.find_children("*", "MeshInstance3D", true, false):
					(m as MeshInstance3D).material_override = _grid_line
