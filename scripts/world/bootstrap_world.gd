extends Node3D
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const ResourceFieldView = preload("res://scripts/view/resource_field_view.gd")
const SafeArea = preload("res://scripts/ui/safe_area.gd")
const Sheet = preload("res://scripts/ui/components/sheet.gd")
const ValleyMap = preload("res://scripts/ui/field_map.gd")
const Placement = preload("res://scripts/sim/sim_placement.gd")
const BuildModeUI = preload("res://scripts/ui/build_mode.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const OverviewCamera = preload("res://scripts/ui/overview_camera.gd")
const CameraRig = preload("res://scripts/world/camera_rig.gd")
const SelectionCard = preload("res://scripts/ui/selection_card.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const UiProgress = preload("res://scripts/ui/ui_progress.gd")
const UiTeaching = preload("res://scripts/ui/ui_teaching.gd")
const HeroCombat = preload("res://scripts/sim/sim_hero_combat.gd")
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
const FactsPanel = preload("res://scripts/ui/facts_panel.gd")
const ChainsPanel = preload("res://scripts/ui/chains_panel.gd")
const RoutesPanel = preload("res://scripts/ui/routes_panel.gd")
const RouteLine = preload("res://scripts/world/route_line.gd")
const GroupsPanel = preload("res://scripts/ui/groups_panel.gd")
const MarketPanel = preload("res://scripts/ui/market_panel.gd")
const ArmyPanel = preload("res://scripts/ui/army_panel.gd")
const ExplorePanel = preload("res://scripts/ui/explore_panel.gd")
const Valley = preload("res://scripts/core/valley.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const TouchSizes = preload("res://scripts/ui/touch_sizes.gd")
const NeighborPanel = preload("res://scripts/ui/neighbor_panel.gd")
const Art=preload("res://scripts/view/field_art.gd")
const Pal=preload("res://scripts/view/outpost_palette.gd")
const Content=preload("res://scripts/core/content.gd")
const BuildingModel=preload("res://scripts/view/building_model.gd")
const DisplayProfile=preload("res://scripts/view/display_profile.gd")
const LookPass := preload("res://scripts/view/look/look_pass.gd")
const Backdrop := preload("res://scripts/view/look/backdrop.gd")
const UiTheme := preload("res://scripts/view/look/ui_theme.gd")
var display_profile:=DisplayProfile.new()
var baked_draw_reduction:=0
const Guide=preload("res://scripts/ui/field_guide.gd")
const Feedback=preload("res://scripts/view/field_feedback.gd")
const Navigation=preload("res://scripts/ui/mini_navigation.gd")

var boot_ok := false
var sim: SimWorld = SimWorld.new()
var config: Dictionary = {}
var player: PlayerScript
var camera: Camera3D
var overview: OverviewCamera = OverviewCamera.new()
## Master 6.11 follow camera (perspective) and its blend into the overview map.
var camera_rig: CameraRig = CameraRig.new()
var selection: Dictionary = {}
var selection_card: SelectionCard
var _press_position := Vector2.ZERO
var _press_usec := 0
var _press_blocked := false
## Follow camera position relative to the hero at rest (no lead), kept in step with the zoom.
var camera_offset := Vector3(0, 14, 14)
var inventory: Inventory:
	get: return sim.inventory
	set(value): sim.inventory=value
var resource_nodes: Array = []
## Phase 3: every tree, scrap pile and bush, drawn from sim.fields.
var resource_view: Node3D
var walkers: Array = []
var hud: Hud
var hp: int:
	get: return sim.hero.hp
	set(value): sim.hero.hp = value
var encounter_active := false
var auto_melee := false
var gather_elapsed: float:
	get: return sim.hero_work.gather_elapsed
	set(value): sim.hero_work.gather_elapsed = value
var attack_cooldown: float:
	get: return sim.hero.attack_cooldown
	set(value): sim.hero.attack_cooldown = value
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
var return_route: Array[Vector3]:
	get: return sim.hero.route
	set(value): sim.hero.route = value
var paused_game := false
var _gather_ids: Array = []
var _confirm: ConfirmationDialog
var _gain_label: Label3D
var _gain_time := 0.0
var _hud_elapsed := 0.0
var faction: Economy:
	get: return sim.faction
	set(value): sim.faction=value
var recruits: Array = []
var faction_panel: FactionPanel
var recruit_root: Node3D
var _aim: MeshInstance3D
var sound: Sound
var mobile: Mobile
var management_open := false
var touch_attack := false
var strategy: Strategy:
	get: return sim.strategy
	set(value): sim.strategy=value
var settlement: Settlement:
	get: return sim.settlement
	set(value): sim.settlement=value
var strategy_panel: StrategyPanel
## Light and lamp visuals (placeholders: tint and flat pools, no per-lamp real lights).
var _environment: Environment
var _sun: DirectionalLight3D
var _lamp_pools: Dictionary = {}
var _path_layers: Array = []
var building_root: Node3D
var site_root: Node3D
var _site_views: Dictionary = {}
var territory_extra: Node3D
var guard_rings: Array = []
## Art-pipeline building views (BuildingModel) currently in the world, for per-frame animation.
var building_models: Array = []
var _ranged_swing: MeshInstance3D
var region_root: Node3D
var build_ghost: MeshInstance3D
var _camp_preview_ring: MeshInstance3D
var _camp_preview_door := Vector3.INF
var _camp_preview_revision := -1
var _placement := Placement.new()
var _placement_arrow: MeshInstance3D
var _auto_suggest_placement := false
## Phase 3 build mode: state + bottom bar, the cell grid over owned land, drag state.
var management_sheet: Sheet
var valley_panel: PanelContainer
var valley_map: ValleyMap
var _open_stall_id := ""
var build_mode: BuildModeUI
var build_grid: MultiMeshInstance3D
var _build_drag := false
var _build_dragged := false
var _overview_size_before := -1.0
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
var autonomy: Autonomy:
	get: return sim.autonomy
	set(value): sim.autonomy=value
var autonomy_panel: AutonomyPanel
var facts_panel: FactsPanel
var chains_panel: ChainsPanel
var routes_panel: RoutesPanel
## V2 sheets (≡ → More): Market, Army, Explore.
var market_panel
var army_panel
var explore_panel
var route_line: RouteLine
var groups_panel: GroupsPanel
var neighbor_panel: NeighborPanel
var risk: Threats:
	get: return sim.risk
	set(value): sim.risk=value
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
	var size := float(world["size"])
	var headless_seed:=20261207 if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--no-autosave") else randi()
	if not sim.setup(config,headless_seed):
		push_error("Unable to place finite opportunities.")
		return
	# Stage 1: automatic jobs start OFF in a new game (balance.json jobs.auto_staff_new_games); the People
	# sheet has Balance for me and, under More, the Advanced switch. A loaded save keeps its own choice.
	sim.autostaff.set_enabled(bool(config["jobs"].get("auto_staff_new_games",false)))
	var env_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Pal.color("olive_dark_dk2")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Pal.color("cream")
	environment.ambient_light_energy = 0.4
	env_node.environment = environment
	_environment = environment
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 0.8
	sun.light_color=Color("#f5e4c6")
	sun.directional_shadow_max_distance=46.0
	sun.shadow_enabled = true
	_sun = sun
	add_child(sun)
	# Phase A: ground and walls span the whole valley (96 m); the town keeps its old place.
	var vsize:=Valley.size()
	var vc:=Valley.center()
	_box(self, "Ground", Vector3(vsize, 0.2, vsize), Vector3(vc.x, -0.1, vc.z), Pal.color("olive_dk"), true)
	_box(self, "NorthWall", Vector3(vsize, 1.0, 0.4), Vector3(vc.x, 0.5, Valley.WORLD_MIN), Pal.color("wood_dark"), true)
	_box(self, "SouthWall", Vector3(vsize, 1.0, 0.4), Vector3(vc.x, 0.5, Valley.WORLD_MAX), Pal.color("wood_dark"), true)
	_box(self, "WestWall", Vector3(0.4, 1.0, vsize), Vector3(Valley.WORLD_MIN, 0.5, vc.z), Pal.color("wood_dark"), true)
	_box(self, "EastWall", Vector3(0.4, 1.0, vsize), Vector3(Valley.WORLD_MAX, 0.5, vc.z), Pal.color("wood_dark"), true)
	_build_fog()

	var territory := Node3D.new()
	territory.name = "Territory"
	add_child(territory)
	var cell := float(world["cell_size"])
	var cells := int(world["section_cells"])
	var section := cell * cells
	_box(territory, "OwnedSection", Vector3(section, 0.025, section), Vector3(0, 0.0125, 0), Pal.color("olive"))
	for i in range(cells + 1):
		var p := -section / 2.0 + i * cell
		_box(territory, "GridX%d" % i, Vector3(0.035, 0.015, section), Vector3(p, 0.034, 0), Pal.color("olive_dk"))
		_box(territory, "GridZ%d" % i, Vector3(section, 0.015, 0.035), Vector3(0, 0.034, p), Pal.color("olive_dk"))
	_box(self, "HQ", Vector3(4, 2.4, 3), Vector3(0, 1.2, -2), Pal.color("concrete"), true)
	_box(self, "HQRoof", Vector3(4.4, 0.25, 3.4), Vector3(0, 2.55, -2), Pal.color("storage_bluegrey"))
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
		# The trunk stays solid; every tree (these included) is drawn by ResourceFieldView.
		_box(resources, "Wood%d" % i, Vector3(0.7, 1.8, 0.7), pos + Vector3(0, 0.9, 0), Color("#765039"), true).get_child(1).visible = false
		_add_resource(resources, "wood", i, pos)
	_label("WOOD", Vector3(-9.5, 3, 2), Color("#f4ead5"))
	for i in range(3):
		var pos := Vector3(10 + i * 1.35, 0, -1)
		_box(resources, "Scrap%d" % i, Vector3(1, 0.65, 0.8), pos + Vector3(0, 0.325, 0), Color("#9a9d98"), true).get_child(1).visible = false
		_add_resource(resources, "scrap", i, pos)
	_label("SCRAP", Vector3(11.5, 1.6, -1), Color("#f4ead5"))
	for i in range(3):
		var pos := Vector3(-11 + i * 1.35, 0, -6)
		_box(resources, "Food%d" % i, Vector3(0.8, 0.14, 0.8), pos + Vector3(0, 0.07, 0), Color("#8d754d"))
		_add_resource(resources, "food", i, pos)
	_label("FOOD", Vector3(-9.5, 1.4, -6), Color("#f4ead5"))
	resource_view = ResourceFieldView.new()
	add_child(resource_view)
	resource_view.refresh(sim)
	_box(self, "EnemyZone", Vector3(Layout.ARENA_HALF.x*2, 0.03, Layout.ARENA_HALF.y*2), Layout.ARENA_CENTER + Vector3(0,0.015,0), Pal.color("concrete_dark_dk"))
	Art.nest(self,Layout.ARENA_CENTER,Layout.ARENA_HALF)
	for root_name in ["HQDetails","SupplyStackDetails","NestDetails"]:
		baked_draw_reduction+=Art.batch_decor(get_node(root_name))
	_label("INFECTED / OPTIONAL FIGHT", Vector3(10, 2.2, -13.5), Color("#ffdfbd"))
	var enemy_root := Node3D.new()
	enemy_root.name = "Walkers"
	add_child(enemy_root)
	for i in range(sim.enemies.size()):
		var walker := Walker.new()
		walker.name = "Walker%d" % i
		walker.bind(sim.enemies[i])
		enemy_root.add_child(walker)
		walkers.append(walker)

	player = PlayerScript.new()
	player.name = "Player"
	var spawn: Array = player_config["spawn"]
	player.spawn_position = Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2]))
	player.bind(sim.hero)
	player.move_speed = float(player_config["move_speed"])
	_deposit_center = Layout.HQ_PAD
	var pad := _disk(self, "DepositPad", float(world["deposit_radius"]), Vector3(_deposit_center.x, 0.055, _deposit_center.z), Pal.color("storage_bluegrey_lt"))
	pad.visible = true
	_label("DEPOSIT", Vector3(_deposit_center.x, 0.58, _deposit_center.z + 2.32), Color("#fff4d6"))
	add_child(player)
	camera = Camera3D.new()
	camera.name = "Camera"
	# KEEP_WIDTH: the FOV (and the overview size) span the screen width, so a portrait phone
	# shows the same ground width as a tablet and the playfield grows downwards.
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera_rig.configure(camera_config, float(player_config["move_speed"]))
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = camera_rig.fov
	overview.configure(camera_config, camera_rig.follow_width())
	camera_offset = camera_rig.follow_offset(camera_rig.view_distance)
	add_child(camera)
	camera.current = true
	_update_camera()
	_create_swing()
	_create_paths()
	building_root=Node3D.new()
	building_root.name="Buildings"
	add_child(building_root)
	site_root=Node3D.new()
	site_root.name="ConstructionSites"
	add_child(site_root)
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
	_gain_label.no_depth_test=true
	_gain_label.pixel_size = 0.012
	_gain_label.font_size = 44
	_gain_label.modulate = Color("#ffdc8b")
	_gain_label.visible = false
	add_child(_gain_label)
	hud = Hud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.panel_requested.connect(_open_management_tab)
	hud.menu_requested.connect(_menu_command)
	hud.good_requested.connect(func(kind: String): hud.show_good_fact(sim.facts.good_row(kind)))
	hud.storage_requested.connect(func(): set_management(true, "facts"); facts_panel.focus_storage())
	hud.goal_requested.connect(_show_goal_card)
	valley_panel = PanelContainer.new()
	add_child(valley_panel)
	valley_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	valley_map = ValleyMap.new()
	valley_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	valley_panel.add_child(valley_map)
	valley_panel.hide()
	selection_card=SelectionCard.new()
	selection_card.name="SelectionCard"
	hud.add_child(selection_card)
	selection_card.cancel_requested.connect(_cancel_selected_site)
	selection_card.action.connect(_card_action)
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
	faction_panel.focus.connect(_facts_focus)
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
	facts_panel=FactsPanel.new()
	facts_panel.name="FactsPanel"
	add_child(facts_panel)
	facts_panel.focus.connect(_facts_focus)
	facts_panel.open_tab.connect(_open_management_tab)
	facts_panel.mode_changed.connect(func(index: int):
		if _segments_for=="facts":
			management_sheet.set_segments(FactsPanel.MODES,index))
	chains_panel=ChainsPanel.new()
	chains_panel.name="ChainsPanel"
	add_child(chains_panel)
	chains_panel.focus.connect(_facts_focus)
	routes_panel=RoutesPanel.new()
	routes_panel.name="RoutesPanel"
	add_child(routes_panel)
	routes_panel.command.connect(_routes_command)
	routes_panel.show_trader.connect(_show_trader)
	route_line = RouteLine.new()
	add_child(route_line)
	groups_panel=GroupsPanel.new()
	groups_panel.name="GroupsPanel"
	add_child(groups_panel)
	groups_panel.command.connect(_groups_command)
	market_panel = MarketPanel.new()
	army_panel = ArmyPanel.new()
	explore_panel = ExplorePanel.new()
	for sheet in [market_panel, army_panel, explore_panel]:
		add_child(sheet)
		sheet.command.connect(_v2_command.bind(sheet))
	management_sheet = Sheet.new()
	hud.add_child(management_sheet)
	management_sheet.dismissed.connect(func(): set_management(false))
	management_sheet.resized.connect(management_sheet.layout_changed)
	management_sheet.segment_selected.connect(func(index: int):
		if _segments_for=="facts":
			facts_panel.set_mode(index))
	for view in [["faction", faction_panel.panel], ["build", strategy_panel.build_panel], ["routes", routes_panel.panel], ["valley", valley_panel], ["facts", facts_panel.panel], ["market", market_panel.panel], ["army", army_panel.panel], ["explore", explore_panel.panel]]:
		management_sheet.host(view[0], view[1])
	neighbor_panel=NeighborPanel.new()
	neighbor_panel.name="NeighborPanel"
	add_child(neighbor_panel)
	neighbor_panel.trade.connect(neighbor_trade)
	neighbor_panel.dismissed.connect(_close_stall)
	_build_neighbor_views()
	_build_nest_views()
	hud.speed_command.connect(cycle_observation_speed)
	hud.guide_command.connect(open_guide)
	hud.display_command.connect(_cycle_display)
	hud.text_command.connect(_cycle_text)
	guide=Guide.new()
	guide.name="FieldGuide"
	add_child(guide)
	guide.command.connect(_guide_command)
	build_ghost=_box(self,"BuildGhost",Vector3.ONE,Vector3.ZERO,Color(0.4,0.9,0.55,0.32)).get_child(0) as MeshInstance3D
	var ghost_mat: StandardMaterial3D=build_ghost.material_override
	ghost_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	build_ghost.hide()
	_camp_preview_ring = _create_camp_preview_ring()
	_placement_arrow = _create_placement_arrow()
	build_mode=BuildModeUI.new()
	build_mode.name="BuildMode"
	add_child(build_mode)
	build_mode.command.connect(_build_command)
	build_grid=MultiMeshInstance3D.new()
	build_grid.name="BuildGrid"
	var grid_mesh:=MultiMesh.new()
	grid_mesh.transform_format=MultiMesh.TRANSFORM_3D
	grid_mesh.use_colors=true
	var tile:=PlaneMesh.new()
	tile.size=Vector2(1.84,1.84)
	grid_mesh.mesh=tile
	build_grid.multimesh=grid_mesh
	var grid_mat:=StandardMaterial3D.new()
	grid_mat.vertex_color_use_as_albedo=true
	grid_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	grid_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	build_grid.material_override=grid_mat
	build_grid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(build_grid)
	build_grid.hide()
	Backdrop.set_grid_visible(self,false)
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
	LookPass.install(self)
	Backdrop.install(self)
	get_tree().root.theme = UiTheme.build()
	hud.set_display_mode(display_profile.mode)
	hud.set_text_size(display_profile.text_scale)
	_touch_pass_tick=-1000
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
			if wants_intro_guide():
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
		elif hud.menu.visible:
			hud.close_menu()
		elif not _open_stall_id.is_empty():
			_close_stall()
		elif management_open:
			set_management(false)
		else:
			toggle_pause()
		return
	if code==KEY_M:
		open_guide()
		return
	if paused_game:
		if code == KEY_O and _planning_available():
			set_overview(not overview.active,true)
		return
	match code:
		KEY_O:
			set_overview(not overview.active,true)
		KEY_SHIFT:
			dash()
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
		KEY_Q:
			if _deposit_offered():
				deposit()

