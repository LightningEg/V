extends Node3D
## Fair warning, drawn: the ring on the ground that fills until a spit or a stomp comes down (its edge is the true
## edge of the danger), the globs in the air, and what is left on the ground for a moment. All rings and stains are one
## draw call, all globs another; both are made once. world_combat.gd says every frame what is to be seen, so a ring is
## gone the moment its infected falls. View only.
const FoeLook := preload("res://scripts/view/look/foe_look.gd")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Fx := preload("res://scripts/view/look/fx.gd")
const MARKS := 72
const GLOBS := 64
## Rings lie above paving and paths.
const LIFT := 0.11
## The square under a ring reaches this much further than the ring.
const ROOM := 1.3
const RING := 0.0
const WAVE := 1.0
const STAIN := 2.0
const POOL := 3.0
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
		// what.w: the part in the middle that is safe (0: none). It fills from there outwards.
		float hole = what.w;
		float q = hole > 0.001 ? (r - hole) / (1.0 - hole) : r;
		float ground = hole > 0.001 ? smoothstep(hole - 0.02 * metre, hole, r) : 1.0;
		float inside = ground * (1.0 - smoothstep(1.0 - 0.02 * metre, 1.0, r));
		float edge = inside * smoothstep(1.0 - 0.11 * metre, 1.0 - 0.08 * metre, r);
		if (hole > 0.001) {
			edge = max(edge, inside * (1.0 - smoothstep(hole + 0.08 * metre, hole + 0.11 * metre, r)));
		}
		float dark = (1.0 - smoothstep(1.0 + 0.05 * metre, 1.0 + 0.08 * metre, r)) * (1.0 - inside) * ground;
		float full = ground * (1.0 - smoothstep(u - 0.015, u, q));
		float front = full * smoothstep(u - 0.16 * metre, u, q) * step(0.02, u);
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
	} else if (what.y > 2.5) {
		// A puddle that burns: its rim is the true edge, bubbles come and go, it dries up at the end.
		float a = atan(p.y, p.x);
		float rim = 0.96 + 0.03 * sin(a * 6.0 + what.w * 40.0) + 0.02 * sin(a * 13.0 - what.w * 70.0);
		float body = 1.0 - smoothstep(rim - 0.03 * metre, rim, r);
		float edge = body * smoothstep(rim - 0.16 * metre, rim - 0.1 * metre, r);
		vec2 cell = p * what.z * 2.2 + what.w * 9.0;
		float seed = fract(sin(dot(floor(cell), vec2(12.9, 78.2))) * 437.5);
		float bubble = 1.0 - smoothstep(0.1, 0.32 * fract(seed * 7.0 + u * 5.0) + 0.02, length(fract(cell) - 0.5));
		color = mix(tint.rgb * 0.7, vec3(0.86, 1.0, 0.4), max(edge * 0.85, bubble * step(0.45, seed) * 0.7));
		alpha = body * mix(0.62, 0.9, edge) * smoothstep(0.0, 0.04, u) * (1.0 - smoothstep(0.86, 1.0, u));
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

## The ring of true size round `at`; `u` runs 0..1 until it comes down. `hole`: metres in the middle that are safe.
func ring(at: Vector3, radius: float, u: float, hole: float = 0.0) -> void:
	_mark(at, radius, RING, clampf(u, 0.0, 1.0), DANGER, hole / radius)

## A puddle that burns whoever stands in it, for `left` more seconds.
const POOL_LIFE := 4.0
func pool(at: Vector3, radius: float, left: float) -> void:
	_mark(at, radius, POOL, clampf(1.0 - left / POOL_LIFE, 0.0, 1.0), Color(0.5, 0.78, 0.12), fposmod(at.x * 3.7 + at.z * 1.9, 1.0))

## Ground that burns after a blast: the same puddle in the colours of fire.
func embers(at: Vector3, radius: float, left: float) -> void:
	_mark(at, radius, POOL, clampf(1.0 - left / 4.5, 0.0, 1.0), Color(1.0, 0.46, 0.1), fposmod(at.x * 2.9 + at.z * 1.3, 1.0))

## The Dragger's chain flies out and comes back: [from, to, age].
const CHAIN_LIFE := 0.5
const LINKS := 9
var _chains: Array = []
func hook(from: Vector3, to: Vector3) -> void:
	_chains.append([from + Vector3(0, 0.9, 0), Vector3(to.x, 0.6, to.z), 0.0])
	Fx.puff(self, Vector3(to.x, 0.5, to.z), Color("#c9c3b4"), 6, 0.08, 2.4, 0.35)

func _frame_chains(delta: float) -> void:
	for row in _chains.duplicate():
		row[2] += delta
		if row[2] >= CHAIN_LIFE:
			_chains.erase(row)
			continue
		var out := 1.0 - smoothstep(0.15, CHAIN_LIFE, row[2])
		for i in LINKS:
			if _glob_count >= GLOBS:
				return
			var t := out * float(i + 1) / float(LINKS)
			var p: Vector3 = row[0].lerp(row[1], t)
			var r := 0.17 if i == LINKS - 1 else 0.075
			_globs.set_instance_transform(_glob_count, Transform3D(Basis.from_scale(Vector3(r, r, r)), p))
			_globs.set_instance_color(_glob_count, Color(0.36, 0.38, 0.4) if i < LINKS - 1 else Color(0.72, 0.34, 0.2))
			_glob_count += 1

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
	if not _chains.is_empty():
		_frame_chains(delta)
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
