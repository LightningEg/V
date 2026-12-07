extends Node3D
const Config = preload("res://scripts/core/balance_config.gd")
const PlayerScript = preload("res://scripts/actors/bootstrap_player.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const Walker = preload("res://scripts/actors/walker.gd")
const Hud = preload("res://scripts/ui/slice_hud.gd")
const Economy = preload("res://scripts/systems/faction_economy.gd")
const Recruit = preload("res://scripts/actors/recruit.gd")
const FactionPanel = preload("res://scripts/ui/faction_panel.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const Sound = preload("res://scripts/ui/slice_sound.gd")
const Mobile = preload("res://scripts/ui/mobile_controls.gd")
const Strategy = preload("res://scripts/systems/strategy.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const StrategyPanel = preload("res://scripts/ui/strategy_panel.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Threats = preload("res://scripts/systems/threats.gd")
const RiskPanel = preload("res://scripts/ui/risk_panel.gd")
const Autonomy = preload("res://scripts/systems/autonomy.gd")
const AutonomyPanel = preload("res://scripts/ui/autonomy_panel.gd")
const Art=preload("res://scripts/view/field_art.gd")
const DisplayProfile=preload("res://scripts/view/display_profile.gd")
var display_profile:=DisplayProfile.new()
var baked_draw_reduction:=0
const Guide=preload("res://scripts/ui/field_guide.gd")
const Feedback=preload("res://scripts/view/field_feedback.gd")
const Navigation=preload("res://scripts/ui/mini_navigation.gd")

var boot_ok := false
var config: Dictionary = {}
var player: PlayerScript
var camera: Camera3D
const CAMERA_FOCUS_BIAS:=Vector3(0,0,-1.3)
var camera_offset := Vector3(0, 14, 14)
var inventory: Inventory
var resource_nodes: Array = []
var walkers: Array = []
var hud: Hud
var hp := 100
var encounter_active := false
var auto_melee := false
var gather_elapsed := 0.0
var attack_cooldown := 0.0
var notice := "Explore; stop near resources."
var interaction := ""
var _swing: MeshInstance3D
var _swing_time := 0.0
var _resource_flash := 0.0
var _hit_ids := {}
var _deposit_center := Vector3.ZERO
var guided_return := false
var guide_destination:="HQ"
var guide: Guide
var field_feedback: Feedback
var mini_navigation: Navigation
var route_markers: Array[MeshInstance3D]=[]
var guide_open:=false
var guide_was_paused:=false
var guide_stuck_elapsed:=0.0
var guide_last_position:=Vector3.ZERO
var return_route: Array[Vector3] = []
var paused_game := false
var _gather_ids: Array = []
var _confirm: ConfirmationDialog
var _gain_label: Label3D
var _gain_time := 0.0
var _hud_elapsed := 0.0
var faction: Economy
var recruits: Array = []
var faction_panel: FactionPanel
var recruit_root: Node3D
var _aim: MeshInstance3D
var sound: Sound
var mobile: Mobile
var management_open := false
var touch_attack := false
var strategy: Strategy
var settlement: Settlement
var strategy_panel: StrategyPanel
var building_root: Node3D
var territory_extra: Node3D
var guard_rings: Array = []
var _ranged_swing: MeshInstance3D
var region_root: Node3D
var build_ghost: MeshInstance3D
var nest_cleared:=false
var practice_active:=false
var practice_reward_earned:=false
var practice_reward_claimed:=false
var _guard_hud_elapsed:=0.0
var autosave_enabled:=false
var save_blocked:=false
var save_elapsed:=0.0
var save_path:=Save.DEFAULT_PATH
var save_status:="Not saved"
var autonomy:=Autonomy.new()
var autonomy_panel: AutonomyPanel
var risk: Threats
var risk_panel: RiskPanel
var risk_root: Node3D
var gate_label: Label3D
var gate_visual: MeshInstance3D
var risk_markers: Array=[]
var risk_units: Array=[]
var risk_save_pending:=false
var tracked_site:=-1
var patrol_visual: Node3D

func _ready() -> void:
	config = Config.load_data()
	if config.is_empty():
		return
	var world: Dictionary = config["world"]
	var player_config: Dictionary = config["player"]
	var camera_config: Dictionary = config["camera"]
	var economy: Dictionary = config["economy"]
	var size := float(world["size"])
	var half := size / 2.0
	inventory = Inventory.new(int(player_config["backpack_capacity"]), int(economy["storage_capacity"]), economy["initial"], int(economy["treasury_capacity"]))
	inventory.cache_capacity = int(economy.get("cache_capacity", 40))
	inventory.reserves = economy["reserve"].duplicate()
	inventory.treasury_capacity = int(economy["treasury_capacity"])
	faction = Economy.new(inventory, config)
	strategy=Strategy.new(inventory,config)
	settlement=Settlement.new(inventory,config)
	risk=Threats.new(config)
	if not risk.initialize_sites(settlement,20261207 if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--no-autosave") else randi()):
		push_error("Unable to place finite opportunities.")
		return
	hp = int(player_config["max_hp"])
	var env_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#25352e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d6e0ce")
	environment.ambient_light_energy = 0.36
	env_node.environment = environment
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.78
	sun.light_color=Color("#f4e9d5")
	sun.directional_shadow_max_distance=46.0
	sun.shadow_enabled = true
	add_child(sun)
	_box(self, "Ground", Vector3(size, 0.2, size), Vector3(0, -0.1, 0), Color("#617861"), true)
	_box(self, "NorthWall", Vector3(size, 1.0, 0.4), Vector3(0, 0.5, -half), Color("#445b4f"), true)
	_box(self, "SouthWall", Vector3(size, 1.0, 0.4), Vector3(0, 0.5, half), Color("#445b4f"), true)
	_box(self, "WestWall", Vector3(0.4, 1.0, size), Vector3(-half, 0.5, 0), Color("#445b4f"), true)
	_box(self, "EastWall", Vector3(0.4, 1.0, size), Vector3(half, 0.5, 0), Color("#445b4f"), true)

	var territory := Node3D.new()
	territory.name = "Territory"
	add_child(territory)
	var cell := float(world["cell_size"])
	var cells := int(world["section_cells"])
	var section := cell * cells
	_box(territory, "OwnedSection", Vector3(section, 0.025, section), Vector3(0, 0.0125, 0), Color("#798b72"))
	for i in range(cells + 1):
		var p := -section / 2.0 + i * cell
		_box(territory, "GridX%d" % i, Vector3(0.035, 0.015, section), Vector3(p, 0.034, 0), Color("#70826c"))
		_box(territory, "GridZ%d" % i, Vector3(section, 0.015, 0.035), Vector3(0, 0.034, p), Color("#70826c"))
	_box(self, "HQ", Vector3(4, 2.4, 3), Vector3(0, 1.2, -2), Color("#354b47"), true)
	_box(self, "HQRoof", Vector3(4.4, 0.25, 3.4), Vector3(0, 2.55, -2), Color("#263833"))
	Art.hq(self)
	Art.terrain(self)
	Art.regions(self)
	_label("HQ", Vector3(0, 2.23, 0.16), Color("#fff4d6"))
	_box(self, "Obstacle", Vector3(3, 1.2, 2), Vector3(5, 0.6, 4), Color("#858873"), true)
	Art.supply_stack(self)

	var resources := Node3D.new()
	resources.name = "Resources"
	add_child(resources)
	for i in range(3):
		var pos := Vector3(-11 + i * 1.35, 0, 2)
		_box(resources, "Wood%d" % i, Vector3(0.7, 1.8, 0.7), pos + Vector3(0, 0.9, 0), Color("#765039"), true)
		Art.tree(resources,pos,i)
		_add_resource(resources, "wood", i, pos)
	_label("WOOD", Vector3(-9.5, 3, 2), Color("#f4ead5"))
	for i in range(3):
		var pos := Vector3(10 + i * 1.35, 0, -1)
		_box(resources, "Scrap%d" % i, Vector3(1, 0.65, 0.8), pos + Vector3(0, 0.325, 0), Color("#9a9d98"), true)
		Art.scrap(resources,pos,i)
		_add_resource(resources, "scrap", i, pos)
	_label("SCRAP", Vector3(11.5, 1.6, -1), Color("#f4ead5"))
	for i in range(3):
		var pos := Vector3(-11 + i * 1.35, 0, -6)
		_box(resources, "Food%d" % i, Vector3(0.8, 0.14, 0.8), pos + Vector3(0, 0.07, 0), Color("#8d754d"))
		Art.food(resources,pos,i)
		_add_resource(resources, "food", i, pos)
	_label("FOOD", Vector3(-9.5, 1.4, -6), Color("#f4ead5"))
	_box(self, "EnemyZone", Vector3(Layout.ARENA_HALF.x*2, 0.03, Layout.ARENA_HALF.y*2), Layout.ARENA_CENTER + Vector3(0,0.015,0), Color("#78564b"))
	Art.nest(self,Layout.ARENA_CENTER,Layout.ARENA_HALF)
	for root_name in ["HQDetails","SupplyStackDetails","NestDetails"]:
		baked_draw_reduction+=Art.batch_decor(get_node(root_name))
	_label("INFECTED / OPTIONAL FIGHT", Vector3(10, 2.2, -13.5), Color("#ffdfbd"))
	var enemy_root := Node3D.new()
	enemy_root.name = "Walkers"
	add_child(enemy_root)
	var homes := [Vector3(8, 0, -12), Vector3(10, 0, -12.6), Vector3(12, 0, -12)]
	for i in range(int(config["combat"]["walker_count"])):
		var walker := Walker.new()
		walker.name = "Walker%d" % i
		walker.configure(config["combat"], homes[i])
		walker.stagger = i * 0.16
		enemy_root.add_child(walker)
		walkers.append(walker)

	player = PlayerScript.new()
	player.name = "Player"
	var spawn: Array = player_config["spawn"]
	player.spawn_position = Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2]))
	player.move_speed = float(player_config["move_speed"])
	_deposit_center = Layout.HQ_PAD
	var pad := _disk(self, "DepositPad", float(world["deposit_radius"]), Vector3(_deposit_center.x, 0.055, _deposit_center.z), Color("#608e70"))
	pad.visible = true
	_label("DEPOSIT", Vector3(_deposit_center.x, 0.58, _deposit_center.z + 2.32), Color("#fff4d6"))
	add_child(player)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 13.2
	camera_offset = Vector3(0, float(camera_config["height"]), float(camera_config["offset_z"]))+CAMERA_FOCUS_BIAS
	add_child(camera)
	camera.current = true
	_update_camera()
	_create_swing()
	_create_paths()
	building_root=Node3D.new()
	building_root.name="Buildings"
	add_child(building_root)
	territory_extra=Node3D.new()
	territory_extra.name="ClaimedTerritory"
	add_child(territory_extra)
	_refresh_perimeter()
	region_root=Node3D.new()
	region_root.name="RegionalResources"
	add_child(region_root)
	_create_world_signs()
	_create_risk_visuals()
	sound = Sound.new()
	sound.name = "FeedbackAudio"
	add_child(sound)
	field_feedback=Feedback.new()
	field_feedback.name="FieldFeedback"
	add_child(field_feedback)
	_gain_label = Label3D.new()
	_gain_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_gain_label.pixel_size = 0.012
	_gain_label.font_size = 44
	_gain_label.modulate = Color("#ffdc8b")
	_gain_label.visible = false
	add_child(_gain_label)
	hud = Hud.new()
	hud.name = "HUD"
	add_child(hud)
	mini_navigation=Navigation.new()
	mini_navigation.name="MiniNavigation"
	hud.add_child(mini_navigation)
	for i in range(6):
		var marker:=_disk(self,"RouteMarker%d" % i,0.15,Vector3.ZERO,Color("#e9d099"))
		marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.hide()
		route_markers.append(marker)
	hud.cache_command.connect(_cache_command)
	hud.pause_command.connect(toggle_pause)
	hud.restart_command.connect(_ask_restart)
	hud.close_management.connect(func(): set_management(false))
	hud.sound_command.connect(func():
		sound.enabled = not sound.enabled
		hud.set_sound_state(sound.enabled)
		_save_if_enabled())
	recruit_root = Node3D.new()
	recruit_root.name = "Recruits"
	add_child(recruit_root)
	for i in range(faction.recruited):
		_spawn_recruit(i)
	faction_panel = FactionPanel.new()
	faction_panel.name = "FactionPanel"
	add_child(faction_panel)
	faction_panel.command.connect(faction_command)
	strategy_panel=StrategyPanel.new()
	strategy_panel.name="StrategyPanel"
	add_child(strategy_panel)
	strategy_panel.command.connect(strategy_command)
	risk_panel=RiskPanel.new()
	risk_panel.name="RiskPanel"
	add_child(risk_panel)
	risk_panel.command.connect(risk_command)
	autonomy_panel=AutonomyPanel.new()
	autonomy_panel.name="AutonomyPanel"
	add_child(autonomy_panel)
	autonomy_panel.command.connect(autonomy_command)
	hud.speed_command.connect(cycle_observation_speed)
	hud.guide_command.connect(open_guide)
	hud.display_command.connect(_cycle_display)
	guide=Guide.new()
	guide.name="FieldGuide"
	add_child(guide)
	guide.command.connect(_guide_command)
	build_ghost=_box(self,"BuildGhost",Vector3.ONE,Vector3.ZERO,Color(0.4,0.9,0.55,0.32)).get_child(0) as MeshInstance3D
	var ghost_mat: StandardMaterial3D=build_ghost.material_override
	ghost_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	build_ghost.hide()
	mobile = Mobile.new()
	mobile.name = "MobileControls"
	add_child(mobile)
	mobile.moved.connect(func(value: Vector2): player.touch_intent = value)
	mobile.attack_changed.connect(func(held: bool): touch_attack=held)
	mobile.command.connect(_mobile_command)
	_aim = _disk(self,"AimMarker",0.12,Vector3.ZERO,Color("#f5dc9b"))
	boot_ok = true
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"):
		display_profile.load_setting()
	else:
		display_profile.mode="detail"
	display_profile.apply(self)
	hud.set_display_mode(display_profile.mode)
	_update_region_labels()
	autosave_enabled=DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave")
	if autosave_enabled:
		var staged:=Save.read_best(save_path,config)
		if not staged.is_empty():
			_restore_session(staged)
		elif Save.has_checkpoint_files(save_path):
			save_blocked=true
			save_status="Save invalid · reset to start fresh"
			notice="Existing save could not be loaded. Reset explicitly to replace it."
		else:
			_save_if_enabled()
			open_guide(true)
	_update_hud()

func _unhandled_key_input(event: InputEvent) -> void:
	if not boot_ok or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
	if code == KEY_ESCAPE:
		if guide_open:
			close_guide()
		else:
			toggle_pause()
		return
	if code==KEY_M:
		open_guide()
		return
	if paused_game:
		return
	match code:
		KEY_E:
			begin_encounter()
		KEY_F:
			if encounter_active or risk.is_active():
				auto_melee = not auto_melee
				touch_attack=false
				notice = "Auto-melee enabled." if auto_melee else "Manual melee."
		KEY_R:
			if encounter_active or risk.is_active():
				start_guided_return()
			elif not in_safe_zone():
				_guide_home()

func _physics_process(delta: float) -> void:
	if not boot_ok or paused_game:
		return
	if autonomy.speed>1 and (not _safe_observation() or _has_move_intent() or management_open):
		_stop_observation("Observation canceled.",false)
	_tick_return()
	if guided_return:
		if player.position.distance_to(guide_last_position)>0.04:
			guide_last_position=player.position
			guide_stuck_elapsed=0.0
		else:
			guide_stuck_elapsed+=delta
			if guide_stuck_elapsed>2.0:
				_cancel_walk("Path interrupted. Move manually or choose another route.")
	for walker in walkers:
		if not encounter_active:
			walker.return_step(delta)
	_gain_time = maxf(0.0, _gain_time - delta)
	_gain_label.visible = _gain_time > 0.0
	if _gain_label.visible:
		_gain_label.position.y += delta * 0.8
	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	_resource_flash = maxf(0.0, _resource_flash - delta)
	_swing_time = maxf(0.0, _swing_time - delta)
	_swing.visible = _swing_time > 0.0 and not _ranged_swing.visible
	if _swing_time<=0.0:
		_ranged_swing.visible=false
	_aim.visible=encounter_active or risk.is_active()
	_aim.global_position = Vector3(player.global_position.x,0.08,player.global_position.z) + player.facing * 1.15
	if management_open and not in_safe_zone():
		set_management(false)
	if encounter_active and not in_arena(player.global_position):
		end_encounter("Disengaged. Walk back to HQ to recover.")
	if in_safe_zone() or settlement.at_depot(player.global_position):
		deposit_and_recover()
	_tick_autonomy(delta)
	if paused_game:
		return
	if risk.is_active():
		_tick_risk(delta)
		return
	_update_risk_visuals()
	if encounter_active:
		_separate_walkers(delta)
		gather_elapsed = 0.0
		_highlight([])
		interaction = "Face walkers; dodge the orange strike area."
		if Input.is_action_pressed("attack") or touch_attack:
			attack_once()
		elif auto_melee:
			auto_attack_once()
		if encounter_active:
			for walker in walkers:
				if walker.step(delta, player.global_position, walkers):
					take_damage(int(config["combat"]["walker_damage"]))
				if not encounter_active:
					break
	else:
		_update_gather(delta)

func _process(delta: float) -> void:
	if boot_ok:
		_update_camera(delta)
		if not paused_game:
			field_feedback.tick(delta)
		if autosave_enabled and not encounter_active and not paused_game:
			save_elapsed+=delta
			if save_elapsed>=10.0:
				_save_if_enabled()
		_hud_elapsed += delta
		if _hud_elapsed >= 0.1:
			_hud_elapsed = 0.0
			_update_hud()
			_update_guard_rings()
			_update_region_labels()

func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_WM_CLOSE_REQUEST) and boot_ok:
		mobile.cancel()
		if guide_open:
			guide_was_paused=true
		if encounter_active:
			end_encounter("Focus lost — combat disengaged.")
		if not paused_game:
			toggle_pause()
		_save_if_enabled()

