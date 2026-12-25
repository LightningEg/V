extends RefCounted
## Stage 2 (screen registry): screen routing moved out of bootstrap_world.gd. On Relaxed (R1) the player
## reaches ten screens: Town (the world and its sheet), Map, People, Build, Trade, Skills, the Card, the Hero sheet
## ("You") and the Menu (with Settings and Help pages). The More page lists only sheets this release
## shows (ReleaseGate: Army, Explore, Chains wait for later releases) and, on Standard/Challenge, Cache
## and Auto; with nothing to list it is hidden. "Start over" is always on Home. The goal card is a Card.
const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const SafeArea = preload("res://scripts/ui/safe_area.gd")
## Sheets that stay open while the game is paused for planning.
const PLANNING_TABS := ["build", "faction", "routes", "skills", "facts", "trips", "gear", "army", "explore"]
## Player-facing screen names (the targets on Relaxed). "Town" is also the sheet with the internal key "facts".
const TARGETS := ["Town", "Map", "People", "Build", "Trade", "Skills", "Card", "Hero", "Menu"]
const TAB_NAMES := {"faction": "People", "build": "Build", "routes": "Trade", "skills": "Skills", "facts": "Town"}
const MORE_NAMES := {"army": "Army", "explore": "Explore", "chains": "Chains", "cache": "Cache", "auto": "Auto"}

## Host the town views in the one management sheet (Army/Explore stay hosted behind the gate).
func host_sheets(world) -> void:
	for view in [["faction", world.faction_panel.panel], ["build", world.strategy_panel.build_panel], ["routes", world.routes_panel.panel], ["skills", world.skills_panel], ["trips", world.trips_panel], ["gear", world.gear_panel], ["facts", world.facts_panel.panel], ["army", world.army_panel.panel], ["explore", world.explore_panel.panel]]:
		world.management_sheet.host(view[0], view[1])
	world.strategy_panel.building_shown = func(kind: String) -> bool: return ReleaseGate.building_shown(world.sim, kind)

## Is a sheet key reachable in this release?
static func sheet_open(key: String) -> bool:
	match key:
		"army":
			return ReleaseGate.open("army")
		"explore":
			return ReleaseGate.open("frontier") or ReleaseGate.open("expeditions")
		"chains":
			return ReleaseGate.open("chains")
		"market", "groups", "risk", "valley":
			return false
	return true

## Every screen the player can reach now: the world, the bottom bar, the visible More entries, the
## Card, the Hero sheet and the Menu. Used by the Stage 2 screen budget test.
func reachable_screens(world) -> Array:
	# The mini map is the way to the Map.
	var out: Array = ["Town", "Map", "Card", "Hero", "Menu"]
	for key in world.hud.tab_buttons:
		if not out.has(TAB_NAMES.get(key, key)):
			out.append(TAB_NAMES.get(key, key))
	for key in world.hud.more_buttons:
		if world.hud.more_buttons[key].visible:
			out.append(MORE_NAMES.get(key, key))
	return out

func open_tab(world, key: String) -> void:
	if key in ["risk", "cache", "auto"] and world.sim.difficulty == "relaxed":
		return
	if key == "valley":
		world.world_map.toggle(world)
		return
	if not sheet_open(key):
		return
	if world.management_open and world.hud.management_tab == key:
		set_management(world, false)
	else:
		if key == "build" and world.ui_teaching.active(world):
			var step_id := str(world.ui_teaching.current().get("id", ""))
			if step_id != world._last_build_teaching_step:
				world._last_build_teaching_step = step_id
				world.strategy_panel.focus_building("house" if step_id == "house_well" else step_id)
		set_management(world, true, key)

func menu_command(world, action: String) -> void:
	match action:
		"save":
			if not world.save_blocked:
				world.save_checkpoint(world.save_path)
	world._update_hud()

func set_management(world, value: bool, tab: String = "faction") -> void:
	if world.guide_open and value:
		return
	if value and world.paused_game and (not world._planning_available() or tab not in PLANNING_TABS):
		return
	if value and world.build_mode != null and world.build_mode.active:
		world.cancel_build_mode()
	if value and world.autonomy.speed > 1:
		world._stop_observation("Management opened.", false)
	# Opening a sheet leaves the Map (one screen at a time).
	if value and world.world_map.map_open(world):
		world.world_map.set_overview(world, false, true)
	world.management_open = value and world.manage_available()
	if world.management_open:
		world.hud.management_tab = tab
	world.hud.set_management(world.management_open)
	world.player.input_locked = world.management_open
	world.mobile.cancel()
	world._update_hud()

## The goal card (Stage 2): a Card model shown like any other card, no dialog.
func show_goal_card(world) -> void:
	world._pin_person = -1
	world.selection = {"type": "goal"}
	world._refresh_selection()

## Per HUD tick: side panels sit under the top bar and above the bottom bar; the sheet shows its view.
func layout_panels(world, margins: Vector4, panel_top: float) -> void:
	var side_panels := [world.hud.cache_panel]
	for late in [world._autonomy_panel, world._chains_panel]: # built when first opened
		if late != null:
			side_panels.append(late.panel)
	for p in side_panels:
		p.offset_top = panel_top
		p.offset_bottom = -margins.w - world.hud.navigation_height()
	world.management_sheet.world_hit_area.position.y = panel_top
	place_card(world, margins, panel_top)
	world.management_sheet.show_view(world.hud.management_tab if world.management_open else "", margins, world.hud.navigation_height())
	# The stall is a section of the Trade sheet (routes_panel.stall_view).
	var stall = world.routes_panel.stall_view
	if stall != null and not stall.good_shown.is_valid():
		stall.good_shown = func(good: String) -> bool: return ReleaseGate.good_shown(world.sim, good)

## The Card ends above the hero in the follow view (not on the Map, where the hero may be anywhere).
## Also runs whenever the card's size changes (a rebuilt card measures its new height only after layout),
## so a grown card never sits for a frame over the thumb zone.
func place_card(world, margins: Vector4, panel_top: float) -> void:
	if world.selection_card == null or not world.selection_card.visible or TouchScroll.finger_on(world.selection_card):
		return
	if world.world_map.map_open(world):
		var full: float = world.get_viewport().get_visible_rect().size.y
		world.selection_card.place_low(panel_top, full, full - margins.w - world.hud.navigation_height() - 82.0)
		return
	var hero_y := -1.0
	if not world.overview.active and not world.camera.is_position_behind(world.player.global_position):
		hero_y = world.camera.unproject_position(world.player.global_position).y
	var screen_h: float = world.get_viewport().get_visible_rect().size.y
	world.selection_card.place_clear_of(hero_y, panel_top, screen_h, screen_h - margins.w - world.hud.navigation_height() - 8.0)

## The same placement from the world's current HUD (for the card's size-changed signal).
func place_card_now(world) -> void:
	if world.hud == null:
		return
	place_card(world, SafeArea.margins(world.get_viewport()), world.hud.hud_bottom() + 8.0)
