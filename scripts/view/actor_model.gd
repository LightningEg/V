extends Node3D
## Animated humanoid view loaded from the shared CC0-derived rig (`assets/models`).
## Files use importer "keep" and are parsed at runtime with GLTFDocument, so headless
## editor imports stay error-free. If a model cannot load, callers fall back to the
## procedural figure (`field_art.gd`).
const ROOT := "res://assets/models/characters/presets/"
const MATERIALS := {
	"palette": "res://assets/materials/palette_character.tres",
	"palette_emissive": "res://assets/materials/palette_emissive.tres",
	"shadow": "res://assets/materials/shadow.tres",
}
const LOOPING := ["idle", "walk", "run", "carry_idle", "carry_walk", "operate", "idle_2", "walk_shamble", "idle_shamble", "sleep", "gather_chop", "gather_pick", "build"]
## Source height of the rig in metres.
const RIG_HEIGHT := 1.75
static var _parsed: Dictionary = {}
static var _materials: Dictionary = {}
var player: AnimationPlayer
var clip := ""
var _last_point := Vector3.ZERO
var _has_last := false
var yaw_offset := PI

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
	view.add_child(scene)
	parent.add_child(view)
	_apply_materials(scene)
	view.player = scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if view.player != null:
		for name in LOOPING:
			if view.player.has_animation(name):
				view.player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	view.play("idle")
	return view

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

static func _material(name: String) -> Material:
	if not _materials.has(name):
		_materials[name] = load(MATERIALS[name]) if MATERIALS.has(name) and ResourceLoader.exists(MATERIALS[name]) else null
	return _materials[name]

static func _apply_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		if mesh != null:
			for i in range(mesh.get_surface_count()):
				var source := mesh.surface_get_material(i)
				var shared := _material(source.resource_name) if source != null else null
				if shared != null:
					(node as MeshInstance3D).set_surface_override_material(i, shared)
	for child in node.get_children():
		_apply_materials(child)

func play(name: String, speed: float = 1.0) -> void:
	if player == null or not player.has_animation(name):
		return
	if clip != name:
		clip = name
		player.play(name, 0.18)
	player.speed_scale = speed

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
