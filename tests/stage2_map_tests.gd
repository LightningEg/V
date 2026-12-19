extends SceneTree
## Stage 2 package P3 (logs/14_AUDIT_AND_GAMEPLAN.md, owner Q2/Q3/Q6): one Map (the overview with a map
## layer, a legend and section/village/nest cards), the screen set down to the nine targets on Relaxed,
## and V2 extras hidden until their tier or release. View and routing only: no save change.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const WorldScreens = preload("res://scripts/world/world_screens.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const FactsData = preload("res://scripts/ui/facts_data.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Save = preload("res://scripts/core/session_save.gd")
var n := 0
var fail := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func _run() -> void:
	root.size = Vector2i(540, 960)
	await process_frame
	_release_gate()
	await _screens()
	await _map()
	await _claim_from_map()
	await _tier_gating()
	await _goal_card()
	print("Stage 2 map/screens: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func fresh() -> World:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.close_guide()
	return world

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(4, 26):
		for y in range(4, 26):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func sorted(items: Array) -> Array:
	var out := items.duplicate()
	out.sort()
	return out

func visible_texts(node: Node, out: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Button:
		out.append((node as Button).text)
	for child in node.get_children():
		visible_texts(child, out)

# --- ReleaseGate ------------------------------------------------------------------------------------
func _release_gate() -> void:
	check(ReleaseGate.RELEASE == 1, "this build is R1")
	for key in ["army", "barracks", "armoury", "gunsmith", "expeditions", "chains", "frontier"]:
		check(not ReleaseGate.open(key), "%s waits for a later release" % key)
	check(ReleaseGate.open("quarry") and ReleaseGate.open("sawmill"), "R1 and tier-gated buildings are open to their tier")
	check(CardData.strength_word(5) == "small" and CardData.strength_word(6) == "medium" and CardData.strength_word(10) == "medium" and CardData.strength_word(11) == "large", "strength words: small ≤ 5 · medium 6–10 · large 11+")

# --- the nine screens -------------------------------------------------------------------------------
func _all_menu_buttons(world: World) -> Array:
	var texts: Array = []
	for page in ["home", "settings", "more"]:
		world.hud.toggle_menu()
		world.hud._show_menu_page(page)
		visible_texts(world.hud.menu, texts)
		world.hud.close_menu()
	return texts

func _screen_budget(world: World, label: String) -> void:
	world._progress_tick = -1000
	world._update_hud()
	var screens: Array = world.world_screens.reachable_screens(world)
	check(sorted(screens) == sorted(WorldScreens.TARGETS), "%s: the reachable screens are the nine targets (%s)" % [label, ", ".join(screens)])
	world.hud.toggle_menu()
	world.hud._show_menu_page("home")
	var home: Array = []
	visible_texts(world.hud.menu, home)
	world.hud.close_menu()
	check(home == ["Resume", "Hero · Traits & weapons", "Inventory", "Settings", "Save", "Help", "Start over…"], "%s: Home is Resume · Hero · Inventory · Settings · Save · Help · Start over… (%s)" % [label, " · ".join(home)])
	var everywhere: Array = _all_menu_buttons(world)
	visible_texts(world.hud.tabs, everywhere)
	var banned := everywhere.filter(func(t): return t in ["Market", "Army", "Explore", "Chains", "Guards", "Risk", "Valley"])
	check(banned.is_empty(), "%s: no Market, Army, Explore, Chains, Guards, Risk or Valley entry anywhere (%s)" % [label, str(banned)])
	for key in ["market", "army", "explore", "chains", "groups", "risk"]:
		world._open_management_tab(key)
		check(not (world.management_open and world.hud.management_tab == key), "%s: %s cannot be opened" % [label, key])
		world.set_management(false)

func _screens() -> void:
	var world := fresh()
	await process_frame
	check(world.sim.difficulty == "relaxed", "a new game is Relaxed")
	# Regression (final test pass): find captions were only hidden on the first unpaused tick, so a game that
	# opened paused showed "Stranded survivor" over the world and the Map on Relaxed.
	var captions := world.risk_markers.map(func(m): return m.get_node_or_null("Caption")).filter(func(c): return c != null and c.visible)
	check(world.risk_markers.size() > 0 and captions.is_empty(), "Relaxed: no find caption shows over the world before the first tick (%d shown)" % captions.size())
	check(world.hud.tab_buttons["valley"].text == "Map", "the bottom-bar Valley button is now Map (key kept for saves)")
	await _screen_budget(world, "fresh Relaxed")
	# Every selection kind renders as the one Card screen.
	world.inventory.receive_worker("wood", 20)
	world.inventory.receive_worker("scrap", 20)  # HQ room is finite: 60 wood would fill it before any scrap fits
	var cell := spot(world.sim, "sawmill")
	world.settlement.place("sawmill", cell, false, [])
	world.sim.sync_stations()
	world._rebuild_buildings()
	var kinds := {"building": world.settlement.building_at(cell), "worker": 0, "node": str(world.sim.resource_nodes[0]["id"]), "section": Vector2i(0, 1),
		"village": str(world.sim.neighbors.order[0]), "nest": 0, "goal": 0}
	world.settlement.revealed[world.sim.neighbors.places[kinds["village"]]["section"]] = true
	for kind in kinds:
		world.selection = {"type": kind, "id": kinds[kind]}
		world._refresh_selection()
		check(world.selection_card.visible and not world._card_model().is_empty(), "a %s tap shows the Card" % kind)
	# Regression (final test pass): the Card sat over the hero in the perspective follow view. A card that fits
	# between the HUD and the hero now ends above the hero's head.
	world.selection = {"type": "nest", "id": 0}
	world._refresh_selection()
	world._update_camera()
	world._update_hud()
	await process_frame
	world._update_hud()
	var feet: Vector2 = world.camera.unproject_position(world.player.global_position)
	var card_rect: Rect2 = world.selection_card.get_global_rect()
	var hud_end: float = world.hud.top_panel.get_global_rect().end.y
	var clear_end: float = feet.y - world.selection_card.HERO_CLEAR
	check(card_rect.position.y >= hud_end and card_rect.end.y < feet.y - 30.0 and card_rect.end.y <= maxf(clear_end, card_rect.position.y + card_rect.size.y) + 0.5 and card_rect.end.y < world.get_viewport().get_visible_rect().size.y - world.selection_card.BOTTOM_GAP, "the nest Card sits below the HUD and ends above the hero's feet, as high as it fits (card %s, hero feet y %.0f)" % [card_rect, feet.y])
	world.selection = {"type": "worker", "id": 0}
	world._refresh_selection()
	world._update_hud()
	await process_frame
	world._update_hud()
	card_rect = world.selection_card.get_global_rect()
	check(card_rect.size.y <= clear_end - hud_end - 40.0 and card_rect.end.y <= clear_end + 0.5, "a worker Card that fits ends clear of the whole hero (card %s, clear above y %.0f)" % [card_rect, clear_end])
	world.selection = {}
	world._refresh_selection()
	# The Hero screen: the HP/bag row opens the "You" sheet.
	world.hud.panel_requested.emit("gear")
	world._update_hud()
	check(world.management_open and world.hud.management_tab == "gear" and world.strategy_panel.gear_panel.visible, "the hero row opens the Hero sheet")
	check((world.strategy_panel.gear_panel.find_children("*", "Label", true, false)[0] as Label).text == "Hero", "the Hero sheet is titled Hero")
	world.set_management(false)
	# A minute-60-like town: everything revealed, Settlers, villages found, goods made.
	world.sim.clock.ticks = 36000
	for s in Valley.all_sections():
		world.settlement.revealed[s] = true
	world.settlement.tier = "settlers"
	world.sim.housing.settlement_tier = "settlers"
	world.inventory.receive_worker("planks", 10)
	world.sim.workers[0].wait_reason = "no input"
	await _screen_budget(world, "minute-60 Relaxed")
	world.sim.workers[0].wait_reason = ""
	check(world.hud.tab_buttons["valley"].visible and world.hud.tab_buttons["routes"].visible and world.hud.tab_buttons["facts"].visible, "minute 60: Map, Trade and Facts are revealed")
	# Standard keeps Cache and Auto under More (and then Home carries More, not Start over).
	world.sim.set_difficulty("standard")
	world._update_hud()
	check(world.hud.menu_buttons["more"].visible and not world.hud.menu_buttons["start_over"].visible and world.hud.more_buttons["cache"].visible and world.hud.more_buttons["auto"].visible, "Standard: More holds Cache and Auto")
	world.queue_free()
	await process_frame

# --- the Map ----------------------------------------------------------------------------------------
func _map() -> void:
	var world := fresh()
	await process_frame
	world.set_management(true, "build")
	check(world.management_open, "fixture: a sheet is open")
	# Sample the same early transition even on a slow frame under CI load.
	world.hud.tab_buttons["valley"].pressed.emit()
	world._update_hud()
	world._update_camera(1.0 / 60.0)
	check(world.overview.active and not world.management_open, "Map enters the overview and closes the sheet")
	check(world.map_layer.visible and world.map_layer.legend.visible and world.map_layer.legend_label.text.contains("☠ Nest"), "the map layer and its legend show")
	# Regression (final test pass): the layer draws while the perspective follow view still eases into the
	# map; a section with a corner behind the camera projected to a broken quad and Godot logged
	# "Invalid polygon data, triangulation failed" every frame. Such sections are skipped, never drawn broken.
	var behind := 0
	var broken := 0
	for s in Valley.all_sections():
		var r: Rect2 = Valley.section_rect(s)
		var q: PackedVector2Array = world.map_layer._quad_or_empty(r)
		for corner in [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.position.x, 0, r.end.y)]:
			if world.camera.is_position_behind(corner):
				behind += 1
				broken += 0 if q.is_empty() else 1
		if not q.is_empty() and Geometry2D.triangulate_polygon(q).is_empty():
			broken += 1
	check(world.camera.projection == Camera3D.PROJECTION_PERSPECTIVE and behind > 0 and broken == 0, "while the camera eases into the Map, sections behind it are skipped and every drawn quad triangulates (%d corners behind, %d broken)" % [behind, broken])
	check(world.map_layer.get_index() < world.hud.top_panel.get_index() and world.map_layer.get_index() < world.hud.tabs.get_index(), "the map layer draws behind the top panel and the bottom bar (regression: a ＋ drew over the goal row)")
	await process_frame
	world._update_hud()
	await process_frame
	var legend_rect: Rect2 = world.map_layer.legend.get_global_rect()
	check(root.get_visible_rect().grow(1.0).encloses(legend_rect) and legend_rect.end.y <= world.hud.tabs.get_global_rect().position.y + 1.0, "the legend sits on screen above the bottom bar (%s)" % legend_rect)
	check(not world.mobile.joystick.visible and not world.mobile._buttons.visible and not world.hud.interaction_pill.visible, "the joystick, the context buttons and the pill hide on the Map")
	check(world.hud.tab_buttons["valley"].button_pressed, "the Map button shows pressed")
	check(world.route_line.visible == (not world.sim.neighbors.routes.is_empty()), "trader routes show on the Map when there are any")
	world.hud.tab_buttons["valley"].pressed.emit()
	world._update_hud()
	check(not world.overview.active and not world.map_layer.visible and world.mobile.joystick.visible, "tapping Map again returns to the hero and the joystick")
	world.hud.tab_buttons["valley"].pressed.emit()
	world._update_camera()
	var hero_screen: Vector2 = world.camera.unproject_position(world.sim.hero.position)
	check(world.select_at_screen(hero_screen) and not world.overview.active, "tapping the hero leaves the Map")
	world.hud.tab_buttons["valley"].pressed.emit()
	for i in 40:
		world.camera_zoom(1.12)
		if not world.overview.active:
			break
	check(not world.overview.active, "pinching in leaves the Map")
	# A nest tap opens the nest card (name, infected, strength word).
	var nest: Dictionary = world.sim.nests.nests[0]
	world.settlement.revealed[nest["section"]] = true
	world.set_overview(true)
	world.overview.focus = Vector3(nest["center"].x, 0, nest["center"].z)
	world._update_camera()
	world.select_at_screen(world.camera.unproject_position(nest["center"]))
	check(world.selection.get("type") == "nest" and int(world.selection["id"]) == 0, "tapping a nest on the Map selects it (%s)" % str(world.selection))
	var nest_card: Dictionary = world._card_model()
	# The Stage 2 P1 nest card (nest_card.gd) carries the strength word in its title.
	var nest_title := str(nest_card.get("title", ""))
	check(nest_title.begins_with(str(nest["name"]).to_upper()) and nest_title.to_lower().contains(CardData.strength_word(CardData.nest_points(world, nest))), "the nest card names the nest and its strength (%s)" % nest_title)
	# A village tap opens the read-only village card.
	var id: String = world.sim.neighbors.order[0]
	world.settlement.revealed[world.sim.neighbors.places[id]["section"]] = true
	var post: Vector3 = world.sim.neighbors.post(id)
	world.overview.focus = Vector3(post.x, 0, post.z)
	world._update_camera()
	world.select_at_screen(world.camera.unproject_position(post))
	var village: Dictionary = world._card_model()
	check(world.selection.get("type") == "village" and str(village.get("title", "")).begins_with(str(world.sim.neighbors.def(id)["name"]).to_upper()) and str(village["title"]).contains(world.sim.neighbors.friend_pips(id)), "tapping a village opens its card with friendship (%s)" % str(village.get("title", "")))
	check(village["buttons"].is_empty() and str(village["lines"]).contains("Wants"), "the village card is read-only and says what they want")
	world.set_overview(false)
	check(world.selection.is_empty(), "leaving the Map closes its card")
	world.queue_free()
	await process_frame

# --- claiming from the Map --------------------------------------------------------------------------
func _claim_fixture(world: World) -> void:
	world.inventory._deposited["wood"] = 99
	world.inventory._deposited["scrap"] = 99
	world.faction.first_assigned = true
	world.sim.inventory.storage_capacity = 600
	for good in ["wood", "scrap", "food", "planks"]:
		world.sim.inventory.receive_worker(good, 80)
	world.settlement.place("depot", spot(world.sim, "depot"), false, [])
	world.sim.sync_stations()

func _claim_from_map() -> void:
	var section := Vector2i(0, 1)
	var by_map := fresh()
	var by_command := fresh()
	await process_frame
	_claim_fixture(by_map)
	_claim_fixture(by_command)
	check(by_map.settlement.claim_problems(section, true).is_empty(), "fixture: %s can be claimed (%s)" % [section, str(by_map.settlement.claim_problems(section, true))])
	by_map.hud.tab_buttons["valley"].pressed.emit()
	var centre: Vector3 = Valley.section_center(section)
	by_map.overview.focus = Vector3(centre.x, 0, centre.z)
	by_map._update_camera()
	by_map._update_hud()
	await process_frame
	by_map.select_at_screen(by_map.camera.unproject_position(centre))
	check(by_map.selection.get("type") == "section" and by_map.selection.get("id") == section, "tapping land on the Map selects its section (%s)" % str(by_map.selection))
	var model: Dictionary = by_map._card_model()
	check(str(model.get("title", "")).begins_with("WOODLAND"), "the section card is titled with the land's name (%s)" % str(model.get("title", "")))
	check(str(model["lines"]).contains("Ready: tap Claim this land"), "the section card carries the claim lines")
	await process_frame
	var claim: Button = null
	for b in by_map.selection_card.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with("Claim this land · ") and b.is_visible_in_tree():
			claim = b
	check(claim != null and not claim.disabled and claim.get_meta("primary", false), "the card's primary button is Claim this land · cost")
	if claim != null:
		claim.pressed.emit()
	check(by_command.strategy_command("claim", "claim", section), "the old Build > Land path (the strategy command) claims too")
	check(by_map.settlement.owned.has(section) and by_map.settlement.owned.size() == by_command.settlement.owned.size(), "Claim on the section card claims the land")
	check(by_map.inventory.stock_snapshot() == by_command.inventory.stock_snapshot(), "and costs exactly what the old path cost")
	check(by_map._card_model().get("badge", "") == "Yours" and by_map._card_model()["buttons"].is_empty(), "the card then says the land is yours")
	# Land far from storage says so.
	var far := Vector2i(4, 4)
	by_map.settlement.revealed[far] = true
	var far_card: Dictionary = CardData.section(by_map, far, 41.0)
	check(str(far_card["lines"]).contains("Far from storage (41 s)"), "land outside every storage ring says how far it is")
	check(not str(CardData.section(by_map, section, 12.0)["lines"]).contains("Far from storage"), "land inside a ring does not")
	check(not by_map.strategy_panel.category_buttons.has("land"), "Build has no Land category")
	by_map.queue_free()
	by_command.queue_free()
	await process_frame

# --- V2 extras by tier ------------------------------------------------------------------------------
func _cards_shown(world: World) -> Dictionary:
	world.set_management(true, "build")
	world._update_hud()
	var out := {}
	for kind in world.strategy_panel.cards:
		out[kind] = world.strategy_panel.cards[kind].visible
	return out

func _tier_gating() -> void:
	var world := fresh()
	await process_frame
	var shown := _cards_shown(world)
	for kind in ["quarry", "flax_field", "loom", "bakery", "brickworks", "tailor"]:
		check(shown.has(kind) and shown[kind], "Survivors can see requirements for %s" % kind)
	for kind in ["gunsmith", "barracks", "armoury"]:
		check(not shown.has(kind), "%s has no Build card in R1" % kind)
	check(shown["sawmill"] and shown["camp"], "R1 cards still show")
	for tier in ["settlers", "engineers"]:
		world.settlement.tier = tier
		world.sim.housing.settlement_tier = tier
		shown = _cards_shown(world)
		for kind in ["quarry", "flax_field", "loom", "bakery"]:
			check(shown[kind], "%s: the %s card shows" % [tier.capitalize(), kind])
		for kind in ["brickworks", "tailor"]:
			check(shown[kind], "%s: the %s card shows" % [tier.capitalize(), kind])
		for kind in ["gunsmith", "barracks", "armoury"]:
			check(not ReleaseGate.building_shown(world.sim, kind), "%s: %s stays hidden (R2)" % [tier.capitalize(), kind])
	world.settlement.tier = "survivors"
	world.sim.housing.settlement_tier = "survivors"
	check(ReleaseGate.good_shown(world.sim, "bread") and not ReleaseGate.good_shown(world.sim, "gun_parts"), "Survivors see active production goods")
	world.inventory.receive_worker("bread", 3)
	check(ReleaseGate.good_shown(world.sim, "bread"), "a V2 good the town holds is shown")
	var rows: Array = FactsData.numbers(world.sim)["goods"].map(func(r): return str(r["good"]))
	check(rows.has("bread"), "and it has a Facts row (%s)" % str(rows))
	world.queue_free()
	await process_frame

# --- the goal card ----------------------------------------------------------------------------------
func _goal_card() -> void:
	var world := fresh()
	await process_frame
	world.settlement.tier = "settlers"
	world.sim.housing.settlement_tier = "settlers"
	world.hud.goal_requested.emit()
	await process_frame
	var dialogs := world.find_children("*", "AcceptDialog", true, false)
	check(dialogs.is_empty(), "the goal card opens no dialog")
	var model: Dictionary = world._card_model()
	check(world.selection.get("type") == "goal" and world.selection_card.visible and str(model.get("title", "")) == "NEXT TIER · Engineers", "the goal card is a Card titled NEXT TIER · Engineers (%s)" % str(model.get("title", "")))
	# Stage 3: the two ✓/✗ step lines come first; the road to tools and the Ambitions section follow.
	check(model["lines"].size() >= 2 and str(model["lines"][0]).contains("Settlers in supplied houses") and str(model["lines"][1]).contains("supplied L2 house") and model["lines"].slice(0, 2).all(func(l): return str(l).begins_with("✓") or str(l).begins_with("✗")), "one ✓/✗ line per step (%s)" % str(model["lines"]))
	# Visual budget: the HUD is still at most 190 px tall at 540x960.
	world._update_hud()
	await process_frame
	await process_frame
	check(world.hud.top_panel.size.y <= 190.0, "the HUD is at most 190 px tall at 540x960 (%d px)" % int(world.hud.top_panel.size.y))
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