func in_arena(pos: Vector3) -> bool:
	return Layout.inside_arena(pos)

func in_safe_zone() -> bool:
	return Rules.planar_delta(_deposit_center, player.global_position).length() <= float(config["world"]["deposit_radius"])

func alive_count() -> int:
	var count := 0
	for walker in walkers:
		if walker.is_alive():
			count += 1
	return count

func begin_encounter() -> bool:
	if encounter_active or risk.is_active() or guided_return or paused_game:
		return false
	for walker in walkers:
		if walker.returning():
			notice = "Walkers returning to their positions; re-engage once ready."
			return false
	if not in_arena(player.global_position) or in_safe_zone() or hp <= int(config["player"]["retreat_hp"]):
		notice = "Enter the orange arena with enough health to engage."
		return false
	if alive_count() == 0:
		notice = "Arena cleared. Practice is available by explicit choice."
		return false
	encounter_active = true
	auto_melee = false
	gather_elapsed = 0.0
	for walker in walkers:
		walker.set_engaged(true)
	notice = "Fight accepted. Leave the arena or tap Retreat."
	return true

func end_encounter(reason: String) -> void:
	encounter_active = false
	auto_melee = false
	touch_attack=false
	for walker in walkers:
		walker.set_engaged(false)
	notice = reason
	_save_if_enabled()

func retreat_to_hq(reason: String) -> void:
	end_encounter(reason)
	guided_return = false
	return_route.clear()
	player.reset_position()
	_update_camera()
	deposit_and_recover()
	notice = reason + " Safe at HQ; cargo preserved or deposited."

