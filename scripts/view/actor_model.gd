extends Node3D
## Animated humanoid view loaded from the shared CC0-derived rig (`assets/models`).
## Files use importer "keep" and are parsed at runtime with GLTFDocument, so headless
## editor imports stay error-free. If a model cannot load, callers fall back to the
## procedural figure (`field_art.gd`).
const ROOT := "res://assets/models/characters/presets/"
const PeopleLook := preload("res://scripts/view/look/people_look.gd")
const MATERIALS := {
	"palette": "res://assets/look/materials/palette_people.tres",
	"palette_emissive": "res://assets/materials/palette_emissive.tres",
	"shadow": "res://assets/materials/shadow.tres",
}
## Infected skip the rim light: it washed their grey skin to white in-engine; purple must carry the read.
const INFECTED_MATERIALS := {
	"palette": "res://assets/look/materials/palette_infected.tres",
	"palette_emissive": "res://assets/look/materials/palette_infected.tres",
	"shadow": "res://assets/materials/shadow.tres",
}
const LOOPING := ["idle", "walk", "run", "carry_idle", "carry_walk", "carry_run", "operate", "idle_2", "walk_shamble", "idle_shamble", "sleep", "gather_chop", "gather_pick", "build"]
## Source height of the rig in metres.
const RIG_HEIGHT := 1.75
## Ground speed (m/s) at which clips look planted at playback speed 1.0 for a 1.75 m figure.
## Measured from the clips (stance-foot velocity): walk 1.04, carry_walk 1.12, run 3.20, carry_run 3.20.
const WALK_SPEED := 1.05
const RUN_SPEED := 3.2
## Above this speed (scaled) figures switch from walk to run.
const RUN_BLEND_SPEED := 1.9

## Clip + playback speed that keeps feet planted at `ground_speed` (m/s) for this figure.
func locomotion(ground_speed: float, carrying: bool) -> Array:
	if ground_speed > RUN_BLEND_SPEED * scale_factor:
		var run := "carry_run" if carrying and player != null and player.has_animation("carry_run") else "run"
		return [run, clampf(ground_speed / (RUN_SPEED * scale_factor), 0.6, 1.6)]
	var walk := "carry_walk" if carrying else "walk"
	return [walk, clampf(ground_speed / (WALK_SPEED * scale_factor), 0.6, 1.6) if ground_speed > 0.05 else 1.0]
## Everybody but the hero stands in this group. Outside "detail" they throw no sun shadow (six skinned meshes each);
## the round one under the feet stays. Set by the display profile.
const CROWD := "crowd_figures"
static var crowd_shadows := true
static var _parsed: Dictionary = {}
static var _materials: Dictionary = {}
var player: AnimationPlayer
var clip := ""
var _last_point := Vector3.ZERO
var _has_last := false
var yaw_offset := PI
## height / RIG_HEIGHT, so speed thresholds scale with the figure.
var scale_factor := 1.0

## Build a model view named "Figure" under parent, or return null if unavailable.
static func create(parent: Node3D, kind: String, height: float, base_y: float) -> Node3D:
	var scene := _instance(ROOT + kind + ".glb")
	if scene == null:
		return null
	var view := (load("res://scripts/view/actor_model.gd") as GDScript).new() as Node3D
	view.name = "Figure"
	view.position.y = base_y
	var scale_value := height / RIG_HEIGHT
	scene.scale = Vector3.ONE * scale_value
	view.scale_factor = scale_value
	view.add_child(scene)
	parent.add_child(view)
	_apply_materials(scene, INFECTED_MATERIALS if kind.begins_with("shambler") else MATERIALS)
	view.player = scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if view.player != null:
		for name in LOOPING:
			if view.player.has_animation(name):
				view.player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	view.play("idle")
	PeopleLook.setup(view, kind)
	if not kind.begins_with("hero"):
		view.add_to_group(CROWD)
		view.shade(view)
	return view