func _physics_process(delta: float) -> void:
	if not boot_ok or paused_game:
		return
	if autonomy.speed>1 and (not _can_accelerate() or _has_move_intent() or management_open):
		_stop_observation("Observation canceled.",false)
	if overview.active and _has_move_intent():
		set_overview(false,true)
	_tick_return()
	if guided_return:
		if sim.hero.position.distance_to(guide_last_position)>0.04:
			guide_last_position=sim.hero.position
			guide_stuck_elapsed=0.0
		else:
			guide_stuck_elapsed+=delta
			if guide_stuck_elapsed>2.0:
				_cancel_walk("Path interrupted. Move manually or choose another route.")
	_gain_time = maxf(0.0, _gain_time - delta)
	_gain_label.visible = _gain_time > 0.0
	if _gain_label.visible:
		_gain_label.position.y += delta * 0.8
	_resource_flash = maxf(0.0, _resource_flash - delta)
	_swing_time = maxf(0.0, _swing_time - delta)
	_swing.visible = _swing_time > 0.0 and not _ranged_swing.visible
	if _swing_time<=0.0:
		_ranged_swing.visible=false
	_aim.visible=encounter_active or risk.is_active()
	_aim.global_position = Vector3(sim.hero.position.x,0.08,sim.hero.position.z) + player.facing * 1.15
	if encounter_active and not in_arena(sim.hero.position):
		end_encounter("Disengaged. Walk back to HQ to recover.")
	_tick_autonomy(delta)
	_apply_sim_events()
	if paused_game:
		return
	if risk.is_active():
		_tick_risk(delta)
		return
	_update_risk_visuals()
	if encounter_active:
		# Fighting runs in the sim tick (attack pipeline, enemy strikes); this is view text only.
		gather_elapsed = 0.0
		_highlight([])
		interaction = "Face walkers; dodge the orange strike area."
	else:
		_refresh_gather_view()

func _process(delta: float) -> void:
	if boot_ok:
		if not paused_game:
			player.sync_view(sim.step_progress_seconds())
		_update_camera(delta)
		if build_mode.active:
			_update_placement_guidance()
		if not paused_game:
			field_feedback.tick(delta)
			_animate_buildings(delta)
		resource_view.refresh(sim)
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
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and boot_ok:
		if guide_open:
			close_guide()
		elif hud.menu.visible:
			hud.close_menu()
		elif not _open_stall_id.is_empty():
			_close_stall()
		elif management_open:
			set_management(false)
		else:
			toggle_pause()
		return
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_WM_CLOSE_REQUEST) and boot_ok:
		mobile.cancel()
		if guide_open:
			guide_was_paused=true
		if encounter_active:
			end_encounter("Focus lost — combat disengaged.")
		if not paused_game:
			toggle_pause()
		_save_if_enabled()

## Move the hero (sim and view together) for restore, fixtures and guided placement.
func place_hero(point: Vector3) -> void:
	player.place(point)

func in_arena(pos: Vector3) -> bool:
	return Layout.inside_arena(pos)

const PLANNING_TABS := ["build", "faction", "routes", "valley", "facts", "market", "army", "explore"]
const PLANNING_STRATEGY := ["build_mode", "place", "place_near", "pave", "claim", "upgrade_building", "cancel_plan", "reorder_plan"]

func _planning_available() -> bool:
	return paused_game and boot_ok and not guide_open and not encounter_active and not risk.is_active()

func manage_available() -> bool:
	return boot_ok and not encounter_active and not risk.is_active() and (not guided_return or _planning_available())

func in_safe_zone() -> bool:
	return sim.in_safe_zone()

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
	if not in_arena(sim.hero.position) or in_safe_zone() or hp <= int(config["player"]["retreat_hp"]):
		notice = "Enter the orange arena with enough health to engage."
		return false
	if alive_count() == 0:
		notice = "Arena cleared. Practice is available by explicit choice."
		return false
	encounter_active = true
	if management_open:
		set_management(false)
	auto_melee = false
	sim.hero.target_id = -1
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
	_recover_at_hq()
	notice = reason + " Safe at HQ; cargo kept in the backpack (tap Deposit to store it)."

func take_damage(amount: int) -> bool:
	_sync_sim_inputs()
	var accepted:=HeroCombat.take_damage(sim,amount)
	_apply_sim_events()
	return accepted

## Fixture/compat entry: begin and resolve one attack immediately (the live game
## resolves at the impact tick of the sim attack pipeline).
func attack_once() -> int:
	_sync_sim_inputs()
	var hits:=HeroCombat.attack_now(sim)
	_apply_sim_events()
	return hits

## Dash command: short invulnerable burst in the movement direction (or facing).
func dash() -> bool:
	var toward:=Vector3(player.manual_intent.x,0,player.manual_intent.y)
	return bool(_run_command({"cmd":"hero","action":"dash","dir":toward})["ok"])

func selected_resources() -> Array:
	return sim.hero_work.selected(sim)

func gather_once() -> int:
	if paused_game or guided_return:
		return 0
	_sync_sim_inputs()
	var gained:=sim.hero_work.gather_once(sim)
	_apply_sim_events()
	return gained

## Fixture/compat entry: heal on the HQ pad (automatic in the live game) and run the Deposit command.
func deposit_and_recover() -> int:
	_recover_at_hq()
	var amount:=int(_run_command({"cmd":"hero","action":"deposit"}).get("amount",0))
	_apply_sim_events()
	return amount

## The HQ pad heals the hero automatically; cargo waits for the Deposit tap.
func _recover_at_hq() -> void:
	_sync_sim_inputs()
	sim.hero_work.recover(sim)
	_apply_sim_events()

## The Deposit button and key (owner, 2026-12-17: no automatic deposit at HQ or depots).
func deposit() -> bool:
	var stored:=_run_command({"cmd":"hero","action":"deposit"})
	_apply_sim_events()
	notice=stored["reason"]
	_update_hud()
	return bool(stored["ok"])

## The Deposit button shows on the HQ pad or at a depot while the backpack holds goods to store.
func _deposit_offered() -> bool:
	return (in_safe_zone() or settlement.at_depot(sim.hero.position)) and not sim.combat_active and HeroWork.depositable(sim)>0

## Turn sim facts into sound, text and effects. Views never change sim state here.
func _apply_sim_events() -> void:
	for event in sim.drain_events():
		match event["type"]:
			"paths_changed":
				_refresh_path_tiles()
			"revealed":
				var info: Array=Settlement.region_info(event["section"])
				notice="Discovered %s · %s" % [info[0],info[1]]
				var nest_here: Dictionary=sim.nests.nest_at(event["section"])
				if not nest_here.is_empty() and not nest_here["cleared"]:
					notice="Discovered %s · an infected nest (%s, %d infected). Clear it to claim this land." % [info[0],nest_here["name"],sim.nests.alive(nest_here)]
				_refresh_fog()
				_refresh_nest_views()
			"nest_engaged":
				notice="The %s attacks! Fight back (you strike on your own) or walk away." % sim.nests.nests[int(event["id"])]["name"]
			"nest_cleared":
				notice="%s cleared! The land here can now be claimed." % str(event["name"])
				sound.feedback("complete")
				_refresh_nest_views()
				_save_if_enabled()
			"worker_injured":
				notice="%s was hurt by the %s and limps home." % [sim.workers[int(event["id"])].person_name,sim.nests.nests[int(event["nest"])]["name"]]
			"cargo_lost":
				notice="%s dropped %d %s fleeing the infected." % [sim.workers[int(event["id"])].person_name,int(event["qty"]),str(event["good"])]
			"neighbor_found":
				var d: Dictionary=sim.neighbors.def(str(event["id"]))
				hud.toast.push("Found %s" % d["name"], "⚑", "village:%s" % event["id"])
				_refresh_neighbor_views()
			"request_done":
				hud.toast.push("%s: request done, +%d coins" % [sim.neighbors.def(str(event["id"]))["name"], int(event["coins"])], "✦")
			"friendship_level":
				var friend: Dictionary=sim.neighbors.def(str(event["id"]))
				hud.toast.push("%s: %s" % [friend["name"],sim.neighbors.level_name(int(event["level"]))],"●","friend:%s:%d" % [event["id"],int(event["level"])])
				_save_if_enabled()
			"neighbor_opened":
				notice = "%s is open for trade." % sim.neighbors.def(event["id"])["name"]
				_save_if_enabled()
			"wanderer_arrived":
				_admit_recruit(int(event["id"]))
				hud.toast.push("+%d newcomers today", "✦", "arrivals:%d" % sim.clock.day_index(), 1)
				if event.has("hint"):
					hud.toast.push(str(event["hint"]), "➤")
			"promoted":
				notice="%s is now a %s." % [sim.workers[int(event["id"])].person_name,str(event["tier"]).capitalize().trim_suffix("s")]
			"tier_reached":
				hud.toast.push("Reached %s" % str(event["tier"]).capitalize(), "✦")
			"winter_coming":
				hud.toast.push("Winter starts tomorrow", "❄")
			"hero_impact":
				var fired: bool=event["fired"]
				player.swing_tool()
				var effect:=_ranged_swing if fired else _swing
				_swing.visible=not fired
				_ranged_swing.visible=fired
				effect.global_position=Vector3(sim.hero.position.x,0.09,sim.hero.position.z)
				effect.rotation.y=atan2(-player.facing.x,-player.facing.z)
				_swing_time=0.18
				for hit in event["hits"]:
					field_feedback.show_value("-%d" % int(hit["damage"]),hit["position"],Color("#f2ce8a"))
				var count: int=event["hits"].size()
				if count>0:
					sound.feedback("hit")
				notice = "%s hit %d target(s)." % [str(event["kind"]).capitalize(),count] if count > 0 else "Attack missed — face the target."
			"arena_cleared":
				nest_cleared=true
				sound.feedback("complete")
				if practice_active and settlement.owned.has(Vector2i(2,0)) and not practice_reward_claimed:
					practice_reward_earned=true
				practice_active=false
				end_encounter("Arena cleared. Practice is optional; no automatic respawn.")
			"hero_hurt":
				sound.feedback("hurt")
				if int(event["lost"])>0:
					field_feedback.show_value("-%d HP" % int(event["lost"]),sim.hero.position,Color("#ff9f85"))
				notice = "Hit! -%d HP" % int(event["lost"])
			"hero_retreat":
				retreat_to_hq("Stop-loss retreat triggered.")
			"plan_started":
				_rebuild_sites()
				notice = "%s site started." % str(event["kind"]).replace("_", " ").capitalize()
				_save_if_enabled()
			"site_completed":
				_rebuild_sites()
				_rebuild_buildings()
				sound.feedback("complete")
				notice=str(event["kind"]).replace("_"," ").capitalize()+" built."
				_save_if_enabled()
			"hero_gathered":
				_resource_flash = 0.16
				_hit_ids.clear()
				for id in event["targets"]:
					_hit_ids[id] = true
				player.swing_tool()
				sound.feedback("gather")
				var changes: PackedStringArray=[]
				for kind in Inventory.KINDS:
					if event["changes"].has(kind):
						changes.append("+%d %s" % [int(event["changes"][kind]),kind.to_upper()])
				_gain_label.text = " · ".join(changes)
				_gain_label.global_position = sim.hero.position + Vector3(0, 1.25, 0)
				_gain_label.outline_size=9
				_gain_time = 0.7
				_gain_label.visible = true
				notice = "Gathered "+", ".join(changes)
			"hero_deposited":
				if int(event["healed"])>0:
					field_feedback.show_value("+%d HP" % int(event["healed"]),sim.hero.position,Color("#b6e0a2"))
				if int(event["amount"])>0:
					field_feedback.show_value("+%d STORED" % int(event["amount"]),sim.hero.position,Color("#b6e0a2"))
					sound.feedback("deposit")
					notice = "Deposited %d unit(s) into faction storage." % int(event["amount"])
					_save_if_enabled()
				elif event["full"]:
					notice = "HQ full — remaining cargo retained." if str(event.get("holder","hq"))=="hq" else "This depot is full — carry the rest to another holder."

## Fixture/compat entry: advance the hero's passive work by delta, then refresh the view text.
func _update_gather(delta: float) -> void:
	_sync_sim_inputs()
	sim.hero_work.update_gather(sim,delta)
	_apply_sim_events()
	_refresh_gather_view()

## Interaction text and node highlights derived from sim state (no state changes).
func _refresh_gather_view() -> void:
	var stall := sim.neighbors.at_post()
	if not stall.is_empty() and not guided_return:
		_highlight([])
		interaction = "Trade at %s’s stall." % sim.neighbors.def(stall)["name"]
		return
	var targets:=sim.hero_work.selected(sim)
	_highlight(targets if inventory.cargo_total() < inventory.cargo_capacity and not guided_return else [])
	if guided_return:
		interaction = "Walking to "+guide_destination+" · move to take over"
		return
	if in_safe_zone():
		interaction = "SAFE HQ · tap Deposit to store your cargo" if HeroWork.depositable(sim)>0 else "SAFE HQ · you recover here"
		return
	if settlement.at_depot(sim.hero.position):
		interaction="Depot · tap Deposit to store your cargo" if HeroWork.depositable(sim)>0 else "Depot · nothing to deposit"
		return
	if in_arena(sim.hero.position):
		interaction = "Engage to fight · leaving is safe" if alive_count() > 0 else "Arena clear · optional practice"
		return
	if inventory.cargo_total() >= inventory.cargo_capacity:
		interaction = "BACKPACK FULL · tap Deposit on the green HQ pad"
		return
	if targets.is_empty():
		interaction = "Explore wood, scrap and food clusters."
		return
	var horizontal := Vector2(sim.hero.velocity.x, sim.hero.velocity.z).length()
	if sim.hero.direction.length_squared() > 0.001 or horizontal > float(config["gather"]["stationary_speed"]):
		interaction = "%d nodes in reach · stop to gather" % targets.size()
		return
	var interval := strategy.gather_interval()
	interaction = "AUTO-GATHER %d nodes · %d%%" % [targets.size(), mini(100, int(gather_elapsed / interval * 100.0))]

## Missing-supplies icon over unsupplied houses; tier badge for supplied ones (facts, not buttons).
func _refresh_house_icons() -> void:
	if building_root==null:
		return
	for building in settlement.buildings:
		if not sim.housing.is_house(building):
			continue
		var group: Node=building_root.get_node_or_null("%s_%d_%d" % [building["kind"],building["anchor"].x,building["anchor"].y])
		if group==null:
			continue
		var hid: String=sim.housing.house_id(building)
		var supplied: bool = sim.housing.supplied(hid)
		var supply: Sprite3D=group.get_node_or_null("SupplyIcon")
		var badge: Sprite3D=group.get_node_or_null("TierIcon")
		if supply!=null:
			if supply.texture==null:
				supply.texture=load("res://assets/ui/icons/facts/missing_supplies.svg")
			supply.visible = not supplied
		if badge!=null:
			var tier_name: String=sim.housing.house_tier(building)
			badge.visible = supplied
			if badge.visible and badge.get_meta("tier","")!=tier_name:
				badge.texture=load("res://assets/ui/icons/tiers/%s.svg" % tier_name)
				badge.set_meta("tier",tier_name)

