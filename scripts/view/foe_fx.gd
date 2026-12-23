extends Node3D
## Fair warning, drawn: the ring on the ground that fills until a spit or a stomp comes down (its edge is the true
## edge of the danger), the globs in the air, and what is left on the ground for a moment. All rings and stains are one
## draw call, all globs another; both are made once. world_combat.gd says every frame what is to be seen, so a ring is
## gone the moment its infected falls. View only.
const FoeLook := preload("res://scripts/view/look/foe_look.gd")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Fx := preload("res://scripts/view/look/fx.gd")
const MARKS := 40
const GLOBS := 48
## Rings lie above paving and paths.
const LIFT := 0.11
## The square under a ring reaches this much further than the ring.
const ROOM := 1.3
const RING := 0.0
const WAVE := 1.0
const STAIN := 2.0
const DANGER := Color(1.0, 0.2, 0.08)
const MARK_SHADER := """shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
varying flat vec4 what; // how far 0..1, kind, radius in metres, a number of its own
varying flat vec4 tint;
void vertex() { what = INSTANCE_CUSTOM; tint = COLOR; }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * 1.3;
	float r = length(p);
	float u = what.x;
	float metre = 1.0 / what.z;
	vec3 color = tint.rgb;
	float alpha = 0.0;
	if (what.y < 0.5) {
		float inside = 1.0 - smoothstep(1.0 - 0.02 * metre, 1.0, r);
		float edge = inside * smoothstep(1.0 - 0.11 * metre, 1.0 - 0.08 * metre, r);
		float dark = (1.0 - smoothstep(1.0 + 0.05 * metre, 1.0 + 0.08 * metre, r)) * (1.0 - inside);
		float full = 1.0 - smoothstep(u - 0.015, u, r);
		float front = full * smoothstep(u - 0.16 * metre, u, r) * step(0.02, u);
		float late = smoothstep(0.8, 1.0, u);
		alpha = max(inside * 0.16, full * (0.42 + 0.28 * late));
		color = mix(color, vec3(1.0, 0.72, 0.3), front * 0.8);
		alpha = max(alpha, front * 0.8);
		color = mix(color, vec3(1.0, 0.95, 0.82), edge);
		alpha = max(alpha, edge * 0.95);
		color = mix(color, vec3(0.12, 0.03, 0.02), dark);
		alpha = max(alpha, dark * 0.7);
		alpha *= smoothstep(0.0, 0.06, u);
	} else if (what.y < 1.5) {
		float at = mix(0.25, 1.25, 1.0 - (1.0 - u) * (1.0 - u));
		float band = smoothstep(at - 0.34, at, r) * (1.0 - smoothstep(at, at + 0.03, r));
		alpha = band * (1.0 - u) * tint.a;
	} else {
		float a = atan(p.y, p.x);
		float rim = (0.78 + 0.1 * sin(a * 5.0 + what.w * 40.0) + 0.07 * sin(a * 11.0 - what.w * 70.0)) * min(1.0, u * 9.0 + 0.45);
		float body = 1.0 - smoothstep(rim - 0.05, rim, r);
		color = mix(color * 0.62, color, smoothstep(rim - 0.3, rim - 0.12, r));
		alpha = body * (1.0 - smoothstep(0.45, 1.0, u)) * tint.a;
	}
	ALBEDO = color;
	ALPHA = alpha;
}
"""
var _marks: MultiMesh
var _globs: MultiMesh
var _mark_node: MultiMeshInstance3D
var _glob_node: MultiMeshInstance3D
var _mark_count := 0
var _glob_count := 0
## What stays for a moment: [place, radius, kind, colour, age, life]. Rows are used again.
var _left: Array = []
var _next := 0
var _warm := 3

func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	var shader := Shader.new()
	shader.code = MARK_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = 2 # over the spots under the feet (crowd_view.gd)
	_marks = _many(plane, MARKS, true)
	_mark_node = _show_many(_marks, material)
	var kit := MeshKit.new()
	FoeLook.ball(kit, Vector3.ZERO, Vector3.ONE, Color.WHITE, 7, 5)
	_globs = _many(kit.commit(), GLOBS, false)
	_glob_node = _show_many(_globs, MeshKit.glow_material())
	for i in 14:
		_left.append([Vector3.ZERO, 1.0, WAVE, Color.WHITE, 1.0, 0.0])

func _many(mesh: Mesh, most: int, custom: bool) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = custom
	m.mesh = mesh
	m.instance_count = most
	m.visible_instance_count = 1
	# Drawn once, unseen, at the start: the first spit must not wait for the shader.
	m.set_instance_transform(0, Transform3D(Basis(), Vector3(0, -4, 0)))
	m.set_instance_color(0, Color.WHITE)
	if custom:
		m.set_instance_custom_data(0, Color(0.5, 0.0, 1.0, 0.0))
	return m

func _show_many(many: MultiMesh, material: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-80, -5, -80), Vector3(160, 30, 160))
	add_child(node)
	return node

# --- said anew every frame ------------------------------------------------------------------------
func begin() -> void:
	_mark_count = 0
	_glob_count = 0