func take_damage(amount: int) -> bool:
	if not encounter_active or not in_arena(player.global_position) or in_safe_zone() or amount <= 0:
		return false
	var threshold := int(config["player"]["retreat_hp"])
	amount=strategy.damage_taken(amount)
	var previous:=hp
	hp = maxi(threshold, hp - amount)
	sound.feedback("hurt")
	var lost:=previous-hp
	if lost>0:
		field_feedback.show_value("-%d HP" % lost,player.global_position,Color("#ff9f85"))
	notice = "Hit! -%d HP" % lost
	if hp <= threshold:
		retreat_to_hq("Stop-loss retreat triggered.")
	return true

func attack_once() -> int:
	if not encounter_active or not in_arena(player.global_position) or attack_cooldown > 0.0:
		return 0
	var profile:=strategy.profile()
	var fired:=strategy.consume_attack()
	attack_cooldown=float(profile["cooldown"])
	player.swing_tool()
	var effect:=_ranged_swing if fired else _swing
	_swing.visible=not fired
	_ranged_swing.visible=fired
	effect.global_position=Vector3(player.global_position.x,0.09,player.global_position.z)
	effect.rotation.y=atan2(-player.facing.x,-player.facing.z)
	_swing_time=0.18
	var hits := 0
	for walker in walkers:
		if walker.is_alive() and Rules.in_arc(player.global_position, player.facing, walker.global_position, float(profile["reach"]), float(profile["arc"])):
			var previous: int=walker.hp
			if walker.damage(int(profile["damage"])):
				hits += 1
				field_feedback.show_value("-%d" % (previous-walker.hp),walker.global_position,Color("#f2ce8a"))
	if hits > 0:
		sound.feedback("hit")
	notice = "%s hit %d target(s)." % [str(profile["kind"]).capitalize(),hits] if hits > 0 else "Attack missed — face the target."
	if alive_count() == 0:
		nest_cleared=true
		sound.feedback("complete")
		if practice_active and settlement.owned.has(Vector2i(2,0)) and not practice_reward_claimed:
			practice_reward_earned=true
		practice_active=false
		end_encounter("Arena cleared. Practice is optional; no automatic respawn.")
	return hits

func selected_resources() -> Array:
	var gather: Dictionary = config["gather"]
	return Rules.nearby(player.global_position, resource_nodes, float(gather["radius"]), int(gather["max_targets"]))

func gather_once() -> int:
	if encounter_active or risk.is_active() or in_safe_zone() or settlement.at_depot(player.global_position) or in_arena(player.global_position) or guided_return or paused_game:
		return 0
	var gather: Dictionary = config["gather"]
	var targets := selected_resources()
	var previous:=inventory.cargo_snapshot()
	var gained := inventory.gather(targets, int(gather["units_per_target"]), int(gather["max_targets"]))
	if gained > 0:
		_resource_flash = 0.16
		_hit_ids.clear()
		var remaining := gained
		for target in targets:
			if remaining <= 0:
				break
			_hit_ids[target["id"]] = true
			remaining -= int(gather["units_per_target"])
		player.swing_tool()
		sound.feedback("gather")
		var changes: PackedStringArray=[]
		var current:=inventory.cargo_snapshot()
		for kind in Inventory.KINDS:
			var added:=int(current[kind])-int(previous[kind])
			if added>0:
				changes.append("+%d %s" % [added,kind.to_upper()])
		_gain_label.text = " · ".join(changes)
		_gain_label.global_position = player.global_position + Vector3(0, 1.25, 0)
		_gain_label.outline_size=9
		_gain_time = 0.7
		_gain_label.visible = true
		notice = "Gathered "+", ".join(changes)
	return gained

func deposit_and_recover() -> int:
	if (not in_safe_zone() and not settlement.at_depot(player.global_position)) or encounter_active:
		return 0
	var previous:=hp
	var amount := inventory.deposit()
	if in_safe_zone():
		hp = int(config["player"]["max_hp"])
	if hp>previous:
		field_feedback.show_value("+%d HP" % (hp-previous),player.global_position,Color("#b6e0a2"))
	if amount > 0:
		field_feedback.show_value("+%d STORED" % amount,player.global_position,Color("#b6e0a2"))
		sound.feedback("deposit")
		notice = "Deposited %d unit(s) into faction storage." % amount
		_save_if_enabled()
	elif inventory.cargo_total() > 0 and inventory.stock_total() == inventory.storage_capacity:
		notice = "HQ full — remaining cargo retained."
	return amount

func _update_gather(delta: float) -> void:
	var targets := selected_resources()
	var ids: Array = []
	for target in targets:
		ids.append(target["id"])
	if ids != _gather_ids:
		gather_elapsed = 0.0
		_gather_ids = ids
	_highlight(targets if inventory.cargo_total() < inventory.cargo_capacity and not guided_return else [])
	if guided_return:
		interaction = "Walking to "+guide_destination+" · move to take over"
		gather_elapsed = 0.0
		return
	if in_safe_zone():
		interaction = "SAFE HQ · automatic deposit and recovery"
		gather_elapsed = 0.0
		return
	if settlement.at_depot(player.global_position):
		interaction="Depot · automatic deposit"
		gather_elapsed=0.0
		return
	if in_arena(player.global_position):
		interaction = "Engage to fight · leaving is safe" if alive_count() > 0 else "Arena clear · optional practice"
		gather_elapsed = 0.0
		return
	if inventory.cargo_total() >= inventory.cargo_capacity:
		interaction = "BACKPACK FULL · return to the green HQ pad"
		gather_elapsed = 0.0
		return
	if targets.is_empty():
		interaction = "Explore wood, scrap and food clusters."
		gather_elapsed = 0.0
		return
	var horizontal := Vector2(player.velocity.x, player.velocity.z).length()
	if player.manual_intent.length_squared() > 0.001 or horizontal > float(config["gather"]["stationary_speed"]):
		interaction = "%d nodes in reach · stop to gather" % targets.size()
		gather_elapsed = 0.0
		return
	var interval := strategy.gather_interval()
	gather_elapsed += delta
	interaction = "AUTO-GATHER %d nodes · %d%%" % [targets.size(), mini(100, int(gather_elapsed / interval * 100.0))]
	if gather_elapsed >= interval:
		gather_elapsed -= interval
		gather_once()

func _update_hud() -> void:
	player.set_equipment(strategy.bag,strategy.effective_weapon(),strategy.armored)
	var combat_text := "Combat: safe / not engaged"
	if guided_return:
		combat_text = "Walking safely to "+guide_destination
	elif encounter_active:
		combat_text = "Combat: %d alive · %s" % [alive_count(), "AUTO" if auto_melee else "MANUAL"]
	elif alive_count() == 0:
		combat_text = "Combat: cleared"
	hud.update_view(hp, int(config["player"]["max_hp"]), inventory.cargo_total(), inventory.cargo_capacity, inventory.stock_snapshot(), inventory.cargo_snapshot(), inventory.stock_total(), inventory.storage_capacity, inventory.deposited_snapshot(), config["objectives"]["first_deposit"], combat_text, interaction, notice)
	hud.update_cache(inventory.cache_snapshot(), inventory.cache_total(), inventory.cache_capacity, in_safe_zone() and not encounter_active and not paused_game)
	var offset := Rules.planar_delta(player.global_position,_deposit_center)
	hud.update_faction_status(faction.first_assigned, faction.living_count(), inventory.gold(), offset, in_safe_zone())
	faction_panel.refresh(faction,recruits,management_open and hud.management_tab=="faction" and in_safe_zone() and not paused_game,settlement,practice_reward_earned and not practice_reward_claimed)
	hud.update_gear("%s · %s · Ammo %d + %d · Land %d/9" % [strategy.bag,strategy.effective_weapon(),strategy.magazine,strategy.reserve,settlement.owned.size()])
	strategy_panel.refresh(strategy,settlement,hud.management_tab,management_open and in_safe_zone() and not paused_game,faction.first_assigned,_actor_points())
	hud.update_next_goal(settlement.opening_complete(faction.first_assigned),settlement.has_building("depot") or settlement.has_building("guard_post"),settlement.owned.size(),faction.first_assigned)
	if tracked_site>=0 and risk.site_state[tracked_site]!="open":
		tracked_site=-1
	if settlement.owned.size()>1 and risk.recovery_lock:
		hud.objective_line.text="Next · HQ → Risk → recover or repair"
	elif settlement.owned.size()>1:
		if not autonomy.enabled:
			hud.objective_line.text="Next · Set Auto policies or explore"
		else:
			hud.objective_line.text="Outpost running · expand or explore"
	if tracked_site>=0 and not risk.is_active() and not encounter_active:
		var target:=risk.sites[tracked_site]
		var delta:=Rules.planar_delta(player.global_position,target)
		var direction: String=("N" if delta.z< -1.0 else ("S" if delta.z>1.0 else ""))+("W" if delta.x< -1.0 else ("E" if delta.x>1.0 else ""))
		hud.objective_line.text="%s · %s %.0fm" % [Threats.SITE_NAMES[tracked_site],direction,delta.length()]
	hud.update_save_status(save_status)
	var risk_status: String="RECOVER" if risk.recovery_lock else (str(risk.active["kind"]).to_upper() if risk.is_active() else "SAFE")
	hud.update_risk_status("Gate %d/100 · Healthy %d/%d · %s" % [risk.gate_hp,faction.healthy_count(),faction.living_count(),risk_status])
	risk_panel.refresh(self,management_open and hud.management_tab=="risk" and in_safe_zone() and not paused_game and not risk.is_active())
	autonomy_panel.refresh(self,management_open and hud.management_tab=="auto" and _safe_observation())
	if risk.is_active():
		hud.objective_line.text="RAID · defend gate or retreat" if risk.active["kind"]=="raid" else "PATROL · fight or retreat"
	elif encounter_active:
		hud.objective_line.text="NEST · %d infected remaining" % alive_count()
	elif guided_return:
		hud.objective_line.text="Walking to "+guide_destination+" · move to cancel"
	hud.update_observation(autonomy.speed,autonomy.goal,autonomy.run_elapsed,_safe_observation())
	hud.guide_button.disabled=encounter_active or risk.is_active()
	hud.gear_line.visible=management_open or strategy.weapon=="ranged" or encounter_active or risk.is_active()
	if guide_open:
		guide.refresh(self)
	hud.update_activity(gather_elapsed/strategy.gather_interval(),interaction.begins_with("AUTO-GATHER") and not paused_game and not management_open,encounter_active or risk.is_active(),attack_cooldown)
	mini_navigation.refresh(self,not in_safe_zone() and not paused_game and not management_open and not guide_open and not risk.is_active() and not encounter_active and get_viewport().get_visible_rect().size.y-hud.top_panel.size.y>520.0)
	_refresh_route_markers()
	# Real layout height drives all management panels; no dead gap on tall displays.
	hud.position_tabs()
	var panel_top: float=hud.tabs.offset_top+hud.tabs.size.y+8.0
	for p in [hud.cache_panel,faction_panel.panel,strategy_panel.gear_panel,strategy_panel.build_panel,risk_panel.panel,autonomy_panel.panel]:
		p.offset_top=panel_top
	_update_build_ghost()
	var site:=risk.site_index(player.global_position) if not risk.is_active() and not encounter_active else -1
	mobile.refresh(in_safe_zone(),in_arena(player.global_position) and alive_count()>0,encounter_active or risk.is_active(),auto_melee,paused_game or management_open,in_arena(player.global_position) and alive_count()==0,Threats.SITE_NAMES[site] if site>=0 else "",guided_return)