## Station fact icons: waiting for input, output full, no operator (hidden while working).
const STATION_STATE_ICONS:={"waiting_input":"waiting_for_input","output_full":"output_full","no_operator":"no_operator","stock_reached":"stock_reached"}
func _refresh_station_icons() -> void:
	if building_root==null:
		return
	for sid in sim.station_ids():
		var group: Node=building_root.get_node_or_null(sid)
		if group==null:
			continue
		var icon: Sprite3D=group.get_node_or_null("StateIcon")
		if icon==null:
			continue
		var station=sim.stations[sid]
		var key: String=STATION_STATE_ICONS.get(station.state,"")
		icon.visible=key!=""
		if icon.visible and icon.get_meta("state","")!=key:
			icon.texture=load("res://assets/ui/icons/facts/%s.svg" % key)
			icon.set_meta("state",key)

## Night as a light lerp (ambient never below 0.3 so silhouettes stay readable), winter as a cool tint.
func _update_daylight() -> void:
	if _sun==null or _environment==null:
		return
	var clock=sim.clock
	var t:=clock.tick_of_day()
	var ramp:=60.0
	var night:=0.0
	if sim.daynight.enabled:
		if t>=clock.daylight_ticks:
			night=clampf(float(t-clock.daylight_ticks)/ramp,0.0,1.0)
		elif t<int(ramp) and clock.day_index()>0:
			night=1.0-float(t)/ramp
		elif t>=clock.daylight_ticks-int(ramp):
			night=float(t-(clock.daylight_ticks-int(ramp)))/ramp
	var winter:=1.0 if clock.season()=="winter" else 0.0
	_sun.light_energy=lerpf(LookPass.SUN_ENERGY,0.12,night)
	_sun.light_color=LookPass.SUN_COLOR.lerp(Color("#cfe0f2"),winter*0.6).lerp(Color("#6f86b8"),night)
	_environment.ambient_light_energy=lerpf(LookPass.AMBIENT_ENERGY,0.3,night)
	_environment.ambient_light_color=LookPass.AMBIENT_COLOR.lerp(Color("#b9c8e0"),winter*0.5+night*0.4)
	LookPass.set_winter(winter)
	Backdrop.set_daylight(self,night,winter)

## Dirt, worn and paved tiles: one MultiMesh per tier (three draw calls however many cells).
func _refresh_path_tiles() -> void:
	var colors: Array=[Color("#8a6f4a"),Color("#7b6a58"),Color("#9a9a96")]
	if _path_layers.is_empty():
		for tier in range(3):
			var layer:=MultiMeshInstance3D.new()
			layer.name="PathTier%d" % (tier+1)
			var multimesh:=MultiMesh.new()
			multimesh.transform_format=MultiMesh.TRANSFORM_3D
			# The 2x2 m path tiles from the asset set (dirt, worn, paved); a flat box if one is missing.
			var tile: Mesh=_glb_mesh("res://assets/models/paths/path_%s.glb" % ["dirt","worn","paved"][tier])
			if tile==null:
				var mesh:=BoxMesh.new()
				mesh.size=Vector3(1.96,0.03,1.96)
				var material:=StandardMaterial3D.new()
				material.albedo_color=colors[tier]
				mesh.material=material
				tile=mesh
			multimesh.mesh=tile
			layer.multimesh=multimesh
			add_child(layer)
			_path_layers.append(layer)
	var cells: Dictionary=sim.paths.tier_cells()
	for tier in range(3):
		var picked: Array=[]
		for cell in cells:
			if int(cells[cell])==tier+1:
				picked.append(cell)
		var multimesh: MultiMesh=_path_layers[tier].multimesh
		multimesh.instance_count=picked.size()
		for i in range(picked.size()):
			var center: Vector3=settlement.cell_center(picked[i])
			multimesh.set_instance_transform(i,Transform3D(Basis(),Vector3(center.x,0.02+0.005*tier,center.z)))

## The first mesh of a static glb, with the shared palette material (view only; null if missing).
func _glb_mesh(path: String) -> Mesh:
	if not FileAccess.file_exists(path):
		return null
	var document:=GLTFDocument.new()
	var state:=GLTFState.new()
	if document.append_from_file(path,state)!=OK:
		return null
	var scene:=document.generate_scene(state)
	var found: Mesh=null
	for node in scene.find_children("*","MeshInstance3D",true,false):
		if not str(node.name).ends_with("-colonly"):
			found=(node as MeshInstance3D).mesh.duplicate()
			break
	scene.free()
	if found!=null:
		var palette: Material=load("res://assets/materials/palette.tres")
		for i in found.get_surface_count():
			found.surface_set_material(i,palette)
	return found

## A warm flat pool under every burning lamp, as wide as its gameplay radius.
func _refresh_lamp_pools() -> void:
	if building_root==null:
		return
	var wanted:={}
	for id in sim.daynight.lamp_ids():
		if bool(sim.daynight.lamps[id]["lit"]):
			wanted[id]=true
	for id in _lamp_pools.keys():
		if not wanted.has(id) or not is_instance_valid(_lamp_pools[id]):
			if is_instance_valid(_lamp_pools[id]):
				_lamp_pools[id].queue_free()
			_lamp_pools.erase(id)
	for id in wanted:
		if _lamp_pools.has(id):
			continue
		var building: Dictionary=sim.daynight.lamp_building(id)
		var access: Vector3=building["access"]
		var pool:=_disk(building_root,"LampPool_"+id,sim.daynight.lamp_radius(building),Vector3(access.x,0.05,access.z),Color(1.0,0.86,0.5,0.16))
		var mat: StandardMaterial3D=pool.material_override
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		_lamp_pools[id]=pool

## WO-21: building names only for the selected building (or in overview); region names in overview.
func _refresh_world_labels() -> void:
	var selected_worker := int(selection.get("id", -1)) if selection.get("type") == "worker" else -1
	for recruit in recruits:
		recruit.set_selected(recruit.recruit_id == selected_worker)
	var picked: Vector2i=Vector2i(-9,-9)
	if str(selection.get("type",""))=="building" and int(selection["id"])<settlement.buildings.size():
		picked=settlement.buildings[int(selection["id"])]["anchor"]
	for node in get_tree().get_nodes_in_group("world_name_labels"):
		(node as Label3D).visible=overview.active or node.get_meta("name_anchor")==picked
	for node in get_tree().get_nodes_in_group("world_overview_labels"):
		(node as Label3D).visible=overview.active and (not node.has_meta("fog_section") or settlement.is_revealed(node.get_meta("fog_section")))
	if neighbor_root!=null:
		for village in neighbor_root.get_children():
			var sign := village.get_node_or_null("Sign") as Label3D
			if sign!=null:
				sign.visible=sim.difficulty!="relaxed" or overview.active

var _touch_pass_tick:=-1000
## M2-11: what the screen has revealed so far (saved), and the tick it was last evaluated.
var ui_progress:=UiProgress.new()
var ui_teaching:=UiTeaching.new()
var _last_build_teaching_step := ""
var _progress_tick:=-1000

## Evaluate the reveal triggers about twice a second; a new bottom-bar button gets a "New: ..." toast.
## `quiet` (after a load) reveals without toasts.
func _update_ui_progress(quiet: bool=false) -> void:
	if not quiet and sim.clock.ticks-_progress_tick<5 and sim.clock.ticks>=_progress_tick:
		return
	_progress_tick=sim.clock.ticks
	var fresh:=ui_progress.update(self)
	if not fresh.is_empty() or hud.revealed==null:
		hud.apply_reveal(ui_progress.revealed)
	ui_teaching.update(self)
	if not quiet and ui_teaching.active(self) and hud.pulse_key=="" and not paused_game and not management_open:
		var key:=ui_teaching.peek_highlight()
		if key!="" and hud.tab_buttons.has(key) and hud.tab_buttons[key].visible:
			ui_teaching.mark_highlighted()
			hud.set_pulse(key)
	if not quiet:
		for key in fresh:
			if UiProgress.NAV_NAMES.has(key):
				hud.toast.push("New: %s" % UiProgress.NAV_NAMES[key],"✦","new:%s" % key)
func _update_hud() -> void:
	# Phone sizes (WO-22): re-check about once a second; rows and cards appear at runtime.
	if sim.clock.ticks-_touch_pass_tick>=10 or sim.clock.ticks<_touch_pass_tick:
		_touch_pass_tick=sim.clock.ticks
		for ui_root in [hud,faction_panel,strategy_panel,facts_panel,chains_panel,routes_panel,groups_panel,neighbor_panel,risk_panel,autonomy_panel,selection_card]:
			if ui_root!=null:
				TouchSizes.apply(ui_root,text_scale())
	_update_ui_progress()
	_refresh_world_labels()
	_update_daylight()
	_refresh_lamp_pools()
	_refresh_house_icons()
	_refresh_station_icons()
	player.set_equipment(strategy.bag,strategy.effective_weapon(),strategy.armored)
	var combat_text := "Combat: safe / not engaged"
	if guided_return:
		combat_text = "Walking safely to "+guide_destination
	elif encounter_active:
		combat_text = "Combat: %d alive · %s" % [alive_count(), "AUTO" if auto_melee else "MANUAL"]
	elif alive_count() == 0:
		combat_text = "Combat: cleared"
	hud.held_back = held_back_snapshot()
	hud.update_view(hp, int(config["player"]["max_hp"]), inventory.cargo_total(), inventory.cargo_capacity, inventory.stock_snapshot(), inventory.cargo_snapshot(), inventory.stock_total(), inventory.storage_capacity, inventory.deposited_snapshot(), config["objectives"]["first_deposit"], combat_text, interaction, notice)
	hud.update_cache(inventory.cache_snapshot(), inventory.cache_total(), inventory.cache_capacity, in_safe_zone() and not encounter_active and not paused_game)
	var offset := Rules.planar_delta(sim.hero.position,_deposit_center)
	hud.update_faction_status(faction.first_assigned, faction.living_count(), offset, in_safe_zone())
	if management_sheet != null:
		management_sheet.paused_hint = paused_game
	faction_panel.show_auto_jobs(sim.autostaff.enabled)
	faction_panel.refresh(faction,recruits,management_open and hud.management_tab=="faction",settlement,practice_reward_earned and not practice_reward_claimed,sim.job_board,sim.role_facts(),_housing_text(),sim.jobs_snapshot())
	hud.update_coins(sim.neighbors.coins, sim.neighbors.order.any(func(id): return sim.neighbors.found(id)))
	hud.update_gear("%s · %s · Ammo %d + %d · Land %d/36 · %d coins" % [strategy.bag,strategy.effective_weapon(),strategy.magazine,strategy.reserve,settlement.owned.size(),sim.neighbors.coins])
	strategy_panel.saving_line=ProductionMap.claim_saving_line(sim) if management_open and hud.management_tab=="build" else ""
	strategy_panel.refresh(strategy,settlement,hud.management_tab,management_open and (not paused_game or hud.management_tab=="build"),faction.first_assigned,_actor_points(),settlement.plans_snapshot() if management_open and hud.management_tab=="build" else ([] as Array[Dictionary]))
	hud.update_next_goal(settlement.opening_complete(faction.first_assigned),settlement.has_building("depot") or settlement.has_building("guard_post"),settlement.owned.size(),faction.first_assigned)
	var date_now:=sim.clock.describe()
	_update_goal_ribbon()
	if tracked_site>=0 and risk.site_state[tracked_site]!="open":
		tracked_site=-1
	if settlement.owned.size()>1 and risk.recovery_lock:
		hud.objective_line.text="Next · HQ → Risk → recover or repair"
	if tracked_site>=0 and not risk.is_active() and not encounter_active:
		var target:=risk.sites[tracked_site]
		var delta:=Rules.planar_delta(sim.hero.position,target)
		var direction: String=("N" if delta.z< -1.0 else ("S" if delta.z>1.0 else ""))+("W" if delta.x< -1.0 else ("E" if delta.x>1.0 else ""))
		hud.objective_line.text="%s · %s %.0fm" % [Threats.SITE_NAMES[tracked_site],direction,delta.length()]
	hud.update_clock(str(date_now["season"]), int(date_now["day_of_year"]), bool(date_now["night"]), _planning_available())
	hud.update_save_status(save_status)
	var risk_status: String="RECOVER" if risk.recovery_lock else (str(risk.active["kind"]).to_upper() if risk.is_active() else "SAFE")
	var date:=sim.clock.describe()
	hud.update_risk_status("%s D%d%s · Gate %d/100 · Healthy %d/%d · %s" % [str(date["season"]).substr(0,3).capitalize(),int(date["day_of_year"])," · NIGHT" if bool(date["night"]) else "",risk.gate_hp,faction.healthy_count(),faction.living_count(),risk_status])
	risk_panel.refresh(self,management_open and hud.management_tab=="risk" and not paused_game and not risk.is_active())
	autonomy_panel.refresh(self,management_open and hud.management_tab=="auto")
	facts_panel.refresh(self,management_open and hud.management_tab=="facts")
	chains_panel.refresh(self,management_open and hud.management_tab=="chains")
	routes_panel.refresh(self,management_open and hud.management_tab=="routes")
	route_line.update_view(sim, management_open and hud.management_tab=="routes", int(selection.get("id", -1)) if selection.get("type") == "worker" else -1, overview.active)
	groups_panel.refresh(self,management_open and hud.management_tab=="groups")
	market_panel.refresh(self, management_open and hud.management_tab == "market")
	army_panel.refresh(self, management_open and hud.management_tab == "army")
	explore_panel.refresh(self, management_open and hud.management_tab == "explore")
	var context := sim.context_snapshot()
	var stall_id: String = context["stall"]
	var stall_available := not stall_id.is_empty() and manage_available() and not management_open and not paused_game and not build_mode.active and not hud.menu.visible
	if not stall_available or _open_stall_id != stall_id:
		_open_stall_id = ""
	var stall_open := not _open_stall_id.is_empty()
	if risk.is_active():
		hud.objective_line.text="RAID · defend gate or retreat" if risk.active["kind"]=="raid" else "PATROL · fight or retreat"
	elif encounter_active:
		hud.objective_line.text="NEST · %d infected remaining" % alive_count()
	elif guided_return:
		hud.objective_line.text="Walking to "+guide_destination+" · move to cancel"
	# M2-12: the first-10-minutes steps own the goal row unless a raid, a walk or a recovery does.
	if ui_teaching.active(self) and not (risk.is_active() or encounter_active or guided_return or tracked_site>=0 or risk.recovery_lock) and hud.deposits_complete:
		hud.objective_line.text=ui_teaching.line()
		hud.update_goal_progress(ui_teaching.fraction())
	hud.update_observation(autonomy.speed,autonomy.goal,autonomy.run_elapsed,_can_accelerate())
	hud.guide_button.disabled=encounter_active or risk.is_active()
	hud.gear_line.visible=strategy.weapon=="ranged" or encounter_active or risk.is_active()
	if guide_open:
		guide.refresh(self)
	hud.update_activity(gather_elapsed/strategy.gather_interval(),interaction.begins_with("AUTO-GATHER") and not paused_game and not management_open,encounter_active or risk.is_active(),attack_cooldown)
	var map_top := mini_navigation.place(minimap_clearance())
	mini_navigation.refresh(self,not in_safe_zone() and not paused_game and not management_open and not guide_open and not risk.is_active() and not encounter_active and map_top>=hud.top_panel.offset_top+hud.top_panel.size.y+8.0)
	_update_sites_view()
	_refresh_selection()
	_refresh_route_markers()
	valley_panel.visible = management_open and hud.management_tab == "valley"
	if valley_panel.visible:
		valley_map.refresh(self)
	hud.tabs.visible = not guide_open and not encounter_active and not risk.is_active() and not build_mode.active
	hud.menu_button.disabled = guide_open or encounter_active or risk.is_active()
	var margins := SafeArea.margins(get_viewport())
	hud.set_legacy_tabs(sim.difficulty!="relaxed")
	hud.set_quiet_world(sim.difficulty=="relaxed")
	_sync_entry_discs()
	hud.position_tabs()
	var panel_top: float = hud.top_panel.offset_top + hud.top_panel.size.y + 8.0
	for p in [hud.cache_panel,strategy_panel.gear_panel,risk_panel.panel,autonomy_panel.panel,chains_panel.panel,groups_panel.panel]:
		p.offset_top = panel_top
		p.offset_bottom = -margins.w - hud.navigation_height()
	management_sheet.world_hit_area.position.y = panel_top
	management_sheet.show_view(hud.management_tab if management_open else "", margins, hud.navigation_height())
	neighbor_panel.refresh(sim.neighbors.stall_snapshot() if stall_open else {}, margins, hud.navigation_height(), panel_top)
	var segments_view:="facts" if management_open and hud.management_tab=="facts" else ""
	if segments_view!=_segments_for:
		_segments_for=segments_view
		management_sheet.set_segments(FactsPanel.MODES if segments_view=="facts" else [],facts_panel.mode)
	mobile.set_navigation_inset(hud.navigation_height())
	_update_build_ghost()
	_refresh_camp_preview()
	var site:=risk.site_index(sim.hero.position) if not risk.is_active() and not encounter_active else -1
	mobile.refresh(in_safe_zone(),in_arena(sim.hero.position) and alive_count()>0,encounter_active or risk.is_active(),auto_melee,paused_game or management_open or build_mode.active or stall_open,in_arena(sim.hero.position) and alive_count()==0,Threats.SITE_NAMES[site] if site>=0 else "",guided_return,_fetch_offered(),context["calm_nest_attack"],_deposit_offered())
	mobile.manage_button.hide()
	if manage_available() and not paused_game and not management_open and not build_mode.active and not stall_open:
		if stall_available:
			mobile.show_context("stall", "Trade")
		elif context["near_nest"]:
			mobile.show_context("clearing", "Lead clearing", false)

