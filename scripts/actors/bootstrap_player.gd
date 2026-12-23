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
const PeopleLook=preload("res://scripts/view/look/people_look.gd")
const GearLook=preload("res://scripts/view/look/gear_look.gd")
var _large_pack: Node3D
var _equipment_key:=""
var _weapon:="machete"
## "" or what the hero does with both hands where they stand: "operate", "build".
var task:=""
## Seconds the tool of the last bit of gathering stays in the hand.
var _tool_time:=0.0
var _shown_tool:=""
var _swings:=0
var _heading:=0.0
var _aim:=0.0
var _flash:=0.0
var _back:=false
## The view runs a little ahead of the ten steps a second; what a new step corrects fades out in a blink.
var _seen_pace := Vector3.ZERO
var _seen_hero:=Vector3.INF
var _offset:=Vector3.ZERO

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

## One bit of gathering: the arms swing the right tool, the legs go on.
func gather(kind: String, windup: float=0.08) -> void:
	var view:=_model()
	if view==null or view.arms()==null:
		return
	_tool_time=1.7 # it stays in the hand between two swings
	if view.arms().striking():
		return
	_blow_time=0.0
	_blow_windup=maxf(0.06,windup)
	_blow_push=0.1
	_hold({"wood":"axe","scrap":"pick"}.get(kind,"none"))
	view.arms().lean=16.0
	view.arms().strike("gather_pick" if kind=="scrap" else "gather_chop",windup,0.42)

## How far the whole body goes with a blow (metres; below 0 = the kick of a gun).
const PUSH:={"slash":0.2,"thrust":0.34,"smash":0.3,"spread":-0.16,"shot":-0.08,"pierce":-0.2}
## A blow or a shot that lands in `windup` seconds. True when it comes from the other side (blades alternate).
func strike(look: String,windup: float,recover: float) -> bool:
	_tool_time=0.0
	_hold(_weapon)
	_swings+=1
	_blow_time=0.0
	_blow_windup=maxf(0.04,windup)
	_blow_push=float(PUSH.get(look,-0.08))
	var back:=look=="slash" and _swings%2==0
	var view:=_model()
	if view!=null and view.arms()!=null:
		view.arms().lean=8.0 if look=="slash" else 0.0
		view.arms().strike("attack_melee" if look=="slash" else "attack_ranged",windup,recover,back,(-1.0 if back else 1.0) if look=="slash" else 0.0)
	return back

func hurt(from: Vector3) -> void:
	_flash=0.1
	_jolt=1.0
	var view:=_model()
	if view!=null and view.arms()!=null:
		view.arms().flinch((hero.position-from).rotated(Vector3.UP,-rotation.y-PI),1.0)
		view.flash(true)

## Where a gun's barrel ends.
func muzzle() -> Vector3:
	var view:=_model()
	if view!=null and view.arms()!=null and view.arms().stance!="":
		return view.barrel(view.arms().stance)
	return (_model().hand() if _model()!=null else global_position)+hero.facing*0.55+Vector3(0,0.06,0)

## Knocked out: thrown back a little from the blow, he lies there. The rules are in sim_combat.gd; `stand` ends it.
const THROWN := 0.5
var _lies := -1.0
var _throw := Vector3.ZERO
func fall(from: Vector3) -> void:
	_lies = 0.0
	guided_direction = Vector3.ZERO
	_tool_time = 0.0
	_blow_time = -1.0
	var way := Vector3(hero.position.x - from.x, 0, hero.position.z - from.z)
	_throw = way.normalized() if way.length() > 0.05 else -hero.facing
	_heading = atan2(_throw.x, _throw.z) # he faces the blow (the node looks along -Z)
	rotation.y = _heading
	var view := _model()
	if view != null:
		if view.arms() != null:
			view.arms().stop()
			view.arms().aim = 0.0
		view.pose_body(0.0, 0.0)

## On the feet again: at HQ with the clip of getting up, or at once (a loaded game).
func stand(get_up: bool) -> void:
	_lies = -1.0
	_seen_hero = Vector3.INF
	_offset = Vector3.ZERO
	_lean = 0.0
	_roll = 0.0
	_jolt = 0.0
	_aim = 0.0
	velocity = Vector3.ZERO
	global_position = hero.position
	_heading = atan2(-hero.facing.x, -hero.facing.z)
	rotation.y = _heading
	var view := _model()
	if view == null:
		return
	view.spot_under(0.0)
	view.stop_rising()
	if get_up:
		view.get_up(0.8, 1.0, false)
	else:
		_pose_figure()

