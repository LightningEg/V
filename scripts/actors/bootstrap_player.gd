extends CharacterBody3D
const Art=preload("res://scripts/view/field_art.gd")
const SimHero=preload("res://scripts/sim/sim_hero.gd")
const ActorModel=preload("res://scripts/view/actor_model.gd")
var _figure: Node3D
var _selection: MeshInstance3D
var player_locator: Label3D
## P1 movement controller. Session owns inventory, HP and encounters.
## The hero lives in the sim; this node is its view and the input device.
var hero: SimHero = SimHero.new()
var move_speed: float:
	get: return hero.move_speed
	set(value): hero.move_speed = value
var facing: Vector3:
	get: return hero.facing
	set(value): hero.facing = value
var spawn_position := Vector3(0, 0.8, 4)
var manual_intent := Vector2.ZERO
var touch_intent := Vector2.ZERO
var input_locked := false
var guided_direction := Vector3.ZERO
var _tool: Node3D
var _tool_time := 0.0
var _ranged_visual: Node3D
var _armor_visual: Node3D
var _large_pack: Node3D
var _melee_visual: Node3D
var _equipment_key:=""

static func install_actions() -> void:
	for spec in [["move_left", [KEY_A, KEY_LEFT]], ["move_right", [KEY_D, KEY_RIGHT]], ["move_up", [KEY_W, KEY_UP]], ["move_down", [KEY_S, KEY_DOWN]], ["attack", [KEY_SPACE]]]:
		var action: StringName = spec[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code in spec[1]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)

func face(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0, direction.z)
	if flat.length_squared() > 0.0001:
		hero.face(flat)
		rotation.y = atan2(-facing.x, -facing.z)

func swing_tool() -> void:
	_tool_time = 0.22


func _ready() -> void:
	install_actions()
	process_physics_priority = -10
	hero.spawn = spawn_position
	hero.position = spawn_position
	position = spawn_position
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.5
	collider.shape = capsule
	add_child(collider)
	var visual := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.5
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#e6b864")
	visual.material_override = material
	add_child(visual)
	visual.hide()
	# The hero wears the tier-1 Scavenger look (lamp-yellow scarf); older asset sets fall back to a survivor.
	var model: Node3D=ActorModel.create(self,"hero_scavenger",1.5,-0.75)
	if model==null:
		model=ActorModel.create(self,"survivor_b",1.5,-0.75)
	_figure=model if model!=null else Art.figure(self,material,1.5,-0.75,false,true)
	var ring:=CylinderMesh.new()
	ring.top_radius=0.51
	ring.bottom_radius=0.51
	ring.height=0.018
	ring.radial_segments=24
	var ring_mat:=Art.material(Color("#e9d5a1"))
	ring_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	_selection=Art.mesh(self,"PlayerMarker",ring,Vector3(0,-0.71,0),ring_mat)
	_selection.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Always-readable player locator, even behind a building or tree canopy.
	player_locator=Label3D.new()
	player_locator.name="PlayerLocator"
	player_locator.text="▼"
	player_locator.position=Vector3(0,1.03,0)
	player_locator.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	player_locator.font_size=42
	player_locator.pixel_size=0.008
	player_locator.outline_size=7
	player_locator.modulate=Color("#ffdc85")
	player_locator.no_depth_test=true
	add_child(player_locator)
	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.16, 0.14, 0.30)
	nose.mesh = nose_mesh
	nose.position = Vector3(0, 0.15, -0.38)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#28382e")
	nose.material_override = dark
	add_child(nose)
	nose.hide()
	_tool = Node3D.new()
	_tool.position = Vector3(0.45, 0.05, 0)
	add_child(_tool)
	var handle := MeshInstance3D.new()
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.075, 0.65, 0.075)
	handle.mesh = shaft
	handle.position.y = 0.15
	handle.material_override = dark
	_tool.add_child(handle)
	var blade := MeshInstance3D.new()
	var head := BoxMesh.new()
	head.size = Vector3(0.33, 0.18, 0.11)
	blade.mesh = head
	blade.position.y = 0.46
	blade.material_override = material
	_tool.add_child(blade)
	_melee_visual=Node3D.new()
	_tool.add_child(_melee_visual)
	_tool.remove_child(handle)
	_tool.remove_child(blade)
	_melee_visual.add_child(handle)
	_melee_visual.add_child(blade)
	_create_equipment()

static func planar_direction(input: Vector2) -> Vector3:
	return Vector3(input.x, 0, input.y).limit_length(1.0)