## A management panel is only as tall as its content (capped at the screen), so short tabs leave
## the world visible below them; long ones (the building cards) still scroll.
func _fit_panel_to_content(p: PanelContainer) -> void:
	var scroll := p.get_child(0) as ScrollContainer
	if scroll==null or scroll.get_child_count()==0:
		return
	var view_h: float=get_viewport().get_visible_rect().size.y
	var bottom: float=preload("res://scripts/ui/safe_area.gd").margins(get_viewport()).w
	var wanted: float=p.offset_top+(scroll.get_child(0) as Control).get_combined_minimum_size().y+24.0
	p.offset_bottom=-maxf(bottom,view_h-wanted)

## Goal ribbon (GDD 21): once the opening is done, the next tier and how far it is, as facts.
## Stage 0: Relaxed starts in the world; the guide stays one tap away under Menu → Help.
func wants_intro_guide() -> bool:
	return sim.difficulty != "relaxed"

## Stage 0 (B6): per good, the units the HUD chip leaves out (stock minus available()),
## split into the protected reserve and goods promised to building sites.
func held_back_snapshot() -> Dictionary:
	var held := {}
	var stock: Dictionary = inventory.stock_snapshot()
	for kind in stock:
		var total: int = int(stock[kind])
		var reserve: int = mini(total, int(inventory.reserves.get(kind, 0)))
		var sites: int = mini(total - reserve, inventory.site_reserved_total(str(kind)))
		if reserve + sites > 0:
			held[kind] = {"reserve": reserve, "sites": sites}
	return held

## Stage 0 (B2): the minimap's bottom edge goes above both the joystick ring and the
## interaction pill's slot (the pill spans the width, so the map clears it even while hidden).
func minimap_clearance() -> float:
	var m := SafeArea.margins(get_viewport())
	var joystick_top: float = 96.0 + mobile.joystick.RADIUS + m.w + mobile.joystick.bottom_inset
	var pill_top: float = -hud.interaction_pill.offset_top
	return maxf(joystick_top, pill_top) + 8.0

func _update_goal_ribbon() -> void:
	if not hud.deposits_complete or not faction.first_assigned or risk.recovery_lock:
		hud.update_goal_progress(-1.0)
		return
	var tiers: Array = sim.config["content"]["tiers"]["tiers"]
	match sim.housing.settlement_tier:
		"survivors":
			var need: int = int(tiers[1]["reached_when"]["people_in_supplied_houses"])
			var have: int = sim.housing.housed_count(1)
			hud.objective_line.text="Goal · Settlers: %d/%d people in supplied houses" % [mini(have,need),need]
			hud.update_goal_progress(float(have)/float(need))
		"settlers":
			var need2: Dictionary = tiers[2]["reached_when"]
			var settlers: int = sim.housing.housed_count(1)
			var l2: bool = sim.housing.has_supplied_house(int(need2["house_level"]))
			hud.objective_line.text="Goal · Engineers: %d/%d Settlers · supplied L2 house %s" % [mini(settlers,int(need2["settlers"])),int(need2["settlers"]),"✓" if l2 else "✗"]
			hud.update_goal_progress((float(mini(settlers,int(need2["settlers"])))/float(need2["settlers"]))*0.8+(0.2 if l2 else 0.0))
		_:
			hud.objective_line.text="Goal · keep your outpost supplied and growing"
			hud.update_goal_progress(-1.0)

## The steps toward Engineers, in order, as facts (WO-10).
func _engineers_steps() -> String:
	var steps: PackedStringArray=[]
	var stock: Dictionary=sim.inventory.stock_snapshot()
	var has_house_l2:=false
	for hid in sim.housing.house_ids():
		var hb: Dictionary=sim.housing.building_of(hid)
		if hb["kind"]=="house" and sim.housing.level_of(hb)>=2:
			has_house_l2=true
	if not has_house_l2:
		steps.append("1 Upgrade a house to L2 (needs %d tools)" % int(settlement.cost("house",2).get("tools",1)))
	if int(stock["tools"])<1 and not has_house_l2:
		if not settlement.blueprints.has("smelter"):
			steps.append("2 Tools: the smelter blueprint is sold in Ashforge (Friendly: half price)")
		else:
			steps.append("2 Tools: run the smelter + workshop yourself (stand at them) until housed Settlers do")
	if int(stock["medicine"])<1 and sim.station_ids().filter(func(k): return k.begins_with("herb_garden")).is_empty():
		steps.append("3 Medicine: build a herb garden on farmland")
	return "\n".join(steps) if not steps.is_empty() else "Keep the L2 house supplied with tools and medicine each day."

func _add_resource(parent: Node3D, kind: String, index: int, pos: Vector3) -> void:
	var id := "%s_%d" % [kind, index]
	var marker := _disk(parent, "Marker_" + id, 0.75, pos + Vector3(0, 0.06, 0), Color("#dfc26e"))
	marker.visible = false
	resource_nodes.append({"id": id, "kind": kind, "position": pos, "marker": marker})
	sim.add_resource_node(id, kind, pos)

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

## delta < 0 settles the camera at once (loads, teleports, build mode); per-frame calls ease.
func _update_camera(delta: float = -1.0) -> void:
	# Follow uses the hero's drawn (interpolated) position; the lead uses the sim velocity.
	camera_rig.step(delta, sim.hero.velocity, overview.active, overview.focus, overview.view_size())
	camera_rig.apply(camera, player.global_position)
	camera_offset = camera_rig.follow_offset(camera_rig.view_distance)
	overview.follow_size = camera_rig.follow_width()

## Free overview map (optional). The follow-cam on the hero is always the default.
func overview_unlocked() -> bool:
	return overview.unlocked(sim.clock.seconds())

## smooth: ease the camera between the follow view and the map (player input); otherwise settle at once.
func set_overview(on: bool, smooth: bool = false) -> bool:
	if on:
		if not overview_unlocked() or overview.active:
			return overview.active
		overview.enter(sim.hero.position)
		notice="Overview map · pinch, wheel or O to return to your hero."
	elif overview.active:
		overview.leave()
		notice="Following your hero."
	if not smooth:
		_update_camera()
	return overview.active

## One zoom step from a pinch, magnify gesture or wheel (factor > 1 zooms in). In follow mode it
## changes the follow distance; pushing out past the farthest distance opens the overview map,
## and pinching in past the map's smallest size comes back to the hero at the farthest distance.
func camera_zoom(factor: float) -> void:
	if factor<=0.0 or is_equal_approx(factor,1.0):
		return
	if not overview.active:
		if camera_rig.zoom(factor) and overview_unlocked():
			set_overview(true,true)
		return
	overview.zoom(factor)
	if not overview.active:
		# The map left by itself (pinched in past its minimum): ease back down to the hero.
		camera_rig.distance=camera_rig.distance_max
		notice="Following your hero."

func _ground_point(screen: Vector2) -> Variant:
	return Plane(Vector3.UP,0.0).intersects_ray(camera.project_ray_origin(screen),camera.project_ray_normal(screen))

## Pick the nearest worker, building or resource node near a ground point.
func select_at_point(point: Vector3) -> Dictionary:
	var best:={}
	var best_distance:=INF
	for worker in sim.workers:
		if worker.health_status=="dead":
			continue
		var d:=Rules.planar_delta(point,worker.position).length()
		if d<=1.0 and d<best_distance:
			best={"type":"worker","id":worker.recruit_id}
			best_distance=d
	if not best.is_empty():
		return best
	for i in range(settlement.sites.size()):
		if (settlement.sites[i]["rect"] as Rect2).grow(0.4).has_point(Vector2(point.x,point.z)):
			return {"type":"site","id":settlement.sites[i]["id"]}
	for i in range(settlement.buildings.size()):
		var rect: Rect2=settlement.buildings[i]["rect"]
		if rect.grow(0.4).has_point(Vector2(point.x,point.z)):
			return {"type":"building","id":i}
	for node in sim.resource_nodes:
		if Rules.planar_delta(point,node["position"]).length()<=1.0:
			return {"type":"node","id":node["id"]}
	return {}

func select_at_screen(screen: Vector2) -> bool:
	var hit: Variant=_ground_point(screen)
	if hit==null:
		return false
	var point: Vector3=hit
	if not paused_game and overview.active and Rules.planar_delta(point,sim.hero.position).length()<=1.5:
		set_overview(false,true)
		return true
	var picked:=select_at_point(point)
	if _pin_person>=0 and str(picked.get("type",""))=="building":
		_pin_to_building(int(picked["id"]))
		return true
	_pin_person=-1
	selection=picked
	_refresh_selection()
	return not selection.is_empty()

## Person card, [Pin to building]: the next tapped station or Camp becomes this person's workplace
## (the existing jobs/workplace command); the card goes back to the person.
func _pin_to_building(index: int) -> void:
	var who:=_pin_person
	_pin_person=-1
	selection={"type":"worker","id":who}
	if index>=0 and index<settlement.buildings.size():
		var b: Dictionary=settlement.buildings[index]
		var target:=sim.station_id(b["kind"],b["anchor"])
		if not sim.stations.has(target):
			target=settlement.holder_id("camp",b["anchor"]) if b["kind"]=="camp" else ""
		if target=="":
			notice="Only stations and Camps take a pinned person."
		else:
			notice=_run_command({"cmd":"jobs","action":"workplace","id":who,"target":target})["reason"]
	_refresh_selection()
	_update_hud()

## Plain text for a construction site; people, buildings and fields use card models (card_data.gd).
func _selection_text() -> String:
	match str(selection.get("type","")):
		"site":
			var site_id:=str(selection["id"])
			if not sim.sites.has(site_id):
				return ""
			var site=sim.sites[site_id]
			var needs: PackedStringArray=[]
			for good in site.needs:
				needs.append("%s %d/%d" % [good,int(site.delivered[good]),int(site.needs[good])])
			var sh: Dictionary=site.fact_shares()
			return "%s construction · %d%% built\nMaterials: %s\nBuilders here: %.0f · %s\n%d%% building · %d%% waiting for materials · %d%% no builder" % [str(site.kind).replace("_"," ").capitalize(),site.percent(),", ".join(needs),sim.builders_at(site),str(site.state).replace("_"," "),int(round(float(sh["building"])*100.0)),int(round(float(sh["waiting_materials"])*100.0)),int(round(float(sh["no_builder"])*100.0))]
	return ""

## The model for the selected person, building or field, {} when none (M2-07/M2-08).
func _card_model() -> Dictionary:
	match str(selection.get("type","")):
		"worker":
			return CardData.person(self,int(selection["id"]),_pin_person==int(selection["id"]))
		"building":
			var model := CardData.building(self, int(selection["id"]), _demolish_armed == int(selection["id"]))
			if paused_game and not model.is_empty():
				for button in model["buttons"]:
					if button["id"] == "demolish":
						button["disabled"] = true
			return model
		"node":
			return CardData.field(self,str(selection["id"]))
	return {}

var _demolish_armed:=-1
## Which sheet view the sheet's Numbers | Storage switch is shown for ("" = none).
var _segments_for:=""
## A person waiting for the next tapped station or Camp to be pinned to (person card, M2-08); -1 = none.
var _pin_person:=-1

func _card_action(id: String) -> void:
	if paused_game and (not _planning_available() or id not in ["pin_person", "pin_cancel", "limit_up", "limit_down", "staff_up", "staff_down", "upgrade"]):
		return
	if str(selection.get("type",""))=="worker":
		match id:
			"pin_person":
				_pin_person=int(selection["id"])
				notice="Tap a station or a Camp to pin them there."
			"pin_cancel":
				_pin_person=-1
				notice=""
		_refresh_selection()
		_update_hud()
		return
	if str(selection.get("type",""))!="building" or int(selection["id"])>=settlement.buildings.size():
		return
	var index:=int(selection["id"])
	var b: Dictionary=settlement.buildings[index]
	var sid:=sim.station_id(b["kind"],b["anchor"])
	if id!="demolish":
		_demolish_armed=-1
	var result:={"ok":false,"reason":""}
	match id:
		"upgrade":
			result=_run_command({"cmd":"strategy","action":"upgrade_building","id":"","cell":b["anchor"]})
			if result["ok"]:
				_rebuild_sites()
		"staff_up":
			result=_run_command({"cmd":"jobs","action":"staff","target":sid,"delta":1})
		"staff_down":
			result=_run_command({"cmd":"jobs","action":"staff","target":sid,"delta":-1})
		"limit_up","limit_down":
			var st=sim.stations.get(sid)
			if st!=null and not st.recipe_out.is_empty():
				var product:String=str(st.recipe_out.keys()[0])
				# Stage 1: +/- set an override starting from the limit in force (auto or not).
				# Past the top (the town's storage) + means "no limit"; - from "no limit" comes back to the top.
				var current:int=sim.job_board.effective_limit(product)
				var step:=2
				var top:int=sim.inventory.storage_capacity
				var next:int=0
				if id=="limit_up":
					next=sim.job_board.NO_LIMIT if current<0 or current+step>top else current+step
				else:
					next=top if current<0 else maxi(0,current-step)
				result=_run_command({"cmd":"jobs","action":"max_stock","good":product,"amount":next})
		"limit_auto","limit_none":
			var st_auto=sim.stations.get(sid)
			if st_auto!=null and not st_auto.recipe_out.is_empty():
				result=_run_command({"cmd":"jobs","action":"max_stock","good":str(st_auto.recipe_out.keys()[0]),"amount":-1 if id=="limit_auto" else sim.job_board.NO_LIMIT})
		"demolish":
			if _demolish_armed!=index:
				_demolish_armed=index
				var removal:=settlement.demolition_preview(b["anchor"])
				var refund: PackedStringArray=[]
				for good in removal.get("refund",{}):
					refund.append("%d %s" % [removal["refund"][good],good])
				notice="Tap Demolish again to remove · refund %s" % (", ".join(refund) if not refund.is_empty() else "nothing")
				_refresh_selection()
				return
			_demolish_armed=-1
			result=_run_command({"cmd":"strategy","action":"demolish","id":"","cell":b["anchor"]})
			if result["ok"]:
				selection={}
				_rebuild_buildings()
	notice=result["reason"] if result["reason"]!="" else notice
	if result["ok"]:
		_save_if_enabled()
	_refresh_selection()
	_update_hud()

var _armed_site = null

func _can_undo_site(site) -> bool:
	return not encounter_active and not risk.is_active() and not guide_open and sim.sites.get(site.id) == site and sim.site_removal_preview(site.id)["undo"]

func _undo_site(site) -> void:
	if _can_undo_site(site):
		_remove_selected_site(site, "cancel_site")

func _remove_selected_site(site, action: String) -> void:
	if encounter_active or risk.is_active() or guide_open:
		return
	var result := _run_command({"cmd": "strategy", "action": action, "cell": site.anchor})
	notice = result["reason"]
	if result["ok"]:
		if selection.get("type") == "site" and selection.get("id") == site.id:
			selection = {}
		_armed_site = null
		_save_if_enabled()
	_update_hud()

func _cancel_selected_site() -> void:
	if (paused_game and not _planning_available()) or selection.get("type") != "site":
		return
	var site = sim.sites.get(selection["id"])
	if site == null:
		return
	var removal := sim.site_removal_preview(site.id)
	if removal["undo"]:
		_undo_site(site)
	elif removal["ok"]:
		if _armed_site == site:
			_remove_selected_site(site, "demolish")
		else:
			_armed_site = site
			_refresh_selection()

func _refresh_selection() -> void:
	if selection_card==null:
		return
	if selection.get("type") == "site":
		var site = sim.sites.get(selection["id"])
		if site != _armed_site:
			_armed_site = null
		if site != null:
			var removal := sim.site_removal_preview(site.id)
			var caption := "Undo" if removal["undo"] else "Demolish site"
			var detail := str(removal["reason"])
			if _armed_site == site and detail.is_empty():
				caption = "Confirm demolition"
				var refund: Dictionary = removal["refund"]
				detail = "Refund · " + (_cost_line(refund) if not refund.is_empty() else "none")
			var text := _selection_text()
			selection_card.show_text(text if detail.is_empty() else text + "\n" + detail, caption, removal["ok"])
			return
	_armed_site = null
	var model:=_card_model()
	if model.is_empty():
		selection={}
	selection_card.show_card(model)
	TouchSizes.apply(selection_card,text_scale())

