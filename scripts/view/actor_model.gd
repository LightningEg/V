extends Node3D
## Animated humanoid view loaded from the shared CC0-derived rig (`assets/models`).
## Files use importer "keep" and are parsed at runtime with GLTFDocument, so headless
## editor imports stay error-free. If a model cannot load, callers fall back to the
## procedural figure (`field_art.gd`).
const ROOT := "res://assets/models/characters/presets/"
const PeopleLook := preload("res://scripts/view/look/people_look.gd")
const AttackLayer := preload("res://scripts/view/attack_layer.gd")
const FoePose := preload("res://scripts/view/foe_pose.gd")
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
## Each kind of infected has its own skin, so one glance tells the fast from the heavy.
const INFECTED_TINT := {"walker": Color(1.25, 1.05, 1.62), "runner": Color(1.9, 0.9, 0.8), "brute": Color(0.8, 1.12, 0.6),
	"spitter": Color(0.95, 1.15, 0.5), "looter": Color(1.55, 1.2, 0.95), "crusher": Color(1.0, 0.86, 0.74), "spewer": Color(1.05, 0.5, 0.75),
	"bearer": Color(0.95, 1.0, 1.15), "burster": Color(1.75, 1.0, 0.45), "howler": Color(1.35, 1.3, 1.45), "rammer": Color(1.25, 0.72, 0.55), "mother": Color(1.15, 0.85, 1.1)}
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

## The six body parts of a preset become one skinned mesh: 3 draw calls a figure instead of 13.
static func _one_mesh(scene: Node3D, kind: String) -> void:
	var parts: Array = scene.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.skin != null and m.mesh != null)
	if parts.size() < 2:
		return
	var by_material := {}
	for part in parts:
		for i in part.mesh.get_surface_count():
			var material: Material = part.mesh.surface_get_material(i)
			var key := material.resource_name if material != null else ""
			if not by_material.has(key):
				by_material[key] = {"material": material, "arrays": []}
			by_material[key]["arrays"].append(part.mesh.surface_get_arrays(i))
	var mesh := ArrayMesh.new()
	for key in by_material:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _shared_corners(_join(by_material[key]["arrays"])))
		mesh.surface_set_material(mesh.get_surface_count() - 1, by_material[key]["material"])
	parts[0].mesh = mesh
	parts[0].name = kind + "_figure"
	for part in parts.slice(1):
		part.get_parent().remove_child(part)
		part.free()

## Corners that are the same in everything are kept once: the bones move every corner of every figure in every frame.
static func _shared_corners(arrays: Array) -> Array:
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.deindex()
	tool.index()
	return tool.commit_to_arrays()

static func _join(list: Array) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	var offset := 0
	for arrays in list:
		for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			if arrays[channel] == null:
				continue
			if out[channel] == null:
				out[channel] = arrays[channel].duplicate()
			else:
				out[channel].append_array(arrays[channel])
		var indices := PackedInt32Array()
		if out[Mesh.ARRAY_INDEX] != null:
			indices = out[Mesh.ARRAY_INDEX]
		for i in arrays[Mesh.ARRAY_INDEX]:
			indices.append(i + offset)
		out[Mesh.ARRAY_INDEX] = indices
		offset += arrays[Mesh.ARRAY_VERTEX].size()
	return out

var _layer: AttackLayer
## The upper-body layer (made on first use).
func arms() -> AttackLayer:
	if _layer == null:
		var skeleton := skeleton_of()
		if skeleton == null or player == null:
			return null
		_layer = AttackLayer.new()
		_layer.name = "Arms"
		skeleton.add_child(_layer)
		_layer.setup(player)
	return _layer

var _foe: FoePose
## The special moves of infected (made on first use, runs after the arms).
func foe_pose() -> FoePose:
	if _foe == null and skeleton_of() != null:
		_foe = FoePose.new()
		_foe.name = "FoePose"
		_foe.active = false
		skeleton_of().add_child(_foe)
	return _foe

## The holder of something worn (see dress), null without it.
func worn(slot: String) -> Node3D:
	var skeleton := skeleton_of()
	return skeleton.get_node_or_null("Dress_" + slot) as Node3D if skeleton != null else null

## Where the tool or gun is held (the middle of the figure without one).
func hand() -> Vector3:
	if not is_instance_valid(_holder):
		_holder = find_child("LookHand", true, false) as Node3D
	return _holder.global_position if _holder != null else global_position + Vector3(0, 0.8, 0)

var _holder: Node3D

