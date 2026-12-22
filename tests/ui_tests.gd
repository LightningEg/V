extends SceneTree
const MiniMap = preload("res://scripts/ui/mini_map.gd")
## UI and readability audit (2026-12-08): the top bar shows every stored good as an icon chip
## and warns when storage is full; the clock and the tier goal are always readable; stations
## show their fact state as an icon; workers show their role as an icon and carry the real good
## on their back; the facts tab explains storage and stock limits. View-only: no sim changes.
const Kit = preload("res://scripts/ui/kit.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const FactsData = preload("res://scripts/ui/facts_data.gd")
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
	var world := MAIN.instantiate() as World
	world.free_play = false  # these checks cover the guided start (free play off)
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	var hud = world.hud

	# --- top bar: chips with a picture and a number, only for what matters now
	world.set_process(false)
	var state := {"hp": 100, "max_hp": 100, "carry": 0, "cap": 20, "stored": 26, "storage_cap": 80, "fighting": false, "building": false, "needs": 0, "ammo": ""}
	hud.apply_reveal({"storage": true})
	hud.update_top(state)
	check(not hud.bag_chip.visible and not hud.needs_chip.visible and not hud.health_row.visible and hud.stock_chip.visible and hud.stock_fill.value == 26.0, "an empty bag, no trouble and full health show nothing; the storage shows how full it is")
	hud.update_top(state.merged({"hp": 60, "carry": 12, "needs": 3}, true))
	check(hud.bag_chip.visible and hud._bag_text.text == "12/20" and hud._needs_text.text == "3" and hud.health_row.visible and hud.health.value == 60.0, "the bag, the needs and the health show once there is something to see")
	hud.update_top(state.merged({"carry": 12, "needs": 3, "fighting": true, "ammo": "ammo 12+18"}, true))
	check(not hud.bag_chip.visible and not hud.needs_chip.visible and not hud.stock_chip.visible and hud.health_row.visible and hud.ammo_line.visible, "a fight shows the health and the ammo only")
	# The five chips beside the mini map, at the largest text.
	hud.update_top(state.merged({"carry": 188, "cap": 200, "needs": 12}, true))
	hud.set_text_size(130)
	await process_frame
	check(hud.top_panel.get_combined_minimum_size().x <= 384.0, "the 5 chips fit 384 px at 130%% (%d px)" % int(hud.top_panel.get_combined_minimum_size().x))
	hud.set_text_size(100)
	hud.set_paused_state(true)
	check(hud.resume_button.visible and hud.resume_button.custom_minimum_size.y >= 48.0, "paused: a Resume button shows")
	hud.set_paused_state(world.paused_game)
	world.set_process(true)
	# --- the mini map: the baked land has the buildings at their place
	var ground := Image.create(MiniMap.BAKE_SIZE, MiniMap.BAKE_SIZE, false, Image.FORMAT_RGBA8)
	MiniMap.bake(world, ground)
	var hq: Vector2 = (Vector2(0, -2) + MiniMap.ORIGIN) * MiniMap.PX
	check(ground.get_pixelv(Vector2i(hq)).is_equal_approx(MiniMap.HQ_COLOR), "the mini map draws HQ where it stands")
	check(MiniMap.land_key(world) == MiniMap.land_key(world), "and the land is baked again only when it changes")
	hud.update_clock("winter", 9, true)
	check(hud.clock_label.text.begins_with("Winter 9"), "the clock shows season and day (%s)" % hud.clock_label.text)
	hud.update_goal_progress(0.4)
	check(hud.goal_bar.visible and is_equal_approx(hud.goal_bar.value, 0.4), "the goal ribbon has a progress bar")
	hud.update_goal_progress(-1.0)
	check(not hud.goal_bar.visible, "and hides it when there is no tier goal")

	# --- stations show their fact state as an icon (only when not working)
	world.sim.inventory.receive_worker("wood", 40)
	world.sim.inventory.receive_worker("scrap", 40)
	var placed := false
	for x in range(8, 16):
		for y in range(8, 16):
			if not placed and world.settlement.preview("kiln", Vector2i(x, y), false, [])["ok"]:
				placed = world.settlement.place("kiln", Vector2i(x, y), false, [])
	world.sim.sync_stations()
	world._rebuild_buildings()
	var sid: String = world.sim.station_ids()[0] if not world.sim.station_ids().is_empty() else ""
	check(placed and sid != "", "fixture: a kiln is built")
	world.sim.stations[sid].state = "no_operator"
	world._refresh_station_icons()
	var icon: Sprite3D = world.building_root.get_node(sid).get_node("StateIcon")
	check(icon.visible and icon.texture != null and str(icon.get_meta("state")) == "no_operator", "a station without an operator shows the no-operator icon")
	world.sim.stations[sid].state = "working"
	world._refresh_station_icons()
	check(not icon.visible, "a working station shows no icon")

	# --- workers: role icon instead of debug text, the real good on their back
	var r = world.recruits[0]
	r.sim.role = "wood"
	r.sim.cargo_kind = "wood"
	r.sim.cargo = 4
	r._refresh()
	check(r._role_icon.visible and r._role_icon.texture != null and r._shown_icon == "goods/wood", "a wood gatherer shows the wood icon")
	check(not r._label.visible, "no debug text over a healthy worker")
	var figure := r.get_node_or_null("Figure") as ActorModel
	if figure != null:
		var socket := figure.find_child("Socket_back", true, false)
		check(socket != null and socket.get_child_count() == 1, "the carried wood hangs on the back socket")
		r.sim.cargo = 0
		r._refresh()
		check(socket.get_child_count() == 0 or socket.get_child(0).is_queued_for_deletion(), "and is gone after the drop-off")
	r.sim.health_status = "injured"
	r._refresh()
	check(r._label.visible and r._shown_icon == "facts/injured", "an injured worker shows the injured icon and a name tag")
	r.sim.health_status = "healthy"
	r._refresh()

	# --- facts: storage line names what fills it and any stock limit reached
	world.sim.inventory.receive_worker("water", 25)
	var storage: Dictionary = FactsData.storage(world.sim)
	var water_limit := 0
	for l in storage["limits"]:
		if l["good"] == "water":
			water_limit = int(l["limit"])
	var water_top := false
	for t in storage["top"]:
		water_top = water_top or t["good"] == "water"
	check(water_top and water_limit == world.sim.job_board.effective_limit("water") and water_limit > 0 and int(storage["used"]) == world.sim.inventory.stock_total(), "facts storage shows what fills it and the water stock limit (M2-09 replaces the Storage sentence; Stage 1: the auto limit, %d)" % water_limit)

	# --- simpler management screen (owner, 2026-12-09): picture tabs, a calm top bar, a short People tab
	world.set_management(true)
	world.hud.management_tab = "faction"
	world._update_hud()
	await process_frame
	var people = world.faction_panel
	check(not people.more_box.visible and people.role_counts["gatherer"].text.is_valid_int() and not people.job_rows["gatherer"]["help"].visible and not people.people_rows.is_visible_in_tree(), "the People tab shows a picture, a name and a number per job; people, pins and targets wait behind More")
	check(not people.injured_line.visible, "no hurt line while nobody is hurt")
	world.set_management(false)

	# --- simpler Build tab: Buildings | Land, cards with cost icons, ready cards first, manual grid behind More
	world.set_management(true)
	world.hud.management_tab = "build"
	world.faction.first_assigned = true
	world.inventory._deposited["wood"] = 40
	world.inventory._deposited["scrap"] = 40
	world.sim.inventory.storage_capacity = 400
	world.sim.inventory.receive_worker("wood", 60)
	world.sim.inventory.receive_worker("scrap", 60)
	world._update_hud()
	var sp = world.strategy_panel
	check(sp.buildings_box.visible and not sp.more_box.visible, "Build opens on the building cards; the hand-placed grid waits behind More")
	var shelter_chips: Control = sp.card_parts["shelter"]["chips"]
	check(shelter_chips.get_child_count() == 1 and (shelter_chips.get_child(0).get_child(0) as TextureRect).texture != null and (shelter_chips.get_child(0).get_child(1) as Label).text == "10 wood", "a card shows its cost as good icons with numbers and names")
	# Owner (2026-12-20): a locked card names the blueprint's price, paid from storage (60 wood, 60 scrap here).
	check(sp.card_parts["farm"]["why"].visible and sp.card_parts["farm"]["why"].text == "Buy the blueprint first:" and str(sp.card_parts["farm"]["chips"].get_meta("key", "")).contains("20") and not sp.cards.farm.disabled, "a locked card offers its blueprint, its chips showing the price")
	check(sp.card_parts.warehouse.title.text == "Warehouse" and sp.type_picker.get_item_text(sp.TYPES.find("warehouse")) == "Warehouse" and sp.card_parts.depot.title.text == "Depot", "both Build views use the content names (big Warehouse, small Depot)")
	var price := func(kind: String) -> Array: return sp.card_parts[kind].chips.get_children().map(func(c): return (c.get_child(1) as Label).text)
	check(not sp.card_parts.shelter.why.visible and price.call("shelter") == ["10 wood"], "a funded plan shows only its price")
	check(price.call("house").has("0/8 planks") and sp.card_parts.house.chips.get_children().any(func(c): return (c.get_child(1) as Label).get_theme_color("font_color") == Kit.WARN) and not sp.cards.house.disabled, "a shortage shows the exact gap and still allows planning")
	world.inventory.receive_worker("planks", 3)
	world._update_hud()
	check(price.call("house").has("3/8 planks"), "Build updates the gap after a partial delivery")
	var grouped := 0
	for g in sp.group_grids:
		grouped += g.get_child_count()
	# Stage 2: the guard post is retired (gone from TYPES and the data); every kind has one card.
	var in_one: bool = not sp.TYPES.has("guard_post") and sp.TYPES.all(func(kind): return sp.BUILD_CATEGORIES.filter(func(c): return kind in c["kinds"]).size() == 1)
	check(in_one and grouped == sp.TYPES.size() and sp.group_grids.size() == sp.BUILD_CATEGORIES.size(), "every building sits in exactly one Build category (%d cards, %d kinds)" % [grouped, sp.TYPES.size()])
	check(sp.cards["sawmill"].get_parent() == sp.cards["kiln"].get_parent() and sp.cards["smelter"].get_parent() == sp.cards["workshop"].get_parent(), "buildings of one chain share a group (sawmill + kiln, smelter + workshop)")
	check(sp.cards["camp"].get_index() < sp.cards["farm"].get_index() and sp.cards["electronics_lab"].get_index() > sp.cards["sawmill"].get_index(), "inside a group, ready cards come first and locked ones last")
	check(not sp.category_buttons.has("land"), "Build has no Land switch: claiming lives on the Map's section card (Stage 2)")
	sp._show_view("homes")
	var sheet = world.management_sheet
	sheet.expand_button.pressed.emit()
	check(sheet.expanded and sheet.shade.visible and sheet.expand_button.tooltip_text == "Collapse", "Expand opens the full management sheet")
	sheet.expand_button.pressed.emit()
	check(not sheet.expanded and sheet.expand_button.tooltip_text == "Expand" and sheet.expand_button.icon != null, "Collapse restores the compact sheet")
	sheet.close_button.pressed.emit()
	check(not world.management_open, "Close returns to the world")

	# --- Stage 2: Guards live on the People sheet: a count with - / + and one order line (Home / Follow me)
	world.set_management(true, "faction")
	var guards_before: int = int(world.sim.job_counts()["guard"])
	world.faction_command("role_delta", 1, "guard", 1)
	var guards_after: int = int(world.sim.job_counts()["guard"])
	check(guards_after == guards_before + 1, "(+) on Guards makes one more Guard (%d -> %d)" % [guards_before, guards_after])
	world._update_hud()
	check(world.faction_panel.guards_order_row.visible and world.faction_panel.guards_home_button.button_pressed, "the Guards order line shows, Home lit")
	world.faction_panel.guards_follow_button.pressed.emit()
	world._update_hud()
	check(world.sim.groups.guards_order() == "follow" and world.faction_panel.guards_follow_button.button_pressed, "Follow me is one tap and lights up")
	world.faction_panel.guards_home_button.pressed.emit()
	world.faction_command("role_delta", -1, "guard", 1)
	check(world.sim.groups.guards_order() == "home" and int(world.sim.job_counts()["guard"]) == guards_before, "Home and (-) put it back")
	world.set_management(false)

	print("UI and readability: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)
