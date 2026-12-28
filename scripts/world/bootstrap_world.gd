extends Node3D
const Pictures = preload("res://scripts/ui/art.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const Roles = preload("res://scripts/core/roles.gd")
const Fx = preload("res://scripts/view/look/fx.gd")
const ResourceFieldView = preload("res://scripts/view/resource_field_view.gd")
const SafeArea = preload("res://scripts/ui/safe_area.gd")
const Sheet = preload("res://scripts/ui/components/sheet.gd")
const Placement = preload("res://scripts/sim/sim_placement.gd")
const BuildModeUI = preload("res://scripts/ui/build_mode.gd")
const RecentRow = preload("res://scripts/ui/recent_row.gd")
const WorldSides = preload("res://scripts/world/world_sides.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const OverviewCamera = preload("res://scripts/ui/overview_camera.gd")
const RunCard = preload("res://scripts/ui/run_card.gd")
const CameraRig = preload("res://scripts/world/camera_rig.gd")
const SelectionCard = preload("res://scripts/ui/selection_card.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const UiProgress = preload("res://scripts/ui/ui_progress.gd")
const UiTeaching = preload("res://scripts/ui/ui_teaching.gd")
const PlayerScript = preload("res://scripts/actors/bootstrap_player.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Inventory = preload("res://scripts/core/slice_inventory.gd")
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
const Autonomy = preload("res://scripts/systems/autonomy.gd")
const AutonomyPanel = preload("res://scripts/ui/autonomy_panel.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const TownNeeds = preload("res://scripts/ui/town_needs.gd")
const SiteCard = preload("res://scripts/ui/site_card.gd")
const NoRoom = preload("res://scripts/ui/no_room.gd")
const FitGrid = preload("res://scripts/view/fit_grid.gd")
const TowerMarks = preload("res://scripts/world/tower_marks.gd")
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
const FactsPanel = preload("res://scripts/ui/facts_panel.gd")
const ChainsPanel = preload("res://scripts/ui/chains_panel.gd")
const RoutesPanel = preload("res://scripts/ui/routes_panel.gd")
const RouteLine = preload("res://scripts/world/route_line.gd")
const WorldCombat = preload("res://scripts/world/world_combat.gd")
const ArmyPanel = preload("res://scripts/ui/army_panel.gd")
const ExplorePanel = preload("res://scripts/ui/explore_panel.gd")
const Valley = preload("res://scripts/core/valley.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const TouchSizes = preload("res://scripts/ui/touch_sizes.gd")
const WorldTrade = preload("res://scripts/world/world_trade.gd")
const WorldSkills = preload("res://scripts/world/world_skills.gd")
const LandEdge = preload("res://scripts/view/look/land_edge.gd")
const WorldTrips = preload("res://scripts/world/world_trips.gd")
const WorldSquads = preload("res://scripts/world/world_squads.gd")
const WorldOut = preload("res://scripts/world/world_out.gd")
const WorldPass = preload("res://scripts/world/world_pass.gd")
const WorldCities = preload("res://scripts/world/world_cities.gd")
const WorldLand = preload("res://scripts/world/world_land.gd")
const WorldGear = preload("res://scripts/world/world_gear.gd")
const SeeThrough = preload("res://scripts/view/look/see_through.gd")
const Art=preload("res://scripts/view/field_art.gd")
const Pal=preload("res://scripts/view/outpost_palette.gd")
const Content=preload("res://scripts/core/content.gd")
const Baked=preload("res://scripts/view/baked.gd")
const BuildingModel=preload("res://scripts/view/building_model.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const WhyChain=preload("res://scripts/ui/why_chain.gd")
const DayRhythm=preload("res://scripts/ui/day_rhythm.gd")
const TownLook=preload("res://scripts/view/look/town_look.gd")
const HqLook=preload("res://scripts/view/look/hq_look.gd")
const WorldHq=preload("res://scripts/world/world_hq.gd")
const AskCard=preload("res://scripts/ui/ask_card.gd")
const WorldProps=preload("res://scripts/view/look/world_props.gd")
const DisplayProfile=preload("res://scripts/view/display_profile.gd")
const FramePacer=preload("res://scripts/view/frame_pacer.gd")
const TouchScroll=preload("res://scripts/ui/touch_scroll.gd")
const CrowdView=preload("res://scripts/view/crowd_view.gd")
const LookPass := preload("res://scripts/view/look/look_pass.gd")
const Backdrop := preload("res://scripts/view/look/backdrop.gd")
const UiTheme := preload("res://scripts/view/look/ui_theme.gd")
const EngineersRoad := preload("res://scripts/core/engineers_road.gd")
var display_profile:=DisplayProfile.new()
## Free play (owner, 2026-12-20): no goal row, no teaching steps, no how-to hints; every tab and blueprint
## from the start. Read from the display profile; Menu → Settings switches it.
var free_play:=true
var baked_draw_reduction:=0
const Guide=preload("res://scripts/ui/field_guide.gd")
const Feedback=preload("res://scripts/view/field_feedback.gd")
const Kit=preload("res://scripts/ui/kit.gd")
const MachineLife=preload("res://scripts/view/look/machine_life.gd")
## Stage 2: camera/overview/Map glue and screen routing live in their own scripts.
const WorldMap=preload("res://scripts/world/world_map.gd")
const WorldScreens=preload("res://scripts/world/world_screens.gd")
var world_map:=WorldMap.new()
var world_screens:=WorldScreens.new()
var map_layer: Control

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
var _card_selection := {}
var _press_position := Vector2.ZERO
## A finger is never quite still: up to this far (of a screen 540 wide) it is a tap, beyond it a drag.
const TAP_SLOP := 20.0
var finger_moved := false
var _press_usec := 0
var _press_blocked := false
## Follow camera position relative to the hero at rest (no lead), kept in step with the zoom.
var camera_offset := Vector3(0, 14, 14)
var inventory: Inventory:
	get: return sim.inventory
	set(value): sim.inventory=value
## Phase 3: every tree, scrap pile and bush, drawn from sim.fields.
var resource_view: Node3D
var hud: Hud
var hp: int:
	get: return sim.hero.hp
	set(value): sim.hero.hp = value
## The hero is in a fight now. Nothing locks because of it: the town can be run during an attack.
var encounter_active: bool:
	get: return sim.combat.fighting()
var gather_elapsed: float:
	get: return sim.hero_work.gather_elapsed
	set(value): sim.hero_work.gather_elapsed = value
var attack_cooldown: float:
	get: return sim.hero.attack_cooldown
	set(value): sim.hero.attack_cooldown = value
var notice := "Walk near resources to gather."
var interaction := ""
var _resource_flash := 0.0
var _hit_ids := {}
var _deposit_center := Vector3.ZERO
var guided_return := false
var guide_destination:="HQ"
## Built when first opened (S14): the guide, Auto and Chains take about 50 ms together and most games never open them.
var _guide: Guide
var guide: Guide:
	get:
		if _guide==null:
			_guide=Guide.new()
			_guide.name="FieldGuide"
			add_child(_guide)
			_guide.command.connect(_guide_command)
		return _guide
var field_feedback: Feedback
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
var _hud_elapsed := 0.0
var faction: Economy:
	get: return sim.faction
	set(value): sim.faction=value
var recruits: Array = []
var faction_panel: FactionPanel
var recruit_root: Node3D
var sound: Sound
var mobile: Mobile
var management_open := false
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
## Art-pipeline building views (BuildingModel) currently in the world; `_moving_models` have a part that turns.
var building_models: Array = []
var _moving_models: Array = []
## What stands in the world now: _building_key(item) -> {group, item, model or null}.
var _building_views: Dictionary = {}
var region_root: Node3D
var build_ghost: MeshInstance3D
var _camp_preview_ring: MeshInstance3D
var _camp_preview_door := Vector3.INF
var _camp_preview_revision := -1
var _placement := Placement.new()
var _auto_suggest_placement := false
## Walls by side, and the kinds placed lately (the last one first).
var sides := WorldSides.new(self)
var used_kinds: Array = []
var _placed_at: Array = []
## Phase 3 build mode: state + bottom bar, the cell grid over owned land, drag state.
var management_sheet: Sheet
var build_mode: BuildModeUI
var build_grid: MultiMeshInstance3D
var fit_grid := FitGrid.new()
var _build_drag := false
var _build_dragged := false
## Where the outline was and which square the finger took it by: a drag moves it by whole squares from there.
var _build_from := Vector2i.ZERO
var _build_grip := Vector2i.ZERO
var _overview_size_before := -1.0
var autosave_enabled:=false
var save_blocked:=false
var save_elapsed:=0.0
var save_path:=Save.DEFAULT_PATH
var save_status:="Not saved"
var autonomy: Autonomy:
	get: return sim.autonomy
	set(value): sim.autonomy=value
var _autonomy_panel: AutonomyPanel
var autonomy_panel: AutonomyPanel:
	get:
		if _autonomy_panel==null:
			_autonomy_panel=AutonomyPanel.new()
			_autonomy_panel.name="AutonomyPanel"
			add_child(_autonomy_panel)
			_autonomy_panel.command.connect(autonomy_command)
			move_child(_autonomy_panel,strategy_panel.get_index()+1)
			TouchSizes.apply(_autonomy_panel,text_scale())
		return _autonomy_panel
var facts_panel: FactsPanel
var _chains_panel: ChainsPanel
var chains_panel: ChainsPanel:
	get:
		if _chains_panel==null:
			_chains_panel=ChainsPanel.new()
			_chains_panel.name="ChainsPanel"
			add_child(_chains_panel)
			_chains_panel.focus.connect(_facts_focus)
			move_child(_chains_panel,strategy_panel.get_index()+1)
			TouchSizes.apply(_chains_panel,text_scale())
		return _chains_panel
var routes_panel: RoutesPanel
## V2 sheets (≡ → More): Army, Explore (Stage 2: the Market sheet is gone; trading is the Trade sheet).
var army_panel
var explore_panel
var route_line: RouteLine
## Stage 2: the Trade sheet, the stall section, the route line and the village views (world_trade.gd).
var world_trade: WorldTrade
## The Skills sheet (skills_panel.gd) and its glue (world_skills.gd).
var skills_panel
var world_skills
## The Trips sheet (trips_panel.gd) and its glue (world_trips.gd).
var trips_panel
var world_trips
## Guards sent to a land of the valley (world_squads.gd).
var world_squads
## Settlers, Engineers and Pioneers out on the land (world_out.gd).
var world_out
## The way out of the valley and what stands in it (world_pass.gd).
var world_pass: WorldPass
## The town beyond it, the walk there and the convoy (world_cities.gd).
var world_cities
## The land of this run: colours, names, special places (world_land.gd).
var world_land
## Which land a new run gets: -1 = the real game draws one, tests and tools have land 0 (see sim_land.gd).
var start_land := -1
## The Gear sheet (gear_panel.gd) and its glue (world_gear.gd).
var gear_panel
var world_gear
const WorldTake=preload("res://scripts/world/world_take.gd")
## What the hero takes out of a store.
var world_take
## HQ as a ruin, the moment it falls, and the card a run ends with (world_hq.gd).
var world_hq
## A building in front of the hero is drawn see-through.
var see_through := SeeThrough.new()
var neighbor_root: Node3D:
	get: return world_trade.neighbor_root if world_trade != null else null
## Fighters, blows, shots, towers, walls and nests (world_combat.gd).
var combat: WorldCombat
const WorldNews=preload("res://scripts/world/world_news.gd")
var news: WorldNews
var risk: Threats:
	get: return sim.risk
	set(value): sim.risk=value
var risk_root: Node3D
var risk_markers: Array=[]

func _ready() -> void:
	config = Config.load_data()
	if config.is_empty():
		return
	var world: Dictionary = config["world"]
	var player_config: Dictionary = config["player"]
	var camera_config: Dictionary = config["camera"]
	var size := float(world["size"])
	var headless_seed:=20261207 if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--no-autosave") else randi()
	if start_land<0:
		start_land=0 if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--no-autosave") else RunCard.seed_wanted(get_tree())
	# One number is the whole run: land, villages, nests, prices. The same number gives the same luck again.
	if start_land>0:
		headless_seed=start_land
	if not sim.setup(config,headless_seed,start_land):
		push_error("Unable to place finite opportunities.")
		return
	# New games use the configured default. Saves keep the player's staffing choice.
	sim.autostaff.set_enabled(bool(config["jobs"].get("auto_staff_new_games",false)))
	add_child(TouchScroll.new()) # first: it meets every list and button that comes after it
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
	# Phase A: ground and walls span the whole valley (Valley.size()); the town keeps its old place.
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
	for i in range(RINGS):
		var marker := _ring(resources, "Marker%d" % i, Vector3(0, 0.06, 0), Color("#dfc26e"))
		marker.visible = false
		_rings.append(marker)
	resource_view = ResourceFieldView.new()
	add_child(resource_view)
	resource_view.refresh(sim)
	for root_name in ["HQDetails","SupplyStackDetails"]:
		baked_draw_reduction+=Art.batch_decor(get_node(root_name))
	# The HQ grows with the tier (L1 camp, L2 concrete post, L3 lookout and mast); view only.
	HqLook.build(self)
	HqLook.apply(self,HqLook.level_for_tier(str(sim.housing.settlement_tier)))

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
	sound.listener = player
	add_child(sound)
	field_feedback=Feedback.new()
	field_feedback.name="FieldFeedback"
	add_child(field_feedback)
	hud = Hud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.panel_requested.connect(_open_management_tab)
	hud.menu_requested.connect(_menu_command)
	hud.good_info = _good_info
	hud.look_requested.connect(look_up)
	hud.keep_requested.connect(func(good: String):
		hud.close_menu()
		open_stock(good))
	hud.build_requested.connect(func(kind: String):
		set_management(true, "build")
		strategy_panel.focus_building(kind))
	hud.plan_requested.connect(open_plan)
	hud.needs_requested.connect(func(): set_management(true, "facts"); facts_panel.focus_needs(); _update_hud())
	hud.map_requested.connect(func():
		hud.close_menu()
		world_map.toggle(self))
	hud.place_requested.connect(func(key: String):
		if key == "map":
			world_map.toggle(self)
		elif key == "storage":
			hud.open_inventory("stock")
		else:
			set_management(true, key))
	hud.goal_requested.connect(_show_goal_card)
	hud.raid_requested.connect(func(action: String): world_gear.run({"cmd":"raid","action":action}))
	hud.gather_bar.switched.connect(func(kind: String, on: bool):
		_run_command({"cmd":"hero","action":"gather","id":kind,"on":on})
		_save_soon()
		_update_hud())
	hud.weapon_requested.connect(func(item: int): world_gear.run({"cmd":"gear","action":"wear","id":item,"guard":0}))
	hud.gear_requested.connect(func(slot: String): set_management(true,"gear"); gear_panel.show_slot(slot); _update_hud())
	world_map.setup(self)
	selection_card=SelectionCard.new()
	selection_card.name="SelectionCard"
	hud.add_child(selection_card)
	selection_card.action.connect(_card_action)
	selection_card.closed.connect(close_card)
	selection_card.minimum_size_changed.connect(func(): world_screens.place_card_now(self))
	for i in range(6):
		var marker:=_disk(self,"RouteMarker%d" % i,0.15,Vector3.ZERO,Color("#e9d099"))
		marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.hide()
		route_markers.append(marker)
	hud.cache_command.connect(_cache_command)
	hud.inventory_requested.connect(_refresh_inventory)
	hud.discard_requested.connect(_confirm_discard)
	hud.pause_command.connect(toggle_pause)
	hud.restart_command.connect(func(): world_hq.ask_restart())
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
	faction_panel.list_skill.connect(func(id: String,on: bool): world_skills.skills_command({"cmd":"skills","action":"list" if on else "unlist","id":id}))
	faction_panel.learn.connect(func(id: String,coins: bool): world_skills.skills_command({"cmd":"skills","action":"learn","id":id,"coins":coins}))
	faction_panel.master.connect(func(kind: String,action: String): world_skills.skills_command({"cmd":"master","kind":kind,"action":action}))
	faction_panel.open_homes.connect(func():
		set_management(true, "build")
		strategy_panel._show_view("homes"))
	faction_panel.open_food.connect(func(): _facts_focus(FactsPanel.FactsData.source_point(sim, "food")))
	strategy_panel=StrategyPanel.new()
	strategy_panel.name="StrategyPanel"
	add_child(strategy_panel)
	strategy_panel.command.connect(strategy_command)
	strategy_panel.look_requested.connect(look_up)
	strategy_panel.used_kinds=used_kinds
	strategy_panel.plan_lacks=func(id: String) -> Dictionary: return sim.dealer.site_lacks(id).merged({"have":int(sim.neighbors.coins)})
	strategy_panel.plan_bought.connect(func(id: String):
		var bought: Dictionary=_run_command({"cmd":"deal","action":"buy_site","id":id})
		if bought["ok"]:
			_save_if_enabled()
		elif str(bought["reason"])!="":
			notice=str(bought["reason"]))
	strategy_panel.plans_cancelled.connect(func(ids: Array):
		notice=_run_command({"cmd":"strategy","action":"cancel_plans","cells":ids})["reason"]
		_save_if_enabled()
		_update_hud())
	facts_panel=FactsPanel.new()
	facts_panel.name="FactsPanel"
	add_child(facts_panel)
	facts_panel.focus.connect(_facts_focus)
	facts_panel.open_tab.connect(_open_management_tab)
	facts_panel.build_store.connect(open_store_builds)
	facts_panel.look.connect(func(good: String): look_up("good",good))
	facts_panel.command.connect(func(cmd: Dictionary):
		var done:=_run_command(cmd)
		if done["ok"]:
			_save_if_enabled()
		else:
			hud.toast.push(str(done["reason"]))
		_update_hud())
	facts_panel.buy_ammo.connect(func(): world_gear.run({"cmd":"raid","action":"ammo"}))
	facts_panel.open_goals.connect(func(): set_management(false); _show_goal_card())
	facts_panel.mode_changed.connect(func(index: int):
		if _segments_for=="facts":
			management_sheet.set_segments(FactsPanel.MODES,index))
	world_trade = WorldTrade.new(self)
	world_trade.setup()
	world_skills = WorldSkills.new(self)
	world_skills.setup()
	world_squads = WorldSquads.new(self)
	world_out = WorldOut.new(self)
	world_trips = WorldTrips.new(self)
	world_trips.setup()
	world_land = WorldLand.new(self)
	world_gear = WorldGear.new(self)
	world_gear.setup()
	world_hq = WorldHq.new(self)
	world_take = WorldTake.new(self)
	world_hq.setup()
	army_panel = ArmyPanel.new()
	explore_panel = ExplorePanel.new()
	for sheet in [army_panel, explore_panel]:
		add_child(sheet)
		sheet.command.connect(_v2_command.bind(sheet))
	management_sheet = Sheet.new()
	hud.add_child(management_sheet)
	management_sheet.dismissed.connect(func(): set_management(false))
	management_sheet.resized.connect(management_sheet.layout_changed)
	management_sheet.segment_selected.connect(func(index: int):
		if _segments_for=="facts":
			facts_panel.set_mode(index))
	world_screens.host_sheets(self)
	_build_neighbor_views()
	news=WorldNews.new(self)
	combat=WorldCombat.new()
	combat.setup(self)
	add_child(combat)
	combat.build_nest_views()
	world_pass=WorldPass.new()
	world_pass.setup(self)
	add_child(world_pass)
	world_pass.reset()
	world_cities=WorldCities.new(self)
	world_cities.setup()
	hud.speed_command.connect(cycle_observation_speed)
	hud.guide_command.connect(open_guide)
	hud.display_command.connect(_cycle_display)
	hud.text_command.connect(_cycle_text)
	hud.dawn_command.connect(_toggle_dawn_card)
	hud.free_play_command.connect(_toggle_free_play)
	build_ghost=_box(self,"BuildGhost",Vector3.ONE,Vector3.ZERO,Color(0.4,0.9,0.55,0.32)).get_child(0) as MeshInstance3D
	var ghost_mat: StandardMaterial3D=build_ghost.material_override
	ghost_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	build_ghost.hide()
	_camp_preview_ring = _create_camp_preview_ring()
	build_mode=BuildModeUI.new()
	build_mode.name="BuildMode"
	add_child(build_mode)
	build_mode.command.connect(_build_command)
	build_mode.kind_picked.connect(begin_build_mode)
	build_mode.side_bar.side_picked.connect(sides.pick)
	build_mode.side_bar.command.connect(sides.command)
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
	mobile.cards=[selection_card]
	mobile.others.append_array(hud.strip.tiles)
	mobile.others.append_array(hud.gather_bar.buttons.values())
	mobile.others.append(hud.attack_button)
	mobile.moved.connect(func(value: Vector2):
		player.touch_intent = value
		# Steering puts a pop-up away.
		if value != Vector2.ZERO and hud.menu.visible:
			hud.close_menu())
	mobile.command.connect(_mobile_command)
	boot_ok = true
	if DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"):
		display_profile.load_setting()
	else:
		display_profile.mode="detail"
		# Headless runs and tests keep the mode set on the node before it entered the tree.
		display_profile.free_play=free_play
	var pacer:=FramePacer.new()
	pacer.name="FramePacer"
	add_child(pacer)
	var crowd:=CrowdView.new()
	crowd.name="CrowdView"
	add_child(crowd)
	display_profile.apply(self)
	LookPass.install(self)
	Backdrop.install(self)
	world_land.show_land()
	get_tree().root.theme = UiTheme.build()
	hud.set_display_mode(display_profile.mode)
	hud.set_text_size(display_profile.text_scale)
	hud.set_dawn_card(display_profile.dawn_card)
	set_free_play(display_profile.free_play)
	hud.speed_line.bind(self)
	hud.set_speed_line(display_profile.speed_line)
	hud.speed_line_command.connect(func():
		display_profile.choose_speed_line(not display_profile.speed_line,DisplayProfile.PATH,DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"))
		hud.set_speed_line(display_profile.speed_line))
	_touch_pass_tick=-1000
	_update_region_labels()
	rhythm.reset(self)
	autosave_enabled=DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave")
	if autosave_enabled:
		# A new town begins at once; everything else begins on the first page.
		var first_page: bool=not get_tree().has_meta("title_off")
		get_tree().remove_meta("title_off")
		var staged:=Save.read_best(save_path,config)
		if not staged.is_empty():
			_restore_session(staged)
			if first_page:
				show_title(true)
		elif Save.has_checkpoint_files(save_path):
			save_blocked=true
			save_status="Not saved: the old run does not open"
			world_hq.ask_broken()
		else:
			_save_if_enabled(true)
			if first_page:
				show_title(false)
			elif wants_intro_guide():
				open_guide(true)
	_update_hud()

const TitlePage=preload("res://scripts/ui/title_page.gd")
var title_page: TitlePage
func show_title(saved: bool) -> void:
	if not paused_game:
		toggle_pause()
	hud.hide()
	title_page=TitlePage.new(self,saved)
	add_child(title_page)
	title_page.go.connect(func():
		close_title()
		if not saved and wants_intro_guide():
			open_guide(true))
	title_page.new_town.connect(world_hq.ask_restart)
	title_page.sound.connect(func(): hud.sound_command.emit())
	title_page.display.connect(func(): hud.display_command.emit())
	title_page.text.connect(func(): hud.text_command.emit())
	title_page.help.connect(open_guide)

func close_title() -> void:
	if title_page==null:
		return
	title_page.hide()
	title_page.queue_free()
	title_page=null
	hud.show()
	if paused_game:
		toggle_pause()
	_update_camera()

func _unhandled_key_input(event: InputEvent) -> void:
	if not boot_ok or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
	var asked = AskCard.front(get_tree())
	if asked != null:
		if code == KEY_ESCAPE:
			asked.back()
		return
	if code == KEY_ESCAPE:
		if guide_open:
			close_guide()
		elif hud.menu.visible:
			hud.close_menu()
		elif management_open:
			set_management(false)
		elif not selection.is_empty():
			close_card()
		elif world_map.map_open(self):
			world_map.toggle(self)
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
		KEY_G:
			world_screens.open_tab(self,"gear")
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
	_resource_flash = maxf(0.0, _resource_flash - delta)
	_tick_autonomy(delta)
	_apply_sim_events()
	if paused_game:
		return
	# What the hero stands at changes with the town's steps, or when a walk or a visit begins.
	var now:=[sim.clock.ticks,guided_return,sim.combat_active]
	if now!=_gather_seen:
		_gather_seen=now
		_update_risk_visuals()
		_refresh_gather_view()

var _gather_seen: Array=[]
## Turns of the simulation since the last picture.
var _slots_seen:=0
var _busy_frames:=0
## How far time is into the next step of the simulation, in seconds, at the moment of this picture: the pictures do
## not come at the same moments as the 60 beats a second in which the simulation moves on.
func view_ahead(slot: int=0) -> float:
	return sim.step_progress_seconds(slot)+_flow*Engine.get_physics_interpolation_fraction()/float(Engine.physics_ticks_per_second)
## Seconds of the simulation in one second.
var _flow:=1

## The same as a part of one step: 0 at the place before the step, 1 at the place after it.
func view_part(slot: int=0) -> float:
	return clampf(view_ahead(slot)/sim.fixed_step,0.0,1.0)

func _process(delta: float) -> void:
	if boot_ok:
		world_hq.frame(delta)
		if not paused_game: # in a pause everybody stays where he is
			for crew in sim.CREWS:
				Recruit.ticks[crew]=sim.ticks_of(sim.CREW_SLOT+crew)
				Recruit.parts[crew]=view_part(sim.CREW_SLOT+crew)
			player.sync_view(view_ahead(), delta)
			news.tick(delta)
			combat.frame(delta)
			world_pass.frame(delta)
			see_through.follow(player.global_position, overview.active, combat.near_foes)
		else:
			combat.bars.show_dark(0.0) # a pause in the dark moment shows the land
		world_cities.frame(delta)
		_update_camera(delta)
		hud.mini_map.follow(player.global_position, player.facing)
		if build_mode.active:
			_update_placement_guidance()
		if not paused_game:
			if _slots_seen!=0: # loads change hands in the steps of the simulation
				_show_worker_dropoffs()
			field_feedback.tick(delta)
			_animate_buildings(delta)
		_update_dropoff_arrow()
		resource_view.refresh(sim)
		if not paused_game:
			resource_view.animate(delta)
		if autosave_enabled and not paused_game:
			save_elapsed+=delta
			if save_elapsed>=10.0:
				_save_soon()
		# Saving and the HUD keep out of the frames with much of a step in them, unless every frame is like that.
		var quiet:=_slots_seen<=2
		_slots_seen=0
		_busy_frames=0 if quiet else _busy_frames+1
		var free_frame:=quiet or _busy_frames>4
		# The copy is taken between two steps, not in the middle of one.
		if free_frame and _save_waits() and (sim.between_steps() or not _save_copy.is_empty() or paused_game or save_elapsed>SAVE_GAP+1.0):
			_save_step()
			free_frame=false
		elif free_frame:
			_warm_next()
		_hud_elapsed += delta
		hud_done=0
		if not free_frame and _hud_elapsed<0.2:
			return
		# While a finger is on a list (or it rolls on) the numbers wait: no hitch, and no row made anew under the finger.
		if TouchScroll.touched or TouchScroll.moving:
			if _hud_elapsed >= 2.0: # held for long: everything at once, as one part each time would take half a minute
				_update_hud()
				_update_region_labels()
				_hud_elapsed = 0.0
			return
		# In fast time only one frame in three is free: such a frame does more.
		_hud_step(maxf(delta, _hud_elapsed * 0.65))
		_hud_elapsed = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and _save_task>=0:
		_end_save()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and boot_ok:
		var asked = AskCard.front(get_tree())
		if asked != null:
			asked.back()
		elif guide_open:
			close_guide()
		elif hud.menu.visible:
			hud.close_menu()
		elif management_open:
			set_management(false)
		elif not selection.is_empty():
			close_card()
		elif world_map.map_open(self):
			world_map.toggle(self)
		else:
			toggle_pause()
		return
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_WM_CLOSE_REQUEST) and boot_ok:
		mobile.cancel()
		if guide_open:
			guide_was_paused=true
		if not paused_game:
			toggle_pause()
		_save_if_enabled(true)

## Move the hero (sim and view together) for restore, fixtures and guided placement.
func place_hero(point: Vector3) -> void:
	player.place(point)

const PLANNING_TABS := WorldScreens.PLANNING_TABS
const PLANNING_STRATEGY := ["build_mode", "side_mode", "buy_blueprint", "place", "place_near", "pave", "claim", "upgrade_building", "cancel_plan", "reorder_plan", "cancel_plans", "wall_side", "raise_side", "undo_side"]

func _planning_available() -> bool:
	return paused_game and boot_ok and not guide_open

func manage_available() -> bool:
	return boot_ok and (not guided_return or _planning_available())

func in_safe_zone() -> bool:
	return sim.in_safe_zone()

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
	var ok:=bool(stored["ok"])
	# The goods fly in with their number.
	notice="" if ok or not _full_store().is_empty() else str(stored["reason"])
	_dropoff_wanted=ok and _dropoff_wanted and inventory.cargo_total()>0
	_update_hud()
	return ok

## The Deposit button shows on the HQ pad or at a depot while the backpack holds goods to store.
func _deposit_offered() -> bool:
	return not HeroWork.storage_in_reach(sim).is_empty() and not sim.combat_active and HeroWork.depositable(sim)>0

## Turn sim facts into sound, text and effects. Views never change sim state here.
func _apply_sim_events() -> void:
	for event in sim.drain_events():
		for t in rhythm.on_event(self,event):
			news.tell(str(t[0]),str(t[1]))
		if world_trips.apply_event(event) or world_squads.apply_event(event) or world_out.apply_event(event):
			continue
		if combat.apply_event(event) or world_land.apply_event(event) or world_pass.apply_event(event) or world_cities.apply_event(event):
			continue
		match event["type"]:
			"paths_changed":
				_refresh_path_tiles()
			"revealed":
				var info: Array=settlement.region_info(event["section"])
				var nest_here: Dictionary=sim.nests.nest_at(event["section"])
				var found_nest: bool=not nest_here.is_empty() and not nest_here["cleared"]
				if not _told_lands.has(settlement.land.squares(event["section"]).max()): # the other half of a land is no news
					_told_lands[settlement.land.squares(event["section"]).max()]=true
					news.tell("Discovered %s%s" % [info[0], " · %s" % nest_here["name"] if found_nest else ""], "⚑", "land")
				_refresh_fog()
				combat.refresh_nest_views()
				world_pass.refresh()
				world_land.refresh()
			"neighbor_found":
				var d: Dictionary=sim.neighbors.def(str(event["id"]))
				news.tell("Found %s" % d["name"], "⚑", "village:%s" % event["id"])
				_refresh_neighbor_views()
			"order_new":
				rhythm.news.append("%s wants %s" % [sim.neighbors.def(str(event["id"]))["name"], str(event["good"]).replace("_", " ")])
			"order_done":
				news.tell("%s: order done" % sim.neighbors.def(str(event["id"]))["name"], "✦")
				# The coins, over the hero: he is always on the screen, the village may be far away.
				if int(event["coins"]) > 0:
					field_feedback.show_picture("+%d" % int(event["coins"]), Kit.texture("coins"), sim.hero.position, Kit.GOLD, Color.WHITE, Feedback.REWARD)
				sound.feedback("complete")
				_save_soon()
			"friendship_level":
				var friend: Dictionary=sim.neighbors.def(str(event["id"]))
				news.tell("%s: %s" % [friend["name"],sim.neighbors.level_name(int(event["level"]))],"●","friend:%s:%d" % [event["id"],int(event["level"])])
				_save_soon()
			"neighbor_opened":
				_save_soon() # day_rhythm tells it
			"wanderer_arrived":
				_admit_recruit(int(event["id"]))
				if event.get("source", "") == "migrant":
					var from:=str(event.get("village_name", "a village"))
					news.tell("1 newcomer from %s|%%d newcomers from %s" % [from, from], "✦", "arrivals:%s:%d" % [from, sim.clock.day_index()], 1)
				else:
					news.tell("1 newcomer|%d newcomers", "✦", "arrivals:%d" % sim.clock.day_index(), 1)
				if event.has("hint"):
					news.tell(str(event["hint"]), "➤")
			"tier_reached":
				news.tell("Reached %s" % str(event["tier"]).capitalize(), "✦")
				_fill_warm_up() # new buildings to choose from
				# A moment, not just a line: the chime and the name over the HQ.
				sound.feedback("complete")
				field_feedback.show_value(str(event["tier"]).to_upper()+"!", settlement.HQ+Vector3(0,1.2,0), Color("#f2ce85"))
				Fx.puff(self, settlement.HQ+Vector3(0,0.4,0), Color("#f2ce85"), 16, 0.07, 1.6, 0.9)
			"ambitions_open":
				news.tell("Ambitions open", "✦", "ambitions_open")
			"ambition_done":
				news.tell("Ambition done: %s · %s" % [str(event["text"]), str(event["reward"])], "✦", "ambition:%d" % int(event["id"]))
				sound.feedback("complete")
				_save_soon()
			"winter_coming":
				# Stage 3: the calm warning comes two days ahead (day_rhythm); this is a line in the dawn card.
				rhythm.news.append("Winter starts tomorrow")
			"plan_started":
				_rebuild_sites()
				_save_soon()
			"auto_staff":
				if bool(event["enabled"]):
					news.tell("Your people pick their own jobs now", "✦")
			"site_completed":
				_rebuild_sites()
				_sync_buildings()
				sound.feedback("built", event.get("point"))
				celebrate_built(event)
				_save_soon()
			"hero_cut":
				for i in event["targets"].size():
					resource_view.hit(str(event["targets"][i]), i, true)
				player.gather(str(event["kind"]), 0.06)
				sound.run_up("gather", 1)
			"hero_gathered":
				_resource_flash = 0.16
				_hit_ids.clear()
				for id in event["targets"]:
					_hit_ids[id] = true
					resource_view.hit(str(id), _hit_ids.size() - 1)
				if _hit_ids.size() > 2:
					camera_kick(0.05)
				player.gather(str(event["changes"].keys()[0]) if not event["changes"].is_empty() else "", 0.06)
				sound.run_up("gather", _hit_ids.size())
				var column:=0
				for kind in event["changes"]:
					field_feedback.show_picture("+%d" % int(event["changes"][kind]),Kit.good_texture(str(kind)),sim.hero.position+Vector3(0.9*column,0.0,0),Color("#ffdc8b"))
					column+=1
			"auto_stored":
				# What a machine or a Camp near you made, on its way into storage (nobody carries it).
				var made_at: Vector3=sim.stations[event["id"]].point if sim.stations.has(event["id"]) else inventory.holder_position(str(event["id"]))
				if Rules.planar_delta(sim.hero.position,made_at).length()<=AUTO_STORED_SEEN:
					field_feedback.show_picture("+%d" % int(event["amount"]),Kit.good_texture(str(event["good"])),made_at,Color("#b6e0a2"))
			"hero_deposited":
				if int(event["healed"])>0:
					field_feedback.show_value("+%d HP" % int(event["healed"]),sim.hero.position,Color("#b6e0a2"))
				if int(event["amount"])>0:
					field_feedback.show_value("+%d STORED" % int(event["amount"]),sim.hero.position,Color("#b6e0a2"))
					sound.feedback("deposit")
					_save_if_enabled()
	_apply_rhythm()

## Fixture/compat entry: advance the hero's passive work by delta, then refresh the view text.
func _update_gather(delta: float) -> void:
	_sync_sim_inputs()
	sim.hero_work.update_gather(sim,delta)
	_apply_sim_events()
	_refresh_gather_view()

## Interaction text and node highlights derived from sim state (no state changes).
func _refresh_gather_view() -> void:
	_mark_work(HeroWork.nearest(sim) if not guided_return and not sim.combat_active else null)
	var stall := sim.neighbors.at_post()
	if not stall.is_empty() and not guided_return:
		_highlight([])
		interaction = "Trade at %s’s stall." % sim.neighbors.def(stall)["name"]
		return
	if guided_return:
		_highlight([])
		interaction = "Walking to "+guide_destination+" · move to take over"
		return
	var station = HeroWork.nearby_station(sim)
	if station != null:
		_highlight([])
		var title: String = settlement.spec(station.kind).get("name", station.kind)
		if not HeroWork.is_stationary(sim):
			interaction = title + " · stop to operate"
		else:
			interaction = title + " · " + _station_status(station) + _help_line(station)
		return
	var holder := HeroWork.storage_in_reach(sim)
	if not holder.is_empty() and inventory.holder_free(holder) == 0 and inventory.cargo_total() > 0:
		_highlight([])
		interaction = "Storage full"
		return
	if _return_offered():
		_highlight([])
		interaction = "Return supplies unloads only reserved station goods"
		return
	if in_safe_zone():
		_highlight([])
		if HeroWork.depositable(sim)>0:
			interaction = "SAFE HQ · tap Deposit to store your cargo"
		else:
			# First minutes: say how the hero gathers until the opening deliveries are done.
			interaction = "" if free_play else ("SAFE HQ · walk past trees or scrap to gather" if not hud.deposits_complete else "SAFE HQ · you recover here")
		return
	if not holder.is_empty():
		_highlight([])
		interaction = "Storage · tap Deposit to store your cargo" if HeroWork.depositable(sim) > 0 else "Storage · nothing to deposit"
		return
	if inventory.cargo_total() >= inventory.cargo_capacity:
		_highlight([])
		interaction = _full_bag_line()
		return
	var targets: Array = sim.hero_work.taking(sim)
	_highlight(targets)
	if not targets.is_empty():
		# The swing starts early enough to land just when the goods come.
		var left: float=sim.hero_work.swing_seconds(sim,str(targets[0]["kind"]))-gather_elapsed
		if left<=0.38 and left>0.05:
			player.gather(str(targets[0]["kind"]), left)
	if targets.is_empty():
		interaction = "" if free_play else "Explore wood, scrap and food clusters."
		return
	interaction = _gather_preview(targets, inventory.cargo_capacity - inventory.cargo_total())

func _store_name(holder: String) -> String:
	return "HQ" if holder == Inventory.HQ_ID else BuildingInfo.name_of(config["content"], Hubs.kind_of(holder))

## The store in reach while the bag holds goods and storage has no room; "" otherwise.
func _full_store() -> String:
	var here := HeroWork.storage_in_reach(sim)
	return here if not here.is_empty() and inventory.holder_free(here) == 0 and HeroWork.depositable(sim) > 0 else ""

## The nearest door to storage: {id, point, metres}, {} when storage is full.
func nearest_dropoff() -> Dictionary:
	var best := {}
	if inventory.free_storage() == 0:
		return {}
	for id in inventory.holder_ids():
		var point := _deposit_center if id == Inventory.HQ_ID else inventory.holder_position(id)
		var metres := Rules.planar_delta(sim.hero.position, point).length()
		if best.is_empty() or metres < float(best["metres"]):
			best = {"id": id, "point": point, "metres": metres}
	return best

## A full bag says where to go: the name and distance here, the way as an arrow on the ground.
func _full_bag_line() -> String:
	var spot := nearest_dropoff()
	if spot.is_empty():
		return "Bag full · storage full"
	return "Bag full → %s %d m" % [_store_name(spot["id"]), roundi(float(spot["metres"]))]

var _dropoff_arrow: MeshInstance3D
## "Full" was tapped: the arrow stays until the bag is empty or the hero stands at a store with room.
var _dropoff_wanted := false
var _dropoff_stand: Array = []
var _dropoff_here := ""
func _update_dropoff_arrow() -> void:
	# Asked every frame, and looking for the store reads the whole town: only when he has moved or the town has changed.
	var stand := [sim.hero.position, settlement.get_instance_id(), settlement.revision]
	if stand != _dropoff_stand:
		_dropoff_stand = stand
		_dropoff_here = HeroWork.storage_in_reach(sim)
	var here := _dropoff_here
	if _dropoff_wanted and (HeroWork.depositable(sim) == 0 or (not here.is_empty() and inventory.holder_free(here) > 0)):
		_dropoff_wanted = false
	var wanted := _dropoff_wanted or (here.is_empty() and inventory.cargo_total() >= inventory.cargo_capacity) or (not here.is_empty() and inventory.holder_free(here) == 0 and HeroWork.depositable(sim) > 0)
	wanted = wanted and not guided_return and not build_mode.active and not overview.active
	var spot := nearest_dropoff() if wanted else {}
	if spot.is_empty():
		if _dropoff_arrow != null:
			_dropoff_arrow.hide()
		return
	if _dropoff_arrow == null:
		_dropoff_arrow = _create_placement_arrow()
		_dropoff_arrow.name = "DropoffArrow"
		(_dropoff_arrow.material_override as StandardMaterial3D).albedo_color = Color("#f2ce85")
	var way := Rules.planar_delta(player.global_position, spot["point"])
	if way.length() < 0.5:
		_dropoff_arrow.hide()
		return
	_dropoff_arrow.position = Vector3(player.global_position.x, 0.12, player.global_position.z) + way.normalized() * 1.5
	_dropoff_arrow.rotation.y = atan2(way.x, way.z)
	_dropoff_arrow.show()

## The hero's work comes on top of the machine's own people, so say who they help.
func _help_line(station) -> String:
	if station.state != "working":
		return ""
	for w in sim.workers:
		if w.state == "operating" and str(w.job.get("station", "")) == station.id:
			return " · you help %s" % w.person_name
	return " · you speed it up" if station.own_rate() > 0.0 else ""

## A frame on the ground around the one machine or site the hero works right now.
var _work_mark: Node3D
var _work_mark_for := Rect2()
func _mark_work(target) -> void:
	if target == null or not target.footprint.has_area():
		if _work_mark != null:
			_work_mark.visible = false
		return
	if _work_mark == null:
		_work_mark = Node3D.new()
		add_child(_work_mark)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("#ffd75e")
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for i in 4:
			var bar := MeshInstance3D.new()
			bar.mesh = BoxMesh.new()
			bar.material_override = paint
			bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_work_mark.add_child(bar)
	_work_mark.visible = true
	var plot: Rect2 = Recruit.seen_rects.get(target.anchor, target.footprint) if sim.stations.has(target.id) else HeroWork.touched_rect(sim,target)
	if plot == _work_mark_for:
		return
	_work_mark_for = plot
	var box := plot.grow(0.22)
	var mid := box.get_center()
	for i in 4:
		var bar: MeshInstance3D = _work_mark.get_child(i)
		var along := i < 2
		bar.mesh.size = Vector3(box.size.x + 0.1, 0.05, 0.1) if along else Vector3(0.1, 0.05, box.size.y + 0.1)
		bar.position = Vector3(mid.x, 0.09, box.position.y if i == 0 else box.end.y) if along else Vector3(box.position.x if i == 2 else box.end.x, 0.09, mid.y)

func _station_status(station) -> String:
	match station.state:
		"working":
			return "operating · %d%%" % clampi(int(station.progress / station.work_seconds * 100.0), 0, 100)
		"waiting_input":
			var missing: PackedStringArray = []
			for good in station.recipe_in:
				var amount := int(station.recipe_in[good]) - int(station.input.get(good, 0))
				if amount > 0:
					missing.append("%d %s" % [amount, str(good).replace("_", " ")])
			if not missing.is_empty():
				return "needs " + ", ".join(missing)
		"output_full":
			return "it is full · storage has no room"
		"stock_reached":
			return "stock target reached"
	return "starting work"

## The nearby list already has harvest order. Preview only the units that fit.
func _gather_preview(targets: Array, room: int) -> String:
	var amounts := {}
	for target in targets:
		if room <= 0:
			break
		var units := mini(room, sim.fields.units_of(str(target["id"])))
		amounts[target.kind] = int(amounts.get(target.kind, 0)) + units
		room -= units
	var goods: PackedStringArray = []
	for kind in amounts:
		goods.append("+%d %s" % [amounts[kind],kind])
	return "AUTO-GATHER  ·  " + "   ".join(goods)

## Missing-supplies icon over unsupplied houses; tier badge for supplied ones (facts, not buttons).
func _refresh_house_icons() -> void:
	if building_root==null:
		return
	for key in _building_views:
		var view: Dictionary=_building_views[key]
		if not view.has("house"):
			view["house"]=sim.housing.house_id(view["item"]) if sim.housing.is_house(view["item"]) else ""
		var hid: String=view["house"]
		if hid=="":
			continue
		var building: Dictionary=view["item"]
		var group: Node=view["group"]
		var supplied: bool = sim.housing.supplied(hid)
		var supply: Sprite3D=group.get_node_or_null("SupplyIcon")
		var badge: Sprite3D=group.get_node_or_null("TierIcon")
		if supply!=null:
			if supply.texture==null:
				supply.texture=Pictures.of("res://assets/ui/icons/facts/missing_supplies.svg")
			supply.visible = not supplied
		if badge!=null:
			var tier_name: String=sim.housing.house_tier(building)
			badge.visible = supplied
			if badge.visible and badge.get_meta("tier","")!=tier_name:
				badge.texture=Pictures.of("res://assets/ui/icons/tiers/%s.svg" % tier_name)
				badge.set_meta("tier",tier_name)

## Station fact icons: waiting for input, output full, no operator (hidden while working).
const STATION_STATE_ICONS:={"waiting_input":"waiting_for_input","output_full":"output_full","no_operator":"no_operator","stock_reached":"stock_reached"}
# Which stopped machines made enough: asked again once a second, it reads every person.
var _made_enough: Dictionary={}
var _made_enough_at:=-1
## `turn` of `turns`: only these machines (0 of 1: all).
func _refresh_station_icons(turn: int=0,turns: int=1) -> void:
	if building_root==null:
		return
	if turn==0:
		world_land.dress.refresh(self)
	if sim.clock.ticks/10!=_made_enough_at:
		_made_enough_at=sim.clock.ticks/10
		_made_enough.clear()
	# What the town uses a day is the same for every icon: worked out once for all of them.
	sim.job_board.begin_step()
	var counts: Dictionary={}
	var planes:=camera.get_frustum() if camera!=null and camera.is_inside_tree() else []
	var ids: Array=sim.station_ids()
	for i in range(turn,ids.size(),turns):
		var sid: String=ids[i]
		var group: Node=building_root.get_node_or_null(sid)
		if group==null:
			continue
		var icon: Sprite3D=group.get_node_or_null("StateIcon")
		if icon==null:
			continue
		var station=sim.stations[sid]
		var state: String=sim.machine_state(sid)
		MachineLife.update(group,station.kind,Recruit.seen_rects.get(station.anchor,station.footprint),station.point,icon.position.y-1.25,state=="working",sim.hero.position,planes)
		var key: String=STATION_STATE_ICONS.get(state,"")
		# Nobody works here because enough is made: no warning sign for that.
		if key in ["no_operator","waiting_for_input"]:
			if not _made_enough.has(sid):
				if counts.is_empty():
					counts=sim.job_board.town_counts()
				_made_enough[sid]=sim.job_board.limit_reached(station,counts)
			if _made_enough[sid]:
				key="stock_reached"
		icon.visible=key!=""
		if icon.visible and icon.get_meta("state","")!=key:
			icon.texture=Pictures.of("res://assets/ui/icons/facts/%s.svg" % key)
			icon.set_meta("state",key)
	sim.job_board.end_step()

## Fade once across dusk and dawn. Cool moonlight preserves road and roof silhouettes.
func _update_daylight() -> void:
	if _sun==null or _environment==null:
		return
	var clock=sim.clock
	var t:=clock.tick_of_day()
	var ramp:=60.0
	var night:=0.0
	if sim.daynight.enabled:
		if t<int(ramp) and clock.day_index()>0:
			night=1.0-smoothstep(0.0,ramp,float(t))
		else:
			night=smoothstep(-ramp,ramp,float(t-clock.daylight_ticks))
	var winter:=1.0 if clock.season()=="winter" else 0.0
	_sun.light_energy=lerpf(LookPass.SUN_ENERGY,0.36,night)*LookPass.sun_gain
	_sun.light_color=LookPass.SUN_COLOR.lerp(Color("#cfe0f2"),winter*0.6).lerp(Color("#91b3ec"),night)
	_environment.ambient_light_energy=lerpf(LookPass.AMBIENT_ENERGY,0.48,night)
	_environment.ambient_light_color=LookPass.AMBIENT_COLOR.lerp(Color("#aec7f5"),winter*0.4+night*0.6)
	# Snow comes and goes in the first seconds of the day, not from one picture to the next.
	var snow:=winter
	if clock.day_index()>0 and t<SNOW_TICKS:
		snow=lerpf(1.0 if clock.season_at(clock.day_index()-1)=="winter" else 0.0,winter,snappedf(float(t)/SNOW_TICKS,0.02))
	LookPass.set_winter(self,snow)
	TownLook.set_night(night)
	Backdrop.set_daylight(self,night,winter)

const SNOW_TICKS:=100
## Heights of the dirt, worn and paved tiles: above claimed land (0.025; at the same height they flickered, owner,
## 2026-12-26) and below the shadows, rings and marks on the ground (from 0.05 up), which must stay in sight.
const PATH_HEIGHTS:=[0.033,0.037,0.012]
## The cobble stones are made 0.07 high and laid at half of that.
const PAVED_THICK:=0.5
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
			# Stage 3: paved cells are laid stone (a cobble tile), so paving reads differently from a worn path.
			# Beauty pass (2026-12-20): dirt and worn cells are soft-edged patches that merge into one trail.
			var tile: Mesh=TownLook.cobble_tile() if tier==2 else WorldProps.soft_path_mesh()
			if tier==2:
				layer.material_override=TownLook.accent_material()
			else:
				layer.material_override=WorldProps.soft_path_material(tier)
				LookPass.add_ground(self,layer.material_override)
				layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
			if int(cells[cell])==tier+1 and not settlement.occupied.has(cell):
				picked.append(cell)
		var multimesh: MultiMesh=_path_layers[tier].multimesh
		multimesh.instance_count=picked.size()
		for i in range(picked.size()):
			var center: Vector3=settlement.cell_center(picked[i])
			multimesh.set_instance_transform(i,Transform3D(Basis().scaled(Vector3(1,PAVED_THICK if tier==2 else 1.0,1)),Vector3(center.x,PATH_HEIGHTS[tier],center.z)))

## The first mesh of a static glb, with the shared palette material (view only; null if missing).
func _glb_mesh(path: String) -> Mesh:
	if not FileAccess.file_exists(path):
		return null
	var packed:=Baked.scene(path)
	if packed==null:
		return null
	var scene:=packed.instantiate()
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

## "Build more storage" (Town > Storage when full): the Build sheet on its Store buildings.
func open_store_builds() -> void:
	if not manage_available():
		return
	set_management(true, "build")
	strategy_panel._show_view("store")

## Presentation only: a finished building gets a dust burst and its name floating up from the spot.
func celebrate_built(event: Dictionary) -> void:
	var at: Variant = event.get("point")
	if not at is Vector3 or str(event.get("kind","")) == "paving":
		return
	Fx.puff(self, at + Vector3(0, 0.3, 0), Fx.DUST, 14, 0.07, 1.3, 0.8)
	for b in settlement.buildings:
		if b["kind"] == str(event.get("kind","")) and (b["access"] as Vector3).is_equal_approx(at):
			combat.raise(b["anchor"])
	field_feedback.show_value(str(event["kind"]).replace("_", " ").capitalize() + " built", at, Color("#f2ce85"))

## Presentation only: when a person's load goes into a store, "+N wood" rises from them (read from the
## sim, never written). Loads handed to sites, stations or houses are not shown.
var _seen_cargo := {}
var town_needs := TownNeeds.new()
var tower_marks := TowerMarks.new()
func _show_worker_dropoffs() -> void:
	for worker in sim.workers:
		var before: Array = _seen_cargo.get(worker.recruit_id, [0, ""])
		var now: int = worker.cargo
		if now < int(before[0]) and str(before[1]) != "" and settlement.holder_id_at(worker.position) != "":
			field_feedback.show_value("+%d %s" % [int(before[0]) - now, str(before[1])], worker.position, Color("#b6e0a2"))
		_seen_cargo[worker.recruit_id] = [now, worker.cargo_kind]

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
var _touch_seen: Array=[]
## Phone sizes (WO-22). Everything after a start or a new text size (tick -1000); later only what is on screen:
## at once when a sheet or pop-up opens, else once a second, because rows and cards appear at runtime.
func _apply_touch_sizes() -> void:
	var everything:=_touch_pass_tick<0
	var seen:=[management_open,hud.management_tab,hud.menu.visible,hud._menu_page]
	if not everything and seen==_touch_seen and sim.clock.ticks>=_touch_pass_tick and sim.clock.ticks-_touch_pass_tick<10:
		return
	_touch_seen=seen
	_touch_pass_tick=sim.clock.ticks
	for ui_root in [hud,faction_panel,strategy_panel,facts_panel,_chains_panel,routes_panel,_autonomy_panel,selection_card,skills_panel,trips_panel,gear_panel,build_mode,mobile]:
		if ui_root!=null:
			TouchSizes.apply(ui_root,text_scale(),not everything)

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
	_grant_free_blueprints()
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
				news.tell("New: %s" % UiProgress.NAV_NAMES[key],"✦","new:%s" % key)
## Everything the screen says, in parts. `_update_hud` does all of them at once (after a tap, and for tests); while
## the game runs `_hud_step` does one in a frame, so that no single picture has to wait for all of them.
const HUD_PARTS := ["_hud_progress", "_hud_houses", "_hud_machines", "_hud_top", "_hud_sheets", "_hud_land", "_hud_goal", "_hud_goods", "_hud_strip", "_hud_places", "_hud_offers", "_hud_buttons", "_hud_maps"]
var _hud_next := 0
## Parts done in the last frame (tests).
var hud_done := 0

func _update_hud() -> void:
	for part in HUD_PARTS:
		if part == "_hud_machines":
			_refresh_station_icons()
		else:
			call(part)
	_hud_next = 0

## One part in a frame, up to three when there are few frames: a whole round takes about a quarter of a second. Few
## frames also mean a phone with much to do, so after HUD_TIME the rest waits for the next picture: more work in each
## slow frame would make every frame slower still.
const HUD_TIME := 4000
func _hud_step(delta: float) -> void:
	var began := Time.get_ticks_usec()
	var most := clampi(ceili(delta * 45.0), 1, 3)
	hud_done = 0
	while hud_done < most and (hud_done == 0 or Time.get_ticks_usec() - began < HUD_TIME):
		hud_done += 1
		call(HUD_PARTS[_hud_next])
		if _hud_next == 0: # these two say who of the names over the land is seen: never one without the other
			_update_region_labels()
		_hud_next = (_hud_next + 1) % HUD_PARTS.size()
	# After a short part there is time for a bit of the list of needs. When that list gets old it does not wait for one:
	# a slow phone has no short parts.
	if town_needs.late(sim):
		town_needs.look(sim)
		for i in most - 1:
			if Time.get_ticks_usec() - began >= HUD_TIME:
				break
			town_needs.look(sim)
	elif Time.get_ticks_usec() - began < 300:
		town_needs.look(sim)

func _hud_progress() -> void:
	_update_ui_progress()
	_refresh_world_labels()
	_update_daylight()
	_refresh_lamp_pools()

func _hud_houses() -> void:
	_refresh_house_icons()
	tower_marks.refresh(self)
	var on: Dictionary=sim.gear.worn
	player.set_equipment(strategy.bag,str(sim.gear.weapon()["kind"]),str(sim.gear.items[on["armour"]]["kind"]) if on["armour"]>0 else "",str(sim.gear.items[on["shoes"]]["kind"]) if on["shoes"]>0 else "")

## One machine in three in each round while the game runs: how many people work where is a long question.
func _hud_machines() -> void:
	_machine_turn=(_machine_turn+1)%3
	_refresh_station_icons(_machine_turn,3)
var _machine_turn := 0

func _hud_top() -> void:
	# Free play only (Standard mode keeps its goal row): what is stuck, never what to do next.
	var needs: int = town_needs.rows(sim).size() if free_play and not (guided_return or guide_open or build_mode.active) and str(autonomy.goal).is_empty() else 0
	hud.update_top({"hp": hp, "max_hp": int(config["player"]["max_hp"]), "fighting": encounter_active, "building": build_mode.active, "needs": needs})
	var attack: Dictionary=sim.raids.view()
	attack["things"]=combat.things_of(attack["leaves"])
	hud.update_attack(attack)
	var date_now:=sim.clock.describe()
	hud.update_clock(str(date_now["season"]), int(date_now["day_of_year"]), bool(date_now["night"]))
	hud.update_save_status(save_status)
	hud.menu_button.disabled = guide_open

func _hud_sheets() -> void:
	# Closed pop-ups cost nothing; open ones are read twice a second.
	_popup_tick += 1
	if _popup_tick % 2 == 0:
		if hud.inventory_open():
			_refresh_inventory()
		elif hud.clock_open():
			hud.forecast_label.text = FactsPanel.forecast_text(sim.facts.forecast())
	if management_open and hud.management_tab == "cache":
		hud.update_cache(inventory.cache_snapshot(), inventory.cache_total(), inventory.cache_capacity, in_safe_zone() and not paused_game)
	if management_sheet != null:
		management_sheet.paused_hint = paused_game
	faction_panel.show_auto_jobs(sim.autostaff.enabled)
	var people_open: bool = management_open and hud.management_tab=="faction"
	faction_panel.refresh(faction,recruits,people_open,settlement,false,sim.job_board,sim.role_facts() if people_open else {},_housing_text() if people_open else "",sim.jobs_snapshot() if people_open else {})
	strategy_panel.refresh(settlement,hud.management_tab,management_open and (not paused_game or hud.management_tab=="build"),_actor_points(),settlement.waiting() if management_open and hud.management_tab=="build" else ([] as Array[Dictionary]))
	var auto_open: bool=management_open and hud.management_tab=="auto"
	if auto_open or _autonomy_panel!=null:
		autonomy_panel.refresh(self,auto_open)
	facts_panel.refresh(self,management_open and hud.management_tab=="facts")
	var chains_open: bool=management_open and hud.management_tab=="chains"
	if chains_open or _chains_panel!=null:
		chains_panel.refresh(self,chains_open)
	army_panel.refresh(self, management_open and hud.management_tab == "army")
	explore_panel.refresh(self, management_open and hud.management_tab == "explore")
	var segments_view:="facts" if management_open and hud.management_tab=="facts" else ""
	if segments_view!=_segments_for:
		_segments_for=segments_view
		management_sheet.set_segments(FactsPanel.MODES if segments_view=="facts" else [],facts_panel.mode)

func _hud_land() -> void:
	world_hq.update_view()
	world_trade.update_view()
	world_skills.update_view()
	world_trips.update_view()
	world_gear.update_view()
	hud.update_skills_badge(skills_panel != null and skills_panel.can_learn)

func _hud_goal() -> void:
	if not free_play:
		hud.update_next_goal(settlement.opening_complete(faction.first_assigned),settlement.has_store(),settlement.owned.size(),faction.first_assigned)
	_update_goal_ribbon()
	if guided_return:
		hud.objective_line.text="Walking to "+guide_destination+" · move to cancel"
	# M2-12: the first-10-minutes steps own the goal row unless a raid, a walk or a recovery does.
	if ui_teaching.active(self) and not (guided_return) and hud.deposits_complete:
		hud.objective_line.text=ui_teaching.line(self)
		hud.update_goal_progress(ui_teaching.fraction())
	hud.update_observation(autonomy.speed,autonomy.goal,autonomy.run_elapsed,_can_accelerate())
	# Free play: the goal row only carries a fight, a walk or a timed run.
	hud.goal_row.visible=not free_play or guided_return or not str(autonomy.goal).is_empty()
	if guide_open:
		guide.refresh(self)

func _hud_goods() -> void:
	hud.tabs.visible = not guide_open and not build_mode.active
	hud.strip.visible = hud.tabs.visible and not management_open and not overview.active
	hud.gather_bar.visible = hud.strip.visible
	# What the town has stays in sight while you decide in a sheet what to do with it.
	hud.goods.visible = hud.tabs.visible and not overview.active
	if hud.goods.visible:
		hud.goods.refresh(sim, text_scale())

func _hud_strip() -> void:
	if hud.strip.visible:
		hud.strip.refresh(sim, text_scale())
		hud.gather_bar.refresh(sim.hero_work.leaves)

func _hud_places() -> void:
	_update_sites_view()
	_leave_card()
	_refresh_selection()
	_apply_touch_sizes()
	_refresh_route_markers()
	_update_build_ghost()
	_refresh_camp_preview()

## Worked out here, shown by the buttons in the next frame.
func _hud_offers() -> void:
	_offers(5)

func _hud_buttons() -> void:
	var first: Dictionary=config["objectives"]["first_deposit"]
	hud.update_notice(inventory.deposited_snapshot() if settlement.land.city=="" else first, first, _pill_text(), notice)
	var margins := SafeArea.margins(get_viewport())
	hud.set_legacy_tabs(sim.difficulty!="relaxed")
	hud.position_tabs()
	var panel_top: float = hud.hud_bottom() + 8.0
	world_screens.layout_panels(self, margins, panel_top)
	if selection_card.visible and selection_card.get_global_rect().intersects(hud.interaction_pill.get_global_rect()):
		hud.interaction_pill.hide()
	mobile.set_navigation_inset(hud.navigation_height())
	var site:=risk.site_near(sim.hero.position) if not encounter_active else -1
	var offers: Array=_offers()
	mobile.covered=hud.menu.visible and hud.menu.get_global_rect().end.y>mobile.buttons_top()
	mobile.refresh(in_safe_zone(),paused_game or management_open or build_mode.active,Threats.SITE_NAMES[site] if site>=0 else "",guided_return,offers[0],_deposit_offered(),_return_offered(),offers[1])
	mobile.show_full(not _full_store().is_empty())
	mobile.manage_button.hide()
	if manage_available() and not paused_game and not management_open and not build_mode.active:
		if world_trade.stall_available(sim.context_snapshot()):
			mobile.show_context("stall", "Trade")
	if hud.side_buttons != mobile.any_button():
		hud.side_buttons = mobile.any_button()
		hud.position_tabs()
	world_map.refresh(self) # the open map hides the buttons and the line again

func _hud_maps() -> void:
	hud.mini_map.refresh(self)

## The line over the joystick only says what a picture cannot: the world already floats +3 and the
## Store button speaks for itself. `interaction` keeps the whole text.
func _pill_text() -> String:
	if build_mode != null and build_mode.active:
		return ""
	if interaction.begins_with("AUTO-GATHER") or interaction.begins_with("Trade at ") or interaction.begins_with("Return supplies") or interaction == "Storage · nothing to deposit":
		return ""
	if free_play and (interaction.begins_with("SAFE HQ") or interaction.begins_with("Storage · tap")):
		return ""
	# "Sawmill · 45%": that it runs and who is there can be seen.
	return interaction.replace(" · operating", "").get_slice(" · you help", 0)

var _popup_tick := 0

## What a tapped good is: from where, for what, and which building to put up when nobody makes it.
func _good_info(good: String) -> Dictionary:
	var lines := BuildingInfo.good_lines(sim, good, {}).filter(func(l): return str(l).begins_with("Get it from") or str(l).begins_with("Used for"))
	var build := ""
	for maker in ProductionMap.makers(config["content"], good, sim):
		if maker["type"] == "gather" or settlement.building_count(str(maker["building"])) > 0:
			build = ""
			break
		if build == "" and strategy_panel.building_shown.call(str(maker["building"])):
			build = str(maker["building"])
	return {"lines": lines, "build": build if manage_available() else ""}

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

func _update_goal_ribbon() -> void:
	if free_play:
		hud.update_goal_progress(-1.0)
		return
	if not hud.deposits_complete or not faction.first_assigned:
		hud.update_goal_progress(-1.0)
		return
	# Stage 3 (M5-01): the Ambitions board opens when the goal row reaches the first tier step.
	if not sim.ambitions.active and not ui_teaching.active(self) and settlement.land.city=="":
		_run_command({"cmd": "ambitions", "action": "start"})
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
			# Stage 3 (two roads): the row names the next step on the shorter road to tools (EngineersRoad).
			hud.objective_line.text=EngineersRoad.goal_line(EngineersRoad.choose(EngineersRoad.facts(sim)),settlers,int(need2["settlers"]))
			hud.update_goal_progress((float(mini(settlers,int(need2["settlers"])))/float(need2["settlers"]))*0.8+(0.2 if l2 else 0.0))
		"engineers":
			var next: Dictionary=sim.housing.next_tier()
			var open: Array=next["needs"].filter(func(need): return not need["done"])
			hud.objective_line.text="Goal · Pioneers: %s" % (open[0]["text"] if not open.is_empty() else "at the next dawn")
			hud.update_goal_progress(1.0-float(open.size())/float(maxi(1,next["needs"].size())))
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
			steps.append("2 Tools: buy the smelter blueprint on its Build card (or in Ashforge)")
		else:
			steps.append("2 Tools: run the smelter + workshop yourself (stand at them) until housed Settlers do")
	if int(stock["medicine"])<1 and sim.station_ids().filter(func(k): return k.begins_with("herb_garden")).is_empty():
		steps.append("3 Medicine: build a herb garden on farmland")
	return "\n".join(steps) if not steps.is_empty() else "Keep the L2 house supplied with tools and medicine each day."

## A thin ring round what the hero is working on (one mesh for all).
var _ring_mesh: TorusMesh
func _ring(parent: Node3D, node_name: String, at: Vector3, color: Color) -> MeshInstance3D:
	if _ring_mesh==null:
		_ring_mesh=TorusMesh.new()
		_ring_mesh.inner_radius=0.72
		_ring_mesh.outer_radius=0.8
		_ring_mesh.rings=28
		_ring_mesh.ring_segments=3
	var ring:=MeshInstance3D.new()
	ring.name=node_name
	ring.mesh=_ring_mesh
	ring.scale.y=0.3
	ring.position=at
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color=color
	ring.material_override=paint
	parent.add_child(ring)
	return ring

## Rings under what the hero is working on.
const RINGS := 8
var _rings: Array[MeshInstance3D] = []
func _highlight(targets: Array) -> void:
	for i in _rings.size():
		var ring := _rings[i]
		var on: bool = i < targets.size() and sim.fields.nodes.has(targets[i]["id"])
		if ring.visible != on:
			ring.visible = on
		if not on:
			continue
		var at: Vector3 = sim.fields.nodes[targets[i]["id"]]["point"]
		ring.position = Vector3(at.x, 0.06, at.z)
		var mat := ring.material_override as StandardMaterial3D
		var tint := Color("#fff5d2") if _resource_flash > 0.0 and _hit_ids.has(targets[i]["id"]) else Color("#dfc26e")
		if mat.albedo_color != tint:
			mat.albedo_color = tint

## delta < 0 settles the camera at once (loads, teleports, build mode); per-frame calls ease.
func _update_camera(delta: float = -1.0) -> void:
	world_map.update_camera(self, delta)
	if title_page != null:
		title_page.aim(camera)
	elif world_hq != null:
		world_hq.aim(camera)
	if _kick > 0.0:
		_kick = maxf(0.0, _kick - maxf(delta, 0.0) * 0.6)
		camera.position += camera.global_transform.basis.x * sin(_kick * 160.0) * _kick + camera.global_transform.basis.y * cos(_kick * 130.0) * _kick

var _kick := 0.0
## A blow that lands is felt in the picture, a little.
func camera_kick(amount: float) -> void:
	_kick = maxf(_kick, amount)

## Free overview map (optional). The follow-cam on the hero is always the default.
func overview_unlocked() -> bool:
	return world_map.overview_unlocked(self)

## smooth: ease the camera between the follow view and the map (player input); otherwise settle at once.
func set_overview(on: bool, smooth: bool = false) -> bool:
	return world_map.set_overview(self, on, smooth)

## One zoom step from a pinch, magnify gesture or wheel (factor > 1 zooms in); see world_map.gd.
func camera_zoom(factor: float) -> void:
	world_map.camera_zoom(self, factor)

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
	var nest_pick: Dictionary=combat.select_at(point)
	if not nest_pick.is_empty():
		return nest_pick
	var special: Dictionary=world_land.select_at(point)
	if not special.is_empty():
		return special
	for node in sim.resource_nodes:
		if Rules.planar_delta(point,node["position"]).length()<=1.0:
			return {"type":"node","id":node["id"]}
	return {}

## A tap on the ground (on the Map: sections, villages and nests too; see world_map.gd).
func select_at_screen(screen: Vector2) -> bool:
	return world_map.select_at_screen(self, screen)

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

## The model for the selected person, building or field, {} when none (M2-07/M2-08).
func _card_model() -> Dictionary:
	match str(selection.get("type","")):
		"site":
			return site_card.model(self, str(selection["id"]), _armed_site != null and str(_armed_site.id) == str(selection["id"]))
		"worker":
			var person_model := CardData.person(self,int(selection["id"]),_pin_person==int(selection["id"]))
			WhyChain.decorate(self, selection, person_model, why_open())
			return person_model
		"building":
			var model := CardData.building(self, int(selection["id"]), _demolish_armed == int(selection["id"]))
			if paused_game and not model.is_empty():
				for button in model["buttons"]:
					if button["id"] == "demolish":
						button["disabled"] = true
			WhyChain.decorate(self, selection, model, why_open())
			if why_open():
				# The answer needs the room: with both, a machine's card would lie over the stick.
				model.erase("about")
			return model
		"node":
			return CardData.field(self,str(selection["id"]))
		"nest":
			return combat.card_model(int(selection["id"]))
	return world_map.card_model(self)

var site_card := SiteCard.new()
var _demolish_armed:=-1
## Stage 3: the dawn card, the winter warning, autosave at dawn and "what's new" (scripts/ui/day_rhythm.gd).
var rhythm:=DayRhythm.new()
## Which sheet view the sheet's Numbers | Storage switch is shown for ("" = none).
var _segments_for:=""
## A person waiting for the next tapped station or Camp to be pinned to (person card, M2-08); -1 = none.
var _pin_person:=-1

## M5-07: the selection whose "Why?" chain is open ("" = none); read-only, so it works while paused too.
var _why_for:=""
## A machine's "+3 planks" shows only this near the hero (m), so a big town stays calm.
const AUTO_STORED_SEEN := 14.0

func why_open() -> bool:
	return _why_for != "" and _why_for == var_to_str(selection)

func _card_action(id: String) -> void:
	if id=="why":
		_why_for="" if why_open() else var_to_str(selection)
		_refresh_selection()
		return
	if id.begins_with("look:"):
		look_up(id.get_slice(":",1),id.get_slice(":",2))
		return
	if id.begins_with("open_perk:"):
		# A locked recipe: the Skills sheet opens on the skill that teaches it.
		set_management(true, "skills")
		skills_panel.open_perk(id.trim_prefix("open_perk:"))
		_update_hud()
		return
	if world_map.card_action(self, id):
		_update_hud()
		return
	if paused_game and (not _planning_available() or id not in ["pin_person", "pin_cancel", "order_up", "order_down", "order_cancel", "limit_up", "limit_down", "staff_up", "staff_down", "upgrade", "upgrade_cancel", "limit_auto", "limit_none", "site_remove", "mark_high", "mark_normal", "mark_low"] and not id.begins_with("part_") and not id.begins_with("top_") and not id.begins_with("line_") and not id.begins_with("limit:") and not id.begins_with("open_perk:")):
		return
	if str(selection.get("type",""))=="nest":
		return
	if id=="site_buy":
		var bought: Dictionary=_run_command({"cmd":"deal","action":"buy_site","id":str(selection.get("id",""))})
		if bought["ok"]:
			_save_if_enabled()
		elif str(bought["reason"])!="":
			notice=str(bought["reason"])
		_refresh_selection()
		return
	if id=="site_remove":
		_cancel_selected_site()
		return
	if id.begins_with("mark_"):
		var place: Variant=null
		if selection.get("type")=="site" and sim.sites.has(selection["id"]):
			place=sim.sites[selection["id"]].anchor
		elif selection.get("type")=="building" and int(selection["id"])<settlement.buildings.size():
			place=settlement.buildings[int(selection["id"])]["anchor"]
		if _run_command({"cmd":"jobs","action":"mark","cell":place,"value":id.trim_prefix("mark_")})["ok"]:
			_save_if_enabled()
		_refresh_selection()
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
	if id.begins_with("style_") and sim.stations.has(sid):
		result=_run_command({"cmd":"style","kind":sim.stations[sid].kind,"way":id.trim_prefix("style_")})
	elif id.begins_with("part_"):
		world_trips.fit(sid if sim.stations.has(sid) else sim.trips.tower_spot(b["anchor"]),id.trim_prefix("part_"))
		_refresh_selection()
		return
	elif id.begins_with("top_"):
		result=_run_command({"cmd":"strategy","action":"place","id":id.trim_prefix("top_"),"cell":b["anchor"],"rotated":false})
		if result["ok"]:
			_rebuild_sites()
	elif id.begins_with("line_on:") or id.begins_with("line_off:"):
		result=_run_command({"cmd":"jobs","action":"line","station":id.get_slice(":",1),"off":id.begins_with("line_off:")})
	elif id=="stock_page":
		open_stock()
		return
	elif id=="bag":
		result=_run_command({"cmd":"strategy","action":"sew_bag","id":"","cell":b["anchor"]})
	var line=sim.stations.get(sid)
	if id.begins_with("limit:"): # Keep of a further line: "limit:<station>_up"
		line=sim.stations.get(id.trim_prefix("limit:").trim_suffix("_up").trim_suffix("_down").trim_suffix("_auto").trim_suffix("_none"))
		id="limit"+id.right(id.length()-id.rfind("_"))
	match id:
		"upgrade":
			result=_run_command({"cmd":"strategy","action":"upgrade_building","id":"","cell":b["anchor"]})
			if result["ok"]:
				_rebuild_sites()
		"upgrade_cancel":
			result=_run_command({"cmd":"strategy","action":"cancel_plan","id":str(settlement.raise_waiting(settlement.building_at_anchor(b["anchor"])).get("id",""))})
		"staff_up":
			result=_run_command({"cmd":"jobs","action":"staff","target":sid,"delta":1})
		"staff_down":
			result=_run_command({"cmd":"jobs","action":"staff","target":sid,"delta":-1})
		"order_up","order_down","order_cancel":
			var station = sim.stations.get(sid)
			if station!=null and not station.recipe_out.is_empty():
				var product := str(station.recipe_out.keys()[0])
				var amount := int(sim.job_board.orders.get(product,0))
				amount = 0 if id=="order_cancel" else clampi(amount+(1 if id=="order_up" else -1),0,9999)
				result=_run_command({"cmd":"jobs","action":"stock_order","good":product,"amount":amount})
		"limit_up","limit_down":
			var st=line
			if st!=null and not st.recipe_out.is_empty():
				var product:String=str(st.recipe_out.keys()[0])
				# Stage 1: +/- set an override starting from the limit in force (auto or not).
				# Past the top (the town's storage) + means "no limit"; - from "no limit" comes back to the top.
				var current:int=sim.job_board.base_limit(product)
				var step:=2
				var top:int=sim.inventory.storage_capacity
				var next:int=0
				if id=="limit_up":
					next=sim.job_board.NO_LIMIT if current<0 or current+step>top else current+step
				else:
					next=top if current<0 else maxi(0,current-step)
				result=_run_command({"cmd":"jobs","action":"max_stock","good":product,"amount":next})
		"limit_auto","limit_none":
			var st_auto=line
			if st_auto!=null and not st_auto.recipe_out.is_empty():
				result=_run_command({"cmd":"jobs","action":"max_stock","good":str(st_auto.recipe_out.keys()[0]),"amount":-1 if id=="limit_auto" else sim.job_board.NO_LIMIT})
		"demolish":
			if _demolish_armed!=index:
				_demolish_armed=index
				_refresh_selection()
				return
			_demolish_armed=-1
			result=_run_command({"cmd":"strategy","action":"demolish","id":"","cell":b["anchor"]})
			if result["ok"]:
				selection={}
				_sync_buildings()
	notice=result["reason"] if result["reason"]!="" else notice
	if result["ok"]:
		_save_if_enabled()
	elif result["reason"]!="":
		hud.say_again()
	_refresh_selection()
	_update_hud()

var _armed_site = null

func _can_undo_site(site) -> bool:
	return not guide_open and sim.sites.get(site.id) == site and sim.site_removal_preview(site.id)["undo"]

func _undo_site(site) -> void:
	if _can_undo_site(site):
		_remove_selected_site(site, "cancel_site")

func _remove_selected_site(site, action: String) -> void:
	if guide_open:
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

## The red button of the card, a tap beside it, the back key, or walking off.
func close_card() -> void:
	_pin_person = -1
	selection = {}
	_refresh_selection()

## How far (m) the hero may walk before the card of something he left behind goes away by itself.
const CARD_REACH := 9.0
var _card_from := Vector3.ZERO
func _leave_card() -> void:
	if selection.is_empty() or world_map.map_open(self) or build_mode.active or str(selection.get("type", "")) in ["goal", "no_room"]:
		return
	if player.touch_intent.length_squared() > 0.001 and Rules.planar_delta(sim.hero.position, _card_from).length() > CARD_REACH:
		close_card()

func _refresh_selection() -> void:
	if selection_card==null:
		return
	if _card_selection != selection:
		_card_from = sim.hero.position
		_card_selection = selection.duplicate()
		selection_card.scroll.scroll_vertical = 0
	if selection.get("type") == "site":
		var site = sim.sites.get(selection["id"])
		if site != _armed_site:
			_armed_site = null
	else:
		_armed_site = null
	var model:=_card_model()
	if model.is_empty():
		selection={}
	selection_card.show_card(model)
	TouchSizes.apply(selection_card,text_scale())

func _input(event: InputEvent) -> void:
	if not boot_ok or AskCard.front(get_tree()) != null or (paused_game and not _planning_available()):
		return
	world_map.input(self, event)

func _unhandled_input(event: InputEvent) -> void:
	if not boot_ok or (paused_game and not _planning_available()) or not event is InputEventMouse:
		return
	# Wheel zoom and dragging the Map: world_map.gd.
	if world_map.unhandled_mouse(self, event):
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index==MOUSE_BUTTON_LEFT and build_mode.active:
			# Build mode: press on the outline and drag it, or tap the ground to move it there.
			var ground: Variant=_ground_point(button.position)
			if button.pressed:
				_press_position=button.position
				finger_moved=false
				_auto_suggest_placement = false
				_build_dragged=false
				_build_from=build_mode.anchor
				_build_grip=settlement.cell_at(ground) if ground!=null else NOWHERE
				_build_drag=ground!=null and not build_mode.siding and Rect2(build_ghost.position.x-build_ghost.scale.x/2.0,build_ghost.position.z-build_ghost.scale.z/2.0,build_ghost.scale.x,build_ghost.scale.z).grow(0.3).has_point(Vector2(ground.x,ground.z))
			else:
				if not finger_moved and ground!=null and button.position.distance_to(_press_position)<TAP_SLOP:
					build_tap_world(ground)
				_build_drag=false
		elif button.button_index==MOUSE_BUTTON_LEFT:
			if button.pressed:
				_press_position=button.position
				finger_moved=false
				_press_usec=Time.get_ticks_usec()
				_press_blocked=player.touch_intent.length_squared()>0.001 or overview.pinching()
			else:
				var tap:=not finger_moved and button.position.distance_to(_press_position)<TAP_SLOP and Time.get_ticks_usec()-_press_usec<450000
				if tap and not _press_blocked:
					select_at_screen(button.position)
	elif event is InputEventMouseMotion and build_mode.active and _build_drag and (finger_moved or event.position.distance_to(_press_position)>=TAP_SLOP) and (event.button_mask & MOUSE_BUTTON_MASK_LEFT)!=0:
		var drag_ground: Variant=_ground_point(event.position)
		finger_moved=true
		if drag_ground!=null:
			_build_dragged=true
			_drag_ghost(drag_ground)

func _guide_home() -> bool:
	var route:=settlement.hero_path(sim.hero.position,_deposit_center)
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

const RESTORE_PROMPT := "Welcome back. Tap Resume."

func toggle_pause() -> void:
	if guide_open:
		return
	paused_game = not paused_game
	if paused_game:
		_stop_observation("Paused.", false)
		if management_open and (not _planning_available() or hud.management_tab not in PLANNING_TABS):
			set_management(false)
		mobile.cancel()
	else:
		if hud.dawn_card.visible and hud.dawn_card.card.get("kind") == "welcome":
			hud.dawn_card.dismiss()
		hud.toast.dismiss_key(RESTORE_PROMPT)
		save_status = save_status.trim_suffix(" · tap Resume")
	player.set_physics_process(not paused_game)
	notice = "" if paused_game else "Resumed."
	hud.set_paused_state(paused_game)
	if paused_game:
		_save_if_enabled()
	_update_hud()

func _refresh_inventory() -> void:
	hud.refresh_inventory(inventory,sim.hero_fetch,encounter_active,inventory.stock_snapshot(),held_back_snapshot(),sim.neighbors.coins)

func _confirm_discard(kind: String, source: String, amount: int) -> void:
	if amount<=0 or kind.is_empty():
		return
	var dialog := AskCard.new("Delete?",Kit.texture("trash-2"),Kit.WARN,"Delete","Keep")
	dialog.name="ConfirmDiscard"
	dialog.about({kind: amount},"From your %s. It is gone for good" % {"stock":"storage","cargo":"backpack","cache":"cache"}[source],"−")
	add_child(dialog)
	dialog.text_size(text_scale())
	dialog.confirmed.connect(func():
		if not encounter_active:
			var removed := int(_run_command({"cmd":"cache","action":"discard","kind":kind,"source":source,"amount":amount}).get("moved",0))
			notice="Deleted %d %s." % [removed,kind.replace("_"," ")]
			if removed>0:
				_save_if_enabled()
			hud.inventory_amount.value=1
			_update_hud()
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)

func _cache_command(action: String, kind: String, source: String) -> void:
	if not in_safe_zone() or paused_game:
		notice = "Manage inventory at the safe HQ pad."
		return
	var amount := 0
	match action:
		"cache", "recover":
			amount = int(_run_command({"cmd":"cache","action":action,"kind":kind})["moved"])
		"discard":
			_confirm_discard(kind,source,10)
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
	Recruit.nodes = sim.resource_nodes
	var recruit := Recruit.new()
	recruit.name = "Recruit%d" % id
	recruit.bind(sim.workers[id] if id<sim.workers.size() else sim.add_worker(id))
	recruit_root.add_child(recruit)
	recruits.append(recruit)

## Every home: its beds and what it has in store. No auto-fix buttons.
func _housing_text() -> String:
	var h=sim.housing
	var lines: PackedStringArray=[]
	for id in h.house_ids():
		var building: Dictionary=h.building_of(id)
		var need: Dictionary=h.daily_need(building)
		var parts: PackedStringArray=[]
		for good in need:
			parts.append("%s %d/%d" % [good,h.supply_count(id,good),h.buffer_cap(building,good)])
		lines.append("%s level %d · %d/%d beds · %s%s" % [str(building["kind"]).capitalize(),h.level_of(building),h.residents_of(id).size(),h.beds_of(building),", ".join(parts),"" if h.supplied(id) else " · goods missing"])
	return "\n".join(lines)

func _sync_sim_inputs() -> void:
	pass

## Run a model command through the single sim entry point, then let views catch up.
func _run_command(command: Dictionary) -> Dictionary:
	_sync_sim_inputs()
	var result:=sim.apply(command)
	for event in result["events"]:
		match event["type"]:
			"worker_admitted":
				_admit_recruit(int(event["id"]))
			"buildings_changed", "building_placed":
				_sync_buildings()
			"site_placed":
				_rebuild_sites()
				var site = sim.sites.get(event["id"])
				if site != null and _can_undo_site(site):
					var named:=BuildingInfo.name_of(config["content"], str(site.kind))
					var item: Dictionary=settlement.sites.back()
					hud.toast.push_action("%s: level %d" % [named, int(item["level_to"])] if item.get("upgrade", false) and int(item["level_to"])>1 else "%s placed" % named, "Undo",
						_undo_site.bind(site), _can_undo_site.bind(site))
					result["reason"]="" # this toast has said it
			"site_cancelled", "plan_changed", "side_raised":
				_rebuild_sites()
			"side_placed":
				_rebuild_sites()
				sides.placed(event["anchors"])
				result["reason"]=""
			"section_claimed":
				_spawn_section(event["cell"])
				_spawn_region_resources(event["cell"])
			"walls_moved":
				_rebuild_sites()
				combat.apply_event(event)
	for recruit in recruits:
		recruit._sync()
	return result

func faction_command(action: String, id: int, value: String, quantity: int) -> bool:
	var planning_action := action in ["load_first", "let_go", "gather", "chore", "chore_leave", "look", "role_delta", "balance", "auto_split", "assign", "pin", "auto_jobs", "recruit"]
	if (paused_game and (not _planning_available() or not planning_action)):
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
		var counted:=_run_command({"cmd":"jobs","action":"count","job":value,"delta":signi(id)})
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
	if action=="load_first":
		var moved:=_run_command({"cmd":"jobs","action":"load_first","what":value})
		if moved["ok"]:
			_save_if_enabled()
		return moved["ok"]
	if action in ["let_go","gather"]:
		var said:=_run_command({"cmd":"jobs","action":action,"job":value,"good":value,"value":["high","normal","low"][clampi(id,0,2)]})
		if said["ok"]:
			_save_if_enabled()
		return said["ok"]
	if action in ["chore","chore_leave","chore_most"]:
		var set_so:=_run_command({"cmd":"chores","name":value,"on":id>0} if action=="chore" else {"cmd":"chores",action.trim_prefix("chore_"):quantity})
		if set_so["ok"]:
			_save_if_enabled()
		return set_so["ok"]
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
	var result:=_run_command({"cmd":"faction","action":action,"id":id,"value":value,"quantity":quantity})
	success=result["ok"]
	if action=="recruit" and success:
		_apply_sim_events()
	notice = faction.last_result
	if success:
		_save_if_enabled()
	return success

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

## Stage 2: the goal card is a Card (card_data.goal); screen routing lives in world_screens.gd.
func _show_goal_card() -> void:
	world_screens.show_goal_card(self)

## Town -> Plan: what sets things off and what comes next.
func open_plan() -> void:
	set_management(true, "facts")
	facts_panel.focus_plan()
	_update_hud()

func _open_management_tab(key: String) -> void:
	world_screens.open_tab(self, key)

func _menu_command(action: String) -> void:
	world_screens.menu_command(self, action)

func set_management(value: bool, tab: String = "faction") -> void:
	world_screens.set_management(self, value, tab)

# --- Phase 3 build mode ---------------------------------------------------------------
## Open build mode for a building: grid over owned land, a ghost on the nearest free spot,
## the bottom bar. Nothing is placed or paid until confirm_build_mode().
## Widest first look (m): a square stays as wide as a fingertip. Drag the ground or pinch for more.
const BUILD_WIDTH:=36.0

func begin_build_mode(kind: String) -> bool:
	if not manage_available() or guide_open:
		notice = "Build mode is unavailable here."
		return false
	if settlement.kind_size(kind)==Vector2i.ZERO:
		notice="Unknown building."
		return false
	var again := build_mode.active # another kind from the row on the bar: the camera stays wide
	set_management(false)
	sides.end()
	var suggestion := NoRoom.spot(sim, kind, _actor_points())
	if suggestion.is_empty():
		if again:
			cancel_build_mode()
		selection = {"type": "no_room", "kind": kind}
		notice = ""
		_refresh_selection()
		_update_hud()
		return false
	selection={} # no card over the squares
	_refresh_selection()
	build_mode.active=true
	build_mode.placed=0
	_placed_at.clear()
	build_mode.kind=kind
	build_mode.rotated=suggestion["rotated"]
	_placement.begin(sim, kind, build_mode.rotated)
	_auto_suggest_placement = false # the outline stays where it is; only "Best spot" looks for a better place
	var start: Vector2i = suggestion["cell"]
	player.input_locked=true
	mobile.cancel()
	fit_grid.start(sim, build_grid.multimesh, kind, build_mode.rotated, start)
	build_grid.show()
	Backdrop.set_grid_visible(self,true)
	move_build_ghost(start, suggestion.get("preview", {}))
	notice=""
	if overview_unlocked() and not overview.active:
		overview.enter(build_ghost.position)
	if overview.active:
		# Fit the owned land's width (plus a margin) so 2 m cells are big enough to tap.
		var xs: Array=settlement.owned.keys().map(func(sec): return sec.x)
		var span:=int(xs.max())-int(xs.min())+1
		if not again: # another kind: the camera stays where the player put it
			_overview_size_before=overview.size
			overview.size=clampf(minf(float(span)*16.0+4.0,BUILD_WIDTH),float(config["camera"]["overview_min_size"]),float(config["camera"]["overview_max_size"]))
		_look_there(build_ghost.position,not again)
		if not again: # the whole width of the land when it fits, else no more bare ground beside it than needed
			var west: float=settlement.cell_rect(Vector2i(int(xs.min()),0)*settlement.SECTION).position.x-2.0
			var east:=west+float(span)*16.0+4.0
			var half:=overview.size*0.5
			overview.focus.x=clampf(overview.focus.x,west+half,east-half) if east-west>overview.size else (west+east)*0.5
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
	if check["reason"] == settlement.SOMEBODY: # they walk on
		check = settlement.preview(kind, cell, build_mode.rotated, [], true)
	if new_anchor or _placement.rotated != build_mode.rotated or _placement.current.is_empty():
		if _placement.rotated != build_mode.rotated:
			_placement.begin(sim, kind, build_mode.rotated)
		_placement.target(cell, check)
	_camp_preview_door = check.get("access", Vector3.INF) if kind == "camp" else Vector3.INF
	_camp_preview_revision = -1
	_refresh_camp_preview()
	build_mode.valid=bool(check["ok"])
	build_mode.reason=str(check.get("reason",""))
	var funded := settlement.can_fund(kind)
	var all_valid:=cells.all(func(c): return settlement.valid_cell(c))
	if not cells.is_empty() and all_valid:
		var rect:=settlement.building_rect(cells)
		var center:=rect.get_center()
		var tall:=0.5
		if settlement.is_defence(kind): # as high as the piece; above the wall it goes on
			tall=2.9 if settlement.occupied.has(cell) else 2.0
		build_ghost.position=Vector3(center.x,tall*0.5+0.03,center.y)
		build_ghost.scale=Vector3(rect.size.x,tall,rect.size.y)
	build_ghost.visible=true
	var mat: StandardMaterial3D=build_ghost.material_override
	mat.albedo_color=Color(0.4,0.9,0.55,0.42) if funded else Color(0.9,0.76,0.38,0.42)
	if not build_mode.valid:
		mat.albedo_color=Color(0.9,0.35,0.22,0.46)
	if settlement.is_defence(kind): # one cell among many walls
		mat.albedo_color.a=0.78
	var size:=settlement.kind_size(kind)
	var price:=settlement.price(kind,build_mode.anchor)
	var have:={}
	for good in price:
		have[good]=inventory.available(good)
	build_mode.show_state(BuildingInfo.name_of(config["content"],kind),price,have,size.x!=size.y,funded,_purpose_line(kind))
	if build_mode.recent_now.is_empty() or not kind in build_mode.recent_now:
		build_mode.recent_now=recent_kinds()
	build_mode.recent.show_kinds(build_mode.recent_now,kind)

## "Turns wood into planks... · About 12 planks a minute for each Maker".
func _purpose_line(kind: String) -> String:
	var content: Dictionary=config["content"]
	# On its own kind of land it says so at once: the number is that of the ground under the picture.
	var rate:=BuildingInfo.rate_line(content,kind,sim.land.work_factor(kind,build_mode.anchor))
	var gives:=rate if rate!="" else BuildingInfo.gives_line(content,kind)
	return gives if gives!="" else BuildingInfo.about(content,kind)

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
	if build_mode.siding:
		sides.refresh()
		return
	var actors := _actor_points()
	_placement.advance(actors)
	if _placement.finished:
		fit_grid.advance(build_mode.anchor)
	if _auto_suggest_placement and _placement.finished:
		_auto_suggest_placement = false
		if not _placement.better.is_empty():
			var cell: Vector2i = _placement.better["cell"]
			var preview := settlement.preview(build_mode.kind, cell, build_mode.rotated, actors, true)
			if preview["ok"]:
				move_build_ghost(cell, preview)
				_look_there(build_ghost.position)
	# Only a number in the bar: nothing lies over the squares.
	build_mode.show_trip({} if settlement.is_defence(build_mode.kind) else _placement.current, _placement.better, _placement.finished)

## Room on the screen that neither the top nor the bar covers.
func _free_room() -> Rect2:
	var screen:=get_viewport().get_visible_rect().size
	var top: float=hud.hud_bottom()
	var bar: Control=build_mode.side_bar if build_mode.siding else build_mode.panel
	return Rect2(0.0,top,screen.x,maxf(200.0,screen.y-maxf(bar.size.y,200.0)-16.0-top))

## Build mode: the camera goes to a place only when that place is not on the screen. A tap never moves the ground.
func _look_there(point: Vector3, always: bool=false) -> void:
	if not overview.active:
		return
	var room:=_free_room()
	var screen:=get_viewport().get_visible_rect().size
	var metres:=overview.size/screen.x
	var at:=screen*0.5+Vector2(point.x-overview.focus.x,point.z-overview.focus.z)/metres
	if always or not room.grow(-24.0).has_point(at):
		overview.focus=Vector3(point.x,0.0,point.z+(screen.y*0.5-room.get_center().y)*metres)

func rotate_build_ghost() -> void:
	if build_mode.active:
		_auto_suggest_placement = false
		build_mode.rotated=not build_mode.rotated
		fit_grid.start(sim, build_grid.multimesh, build_mode.kind, build_mode.rotated, build_mode.anchor)
		move_build_ghost(build_mode.anchor)

## Place the site where the ghost is (the normal place command validates again and pays).
func confirm_build_mode() -> bool:
	_auto_suggest_placement = false
	if not build_mode.active:
		return false
	if not build_mode.valid:
		notice=build_mode.reason
		return false
	var kind: String=build_mode.kind
	var placed:=strategy_command("place",kind,build_mode.anchor,build_mode.rotated)
	if placed:
		used_kinds.erase(kind)
		used_kinds.push_front(kind)
		_placed_at.append(build_mode.anchor)
		build_mode.placed+=1
		if not kind in PLACED_AGAIN or not _next_ghost(kind):
			cancel_build_mode()
	else:
		move_build_ghost(build_mode.anchor)
	return placed

## Kinds a town has many of: after Place the next one is ready beside the last, until the bar is closed. Of a machine
## one is enough (it gets better levels).
const PLACED_AGAIN:=["shelter","house","lamp_post","wall","gate","guard_tower","fire_tower","cannon_tower","mortar_tower","warehouse","drop_point"]

func _next_ghost(kind: String) -> bool:
	var last: Vector2i=_placed_at.back()
	var step:=last-Vector2i(_placed_at[-2]) if _placed_at.size()>1 else Vector2i.ZERO
	if kind not in settlement.LINE_KINDS or absi(step.x)+absi(step.y)!=1:
		step=Vector2i.ZERO
	var next:=Placement.next_spot(sim,kind,build_mode.rotated,last,step,_actor_points())
	if next.is_empty():
		return false
	move_build_ghost(next["cell"],next["preview"])
	_look_there(build_ghost.position)
	return true

func recent_kinds() -> Array:
	return RecentRow.kinds_of(settlement,used_kinds,strategy_panel.building_shown)

func cancel_build_mode() -> void:
	sides.end()
	build_mode.active=false
	build_mode.hide_bar()
	_auto_suggest_placement = false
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

## What Settlement.cell_at says for a point outside the valley. Other cells below 0 are ordinary land in the west and north.
const NOWHERE:=Vector2i(-1,-1)

func _drag_ghost(point: Vector3) -> void:
	var cell:=settlement.cell_at(point)
	if cell==NOWHERE or _build_grip==NOWHERE:
		return
	if settlement.is_defence(build_mode.kind):
		build_tap_world(point)
	elif _build_from+cell-_build_grip!=build_mode.anchor:
		move_build_ghost(_build_from+cell-_build_grip)

## A tap on the ground: centre the footprint on the touched cell.
func build_tap_world(point: Vector3) -> void:
	if not build_mode.active:
		return
	if build_mode.siding:
		sides.tap(point)
		return
	var cell:=settlement.cell_at(point)
	if cell==NOWHERE:
		return
	if settlement.is_defence(build_mode.kind): # any tap goes to the nearest place at the edge
		move_build_ghost(Placement.edge_near(sim,build_mode.kind,point,cell))
		if not _build_dragged:
			_look_there(build_ghost.position)
		return
	var size:=settlement.kind_size(build_mode.kind)
	if build_mode.rotated:
		size=Vector2i(size.y,size.x)
	move_build_ghost(fit_grid.spot_near(cell,cell-Vector2i((size.x-1)/2,(size.y-1)/2)))

func _build_command(action: String) -> void:
	match action:
		"rotate":
			rotate_build_ghost()
		"cancel":
			cancel_build_mode()
		"place":
			confirm_build_mode()
		"nearest":
			_auto_suggest_placement = build_mode.kind != "camp" and not settlement.is_defence(build_mode.kind)
			var suggestion := Placement.starting_spot(sim, build_mode.kind, build_mode.rotated, _actor_points())
			if suggestion.is_empty():
				# It may still fit the other way round, or there is no room at all: the card says so.
				var kind: String = build_mode.kind
				cancel_build_mode()
				begin_build_mode(kind)
			else:
				move_build_ghost(suggestion["cell"], suggestion["preview"])
				_look_there(build_ghost.position)
	_update_hud()

func _affordable_now(cost: Dictionary) -> bool:
	for kind in cost:
		if inventory.available(kind)<int(cost[kind]):
			return false
	return true

## Where the hero stands to gather a kind (tests, guide): beside the nearest live node to HQ.
func gather_spot(kind: String) -> Vector3:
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
		for candidate in [Vector3(stand.x+0.55,0.8,stand.z),Vector3(at.x+1.0,0.8,at.z),Vector3(at.x-1.0,0.8,at.z),Vector3(at.x,0.8,at.z+1.0),Vector3(at.x,0.8,at.z-1.0)]:
			sim.hero.teleport(candidate)
			if not sim.hero_work.gather_blocked(sim) and sim.hero_work.selected(sim).any(func(t): return t["kind"]==kind):
				found=candidate
				break
		if found!=Vector3.INF:
			break
	sim.hero.teleport(saved)
	return found if found!=Vector3.INF else saved

## The "Take" button shows at every store that holds something: the player picks what he wants (world_take.gd).
func _fetch_offered() -> bool:
	var holder := HeroWork.storage_in_reach(sim)
	return HeroWork.hands_out(holder) and not sim.combat_active and inventory.stock_total() > 0

## The "Order" button: goods for an accepted village order lie here and fit the bag.
func _order_offered() -> bool:
	var holder := HeroWork.storage_in_reach(sim)
	return not holder.is_empty() and not HeroWork.order_goods(sim, holder).is_empty()

## Both answers ask every machine or village what it lacks: read twice a second, and at once when the hero comes to
## another store, his bag changes or a fight begins.
var _offers_key: Array=[]
var _offers_tick:=-100
var _offers_now: Array=[false,false]
func _offers(max_age: int=10) -> Array:
	var holder:=HeroWork.storage_in_reach(sim)
	var key:=[holder,inventory.cargo_total(),sim.hero_fetch.size(),sim.combat_active]
	var age: int=sim.clock.ticks-_offers_tick
	if key!=_offers_key or age>=max_age or age<0:
		_offers_key=key
		_offers_tick=sim.clock.ticks
		_offers_now=[_fetch_offered(),_order_offered()]
		_hint_order_store(holder)
	return _offers_now

## At a store without the goods of an accepted order: say which store has them, once for each good while it is wanted.
var _order_hint: Dictionary={}
func _hint_order_store(holder: String) -> void:
	if holder.is_empty() or _offers_now[1] or paused_game or news.fighting() or hud.toast.queued.size()>=hud.toast.MAX_QUEUED:
		return
	var wanted: Array=sim.village_orders.wanted_goods()
	for good in _order_hint.keys():
		if not wanted.has(good):
			_order_hint.erase(good)
	var hint:=order_store_hint(holder)
	if hint.is_empty() or _order_hint.has(hint["good"]):
		return
	_order_hint[hint["good"]]=true
	hud.toast.push("%s for the order: %s, %d m" % [Kit.words(hint["good"]),_store_name(hint["id"]),roundi(hint["metres"])],"➤","order_store")

## At a Camp: the nearest store that hands out goods for an accepted order: {id, good, metres}, else {}.
func order_store_hint(here: String) -> Dictionary:
	var best:={}
	if HeroWork.hands_out(here):
		return best
	for id in inventory.holder_ids():
		if id==here:
			continue
		var goods: Dictionary=HeroWork.order_goods(sim,id)
		if goods.is_empty():
			continue
		var point:=_deposit_center if id==Inventory.HQ_ID else inventory.holder_position(id)
		var metres:=Rules.planar_delta(sim.hero.position,point).length()
		if best.is_empty() or metres<float(best["metres"]):
			best={"id":id,"good":str(goods.keys()[0]),"metres":metres}
	return best

func _return_offered() -> bool:
	return not sim.hero_fetch.is_empty() and not HeroWork.storage_in_reach(sim).is_empty() and inventory.cargo_total() > HeroWork.depositable(sim)

func _mobile_command(action: String) -> void:
	if paused_game:
		return
	match action:
		"stall":
			world_trade.open_stall()
		"deposit":
			deposit()
		"fetch":
			world_take.open()
		"return_supplies", "fetch_order":
			var fetched:=_run_command({"cmd":"hero","action":action})
			notice=fetched["reason"]
			_update_hud()
		"site":
			var index:=risk.site_near(sim.hero.position)
			if index>=0:
				visit_site(index)
		"retreat":
			if guided_return:
				_cancel_walk("Walk stopped. Move with the thumbstick.")
		"manage":
			set_management(true)
	_update_hud()

## "Balance for me" (Phase 3): a suggested split of healthy, non-guard people into jobs.
func _actor_points() -> Array:
	_sync_sim_inputs()
	return sim.actor_points()

func strategy_command(action: String,id: String,cell: Vector2i=Vector2i.ZERO,rotated: bool=false,tower: String="") -> bool:
	if paused_game and (not _planning_available() or action not in PLANNING_STRATEGY):
		notice = "Not while paused"
		return false
	if action=="build_mode":
		return begin_build_mode(id)
	if action=="side_mode":
		return sides.begin()
	if action=="place_near":
		# The one-tap build card: the nearest free spot to HQ in owned land.
		var found:=settlement.nearest_valid_cell(id,Layout.HQ_PAD,_actor_points())
		if found==NOWHERE:
			notice="No room here"
			return false
		action="place"
		cell=found
	var hq_only: bool=action in ["upgrade","equip","craft","store_ammo","retrieve_ammo","hero_pack"]
	if (hq_only and not in_safe_zone()):
		notice="Manage gear at HQ." if hq_only else "Unavailable while fighting."
		return false
	var result:=_run_command({"cmd":"strategy","action":action,"id":id,"cell":cell,"rotated":rotated,"tower":tower})
	var success: bool=result["ok"]
	notice=result["reason"]
	if success:
		player.move_speed=strategy.movement_speed()
		sound.feedback("complete")
		_refresh_perimeter()
		_save_if_enabled()
	_update_hud()
	return success

## Placeholder visuals only (Phase 2 owner directive): a coloured box per building kind.
const BUILDING_LOOK:={
	"depot":{"height":1.5,"color":Color("#798d75")},"workshop":{"height":2.2,"color":Color("#526b68")},
	"ammo_bench":{"height":1.0,"color":Color("#5d6a73")},"sawmill":{"height":2.0,"color":Color("#8a6b4a")},"lumber_yard":{"height":1.6,"color":Color("#8a6b4a")},"scrap_yard":{"height":1.6,"color":Color("#7a7468")},"kiln":{"height":2.0,"color":Color("#9a5a46")},
	"smelter":{"height":2.4,"color":Color("#6c6270")},"herb_garden":{"height":0.8,"color":Color("#5e8a5a")},"farm":{"height":0.7,"color":Color("#9a9a52")},
	"electronics_lab":{"height":2.2,"color":Color("#4f6f8a")},"well":{"height":1.0,"color":Color("#4f7f9a")},
	"camp":{"height":1.4,"color":Color("#7a5a3a")},
	"warehouse":{"height":2.3,"color":Color("#8d8a72")},"drop_point":{"height":0.22,"color":Color("#8b6e49")},
	"quarry":{"height":1.2,"color":Color("#8a7f70")},"flax_field":{"height":0.6,"color":Color("#7fa05a")},"loom":{"height":2.0,"color":Color("#b9a27a")},
	"bakery":{"height":2.0,"color":Color("#b07a45")},"gunsmith":{"height":2.2,"color":Color("#55585e")},"brickworks":{"height":2.2,"color":Color("#a0523c")},
	"tailor":{"height":2.0,"color":Color("#7a6a8a")},"wall":{"height":1.5,"color":Color("#8b6e49")},"gate":{"height":2.1,"color":Color("#8b6e49")},"guard_tower":{"height":3.4,"color":Color("#8b6e49")},"fire_tower":{"height":2.6,"color":Color("#9c5440")},"cannon_tower":{"height":2.1,"color":Color("#9c5440")},"mortar_tower":{"height":1.8,"color":Color("#5f6d62")},"sulphur_pit":{"height":1.2,"color":Color("#d9b93a")},"powder_mill":{"height":2.6,"color":Color("#8a5a48")},"salt_pan":{"height":1.0,"color":Color("#e6e2d6")},"fish_house":{"height":2.4,"color":Color("#4f86a0")},"barracks":{"height":2.6,"color":Color("#6b7a4a")},"armoury":{"height":2.4,"color":Color("#5a5f52")},
	"shelter":{"height":1.4,"color":Color("#8a7a62")},"house":{"height":2.0,"color":Color("#a08a6a")},"lamp_post":{"height":2.4,"color":Color("#d8c070")},
	"_default":{"height":2.0,"color":Color("#888888")}}

## Footprint in cells from content (models are authored for this many 2 m cells).
func _building_cells(kind: String) -> Vector2i:
	var size: Variant=Content.building(config["content"],kind).get("size",[1,1]) if config.has("content") else [1,1]
	return Vector2i(int(size[0]),int(size[1])) if size is Array and size.size()==2 else Vector2i.ONE

## Spin station parts while they work; re-spawn a building view when its level changed (upgrade finished).
func _animate_buildings(delta: float) -> void:
	for model in _moving_models:
		var station=sim.stations.get(model.get_meta("station"))
		if station!=null and station.state=="working":
			model.animate(delta*station.speed(),true)
	# A finished upgrade already syncs with its event; this catches any other change, one building a frame.
	if building_models.is_empty():
		return
	_level_check=(_level_check+1)%building_models.size()
	var looked=building_models[_level_check]
	if int(looked.get_meta("item").get("level",1))!=looked.level:
		_sync_buildings()

var _level_check:=0

## Roof/accent colour by building role, per ASSET_BRIEF §2.2 (production rust, storage blue-grey, housing red,
## military olive, infrastructure cream).
func _roof_color(kind: String) -> Color:
	var role: String=str(Content.building(config["content"],kind).get("role","")) if config.has("content") else ""
	match role:
		"station": return Pal.color("rust")
		"holder", "camp": return Pal.color("storage_bluegrey")
		"house": return Pal.color("housing_red")
		"post", "barracks", "armoury", "defence": return Pal.color("military_olive")
		"lamp": return Pal.color("cream")
		"market": return Pal.color("rust")
	return Pal.color("concrete_dark")

func _spawn_building(item: Dictionary) -> Dictionary:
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
	var model:=BuildingModel.create(group,kind,int(item.get("level",1)),rect,_faces(item,rect),_building_cells(kind),int(item.get("base",0)))
	if model==null:
		# No model for this kind: a plain box. Nothing collides with buildings, the sim knows where one can walk.
		_box(group,name_id,Vector3(rect.size.x,height,rect.size.y),Vector3(center.x,height/2,center.y),color)
		_box(group,name_id+"Roof",Vector3(rect.size.x+0.1,0.17,rect.size.y+0.1),Vector3(center.x,height+0.085,center.y),_roof_color(kind))
		Art.building(group,kind,rect,height)
	else:
		model.set_meta("anchor",item["anchor"])
		model.set_meta("item",item)
		model.set_meta("station",name_id)
		# Stage 3: L2/L3 houses show their level (windows lit at dusk, shutters, flower box; L3 pennant and bench).
		TownLook.decorate(model,kind,int(item.get("level",1)))
		height=maxf(height,model.height)
		building_models.append(model)
		if model.spin!=null or model.blade!=null:
			_moving_models.append(model)
		var seen: Rect2=model.seen_rect().intersection(rect)
		if seen.has_area():
			Recruit.seen_rects[item["anchor"]]=seen
	group.set_meta("hides",[rect,height])
	see_through.add(rect,height,[group])
	var label:=Label3D.new()
	label.text=str(settlement.spec(kind).get("name",kind.capitalize()))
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
	return {"group":group,"item":item,"model":model}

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
		combat.hold_back(group,item["anchor"],center)
		_box(group,"Footprint",Vector3(rect.size.x,0.08,rect.size.y),Vector3(center.x,0.05,center.y),Color(0.9,0.76,0.38,0.5))
		if not item.get("upgrade",false):
			# Construction-frame model (scaffold + partial structure) when the art pipeline provides one.
			BuildingModel.create(group,str(item["kind"]),0,rect,_faces(item,rect),_building_cells(str(item["kind"])))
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
	for row in settlement.waiting(): # an upgrade in line: an hourglass over the building
		if row.has("level_to"):
			var b: Dictionary = settlement.buildings[settlement.building_at_anchor(row["anchor"])]
			var over: Vector2 = (b["rect"] as Rect2).get_center()
			_hourglass(site_root, Vector3(over.x, float(BUILDING_LOOK.get(row["kind"], BUILDING_LOOK["_default"])["height"]) + 0.9, over.y))
	var plans := settlement.plans_snapshot()
	if plans.is_empty():
		return
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tint.albedo_color = Color("#a9b89580")
	for item in plans:
		if item["kind"] == "wall" and settlement.top_waits(item["anchor"]): # drawn with what comes on top
			continue
		var rect: Rect2 = item["rect"]
		var center := rect.get_center()
		var kind: String = item["kind"]
		var group := Node3D.new()
		group.name = "Plan_" + str(item["id"])
		site_root.add_child(group)
		combat.hold_back(group, item["anchor"], center)
		var model := BuildingModel.create(group, kind, 1, rect, Vector3(center.x, 0, rect.end.y), _building_cells(kind), _wall_below(item["anchor"]))
		var height: float = BUILDING_LOOK.get(kind, BUILDING_LOOK["_default"])["height"]
		if model == null:
			_box(group, "Footprint", Vector3(rect.size.x, height, rect.size.y), Vector3(center.x, height / 2, center.y), tint.albedo_color)
			Art.building(group, kind, rect, height)
		else:
			height = maxf(height, model.height)
		for mesh in group.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = tint
		_hourglass(group, Vector3(center.x, height + 0.5, center.y))

func _hourglass(parent: Node3D, at: Vector3) -> void:
	var icon := Sprite3D.new()
	icon.texture = preload("res://assets/look/icons/hourglass.svg")
	icon.position = at
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	icon.pixel_size = 0.025
	icon.no_depth_test = true
	parent.add_child(icon)

## The level of the wall a planned gate or tower goes on, 0 without one.
func _wall_below(anchor: Vector2i) -> int:
	var at:=settlement.building_at_anchor(anchor)
	return int(settlement.buildings[at].get("level",1)) if at>=0 and settlement.buildings[at]["kind"]=="wall" else 0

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
		# Clean glass: a site's progress words float only while it is selected, in build mode or on the map.
		(view["label"] as Label3D).visible=overview.active or (build_mode!=null and build_mode.active) or (str(selection.get("type",""))=="site" and selection.get("id")==id)

## Every building looks at the player; only walls, gates and towers turn to where people come from.
func _faces(item: Dictionary,rect: Rect2) -> Vector3:
	var middle:=rect.get_center()
	if settlement.is_defence(str(item["kind"])) and item.has("access"):
		return item["access"]
	return Vector3(middle.x,0.0,rect.end.y+1.0)

## Everything anew: after a load, and for fixtures that change the town behind the sim's back.
func _rebuild_buildings() -> void:
	see_through.reset()
	building_models.clear()
	_moving_models.clear()
	_building_views.clear()
	Recruit.seen_rects.clear()
	for child in building_root.get_children():
		building_root.remove_child(child)
		child.queue_free()
	_sync_buildings()

func _building_key(item: Dictionary) -> String:
	return "%s %s %d.%d %s %s" % [item["kind"],item["anchor"],int(item.get("level",1)),int(item.get("base",0)),item["rect"],_faces(item,item["rect"])]

## Only what changed: a building that is gone or has another level goes, a new one is made, the rest stays.
func _sync_buildings() -> void:
	# First of all the see-through materials go back, or a building would keep them for good.
	see_through.reset()
	var wanted:={}
	for item in settlement.buildings:
		wanted[_building_key(item)]=item
	for key in _building_views.keys():
		var view: Dictionary=_building_views[key]
		if wanted.has(key):
			view["item"]=wanted[key]
			if view["model"]!=null:
				view["model"].set_meta("item",wanted[key])
			continue
		_building_views.erase(key)
		building_models.erase(view["model"])
		_moving_models.erase(view["model"])
		Recruit.seen_rects.erase(view["item"]["anchor"])
		var name_id:=str(view["group"].name)
		if _lamp_pools.has(name_id): # the light on the ground may be larger on the next level
			if is_instance_valid(_lamp_pools[name_id]):
				_lamp_pools[name_id].queue_free()
			_lamp_pools.erase(name_id)
		building_root.remove_child(view["group"])
		if not combat.take_ruin(view["item"],view["group"]):
			view["group"].queue_free()
	for key in wanted:
		if not _building_views.has(key):
			_building_views[key]=_spawn_building(wanted[key])
	_refresh_path_tiles() # no trail sticks out from under a building
	_refresh_see_through()

## S4: reading a model file takes 1-2 ms (a person 20): after the first pictures the ones the town can need soon are
## read one per frame, so that building, carrying and a nest coming out of the fog never stop the game.
var _warm_wait:=4
var _to_warm: Array=[]
var _warm_asked:=0
func _warm_next() -> void:
	if _warm_wait>0:
		_warm_wait-=1
		if _warm_wait==0:
			_fill_warm_up()
			_plan_first_work()
		return
	if not _first_work.is_empty():
		_first_work.pop_front().call()
		return
	if combat.make_next_walker():
		return
	if _warm_asked<2 and Baked.on: # files of a built app are read on a thread, two ahead
		for i in range(_warm_asked,mini(2,_to_warm.size())):
			Baked.ask(BuildingModel.key_of(_to_warm[i]))
		_warm_asked=mini(2,_to_warm.size())
	while not _to_warm.is_empty():
		if Baked.reading(BuildingModel.key_of(_to_warm[0])):
			return
		var row: Array=_to_warm.pop_front()
		_warm_asked=maxi(0,_warm_asked-1)
		if (ActorModel.warm(row[0]) if row.size()==1 else BuildingModel.warm(row)):
			return

## What would otherwise be done when a screen is opened for the first time: its pictures are read (on a thread) and its
## page is filled, one thing a picture, in the first second of a game. Nothing is shown and nothing counts as opened.
var _first_work: Array=[]
func _plan_first_work() -> void:
	for folder in Pictures.FOLDERS:
		_first_work.append(Pictures.read_ahead.bind(folder))
	_first_work.append(func():
		strategy_panel.refresh(settlement,"build",true,_actor_points(),settlement.waiting())
		strategy_panel.refresh(settlement,"build",false,[]))
	for row in [[gear_panel,sim],[skills_panel,self],[trips_panel,sim],[facts_panel,self]]:
		if row[0]!=null:
			_first_work.append(func():
				if not row[0].visible or row[0]==facts_panel and not facts_panel.panel.visible:
					row[0].refresh(row[1],true)
					row[0].refresh(row[1],false))

func _fill_warm_up() -> void:
	_to_warm.clear()
	_warm_asked=0
	for level in ([0,1,2,3] if Baked.on else [0,1,2]):
		for spec in config["content"]["buildings"]["buildings"]:
			if strategy_panel.building_shown.call(str(spec["id"])):
				_to_warm.append([str(spec["id"]),level,_building_cells(str(spec["id"]))])
	for good in Inventory.KINDS:
		_to_warm.append(["res://assets/models/carry/%s.glb" % good])
	for kind in ["shambler","survivor_a","survivor_b"]:
		_to_warm.append([ActorModel.ROOT+kind+".glb"])

## Everything that can stand in front of the hero, made anew with the buildings or the villages.
func _refresh_see_through() -> void:
	see_through.reset()
	for group in building_root.get_children():
		if group.has_meta("hides"):
			see_through.add(group.get_meta("hides")[0],group.get_meta("hides")[1],[group])
	var hq: Array=["HQ","HQRoof","HQDetails",HqLook.ROOT].map(func(path): return get_node_or_null(path)).filter(func(node): return node!=null)
	see_through.add(Rect2(-2.2,-3.7,4.4,3.4),2.7,hq)
	if world_trade!=null and world_trade.neighbor_root!=null:
		for village in world_trade.neighbor_root.get_children():
			var id: String=village.get_meta("neighbor")
			if sim.neighbors.places.has(id): # the other city has none; its villages are drawn anew right after
				see_through.add(sim.neighbors.footprint(sim.neighbors.data,sim.neighbors.places[id]["section"]),3.3,[village])

func _spawn_section(section: Vector2i) -> void:
	var center:=Vector3((section.x-1)*16,0,(section.y-1)*16)
	var land:=_box(territory_extra,"Section_%d_%d" % [section.x,section.y],Vector3(16,0.025,16),center+Vector3(0,0.0125,0),Pal.color("sage_dk"))
	LookPass.own_land(self,land)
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

## The lands whose finding was told: one of two squares is told once.
var _told_lands:={}

func _refresh_perimeter() -> void:
	var old:=territory_extra.get_node_or_null("Perimeter")
	if old!=null:
		territory_extra.remove_child(old)
		old.queue_free()
	var border:=Node3D.new()
	border.name="Perimeter"
	territory_extra.add_child(border)
	LandEdge.build(border,settlement.owned)

## Advance workers only (no policies), e.g. for fixtures and unsafe-context frames.
func _tick_workers(delta: float) -> void:
	sim.policy_active=false
	sim.advance(delta)
	for recruit in recruits:
		recruit._sync()
	_apply_sim_events()

func _spawn_region_resources(section: Vector2i) -> void:
	if not settlement.extra_goals.has(section):
		return
	for kind in settlement.extra_goals[section]:
		var approach: Vector3=settlement.extra_goals[section][kind]
		# Phase 3: the region's trees and scrap piles are scattered resource nodes (sim.fields);
		# claiming the section only adds its name sign here.
		var label:=Label3D.new()
		label.text=str(settlement.region_info(section)[0]).to_upper()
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
		marker.set_meta("section",section)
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

## What the player chose is saved in the next picture that has room for it, on the other thread; `at_once` (the app is
## left, a new start) waits for the file. Without a screen (tests) it is always at once.
var save_by_thread:=DisplayServer.get_name()!="headless"
func _save_if_enabled(at_once: bool=false) -> void:
	if not boot_ok or not autosave_enabled or save_blocked:
		return
	if save_by_thread and not at_once:
		_save_due=true
		save_elapsed=maxf(save_elapsed,SAVE_GAP)
		return
	save_checkpoint(save_path)

func save_checkpoint(path: String=Save.DEFAULT_PATH) -> bool:
	if not boot_ok:
		return false
	_drop_save()
	return _saved(Save.write(path,Save.capture(self),config))

func _saved(ok: bool) -> bool:
	save_status="Saved locally" if ok else "Save failed (%s) · the last save is kept" % (Save.refused if Save.refused!="" else "storage of this device")
	return ok

## What happens by itself (a building falls, someone arrives, the timer) asks for a save here. Requests close
## together become one. The copy of the game is made between two pictures; a second thread checks it and writes the
## file, so no picture waits for it. Pausing and leaving the app save at once.
const SAVE_GAP:=3.0
var _save_due:=false
## The stages of a save on its way: a copy is checked in pieces (one each time `_save_go_on` is sent), then a second
## thread writes the file. A new `_save_turn` makes a check that still waits a thing of the past.
signal _save_go_on
var _save_turn:=0
var _save_copy:={}
var _save_checked:=0 # 0 not yet, 1 good, -1 bad
var _save_task:=-1
var _save_written:=[] # [bytes] from the other thread
func _save_soon() -> void:
	if boot_ok and autosave_enabled and not save_blocked:
		_save_due=true

## Erases the game for a new start. Nothing of the old one may be written after that, also not a save on its way.
func _erase_save() -> bool:
	_drop_save()
	if not Save.clear(save_path):
		return false
	autosave_enabled=false
	return true

## Forgets what was asked for and the copy that is still being checked. A file that is being written is finished first:
## only one thread at a time has the files.
func _drop_save() -> void:
	save_elapsed=0.0
	_save_due=false
	if _save_task>=0:
		_end_save()
	_save_copy={}
	_save_turn+=1

func _end_save() -> void:
	WorkerThreadPool.wait_for_task_completion(_save_task)
	_save_task=-1
	var copy:=_save_copy
	_save_copy={}
	var bytes: PackedByteArray=_save_written[0]
	if bytes.is_empty(): # not the file of last time, or the disk said no: the careful way
		_saved(Save.store(save_path,copy,config))
	else:
		Save.stored(bytes,config)
		_saved(true)

func _save_waits() -> bool:
	return not _save_copy.is_empty() or (_save_due and (save_elapsed>=SAVE_GAP or paused_game))

func _check_copy(turn: int) -> void:
	var good: bool=await Save.check_slowly(_save_copy,config,func(): return _save_go_on)
	if turn==_save_turn:
		_save_checked=1 if good else -1

func _save_step() -> void:
	if _save_task>=0:
		if WorkerThreadPool.is_task_completed(_save_task):
			_end_save()
	elif _save_copy.is_empty():
		_drop_save()
		_save_copy=Save.capture(self).duplicate(true)
		_save_checked=0
		_begun=false
	elif save_blocked:
		_drop_save()
	elif _save_checked==0:
		if _begun:
			_save_go_on.emit()
		else:
			_begun=true
			_check_copy(_save_turn)
	elif _save_checked<0:
		_save_copy={}
		_saved(false)
	elif not Save.plain_store(config): # the first save of a session
		var copy:=_save_copy
		_save_copy={}
		_saved(Save.store(save_path,copy,config))
	else:
		var files:=Save.files_of(save_path)
		var magic:=Save.MAGIC.to_ascii_buffer()
		var known:=Save.last_bytes()
		var data:=_save_copy
		var out:=[PackedByteArray()]
		_save_written=out
		_save_task=WorkerThreadPool.add_task(func(): out[0]=Save.store_over(files,magic,known,data),false,"save")
var _begun:=false

func load_checkpoint(path: String=Save.DEFAULT_PATH) -> bool:
	_drop_save()
	var staged:=Save.read_best(path,config)
	if staged.is_empty():
		return false
	_restore_session(staged)
	return true

## `goes_on`: the hero walked to the other city (world_cities.gd), so the game neither stops nor greets.
func _restore_session(staged: Dictionary,goes_on: bool=false) -> void:
	_drop_save()
	var data: Dictionary=staged["data"]
	hud.toast.clear()
	news.clear()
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
	_took(sim.housing.restore(data["housing"]),"housing")
	_took(sim.daynight.restore(data["daynight"]),"daynight")
	sim.job_board.safe=data["jobs"]["safe"].duplicate(true)
	sim.job_board.load_order=data["jobs"]["first"].duplicate()
	sim.job_board.raw_marks=data["jobs"]["raw"].duplicate()
	sim.job_board.orders=data["jobs"]["orders"].duplicate()
	sim.job_board.max_stock=data["jobs"]["max_stock"].duplicate()
	_took(sim.paths.restore(data["paths"]),"paths")
	_took(sim.neighbors.restore(data["neighbors"]),"neighbors")
	if data.get("nests") is Dictionary:
		sim.nests.restore(data["nests"])
	else:
		sim.nests.place(1)
	sim.warden.restore(data.get("warden",{}))
	sim.hides.forget()
	_took(sim.fields.restore(data["fields"]),"fields")
	_took(sim.facts.restore(data["facts"]),"facts")
	# Before the people: what they carry depends on skills.
	sim.steps.restore(data.get("steps",{})) # before the skills: its gifts add to them
	sim.skills.restore(data["skills"])
	settlement.level_out()
	sim.sync_stations()
	sim.village_orders.restore(data.get("village_orders",{}))
	sim.dealer.restore(data.get("deal",{}))
	sim.shelf.restore(data.get("shelf",{}))
	sim.roads.restore(data.get("roads",{}))
	sim.clock.restore(data["sim"])
	sim.construction_consumed={"wood":0,"scrap":0,"food":0}
	for good in data.get("consumed",{}):
		sim.construction_consumed[good]=int(data["consumed"][good])
	sim.set_difficulty(data["sim"]["difficulty"])
	sim.reset_accumulator()
	overview.leave()
	selection={}
	field_feedback.clear()
	hud.won.stop()
	# Restore geometry from validated layout. Discard old rendered nodes only.
	for child in territory_extra.get_children():
		territory_extra.remove_child(child)
		child.queue_free()
	for child in region_root.get_children():
		region_root.remove_child(child)
		child.queue_free()
	sim.hero_work.reset()
	sim.hero_order={}
	sim.hero_picked={}
	sim.hero_picked_at=""
	sim.hero_site={}
	sim.flow.samples.clear()
	resource_view.forget()
	sim.hero_fetch=data["gear"]["fetch"].duplicate()
	sim.hero_work.set_leaves(data["gear"].get("leaves",[]))
	for section in settlement.owned:
		if section!=Vector2i(1,1):
			_spawn_section(section)
			_spawn_region_resources(section)
	_rebuild_buildings()
	_rebuild_sites()
	_refresh_perimeter()
	_refresh_fog()
	world_land.show_land()
	_build_neighbor_views()
	combat.reset()
	world_pass.reset()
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
		var saved_route: Array=record.get("route",[])
		recruit.sim.route.assign(saved_route)
		recruit.sim.produced=int(record.get("produced",0))
		recruit.sim.tier=str(record.get("tier","survivors"))
		recruit.sim.earned_tier=str(record.get("earned","survivors"))
		recruit.sim.house_id=str(record.get("house",""))
		recruit.sim.person_name=str(record.get("name",""))
		recruit.sim.survivor_trait=str(record.get("trait",""))
		recruit.sim.actions=record.get("actions",{}).duplicate()
		var trip: Array=record.get("trip",[])
		recruit.sim.trip_active=not trip.is_empty()
		recruit.sim.trip_kind=trip[0] if not trip.is_empty() else ""
		recruit.sim.trip_elapsed=trip[1] if not trip.is_empty() else 0.0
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
	HeroWork.resume_errand(sim)
	# Items before whoever carries them, guards before the attack that goes for them.
	sim.gear.restore(data["items"])
	sim.guards.restore(data["guards"])
	sim.raids.restore(data["raids"])
	sim.combat.restore(data["combat"])
	if free_play:
		sim.raids.enable()
	# V2: fighters, expeditions, frontier, Market and auto jobs (Save already checked the block).
	sim.army.sync_buildings()
	if not sim.restore_v2(data.get("v2", SimWorld.v2_defaults(config))):
		sim.restore_v2(SimWorld.v2_defaults(config))
	# Stage 3 (M5-01): the Ambitions board (Save already checked the record).
	if not sim.ambitions.restore(data.get("ambitions", SimWorld.Ambitions.default_data())):
		sim.ambitions.restore(SimWorld.Ambitions.default_data())
	sim.trips.restore(data.get("trips",{}))
	sim.squads.restore(data.get("squads",{}))
	sim.masters.restore(data.get("masters",{}))
	sim.chores.restore(data.get("chores",{}))
	sim.heat.restore(data.get("heat",{}))
	sim.out.restore(data.get("out",{}))
	sim.spoils.restore(data.get("spoils",{}))
	sim.styles.restore(data.get("styles",{}))
	sim.fine.restore(data.get("fine",{}))
	sim.cities.restore(data.get("cities",{}))
	for recruit in recruits: # who is beyond the valley is not seen
		recruit._sync()
	town_needs.clear()
	player.reset_position()
	player.place(data["player"]["position"])
	sim.hero.facing=data["player"].get("facing",Vector3.FORWARD)
	player.move_speed=strategy.movement_speed()
	hp=data["player"]["hp"]
	sound.enabled=data["sound"]
	hud.set_sound_state(sound.enabled)
	guided_return=false
	return_route.clear()
	paused_game=not goes_on
	management_open=false
	hud.set_management(false)
	player.input_locked=false
	player.set_physics_process(goes_on)
	mobile.cancel()
	hud.set_paused_state(paused_game)
	world_hq.reset()
	_update_camera()
	_rebuild_risk_markers()
	_update_risk_visuals()
	save_blocked=false
	save_status="Recovered interrupted save · tap Resume" if staged.get("recovered_temp",false) else ("Recovered backup · tap Resume" if staged.get("backup",false) else "Loaded save · tap Resume")
	# M5-08: Continue opens paused on the dawn card (what the save holds; nothing happened while closed).
	# The card already says "tap Resume", so the old floating notice only shows when the card is off.
	rhythm.reset(self)
	if goes_on:
		notice=""
		save_status=""
	elif display_profile.dawn_card:
		notice=""
		hud.dawn_card.show_card(DayRhythm.welcome_card(sim))
	else:
		notice=RESTORE_PROMPT
	_update_ui_progress(true)
	_update_hud()

## Save has checked every record before, so none may be refused here: the game would go on with what was there before.
func _took(ok: bool,what: String) -> void:
	if not ok:
		push_error("Saved %s refused" % what)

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

var _ghost_spot: Array=[]
var _ghost_walk:=-1.0

func _update_build_ghost() -> void:
	if build_ghost==null or strategy_panel==null or (build_mode!=null and build_mode.active):
		return
	var show_ghost:=management_open and hud.management_tab=="build" and strategy_panel.more_box.visible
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
	# The walk only changes with the spot or the town, not ten times a second.
	var spot:=[center,settlement.revision]
	if spot!=_ghost_spot:
		_ghost_spot=spot
		_ghost_walk=walking_seconds_to_storage(Vector3(center.x,0.0,center.y))
	var walk:=_ghost_walk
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

## Opportunity sites (Stage 2: the gate, raids and the Infected patrol are gone; the cache,
## survivor and trader stay, each visited by walking there).
func _create_risk_visuals() -> void:
	risk_root=Node3D.new()
	risk_root.name="Threats"
	add_child(risk_root)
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
		var color:=Color("#d8bc76")
		_disk(node,"Site",1.5,Vector3(0,0.06,0),Color(color,0.35))
		var kit:=WorldProps.MeshKit.new()
		WorldProps.Things.crate(kit,Vector3(0,0,0),0.72,WorldProps.Round.paint(["#d0a05e","#5f9a86","#c8452f"][i%3]),0.3)
		WorldProps.Things.sack(kit,Vector3(0.72,0,0.2),0.26,WorldProps.Round.paint("#dcc08a"),WorldProps.Round.paint("#8d5f3c"))
		node.add_child(kit.instance("Marker"))
		var label:=Label3D.new()
		label.name="Caption"
		label.text=Threats.SITE_NAMES[i]
		label.position=Vector3(0,1.4,0)
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test=true
		label.pixel_size=0.011
		label.font_size=36
		node.add_child(label)
		risk_markers.append(node)
	# Set visibility now, not on the first unpaused tick: a game that opens paused showed the Relaxed-hidden
	# captions ("Stranded survivor") over the world and the Map.
	_update_risk_visuals()

func _update_risk_visuals() -> void:
	for i in range(risk_markers.size()):
		risk_markers[i].visible=risk.shown(i)
		# Stage 0: on Relaxed the site's name shows on its action button when you are close, not over the world.
		var caption_node := risk_markers[i].get_node_or_null("Caption") as Label3D
		if caption_node != null:
			caption_node.visible = sim.difficulty != "relaxed"

## Walk to a site and tap its button: the cache goes into the backpack; a stranded survivor or a
## traveling trader is found, then helped right there with a second tap (Stage 2: no Risk tab).
func visit_site(index: int) -> bool:
	if guided_return or paused_game or risk.site_near(sim.hero.position)!=index:
		return false
	if risk.site_state[index]=="open":
		if not risk.visit(index,inventory):
			notice=risk.last_result
			return false
		notice=risk.last_result
		if risk.site_state[index]=="earned":
			notice+=" Tap again to "+("bring them home." if index==1 else "trade.")
	else:
		var claimed:=_run_command({"cmd":"risk","action":"site_reward","index":index})
		notice=str(claimed["reason"])
		if not claimed["ok"]:
			return false
	_save_if_enabled()
	_update_risk_visuals()
	return true

## Fast-forward is allowed wherever the hero is, except accepted combat, risk or a guided walk.
func _can_accelerate() -> bool:
	return boot_ok and not paused_game and not guided_return and not save_blocked and not encounter_active and not sim.raids.here()

func _safe_observation() -> bool:
	return boot_ok and in_safe_zone() and not paused_game and not guided_return and not save_blocked

func _has_move_intent() -> bool:
	return player.touch_intent.length_squared()>0.001 or Input.get_vector("move_left","move_right","move_up","move_down").length_squared()>0.001

func cycle_observation_speed() -> void:
	if not autonomy.goal.is_empty():
		_stop_observation("Advance canceled.",false)
	elif _can_accelerate() and not management_open:
		autonomy.speed=sim.next_speed(autonomy.speed)
		notice=""
	else:
		_stop_observation("Speed unavailable during combat, threats or a guided walk.",false)
	_update_hud()

func _stop_observation(reason: String,pause_after: bool) -> void:
	var was_running:=autonomy.speed>1 or not autonomy.goal.is_empty()
	if not was_running:
		return
	autonomy.reset_run(reason)
	# The speed button shows that time runs at 1x again; only a stop that pauses the game needs words.
	if pause_after:
		notice=reason
		# Pause without replacing the stop reason. No more policy ticks until Resume.
		paused_game=true
		player.set_physics_process(false)
		mobile.cancel()
		hud.set_paused_state(true)
		_save_if_enabled()
	_update_hud()

var _synced_ticks:=[-1,-1,-1]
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
	_flow=autonomy.speed if accelerate else 1
	sim.advance(delta,_flow)
	# The simulation moves 10 times a second, so the people are only brought in line after a step.
	for crew in sim.CREWS:
		var tick: int=sim.ticks_of(sim.CREW_SLOT+crew)
		if tick!=_synced_ticks[crew]:
			_synced_ticks[crew]=tick
			_slots_seen+=1
			for i in range(crew,recruits.size(),sim.CREWS):
				recruits[i]._sync()
	if sim.policy_acted:
		notice=autonomy.last_result
		_save_soon()
	if not sim.halt_reason.is_empty():
		_stop_observation(sim.halt_reason,true)

## The Storage page, on one good if given.
func open_stock(good: String="") -> void:
	set_management(true,"facts")
	facts_panel.focus_storage(good)
	_update_hud()

func _facts_focus(point: Vector3) -> void:
	set_management(false)
	if overview_unlocked():
		overview.enter(sim.hero.position)
		overview.focus=Vector3(point.x,0.0,point.z)
		_update_camera()

## V2: an Army or Explore sheet command; the sheet shows the reason.
func _v2_command(command: Dictionary, sheet) -> void:
	if guide_open or (paused_game and not _planning_available()):
		return
	var result := _run_command(command)
	sheet.message.text = str(result.get("reason", ""))
	if result["ok"]:
		_save_if_enabled()
	_update_hud()

## Stage 2: the Trade sheet's commands and the stall live in world_trade.gd.
func _routes_command(command: Dictionary) -> void:
	world_trade.routes_command(command)

func _show_trader(worker_id: int) -> void:
	world_trade.show_trader(worker_id)

func neighbor_trade(action: String,id: String,good: String,qty: int) -> Dictionary:
	return world_trade.neighbor_trade(action,id,good,qty)

func _build_neighbor_views() -> void:
	world_trade.build_neighbor_views()
	_refresh_see_through()

func _refresh_neighbor_views() -> void:
	world_trade.refresh_neighbor_views()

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
	if not boot_ok or guide_open:
		return false
	guide_was_paused=paused_game
	if not paused_game:
		toggle_pause()
	guide_open=true
	guide.open(self,intro)
	return true

func close_guide() -> void:
	if not guide_open:
		close_title() # no guide, but the first page: go in
		return
	guide_open=false
	if _guide!=null:
		_guide.hide()
	if paused_game and not guide_was_paused:
		toggle_pause()
	_update_hud()

func _guide_command(action: String,target: String) -> void:
	if not guide_open:
		return
	close_guide()
	if action=="build":
		hud.close_menu()
		close_card()
		if world_map.map_open(self):
			world_map.toggle(self)
		set_management(true,"build")
		strategy_panel.focus_building(target)
		_update_hud()

## The page of one building or good in Help: what it does, how it is made. what = "building" or "good".
func look_up(what: String,id: String) -> void:
	if guide_open or open_guide():
		guide.turn_to(what,id)

func _begin_walk(route: Array[Vector3],target: String) -> void:
	_stop_observation("Guided walk.",false)
	set_management(false)
	guided_return=true
	guide_destination=target
	return_route=route
	guide_stuck_elapsed=0.0
	guide_last_position=sim.hero.position
	notice="" # the line over the joystick names the way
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
			child.visible=sim.difficulty!="relaxed" and Vector2(sim.hero.position.x-child.position.x,sim.hero.position.z-child.position.z).length()<8.0 and (not child.has_meta("fog_section") or settlement.is_revealed(child.get_meta("fog_section")))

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

func _toggle_free_play() -> void:
	display_profile.choose_free_play(not display_profile.free_play,DisplayProfile.PATH,DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"))
	set_free_play(display_profile.free_play)

## Free play on: the goal row, teaching steps and how-to hints go; every bottom tab and every blueprint is
## available at once (blueprints stay owned if free play is turned off later). Off: the guided start returns.
func set_free_play(on: bool) -> void:
	free_play=on
	display_profile.free_play=on
	if hud!=null:
		hud.set_free_play(on)
	_grant_free_blueprints()
	# The game has attacks; the guided start and a bare test world do not.
	if on and sim!=null:
		sim.raids.enable()
	_progress_tick=-1000
	if hud!=null and sim!=null:
		_update_ui_progress(true)

func _grant_free_blueprints() -> void:
	if not free_play or sim==null or settlement==null:
		return
	for b in sim.config["content"]["buildings"]["buildings"]:
		if bool(b.get("requires_blueprint",false)) and not settlement.blueprints.has(str(b["id"])):
			settlement.grant_blueprint(str(b["id"]))

func _toggle_dawn_card() -> void:
	display_profile.choose_dawn(not display_profile.dawn_card,DisplayProfile.PATH,DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"))
	hud.set_dawn_card(display_profile.dawn_card)

## Turn the rhythm's results into toasts, the dawn card and the dawn autosave (M5-06/M5-08).
func _apply_rhythm() -> void:
	var out: Dictionary=rhythm.flush(self)
	for t in out["toasts"]:
		news.tell(str(t[0]),str(t[1]))
	if not (out["card"] as Dictionary).is_empty() and display_profile.dawn_card:
		news.show_dawn(out["card"])
	if out["dawn"]:
		_save_soon()

func _cycle_display() -> void:
	display_profile.cycle(self,DisplayServer.get_name()!="headless" and not OS.get_cmdline_user_args().has("--no-autosave"))
	hud.set_display_mode(display_profile.mode)
	notice="Display: "+display_profile.mode.capitalize()+""