## The end of the barrel of the gun in the hand.
func barrel(gun: String) -> Vector3:
	hand()
	if _holder == null or _holder.get_child_count() == 0:
		return hand()
	return (_holder.get_child(0) as Node3D).global_transform * Vector3(0, float(PeopleLook.Tools.MUZZLE.get(gun, 0.9)), 0.03)

var _skeleton: Skeleton3D
func skeleton_of() -> Skeleton3D:
	if not is_instance_valid(_skeleton):
		for node in find_children("*", "Skeleton3D", true, false):
			_skeleton = node
			break
	return _skeleton

## Asleep: nobody can see this figure, so it does not move its limbs (crowd_view.gd).
var awake := true
func set_awake(on: bool) -> void:
	if player == null or awake == on:
		return
	awake = on
	player.active = on
	_owed = 0.0
	var runtime := get_node_or_null("LookRuntime")
	if runtime != null:
		runtime.awake(on)
	if on and not clip in LOOPING and player.is_playing():
		player.seek(player.current_animation_length, true) # it fell while nobody looked: it lies there already
	place_spot()

## The limbs move in every frame (1) or in every second one (2), where nobody can tell: crowd_view.gd decides and
## then calls `limbs` itself. A blow, a fall or a flinch always gets every frame.
var pace := 1
var _owed := 0.0
func set_pace(frames: int) -> void:
	if player == null or pace == frames:
		return
	pace = frames
	if _owed > 0.0 and awake:
		player.advance(_owed)
	_owed = 0.0
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if frames > 1 else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

## One frame of a figure at half pace. `now`: it is its turn.
func limbs(delta: float, now: bool) -> void:
	_owed += delta
	if now and awake:
		player.advance(_owed)
		_owed = 0.0

## Clips in which little moves, and that never need every frame.
const CALM := {"idle": true, "idle_2": true, "carry_idle": true, "operate": true, "sleep": true, "idle_shamble": true}
## Nothing lies over the clip that has to be seen in every frame.
func plain() -> bool:
	return _layer == null and _foe == null and clip in LOOPING

## A mesh fixed to a bone ("head", "chest", "foot.l"): gear, helmets. `slot` names it; null takes it off.
func dress(slot: String, bone: String, mesh: Mesh, material: Material) -> void:
	var skeleton := skeleton_of()
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return
	var holder := skeleton.get_node_or_null("Dress_" + slot) as BoneAttachment3D
	if mesh == null:
		if holder != null:
			skeleton.remove_child(holder)
			holder.queue_free()
		return
	if holder == null:
		holder = BoneAttachment3D.new()
		holder.name = "Dress_" + slot
		holder.bone_name = bone
		skeleton.add_child(holder)
		holder.add_child(MeshInstance3D.new())
	_flashing = []
	var shown := holder.get_child(0) as MeshInstance3D
	shown.mesh = mesh
	shown.material_override = material
	shade(holder)

## A short white flash over the whole figure.
static var _white: StandardMaterial3D
static var _pale: StandardMaterial3D # the same, weaker: big ones are hit all the time
var _flashing: Array = [] # the body and what is fixed to it, looked up once
func flash(on: bool, weak: bool = false) -> void:
	if _white == null:
		_white = StandardMaterial3D.new()
		_white.albedo_color = Color(1.0, 0.95, 0.85, 0.75)
		_white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_pale = _white.duplicate()
		_pale.albedo_color.a = 0.3
	if _flashing.is_empty() or not _flashing.all(func(m): return is_instance_valid(m)):
		_flashing = find_children("*_figure", "MeshInstance3D", true, false)
		for holder in skeleton_of().get_children():
			if holder.name.begins_with("Dress_"):
				_flashing.append(holder.get_child(0))
	for mesh in _flashing:
		mesh.material_overlay = (_pale if weak else _white) if on else null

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
		for spot in _own_spots():
			spot.position.y = 0.05
			spot.material_override = null if crowd_shadows else _spot_material()
			_spot_stands = _within(spot)

func _own_spots() -> Array:
	if _spots.is_empty():
		_spots = find_children("*_shadow", "MeshInstance3D", true, false)
	return _spots

## Where a part stands in the figure, without the leaning of the body.
func _within(part: Node3D) -> Transform3D:
	var out := part.transform
	var above := part.get_parent() as Node3D
	while above != null and above != self:
		out = (Transform3D(Basis.from_scale(Vector3.ONE * scale_factor), Vector3.ZERO) if above.get_parent() == self else above.transform) * out
		above = above.get_parent() as Node3D
	return out