func _add_resource(parent: Node3D, kind: String, index: int, pos: Vector3) -> void:
	var id := "%s_%d" % [kind, index]
	var marker := _disk(parent, "Marker_" + id, 0.75, pos + Vector3(0, 0.06, 0), Color("#dfc26e"))
	marker.visible = false
	resource_nodes.append({"id": id, "kind": kind, "position": pos, "marker": marker})

func _highlight(targets: Array) -> void:
	var selected := {}
	for target in targets:
		selected[target["id"]] = true
	for resource in resource_nodes:
		var marker: MeshInstance3D = resource["marker"]
		var on:=selected.has(resource["id"])
		if marker.visible!=on:
			marker.visible=on
		if not on:
			continue
		var mat := marker.material_override as StandardMaterial3D
		var tint:=Color("#fff5d2") if _resource_flash > 0.0 and _hit_ids.has(resource["id"]) else Color("#dfc26e")
		if mat.albedo_color!=tint:
			mat.albedo_color=tint

func _create_swing() -> void:
	_swing=_arc_mesh("MeleeArc",float(config["combat"]["melee_range"]),float(config["combat"]["melee_arc_degrees"]),Color(1.0,0.84,0.43,0.48))
	_ranged_swing=_arc_mesh("RangedArc",float(config["strategy"]["ranged_range"]),float(config["strategy"]["ranged_arc"]),Color(0.92,0.57,0.22,0.33))

func _arc_mesh(id: String,reach: float,degrees: float,color: Color) -> MeshInstance3D:
	var result:=MeshInstance3D.new()
	result.name=id
	var mesh:=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var half:=deg_to_rad(degrees*0.5)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for i in range(20):
		var a:=lerpf(-half,half,float(i)/20.0)
		var b:=lerpf(-half,half,float(i+1)/20.0)
		mesh.surface_add_vertex(Vector3.ZERO)
		mesh.surface_add_vertex(Vector3(sin(a)*reach,0,-cos(a)*reach))
		mesh.surface_add_vertex(Vector3(sin(b)*reach,0,-cos(b)*reach))
	mesh.surface_end()
	result.mesh=mesh
	result.visible=false
	add_child(result)
	return result

func _update_camera(delta: float = -1.0) -> void:
	var target := player.global_position + camera_offset
	camera.global_position = target if delta < 0.0 else camera.global_position.lerp(target, 1.0 - exp(-12.0 * delta))
	# Keep the viewing angle fixed, including during smoothing.
	camera.look_at(camera.global_position - camera_offset + CAMERA_FOCUS_BIAS, Vector3.UP)

func auto_attack_once() -> int:
	if not encounter_active or attack_cooldown > 0.0:
		return 0
	var profile:=strategy.profile()
	var reach:=float(profile["reach"])
	var best: Node3D = null
	var best_distance := INF
	for walker in walkers:
		if not walker.is_alive():
			continue
		var distance := Rules.planar_delta(player.global_position, walker.global_position).length()
		if distance > 0.001 and distance <= reach and distance < best_distance:
			best = walker
			best_distance = distance
	if best == null:
		return 0
	if player.manual_intent.length_squared() <= 0.001:
		player.face(Rules.planar_delta(player.global_position, best.global_position))
	elif not Rules.in_arc(player.global_position, player.facing, best.global_position, reach, float(profile["arc"])):
		return 0
	return attack_once()

func start_guided_return() -> bool:
	if risk.is_active():
		if paused_game:
			return false
		_finish_risk(true)
		return _guide_home()
	if not encounter_active:
		return false
	end_encounter("Voluntary retreat — safe walk to HQ.")
	return _guide_home()

func _guide_home() -> bool:
	var route:=settlement.worker_path(player.global_position,_deposit_center)
	if route.is_empty() and absf(player.position.x-Layout.ARENA_CENTER.x)<=Layout.ARENA_HALF.x+1.1 and absf(player.position.z-Layout.ARENA_CENTER.z)<=Layout.ARENA_HALF.y+1.1:
		route=settlement.path(player.global_position,_deposit_center)
	if route.is_empty():
		_cancel_walk("No clear return route. Move to an open path.")
		return false
	_begin_walk(route,"HQ")
	return true

func _tick_return() -> void:
	if not guided_return:
		return
	if player.manual_intent.length_squared() > 0.001 or player.touch_intent.length_squared()>0.001 or Input.get_vector("move_left", "move_right", "move_up", "move_down").length_squared() > 0.001:
		_cancel_walk("Manual control resumed; combat remains disengaged.")
		return
	while not return_route.is_empty():
		var offset := Rules.planar_delta(player.global_position, return_route[0])
		if offset.length() > 0.18:
			player.guided_direction = offset.normalized()
			return
		return_route.pop_front()
	_cancel_walk("Arrived at "+guide_destination+".")

func toggle_pause() -> void:
	if guide_open:
		return
	paused_game = not paused_game
	if paused_game:
		_stop_observation("Paused.",false)
		set_management(false)
		mobile.cancel()
	player.set_physics_process(not paused_game)
	notice = "Paused. Tap Resume." if paused_game else "Resumed."
	hud.set_paused_state(paused_game)
	if paused_game and encounter_active:
		end_encounter("Paused — combat disengaged safely.")
	if paused_game:
		_save_if_enabled()

func _ask_restart() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Restart sandbox?"
	dialog.dialog_text = "Erase this saved session and start a new game? This cannot be undone."
	add_child(dialog)
	dialog.confirmed.connect(func():
		if Save.clear(save_path):
			get_tree().reload_current_scene()
		else:
			notice="Could not erase saved session."
			dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.dialog_autowrap=true
	dialog.popup_centered_clamped(Vector2i(410,220),0.85)

func _cache_command(action: String, kind: String, source: String) -> void:
	if not in_safe_zone() or encounter_active or risk.is_active() or paused_game:
		notice = "Manage inventory at the safe HQ pad."
		return
	var amount := 0
	match action:
		"cache": amount = inventory.cache_stock(kind, 10)
		"recover": amount = inventory.recover_cache(kind, 10)
		"discard":
			var dialog := ConfirmationDialog.new()
			dialog.title = "Discard surplus?"
			dialog.dialog_text = "Permanently discard up to 10 " + kind + " from " + source + "? Protected reserve stays."
			add_child(dialog)
			dialog.confirmed.connect(func():
				if in_safe_zone() and not encounter_active and not risk.is_active() and not paused_game:
					var removed := inventory.discard_surplus(kind, source, 10)
					notice = "Discarded %d %s." % [removed, kind]
					_save_if_enabled()
				dialog.queue_free())
			dialog.canceled.connect(dialog.queue_free)
			dialog.dialog_autowrap=true
			dialog.popup_centered_clamped(Vector2i(410,220),0.85)
			return
	notice = "%s: moved %d %s." % [action.capitalize(), amount, kind]
	if amount>0:
		_save_if_enabled()


func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, color: Color, solid: bool = false) -> Node3D:
	var node: Node3D
	if solid:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body.add_child(collider)
		node = body
	else:
		node = Node3D.new()
	node.name = node_name
	node.position = pos
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	visual.material_override = mat
	node.add_child(visual)
	parent.add_child(node)
	return node