## The sun shadow of the figure, or of a prop just put in its hand or on its back.
func shade(part: Node) -> void:
	if not is_in_group(CROWD):
		return
	var how := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if crowd_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if part is GeometryInstance3D:
		part.cast_shadow = how
	for mesh in part.find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = how
	if part == self:
		# The round spot under the feet lies above the ground decor, and darker when it is the only shadow.
		for spot in find_children("*_shadow", "MeshInstance3D", true, false):
			spot.position.y = 0.05
			spot.material_override = null if crowd_shadows else _spot_material()

static var _spot: StandardMaterial3D
static func _spot_material() -> StandardMaterial3D:
	if _spot == null:
		_spot = (load(MATERIALS["shadow"]) as StandardMaterial3D).duplicate()
		_spot.albedo_color.a = 0.42
	return _spot

static func _instance(path: String) -> Node3D:
	if not _parsed.has(path):
		_parsed[path] = null
		if FileAccess.file_exists(path):
			var document := GLTFDocument.new()
			var state := GLTFState.new()
			if document.append_from_file(path, state) == OK:
				_parsed[path] = [document, state]
	var pair: Variant = _parsed[path]
	if pair == null:
		return null
	return (pair[0] as GLTFDocument).generate_scene(pair[1]) as Node3D

static func _material(name: String, table: Dictionary = MATERIALS) -> Material:
	var path: String = table.get(name, "")
	if not _materials.has(path):
		_materials[path] = load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
	return _materials[path]

static func _apply_materials(node: Node, table: Dictionary = MATERIALS) -> void:
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		if mesh != null:
			for i in range(mesh.get_surface_count()):
				var source := mesh.surface_get_material(i)
				var shared := _material(source.resource_name, table) if source != null else null
				if shared != null:
					(node as MeshInstance3D).set_surface_override_material(i, shared)
	for child in node.get_children():
		_apply_materials(child, table)

func play(name: String, speed: float = 1.0) -> void:
	if player == null:
		return
	if not player.has_animation(name):
		if name == "idle_2" and player.has_animation("idle"):
			name = "idle"
		else:
			return
	if clip != name:
		var first := clip.is_empty()
		clip = name
		PeopleLook.on_clip(self, name)
		player.play(name, 0.18)
		if first or name.begins_with("idle"):
			# Start looping idles at a per-figure phase so crowds never move in lockstep (view-only).
			var length := player.get_animation(name).length
			if length > 0.0:
				player.seek(fmod(float(get_instance_id() % 997) * 0.61, length), true)
	player.speed_scale = speed

## Attach a static prop (e.g. "res://assets/models/carry/wood.glb", "…/carry/backpack_16.glb") to a rig socket
## ("back", "hand_r", "head"). Replaces whatever was attached to that socket before; pass "" to clear it.
## Returns the prop node, or null when the path or socket is missing. View only.
func attach(path: String, bone: String = "back") -> Node3D:
	var skeleton := find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		for node in find_children("*", "Skeleton3D", true, false):
			skeleton = node as Skeleton3D
			break
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return null
	var holder := skeleton.get_node_or_null("Socket_" + bone) as BoneAttachment3D
	if holder == null:
		holder = BoneAttachment3D.new()
		holder.name = "Socket_" + bone
		holder.bone_name = bone
		skeleton.add_child(holder)
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	if path.is_empty():
		return null
	var prop := _instance(path)
	if prop == null:
		return null
	holder.add_child(prop)
	_apply_materials(prop)
	shade(prop)
	return prop

## Face the way the figure moves between calls (like the procedural rig).
func face_movement(point: Vector3) -> float:
	var moved := 0.0
	if _has_last:
		var offset := Vector3(point.x - _last_point.x, 0.0, point.z - _last_point.z)
		moved = offset.length()
		if moved > 0.0001 and moved < 1.0:
			rotation.y = atan2(offset.x, offset.z) + (yaw_offset - PI)
	_last_point = point
	_has_last = true
	return moved

func face_direction(direction: Vector3) -> void:
	if direction.length_squared() > 0.0001:
		rotation.y = atan2(direction.x, direction.z) + (yaw_offset - PI)