## The spots of a whole crowd are one picture (crowd_view.gd): the figure's own is hidden and its place is told.
var crowd: Node
var _place := -1
var _spot_stands := Transform3D.IDENTITY
func share_spot(with: Node) -> void:
	if crowd == with:
		return
	crowd = with
	if _own_spots().is_empty():
		return
	_place = crowd.spots.take()
	for spot in _spots:
		spot.hide()
		_spot_stands = _within(spot)
	place_spot()

## Call it when the figure has moved.
func place_spot() -> void:
	if _place < 0 or not is_inside_tree():
		return
	if awake and is_visible_in_tree():
		crowd.spots.put(_place, global_transform * _spot_stands)
	else:
		crowd.spots.clear(_place)

func _exit_tree() -> void:
	if _place >= 0 and is_instance_valid(crowd):
		crowd.spots.give_back(_place)
	if _place >= 0:
		for spot in _spots:
			spot.show()
	_place = -1
	crowd = null

static var _spot: StandardMaterial3D
static func _spot_material() -> StandardMaterial3D:
	if _spot == null:
		_spot = (load(MATERIALS["shadow"]) as StandardMaterial3D).duplicate()
		_spot.albedo_color.a = 0.42
	return _spot

## The same two for the common picture of a crowd (crowd_view.gd): over the worn paths, under the rings of a fight.
static var _crowd_spots: Array = []
static func crowd_spot_material() -> Material:
	if _crowd_spots.is_empty():
		for one in [_spot_material(), _material("shadow")]:
			_crowd_spots.append(one.duplicate())
			_crowd_spots[-1].render_priority = 1
	return _crowd_spots[1 if crowd_shadows else 0]

## A file is read once and kept as a packed scene: every copy has the same bone names (a second generate_scene()
## renames them, so only the first figure of each kind found its hands) and shares its animations.
static func _instance(path: String) -> Node3D:
	if not _parsed.has(path):
		_parsed[path] = null
		if FileAccess.file_exists(path):
			var document := GLTFDocument.new()
			var state := GLTFState.new()
			if document.append_from_file(path, state) == OK:
				var made := document.generate_scene(state) as Node3D
				_one_mesh(made, path.get_file().get_basename())
				var packed := PackedScene.new()
				if packed.pack(made) == OK:
					_parsed[path] = packed
				made.free()
	var kept: Variant = _parsed[path]
	return (kept as PackedScene).instantiate() as Node3D if kept != null else null

static func _material(name: String, table: Dictionary = MATERIALS) -> Material:
	var path: String = table.get(name, "")
	if not _materials.has(path):
		_materials[path] = load(path) if not path.is_empty() and ResourceLoader.exists(path) else null
	return _materials[path]

static var _skins: Dictionary = {} # kind -> [mesh, material]
func skin(kind: String) -> void:
	if not INFECTED_TINT.has(kind):
		return
	for shown in find_children("*_figure", "MeshInstance3D", true, false):
		if not _skins.has(kind):
			_skins[kind] = _tinted(shown.mesh, INFECTED_TINT[kind])
		shown.mesh = _skins[kind][0]
		shown.set_surface_override_material(0, _skins[kind][1])

## Skin and the lumps on it, a little lighter, in one draw call: the colour of a corner says which it is.
static func _tinted(source: Mesh, tint: Color) -> Array:
	var made := (load(INFECTED_MATERIALS["palette"]) as StandardMaterial3D).duplicate() as StandardMaterial3D
	made.albedo_color = tint * 1.4
	made.vertex_color_use_as_albedo = true
	made.emission_enabled = true # a little light of their own: nobody is a black shape in the shade or at night
	made.emission = tint.clamp() * 0.11
	var skin_shade := Color.WHITE / 1.4 # this renderer mixes the colours as they are written
	var parts: Array = []
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var material := source.surface_get_material(i)
		var colors := PackedColorArray()
		colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
		colors.fill(Color.WHITE if material != null and material.resource_name == "palette_emissive" else skin_shade)
		arrays[Mesh.ARRAY_COLOR] = colors
		parts.append(arrays)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _join(parts))
	mesh.surface_set_material(0, made)
	return [mesh, made]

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
	if clip == name: # nearly always
		if player.speed_scale != speed:
			player.speed_scale = speed
		return
	if not player.has_animation(name):
		if name == "idle_2" and player.has_animation("idle"):
			name = "idle"
		else:
			return
	if clip != name:
		var first := clip.is_empty()
		var stride := -1.0
		if STRIDES.has(name) and STRIDES.has(clip) and player.current_animation == clip:
			stride = player.current_animation_position / player.current_animation_length
		clip = name
		PeopleLook.on_clip(self, name)
		player.play(name, float(BLENDS.get(name, 0.18)))
		var length := player.get_animation(name).length
		if stride >= 0.0:
			player.seek(stride * length, true) # walk to run and back: the same foot stays in front
		elif length > 0.0 and ((first and LOOPING.has(name)) or STRIDES.has(name) or name.begins_with("idle")):
			# Start loops at a per-figure phase so crowds never move in lockstep (view-only).
			player.seek(fmod(float(get_instance_id() % 997) * 0.61, length), true)
	player.speed_scale = speed

