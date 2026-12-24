extends Node3D
## The heavier half of a fight in the air (the lighter half is strike_fx.gd): the streak of a spear, the dust of a
## war hammer, the line a long rifle draws, cannon shells and where they burst, the flames of a fire tower.
## Everything is made once and used again; one draw call each, and nothing moves while nothing is shown. View only.
const StrikeFx := preload("res://scripts/view/strike_fx.gd")
const Fx := preload("res://scripts/view/look/fx.gd")
const RING_SHADER := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float time = 0.0; // 0 = just burst, 1 = gone
void vertex() {
	VERTEX.xz *= mix(0.25, 1.0, 1.0 - pow(1.0 - time, 3.0));
	VERTEX.y += UV.y * (1.0 - UV.y) * 1.2 * sin(time * 3.14);
}
void fragment() {
	// UV.y runs from the inner edge to the outer one, UV.x round the ring.
	float lumps = 0.75 + 0.25 * sin(UV.x * 88.0) * sin(UV.x * 37.0 + 1.0);
	float rim = smoothstep(0.0, 0.75, UV.y) * (1.0 - smoothstep(0.93, 1.0, UV.y));
	ALBEDO = tint.rgb * (0.85 + 0.25 * UV.y);
	ALPHA = rim * lumps * tint.a * (1.0 - smoothstep(0.35, 1.0, time));
}
"""
## COLOR.r: which jet (its own beat); COLOR.g: 0 = a jet from the nozzle, 1 = the low fire along the edge.
const FLAME_SHADER := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float heat = 0.0;
varying float beat;
void vertex() {
	beat = COLOR.r * 40.0;
	if (COLOR.g < 0.5) {
		float out_to = min(1.0, heat * 1.25) * (0.94 + 0.06 * sin(TIME * 7.0 + beat));
		float turn = (0.10 * sin(TIME * 2.3 + beat) + TIME * 0.22) * smoothstep(0.0, 0.3, UV.y);
		vec2 at = VERTEX.xz * mix(0.25, 1.0, out_to);
		VERTEX.xz = vec2(at.x * cos(turn) - at.y * sin(turn), at.x * sin(turn) + at.y * cos(turn));
		VERTEX.y += 0.10 * sin(TIME * 9.0 + beat + UV.y * 7.0) * UV.y;
	} else {
		VERTEX.y *= heat * (0.8 + 0.35 * sin(TIME * 8.0 + beat));
	}
}
void fragment() {
	float side = 1.0 - abs(UV.x * 2.0 - 1.0);
	float run = TIME * 3.2;
	float licks = 0.5 + 0.25 * sin(UV.y * 17.0 - run * 3.1 + beat) + 0.25 * sin(UV.x * 9.0 + UV.y * 29.0 - run * 4.7);
	float body = COLOR.g < 0.5 ? side * 1.5 + licks * 0.5 - UV.y * 0.75 : side * 1.4 + licks * 0.4 - UV.y * 1.25;
	float hot = clamp(body * 1.1 - UV.y * 0.45, 0.0, 1.0);
	vec3 fire = mix(vec3(0.88, 0.22, 0.06), vec3(1.0, 0.55, 0.12), smoothstep(0.15, 0.45, hot));
	ALBEDO = mix(fire, vec3(1.0, 0.86, 0.42), smoothstep(0.6, 0.95, hot));
	ALPHA = smoothstep(0.12, 0.38, body) * clamp(heat * 1.6, 0.0, 1.0) * mix(0.92, 0.62, UV.y);
}
"""
const DUST := Color(0.80, 0.74, 0.60, 0.95)
const SMOKE := Color("#8d8a80")
const FIRE := Color("#ffb14a")
## A shell is in the air this long; the sim has already counted the hit, so it must read as at once.
const FLIGHT := 0.1
## Seconds a fire tower goes on burning after the last burst (they come twice a second).
const BURNS := 0.62
var _streaks: Array = []
var _rings: Array = []
var _balls: Array = []
var _shells: Array = []
var _lines: Array = []
var _flames: Dictionary = {} # tower -> {node, material, heat, left}
static var _shaders: Dictionary = {}
static var _meshes: Dictionary = {}

func _ready() -> void:
	name = "ArmsFx"
	for i in 3:
		_streaks.append(_shown(_streak(3.3, 0.34), _shader("streak", StrikeFx.ARC_SHADER)))
	for i in 5:
		_rings.append(_shown(_ring(), _shader("ring", RING_SHADER)))
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 7
	ball.rings = 4
	for i in 4:
		_balls.append(_plain(ball, Color(1.0, 0.84, 0.48)))
	var shot := SphereMesh.new()
	shot.radius = 0.15
	shot.height = 0.3
	shot.radial_segments = 6
	shot.rings = 3
	for i in 7:
		_shells.append(_plain(shot, Color("#2c2f31")))
	var core := BoxMesh.new()
	core.size = Vector3(0.07, 0.07, 1.0)
	for i in 2:
		_lines.append(_plain(core, Color(1.0, 0.98, 0.86)))
	var first := _fire(4.2, 2.2) # so the first flames do not wait for their shader
	first["node"].position.y = -4.0
	first["left"] = 0.05
	_flames[self] = first