## The ring of true size round `at`; `u` runs 0..1 until it comes down.
func ring(at: Vector3, radius: float, u: float) -> void:
	_mark(at, radius, RING, clampf(u, 0.0, 1.0), DANGER, 0.0)

func _mark(at: Vector3, radius: float, kind: float, u: float, color: Color, own: float) -> void:
	if _mark_count >= MARKS:
		return
	var wide := radius * 2.0 * ROOM
	_marks.set_instance_transform(_mark_count, Transform3D(Basis.from_scale(Vector3(wide, 1.0, wide)), Vector3(at.x, LIFT + 0.002 * float(_mark_count % 8), at.z)))
	_marks.set_instance_color(_mark_count, color)
	_marks.set_instance_custom_data(_mark_count, Color(u, kind, radius, own))
	_mark_count += 1

## A glob on its arc from a mouth to the middle of its ring: there at `u` = 1. Two drops fly after it.
func glob(from: Vector3, to: Vector3, u: float, size: float) -> void:
	var high := 0.7 + 0.24 * Vector2(to.x - from.x, to.z - from.z).length()
	for i in 3:
		var t := u - 0.075 * float(i)
		if t <= 0.0 or _glob_count >= GLOBS:
			return
		var p := from.lerp(Vector3(to.x, 0.12, to.z), t) + Vector3(0, 4.0 * high * t * (1.0 - t), 0)
		var r := size * (1.0 - 0.3 * float(i)) * (1.0 + 0.12 * sin(u * 26.0 + float(i)))
		_globs.set_instance_transform(_glob_count, Transform3D(Basis(Vector3(0.6, 0.0, 0.8), u * 7.0).scaled(Vector3(r, r * 0.92, r)), p))
		_globs.set_instance_color(_glob_count, Color(0.78, 1.0, 0.2) if i == 0 else Color(0.6, 0.85, 0.12))
		_glob_count += 1

func finish(delta: float) -> void:
	for row in _left:
		if row[4] >= row[5]:
			continue
		row[4] += delta
		if row[4] < row[5]:
			_mark(row[0], row[1], row[2], row[4] / row[5], row[3], fposmod(row[0].x * 3.7 + row[0].z * 1.9, 1.0))
	if _warm > 0:
		_warm -= 1
		return
	_marks.visible_instance_count = _mark_count
	_mark_node.visible = _mark_count > 0
	_globs.visible_instance_count = _glob_count
	_glob_node.visible = _glob_count > 0

# --- it comes down ------------------------------------------------------------------------------------
func _stay(at: Vector3, radius: float, kind: float, color: Color, life: float) -> void:
	var row: Array = _left[_next]
	_next = (_next + 1) % _left.size()
	row[0] = at
	row[1] = radius
	row[2] = kind
	row[3] = color
	row[4] = 0.0
	row[5] = life

func splash(at: Vector3, radius: float) -> void:
	_stay(at, radius, STAIN, Color(0.5, 0.74, 0.12, 0.75), 0.9)
	_stay(at, radius, WAVE, Color(0.85, 1.0, 0.45, 0.8), 0.28)
	Fx.puff(self, Vector3(at.x, 0.2, at.z), Color(0.72, 0.95, 0.15), 12, 0.13, 3.0, 0.5)

func stomp(at: Vector3, radius: float) -> void:
	_stay(at, radius, WAVE, Color(1.0, 0.93, 0.78, 0.95), 0.42)
	_stay(at, radius * 0.7, STAIN, Color(0.3, 0.25, 0.19, 0.6), 1.6)
	for i in 7:
		var a := TAU * float(i) / 7.0
		Fx.puff(self, Vector3(at.x + cos(a) * radius * 0.62, 0.12, at.z + sin(a) * radius * 0.62), Color("#b3a78c"), 8, 0.2, 2.6, 0.7)
	Fx.puff(self, Vector3(at.x, 0.2, at.z), Color("#7d7365"), 12, 0.16, 4.2, 0.7)

func blast(at: Vector3, radius: float) -> void:
	_stay(at, radius, WAVE, Color(1.0, 0.8, 0.35, 0.95), 0.34)
	_stay(at, radius * 0.9, STAIN, Color(0.2, 0.13, 0.1, 0.7), 1.8)
	Fx.puff(self, Vector3(at.x, 0.4, at.z), Color("#ff9a2e"), 16, 0.2, 5.0, 0.45)
	Fx.puff(self, Vector3(at.x, 0.5, at.z), Color("#4b3b35"), 12, 0.22, 2.4, 0.9)

func howl(at: Vector3, radius: float) -> void:
	_stay(at, radius, WAVE, Color(1.0, 0.3, 0.25, 0.7), 0.6)
	_stay(at, radius * 0.55, WAVE, Color(1.0, 0.45, 0.35, 0.8), 0.45)

func hatch(at: Vector3, radius: float) -> void:
	_stay(at, radius, STAIN, Color(0.8, 0.4, 0.6, 0.7), 1.4)
	Fx.puff(self, Vector3(at.x, 1.2, at.z), Color("#ee9cc0"), 16, 0.16, 3.4, 0.6)

## Under one who is driven on: a red glow on the ground.
func fury(at: Vector3, radius: float) -> void:
	_mark(at, radius, STAIN, 0.2, Color(1.0, 0.2, 0.1, 0.42), 0.37)