const STRIDES := ["walk", "run", "carry_walk", "carry_run"]
## Seconds one clip takes to flow into the next (0.18 for all others).
const BLENDS := {"idle": 0.25, "idle_shamble": 0.25, "carry_idle": 0.25, "knocked_out": 0.07, "get_up": 0.12, "cheer": 0.2}

## Getting up. A falling body comes to lie behind its feet, the clip of getting up starts over them: the body is moved
## to where it lay and comes back over its feet as it rises, so nobody slides along the ground or jumps.
const LAY_BEHIND := 0.52 # of the height
var _rise_time := -1.0
var _rise_long := 1.0
## `skip`: seconds of the clip left out at the start (it only stirs there).
func get_up(seconds: float, skip: float = 0.7, lay_here: bool = true) -> void:
	if player == null or not player.has_animation("get_up"):
		return
	clip = ""
	play("get_up", (player.get_animation("get_up").length - skip) / seconds)
	player.seek(skip, true)
	_rise_time = 0.0
	_rise_long = seconds if lay_here else 0.0

func rising() -> bool:
	return _rise_time >= 0.0

func stop_rising() -> void:
	_rise_time = -1.0

## Once a frame while it gets up: how far ahead the body goes (for pose_body).
func rise_step(delta: float) -> float:
	_rise_time += delta
	var ahead := 0.0
	if _rise_long > 0.0:
		var blend := float(BLENDS["get_up"])
		ahead = -LAY_BEHIND * RIG_HEIGHT * scale_factor * clampf(_rise_time / blend, 0.0, 1.0) * (1.0 - smoothstep(0.1, 0.85, _rise_time / _rise_long))
	if clip != "get_up" or not player.is_playing():
		_rise_time = -1.0
	return ahead

## The round shadow lies under the body, not under the feet: `lying` 0..1, `gone` 0..1 as the body sinks `deep` metres.
var _spots: Array = []
var _spot_pose := Vector3(-1, -1, -1)
func spot_under(lying: float, gone: float = 0.0, deep: float = 0.0) -> void:
	var pose := Vector3(lying, gone, deep)
	if pose == _spot_pose:
		return
	_spot_pose = pose
	for spot in _own_spots():
		spot.position.z = -0.75 * lying
		spot.position.y = 0.05 + deep / scale_factor
		var left := 1.0 - gone
		spot.scale = Vector3(left, 1.0, (1.0 + 0.55 * lying) * left)
		_spot_stands = _within(spot)
	place_spot()

## It lies there already (a loaded game): no second fall.
func lie_at_once() -> void:
	play("knocked_out")
	if player != null and clip == "knocked_out":
		player.seek(player.current_animation_length, true)

## The body's own movement on top of the clip: leaning into a run or a turn, a lunge, the jolt of a hit.
## `lean` forward and `roll` to the left in radians, `ahead` and `up` in metres, `squash` 0..1 (pressed flat).
var _body: Node3D
func pose_body(lean: float, roll: float, ahead: float = 0.0, squash: float = 0.0, up: float = 0.0) -> void:
	if _body == null:
		if get_child_count() == 0:
			return
		_body = get_child(0) as Node3D
	var size := Vector3.ONE * scale_factor
	size.y *= 1.0 - squash
	size.x *= 1.0 + squash * 0.5
	size.z *= 1.0 + squash * 0.5
	_body.transform = Transform3D(Basis.from_euler(Vector3(lean, 0.0, roll)) * Basis.from_scale(size), Vector3(0.0, up, ahead))

## Reads a figure or a thing people carry ahead of time: the first of a kind made a frame wait for its file.
## False when that cost nothing.
static func warm(path: String) -> bool:
	if _parsed.has(path):
		return false
	var made := _instance(path)
	if made != null:
		made.free()
	return made != null

## Attach a static prop (e.g. "res://assets/models/carry/wood.glb", "…/carry/backpack_16.glb") to a rig socket
## ("back", "hand_r", "head"). Replaces whatever was attached to that socket before; pass "" to clear it.
## Returns the prop node, or null when the path or socket is missing. View only.
func attach(path: String, bone: String = "back") -> Node3D:
	var skeleton := skeleton_of()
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