static func _shader(id: String, code: String) -> Shader:
	if not _shaders.has(id):
		_shaders[id] = Shader.new()
		_shaders[id].code = code
	return _shaders[id]

## Shown once, unseen under the ground, at the start: the first blow must not wait for the shader.
func _shown(mesh: Mesh, shader: Shader) -> Dictionary:
	var node := MeshInstance3D.new()
	var material := ShaderMaterial.new()
	material.shader = shader
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position.y = -4.0
	add_child(node)
	return {"node": node, "material": material, "time": 0.0, "life": 0.1}

func _plain(mesh: Mesh, color: Color) -> Dictionary:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = StrikeFx._glow_material(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node)
	return {"node": node, "time": 0.0, "life": 0.1}

## The next one of a pool, whatever it was doing.
static func _next(pool: Array) -> Dictionary:
	var row: Dictionary = pool.pop_front()
	pool.append(row)
	row["time"] = 0.0
	return row

# --- blows ------------------------------------------------------------------------------------------
## A spear going out: a long thin streak to where its reach ends.
func thrust(at: Vector3, facing: Vector3, reach: float) -> void:
	_draw_streak(_streak(reach, 0.34), at, facing, Color(0.92, 0.97, 1.0, 1.0), 0.18)

func _draw_streak(mesh: Mesh, at: Vector3, facing: Vector3, color: Color, life: float) -> Dictionary:
	var row := _next(_streaks)
	var node: MeshInstance3D = row["node"]
	node.mesh = mesh
	node.transform = Transform3D(Basis(Vector3.UP, atan2(-facing.x, -facing.z)), at)
	row["life"] = life
	row["material"].set_shader_parameter("tint", color)
	row["material"].set_shader_parameter("cone", 0.0)
	_pose_streak(row)
	node.show()
	return row

func _pose_streak(row: Dictionary) -> void:
	var u := clampf(float(row["time"]) / float(row["life"]), 0.0, 1.0)
	row["material"].set_shader_parameter("head", (1.0 - pow(1.0 - minf(1.0, u / 0.5), 2.0)) * 1.05)
	row["material"].set_shader_parameter("fade", 1.0 - smoothstep(0.45, 1.0, u))

## The hammer meets the ground: a ring of dust as wide as it reaches.
func smash(at: Vector3, reach: float) -> void:
	ring(at, reach, 0.42)
	Fx.puff(self, at + Vector3(0, 0.1, 0), Color("#b3a78c"), 14, 0.13, 3.0, 0.55)

func ring(at: Vector3, radius: float, life: float, color: Color = DUST) -> void:
	var row := _next(_rings)
	var node: MeshInstance3D = row["node"]
	node.position = Vector3(at.x, 0.09, at.z)
	node.scale = Vector3(radius, 1.0, radius)
	row["life"] = life
	row["material"].set_shader_parameter("tint", color)
	row["material"].set_shader_parameter("time", 0.0)
	node.show()

## A long rifle: one bright thin line through everybody, as far as the bullet goes.
func pierce(from: Vector3, to: Vector3) -> void:
	var way := to - from
	if way.length() < 0.5:
		return
	var row := _next(_lines)
	row["life"] = 0.26
	row["long"] = way.length()
	row["node"].look_at_from_position((from + to) * 0.5, to, Vector3.UP)
	_pose_line(row)
	row["node"].show()
	_draw_streak(_streak(1.0, 0.03), from, way, Color(1.0, 0.86, 0.5, 0.9), 0.3)["node"].scale = Vector3(7.0, 1.0, way.length())
	flash(from, 0.45, 0.1)
	Fx.puff(self, from, SMOKE, 6, 0.1, 1.1, 0.6)

func _pose_line(row: Dictionary) -> void:
	var u := clampf(float(row["time"]) / float(row["life"]), 0.0, 1.0)
	var thick := pow(1.0 - u, 1.5)
	row["node"].scale = Vector3(maxf(0.02, thick), maxf(0.02, thick), row["long"])

## A ball of light that swells and is gone.
func flash(at: Vector3, size: float, life: float) -> void:
	var row := _next(_balls)
	row["life"] = life
	row["size"] = size
	row["node"].position = at
	row["node"].scale = Vector3.ONE * size * 0.6
	row["node"].show()