func bind(sim_hero: SimHero) -> void:
	hero = sim_hero
	hero.spawn = spawn_position
	hero.position = spawn_position
	position = hero.position

func reset_position() -> void:
	hero.spawn = spawn_position
	hero.reset()
	velocity = Vector3.ZERO
	global_position = hero.position
	guided_direction = Vector3.ZERO
	rotation.y = 0.0

## Teleport sim hero and view together (fixtures, restore).
func place(point: Vector3) -> void:
	hero.teleport(point)
	velocity = Vector3.ZERO
	global_position = point

## Show the hero at its authoritative sim position, extrapolated by the partial step.
func sync_view(ahead_seconds: float = 0.0) -> void:
	velocity = hero.velocity
	global_position = hero.position + Vector3(hero.velocity.x, 0, hero.velocity.z) * ahead_seconds
	if hero.facing.length_squared() > 0.0001:
		rotation.y = atan2(-facing.x, -facing.z)
	_pose_figure()

func _physics_process(delta: float) -> void:
	manual_intent = Vector2.ZERO if input_locked else (Input.get_vector("move_left", "move_right", "move_up", "move_down") + touch_intent).limit_length(1.0)
	var direction := planar_direction(manual_intent)
	if direction.length_squared() < 0.001 and not input_locked:
		direction = guided_direction.limit_length(1.0)
	else:
		guided_direction = Vector3.ZERO
	_tool_time = maxf(0.0, _tool_time - delta)
	if _tool != null:
		_tool.rotation.x = -sin(_tool_time / 0.22 * PI) * 1.5
	# Intent only: the sim moves the hero on its next fixed step.
	hero.direction = direction

func _create_equipment() -> void:
	_ranged_visual=Node3D.new()
	_tool.add_child(_ranged_visual)
	Art.box(_ranged_visual,"Receiver",Vector3(0.12,0.16,0.37),Vector3(0,0.13,-0.16),Color("#354843"))
	Art.box(_ranged_visual,"Barrel",Vector3(0.065,0.07,0.35),Vector3(0,0.15,-0.48),Color("#727f77"))
	Art.box(_ranged_visual,"Stock",Vector3(0.11,0.14,0.21),Vector3(0,0.12,0.12),Color("#91784f"))
	_armor_visual=Node3D.new()
	# Gear hangs on the node (not the model) so it never inherits the rig's flip/scale.
	var model_rig:=_figure is ActorModel
	(self if model_rig else _figure).add_child(_armor_visual)
	if model_rig:
		_armor_visual.position.y=-0.75
	Art.box(_armor_visual,"ChestPlate",Vector3(0.40,0.34,0.06),Vector3(0,0.83,-0.19),Color("#647c7a"))
	Art.box(_armor_visual,"PlateStripe",Vector3(0.32,0.055,0.065),Vector3(0,0.90,-0.22),Color("#d1b87d"))
	_large_pack=Node3D.new()
	(self if model_rig else _figure).add_child(_large_pack)
	if model_rig:
		_large_pack.position.y=-0.75
	Art.box(_large_pack,"HaulerFrame",Vector3(0.46,0.53,0.24),Vector3(0,0.85,0.31),Color("#5c6d52"))
	Art.box(_large_pack,"HaulerRoll",Vector3(0.48,0.15,0.22),Vector3(0,1.16,0.31),Color("#c2aa74"))
	set_equipment("standard","melee",false)

func set_equipment(bag: String,weapon: String,armored: bool) -> void:
	var key: String="%s/%s/%s" % [bag,weapon,armored]
	if _equipment_key==key or _ranged_visual==null:
		return
	_equipment_key=key
	_melee_visual.visible=weapon!="ranged"
	_ranged_visual.visible=weapon=="ranged"
	_armor_visual.visible=armored
	_large_pack.visible=bag=="hauler"

func _pose_figure() -> void:
	if _figure is ActorModel:
		var view:=_figure as ActorModel
		view.rotation.y=PI  # the node already turns toward facing; the rig faces +Z
		var moving: bool=Vector2(hero.velocity.x,hero.velocity.z).length()>0.4
		if hero.dash_time>0.0:
			view.play("run",1.6)
		elif hero.attack_phase=="windup" or hero.attack_phase=="recovery":
			view.play("attack_ranged" if _equipment_key.contains("ranged") else "attack_melee",1.4)
		elif moving:
			var loco: Array=view.locomotion(Vector2(hero.velocity.x,hero.velocity.z).length(),false)
			view.play(loco[0],loco[1])
		else:
			view.play("idle")
	else:
		Art.pose(_figure, position, false)