func _input(event: InputEvent) -> void:
	if not boot_ok or (paused_game and not _planning_available()):
		return
	# Two-finger pinch: fingers together zoom out (enters overview), apart zoom in.
	var factor:=overview.touch_event(event)
	if factor!=1.0 and player.touch_intent.length_squared()<=0.001 and not touch_attack:
		camera_zoom(factor)
	if event is InputEventMagnifyGesture:
		camera_zoom(event.factor)

func _unhandled_input(event: InputEvent) -> void:
	if not boot_ok or (paused_game and not _planning_available()) or not event is InputEventMouse:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index==MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
			camera_zoom(1.0/1.12)
		elif button.button_index==MOUSE_BUTTON_WHEEL_UP and button.pressed:
			camera_zoom(1.12)
		elif button.button_index==MOUSE_BUTTON_LEFT and build_mode.active:
			# Build mode: press on the outline and drag it, or tap the ground to move it there.
			var ground: Variant=_ground_point(button.position)
			if button.pressed:
				_press_position=button.position
				_auto_suggest_placement = false
				_build_dragged=false
				_build_drag=ground!=null and Rect2(build_ghost.position.x-build_ghost.scale.x/2.0,build_ghost.position.z-build_ghost.scale.z/2.0,build_ghost.scale.x,build_ghost.scale.z).grow(0.8).has_point(Vector2(ground.x,ground.z))
			else:
				if not _build_dragged and ground!=null and button.position.distance_to(_press_position)<10.0:
					build_tap_world(ground)
				_build_drag=false
		elif button.button_index==MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press_position=button.position
				_press_usec=Time.get_ticks_usec()
				_press_blocked=player.touch_intent.length_squared()>0.001 or overview.pinching()
			else:
				var tap:=button.position.distance_to(_press_position)<10.0 and Time.get_ticks_usec()-_press_usec<450000
				if tap and not _press_blocked:
					select_at_screen(button.position)
	elif event is InputEventMouseMotion and build_mode.active and _build_drag and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)!=0:
		var drag_ground: Variant=_ground_point(event.position)
		if drag_ground!=null:
			_build_dragged=true
			build_tap_world(drag_ground)
	elif event is InputEventMouseMotion and overview.active and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)!=0 and not overview.pinching():
		# Exact for any projection: the ground under the previous finger point moves to the new one.
		var before: Variant=_ground_point(event.position-event.relative)
		var after: Variant=_ground_point(event.position)
		if before!=null and after!=null:
			overview.pan((before as Vector3)-(after as Vector3))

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
		var distance := Rules.planar_delta(sim.hero.position, walker.global_position).length()
		if distance > 0.001 and distance <= reach and distance < best_distance:
			best = walker
			best_distance = distance
	if best == null:
		return 0
	if player.manual_intent.length_squared() <= 0.001:
		player.face(Rules.planar_delta(sim.hero.position, best.global_position))
	elif not Rules.in_arc(sim.hero.position, player.facing, best.global_position, reach, float(profile["arc"])):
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
	var route:=settlement.worker_path(sim.hero.position,_deposit_center)
	if route.is_empty() and absf(sim.hero.position.x-Layout.ARENA_CENTER.x)<=Layout.ARENA_HALF.x+1.1 and absf(sim.hero.position.z-Layout.ARENA_CENTER.z)<=Layout.ARENA_HALF.y+1.1:
		route=settlement.path(sim.hero.position,_deposit_center)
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
	# The sim hero follows return_route exactly; arrival is an empty route.
	if return_route.is_empty():
		_cancel_walk("Arrived at "+guide_destination+".")