# --- the cannon --------------------------------------------------------------------------------------
## A shell from the muzzle to where it lands; `landed` is called with the place.
func shell(from: Vector3, to: Vector3, radius: float, landed: Callable) -> void:
	flash(from, 0.95, 0.12)
	Fx.puff(self, from, SMOKE, 9, 0.17, 1.7, 0.7)
	var row := _next(_shells)
	row["life"] = FLIGHT
	row["from"] = from
	row["to"] = to
	row["radius"] = radius
	row["landed"] = landed
	row["high"] = 0.12
	row["node"].scale = Vector3.ONE
	row["node"].position = from
	row["node"].show()

## A shell thrown high, in the air for `time` seconds: the sim counts its hit when it lands and `burst` shows it then.
func lob(from: Vector3, to: Vector3, time: float, heavy: bool) -> void:
	flash(from, 0.8 if heavy else 0.4, 0.12)
	Fx.puff(self, from, SMOKE, 9 if heavy else 4, 0.17 if heavy else 0.1, 1.7, 0.7)
	var row := _next(_shells)
	row["life"] = time
	row["from"] = from
	row["to"] = to
	row["high"] = 0.42 if heavy else 0.2
	row["landed"] = null
	row["node"].position = from
	row["node"].scale = Vector3.ONE * (1.5 if heavy else 1.0)
	row["node"].show()

## Where a grenade, a mortar shell or a mine goes off.
func burst(at: Vector3, radius: float, mine: bool = false) -> void:
	flash(at + Vector3(0, 0.4, 0), radius * 1.1, 0.2)
	ring(at, radius, 0.5, Color(1.0, 0.82, 0.45, 0.95))
	Fx.puff(self, at + Vector3(0, 0.3, 0), FIRE, 14, 0.18, 4.6, 0.45)
	Fx.puff(self, at + Vector3(0, 0.2, 0), Color("#5a5148"), 18, 0.22, 3.0, 0.9)
	if mine:
		Fx.puff(self, at + Vector3(0, 0.1, 0), Color("#8a7350"), 14, 0.16, 5.0, 0.7)

func _land(row: Dictionary) -> void:
	var at: Vector3 = row["to"]
	flash(at + Vector3(0, 0.35, 0), float(row["radius"]) * 0.95, 0.17)
	ring(at, row["radius"], 0.5)
	Fx.puff(self, at + Vector3(0, 0.3, 0), FIRE, 10, 0.16, 4.2, 0.4)
	Fx.puff(self, at + Vector3(0, 0.15, 0), Color("#6b5f4c"), 16, 0.18, 3.4, 0.75)
	if row["landed"].is_valid():
		row["landed"].call(at)

# --- the fire tower -----------------------------------------------------------------------------------
## Another burst: the flames go on a little longer, so bursts flow into each other.
func burn(tower: Variant, at: Vector3, nozzle: float, reach: float) -> void:
	if not _flames.has(tower):
		_flames[tower] = _fire(reach, nozzle)
	var row: Dictionary = _flames[tower]
	row["node"].position = at
	row["node"].show()
	row["left"] = BURNS

func put_out(tower: Variant) -> void:
	if _flames.has(tower):
		_flames[tower]["node"].queue_free()
		_flames.erase(tower)

func _fire(reach: float, nozzle: float) -> Dictionary:
	var row := _shown(_flame_mesh(reach, nozzle), _shader("flame", FLAME_SHADER))
	row["heat"] = 0.0
	row["left"] = 0.0
	return row

# --- every frame --------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	for row in _streaks:
		if row["time"] < row["life"]:
			row["time"] += delta
			_pose_streak(row)
			if row["time"] >= row["life"]:
				row["node"].hide()
				row["node"].scale = Vector3.ONE
	for row in _rings:
		if row["node"].visible:
			row["time"] += delta
			row["material"].set_shader_parameter("time", minf(1.0, float(row["time"]) / float(row["life"])))
			if row["time"] >= row["life"]:
				row["node"].hide()
	for row in _lines:
		if row["node"].visible:
			row["time"] += delta
			_pose_line(row)
			if row["time"] >= row["life"]:
				row["node"].hide()
	for row in _balls:
		if row["node"].visible:
			row["time"] += delta
			var u := clampf(float(row["time"]) / float(row["life"]), 0.0, 1.0)
			row["node"].scale = Vector3.ONE * maxf(0.02, float(row["size"]) * (0.6 + 1.6 * u) * (1.0 - u * u))
			if u >= 1.0:
				row["node"].hide()
	for row in _shells:
		if row["node"].visible:
			row["time"] += delta
			var u := clampf(float(row["time"]) / float(row["life"]), 0.0, 1.0)
			row["node"].position = row["from"].lerp(row["to"], u) + Vector3(0, sin(u * PI) * float(row["high"]) * row["from"].distance_to(row["to"]), 0)
			if u >= 1.0:
				row["node"].hide()
				row["node"].scale = Vector3.ONE
				if row["landed"] != null:
					_land(row)
	for tower in _flames:
		var row: Dictionary = _flames[tower]
		if not row["node"].visible:
			continue
		row["left"] -= delta
		row["heat"] = move_toward(row["heat"], 1.0 if row["left"] > 0.0 else 0.0, delta * (4.5 if row["left"] > 0.0 else 2.4))
		row["material"].set_shader_parameter("heat", row["heat"])
		if row["heat"] <= 0.0 and row["left"] <= 0.0:
			row["node"].hide()