func _show_lying(delta: float) -> void:
	_lies += delta
	velocity = Vector3.ZERO
	var out := 1.0 - minf(1.0, _lies / 0.45)
	global_position = hero.position + _throw * THROWN * (1.0 - out * out)
	var view := _model()
	if view != null:
		view.play("knocked_out", 1.25)
		view.spot_under(smoothstep(0.1, 0.4, _lies))

func _model() -> ActorModel:
	return _figure as ActorModel

func _hold(tool: String) -> void:
	var view:=_model()
	if view==null or tool==_shown_tool:
		return
	_shown_tool=tool
	view.set_meta("weapon",tool)
	PeopleLook.refresh(view)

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
	var ring:=_ring_mesh(0.47,0.55)
	var ring_mat:=Art.material(Color("#e9d5a1"))
	ring_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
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
	_create_equipment()

## A thin flat ring: marks the hero without covering the ground under him (warnings are drawn there).
static func _ring_mesh(inner: float, outer: float) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var steps := 32
	for i in steps:
		var a := Vector3(cos(TAU * i / steps), 0, sin(TAU * i / steps))
		var b := Vector3(cos(TAU * (i + 1) / steps), 0, sin(TAU * (i + 1) / steps))
		for p in [a * inner, a * outer, b * outer, a * inner, b * outer, b * inner]:
			st.add_vertex(p)
	return st.commit()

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
	_lies = -1.0
	if _model() != null:
		_model().spot_under(0.0)
		_model().stop_rising()
	velocity = Vector3.ZERO
	global_position = hero.position
	guided_direction = Vector3.ZERO
	rotation.y = 0.0

## Teleport sim hero and view together (fixtures, restore).
func place(point: Vector3) -> void:
	hero.teleport(point)
	velocity = Vector3.ZERO
	global_position = point

## Show the hero at its authoritative sim position, extrapolated by the partial step. With `delta` the small
## correction every new step brings (a turn, a wall, a push) is spread over a few frames instead of a jump.
func sync_view(ahead_seconds: float = 0.0, delta: float = 0.0) -> void:
	if _lies >= 0.0:
		_show_lying(delta)
		return
	velocity = hero.velocity
	var target := hero.position + Vector3(hero.velocity.x, 0, hero.velocity.z) * ahead_seconds
	if delta > 0.0:
		if _seen_hero.is_finite() and hero.position != _seen_hero:
			# Where he would be in this picture had nothing changed. (Against the picture before it, a whole frame of
			# his way was taken back at every step: ten little stops a second.)
			_offset = global_position + _seen_pace * delta - target
			if _offset.length() > 1.2:
				_offset = Vector3.ZERO
		_offset *= exp(-delta * 16.0)
		target += _offset
	else:
		_offset = Vector3.ZERO
	_seen_hero = hero.position
	_seen_pace = Vector3(hero.velocity.x, 0, hero.velocity.z)
	global_position = target
	var before := _heading
	_turn(delta)
	_pose_figure()
	if delta > 0.0:
		_pose_whole(delta, angle_difference(before, _heading) / delta)

## Leans into a run and its turns, steps into a blow and gives way to the kick of a gun or a hit.
var _lean := 0.0
var _roll := 0.0
var _jolt := 0.0
var _blow_time := -1.0
var _blow_windup := 0.1
var _blow_push := 0.0
func _pose_whole(delta: float, turning: float) -> void:
	var view := _model()
	if view == null:
		return
	var pace := Vector2(hero.velocity.x, hero.velocity.z).length()
	var ease_in := 1.0 - exp(-delta * 9.0)
	_lean = lerpf(_lean, clampf(pace * 0.028, 0.0, 0.16) * (-0.6 if _back else 1.0), ease_in)
	_roll = lerpf(_roll, clampf(-turning * pace * 0.008, -0.2, 0.2), ease_in)
	_jolt = maxf(0.0, _jolt - delta * 5.0)
	var ahead := 0.0
	var bend := 0.0
	if _blow_time >= 0.0:
		_blow_time += delta
		var u := _blow_time / _blow_windup
		if u < 1.0:
			ahead = -0.35 * _blow_push * u if _blow_push > 0.0 else 0.0
		else:
			var v := clampf((_blow_time - _blow_windup) / 0.28, 0.0, 1.0)
			ahead = _blow_push * (1.0 - v) * (1.0 - v)
			if _blow_push < 0.0: # a kick swells, or the gun would jump away from its own flash
				ahead *= smoothstep(0.0, 0.3, v)
			bend = ahead * 0.6
			if v >= 1.0:
				_blow_time = -1.0
	if view.rising():
		ahead += view.rise_step(delta)
	view.pose_body(_lean + bend - _jolt * _jolt * 0.16, _roll, ahead - _jolt * _jolt * 0.08, _jolt * _jolt * 0.08)