func _disk(parent: Node3D, node_name: String, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = node_name
	visual.position = pos
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	visual.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	visual.material_override = mat
	parent.add_child(visual)
	return visual

func _label(caption: String, pos: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = caption
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 42
	label.outline_size=8
	label.pixel_size = 0.011
	label.modulate = color
	add_child(label)

func _spawn_recruit(id: int) -> void:
	var recruit := Recruit.new()
	recruit.name = "Recruit%d" % id
	recruit.configure(id,config["workers"])
	recruit.settlement=settlement
	recruit.interval=strategy.work_interval()
	recruit_root.add_child(recruit)
	recruits.append(recruit)

func faction_command(action: String, id: int, value: String, quantity: int) -> bool:
	if not in_safe_zone() or encounter_active or risk.is_active() or paused_game:
		faction.last_result = "Manage faction at safe HQ."
		return false
	var success := false
	match action:
		"assign":
			if value=="guard":
				success=faction.assign_guard(id,"HQ watch",settlement.post_keys())
				if success:
					recruits[id].set_guard_post("HQ watch")
			else:
				success = faction.assign(id,value)
				if success:
					recruits[id].guard_post=""
					recruits[id].request_role(value)
		"guard":
			success=faction.assign_guard(id,value,settlement.post_keys())
			if success:
				recruits[id].set_guard_post(value)
		"target":
			success=faction.set_target(value,quantity)
		"practice_reward":
			if practice_reward_earned and not practice_reward_claimed and inventory.transact({},{"gold":8}):
				practice_reward_claimed=true
				faction.last_result="Training contract: +8 gold (one time)."
				success=true
			else:
				faction.last_result="No unclaimed reward or treasury full."
		"buy","sell":
			success = faction.trade(value,action,quantity)
		"recruit","recruit_recovery":
			var new_id := faction.recruit(action=="recruit_recovery")
			if new_id >= 0:
				_admit_recruit(new_id)
				success = true
		"contract":
			success = faction.complete_contract()
	notice = faction.last_result
	if success:
		_save_if_enabled()
	return success

func _separate_walkers(delta: float) -> void:
	# Soft contact correction in every combat state, including windup.
	# Never creates an impassable wall of enemies.
	for i in range(walkers.size()):
		var a: Node3D = walkers[i]
		if not a.is_alive():
			continue
		for j in range(i+1,walkers.size()):
			var b: Node3D = walkers[j]
			if not b.is_alive():
				continue
			var offset := Rules.planar_delta(a.position,b.position)
			var distance := offset.length()
			if distance >= 0.74:
				continue
			var direction := offset.normalized() if distance > 0.0001 else Vector3.RIGHT
			var move := direction * minf((0.74-distance)*0.5,delta*2.0)
			a.position = Layout.clamp_arena(a.position-move)
			b.position = Layout.clamp_arena(b.position+move)

func _create_paths() -> void:
	var paths := Node3D.new()
	paths.name = "Paths"
	add_child(paths)
	var routes := [[Vector3(0,0,4),Vector3(-6,0,3.2),Vector3(-9.65,0,3.2)], [Vector3(0,0,4),Vector3(2.7,0,1.4),Vector3(7,0,1.4),Vector3(11.35,0,0.5)], [Vector3(-6,0,3.2),Vector3(-6,0,-4.7),Vector3(-9.65,0,-4.7)], [Vector3(7,0,1.4),Vector3(7,0,-7)]]
	var index := 0
	for route in routes:
		for i in range(route.size()-1):
			var a: Vector3 = route[i]
			var b: Vector3 = route[i+1]
			var offset := b-a
			var strip := _box(paths,"Trail%d" % index,Vector3(0.76,0.009,offset.length()),(a+b)*0.5+Vector3(0,0.045,0),Color("#9f977a"))
			strip.rotation.y = atan2(offset.x,offset.z)
			index += 1
	# Non-solid decorative crates/low crops mark the resource types without blocking routes.
	for i in range(3):
		_box(paths,"FarmRow%d" % i,Vector3(2.8,0.04,0.4),Vector3(-9.65,0.024,-7.2-i*0.55),Color("#a38b54"))
		_box(paths,"ScrapCrate%d" % i,Vector3(0.55,0.4,0.55),Vector3(10+i*1.1,0.2,-2.2),Color("#636b65"))

func set_management(value: bool) -> void:
	if guide_open and value:
		return
	if value and autonomy.speed>1:
		_stop_observation("Management opened.",false)
	management_open = value and not guided_return and in_safe_zone() and not encounter_active and not risk.is_active() and not paused_game
	hud.set_management(management_open)
	player.input_locked = management_open
	mobile.cancel()
	_update_hud()

func _mobile_command(action: String) -> void:
	if paused_game:
		return
	match action:
		"site":
			var index:=risk.site_index(player.global_position)
			if index>=0:
				if index==3:
					_confirm_risk("patrol",index)
				else:
					visit_site(index)
		"practice":
			start_practice()
		"engage":
			if begin_encounter():
				auto_melee = true
				notice = "Fight accepted · auto melee enabled."
		"auto":
			if encounter_active or risk.is_active():
				auto_melee = not auto_melee
				touch_attack = false
				notice="Auto attack enabled." if auto_melee else "Manual attack enabled."
		"retreat":
			if guided_return:
				_cancel_walk("Walk canceled.")
			elif encounter_active or risk.is_active():
				start_guided_return()
			elif not in_safe_zone():
				_guide_home()
		"manage":
			set_management(true)
	_update_hud()

func _actor_points() -> Array:
	var points: Array=[player.global_position]
	for recruit in recruits:
		if recruit.health_status!="dead":
			points.append(recruit.global_position)
	return points

func strategy_command(action: String,id: String,cell: Vector2i=Vector2i.ZERO,rotated: bool=false) -> bool:
	if not in_safe_zone() or encounter_active or risk.is_active() or paused_game:
		notice="Manage gear and construction at HQ."
		return false
	var success:=false
	match action:
		"upgrade":
			success=strategy.buy(id,settlement.has_building("workshop"),settlement.has_building("guard_post"))
		"equip":
			if id in ["standard","hauler"]:
				success=strategy.equip_bag(id)
			elif id in ["melee","ranged"]:
				success=strategy.equip_weapon(id)
			elif id in ["armor","no_armor"]:
				success=strategy.equip_armor(id=="armor")
		"craft":
			success=strategy.craft_ammo(settlement.has_building("workshop"))
		"store_ammo":
			success=strategy.store_ammo()
		"retrieve_ammo":
			success=strategy.retrieve_ammo()
		"demolish":
			success=settlement.demolish(cell)
			if success:
				_rebuild_buildings()
				_reconcile_guard_posts()
				for kind in faction.targets:
					faction.targets[kind]=mini(int(faction.targets[kind]),inventory.storage_capacity)
				autonomy.clamp_limits(inventory)
		"place":
			if not settlement.opening_complete(faction.first_assigned):
				settlement.last_result="Deposit wood and scrap, then assign a recruit first."
			else:
				success=settlement.place(id,cell,rotated,_actor_points())
				if success:
					_spawn_building(settlement.buildings.back())
		"claim","claim_recovery":
			var payment: Dictionary={}
			if action=="claim_recovery":
				payment=faction.recovery_cost(settlement.cost("claim"))
				if payment.is_empty():
					settlement.last_result="Recovery not needed."
					return false
			success=settlement.claim(cell,faction.first_assigned,payment)
			if success:
				_spawn_section(cell)
				_spawn_region_resources(cell)
				faction.on_claim(settlement.owned.size())
	notice=settlement.last_result if action in ["place","claim","claim_recovery","demolish"] else strategy.last_result
	if success:
		player.move_speed=strategy.movement_speed()
		for recruit in recruits:
			recruit.interval=strategy.work_interval()
		_update_guard_rings()
		sound.feedback("complete")
		_refresh_perimeter()
		_save_if_enabled()
	_update_hud()
	return success

func _spawn_building(item: Dictionary) -> void:
	var rect: Rect2=item["rect"]
	var center:=rect.get_center()
	var kind: String=item["kind"]
	var height:=1.5 if kind=="depot" else (2.2 if kind=="workshop" else 2.8)
	var color:=Color("#798d75") if kind=="depot" else (Color("#526b68") if kind=="workshop" else Color("#b79b64"))
	var name_id: String="%s_%d_%d" % [kind,item["anchor"].x,item["anchor"].y]
	var group:=Node3D.new()
	group.name=name_id
	building_root.add_child(group)
	_box(group,name_id,Vector3(rect.size.x,height,rect.size.y),Vector3(center.x,height/2,center.y),color,true)
	_box(group,name_id+"Roof",Vector3(rect.size.x+0.1,0.17,rect.size.y+0.1),Vector3(center.x,height+0.085,center.y),Color("#35493d"))
	Art.building(group,kind,rect,height)
	var entry: Vector3=item["access"]
	_disk(group,name_id+"Entry",0.8,entry+Vector3(0,0.065,0),Color("#78a17d"))
	var label:=Label3D.new()
	label.text=kind.replace("_"," ").to_upper()
	label.position=Vector3(center.x,height+0.4,center.y)
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size=36
	label.pixel_size=0.01
	label.modulate=Color("#f5e4b5")
	group.add_child(label)
	if kind=="guard_post":
		var ring:=_disk(group,name_id+"Coverage",1,entry+Vector3(0,0.04,0),Color(0.86,0.71,0.34,0.12))
		var mat: StandardMaterial3D=ring.material_override
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.set_meta("post",settlement.post_key(item["anchor"]))
		guard_rings.append(ring)
		_update_guard_rings()

func _rebuild_buildings() -> void:
	guard_rings.clear()
	for child in building_root.get_children():
		building_root.remove_child(child)
		child.queue_free()
	for item in settlement.buildings:
		_spawn_building(item)

func _spawn_section(section: Vector2i) -> void:
	var center:=Vector3((section.x-1)*16,0,(section.y-1)*16)
	_box(territory_extra,"Section_%d_%d" % [section.x,section.y],Vector3(16,0.025,16),center+Vector3(0,0.0125,0),Color("#96a78a"))
	for i in range(9):
		var p: float=-8.0+i*2
		_box(territory_extra,"GridX",Vector3(0.035,0.015,16),center+Vector3(p,0.034,0),Color("#70826c"))
		_box(territory_extra,"GridZ",Vector3(16,0.015,0.035),center+Vector3(0,0.034,p),Color("#70826c"))

func _refresh_perimeter() -> void:
	var old:=territory_extra.get_node_or_null("Perimeter")
	if old!=null:
		territory_extra.remove_child(old)
		old.queue_free()
	var border:=Node3D.new()
	border.name="Perimeter"
	territory_extra.add_child(border)
	for section in settlement.owned:
		var center:=Vector3((section.x-1)*16,0,(section.y-1)*16)
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if settlement.owned.has(section+d):
				continue
			var size:=Vector3(0.16,0.18,16) if d.x!=0 else Vector3(16,0.18,0.16)
			_box(border,"Boundary",size,center+Vector3(d.x*8,0.09,d.y*8),Color("#b9a87b"))

func _tick_workers(delta: float) -> void:
	for recruit in recruits:
		if recruit.health_status!="healthy":
			continue
		var kind: String=recruit.role if recruit.role in ["wood","scrap","food"] else recruit.requested_role
		recruit.target_policy=faction.targets
		recruit.production_target=int(faction.targets.get(kind,-1))
		recruit.work_factor=settlement.regional_factor(kind)
		recruit.in_flight_other=0
		recruit.in_flight_by_kind={"wood":0,"scrap":0,"food":0}
		for other in recruits:
			if other!=recruit and other.health_status=="healthy" and recruit.in_flight_by_kind.has(other.cargo_kind):
				recruit.in_flight_by_kind[other.cargo_kind]+=other.cargo
		recruit.in_flight_other=int(recruit.in_flight_by_kind.get(kind,0))
		recruit.step(delta,inventory)

func _reconcile_guard_posts() -> void:
	for id in faction.guard_posts.keys():
		if not settlement.post_keys().has(faction.guard_posts[id]):
			faction.assign(id,"idle")
			recruits[id].guard_post=""
			recruits[id].request_role("idle")

func ready_guard_count() -> int:
	var count:=0
	for recruit in recruits:
		if recruit.ready_guard():
			count+=1
	return count

func ready_coverage(point: Vector3) -> int:
	var count:=0
	for recruit in recruits:
		if recruit.ready_guard() and Vector3(point.x,0,point.z).distance_to(settlement.post_position(recruit.guard_post))<=settlement.post_radius(recruit.guard_post,strategy.guard_radius()) and settlement.segment_clear(recruit.position,point,settlement.nav):
			count+=1
	return count

func _update_guard_rings() -> void:
	for ring in guard_rings:
		var key: String=ring.get_meta("post","")
		var radius:=settlement.post_radius(key,strategy.guard_radius())
		ring.scale=Vector3(radius,1,radius)
		var staffed:=false
		for recruit in recruits:
			if recruit.guard_post==key and recruit.ready_guard():
				staffed=true
		var mat: StandardMaterial3D=ring.material_override
		mat.albedo_color=Color(0.42,0.78,0.50,0.18) if staffed else Color(0.86,0.71,0.34,0.09)

func _spawn_region_resources(section: Vector2i) -> void:
	if not Settlement.EXTRA_GOALS.has(section):
		return
	for kind in Settlement.EXTRA_GOALS[section]:
		var approach: Vector3=Settlement.EXTRA_GOALS[section][kind]
		var index_base:=100+section.x*30+section.y*10
		for i in range(3):
			var pos:=approach+Vector3((i-1)*1.15,0,-1.2)
			var color:=Color("#587e4e") if kind=="wood" else Color("#a5aba0")
			_box(region_root,"RegionalNode%d" % (index_base+i),Vector3(0.65,0.85,0.65),pos+Vector3(0,0.425,0),color)
			if kind=="wood":
				Art.tree(region_root,pos,i)
			else:
				Art.scrap(region_root,pos,i)
			_add_resource(region_root,kind,index_base+i,pos)
		var label:=Label3D.new()
		label.text=Settlement.REGIONS[section][0].to_upper()
		label.position=approach+Vector3(0,1.6,-1.2)
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size=38
		label.pixel_size=0.012
		region_root.add_child(label)

func _create_world_signs() -> void:
	for section in Settlement.REGIONS:
		if section==Vector2i(1,1):
			continue
		var center:=Vector3((section.x-1)*16,0,(section.y-1)*16)
		var marker:=Label3D.new()
		marker.text=Settlement.REGIONS[section][0]
		marker.position=center+Vector3(0,0.45,0)
		marker.set_meta("region_marker",true)
		marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		marker.font_size=32
		marker.outline_size=6
		marker.pixel_size=0.011
		marker.modulate=Color("#e5d9b7")
		add_child(marker)

func start_practice() -> bool:
	if paused_game or encounter_active or risk.is_active() or guided_return or not in_arena(player.global_position) or alive_count()!=0:
		return false
	if hp<=int(config["player"]["retreat_hp"]):
		return false
	nest_cleared=true
	for walker in walkers:
		walker.reset_practice()
	practice_active=true
	if not begin_encounter():
		return false
	auto_melee=true
	notice="Practice accepted · no settlement losses."
	return true

func _save_if_enabled() -> void:
	if not boot_ok or not autosave_enabled or save_blocked or encounter_active:
		return
	save_checkpoint(save_path)

func save_checkpoint(path: String=Save.DEFAULT_PATH) -> bool:
	if not boot_ok or encounter_active:
		return false
	save_elapsed=0.0
	var ok:=Save.write(path,Save.capture(self),config)
	save_status="Saved locally" if ok else "Save failed · previous file retained"
	if ok:
		risk_save_pending=false
	return ok

func load_checkpoint(path: String=Save.DEFAULT_PATH) -> bool:
	var staged:=Save.read_best(path,config)
	if staged.is_empty():
		return false
	_restore_session(staged)
	return true

func _restore_session(staged: Dictionary) -> void:
	var data: Dictionary=staged["data"]
	inventory=staged["inventory"]
	settlement=staged["settlement"]
	strategy=staged["strategy"]
	faction=staged["faction"]
	risk=staged["risk"]
	autonomy=staged["autonomy"]
	tracked_site=-1
	field_feedback.clear()
	_gain_time=0.0
	_gain_label.hide()
	risk_save_pending=false
	# Restore geometry from validated layout. Discard old rendered nodes only.
	for child in territory_extra.get_children():
		territory_extra.remove_child(child)
		child.queue_free()
	for child in region_root.get_children():
		region_root.remove_child(child)
		child.queue_free()
	resource_nodes=resource_nodes.filter(func(item):return int(str(item["id"]).get_slice("_",1))<100)
	for section in settlement.owned:
		if section!=Vector2i(1,1):
			_spawn_section(section)
			_spawn_region_resources(section)
	_rebuild_buildings()
	_refresh_perimeter()
	for child in recruit_root.get_children():
		recruit_root.remove_child(child)
		child.queue_free()
	recruits.clear()
	for id in range(faction.recruited):
		_spawn_recruit(id)
		var recruit: Recruit=recruits[id]
		var record: Dictionary=data["workers"][id]
		recruit.health_status=record["health"]
		recruit.position=record["position"]
		recruit.role=record["role"]
		recruit.requested_role=record["requested"]
		recruit.state=record["state"]
		recruit.cargo=record["cargo"]
		recruit.cargo_kind=record["cargo_kind"]
		recruit.elapsed=float(record["elapsed"])
		recruit.guard_post=record["post"]
		recruit.route_revision=-1
		recruit._refresh()
	for i in range(walkers.size()):
		var walker: Walker=walkers[i]
		walker.reset_practice()
		walker.position=data["walkers"][i]["position"]
		walker.restore_health(data["walkers"][i]["hp"])
		walker.set_engaged(false)
		walker._refresh()
	player.reset_position()
	player.global_position=data["player"]["position"]
	# A valid old checkpoint may be too close to a collider after a version
	# change. Resume safely at HQ instead of spawning inside geometry.
	for rect in settlement.obstacles:
		if rect.has_point(Vector2(player.position.x,player.position.z)):
			player.reset_position()
	for b in settlement.buildings:
		if b["rect"].has_point(Vector2(player.position.x,player.position.z)):
			player.reset_position()
	player.move_speed=strategy.movement_speed()
	hp=data["player"]["hp"]
	nest_cleared=data["nest_cleared"]
	practice_active=data["practice"]["active"]
	practice_reward_earned=data["practice"]["earned"]
	practice_reward_claimed=data["practice"]["claimed"]
	sound.enabled=data["sound"]
	hud.set_sound_state(sound.enabled)
	encounter_active=false
	auto_melee=risk.is_active()
	touch_attack=false
	guided_return=false
	return_route.clear()
	paused_game=true
	management_open=false
	hud.set_management(false)
	player.input_locked=false
	player.set_physics_process(false)
	mobile.cancel()
	hud.set_paused_state(true)
	_update_camera()
	_rebuild_risk_markers()
	_sync_risk_units()
	_update_risk_visuals()
	save_blocked=false
	save_status="Recovered interrupted save · tap Resume" if staged.get("recovered_temp",false) else ("Recovered backup · tap Resume" if staged.get("backup",false) else "Loaded save · tap Resume")
	notice="Paused threat restored. Resume or retreat deliberately." if risk.is_active() else "Session restored safely. Tap Resume."
	_update_hud()

func _update_build_ghost() -> void:
	if build_ghost==null or strategy_panel==null:
		return
	var show_ghost:=management_open and hud.management_tab=="build" and not paused_game
	build_ghost.visible=show_ghost
	if not show_ghost:
		return
	var kind: String=StrategyPanel.TYPES[strategy_panel.type_picker.selected]
	var cells:=settlement.footprint(kind,strategy_panel.anchor,strategy_panel.rotate_button.button_pressed)
	if cells.is_empty():
		build_ghost.hide()
		return
	var rect:=settlement.building_rect(cells)
	var center:=rect.get_center()
	build_ghost.position=Vector3(center.x,0.28,center.y)
	build_ghost.scale=Vector3(rect.size.x,0.5,rect.size.y)
	var mat: StandardMaterial3D=build_ghost.material_override
	mat.albedo_color=Color(0.4,0.9,0.55,0.32) if strategy_panel.valid_preview else Color(0.9,0.35,0.22,0.36)

func _admit_recruit(id: int) -> void:
	if id<recruits.size():
		var recruit: Recruit=recruits[id]
		recruit.position=recruit.home
		recruit.cargo=0
		recruit.cargo_kind=""
		recruit.recover_health()
		recruit.interval=strategy.work_interval()
	else:
		_spawn_recruit(id)

func _create_risk_visuals() -> void:
	risk_root=Node3D.new()
	risk_root.name="Threats"
	add_child(risk_root)
	# Nonblocking gate markers: gate HP affects the raid model, never traps
	# the player or destroys the protected HQ or worker routes.
	for side in [-1,1]:
		_box(risk_root,"GatePillar",Vector3(0.6,2.1,0.6),Threats.GATE+Vector3(side*1.45,1.05,0),Color("#6d7764"))
	gate_visual=_box(risk_root,"GateLintel",Vector3(3.5,0.38,0.5),Threats.GATE+Vector3(0,2.15,0),Color("#9ca77d")).get_child(0) as MeshInstance3D
	gate_label=Label3D.new()
	gate_label.position=Threats.GATE+Vector3(0,3.12,-0.65)
	gate_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	gate_label.pixel_size=0.012
	gate_label.font_size=34
	gate_label.outline_size=8
	risk_root.add_child(gate_label)
	_rebuild_risk_markers()

func _rebuild_risk_markers() -> void:
	for node in risk_markers:
		node.get_parent().remove_child(node)
		node.queue_free()
	risk_markers.clear()
	for i in range(risk.sites.size()):
		var node:=Node3D.new()
		node.name="Opportunity%d" % i
		node.position=risk.sites[i]
		risk_root.add_child(node)
		var color:=Color("#d8bc76") if i!=3 else Color("#bb7859")
		_disk(node,"Site",1.5,Vector3(0,0.06,0),Color(color,0.65))
		_box(node,"Marker",Vector3(0.75,0.8,0.75),Vector3(0,0.4,0),color)
		var label:=Label3D.new()
		label.text=Threats.SITE_NAMES[i]
		label.position=Vector3(0,1.4,0)
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size=0.011
		label.font_size=36
		node.add_child(label)
		if i==3:
			patrol_visual=Node3D.new()
			node.add_child(patrol_visual)
			for offset in [-0.8,0.8]:
				_box(patrol_visual,"Infected",Vector3(0.5,1.2,0.5),Vector3(offset,0.6,0),Color("#a96651"))
		risk_markers.append(node)

func _sync_risk_units() -> void:
	var count: int=risk.active.get("units",[]).size()
	while risk_units.size()>count:
		var old: Node3D=risk_units.pop_back()
		risk_root.remove_child(old)
		old.queue_free()
	while risk_units.size()<count:
		var unit:=Node3D.new()
		unit.name="ThreatUnit%d" % risk_units.size()
		Art.figure(unit,Art.material(Color("#b26d57")),1.35,0.0,true)
		var label:=Label3D.new()
		label.name="HP"
		label.position.y=1.6
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size=0.01
		label.font_size=31
		label.outline_size=6
		unit.add_child(label)
		risk_root.add_child(unit)
		risk_units.append(unit)
	for i in range(count):
		var record: Dictionary=risk.active["units"][i]
		var unit: Node3D=risk_units[i]
		unit.position=record["position"]
		Art.pose(unit.get_node_or_null("Figure") as Node3D,unit.position)
		unit.visible=int(record["hp"])>0
		var label: Label3D=unit.get_node("HP")
		var warning: bool=float(risk.active.get("strike_clock",0.0))>=float(risk.cfg["player_strike_interval"])-0.4 and Rules.planar_delta(player.global_position,unit.position).length()<=1.8
		var caption:=("! " if warning else "")+"%d" % record["hp"]
		if label.text!=caption:
			label.text=caption
		label.position.y=1.5+float(i%2)*0.18
		label.modulate=Color("#ffd08b") if warning else Color.WHITE

func _update_risk_visuals() -> void:
	if gate_label==null:
		return
	var caption:="NORTH GATE %d/100" % risk.gate_hp
	if gate_label.text!=caption:
		gate_label.text=caption
		var mat: StandardMaterial3D=gate_visual.material_override
		mat.albedo_color=Color("#8da37b").lerp(Color("#ba654e"),1.0-float(risk.gate_hp)/100.0)
	for i in range(risk_markers.size()):
		risk_markers[i].visible=risk.site_state[i]=="open" and not (i==3 and risk.is_active() and risk.active["kind"]=="patrol")
	if patrol_visual!=null and risk.site_state[3]=="open" and not paused_game:
		# Harmless roaming preview; engagement uses actual active units.
		patrol_visual.position=Vector3(sin(Time.get_ticks_msec()*0.001)*0.65,0,cos(Time.get_ticks_msec()*0.001)*0.65)
	_sync_risk_units()

func _risk_persist() -> bool:
	if save_blocked:
		risk_save_pending=true
		notice="Reset invalid save or restore a valid backup before risk."
		return false
	if not autosave_enabled:
		return true
	if not save_checkpoint(save_path):
		risk_save_pending=true
		notice="Risk state not saved. Retry save at HQ before another challenge."
		return false
	return true

func _confirm_risk(kind: String,index: int) -> void:
	if risk.is_active() or encounter_active or paused_game:
		return
	var dialog:=ConfirmationDialog.new()
	dialog.title="Accept optional "+kind+"?"
	dialog.dialog_autowrap=true
	var exposure: Dictionary={}
	if kind=="raid":
		var loss: Dictionary={}
		for resource in Inventory.KINDS:
			exposure[resource]=inventory.available(resource)
			loss[resource]=floori(exposure[resource]*0.2)
		var casualty: String="No casualty possible" if faction.healthy_count()<=2 else ("Up to one injury" if risk.deaths_cycle>=2 else "Up to one death or injury")
		dialog.dialog_text="Ready guards covering gate: %d. Maximum loss: 25 gate HP; W%d/S%d/F%d exposed stock; %s. At least 2 healthy recruits and reserves protected. Pause is safe. Retreat before contact forfeits raid without damage." % [ready_coverage(Threats.GATE),loss["wood"],loss["scrap"],loss["food"],casualty]
	else:
		dialog.dialog_text="Fight two roaming infected. Retreat ends the challenge; no settlement losses. One finite reward if cleared."
	if kind=="raid" and autonomy.retreat_pressure>0:
		dialog.dialog_text+="\nAuto withdrawal at %d seconds of gate pressure; the same loss caps apply." % autonomy.retreat_pressure
	dialog.ok_button_text="Accept risk"
	add_child(dialog)
	dialog.confirmed.connect(func():
		if kind=="raid":
			start_raid(index,exposure)
		else:
			visit_site(index,true)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.dialog_autowrap=true
	dialog.popup_centered_clamped(Vector2i(410,220),0.85)

func start_raid(index: int,exposure_cap: Dictionary={}) -> bool:
	if not in_safe_zone() or paused_game or encounter_active or guided_return or risk.is_active() or risk_save_pending or save_blocked or not nest_cleared:
		return false
	_stop_observation("Accepted raid.",false)
	var old:=risk.snapshot()
	if not risk.begin_raid(index,settlement,faction.healthy_count(),faction.living_count(),exposure_cap):
		notice=risk.last_result
		return false
	if not _risk_persist():
		risk.restore(old,settlement,faction)
		return false
	set_management(false)
	auto_melee=true
	attack_cooldown=0.0
	notice=risk.last_result
	_update_risk_visuals()
	return true

func visit_site(index: int,accepted: bool=false) -> bool:
	if encounter_active or risk.is_active() or guided_return or paused_game or risk.site_index(player.global_position)!=index:
		return false
	if index==3 and (not accepted or risk_save_pending or save_blocked):
		return false
	var old:=risk.snapshot()
	if not risk.visit(index,inventory):
		notice=risk.last_result
		return false
	if index==3 and not _risk_persist():
		risk.restore(old,settlement,faction)
		return false
	if index==3:
		auto_melee=true
		attack_cooldown=0.0
	notice=risk.last_result
	if index!=3:
		_save_if_enabled()
	_update_risk_visuals()
	return true

func risk_command(action: String,index: int=0) -> bool:
	if not in_safe_zone() or paused_game or encounter_active or risk.is_active():
		return false
	if action=="track":
		if index< -1 or index>=risk.sites.size() or (index>=0 and risk.site_state[index]!="open"):
			return false
		tracked_site=index
		set_management(false)
		return true
	if action=="raid":
		if nest_cleared and risk.raid_available(index,settlement.owned.size(),faction.healthy_count()) and not risk_save_pending and not save_blocked:
			_confirm_risk("raid",index)
			return true
		return false
	var success:=false
	match action:
		"repair_wood","repair_scrap":
			success=risk.repair(inventory,action.trim_prefix("repair_"))
		"heal_food","heal_wood":
			success=faction.heal(index,action=="heal_wood")
			if success:
				recruits[index].recover_health()
			risk.last_result=faction.last_result
		"recover":
			success=risk.release_recovery(faction)
		"raid_reward":
			success=risk.claim_raid_reward(index,inventory)
		"site_reward":
			var id:=risk.claim_site(index,inventory,faction)
			success=id!=-2
			if id>=0:
				_admit_recruit(id)
		"retry_save":
			success=_risk_persist()
	notice=risk.last_result
	if success and action!="retry_save":
		_risk_persist()
	_update_hud()
	return success

func _risk_guards() -> Array:
	var ready: Array=[]
	for recruit in recruits:
		if recruit.ready_guard():
			ready.append({"position":recruit.position,"radius":settlement.post_radius(recruit.guard_post,strategy.guard_radius())})
	return ready

func _risk_attack(automatic: bool) -> int:
	if not risk.is_active() or attack_cooldown>0.0 or in_safe_zone():
		return 0
	var profile:=strategy.profile()
	var reach:=float(profile["reach"])
	var nearest:=-1
	var distance:=INF
	for i in range(risk.active["units"].size()):
		var unit: Dictionary=risk.active["units"][i]
		var d:=Rules.planar_delta(player.global_position,unit["position"]).length()
		if int(unit["hp"])>0 and d<=reach and d<distance and settlement.segment_clear(player.global_position,unit["position"],settlement.nav):
			distance=d
			nearest=i
	if automatic:
		if nearest<0:
			return 0
		if player.manual_intent.length_squared()<=0.001:
			player.face(Rules.planar_delta(player.global_position,risk.active["units"][nearest]["position"]))
		elif not Rules.in_arc(player.global_position,player.facing,risk.active["units"][nearest]["position"],reach,float(profile["arc"])):
			return 0
	elif Vector3(player.position.x,0,player.position.z).distance_to(risk.active["center"])>12.0 and nearest<0:
		return 0
	var fired:=strategy.consume_attack()
	attack_cooldown=float(profile["cooldown"])
	player.swing_tool()
	var effect:=_ranged_swing if fired else _swing
	_swing.visible=not fired
	_ranged_swing.visible=fired
	effect.global_position=Vector3(player.global_position.x,0.09,player.global_position.z)
	effect.rotation.y=atan2(-player.facing.x,-player.facing.z)
	_swing_time=0.18
	var hits:=0
	for i in range(risk.active["units"].size()):
		var unit: Dictionary=risk.active["units"][i]
		if int(unit["hp"])>0 and Rules.in_arc(player.global_position,player.facing,unit["position"],reach,float(profile["arc"])) and settlement.segment_clear(player.global_position,unit["position"],settlement.nav):
			var previous:=int(unit["hp"])
			if risk.strike(i,int(profile["damage"])):
				hits+=1
				field_feedback.show_value("-%d" % mini(previous,int(profile["damage"])),unit["position"],Color("#f2ce8a"))
	if hits>0:
		sound.feedback("hit")
	return hits

func _tick_risk(delta: float) -> void:
	gather_elapsed=0.0
	_highlight([])
	if risk.active["kind"]=="patrol" and Vector3(player.position.x,0,player.position.z).distance_to(risk.active["center"])>5.5:
		_finish_risk(true)
		return
	if Input.is_action_pressed("attack") or touch_attack:
		_risk_attack(false)
	elif auto_melee:
		_risk_attack(true)
	var result:=risk.approach(delta,settlement,player.global_position,_risk_guards())
	if not result.is_empty():
		if result["hit"]>0 and not in_safe_zone() and not result["won"]:
			var previous:=hp
			hp=maxi(int(config["player"]["retreat_hp"]),hp-strategy.damage_taken(int(result["hit"])))
			if previous>hp:
				field_feedback.show_value("-%d HP" % (previous-hp),player.global_position,Color("#ff9f85"))
			sound.feedback("hurt")
			if hp<=int(config["player"]["retreat_hp"]):
				_finish_risk(true)
				player.reset_position()
				deposit_and_recover()
				_update_camera()
				_risk_persist()
				return
		if result["done"]:
			_finish_risk(false)
			return
		if risk.active["kind"]=="raid" and autonomy.retreat_pressure>0 and float(risk.active["pressure"])>=float(autonomy.retreat_pressure):
			_finish_risk(true)
			_guide_home()
			notice="Guard withdrawal policy ended the raid. Check Risk for losses."
			return
	if risk.active["kind"]=="raid":
		interaction="Raid · %d infected · Gate pressure %.0f/%.0f" % [risk.alive_count(),risk.active["pressure"],risk.cfg["pressure_limit"]]
		if float(risk.active["elapsed"])<float(risk.cfg["warning_seconds"]):
			interaction="Raid incoming · head north to gate"
	else:
		interaction="Patrol · %d infected · retreat anytime" % risk.alive_count()
	_update_risk_visuals()

func _finish_risk(retreat: bool) -> bool:
	var outcome:=risk.resolve(inventory,faction,recruits,retreat)
	if outcome.is_empty():
		return false
	auto_melee=false
	touch_attack=false
	attack_cooldown=0.0
	notice=risk.last_result
	sound.feedback("complete" if outcome["victory"] else "hurt")
	# Commit resolution before any new risk can be accepted. A write failure
	# keeps the session playable but blocks new risk until retry succeeds.
	_risk_persist()
	_update_risk_visuals()
	_update_hud()
	return true

func _safe_observation() -> bool:
	return boot_ok and in_safe_zone() and not paused_game and not encounter_active and not risk.is_active() and not guided_return and not risk_save_pending and not save_blocked

func _has_move_intent() -> bool:
	return player.touch_intent.length_squared()>0.001 or Input.get_vector("move_left","move_right","move_up","move_down").length_squared()>0.001

func cycle_observation_speed() -> void:
	if not autonomy.goal.is_empty():
		_stop_observation("Advance canceled.",false)
	elif _safe_observation() and not management_open:
		autonomy.speed=2 if autonomy.speed==1 else (4 if autonomy.speed==2 else 1)
		notice="Settlement observation · %d×" % autonomy.speed
	else:
		_stop_observation("Speed available at safe HQ.",false)
	_update_hud()

func _stop_observation(reason: String,pause_after: bool) -> void:
	var was_running:=autonomy.speed>1 or not autonomy.goal.is_empty()
	if not was_running:
		return
	autonomy.reset_run(reason)
	notice=reason
	if pause_after:
		# Pause without replacing the stop reason. No more policy ticks until Resume.
		paused_game=true
		player.set_physics_process(false)
		mobile.cancel()
		hud.set_paused_state(true)
		_save_if_enabled()
	_update_hud()

func _tick_autonomy(delta: float) -> void:
	if paused_game:
		return
	if not _safe_observation() or management_open or _has_move_intent():
		if autonomy.speed>1:
			_stop_observation("Unsafe or management open.",false)
		_tick_workers(delta)
		return
	# Run exactly the same worker delta multiple times, not a larger movement
	# step or global time_scale. Player movement, animation and enemies stay 1×.
	var steps:=autonomy.speed
	for i in range(steps):
		_tick_workers(delta)
		var reason:=autonomy.advance(self,delta)
		if not reason.is_empty():
			_stop_observation(reason,true)
			return
		if autonomy.step(delta,faction,risk,recruits):
			notice=autonomy.last_result
			_save_if_enabled()
		if not autonomy.goal.is_empty() and autonomy.progress(self)>=autonomy.objective(self):
			_stop_observation("Objective reached.",true)
			return

func autonomy_command(action: String,kind: String,value: int) -> bool:
	if not _safe_observation():
		return false
	match action:
		"enabled":
			if not value in [0,1]:
				return false
			autonomy.enabled=value==1
		"mode":
			if not Inventory.KINDS.has(kind) or value<0 or value>=Autonomy.MODES.size():
				return false
			autonomy.modes[kind]=Autonomy.MODES[value]
		"keep":
			if not Inventory.KINDS.has(kind) or value<0 or value>inventory.storage_capacity:
				return false
			autonomy.keep[kind]=value
		"gold_floor","budget":
			if value<0 or value>inventory.treasury_capacity:
				return false
			if action=="gold_floor":
				autonomy.gold_floor=value
			else:
				autonomy.spend_budget=value
		"repair":
			if value<0 or value>2:
				return false
			autonomy.repair_kind=["off","wood","scrap"][value]
		"retreat":
			if value<0 or value>3:
				return false
			autonomy.retreat_pressure=value*2
		"advance":
			if not autonomy.start(self,kind,value):
				notice=autonomy.stop_reason
				_update_hud()
				return false
			# Close UI without invoking the public management opening cancel path.
			set_management(false)
			notice="Advancing to "+kind+" objective · 4×."
		_:
			return false
	_save_if_enabled()
	_update_hud()
	return true

func open_guide(intro: bool=false) -> bool:
	if not boot_ok or guide_open or encounter_active or risk.is_active():
		return false
	guide_was_paused=paused_game
	if not paused_game:
		toggle_pause()
	guide_open=true
	guide.open(self,intro)
	return true

func close_guide(resume_for_route: bool=false) -> void:
	if not guide_open:
		return
	guide_open=false
	guide.hide()
	if paused_game and (not guide_was_paused or resume_for_route):
		toggle_pause()
	_update_hud()

func _guide_command(action: String,target: String) -> void:
	if not guide_open:
		return
	if action=="close":
		close_guide()
	elif action=="route":
		close_guide(true)
		guide_to(target)

func guide_to(kind: String) -> bool:
	if paused_game or guide_open or encounter_active or risk.is_active() or not kind in ["hq","wood","scrap","food","nest"]:
		return false
	if kind=="hq":
		if in_safe_zone():
			return false
		return _guide_home()
	if Layout.inside_arena(player.position):
		notice="Leave the nest before planning a safe resource route."
		return false
	var target: Vector3=Vector3(10,0,-6.5) if kind=="nest" else settlement.destination(kind,player.position)
	var original_target:=target
	# Starter approaches are close enough for NPCs, but the player should
	# be able to reach all three resource nodes without another tiny step.
	if kind in ["wood","scrap","food"]:
		target.z-=0.3
	var route:=settlement.worker_path(player.position,target)
	if route.is_empty() and target!=original_target:
		route=settlement.worker_path(player.position,original_target)
	if route.is_empty():
		notice="No clear route to "+kind+". Move to open ground."
		return false
	_begin_walk(route,"Nest approach" if kind=="nest" else kind.capitalize())
	return true

func _begin_walk(route: Array[Vector3],target: String) -> void:
	_stop_observation("Guided walk.",false)
	set_management(false)
	guided_return=true
	guide_destination=target
	return_route=route
	guide_stuck_elapsed=0.0
	guide_last_position=player.position
	notice="Walking to "+target+". Move manually to cancel."
	sound.feedback("guide")
	_tick_return()

func _cancel_walk(reason: String) -> void:
	guided_return=false
	player.guided_direction=Vector3.ZERO
	return_route.clear()
	guide_stuck_elapsed=0.0
	notice=reason

func _update_region_labels() -> void:
	for child in get_children():
		if child is Label3D and child.has_meta("region_marker"):
			child.visible=not risk.is_active() and not encounter_active and Vector2(player.position.x-child.position.x,player.position.z-child.position.z).length()<8.0

func _refresh_route_markers() -> void:
	for i in range(route_markers.size()):
		var marker:=route_markers[i]
		var index:=i*2
		var shown:=guided_return and not paused_game and not management_open and not guide_open and index<return_route.size()
		marker.visible=shown
		if shown:
			marker.position=return_route[index]+Vector3(0,0.075,0)

func _cycle_display() -> void:
	display_profile.cycle(self,DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"))
	hud.set_display_mode(display_profile.mode)
	notice="Display: "+display_profile.mode.capitalize()+" · gameplay unchanged."