func toggle_pause() -> void:
	if guide_open:
		return
	paused_game = not paused_game
	if paused_game:
		_stop_observation("Paused.", false)
		if management_open and (not _planning_available() or hud.management_tab not in PLANNING_TABS):
			set_management(false)
		mobile.cancel()
	player.set_physics_process(not paused_game)
	notice = "" if paused_game else "Resumed."
	hud.set_paused_state(paused_game)
	if paused_game and encounter_active:
		end_encounter("Paused — combat disengaged safely.")
	if paused_game:
		_save_if_enabled()
	_update_hud()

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
		"cache", "recover":
			amount = int(_run_command({"cmd":"cache","action":action,"kind":kind})["moved"])
		"discard":
			var dialog := ConfirmationDialog.new()
			dialog.title = "Discard surplus?"
			dialog.dialog_text = "Permanently discard up to 10 " + kind + " from " + source + "? Protected reserve stays."
			add_child(dialog)
			dialog.confirmed.connect(func():
				if in_safe_zone() and not encounter_active and not risk.is_active() and not paused_game:
					var removed := int(_run_command({"cmd":"cache","action":"discard","kind":kind,"source":source})["moved"])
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
	mat.albedo_color = Pal.snap(color) if color.a >= 0.99 else color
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
	mat.albedo_color = Pal.snap(color) if color.a >= 0.99 else color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	visual.material_override = mat
	parent.add_child(visual)
	return visual

func _label(caption: String, pos: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = caption
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test=true
	label.font_size = 42
	label.outline_size=8
	label.pixel_size = 0.011
	label.modulate = color
	add_child(label)

func _spawn_recruit(id: int) -> void:
	var recruit := Recruit.new()
	recruit.name = "Recruit%d" % id
	recruit.bind(sim.workers[id] if id<sim.workers.size() else sim.add_worker(id))
	recruit_root.add_child(recruit)
	recruits.append(recruit)

## Facts only: beds, population cap, supplies and tier. No auto-fix buttons.
func _housing_text() -> String:
	var h=sim.housing
	var lines: PackedStringArray=["Settlement tier: %s · people %d · beds %d · population cap %d · wanderers so far %d" % [h.settlement_tier.capitalize(),faction.living_count(),h.total_beds(),h.population_cap(),h.wanderers_total]]
	for id in h.house_ids():
		var building: Dictionary=h.building_of(id)
		var need: Dictionary=h.daily_need(building)
		var parts: PackedStringArray=[]
		for good in need:
			parts.append("%s %d/%d" % [good,h.supply_count(id,good),h.buffer_cap(building,good)])
		lines.append("%s L%d · %d/%d beds · %s · %s" % [str(building["kind"]).capitalize(),h.level_of(building),h.residents_of(id).size(),h.beds_of(building),"supplied" if h.supplied(id) else "missing supplies · no newcomers or promotions here until supplied",", ".join(parts)])
	return "\n".join(lines)

func _sync_sim_inputs() -> void:
	sim.combat_active=encounter_active
	sim.hero.auto_attack=auto_melee
	sim.hero.attack_held=Input.is_action_pressed("attack") or touch_attack

## Run a model command through the single sim entry point, then let views catch up.
func _run_command(command: Dictionary) -> Dictionary:
	_sync_sim_inputs()
	var result:=sim.apply(command)
	for event in result["events"]:
		match event["type"]:
			"worker_admitted":
				_admit_recruit(int(event["id"]))
			"buildings_changed":
				_rebuild_buildings()
			"building_placed":
				_spawn_building(settlement.buildings[int(event["index"])])
			"site_placed":
				_rebuild_sites()
				var site = sim.sites.get(event["id"])
				if site != null and _can_undo_site(site):
					hud.toast.push_action("%s placed" % str(site.kind).replace("_", " ").capitalize(), "Undo",
						_undo_site.bind(site), _can_undo_site.bind(site))
			"site_cancelled", "plan_changed":
				_rebuild_sites()
			"section_claimed":
				_spawn_section(event["cell"])
				_spawn_region_resources(event["cell"])
	for recruit in recruits:
		recruit._sync()
	return result

func faction_command(action: String, id: int, value: String, quantity: int) -> bool:
	var planning_action := action in ["look", "role_delta", "balance", "auto_split", "assign", "pin", "auto_jobs"]
	if encounter_active or risk.is_active() or (paused_game and (not _planning_available() or not planning_action)):
		faction.last_result = "That action is unavailable right now."
		return false
	var success := false
	if action=="look":
		if id>=0 and id<recruits.size():
			_facts_focus(sim.workers[id].position)
			selection={"type":"worker","id":id}
			_refresh_selection()
		return true
	if action=="role_delta":
		# M1-12: the People sheet's - / + send the M1-02 count command (id is +1 or -1).
		var counted:=_run_command({"cmd":"jobs","action":"count","job":value,"delta":1 if id>0 else -1})
		notice=str(counted["reason"])
		if counted["ok"]:
			_save_if_enabled()
		return counted["ok"]
	if action=="balance" or action=="auto_split":
		var balanced:=_run_command({"cmd":"jobs","action":"balance"})
		notice=str(balanced["reason"])
		if balanced["ok"]:
			_save_if_enabled()
		return balanced["ok"]
	if action=="auto_jobs":
		var switched:=_run_command({"cmd":"jobs","action":"auto","value":not sim.autostaff.enabled})
		notice=str(switched.get("reason",""))
		if switched["ok"]:
			_save_if_enabled()
		return switched["ok"]
	if action=="pin":
		var pinned:=_run_command({"cmd":"jobs","action":"workplace","id":id,"target":value})
		notice=str(pinned["reason"])
		if pinned["ok"]:
			_save_if_enabled()
		return pinned["ok"]
	if action=="practice_reward":
		if practice_reward_earned and not practice_reward_claimed and inventory.transact({},{"wood":8}):
			practice_reward_claimed=true
			faction.last_result="Training reward: +8 wood (one time)."
			success=true
		else:
			faction.last_result="No unclaimed reward or storage full."
	else:
		var result:=_run_command({"cmd":"faction","action":action,"id":id,"value":value,"quantity":quantity})
		success=result["ok"]
	notice = faction.last_result
	if success:
		_save_if_enabled()
	return success

func _separate_walkers(delta: float) -> void:
	sim.separate_enemies(delta)
	for walker in walkers:
		walker._sync()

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
			var strip := _box(paths,"Trail%d" % index,Vector3(0.76,0.009,offset.length()),(a+b)*0.5+Vector3(0,0.045,0),Pal.color("concrete_light_dk"))
			strip.rotation.y = atan2(offset.x,offset.z)
			index += 1
	# Non-solid decorative crates/low crops mark the resource types without blocking routes.
	for i in range(3):
		_box(paths,"FarmRow%d" % i,Vector3(2.8,0.04,0.4),Vector3(-9.65,0.024,-7.2-i*0.55),Color("#a38b54"))
		_box(paths,"ScrapCrate%d" % i,Vector3(0.55,0.4,0.55),Vector3(10+i*1.1,0.2,-2.2),Color("#636b65"))

## Stage 0 (B3): the goal row stays one line; the step list lives in the goal card.
func goal_card_text() -> String:
	var text: String = hud.objective_line.text
	# Only under the Engineers goal itself, not under a walk, site or raid line that replaced it.
	if text.begins_with("Goal · Engineers"):
		text += "\n\n" + _engineers_steps()
	return text

func _show_goal_card() -> void:
	var card := AcceptDialog.new()
	card.title = "Goal"
	card.dialog_text = goal_card_text()
	card.dialog_autowrap = true
	add_child(card)
	card.confirmed.connect(card.queue_free)
	card.canceled.connect(card.queue_free)
	card.popup_centered_clamped(Vector2i(380, 160), 0.85)

func _open_management_tab(key: String) -> void:
	if key in ["risk", "cache", "auto"] and sim.difficulty == "relaxed":
		return
	if management_open and hud.management_tab == key:
		set_management(false)
	else:
		if key == "build" and ui_teaching.active(self):
			var step_id := str(ui_teaching.current().get("id", ""))
			if step_id != _last_build_teaching_step:
				_last_build_teaching_step = step_id
				strategy_panel.focus_building("house" if step_id == "house_well" else step_id)
		set_management(true, key)

func _menu_command(action: String) -> void:
	match action:
		"resume":
			if paused_game:
				toggle_pause()
			elif management_open:
				set_management(false)
		"save":
			if not save_blocked:
				save_checkpoint(save_path)
	_update_hud()

func set_management(value: bool, tab: String = "faction") -> void:
	if guide_open and value:
		return
	if value and paused_game and (not _planning_available() or tab not in PLANNING_TABS):
		return
	if value and build_mode!=null and build_mode.active:
		cancel_build_mode()
	if value and autonomy.speed>1:
		_stop_observation("Management opened.",false)
	management_open = value and manage_available()
	if management_open:
		hud.management_tab = tab
	hud.set_management(management_open)
	player.input_locked = management_open
	mobile.cancel()
	_update_hud()

# --- Phase 3 build mode ---------------------------------------------------------------
## Open build mode for a building: grid over owned land, a ghost on the nearest free spot,
## the bottom bar. Nothing is placed or paid until confirm_build_mode().
func begin_build_mode(kind: String) -> bool:
	if not manage_available() or guide_open:
		notice = "Build mode is unavailable here."
		return false
	if settlement.kind_size(kind)==Vector2i.ZERO:
		notice="Unknown building."
		return false
	set_management(false)
	build_mode.active=true
	build_mode.kind=kind
	build_mode.rotated=false
	_placement.begin(sim, kind, false)
	_auto_suggest_placement = kind != "camp"
	var suggestion := Placement.starting_spot(sim, kind, false, _actor_points())
	var start: Vector2i = suggestion.get("cell", settlement.cell_at(sim.hero.position))
	player.input_locked=true
	mobile.cancel()
	_refresh_build_grid()
	build_grid.show()
	Backdrop.set_grid_visible(self,true)
	move_build_ghost(start, suggestion.get("preview", {}))
	notice="Build mode · drag the outline or tap the ground, then Place."
	if overview_unlocked() and not overview.active:
		overview.enter(build_ghost.position)
	if overview.active:
		# Fit the owned land's width (plus a margin) so 2 m cells are big enough to tap.
		var xs: Array=settlement.owned.keys().map(func(sec): return sec.x)
		var span:=int(xs.max())-int(xs.min())+1
		_overview_size_before=overview.size
		overview.size=clampf(float(span)*16.0+4.0,float(config["camera"]["overview_min_size"]),float(config["camera"]["overview_max_size"]))
		overview.focus=Vector3(build_ghost.position.x,0.0,build_ghost.position.z)
	_update_camera()
	_update_hud()
	return true

## Move the ghost to an anchor cell and judge it with the real placement check.
func move_build_ghost(cell: Vector2i, preview: Dictionary = {}) -> void:
	if not build_mode.active:
		return
	var new_anchor := build_mode.anchor != cell
	build_mode.anchor=cell
	var kind: String=build_mode.kind
	var cells:=settlement.footprint(kind,cell,build_mode.rotated)
	var check := preview
	if check.is_empty():
		check = settlement.preview(kind, cell, build_mode.rotated, _actor_points(), true) if settlement.valid_cell(cell) else {"ok": false, "reason": "Outside the map."}
	if new_anchor or _placement.rotated != build_mode.rotated or _placement.current.is_empty():
		if _placement.rotated != build_mode.rotated:
			_placement.begin(sim, kind, build_mode.rotated)
		_placement.target(cell, check)
		_placement_arrow.hide()
	_camp_preview_door = check.get("access", Vector3.INF) if kind == "camp" else Vector3.INF
	_camp_preview_revision = -1
	_refresh_camp_preview()
	build_mode.valid=bool(check["ok"])
	build_mode.reason=str(check.get("reason",""))
	if build_mode.valid and not settlement.opening_complete(faction.first_assigned):
		build_mode.valid=false
		build_mode.reason="First deliver wood and scrap yourself and assign a recruit (see the goal)."
	var funded := settlement.can_fund(kind)
	var all_valid:=cells.all(func(c): return settlement.valid_cell(c))
	if not cells.is_empty() and all_valid:
		var rect:=settlement.building_rect(cells)
		var center:=rect.get_center()
		build_ghost.position=Vector3(center.x,0.28,center.y)
		build_ghost.scale=Vector3(rect.size.x,0.5,rect.size.y)
	build_ghost.visible=true
	var mat: StandardMaterial3D=build_ghost.material_override
	mat.albedo_color=Color(0.4,0.9,0.55,0.42) if funded else Color(0.9,0.76,0.38,0.42)
	if not build_mode.valid:
		mat.albedo_color=Color(0.9,0.35,0.22,0.46)
	var size:=settlement.kind_size(kind)
	build_mode.show_state(kind.replace("_"," ").capitalize(),_cost_line(settlement.cost(kind)),size.x!=size.y,funded)
	if overview.active:
		overview.focus=Vector3(build_ghost.position.x,0.0,build_ghost.position.z)

func _create_camp_preview_ring() -> MeshInstance3D:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in range(97):
		var angle := TAU * float(index) / 96.0
		var point := Vector3(cos(angle), 0, sin(angle))
		mesh.surface_add_vertex(point)
		mesh.surface_add_vertex(point * 0.988)
	mesh.surface_end()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color("#e8c681bc")
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	ring.hide()
	return ring

func _refresh_camp_preview() -> void:
	var visible_now := build_mode.active and _camp_preview_door.is_finite()
	_camp_preview_ring.visible = visible_now
	if not visible_now:
		build_mode.show_camp_reach({})
		return
	if _camp_preview_revision == sim.fields.revision:
		return
	_camp_preview_revision = sim.fields.revision
	var reach := Placement.camp_reach(sim, _camp_preview_door)
	var radius := float(reach["radius"])
	_camp_preview_ring.position = _camp_preview_door + Vector3.UP * 0.08
	_camp_preview_ring.scale = Vector3(radius, 1, radius)
	build_mode.show_camp_reach(reach["contents"])

func _create_placement_arrow() -> MeshInstance3D:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in [Vector3(-0.38, 0, 0), Vector3(0.38, 0, 0), Vector3(0, 0, 0.65),
		Vector3(-0.12, 0, -0.53), Vector3(0.12, 0, -0.53), Vector3(-0.12, 0, 0),
		Vector3(-0.12, 0, 0), Vector3(0.12, 0, -0.53), Vector3(0.12, 0, 0)]:
		mesh.surface_add_vertex(point)
	mesh.surface_end()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color("#a9c993")
	var arrow := MeshInstance3D.new()
	arrow.mesh = mesh
	arrow.material_override = material
	arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(arrow)
	arrow.hide()
	return arrow

func _update_placement_guidance() -> void:
	var actors := _actor_points()
	_placement.advance(actors)
	if _auto_suggest_placement and _placement.finished:
		_auto_suggest_placement = false
		if not _placement.better.is_empty():
			var cell: Vector2i = _placement.better["cell"]
			var preview := settlement.preview(build_mode.kind, cell, build_mode.rotated, actors, true)
			if preview["ok"]:
				move_build_ghost(cell, preview)
	var current := _placement.current
	var better := _placement.better
	var spot := build_ghost.position
	var hud_bottom := hud.top_panel.get_global_rect().end.y
	if camera.is_position_behind(spot):
		build_mode.trip_tag.hide()
	else:
		build_mode.show_trip(current, better, _placement.finished, camera.unproject_position(spot + Vector3.UP * 0.5), hud_bottom)
	var improves := _placement.finished and current.has("total") and is_finite(current["total"]) and not better.is_empty() and float(current["total"]) - float(better["total"]) >= 4.0
	_placement_arrow.visible = improves
	if improves:
		var center: Vector2 = better["rect"].get_center()
		var direction := Rules.planar_delta(spot, Vector3(center.x, 0, center.y))
		var offset := minf(direction.length() * 0.5, maxf(build_ghost.scale.x, build_ghost.scale.z) * 0.5 + 0.45)
		_placement_arrow.position = Vector3(spot.x, 0.12, spot.z) + direction.normalized() * offset
		_placement_arrow.rotation.y = atan2(direction.x, direction.z)

func rotate_build_ghost() -> void:
	if build_mode.active:
		_auto_suggest_placement = false
		build_mode.rotated=not build_mode.rotated
		move_build_ghost(build_mode.anchor)

## Place the site where the ghost is (the normal place command validates again and pays).
func confirm_build_mode() -> bool:
	_auto_suggest_placement = false
	if not build_mode.active:
		return false
	if not build_mode.valid:
		notice=build_mode.reason
		return false
	var placed:=strategy_command("place",build_mode.kind,build_mode.anchor,build_mode.rotated)
	if placed:
		var said:=notice
		cancel_build_mode()
		notice=said
	else:
		move_build_ghost(build_mode.anchor)
	return placed

func cancel_build_mode() -> void:
	build_mode.active=false
	build_mode.hide_bar()
	_auto_suggest_placement = false
	_placement_arrow.hide()
	_camp_preview_ring.hide()
	_camp_preview_door = Vector3.INF
	build_ghost.hide()
	build_grid.hide()
	Backdrop.set_grid_visible(self,false)
	_build_drag=false
	player.input_locked=management_open
	if overview.active:
		overview.leave()
	if _overview_size_before>0.0:
		overview.size=_overview_size_before
		_overview_size_before=-1.0
	_update_camera()
	_update_hud()

## A tap (or drag) on the ground: centre the footprint on the touched cell.
func build_tap_world(point: Vector3) -> void:
	if not build_mode.active:
		return
	var cell:=settlement.cell_at(point)
	if cell.x<0:
		return
	var size:=settlement.kind_size(build_mode.kind)
	if build_mode.rotated:
		size=Vector2i(size.y,size.x)
	move_build_ghost(cell-Vector2i((size.x-1)/2,(size.y-1)/2))

func _build_command(action: String) -> void:
	match action:
		"rotate":
			rotate_build_ghost()
		"cancel":
			cancel_build_mode()
		"place":
			confirm_build_mode()
		"nearest":
			_auto_suggest_placement = build_mode.kind != "camp"
			var suggestion := Placement.starting_spot(sim, build_mode.kind, build_mode.rotated, _actor_points())
			if suggestion.is_empty():
				notice = "No free spot for this building in your land."
			else:
				move_build_ghost(suggestion["cell"], suggestion["preview"])
	_update_hud()

## Tint every cell of owned land: free (green), blocked by a building, protected area or a
## tree/pile (red). One draw call.
func _refresh_build_grid() -> void:
	var tiles: Array=[]
	for section in settlement.owned:
		for x in range(8):
			for y in range(8):
				var c:=Vector2i(section.x*8+x,section.y*8+y)
				var blocked:=settlement.reserved.has(c) or settlement.occupied.has(c) or settlement.node_cells.has(c)
				for site in settlement.sites:
					if site["cells"].has(c):
						blocked=true
				tiles.append([settlement.cell_center(c),blocked])
	var multi: MultiMesh=build_grid.multimesh
	multi.instance_count=tiles.size()
	for i in range(tiles.size()):
		multi.set_instance_transform(i,Transform3D(Basis(),tiles[i][0]+Vector3(0,0.06,0)))
		multi.set_instance_color(i,Color(0.86,0.32,0.24,0.30) if tiles[i][1] else Color(0.55,0.95,0.6,0.22))

func _affordable_now(cost: Dictionary) -> bool:
	for kind in cost:
		if inventory.available(kind)<int(cost[kind]):
			return false
	return true

static func _cost_line(cost: Dictionary) -> String:
	var parts: PackedStringArray=[]
	for kind in cost:
		parts.append("%d %s" % [int(cost[kind]),kind])
	return " + ".join(parts)

## Where the hero stands to gather a kind (tests, guide): beside the nearest live node to HQ.
## The starting clusters keep their v0.20 standing spots.
func gather_spot(kind: String) -> Vector3:
	var legacy:={"wood":Vector3(-9.65,0.8,3.2),"scrap":Vector3(11.35,0.8,0.2),"food":Vector3(-9.65,0.8,-4.8)}
	var ranked:=[]
	for id in sim.fields.order:
		var node: Dictionary=sim.fields.nodes[id]
		if node["kind"]!=kind or int(node["units"])<=0:
			continue
		ranked.append([Vector2(node["point"].x-Layout.HQ_PAD.x,node["point"].z-Layout.HQ_PAD.z).length(),id])
	ranked.sort_custom(func(a,b): return a[0]<b[0])
	# Test helper: the nearest spot where the hero really gathers this kind (not in a safe zone,
	# on a depot pad or in the arena, and within reach of a live node of that kind).
	var saved: Vector3=sim.hero.position
	var found:=Vector3.INF
	for entry in ranked:
		var at: Vector3=sim.fields.nodes[entry[1]]["point"]
		var stand: Vector3=sim.fields.stand_point(entry[1])
		for candidate in [legacy[kind] if stand==settlement.GOALS[kind] else Vector3(stand.x+0.55,0.8,stand.z),Vector3(at.x+1.0,0.8,at.z),Vector3(at.x-1.0,0.8,at.z),Vector3(at.x,0.8,at.z+1.0),Vector3(at.x,0.8,at.z-1.0)]:
			sim.hero.teleport(candidate)
			if not sim.hero_work.gather_blocked(sim) and sim.hero_work.selected(sim).any(func(t): return t["kind"]==kind):
				found=candidate
				break
		if found!=Vector3.INF:
			break
	sim.hero.teleport(saved)
	return found if found!=Vector3.INF else legacy[kind]

## The "Take for stations" button shows at HQ or a warehouse while a station is short of a good
## that storage can spare (Phase 3, economy fix E4).
func _fetch_offered() -> bool:
	if not (in_safe_zone() or settlement.at_depot(sim.hero.position)) or sim.station_ids().is_empty():
		return false
	if sim.inventory.cargo_total() >= sim.inventory.cargo_capacity:
		return false
	var want: Dictionary=HeroWork.station_shortfall(sim)
	for good in want:
		if sim.inventory.available(good)>0:
			return true
	return false

func _close_stall() -> void:
	_open_stall_id = ""
	_update_hud()

func _mobile_command(action: String) -> void:
	if paused_game:
		return
	match action:
		"stall":
			var id := sim.neighbors.at_post()
			if not id.is_empty() and manage_available() and not management_open and not build_mode.active:
				_open_stall_id = id
				mobile.cancel()
		"deposit":
			deposit()
		"fetch":
			var fetched:=_run_command({"cmd":"hero","action":"fetch"})
			notice=fetched["reason"]
			_update_hud()
		"site":
			var index:=risk.site_index(sim.hero.position)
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
			# Retreat exists only in a fight or an active risk; outside them nothing walks the hero.
			if encounter_active or risk.is_active():
				start_guided_return()
			elif guided_return:
				_cancel_walk("Walk stopped. Move with the thumbstick.")
		"manage":
			set_management(true)
		"dash":
			dash()
	_update_hud()

## "Balance for me" (Phase 3): a suggested split of healthy, non-guard people into jobs.
func _actor_points() -> Array:
	_sync_sim_inputs()
	return sim.actor_points()

func strategy_command(action: String,id: String,cell: Vector2i=Vector2i.ZERO,rotated: bool=false) -> bool:
	if paused_game and (not _planning_available() or action not in PLANNING_STRATEGY):
		notice = "Resume for this action."
		return false
	if action=="build_mode":
		return begin_build_mode(id)
	if action=="place_near":
		# The one-tap build card: the nearest free spot to HQ in owned land.
		var found:=settlement.nearest_valid_cell(id,Layout.HQ_PAD,_actor_points())
		if found.x<0:
			notice="No free spot for %s in your land. Claim more land or clear space." % id.replace("_"," ")
			return false
		action="place"
		cell=found
	var hq_only: bool=action in ["upgrade","equip","craft","store_ammo","retrieve_ammo","hero_pack"]
	if (hq_only and not in_safe_zone()) or encounter_active or risk.is_active():
		notice="Manage gear at HQ." if hq_only else "Unavailable while fighting."
		return false
	var result:=_run_command({"cmd":"strategy","action":action,"id":id,"cell":cell,"rotated":rotated})
	var success: bool=result["ok"]
	notice=result["reason"]
	if success:
		player.move_speed=strategy.movement_speed()
		_update_guard_rings()
		sound.feedback("complete")
		_refresh_perimeter()
		_save_if_enabled()
	_update_hud()
	return success

## Placeholder visuals only (Phase 2 owner directive): a coloured box per building kind.
const BUILDING_LOOK:={
	"depot":{"height":1.5,"color":Color("#798d75")},"workshop":{"height":2.2,"color":Color("#526b68")},"guard_post":{"height":2.8,"color":Color("#b79b64")},
	"ammo_bench":{"height":1.0,"color":Color("#5d6a73")},"sawmill":{"height":2.0,"color":Color("#8a6b4a")},"kiln":{"height":2.0,"color":Color("#9a5a46")},
	"smelter":{"height":2.4,"color":Color("#6c6270")},"herb_garden":{"height":0.8,"color":Color("#5e8a5a")},"farm":{"height":0.7,"color":Color("#9a9a52")},
	"electronics_lab":{"height":2.2,"color":Color("#4f6f8a")},"well":{"height":1.0,"color":Color("#4f7f9a")},
	"camp":{"height":1.4,"color":Color("#7a5a3a")},
	"quarry":{"height":1.2,"color":Color("#8a7f70")},"flax_field":{"height":0.6,"color":Color("#7fa05a")},"loom":{"height":2.0,"color":Color("#b9a27a")},
	"bakery":{"height":2.0,"color":Color("#b07a45")},"gunsmith":{"height":2.2,"color":Color("#55585e")},"brickworks":{"height":2.2,"color":Color("#a0523c")},
	"tailor":{"height":2.0,"color":Color("#7a6a8a")},"barracks":{"height":2.6,"color":Color("#6b7a4a")},"armoury":{"height":2.4,"color":Color("#5a5f52")},
	"shelter":{"height":1.4,"color":Color("#8a7a62")},"house":{"height":2.0,"color":Color("#a08a6a")},"lamp_post":{"height":2.4,"color":Color("#d8c070")},
	"_default":{"height":2.0,"color":Color("#888888")}}

## Footprint in cells from content (models are authored for this many 2 m cells).
func _building_cells(kind: String) -> Vector2i:
	var size: Variant=Content.building(config["content"],kind).get("size",[1,1]) if config.has("content") else [1,1]
	return Vector2i(int(size[0]),int(size[1])) if size is Array and size.size()==2 else Vector2i.ONE

## Spin station parts while they work; re-spawn a building view when its level changed (upgrade finished).
func _animate_buildings(delta: float) -> void:
	if building_models.is_empty():
		return
	var working: Dictionary={}
	for id in sim.station_ids():
		var station=sim.stations[id]
		working[station.anchor]=station.state=="working"
	for model in building_models:
		if not is_instance_valid(model):
			continue
		var anchor: Vector2i=model.get_meta("anchor",Vector2i(-999,-999))
		var index:=settlement.building_at_anchor(anchor)
		if index>=0 and int(settlement.buildings[index].get("level",1))!=model.level:
			_rebuild_buildings()
			return
		model.animate(delta,working.get(anchor,false))

## Roof/accent colour by building role, per ASSET_BRIEF §2.2 (production rust, storage blue-grey, housing red,
## military olive, infrastructure cream).
func _roof_color(kind: String) -> Color:
	var role: String=str(Content.building(config["content"],kind).get("role","")) if config.has("content") else ""
	match role:
		"station": return Pal.color("rust")
		"holder", "camp": return Pal.color("storage_bluegrey")
		"house": return Pal.color("housing_red")
		"post", "barracks", "armoury": return Pal.color("military_olive")
		"lamp": return Pal.color("cream")
		"market": return Pal.color("rust")
	return Pal.color("concrete_dark")

func _spawn_building(item: Dictionary) -> void:
	var rect: Rect2=item["rect"]
	var center:=rect.get_center()
	var kind: String=item["kind"]
	var look: Dictionary=BUILDING_LOOK.get(kind,BUILDING_LOOK["_default"])
	var height: float=look["height"]
	var color: Color=look["color"]
	var name_id: String="%s_%d_%d" % [kind,item["anchor"].x,item["anchor"].y]
	var group:=Node3D.new()
	group.name=name_id
	building_root.add_child(group)
	var body:=_box(group,name_id,Vector3(rect.size.x,height,rect.size.y),Vector3(center.x,height/2,center.y),color,true)
	var model:=BuildingModel.create(group,kind,int(item.get("level",1)),rect,item["access"],_building_cells(kind))
	if model==null:
		_box(group,name_id+"Roof",Vector3(rect.size.x+0.1,0.17,rect.size.y+0.1),Vector3(center.x,height+0.085,center.y),_roof_color(kind))
		Art.building(group,kind,rect,height)
	else:
		# The model replaces the placeholder look; the box keeps collision and stays invisible.
		for child in body.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).visible=false
		model.set_meta("anchor",item["anchor"])
		height=maxf(height,model.height)
		building_models.append(model)
	var entry: Vector3=item["access"]
	var entry_disc := _disk(group,name_id+"Entry",0.8,entry+Vector3(0,0.065,0),Color("#78a17d"))
	# Stage 0: door discs are a placement aid, shown only while building.
	entry_disc.add_to_group("building_entry_discs")
	entry_disc.visible = build_mode != null and build_mode.active
	var label:=Label3D.new()
	label.text=kind.replace("_"," ").capitalize()
	label.set_meta("name_anchor",item["anchor"])
	label.add_to_group("world_name_labels")
	label.position=Vector3(center.x,height+0.4,center.y)
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test=true
	label.font_size=36
	label.pixel_size=0.01
	label.modulate=Color("#f5e4b5")
	group.add_child(label)
	if sim.housing.is_house(item):
		# Facts over a house: a missing-supplies icon and, once earned, the tier badge (icons from the asset set).
		for icon_name in ["SupplyIcon","TierIcon"]:
			var icon:=Sprite3D.new()
			icon.name=icon_name
			icon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			icon.no_depth_test=true
			icon.pixel_size=0.012
			icon.position=Vector3(center.x,height+1.3,center.y)
			icon.visible=false
			group.add_child(icon)
	if sim.stations.has(name_id) or settlement.spec(kind).has("station"):
		# The station's fact state in the world (GDD 5.3): an icon only while it is NOT working,
		# so a glance over the outpost shows every bottleneck.
		var state_icon:=Sprite3D.new()
		state_icon.name="StateIcon"
		state_icon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		state_icon.no_depth_test=true
		state_icon.pixel_size=0.013
		state_icon.position=Vector3(center.x,height+1.25,center.y)
		state_icon.visible=false
		group.add_child(state_icon)
	if kind=="guard_post":
		var ring:=_disk(group,name_id+"Coverage",1,entry+Vector3(0,0.04,0),Color(0.86,0.71,0.34,0.12))
		var mat: StandardMaterial3D=ring.material_override
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		ring.set_meta("post",settlement.post_key(item["anchor"]))
		guard_rings.append(ring)
		_update_guard_rings()

## Ghost footprints for construction sites: a translucent box that rises with build progress.
func _rebuild_sites() -> void:
	for child in site_root.get_children():
		site_root.remove_child(child)
		child.queue_free()
	_site_views.clear()
	for item in settlement.sites:
		var rect: Rect2=item["rect"]
		var center:=rect.get_center()
		var group:=Node3D.new()
		group.name=item["id"]
		site_root.add_child(group)
		_box(group,"Footprint",Vector3(rect.size.x,0.08,rect.size.y),Vector3(center.x,0.05,center.y),Color(0.9,0.76,0.38,0.5))
		if not item.get("upgrade",false):
			# Construction-frame model (scaffold + partial structure) when the art pipeline provides one.
			BuildingModel.create(group,str(item["kind"]),0,rect,item.get("access",Vector3(center.x,0,rect.end.y)),_building_cells(str(item["kind"])))
		var frame:=_box(group,"Rising",Vector3(rect.size.x*0.9,1.0,rect.size.y*0.9),Vector3(center.x,0.0,center.y),Color(0.82,0.66,0.34,0.45))
		var label:=Label3D.new()
		label.position=Vector3(center.x,2.2,center.y)
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test=true
		label.font_size=34
		label.pixel_size=0.01
		label.outline_size=8
		label.modulate=Color("#f5e4b5")
		group.add_child(label)
		_site_views[item["id"]]={"rising":frame,"label":label}
	_add_plan_views()
	_update_sites_view()

func _add_plan_views() -> void:
	var plans := settlement.plans_snapshot()
	if plans.is_empty():
		return
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color("#a9b89580")
	for item in plans:
		var rect: Rect2 = item["rect"]
		var center := rect.get_center()
		var kind: String = item["kind"]
		var group := Node3D.new()
		group.name = "Plan_" + str(item["id"])
		site_root.add_child(group)
		var model := BuildingModel.create(group, kind, 1, rect, Vector3(center.x, 0, rect.end.y), _building_cells(kind))
		var height: float = BUILDING_LOOK.get(kind, BUILDING_LOOK["_default"])["height"]
		if model == null:
			_box(group, "Footprint", Vector3(rect.size.x, height, rect.size.y), Vector3(center.x, height / 2, center.y), tint.albedo_color)
			Art.building(group, kind, rect, height)
		else:
			height = maxf(height, model.height)
		for mesh in group.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = tint
		var icon := Sprite3D.new()
		icon.texture = preload("res://assets/look/icons/hourglass.svg")
		icon.position = Vector3(center.x, height + 0.5, center.y)
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.pixel_size = 0.025
		icon.no_depth_test = true
		group.add_child(icon)

func _update_sites_view() -> void:
	for id in _site_views:
		if not sim.sites.has(id):
			continue
		var site=sim.sites[id]
		var view: Dictionary=_site_views[id]
		var fraction:=clampf(float(site.work_done)/float(site.work_total),0.04,1.0)
		var frame: Node3D=view["rising"]
		frame.scale.y=fraction*1.8
		frame.position.y=fraction*0.9
		var parts: PackedStringArray=[]
		for good in site.needs:
			parts.append("%s %d/%d" % [good,int(site.delivered[good]),int(site.needs[good])])
		(view["label"] as Label3D).text="%s %d%%\n%s" % [str(site.kind).replace("_"," ").to_upper(),site.percent()," · ".join(parts)]

func _rebuild_buildings() -> void:
	guard_rings.clear()
	building_models.clear()
	for child in building_root.get_children():
		building_root.remove_child(child)
		child.queue_free()
	for item in settlement.buildings:
		_spawn_building(item)

func _spawn_section(section: Vector2i) -> void:
	var center:=Vector3((section.x-1)*16,0,(section.y-1)*16)
	_box(territory_extra,"Section_%d_%d" % [section.x,section.y],Vector3(16,0.025,16),center+Vector3(0,0.0125,0),Pal.color("sage_dk"))
	for i in range(9):
		var p: float=-8.0+i*2
		# Unique names: Backdrop.set_grid_visible finds the build-mode lines by their "Grid" prefix.
		_box(territory_extra,"GridX_%d_%d_%d" % [section.x,section.y,i],Vector3(0.035,0.015,16),center+Vector3(p,0.034,0),Pal.color("olive_dk"))
		_box(territory_extra,"GridZ_%d_%d_%d" % [section.x,section.y,i],Vector3(16,0.015,0.035),center+Vector3(0,0.034,p),Pal.color("olive_dk"))
	Backdrop.set_grid_visible(self,build_mode!=null and build_mode.active)

## Phase A fog: a soft mist cushion over each section the hero has not seen yet (view only; the
## sim decides what is revealed). One cover per section, hidden when it is revealed; the cushion
## shape (Backdrop.fog_mesh) softens only the sides that face revealed land.
var fog_root: Node3D

func _build_fog() -> void:
	fog_root=Node3D.new()
	fog_root.name="Fog"
	add_child(fog_root)
	var mat:=Backdrop.fog_material()
	for section in Valley.all_sections():
		if Valley.is_home(section):
			continue
		var cover:=MeshInstance3D.new()
		cover.name="Fog_%d_%d" % [section.x,section.y]
		cover.material_override=mat
		cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cover.position=Valley.section_center(section)
		cover.set_meta("section",section)
		fog_root.add_child(cover)
	_refresh_fog()

func _refresh_fog() -> void:
	if fog_root==null:
		return
	var fogged:=func(s: Vector2i) -> bool: return not settlement.is_revealed(s)
	for cover in fog_root.get_children():
		var section: Vector2i=cover.get_meta("section")
		cover.visible=not settlement.is_revealed(section)
		if cover.visible:
			cover.mesh=Backdrop.fog_mesh(Backdrop.open_sides(section,fogged))

## Sections still under fog (tests and the map read this).
func fogged_sections() -> Array:
	var out: Array=[]
	for section in Valley.all_sections():
		if not settlement.is_revealed(section):
			out.append(section)
	return out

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
			_box(border,"Boundary",size,center+Vector3(d.x*8,0.09,d.y*8),Pal.color("cream_dk"))

## Advance workers only (no policies), e.g. for fixtures and unsafe-context frames.
func _tick_workers(delta: float) -> void:
	sim.policy_active=false
	sim.advance(delta)
	for recruit in recruits:
		recruit._sync()
	_apply_sim_events()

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
		# Phase 3: the region's trees and scrap piles are scattered resource nodes (sim.fields);
		# claiming the section only adds its name sign here.
		var label:=Label3D.new()
		label.text=Settlement.REGIONS[section][0].to_upper()
		label.add_to_group("world_overview_labels")
		label.position=approach+Vector3(0,1.6,-1.2)
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test=true
		label.font_size=38
		label.pixel_size=0.012
		region_root.add_child(label)

func _create_world_signs() -> void:
	for section in Valley.all_sections():
		if section==Vector2i(1,1):
			continue
		var center:=Valley.section_center(section)
		var marker:=Label3D.new()
		marker.text=Settlement.region_info(section)[0]
		if not Valley.is_home(section):
			marker.set_meta("fog_section",section)
		marker.add_to_group("world_overview_labels")
		marker.position=center+Vector3(0,0.45,0)
		marker.set_meta("region_marker",true)
		marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		marker.no_depth_test=true
		marker.font_size=32
		marker.outline_size=6
		marker.pixel_size=0.011
		marker.modulate=Color("#e5d9b7")
		add_child(marker)

func start_practice() -> bool:
	if paused_game or encounter_active or risk.is_active() or guided_return or not in_arena(sim.hero.position) or alive_count()!=0:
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
	hud.toast.clear()
	ui_progress.restore(data.get("ui",{}))
	ui_teaching.restore(data.get("ui",{}).get("teach",{}))
	_progress_tick=-1000
	inventory=staged["inventory"]
	settlement=staged["settlement"]
	strategy=staged["strategy"]
	faction=staged["faction"]
	risk=staged["risk"]
	autonomy=staged["autonomy"]
	sim.stations=staged["stations"]
	sim.sites=staged["sites"]
	sim.clock.restore(data["sim"])
	sim.housing.restore(data["housing"])
	sim.daynight.restore(data["daynight"])
	sim.job_board.keep_at_hq=data["jobs"]["keep"].duplicate()
	sim.job_board.keep_at=data["jobs"]["keep_at"].duplicate(true)
	sim.job_board.max_stock=data["jobs"]["max_stock"].duplicate()
	sim.paths.restore(data["paths"])
	sim.neighbors.restore(data["neighbors"])
	if data.get("nests") is Dictionary:
		sim.nests.restore(data["nests"])
	else:
		sim.nests.place(1)
	sim.fields.restore(data["fields"])
	sim.facts.restore(data["facts"])
	sim.clock.restore(data["sim"])
	sim.construction_consumed={"wood":0,"scrap":0,"food":0}
	for good in data.get("consumed",{}):
		sim.construction_consumed[good]=int(data["consumed"][good])
	sim.set_difficulty(data["sim"]["difficulty"])
	sim.reset_accumulator()
	overview.leave()
	selection={}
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
	# Only the nine starting clusters have view markers; every node lives in sim.fields (saved).
	resource_nodes=resource_nodes.filter(func(item):return str(item["id"]) in ["wood_0","wood_1","wood_2","scrap_0","scrap_1","scrap_2","food_0","food_1","food_2"])
	sim.hero_work.reset()
	for section in settlement.owned:
		if section!=Vector2i(1,1):
			_spawn_section(section)
			_spawn_region_resources(section)
	_rebuild_buildings()
	_rebuild_sites()
	_refresh_perimeter()
	_refresh_fog()
	_build_neighbor_views()
	_build_nest_views()
	for child in recruit_root.get_children():
		recruit_root.remove_child(child)
		child.queue_free()
	recruits.clear()
	sim.workers.clear()
	for id in range(faction.recruited):
		_spawn_recruit(id)
		var recruit: Recruit=recruits[id]
		var record: Dictionary=data["workers"][id]
		recruit.health_status=record["health"]
		recruit.sim.position=record["position"]
		recruit.role=record["role"]
		recruit.requested_role=record["requested"]
		recruit.state=record["state"]
		recruit.cargo=record["cargo"]
		recruit.cargo_kind=record["cargo_kind"]
		recruit.sim.cargo_protected=int(record.get("protected",0))
		recruit.elapsed=float(record["elapsed"])
		recruit.guard_post=record["post"]
		var saved_route: Array=record.get("route",[])
		recruit.sim.route.assign(saved_route)
		recruit.sim.produced=int(record.get("produced",0))
		recruit.sim.tier=str(record.get("tier","survivors"))
		recruit.sim.earned_tier=str(record.get("earned","survivors"))
		recruit.sim.house_id=str(record.get("house",""))
		recruit.sim.person_name=str(record.get("name",""))
		recruit.sim.survivor_trait=str(record.get("trait",""))
		recruit.sim.actions=record.get("actions",{}).duplicate()
		recruit.sim.sleeping=bool(record.get("sleeping",false))
		recruit.sim.drop_station=str(record.get("drop",""))
		recruit.sim.workplace=str(record.get("workplace",""))
		recruit.sim.route_def=record.get("route_def",{}).duplicate(true)
		recruit.sim.gather_until=int(record.get("until",-1))
		recruit.sim.pack=int(record.get("pack",8))
		# Phase 3: keep the gatherer on the node it had claimed (a node gone since is simply dropped).
		var claimed:=str(record.get("node",""))
		recruit.sim.gather_node=claimed if sim.fields.nodes.has(claimed) else ""
		if recruit.sim.gather_node!="":
			sim.fields.claims[recruit.sim.recruit_id]=claimed
		else:
			sim.fields.release(recruit.sim.recruit_id)
		sim.housing.apply_traits(recruit.sim)
		recruit.sim.task=str(record.get("task",""))
		recruit.sim.job=record.get("job",{}).duplicate(true)
		if record.get("time_in",{}).size()>0:
			recruit.sim.time_in=record["time_in"].duplicate()
		# A stored route is exact for this restored layout; legacy saves recompute it.
		var route_fresh := bool(record.get("route_fresh",false))
		if route_fresh and sim.difficulty == "relaxed":
			route_fresh = sim.nests.route_danger(saved_route, record["position"]).is_empty()
		recruit.route_revision=settlement.revision if route_fresh else -1
		recruit._sync()
	# Phase D: groups need the workers back first.
	if data.get("groups") is Dictionary:
		sim.groups.restore(data["groups"])
	else:
		sim.groups.members={}
		sim.groups.configure(sim)
	# V2: fighters, expeditions, frontier, Market and auto jobs (Save already checked the block).
	sim.army.sync_buildings()
	if not sim.restore_v2(data.get("v2", SimWorld.v2_defaults(config))):
		sim.restore_v2(SimWorld.v2_defaults(config))
	for i in range(walkers.size()):
		var walker: Walker=walkers[i]
		walker.reset_practice()
		walker.place(data["walkers"][i]["position"])
		walker.restore_health(data["walkers"][i]["hp"])
		walker.set_engaged(false)
		walker._refresh()
	player.reset_position()
	player.place(data["player"]["position"])
	# A valid old checkpoint may be too close to a collider after a version
	# change. Resume safely at HQ instead of spawning inside geometry.
	for rect in settlement.obstacles:
		if rect.has_point(Vector2(sim.hero.position.x,sim.hero.position.z)):
			player.reset_position()
	for b in settlement.buildings:
		if b["rect"].has_point(Vector2(sim.hero.position.x,sim.hero.position.z)):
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
	_update_ui_progress(true)
	_update_hud()

## Walking seconds from a prospective building to the nearest storage (HQ or depot), by the
## real route a worker would take at base speed. Facts only.
func walking_seconds_to_storage(point: Vector3) -> float:
	var best:=INF
	for id in sim.inventory.holder_ids():
		var target: Vector3=sim.job_board.holder_point(id)
		var route: Array=settlement.worker_path(point,target)
		var length:=0.0
		var prev:=point
		for step in route:
			length+=Rules.planar_delta(prev,step).length()
			prev=step
		if route.is_empty():
			length=Rules.planar_delta(point,target).length()
		best=minf(best,length)
	return best/float(config["workers"]["speed"]) if best<INF else -1.0

func _update_build_ghost() -> void:
	if build_ghost==null or strategy_panel==null or (build_mode!=null and build_mode.active):
		return
	var show_ghost:=management_open and hud.management_tab=="build"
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
	var walk:=walking_seconds_to_storage(Vector3(center.x,0.0,center.y))
	if walk>=0.0 and strategy_panel.build_info.text.find("Walk to storage")<0:
		strategy_panel.build_info.text+="\nWalk to storage: %.0f s (one way, empty-handed)" % walk
	var mat: StandardMaterial3D=build_ghost.material_override
	mat.albedo_color=Color(0.4,0.9,0.55,0.32) if strategy_panel.valid_preview else Color(0.9,0.35,0.22,0.36)

## Make sure every sim worker has a view (a wanderer may have arrived since the last frame).
func ensure_recruit_views() -> void:
	while recruits.size()<sim.workers.size():
		_spawn_recruit(recruits.size())
	# A save must describe the sim, never a stale view.
	for recruit in recruits:
		recruit._sync()

## Fixture helper (tests only): see SimWorld.debug_admit_survivor.
func debug_admit_survivor() -> int:
	var id: int=sim.debug_admit_survivor()
	if id>=0:
		_admit_recruit(id)
	return id

func _admit_recruit(id: int) -> void:
	if id<recruits.size():
		recruits[id]._sync()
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
	gate_label.no_depth_test=true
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
		label.name="Caption"
		label.text=Threats.SITE_NAMES[i]
		label.position=Vector3(0,1.4,0)
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test=true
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
		label.no_depth_test=true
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
		var warning: bool=float(risk.active.get("strike_clock",0.0))>=float(risk.cfg["player_strike_interval"])-0.4 and Rules.planar_delta(sim.hero.position,unit.position).length()<=1.8
		var caption:=("! " if warning else "")+"%d" % record["hp"]
		if label.text!=caption:
			label.text=caption
		label.position.y=1.5+float(i%2)*0.18
		label.modulate=Color("#ffd08b") if warning else Color.WHITE

func _update_risk_visuals() -> void:
	if gate_label==null:
		return
	# Stage 0 (B4): no raids on Relaxed, so the gate carries no hit-point caption there.
	gate_label.visible = sim.difficulty != "relaxed" or risk.is_active()
	var caption:="NORTH GATE %d/100" % risk.gate_hp
	if gate_label.text!=caption:
		gate_label.text=caption
		var mat: StandardMaterial3D=gate_visual.material_override
		mat.albedo_color=Color("#8da37b").lerp(Color("#ba654e"),1.0-float(risk.gate_hp)/100.0)
	for i in range(risk_markers.size()):
		risk_markers[i].visible=risk.site_state[i]=="open" and not (i==3 and risk.is_active() and risk.active["kind"]=="patrol")
		# Stage 0: on Relaxed the site's name shows on its action button when you are close, not over the world.
		var caption_node := risk_markers[i].get_node_or_null("Caption") as Label3D
		if caption_node != null:
			caption_node.visible = sim.difficulty != "relaxed"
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
	if encounter_active or risk.is_active() or guided_return or paused_game or risk.site_index(sim.hero.position)!=index:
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
	if action=="retry_save":
		success=_risk_persist()
		notice=risk.last_result
	else:
		var result:=_run_command({"cmd":"risk","action":action,"index":index})
		success=result["ok"]
		notice=result["reason"]
		if success:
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
		var d:=Rules.planar_delta(sim.hero.position,unit["position"]).length()
		if int(unit["hp"])>0 and d<=reach and d<distance and settlement.segment_clear(sim.hero.position,unit["position"],settlement.nav):
			distance=d
			nearest=i
	if automatic:
		if nearest<0:
			return 0
		if player.manual_intent.length_squared()<=0.001:
			player.face(Rules.planar_delta(sim.hero.position,risk.active["units"][nearest]["position"]))
		elif not Rules.in_arc(sim.hero.position,player.facing,risk.active["units"][nearest]["position"],reach,float(profile["arc"])):
			return 0
	elif Vector3(sim.hero.position.x,0,sim.hero.position.z).distance_to(risk.active["center"])>12.0 and nearest<0:
		return 0
	var fired:=strategy.consume_attack()
	attack_cooldown=float(profile["cooldown"])
	player.swing_tool()
	var effect:=_ranged_swing if fired else _swing
	_swing.visible=not fired
	_ranged_swing.visible=fired
	effect.global_position=Vector3(sim.hero.position.x,0.09,sim.hero.position.z)
	effect.rotation.y=atan2(-player.facing.x,-player.facing.z)
	_swing_time=0.18
	var hits:=0
	for i in range(risk.active["units"].size()):
		var unit: Dictionary=risk.active["units"][i]
		if int(unit["hp"])>0 and Rules.in_arc(sim.hero.position,player.facing,unit["position"],reach,float(profile["arc"])) and settlement.segment_clear(sim.hero.position,unit["position"],settlement.nav):
			var previous:=int(unit["hp"])
			if risk.strike(i,int(profile["damage"])):
				hits+=1
				field_feedback.show_value("-%d" % mini(previous,int(profile["damage"])),unit["position"],Color("#f2ce8a"))
	if hits>0:
		sound.feedback("hit")
	return hits

func _tick_risk(delta: float) -> void:
	if not risk.is_active():
		return
	gather_elapsed=0.0
	_highlight([])
	if risk.active["kind"]=="patrol" and Vector3(sim.hero.position.x,0,sim.hero.position.z).distance_to(risk.active["center"])>5.5:
		_finish_risk(true)
		return
	if Input.is_action_pressed("attack") or touch_attack:
		_risk_attack(false)
	elif auto_melee:
		_risk_attack(true)
	var result:=risk.approach(delta,settlement,sim.hero.position,_risk_guards())
	if not result.is_empty():
		if result["hit"]>0 and not in_safe_zone() and not result["won"] and not sim.hero.invulnerable():
			var previous:=hp
			hp=maxi(int(config["player"]["retreat_hp"]),hp-strategy.damage_taken(int(result["hit"])))
			if previous>hp:
				field_feedback.show_value("-%d HP" % (previous-hp),sim.hero.position,Color("#ff9f85"))
			sound.feedback("hurt")
			if hp<=int(config["player"]["retreat_hp"]):
				_finish_risk(true)
				player.reset_position()
				_recover_at_hq()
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
	var outcome:=risk.resolve(inventory,faction,sim.workers,retreat)
	for view in recruits:
		view._sync()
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

## Fast-forward is allowed wherever the hero is, except accepted combat, risk or a guided walk.
func _can_accelerate() -> bool:
	return boot_ok and not paused_game and not encounter_active and not risk.is_active() and not guided_return and not risk_save_pending and not save_blocked

func _safe_observation() -> bool:
	return boot_ok and in_safe_zone() and not paused_game and not encounter_active and not risk.is_active() and not guided_return and not risk_save_pending and not save_blocked

func _has_move_intent() -> bool:
	return player.touch_intent.length_squared()>0.001 or Input.get_vector("move_left","move_right","move_up","move_down").length_squared()>0.001

func cycle_observation_speed() -> void:
	if not autonomy.goal.is_empty():
		_stop_observation("Advance canceled.",false)
	elif _can_accelerate() and not management_open:
		autonomy.speed=sim.next_speed(autonomy.speed)
		notice="Settlement observation · %d×" % autonomy.speed
	else:
		_stop_observation("Speed unavailable during combat, threats or a guided walk.",false)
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
	_sync_sim_inputs()
	# Workers may be fast-forwarded anywhere; economic policies still execute only at safe HQ.
	var accelerate:=_can_accelerate() and not management_open and not _has_move_intent()
	var safe:=accelerate and _safe_observation()
	if not accelerate and autonomy.speed>1:
		_stop_observation("Unsafe or management open.",false)
	sim.policy_active=safe
	sim.halt_reason=""
	sim.policy_acted=false
	# The sim runs whole fixed steps; speed multiplies sim time, never movement
	# size or global time scale. Player movement, animation and enemies stay 1×.
	sim.advance(delta,autonomy.speed if accelerate else 1)
	for recruit in recruits:
		recruit._sync()
	for walker in walkers:
		walker._sync()
	for walker in nest_walkers:
		walker._sync()
	player.sync_view(sim.step_progress_seconds())
	if sim.policy_acted:
		notice=autonomy.last_result
		_save_if_enabled()
	if not sim.halt_reason.is_empty():
		_stop_observation(sim.halt_reason,true)

func _facts_focus(point: Vector3) -> void:
	set_management(false)
	if overview_unlocked():
		overview.enter(sim.hero.position)
		overview.focus=Vector3(point.x,0.0,point.z)
		_update_camera()

## Phase B: a button on the neighbor sheet (sell / buy / blueprint) through the sim command.
## Phase C: Trade tab commands (set or stop a Hauler's trade route).
## V2: a Market, Army or Explore sheet command; the sheet shows the reason.
func _v2_command(command: Dictionary, sheet) -> void:
	if encounter_active or risk.is_active() or guide_open or (paused_game and not _planning_available()):
		return
	var result := _run_command(command)
	sheet.message.text = str(result.get("reason", ""))
	if result["ok"]:
		_save_if_enabled()
	_update_hud()

func _routes_command(command: Dictionary) -> void:
	if encounter_active or risk.is_active() or guide_open or (paused_game and not _planning_available()):
		return
	var result := _run_command(command)
	routes_panel.message.text = str(result.get("reason", ""))
	if str(command.get("action", "")) == "route_save":
		routes_panel.saved(bool(result["ok"]))
	if result["ok"]:
		_save_if_enabled()
	_update_hud()

## M4-05: tapping a route card selects its Trader in the world (the route line follows the selection, M4-06).
func _show_trader(worker_id: int) -> void:
	if worker_id < 0 or worker_id >= sim.workers.size():
		return
	selection = {"type": "worker", "id": worker_id}
	_refresh_selection()
	_update_hud()

## Phase D: Guards tab commands (groups and their orders).
func _groups_command(command: Dictionary) -> void:
	var result: Dictionary=sim.apply(command)
	groups_panel.message.text=str(result.get("reason",""))
	_save_if_enabled()
	_update_hud()

func neighbor_trade(action: String,id: String,good: String,qty: int) -> Dictionary:
	var command:={"cmd":"neighbor","action":action,"id":id,"good":good,"qty":qty}
	if action=="blueprint":
		command["building"]=good
	var result:=_run_command(command)
	neighbor_panel.set_message(str(result.get("reason","")))
	if result.get("ok",false):
		sound.feedback("deposit")
		_save_if_enabled()
	_update_hud()
	return result

## Phase B: each neighbor is a small village (houses, a market stall at its trading post and a
## name sign) standing on the ground the sim blocked for it. Hidden under the fog until found.
var neighbor_root: Node3D

func _build_neighbor_views() -> void:
	if neighbor_root!=null:
		remove_child(neighbor_root)
		neighbor_root.queue_free()
	neighbor_root=Node3D.new()
	neighbor_root.name="Neighbors"
	add_child(neighbor_root)
	var colors:={"timberhold":Color("#8a6a45"),"ashforge":Color("#6d6f73"),"greenrow":Color("#7f9a5a")}
	for id in sim.neighbors.order:
		var village:=Node3D.new()
		village.name="Village_"+id
		village.set_meta("neighbor",id)
		neighbor_root.add_child(village)
		var r: Rect2=sim.neighbors.footprint(sim.neighbors.data,sim.neighbors.places[id]["section"])
		var c:=Vector3(r.get_center().x,0,r.get_center().y)
		var wall: Color=colors.get(id,Pal.color("wood_dark"))
		for spot in [Vector3(-1.6,0,-1.4),Vector3(1.5,0,-1.2),Vector3(0.0,0,1.2)]:
			_box(village,"House",Vector3(2.2,1.6,2.0),c+spot+Vector3(0,0.8,0),wall)
			_box(village,"Roof",Vector3(2.5,0.5,2.3),c+spot+Vector3(0,1.85,0),Pal.color("cream_dk"))
		var post: Vector3=sim.neighbors.post(id)
		_box(village,"Stall",Vector3(1.8,0.9,0.8),post+Vector3(0,0.45,-0.9),Pal.color("wood_dark"))
		_box(village,"Awning",Vector3(2.0,0.12,1.0),post+Vector3(0,1.6,-0.9),Color("#d1b46a"))
		var sign:=Label3D.new()
		sign.text=sim.neighbors.def(id)["name"]+"\n"+sim.neighbors.def(id)["trait"]
		sign.position=c+Vector3(0,3.2,0)
		sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		sign.no_depth_test=true
		sign.font_size=40
		sign.outline_size=8
		sign.pixel_size=0.012
		sign.modulate=Color("#f1dca2")
		# Stage 0: on Relaxed the village name shows in the overview only (_refresh_world_labels).
		sign.name="Sign"
		village.add_child(sign)
	_refresh_neighbor_views()

func _refresh_neighbor_views() -> void:
	if neighbor_root==null:
		return
	for village in neighbor_root.get_children():
		village.visible=sim.neighbors.found(str(village.get_meta("neighbor")))

## Phase D: each valley nest is a ring of debris with its infected (arena walker views bound to
## the sim's nest enemies). Hidden under the fog; the nest marks go when it is cleared.
var nest_root: Node3D
var nest_walkers: Array = []

func _build_nest_views() -> void:
	if nest_root!=null:
		remove_child(nest_root)
		nest_root.queue_free()
	nest_walkers=[]
	nest_root=Node3D.new()
	nest_root.name="ValleyNests"
	add_child(nest_root)
	for nest in sim.nests.nests:
		var root:=Node3D.new()
		root.name="Nest_%d" % int(nest["id"])
		root.set_meta("nest",int(nest["id"]))
		nest_root.add_child(root)
		var marks:=Node3D.new()
		marks.name="Marks"
		root.add_child(marks)
		var c: Vector3=nest["center"]
		_box(marks,"NestGround",Vector3(5.0,0.03,5.0),c+Vector3(0,0.02,0),Pal.color("concrete_dark_dk"))
		for k in range(6):
			var a:=TAU*float(k)/6.0
			_box(marks,"Debris",Vector3(0.7,0.5+0.2*float(k%3),0.6),c+Vector3(cos(a)*2.6,0.3,sin(a)*2.6),Color("#5b4636"))
		var sign:=Label3D.new()
		sign.text=str(nest["name"]).to_upper()+"\nINFECTED · clear it to claim"
		sign.position=c+Vector3(0,2.6,0)
		sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		sign.no_depth_test=true
		sign.font_size=36
		sign.outline_size=8
		sign.pixel_size=0.012
		sign.modulate=Color("#ffb59a")
		# Stage 0: on Relaxed the nest reads as a danger icon bubble (label_bubbles.gd).
		sign.add_to_group("look_bubble_labels")
		marks.add_child(sign)
		for e in nest["enemies"]:
			var walker:=Walker.new()
			walker.name="NestWalker%d" % e.id
			walker.bind(e)
			root.add_child(walker)
			nest_walkers.append(walker)
	_refresh_nest_views()

func _refresh_nest_views() -> void:
	if nest_root==null:
		return
	for root in nest_root.get_children():
		var nest: Dictionary=sim.nests.nests[int(root.get_meta("nest"))] if int(root.get_meta("nest"))<sim.nests.nests.size() else {}
		root.visible=not nest.is_empty() and settlement.is_revealed(nest["section"])
		if root.has_node("Marks"):
			root.get_node("Marks").visible=not nest.is_empty() and not nest["cleared"]

func autonomy_command(action: String,kind: String,value: int) -> bool:
	if not _safe_observation():
		return false
	var result:=_run_command({"cmd":"autonomy","action":action,"kind":kind,"value":value})
	if not result["ok"]:
		if action=="advance":
			notice=result["reason"]
			_update_hud()
		return false
	if action=="advance":
		# Close UI without invoking the public management opening cancel path.
		set_management(false)
		notice="%s · %d×." % [result["reason"],autonomy.speed]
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

func close_guide() -> void:
	if not guide_open:
		return
	guide_open=false
	guide.hide()
	if paused_game and not guide_was_paused:
		toggle_pause()
	_update_hud()

func _guide_command(action: String,_target: String) -> void:
	if guide_open and action=="close":
		close_guide()

func _begin_walk(route: Array[Vector3],target: String) -> void:
	_stop_observation("Guided walk.",false)
	set_management(false)
	guided_return=true
	guide_destination=target
	return_route=route
	guide_stuck_elapsed=0.0
	guide_last_position=sim.hero.position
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
			child.visible=sim.difficulty!="relaxed" and not risk.is_active() and not encounter_active and Vector2(sim.hero.position.x-child.position.x,sim.hero.position.z-child.position.z).length()<8.0 and (not child.has_meta("fog_section") or settlement.is_revealed(child.get_meta("fog_section")))

var _entry_discs_shown := false
func _sync_entry_discs() -> void:
	var show_discs := build_mode != null and build_mode.active
	if show_discs == _entry_discs_shown:
		return
	_entry_discs_shown = show_discs
	for node in get_tree().get_nodes_in_group("building_entry_discs"):
		(node as Node3D).visible = show_discs

func _refresh_route_markers() -> void:
	for i in range(route_markers.size()):
		var marker:=route_markers[i]
		var index:=i*2
		var shown:=guided_return and not paused_game and not management_open and not guide_open and index<return_route.size()
		marker.visible=shown
		if shown:
			marker.position=return_route[index]+Vector3(0,0.075,0)

## M2-10: text size 100 / 115 / 130 % for every UI text; kept with the display setting, not in the save.
func _cycle_text() -> void:
	display_profile.cycle_text(DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"))
	apply_text_size()

## Shows the profile's text size on every UI text (also used after the profile is set directly).
func apply_text_size() -> void:
	hud.set_text_size(display_profile.text_scale)
	_touch_pass_tick=-1000
	_update_hud()

func text_scale() -> float:
	return float(display_profile.text_scale)/100.0

func _cycle_display() -> void:
	display_profile.cycle(self,DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"))
	hud.set_display_mode(display_profile.mode)
	notice="Display: "+display_profile.mode.capitalize()+" · gameplay unchanged."
