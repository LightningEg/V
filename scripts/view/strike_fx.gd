extends Node3D
## What a fight looks like in the air: the arc a blade leaves, a shotgun's cone, tracers and muzzle flashes, chips
## off a wall. Everything is made once and used again (nothing is built during a fight). View only.
const Fx := preload("res://scripts/view/look/fx.gd")
const ARC_SHADER := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float head = 0.0;
uniform float fade = 1.0;
uniform float cone = 0.0;
void fragment() {
	// UV.x runs along the arc, UV.y from the hand (0) to the tip (1).
	float behind = head - UV.x;
	float blade = step(0.0, behind) * pow(clamp(1.0 - behind / 0.85, 0.0, 1.0), 1.6) * smoothstep(0.25, 0.9, UV.y) * (1.0 - smoothstep(0.96, 1.0, UV.y));
	float front = head - UV.y;
	float spread = step(0.0, front) * clamp(1.0 - front / 0.7, 0.0, 1.0) * (0.55 + 0.45 * step(0.5, fract(UV.x * 7.0))) * (1.0 - UV.y * 0.6);
	ALBEDO = tint.rgb;
	ALPHA = mix(blade, spread, cone) * fade * tint.a;
}
"""
const ARCS := 3
const LINES := 24
var _arcs: Array = []    # {node, material, time, life, cone, back}
var _lines: Array = []   # {node, time, life}
var _flashes: Array = []
var _next_arc := 0
var _next_line := 0
var _next_flash := 0
static var _shader: Shader
static var _meshes: Dictionary = {}

func _ready() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = ARC_SHADER
	for i in ARCS:
		var node := MeshInstance3D.new()
		var material := ShaderMaterial.new()
		material.shader = _shader
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.mesh = _arc(2.3, 150.0)
		# Drawn once, unseen, at the start: the first blow must not wait for the shader.
		node.position.y = -3.0
		add_child(node)
		_arcs.append({"node": node, "material": material, "time": 0.0, "life": 0.1, "cone": false, "back": false})
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3(0.045, 0.045, 1.0)
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.17
	flash_mesh.height = 0.34
	flash_mesh.radial_segments = 6
	flash_mesh.rings = 3
	for i in LINES:
		_lines.append(_glow(line_mesh, Color(1.0, 0.86, 0.5)))
	for i in 8:
		_flashes.append(_glow(flash_mesh, Color(1.0, 0.8, 0.4)))

func _glow(mesh: Mesh, color: Color) -> Dictionary:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _glow_material(color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position.y = -3.0
	node.hide()
	add_child(node)
	return {"node": node, "time": 0.0, "life": 0.0}

static var _glows: Dictionary = {}
static func _glow_material(color: Color) -> Material:
	if not _glows.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glows[color] = material
	return _glows[color]

## A flat ribbon fan facing -Z: from the hand out to `reach`, `degrees` wide, left to right.
static func _arc(reach: float, degrees: float) -> Mesh:
	var key := "%.2f:%d" % [reach, int(degrees)]
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 24
	var half := deg_to_rad(degrees) * 0.5
	var inner := 0.35
	for i in steps:
		var quad := []
		for u in [float(i) / steps, float(i + 1) / steps]:
			var a := lerpf(-half, half, u)
			for v in [0.0, 1.0]:
				var r := lerpf(inner, reach, v)
				quad.append([Vector2(u, v), Vector3(sin(a) * r, 0.0, -cos(a) * r)])
		for k in [0, 1, 3, 0, 3, 2]:
			st.set_uv(quad[k][0])
			st.add_vertex(quad[k][1])
	_meshes[key] = st.commit()
	return _meshes[key]

## The trail of a blade. `back`: the blow came from the other side.
func slash(at: Vector3, facing: Vector3, reach: float, degrees: float, back: bool, color: Color) -> void:
	_show_arc(at, facing, reach, degrees, back, color, false, 0.2)

func spread(at: Vector3, facing: Vector3, reach: float, degrees: float) -> void:
	_show_arc(at, facing, reach, maxf(24.0, degrees), false, Color(1.0, 0.72, 0.35, 0.85), true, 0.2)

func _show_arc(at: Vector3, facing: Vector3, reach: float, degrees: float, back: bool, color: Color, cone: bool, life: float) -> void:
	var row: Dictionary = _arcs[_next_arc]
	_next_arc = (_next_arc + 1) % _arcs.size()
	var node: MeshInstance3D = row["node"]
	node.mesh = _arc(reach, degrees)
	node.position = at
	node.rotation = Vector3(0.0, atan2(-facing.x, -facing.z), 0.0)
	node.scale = Vector3(-1.0 if back else 1.0, 1.0, 1.0)
	if not cone:
		node.rotation.z = -0.16 if back else 0.16
	row["time"] = 0.0
	row["life"] = life
	row["cone"] = cone
	var material: ShaderMaterial = row["material"]
	material.set_shader_parameter("tint", color)
	material.set_shader_parameter("cone", 1.0 if cone else 0.0)
	_pose_arc(row)
	node.show()

func _pose_arc(row: Dictionary) -> void:
	var u := clampf(float(row["time"]) / float(row["life"]), 0.0, 1.0)
	var material: ShaderMaterial = row["material"]
	material.set_shader_parameter("head", (1.0 - pow(1.0 - minf(1.0, u / 0.55), 2.0)) * 1.05)
	material.set_shader_parameter("fade", 1.0 - smoothstep(0.4, 1.0, u))

## A shot: a flash at the muzzle and a streak to where it went.
func shot(from: Vector3, to: Vector3, flash: bool = true) -> void:
	var way := to - from
	if way.length() < 0.2:
		return
	var row: Dictionary = _lines[_next_line]
	_next_line = (_next_line + 1) % _lines.size()
	var node: MeshInstance3D = row["node"]
	row["time"] = 0.0
	row["life"] = 0.1
	row["from"] = from
	row["to"] = to
	node.look_at_from_position(from, to, Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT)
	_pose_line(row)
	node.show()
	if flash:
		muzzle(from)

## The streak runs from the gun to the mark, long in the middle of its way.
func _pose_line(row: Dictionary) -> void:
	var u := clampf(float(row["time"]) / float(row["life"]), 0.0, 1.0)
	var a: Vector3 = row["from"].lerp(row["to"], clampf(u * 1.5 - 0.5, 0.0, 1.0))
	var b: Vector3 = row["from"].lerp(row["to"], clampf(u * 1.5 + 0.15, 0.0, 1.0))
	row["node"].position = (a + b) * 0.5
	row["node"].scale = Vector3(1.0, 1.0, maxf(0.05, a.distance_to(b)))

func muzzle(at: Vector3) -> void:
	var row: Dictionary = _flashes[_next_flash]
	_next_flash = (_next_flash + 1) % _flashes.size()
	row["time"] = 0.0
	row["life"] = 0.07
	row["node"].position = at
	row["node"].scale = Vector3.ONE
	row["node"].show()

func chips(at: Vector3, color: Color, amount: int = 6, size: float = 0.07, speed: float = 1.8, life: float = 0.45) -> void:
	Fx.puff(self, at, color, amount, size, speed, life)

func _process(delta: float) -> void:
	for row in _arcs:
		if row["node"].visible:
			row["time"] += delta
			_pose_arc(row)
			if row["time"] >= row["life"]:
				row["node"].hide()
	for row in _lines:
		if row["node"].visible:
			row["time"] += delta
			_pose_line(row)
			if row["time"] >= row["life"]:
				row["node"].hide()
	for row in _flashes:
		if row["node"].visible:
			row["time"] += delta
			row["node"].scale = Vector3.ONE * (1.0 + 6.0 * float(row["time"]))
			if row["time"] >= row["life"]:
				row["node"].hide()
