extends RefCounted
## World set pieces that replace debug-looking shapes. Looks only: no collision, no gameplay.
##  - Deposit pad: the blue disc becomes trampled ground with a crate and barrel pile at its back edge.
##  - Nest arena: the flat grey box and dashed stripes become blighted ground, a ruined wall and a dead tree.
##  - Paths: the pale flat strips become worn dirt.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const SoftNoise := preload("res://scripts/view/look/soft_noise.gd")
const CONCRETE := Color("#6f6c66")
const DEAD := Color("#3a3034")

const SOFT_GROUND := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, depth_draw_never, cull_disabled;
uniform vec3 base : source_color = vec3(0.45, 0.37, 0.27);
uniform vec3 dark : source_color = vec3(0.33, 0.27, 0.20);
uniform float edge = 0.32;
uniform float round_shape = 0.0;   // 1 = round patch (PlaneMesh UV); 0 = strip (fades across local X)
uniform float half_width = 0.38;
varying vec3 wpos;
varying vec3 lpos;
NOISE
void vertex(){ wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lpos = VERTEX; }
void fragment(){
	float n = noise(wpos.xz * 1.7) * 0.6 + noise(wpos.xz * 5.0) * 0.4;
	float d = round_shape > 0.5 ? length((UV - 0.5) * 2.0) : abs(lpos.x) / half_width;
	ALBEDO = mix(dark, base, n);
	ALPHA = 1.0 - smoothstep(1.0 - edge - n * 0.25, 1.0 - n * 0.08, d);
	ROUGHNESS = 1.0;
}
"""

## Worn paths (2026-12-20 beauty pass): soft dirt patches instead of hard 2x2 m squares. Each path cell is a
## slightly larger plane whose edge fades with noise, coloured in world space, so neighbouring cells merge into
## one trail and the grass shows through at the borders. `strength` is how trodden the tier is.
const SOFT_PATH := """
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, depth_draw_never, cull_back;
uniform vec3 base : source_color = vec3(0.55, 0.45, 0.32);
uniform vec3 dark : source_color = vec3(0.42, 0.34, 0.24);
uniform float strength = 0.8;
uniform float winter = 0.0;
varying vec3 wpos;
varying vec3 lpos;
float hash(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
NOISE
void vertex(){ wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lpos = VERTEX; }
void fragment(){
	float n = noise(wpos.xz * 1.3) * 0.65 + noise(wpos.xz * 4.1) * 0.35;
	// Each patch fades out over its neighbour and both together are as strong as one: no rings where they overlap.
	vec2 bend = (vec2(noise(wpos.xz * 0.9), noise(wpos.zx * 0.9 + 31.0)) - 0.5) * 0.5;
	vec2 q = 1.0 - smoothstep(0.6, 1.4, abs(lpos.xz + bend));
	float speck = step(0.97, hash(floor(wpos.xz * 9.0)));
	vec3 c = mix(dark, base, n);
	c = mix(c, c * 1.25, speck * 0.6);
	ALBEDO = mix(c, vec3(0.70, 0.70, 0.68), winter * 0.75); // trodden snow
	ALPHA = strength * q.x * q.y;
	ROUGHNESS = 1.0;
}
"""
static var _path_shader: Shader

## A soft path patch for one 2x2 m path cell and its material (tier 0 = light dirt, 1 = worn).
static func soft_path_mesh() -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = Vector2(3.4, 3.4)
	return m

static func soft_path_material(tier: int) -> ShaderMaterial:
	if _path_shader == null:
		_path_shader = SoftNoise.shader(SOFT_PATH)
	var mat := ShaderMaterial.new()
	mat.shader = _path_shader
	mat.render_priority = tier
	if tier == 0:
		mat.set_shader_parameter("base", Color("#b99866"))
		mat.set_shader_parameter("dark", Color("#94784f"))
		mat.set_shader_parameter("strength", 0.22) # quiet: trails come by themselves and must not hide what lies around (owner, 2026-12-26)
	else:
		mat.set_shader_parameter("base", Color("#c79c66"))
		mat.set_shader_parameter("dark", Color("#a57a4b"))
		mat.set_shader_parameter("strength", 0.42)
	return mat

static func build(world: Node) -> void:
	if world.get_node_or_null("LookProps") != null:
		return
	var root := Node3D.new()
	root.name = "LookProps"
	world.add_child(root)
	_deposit(world, root)
	_supplies(world, root)
	_nest(world, root)
	_paths(world)

static func _soft(base: Color, dark: Color, edge: float, round_shape: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SoftNoise.shader(SOFT_GROUND)
	m.set_shader_parameter("base", base)
	m.set_shader_parameter("dark", dark)
	m.set_shader_parameter("edge", edge)
	m.set_shader_parameter("round_shape", 1.0 if round_shape else 0.0)
	return m

static func _deposit(world: Node, root: Node3D) -> void:
	var pad := world.get_node_or_null("DepositPad") as MeshInstance3D
	if pad == null:
		return
	var radius := 1.6
	if pad.mesh is CylinderMesh:
		radius = (pad.mesh as CylinderMesh).top_radius
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.2, radius * 2.2)
	plane.mesh = pm
	plane.material_override = _soft(Color("#c0986a"), Color("#a07a50"), 0.35, true)
	plane.position = Vector3(pad.global_position.x, 0.058, pad.global_position.z)
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(plane)
	pad.visible = false
	var back := Vector3(pad.global_position.x, 0, pad.global_position.z - radius * 0.75)
	var k := MeshKit.new()
	var wood := Round.paint("#c08d55")
	Things.crate(k, back + Vector3(-0.35, 0, 0), 0.52, wood, 0.14)
	Things.crate(k, back + Vector3(0.25, 0, 0.05), 0.46, wood.darkened(0.12), -0.2)
	Things.crate(k, back + Vector3(-0.1, 0.5, 0.0), 0.42, wood.lightened(0.08), 0.35)
	Round.barrel(k, Transform3D(Basis(), back + Vector3(0.85, 0, 0.1)), 0.24, 0.62, Round.paint("#c8452f"), Round.paint("#8a2f22"))
	Round.barrel(k, Transform3D(Basis(), back + Vector3(-0.95, 0, 0.2)), 0.24, 0.62, Round.paint("#4f8a9a"), Round.paint("#38606c"))
	root.add_child(k.instance("DepositCrates"))

## The pile of supplies beside the HQ (a plain box is what one bumps into).
static func _supplies(world: Node, root: Node3D) -> void:
	var box := world.get_node_or_null("Obstacle") as Node3D
	if box == null:
		return
	for m in box.find_children("*", "MeshInstance3D", true, false):
		m.hide()
	var details := world.get_node_or_null("SupplyStackDetails") as Node3D
	if details != null:
		details.hide()
	var at := Vector3(box.global_position.x, 0, box.global_position.z)
	var k := MeshKit.new()
	Round.block(k, at + Vector3(0, 0.07, 0), Vector3(2.95, 0.14, 1.95), 0.05, Round.paint("#9b6b42"))
	for row in [[-0.95, -0.45, 0.85, "#c08d55"], [0.0, -0.45, 0.85, "#5f9a86"], [0.95, -0.45, 0.85, "#c08d55"], [-0.95, 0.48, 0.8, "#d0a05e"]]:
		Things.crate(k, at + Vector3(row[0], 0.13, row[1]), row[2], Round.paint(row[3]), 0.05 * row[0])
	Things.crate(k, at + Vector3(-0.5, 0.98, -0.4), 0.62, Round.paint("#d0a05e"), 0.3)
	for i in 3:
		Things.sack(k, at + Vector3(0.0 + 0.45 * i, 0.13, 0.5 + 0.12 * (i % 2)), 0.27, Round.paint("#dcc08a").darkened(0.05 * i), Round.paint("#8d5f3c"))
	root.add_child(k.instance("Supplies"))

static func _nest(world: Node, root: Node3D) -> void:
	var zone := world.get_node_or_null("EnemyZone") as Node3D
	if zone == null:
		return
	var size := Vector3(8, 0.03, 6)
	for m in zone.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		if mesh is BoxMesh:
			size = (mesh as BoxMesh).size
		(m as MeshInstance3D).visible = false
	var centre := zone.global_position
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size.x * 1.25, size.z * 1.35)
	plane.mesh = pm
	plane.material_override = _soft(Color("#463a44"), Color("#2c252b"), 0.45, true)
	plane.position = Vector3(centre.x, 0.04, centre.z)
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(plane)
	var details := world.get_node_or_null("NestDetails") as Node3D
	if details:
		details.visible = false
	# A ruined corner wall at the back, a dead tree at one side, a little rubble: edges only, never in the middle.
	var back := centre + Vector3(-size.x * 0.42, 0, -size.z * 0.45)
	_box(root, Vector3(2.2, 1.1, 0.25), back + Vector3(0.9, 0.55, 0), CONCRETE, 0.0)
	_box(root, Vector3(0.25, 0.7, 1.4), back + Vector3(-0.1, 0.35, 0.6), CONCRETE, 0.0)
	_box(root, Vector3(0.6, 0.3, 0.25), back + Vector3(2.1, 0.15, 0.15), CONCRETE, 25.0)
	var tree := centre + Vector3(size.x * 0.5, 0, -size.z * 0.3)
	_box(root, Vector3(0.16, 1.6, 0.16), tree + Vector3(0, 0.8, 0), DEAD, 4.0)
	_branch(root, tree + Vector3(0, 1.2, 0), 35.0, 0.7)
	_branch(root, tree + Vector3(0, 1.45, 0), -40.0, 0.55)
	for i in range(4):
		_box(root, Vector3(0.3, 0.12, 0.22), centre + Vector3(size.x * (0.3 - 0.2 * i), 0.06, size.z * 0.48), Color("#6a6259"), float(i) * 37.0)

static func _paths(world: Node) -> void:
	var paths := world.get_node_or_null("Paths")
	if paths == null:
		return
	var mat := _soft(Color("#c79c66"), Color("#a57a4b"), 0.30, false)
	mat.set_shader_parameter("half_width", 0.40)
	for child in paths.get_children():
		if String(child.name).begins_with("Trail"):
			for m in child.find_children("*", "MeshInstance3D", true, false):
				(m as MeshInstance3D).material_override = mat
				(m as MeshInstance3D).scale.x = 1.35
				(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, yaw: float) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.rotation_degrees.y = yaw
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	m.material_override = mat
	parent.add_child(m)

static func _branch(parent: Node3D, pos: Vector3, angle: float, length: float) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.08, length, 0.08)
	m.mesh = b
	m.position = pos + Vector3(sin(deg_to_rad(angle)) * length * 0.5, cos(deg_to_rad(angle)) * length * 0.5, 0)
	m.rotation_degrees.z = -angle
	var mat := StandardMaterial3D.new()
	mat.albedo_color = DEAD
	m.material_override = mat
	parent.add_child(m)