# --- shapes --------------------------------------------------------------------------------------------
## A flat needle facing -Z, brightest along its middle (the arc shader is bright where UV.y nears 1).
static func _streak(reach: float, wide: float) -> Mesh:
	var key := "streak%.2f:%.2f" % [reach, wide]
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var from := 0.25 if reach > 1.5 else 0.0
		for i in 8:
			for side in [-1.0, 1.0]:
				var quad := []
				for u in [i / 8.0, (i + 1) / 8.0]:
					var half: float = wide * (0.25 + 0.75 * sin(minf(1.0, u * 1.25) * PI * 0.5)) * (1.0 - smoothstep(0.7, 1.0, u)) if reach > 1.5 else wide
					quad.append([Vector2(u, 0.93), Vector3(0, 0, -lerpf(from, reach, u))])
					quad.append([Vector2(u, 0.2), Vector3(side * half, 0, -lerpf(from, reach, u))])
				for k in [0, 1, 3, 0, 3, 2]:
					st.set_uv(quad[k][0])
					st.add_vertex(quad[k][1])
		_meshes[key] = st.commit()
	return _meshes[key]

## A flat ring of radius 1.
static func _ring() -> Mesh:
	if not _meshes.has("ring"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 28:
			for band in 2:
				var quad := []
				for a in [i / 28.0, (i + 1) / 28.0]:
					for v in [band * 0.5, band * 0.5 + 0.5]:
						var r := lerpf(0.55, 1.0, v)
						quad.append([Vector2(a, v), Vector3(cos(a * TAU) * r, 0, sin(a * TAU) * r)])
				for k in [0, 1, 3, 0, 3, 2]:
					st.set_uv(quad[k][0])
					st.add_vertex(quad[k][1])
		_meshes["ring"] = st.commit()
	return _meshes["ring"]

const JETS := 9
const TONGUES := 26
## Jets from the nozzle down to the ground and out to the edge, and a low fire along the edge itself, so the ground
## it burns is seen as wide as it is.
static func _flame_mesh(reach: float, nozzle: float) -> Mesh:
	var key := "flame%.2f:%.2f" % [reach, nozzle]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in JETS:
		var yaw := TAU * j / JETS
		var ahead := Vector3(sin(yaw), 0, cos(yaw))
		var side := Vector3(cos(yaw), 0, -sin(yaw))
		st.set_color(Color(float(j) / JETS, 0.0, 0.0))
		for i in 7:
			var quad := []
			for u in [i / 7.0, (i + 1) / 7.0]:
				var out := lerpf(0.5, reach * 0.97, u)
				var high := lerpf(nozzle, 0.25, smoothstep(0.0, 0.62, u))
				var half := lerpf(0.1, reach * 0.24, pow(u, 0.8))
				for s in [-1.0, 1.0]:
					quad.append([Vector2(s * 0.5 + 0.5, u), ahead * out + side * s * half + Vector3(0, high, 0)])
			for k in [0, 1, 3, 0, 3, 2]:
				st.set_uv(quad[k][0])
				st.add_vertex(quad[k][1])
	for j in TONGUES:
		var yaw := TAU * (j + 0.5) / TONGUES
		var ahead := Vector3(sin(yaw), 0, cos(yaw))
		var side := Vector3(cos(yaw), 0, -sin(yaw)) * (PI * reach / TONGUES * 1.25)
		st.set_color(Color(fmod(j * 0.37, 1.0), 1.0, 0.0))
		var foot := ahead * (reach - 0.06) + Vector3(0, 0.05, 0)
		var tall := Vector3(0, 0.75 + 0.25 * float((j * 5) % 3), 0) - ahead * 0.3
		var quad := [[Vector2(0, 0), foot - side], [Vector2(1, 0), foot + side], [Vector2(0, 1), foot - side + tall], [Vector2(1, 1), foot + side + tall]]
		for k in [0, 1, 3, 0, 3, 2]:
			st.set_uv(quad[k][0])
			st.add_vertex(quad[k][1])
	_meshes[key] = st.commit()
	return _meshes[key]