## The legs go where the hero goes, the upper body looks at whoever is being hit; stepping back runs backward.
func _turn(delta: float) -> void:
	if hero.facing.length_squared() <= 0.0001:
		return
	var look := atan2(-facing.x, -facing.z)
	var legs := look
	_back = false
	if hero.attacking() and Vector2(hero.velocity.x, hero.velocity.z).length() > 0.4:
		legs = atan2(-hero.velocity.x, -hero.velocity.z)
		if absf(angle_difference(legs, look)) > PI * 0.5:
			legs += PI
			_back = true
	var ease_in := 1.0 - exp(-delta * 16.0) if delta > 0.0 else 1.0
	_heading = lerp_angle(_heading, legs, ease_in)
	_aim = lerpf(_aim, clampf(angle_difference(_heading, look), -1.5, 1.5) if hero.attacking() else 0.0, ease_in)
	rotation.y = _heading
	var view := _model()
	if view != null and (absf(_aim) > 0.01 or view._layer != null):
		view.arms().aim = _aim

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0 and _model() != null:
			_model().flash(false)
	if _tool_time > 0.0:
		_tool_time -= delta
		if _tool_time <= 0.0:
			_hold(_weapon)

func _physics_process(_delta: float) -> void:
	manual_intent = Vector2.ZERO if input_locked else (Input.get_vector("move_left", "move_right", "move_up", "move_down") + touch_intent).limit_length(1.0)
	var direction := planar_direction(manual_intent)
	if direction.length_squared() < 0.001 and not input_locked:
		direction = guided_direction.limit_length(1.0)
	else:
		guided_direction = Vector3.ZERO
	# Intent only: the sim moves the hero on its next fixed step.
	hero.direction = direction

func _create_equipment() -> void:
	var model_rig:=_figure is ActorModel
	_large_pack=Node3D.new()
	(self if model_rig else _figure).add_child(_large_pack)
	if model_rig:
		_large_pack.position.y=-0.75
	Art.box(_large_pack,"HaulerFrame",Vector3(0.46,0.53,0.24),Vector3(0,0.85,0.31),Color("#5c6d52"))
	Art.box(_large_pack,"HaulerRoll",Vector3(0.48,0.15,0.22),Vector3(0,1.16,0.31),Color("#c2aa74"))
	set_equipment("standard","machete","","")

## What is worn shows: the bag, the weapon in the hand, armour and shoes (kinds of data/combat.json, "" = none).
func set_equipment(bag: String,weapon: String,armour: String,shoes: String) -> void:
	var key: String="%s/%s/%s/%s" % [bag,weapon,armour,shoes]
	if _equipment_key==key or _large_pack==null:
		return
	_equipment_key=key
	_large_pack.visible=bag=="hauler"
	_weapon=weapon
	if _model()!=null:
		GearLook.hero(_figure,armour,shoes)
		if _tool_time<=0.0:
			_hold(weapon)

func _pose_figure() -> void:
	if _figure is ActorModel:
		var view:=_figure as ActorModel
		view.rotation.y=PI  # the node already turns toward facing; the rig faces +Z
		var pace:=Vector2(hero.velocity.x,hero.velocity.z).length()
		if pace>0.4:
			var loco: Array=view.locomotion(pace,false)
			view.play(loco[0],-loco[1] if _back else loco[1])
		elif view.rising():
			pass
		elif task!="" and not hero.attacking() and _tool_time<=0.0:
			view.play(task)
		else:
			view.play("idle")
	else:
		Art.pose(_figure, position, false)
