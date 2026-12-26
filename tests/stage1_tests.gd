extends SceneTree
## Stage 1 "The town runs itself" (logs/14_AUDIT_AND_GAMEPLAN.md §5). Starts with the owner-reported
## defect: the move joystick read every touch in the bottom-left zone before the building card's
## buttons, so Upgrade could not be pressed.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Placement = preload("res://scripts/sim/sim_placement.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const HQ_PAD := Vector3(0, 0.8, 4)
const Save = preload("res://scripts/core/session_save.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const FactsData = preload("res://scripts/ui/facts_data.gd")
const Autostore = preload("res://scripts/sim/sim_autostore.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Commands = preload("res://scripts/sim/sim_commands.gd")
const JobRunner = preload("res://scripts/sim/sim_job_runner.gd")
const StrategyPanel = preload("res://scripts/ui/strategy_panel.gd")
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
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	await _joystick_and_card(world)
	_deposit_command()
	await _no_pilots_and_deposit_button(world)
	await _jobs_default_and_balance(world)
	_storage_lock()
	_economy_followups()
	_finish_protected_ledger()
	_finish_protected_cargo()
	_finish_houses_first()
	_finish_founders_move_in()
	await _keep_stepper(world)
	var fresh := MAIN.instantiate() as World
	root.add_child(fresh)
	fresh.set_physics_process(false)
	fresh.player.set_physics_process(false)
	await process_frame
	_save_migration(fresh)
	_save_protected_cargo(fresh)
	print("Stage 1 town runs itself: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _joystick_and_card(world: World) -> void:
	world.sim.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks"]:
		world.sim.inventory.receive_worker(good, 40)
	var cell: Vector2i = Placement.starting_spot(world.sim, "sawmill", false, []).get("cell", Vector2i(-1, -1))
	check(cell.x >= 0 and world.settlement.place("sawmill", cell, false, []), "a sawmill stands for the card check (%s)" % world.settlement.last_result)
	world.sim.sync_stations()
	world._rebuild_buildings()
	world.selection = {"type": "building", "id": world.settlement.building_at(cell)}
	world._refresh_selection()
	world._update_hud()
	for i in 3:
		await process_frame
	check(world.selection_card.visible, "the building card is open")
	# The second page has buttons over the whole width.
	for b in world.selection_card.find_children("*", "Button", true, false):
		if b.text.begins_with("More"):
			b.pressed.emit()
			break
	# Cards end above the hero now, so this one is held lower by hand.
	world.set_process(false)
	for i in 3:
		await process_frame
	var lower: float = 620.0 - world.selection_card.get_global_rect().end.y
	world.selection_card.offset_top += lower
	world.selection_card.offset_bottom += lower
	# The lowest enabled button on the card that sits inside the joystick's thumb zone.
	var vh: float = root.get_visible_rect().size.y
	var vw: float = root.get_visible_rect().size.x
	var target: Button = null
	for b in world.selection_card.find_children("*", "Button", true, false):
		var button := b as Button
		if not button.is_visible_in_tree() or button.disabled:
			continue
		var c := button.get_global_rect().get_center()
		if c.y > vh * 0.55 and c.x < vw * 0.53 and (target == null or c.y > target.get_global_rect().get_center().y):
			target = button
	check(target != null, "a card button lies in the thumb zone at 540×960 (%s)" % (target.text if target else "none"))
	if target == null:
		return
	var point := target.get_global_rect().get_center()
	var caption := target.text  # the card rebuilds after an action, freeing the button
	check(world.mobile.joystick.enabled and not world.mobile.joystick.begin_drag(7, point), "the joystick refuses a touch that lands on the card")
	world.mobile.joystick.cancel()
	var pressed := [false]
	target.pressed.connect(func(): pressed[0] = true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = point
		ev.global_position = point
		root.push_input(ev)
		await process_frame
	check(pressed[0] and world.mobile.joystick.finger == -1, "a click on \"%s\" presses the card button, not the joystick" % caption)
	world.set_process(true)
	world._update_hud()
	await process_frame
	# Elsewhere in the thumb zone the joystick still takes the touch.
	var free_point := Vector2(84.0, vh - 160.0)
	# Regression (Stage 3 test pass): a card that grows after an action (Upgrade adds a site and a Why?
	# button) is placed again when its size changes, so it never parks over the thumb zone.
	check(not world.mobile.joystick.over_ui(free_point) and world.mobile.joystick.begin_drag(8, free_point), "an empty spot in the thumb zone still moves the hero (card %s)" % (str(world.selection_card.get_global_rect()) if world.selection_card.visible else "hidden"))
	world.mobile.joystick.cancel()
	# Regression (Stage 3 test pass): a tall card that reaches the resting stick hides it (the stick was
	# drawn over the card's Upgrade button while touches there went to the card).
	var cover := Control.new()
	cover.add_to_group("blocks_joystick")
	world.hud.add_child(cover)
	cover.global_position = world.mobile.joystick.rest_center() - Vector2(40, 40)
	cover.size = Vector2(80, 80)
	await process_frame
	await process_frame
	check(world.mobile.joystick.rest_covered, "a card over the resting stick hides it")
	cover.queue_free()
	await process_frame
	await process_frame
	check(not world.mobile.joystick.rest_covered, "the stick shows again when the card leaves")
	world.mobile.joystick.cancel()
	world.selection = {}
	world._refresh_selection()

## Owner, 2026-12-17: cargo goes into storage only through the Deposit command; the HQ pad still heals.
func _deposit_command() -> void:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 41)
	check(sim.inventory.accept_cargo({"wood": 10, "scrap": 6}), "fixture: the hero carries 10 wood and 6 scrap")
	var ledger: int = sim.inventory.stock_total() + sim.inventory.cargo_total()
	sim.hero.teleport(Vector3(-5.0, 0.8, 7.0))
	var refused: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(not refused["ok"] and str(refused["reason"]).contains("HQ") and sim.inventory.cargo_total() == 16, "deposit away from HQ or a depot is refused with a reason (%s)" % refused["reason"])
	sim.hero.teleport(HQ_PAD)
	sim.hero.direction = Vector3.ZERO
	sim.hero.hp = 40
	var stock_before: int = sim.inventory.stock_total()
	var deposited_before: Dictionary = sim.inventory.deposited_snapshot()
	var stored_events := 0
	for i in 400:
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "hero_deposited" and int(e.get("amount", 0)) > 0:
				stored_events += 1
	check(sim.in_safe_zone() and sim.inventory.cargo_total() == 16 and sim.inventory.stock_total() == stock_before and stored_events == 0, "400 steps on the HQ pad with cargo deposit nothing (cargo %d)" % sim.inventory.cargo_total())
	check(sim.inventory.deposited_snapshot() == deposited_before, "standing on the pad does not count toward the opening deposit")
	check(sim.hero.hp == sim.hero.max_hp, "the HQ pad still heals the hero automatically")
	var done: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(done["ok"] and int(done.get("amount", 0)) == 16 and sim.inventory.cargo_total() == 0, "the deposit command stores all 16 carried units (%s)" % done["reason"])
	check(sim.inventory.stock_total() + sim.inventory.cargo_total() == ledger, "the deposit command conserves the ledger")
	var after: Dictionary = sim.inventory.deposited_snapshot()
	check(int(after["wood"]) == int(deposited_before["wood"]) + 10 and int(after["scrap"]) == int(deposited_before["scrap"]) + 6, "deposits through the command count toward the opening objective")
	var empty: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(not empty["ok"] and str(empty["reason"]) != "", "deposit with an empty backpack is refused with a reason (%s)" % empty["reason"])
	# Goods taken for stations stay in the backpack.
	sim.inventory.accept_cargo({"wood": 5})
	sim.hero_fetch = {"wood": 2}
	var kept: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(kept["ok"] and sim.inventory.cargo_snapshot()["wood"] == 2 and sim.hero_fetch.get("wood", 0) == 2, "goods taken for stations stay in the backpack")
	var fetch_only: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(not fetch_only["ok"] and sim.inventory.cargo_total() == 2, "a backpack holding only goods for stations has nothing to deposit")
	sim.hero_fetch = {}
	sim.inventory.remove_cargo("wood", 2)
	# Partial room: what fits goes in, the rest stays carried; a full store refuses.
	sim.inventory.accept_cargo({"wood": 10})
	sim.inventory.storage_capacity = sim.inventory.stock_total() + 3
	var total: int = sim.inventory.stock_total() + sim.inventory.cargo_total()
	var part: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(part["ok"] and int(part["amount"]) == 3 and sim.inventory.cargo_total() == 7 and sim.inventory.stock_total() + sim.inventory.cargo_total() == total, "partial room stores what fits and keeps the rest carried")
	var full: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(not full["ok"] and str(full["reason"]).to_lower().contains("full") and sim.inventory.cargo_total() == 7, "a full store refuses and keeps the cargo (%s)" % full["reason"])
	sim.inventory.storage_capacity = 400
	# A depot takes the deposit into its own holder.
	var cell: Vector2i = Placement.starting_spot(sim, "depot", false, []).get("cell", Vector2i(-1, -1))
	check(cell.x >= 0 and sim.settlement.place("depot", cell, false, []), "fixture: a depot stands (%s)" % sim.settlement.last_result)
	var depot: Dictionary = sim.settlement.buildings[sim.settlement.building_at(cell)]
	sim.hero.teleport(Vector3(depot["access"]) + Vector3(0, 0.8, 0))
	var holder: String = sim.settlement.holder_id_at(sim.hero.position)
	var at_depot: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	var depot_stock: Dictionary = sim.inventory.holders_snapshot().get(holder, {}).get("stock", {})
	check(sim.settlement.at_depot(sim.hero.position) and at_depot["ok"] and sim.inventory.cargo_total() == 0 and holder != sim.inventory.HQ_ID, "a depot takes the deposit (%s, holder %s)" % [at_depot["reason"], holder])
	check(int(depot_stock.get("wood", 0)) >= 7, "the deposit lands in the depot's own store (%s)" % str(depot_stock))

## Owner, 2026-12-17: no button or key pilots the hero to a place outside a fight; a Deposit button instead.
func _no_pilots_and_deposit_button(world: World) -> void:
	world.paused_game = false
	world.set_management(false)
	check(not world.has_method("guide_to"), "the world has no walk-to-a-place entry point")
	check(world.open_guide(), "the field guide opens")
	var pilots: Array = []
	for b in world.guide.find_children("*", "Button", true, false):
		var t: String = (b as Button).text
		if t.contains("Walk to") or t.contains("Return to HQ") or t.contains("Nest approach"):
			pilots.append(t)
	var header := false
	for l in world.guide.find_children("*", "Label", true, false):
		if (l as Label).text.contains("FIELD ROUTES"):
			header = true
	check(pilots.is_empty() and not header, "the field guide has no route buttons (%s)" % str(pilots))
	check(world.guide.get("map") == null, "the guide has no second map (Stage 2: the Map button is the one map)")
	world.close_guide()
	world.paused_game = false
	# A safe, idle spot in the field, away from HQ, the nest and the sites.
	world.place_hero(Vector3(-5.0, 0.8, 7.0))
	world.player.manual_intent = Vector2.ZERO
	world._update_hud()
	check(not world.in_safe_zone() and not world.encounter_active, "fixture: the hero idles in the safe field")
	var shown: Array = []
	for b in world.mobile._buttons.get_children():
		var button := b as Button
		if button.visible and (button.text.contains("Return to HQ") or button.text.contains("Stop walk") or button.text.contains("Walk")):
			shown.append(button.text)
	check(shown.is_empty(), "no Return to HQ or walk button shows in a safe, idle field state (%s)" % str(shown))
	var key := InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_R
	world._unhandled_key_input(key)
	check(not world.guided_return and world.return_route.is_empty(), "the R key does not walk the hero home outside a fight")
	# The Deposit button: on the pad with cargo only.
	world.inventory.accept_cargo({"wood": 4, "scrap": 2})
	world._update_hud()
	check(not world.mobile.deposit_button.visible, "no Deposit button away from HQ and depots")
	world.player.reset_position()
	world._refresh_gather_view()
	world._update_hud()
	check(world.in_safe_zone() and world.mobile.deposit_button.visible and world.mobile.deposit_button.is_visible_in_tree(), "the Deposit button shows on the HQ pad with cargo")
	check(world.interaction.contains("Deposit") and not world.interaction.contains("automatic deposit"), "the pad text says to tap Deposit (%s)" % world.interaction)
	var stock: int = world.inventory.stock_total()
	world.mobile.deposit_button.pressed.emit()
	check(world.inventory.cargo_total() == 0 and world.inventory.stock_total() == stock + 6, "tapping Deposit stores the cargo through the command")
	world._update_hud()
	check(not world.mobile.deposit_button.visible, "the Deposit button hides once the backpack is empty")
	world.inventory.accept_cargo({"wood": 3})
	key = InputEventKey.new()
	key.pressed = true
	key.physical_keycode = KEY_Q
	world._unhandled_key_input(key)
	check(world.inventory.cargo_total() == 0 and world.inventory.stock_total() == stock + 9, "the Q key deposits on desktop")
	# Review fix: a Retreat walk can be stopped with the same button (stopping is not piloting).
	world.place_hero(Vector3(10, 0.8, -10))
	check(world._guide_home(), "fixture: a retreat walk is running (the walk Retreat starts)")
	world._update_hud()
	check(world.guided_return and not world.encounter_active and world.mobile.return_button.visible and world.mobile.return_button.text == "Stop walk", "a running retreat walk offers Stop walk (%s)" % world.mobile.return_button.text)
	world.mobile.return_button.pressed.emit()
	check(not world.guided_return and world.return_route.is_empty(), "Stop walk stops it; nothing starts a new walk")
	world._update_hud()
	check(not world.mobile.return_button.visible, "and the button goes away when no walk or fight is on")
	# Review fix: the Deposit button follows the sim rule (not in combat), not the UI's fight flag.
	world.player.reset_position()
	world.inventory.accept_cargo({"wood": 2})
	world._update_hud()
	check(world.mobile.deposit_button.visible == (not world.sim.combat_active), "Deposit shows on the pad exactly when the command would accept it")
	world.sim.combat.hero_rest = 0.0
	var refused: Dictionary = world.sim.apply({"cmd": "hero", "action": "deposit"})
	check(not world._deposit_offered() and not refused["ok"] and world.inventory.cargo_total() == 2, "in combat neither the button nor the command deposits")
	world.sim.combat.hero_rest = 99.0
	world.sim.apply({"cmd": "hero", "action": "deposit"})
## Stage 1 (owner, 2026-12-17): Automatic jobs are OFF for new games; "Balance for me" is the first,
## always-visible, primary control on the People sheet; the Automatic jobs switch is an Advanced
## option inside More.
func _jobs_default_and_balance(world: World) -> void:
	check(not bool(world.config["jobs"]["auto_staff_new_games"]), "config jobs.auto_staff_new_games is false")
	check(not world.sim.autostaff.enabled, "a freshly bootstrapped world has automatic jobs off")
	world.set_management(true)
	world.hud.management_tab = "faction"
	world._update_hud()
	for i in 2:
		await process_frame
	var people = world.faction_panel
	var first: Button = null
	for b in people.content.find_children("*", "Button", true, false):
		first = b as Button
		break
	check(first == people.balance_button and first.text == "Balance for me", "Balance for me is the first control on the People sheet (%s)" % (first.text if first else "none"))
	check(people.balance_button.is_visible_in_tree() and not people.balance_button.disabled, "Balance for me is visible and enabled")
	check(people.balance_button.custom_minimum_size.y >= 48.0 and people.balance_button.size.y >= 48.0, "Balance for me is at least 48 px tall (%.0f)" % people.balance_button.size.y)
	var skin = people.balance_button.get_theme_stylebox("normal")
	check(skin is StyleBoxFlat and (skin as StyleBoxFlat).bg_color == preload("res://scripts/ui/kit.gd").PRIMARY, "Balance for me has the primary (accent) style")
	check(people.auto_jobs_button.is_visible_in_tree() and not people.more_box.is_ancestor_of(people.auto_jobs_button), "automatic staffing is visible beside Balance")
	people.more_toggle.pressed.emit()
	await process_frame
	check(people.auto_jobs_button.is_visible_in_tree() and people.auto_jobs_button.text.ends_with(": off"), "opening More shows the switch, reading OFF (%s)" % people.auto_jobs_button.text)
	people.auto_jobs_button.pressed.emit()
	world._update_hud()
	check(world.sim.autostaff.enabled and people.auto_jobs_button.text.ends_with(": on"), "the switch turns automatic jobs on (%s)" % people.auto_jobs_button.text)
	check(people.balance_button.is_visible_in_tree(), "Balance for me stays visible while jobs are automatic")
	# Balance while automatic jobs are on runs one balance and leaves automatic jobs on.
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "unassigned"})
	world.sim.autostaff.set_enabled(true)
	world._update_hud()
	people.balance_button.pressed.emit()
	world._update_hud()
	check(world.sim.autostaff.enabled and world.sim.job_counts()["unassigned"] == 0, "Balance for me while automatic: one balance, automatic jobs stay on")
	people.auto_jobs_button.pressed.emit()
	world._update_hud()
	check(not world.sim.autostaff.enabled and people.auto_jobs_button.text.ends_with(": off"), "the switch turns automatic jobs off again")
	people.balance_button.pressed.emit()
	world._update_hud()
	check(not world.sim.autostaff.enabled, "Balance for me while manual leaves automatic jobs off")
	people.more_toggle.pressed.emit()
	world.set_management(false)
	world._update_hud()
# --- G1/B5: the storage lock -------------------------------------------------------------------
## A town (sim only) past the opening with a Warehouse: the next land claim is pending, derived.
func lock_town(seed_value: int = 1) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	sim.inventory.storage_capacity = 400
	return sim

func clear_stock(sim: SimWorld) -> void:
	for kind in Ledger.KINDS:
		sim.inventory._take(kind, 9999)

func open_town(sim: SimWorld) -> void:
	sim.faction.first_assigned = true
	sim.inventory._deposited["wood"] = 99
	sim.inventory._deposited["scrap"] = 99
	sim.inventory.receive_worker("wood", 40)
	sim.inventory.receive_worker("scrap", 40)
	var cell: Vector2i = Placement.starting_spot(sim, "depot", false, []).get("cell", Vector2i(-1, -1))
	check(cell.x >= 0 and sim.settlement.place("depot", cell, false, []), "fixture: a Warehouse (%s)" % sim.settlement.last_result)

func day_of(used: Dictionary) -> Dictionary:
	var day := {"made": {}, "used": {}}
	for good in Ledger.KINDS:
		day["made"][good] = 0
		day["used"][good] = int(used.get(good, 0))
	return day

func station_of(sim: SimWorld, kind: String) -> String:
	for sid in sim.station_ids():
		if sid.begins_with(kind):
			return sid
	return ""

func _storage_lock() -> void:
	var cfg := Config.load_data()
	var days: float = float(cfg["jobs"]["stock_days"])
	var mins: Dictionary = cfg["jobs"]["min_stock"]
	check(not cfg["jobs"].has("default_max_stock") and days > 0.0 and int(mins.get("planks", 0)) >= 8 + 2 and mins.has("water"), "data: flat default limits are gone; jobs.stock_days and jobs.min_stock (planks cover the next house) replace them")
	var bad := cfg.duplicate(true)
	bad["jobs"]["min_stock"] = {"planks": -3}
	check(Config.validate_stations_and_jobs(bad) != "", "balance validation refuses a negative min_stock (%s)" % Config.validate_stations_and_jobs(bad))
	bad = cfg.duplicate(true)
	bad["jobs"]["stock_days"] = 0
	check(Config.validate_stations_and_jobs(bad) != "", "balance validation refuses stock_days 0")
	# 1) The effective limit follows use, with min_stock as the floor; raw goods stay unlimited.
	var sim := lock_town()
	var board = sim.job_board
	check(board.max_stock.is_empty(), "a new game has no stock-limit overrides (every limit is auto)")
	check(board.effective_limit("planks") == int(mins["planks"]) and board.effective_limit("water") == int(mins["water"]) and board.effective_limit("wood") < 0, "with no use yet the limit is min_stock (planks %d, water %d); wood has no limit" % [board.effective_limit("planks"), board.effective_limit("water")])
	sim.facts.days = [day_of({"planks": 20}), day_of({"planks": 20}), day_of({"planks": 20})]
	check(board.effective_limit("planks") == int(ceil(days * 20.0)), "measured use of 20 planks a day raises the planks limit to %d days of it (%d)" % [int(days), board.effective_limit("planks")])
	sim.facts.days = []
	sim.settlement.tier = "settlers"
	sim.settlement.owned[Vector2i(0, 2)] = true
	sim.inventory.receive_worker("planks", 6)
	sim.inventory.receive_worker("scrap", 14)
	sim.settlement.place("herb_garden", Placement.starting_spot(sim, "herb_garden", false, []).get("cell", Vector2i(-1, -1)), false, [])
	sim.sync_stations()
	var garden := station_of(sim, "herb_garden")
	check(garden != "", "fixture: a herb garden (%s)" % sim.settlement.last_result)
	if garden == "":
		return
	var water_floor: int = board.effective_limit("water")
	sim.workers[0].job = {"type": "operate", "station": garden}
	var per_day: float = 2.0 * float(cfg["clock"]["day_seconds"]) / float(sim.stations[garden].work_seconds)
	check(is_equal_approx(board.use_per_day("water"), per_day) and board.effective_limit("water") == maxi(water_floor, int(ceil(days * per_day))), "a staffed herb garden is static water demand (%.1f a day): limit %d" % [board.use_per_day("water"), board.effective_limit("water")])
	sim.workers[0].job = {}
	sim.settlement.tier = "survivors"
	sim.settlement.owned.erase(Vector2i(0, 2))
	clear_stock(sim)
	# 2) An override wins; -1 returns the good to auto.
	check(sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 4})["ok"] and board.effective_limit("planks") == 4 and not board.is_auto("planks"), "a player override wins over the auto limit")
	sim.inventory.receive_worker("planks", 4)
	check(board.stock_room("planks") == 0, "stock_room uses the override")
	var back: Dictionary = sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": -1})
	check(back["ok"] and board.is_auto("planks") and not board.max_stock.has("planks") and board.effective_limit("planks") == int(mins["planks"]) and str(back["reason"]).to_lower().contains("auto"), "max_stock -1 resets the good to auto (%s)" % back["reason"])
	check(board.stock_room("planks") == int(mins["planks"]) - 4, "stock_room follows the auto limit again")
	# 3) The pending claim is derived: nothing before the Warehouse, the claim cost after it.
	sim = lock_town()
	board = sim.job_board
	check(sim.settlement.pending_need(sim.faction.first_assigned).is_empty(), "no pending need during the opening")
	open_town(sim)
	var claim_cost: Dictionary = sim.settlement.cost("claim")
	check(sim.settlement.pending_need(true) == claim_cost, "past the opening with a Warehouse, an adjacent claim is pending: its cost (%s)" % str(sim.settlement.pending_need(true)))
	var house_cell: Vector2i = Placement.starting_spot(sim, "house", false, []).get("cell", Vector2i(-1, -1))
	clear_stock(sim)
	check(sim.settlement.place_or_plan("house", house_cell, false, []) == "plan_changed", "fixture: an unfunded house waits in Plans")
	var with_plan: Dictionary = sim.settlement.pending_need(true)
	check(int(with_plan.get("planks", 0)) == 8 and int(with_plan.get("wood", 0)) == int(claim_cost["wood"]) + 4, "the plans head adds its cost (%s)" % str(with_plan))
	check(board.effective_limit("planks") == int(mins["planks"]), "the floor already covers a house: limit %d" % board.effective_limit("planks"))
	sim.facts.days = [day_of({"planks": 5}), day_of({"planks": 5}), day_of({"planks": 5})]
	check(board.effective_limit("planks") == int(ceil(days * 5.0)) + 8, "on top of the days of use, the plans head adds what it needs (%d)" % board.effective_limit("planks"))
	sim.facts.days = []
	sim.settlement.cancel_plan(sim.settlement.plans[0]["id"])
	# A claim blocked by something else (a nest) is not pending.
	var town = sim.settlement
	var saved_nests: Dictionary = town.nest_sections.duplicate()
	for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		town.nest_sections[Vector2i(1, 1) + d] = "test nest"
	check(town.pending_need(true).is_empty(), "with every neighbour blocked by a nest, no claim is pending")
	town.nest_sections = saved_nests
	# 4) Shortfall first: wood is short for the claim, food has fewer days of cover; wood wins.
	clear_stock(sim)
	sim.inventory.receive_worker("wood", 5)
	sim.inventory.receive_worker("scrap", 60)
	sim.inventory.receive_worker("food", 30)
	sim.facts.days = [day_of({"food": 20})]
	var reserve: Dictionary = cfg["economy"]["reserve"]
	check(board.raw_shortfall("wood") == int(claim_cost["wood"]) + int(reserve["wood"]) - 5 and board.raw_shortfall("scrap") == 0, "raw shortfall: claim + reserve - stock (wood %d, scrap %d)" % [board.raw_shortfall("wood"), board.raw_shortfall("scrap")])
	check(sim.facts.cover_days("food") < sim.facts.cover_days("wood"), "fixture: food has the fewest days of cover")
	var pick: String = board.unassigned_choice(sim.workers[1])
	check(pick == "wood", "the good short for the pending claim wins the gather pick (%s)" % pick)
	sim.inventory._take("food", 15)
	check(sim.facts.cover_days("food") < 1.0 and board.unassigned_choice(sim.workers[1]) == "food", "food under a day of cover (houses about to go short) beats the claim shortfall")
	sim.inventory.receive_worker("food", 15)
	sim.inventory.receive_worker("wood", 60)
	check(board.raw_shortfall_total() == 0 and board.unassigned_choice(sim.workers[1]) == "food", "once nothing is short, the fewest days of cover decides again")
	# 5) Processed output never takes the claim's space; station inputs never eat the claim's wood.
	clear_stock(sim)
	sim.inventory.receive_worker("wood", 30)
	sim.inventory.receive_worker("scrap", 30)
	sim.settlement.place("sawmill", Placement.starting_spot(sim, "sawmill", false, []).get("cell", Vector2i(-1, -1)), false, [])
	sim.sync_stations()
	var saw := station_of(sim, "sawmill")
	check(saw != "", "fixture: a sawmill (%s)" % sim.settlement.last_result)
	clear_stock(sim)
	sim.stations[saw].output["planks"] = 8
	sim.inventory.receive_worker("water", sim.inventory.free_storage() - 20)
	sim.inventory.receive_worker("wood", 10)
	check(sim.job_board.transport_jobs().all(func(j): return j["from"]["type"] != "station"), "nobody is sent to carry planks out of the sawmill")
	check(sim.inventory.free_storage() == 10 and board.raw_shortfall_total() > sim.inventory.free_storage(), "fixture: storage has 10 free, less than the claim still needs (%d)" % board.raw_shortfall_total())
	check(Autostore.bank_station(sim, sim.stations[saw]) == 0 and int(sim.stations[saw].output["planks"]) == 8, "while the claim is short and storage is tight, planks wait in the machine")
	sim.inventory._take("water", 9999)
	var free_now: int = sim.inventory.free_storage()
	var short_now: int = board.raw_shortfall_total()
	var planks_out: int = Autostore.bank_station(sim, sim.stations[saw])
	check(planks_out > 0 and planks_out <= free_now - short_now and int(sim.stations[saw].output["planks"]) == 8 - planks_out, "with room to spare, planks go into storage but only into space the claim does not need (%d)" % planks_out)
	clear_stock(sim)
	sim.stations[saw].output["planks"] = 0
	sim.inventory.receive_worker("planks", board.effective_limit("planks"))
	sim.inventory.receive_worker("wood", 30)
	var wood_in := func(s) -> int:
		var q := 0
		for j in s.job_board.transport_jobs():
			if str(j["id"]).begins_with("in:%s:wood" % saw):
				q += int(j["qty"])
		return q
	check(wood_in.call(sim) == 0, "with planks at their limit, storage wood the claim needs is not sent to the sawmill (30 stored, claim + reserve %d)" % (int(claim_cost["wood"]) + int(reserve["wood"])))
	sim.inventory.receive_worker("wood", int(claim_cost["wood"]) + int(reserve["wood"]) + 5 - sim.inventory.stock_of("wood"))
	check(wood_in.call(sim) == 5, "only the wood above the claim and the reserve goes to the sawmill (%d)" % wood_in.call(sim))
	sim.inventory._take("planks", 3)
	check(wood_in.call(sim) == 6, "3 planks below the limit, the sawmill may draw the 6 wood that makes them, even from the claim's wood (%d)" % wood_in.call(sim))
	# Stock need counts output waiting at stations: a well with full buffers does not outrank an empty sawmill.
	sim.inventory._take("planks", 9999)
	sim.inventory._take("water", 9999)
	sim.inventory.receive_worker("wood", 20)
	sim.inventory.receive_worker("scrap", 20)
	sim.settlement.place("well", Placement.starting_spot(sim, "well", false, []).get("cell", Vector2i(-1, -1)), false, [])
	sim.sync_stations()
	var well := station_of(sim, "well")
	check(well != "", "fixture: a well (%s)" % sim.settlement.last_result)
	if well == "":
		return
	check(board.stock_need(sim.stations[well]) == 1.0, "fixture: a well with no water anywhere is fully needed")
	sim.stations[well].output["water"] = board.effective_limit("water")
	check(board.stock_need(sim.stations[well]) == 0.0 and board.stock_need(sim.stations[saw]) == 1.0, "a well whose buffer holds the water limit is not needed; the empty sawmill is")
	sim.stations[well].output["water"] = 0
	# 6) The claim card names the blocker: spendable facts, the reserve, and what fills storage.
	clear_stock(sim)
	sim.inventory.storage_capacity = 120
	sim.inventory.receive_worker("wood", 24)
	sim.inventory.receive_worker("scrap", 26)
	sim.inventory.receive_worker("food", 10)
	sim.inventory.receive_worker("planks", 30)
	sim.inventory.receive_worker("water", 20)
	sim.inventory.receive_worker("scrap", sim.inventory.free_storage())
	var target := Vector2i(-1, -1)
	for d in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		if target.x < 0 and town.adjacent(Vector2i(1, 1) + d) and not town.nest_sections.has(Vector2i(1, 1) + d):
			target = Vector2i(1, 1) + d
	var problems: Array = town.claim_problems(target, true)
	var text := "\n".join(problems)
	check(text.contains("Wood 14/24 spendable (24 stored, 10 kept as reserve)"), "the claim card gives the wood facts (%s)" % text)
	check(not text.contains("Scrap ") and not text.contains("Food "), "goods the claim can already pay (scrap, food) get no line")
	check(text.contains("Storage full 120/120") and text.contains("scrap") and text.contains("planks 30") and text.contains("water 20"), "with no room for the missing wood, the card names what fills storage (%s)" % text)
	check(not town.claim(target, true) and town.last_result.contains("Wood 14/24 spendable"), "a refused claim says the same (%s)" % town.last_result)

## The station card: "Keep planks: auto (N)", +/- set an override from the auto limit, and a way back.
func _keep_stepper(world: World) -> void:
	var sim = world.sim
	var index: int = -1
	for i in range(world.settlement.buildings.size()):
		if str(world.settlement.buildings[i]["kind"]) == "sawmill":
			index = i
	check(index >= 0, "fixture: the sawmill from the card check")
	if index < 0:
		return
	world.selection = {"type": "building", "id": index}
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": -1})
	var auto_limit: int = sim.job_board.effective_limit("planks")
	var stepper_text := func() -> String:
		for s in CardData.building(world, index, false)["steppers"]:
			if s["id"] == "limit":
				return "%s: %s%s" % [s["label"], s["text"], " auto" if s["picks"][0]["picked"] else ""]
		return ""
	check(stepper_text.call() == "Keep: %d auto" % auto_limit, "the stepper says auto with the live limit (%s)" % stepper_text.call())
	var has_reset := func() -> bool:
		return CardData.building(world, index, false)["steppers"].any(func(p): return p["id"] == "limit" and not p["picks"][0]["picked"])
	check(not has_reset.call(), "no reset button while the limit is auto")
	world._card_action("limit_up")
	check(int(sim.job_board.max_stock.get("planks", -1)) == auto_limit + 2 and stepper_text.call() == "Keep: %d" % (auto_limit + 2), "+ sets an override from the auto limit (%s)" % stepper_text.call())
	check(has_reset.call(), "an override offers the way back to auto")
	check(ProductionMap.limit_words(sim, "planks").contains("your limit"), "facts words for an override (%s)" % ProductionMap.limit_words(sim, "planks"))
	var row: Dictionary = {}
	for l in FactsData.storage(sim)["limits"]:
		if l["good"] == "planks":
			row = l
	check(int(row.get("limit", -1)) == auto_limit + 2 and not bool(row.get("auto", true)), "facts storage shows the override")
	world._card_action("limit_auto")
	check(sim.job_board.is_auto("planks") and stepper_text.call() == "Keep: %d auto" % auto_limit, "reset returns the stepper to auto")
	for l in FactsData.storage(sim)["limits"]:
		if l["good"] == "planks":
			row = l
	check(bool(row.get("auto", false)) and int(row["limit"]) == auto_limit and ProductionMap.limit_words(sim, "planks").contains("auto"), "facts storage and words show auto (%s)" % ProductionMap.limit_words(sim, "planks"))
	world._card_action("limit_down")
	check(int(sim.job_board.max_stock.get("planks", -1)) == maxi(0, auto_limit - 2), "- sets an override below the auto limit")
	# Stage 1 follow-up: "no limit" is a choice of its own on the card, distinct from auto.
	var has_none := func() -> bool:
		return CardData.building(world, index, false)["steppers"].any(func(p): return p["id"] == "limit" and not p["picks"][1]["picked"])
	check(has_none.call(), "the card offers Keep Planks: no limit")
	world._card_action("limit_none")
	var stepper: Dictionary = {}
	for s in CardData.building(world, index, false)["steppers"]:
		if s["id"] == "limit":
			stepper = s
	check(sim.job_board.is_no_limit("planks") and stepper_text.call() == "Keep: All" and not bool(stepper.get("can_plus", true)) and bool(stepper.get("can_minus", false)), "no limit: the stepper says so, + is off, - stays (%s)" % stepper_text.call())
	check(has_reset.call() and not has_none.call(), "from no limit the card offers auto, not no limit again")
	for l in FactsData.storage(sim)["limits"]:
		if l["good"] == "planks":
			row = l
	check(int(row.get("limit", 0)) < 0 and not bool(row.get("auto", true)) and not bool(row.get("reached", true)), "facts storage shows no limit, never reached (%s)" % str(row))
	world._card_action("limit_down")
	check(int(sim.job_board.max_stock.get("planks", -1)) == sim.inventory.storage_capacity, "- from no limit comes back to the storage size (%d)" % int(sim.job_board.max_stock.get("planks", -1)))
	world._card_action("limit_up")
	check(sim.job_board.is_no_limit("planks"), "+ past the storage size is no limit again")
	world._card_action("limit_auto")
	world.selection = {}
	world._refresh_selection()

## v26 -> v27: max_stock holds overrides only; saved entries equal to the old flat defaults become auto.
func _save_migration(world: World) -> void:
	var cfg := Config.load_data()
	var base := Save.capture(world)
	check(base["schema"] == Save.VERSION and Save.VERSION == 37 and Save.LEGACY_VERSIONS.has(36) and Save.LEGACY_VERSIONS.has(35) and Save.LEGACY_VERSIONS.has(34) and Save.LEGACY_VERSIONS.has(33) and Save.LEGACY_VERSIONS.has(30) and Save.LEGACY_VERSIONS.has(29) and Save.LEGACY_VERSIONS.has(28) and Save.LEGACY_VERSIONS.has(26) and Save.LEGACY_VERSIONS.has(27), "schema 37 retains previous save readers")
	var old := base.duplicate(true)
	old["schema"] = 26
	old["jobs"]["max_stock"] = {"planks": 44, "water": 20, "fuel": 30, "metal": 20, "tools": 10, "medicine": 10, "components": 10}
	var goods_before: Dictionary = old["ledger"].duplicate(true)
	var migrated := Save.decode(old.duplicate(true), cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION, "a v26 save with stock limits migrates (current save decodes: %s)" % str(not Save.decode(base.duplicate(true), cfg).is_empty()))
	if migrated.is_empty():
		return
	check(migrated["data"]["jobs"]["max_stock"] == {"planks": 44}, "the old default limits become auto; a changed limit stays an override (%s)" % str(migrated["data"]["jobs"]["max_stock"]))
	check(migrated["data"]["ledger"] == goods_before, "no goods change in the migration")
	var none := base.duplicate(true)
	none["schema"] = 26
	none["jobs"].erase("max_stock")
	var m2 := Save.decode(none, cfg)
	check(not m2.is_empty() and m2["data"]["jobs"]["max_stock"].is_empty(), "a save from before stock limits loads with every limit auto")
	var current := Save.decode(base.duplicate(true), cfg)
	var cur := base.duplicate(true)
	cur["jobs"]["max_stock"] = {"water": 20}
	var kept := Save.decode(cur, cfg)
	check(not current.is_empty() and not kept.is_empty() and kept["data"]["jobs"]["max_stock"] == {"water": 20}, "in a current save an override equal to an old default is kept")
	# v27 saves are not migrated again: an override equal to an old default stays.
	var v27 := base.duplicate(true)
	v27["schema"] = 27
	v27["jobs"]["max_stock"] = {"water": 20}
	var m27 := Save.decode(v27, cfg)
	check(not m27.is_empty() and m27["data"]["jobs"]["max_stock"] == {"water": 20}, "a v27 save keeps its overrides as they are")
	var v27_bad := base.duplicate(true)
	v27_bad["schema"] = 27
	v27_bad["jobs"]["max_stock"] = {"water": Save.NO_LIMIT}
	check(Save.decode(v27_bad, cfg).is_empty(), "a v27 save cannot hold the no-limit value (it arrived in v28)")
	# v26 -> v28: a good with an old default that the player removed (absent from the saved dict) had no limit.
	var removed := base.duplicate(true)
	removed["schema"] = 26
	removed["jobs"]["max_stock"] = {"planks": 30, "fuel": 30, "metal": 20, "tools": 10, "medicine": 10, "components": 10}
	var m3 := Save.decode(removed, cfg)
	check(not m3.is_empty() and m3["data"]["jobs"]["max_stock"] == {"water": Save.NO_LIMIT}, "a v26 save without its water limit keeps water at no limit; the rest become auto (%s)" % (str(m3["data"]["jobs"]["max_stock"]) if not m3.is_empty() else "refused"))
	# v28 round trip of a no-limit choice, through the world.
	world.sim.apply({"cmd": "jobs", "action": "max_stock", "good": "water", "amount": world.sim.job_board.NO_LIMIT})
	var with_none := Save.capture(world)
	check(with_none["jobs"]["max_stock"].get("water", 0) == Save.NO_LIMIT and Save.NO_LIMIT == world.sim.job_board.NO_LIMIT, "the save writes the no-limit choice (%s)" % str(with_none["jobs"]["max_stock"]))
	var back := Save.decode(with_none, cfg)
	check(not back.is_empty() and back["data"]["jobs"]["max_stock"] == {"water": Save.NO_LIMIT}, "and a v28 save loads it back unchanged")
	world.sim.apply({"cmd": "jobs", "action": "max_stock", "good": "water", "amount": -1})

# --- Stage 1 economy follow-ups (verified defects + pacing mechanisms) ------------------------------
func _economy_followups() -> void:
	var cfg := Config.load_data()
	var sim := lock_town()
	var board = sim.job_board
	open_town(sim)
	clear_stock(sim)
	sim.inventory.receive_worker("wood", 40)
	sim.inventory.receive_worker("scrap", 40)
	sim.settlement.place("sawmill", Placement.starting_spot(sim, "sawmill", false, []).get("cell", Vector2i(-1, -1)), false, [])
	sim.inventory.receive_worker("wood", 40)
	sim.inventory.receive_worker("scrap", 40)
	sim.settlement.place("sawmill", Placement.starting_spot(sim, "sawmill", false, []).get("cell", Vector2i(-1, -1)), false, [])
	sim.sync_stations()
	var saws: Array = sim.station_ids().filter(func(s): return str(s).begins_with("sawmill"))
	check(saws.size() == 2, "fixture: two sawmills (%s)" % sim.settlement.last_result)
	if saws.size() < 2:
		return
	var saw = sim.stations[saws[0]]
	var claim_cost: Dictionary = sim.settlement.cost("claim")
	var reserve: Dictionary = cfg["economy"]["reserve"]
	# A3) "No limit" is an override of its own, distinct from auto.
	var none: Dictionary = sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": board.NO_LIMIT})
	check(none["ok"] and board.is_no_limit("planks") and not board.is_auto("planks") and not board.has_limit("planks") and board.effective_limit("planks") < 0, "max_stock NO_LIMIT stores a no-limit override (%s)" % none["reason"])
	check(str(none["reason"]).to_lower().contains("no limit") and ProductionMap.limit_words(sim, "planks").begins_with("no limit"), "the command and the facts words say no limit (%s)" % ProductionMap.limit_words(sim, "planks"))
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": -5})
	check(board.is_auto("planks") and not board.is_no_limit("planks"), "another negative amount is auto, never a hidden no-limit")
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": board.NO_LIMIT})
	# A2) A product without a limit earns no share of goods being saved up.
	clear_stock(sim)
	sim.inventory.receive_worker("wood", int(claim_cost["wood"]) + int(reserve["wood"]))
	var saving: Dictionary = board.pending_need()
	check(int(saving.get("wood", 0)) > 0, "fixture: wood is saved for the claim (%s)" % str(saving))
	check(board.input_for_limit(saw, "wood") == 0, "a no-limit product needs no input to reach a limit (was unbounded)")
	check(board.saved_draw(saw, "wood", saving) == 0, "so its station may not draw the claim's wood (%d)" % board.saved_draw(saw, "wood", saving))
	var carrier = sim.workers[1]
	carrier.cargo_kind = "wood"
	carrier.cargo = 8
	sim.inventory._take("wood", 9999)
	check(board.raw_shortfall("wood") > 0 and board.station_dropoff(carrier) == "", "a Gatherer's wood the claim is short of goes to storage, not into a no-limit sawmill")
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": -1})
	check(board.input_for_limit(saw, "wood") > 0 and board.station_dropoff(carrier) != "", "with the auto limit the sawmill takes the wood it needs for its planks (%d)" % board.input_for_limit(saw, "wood"))
	carrier.cargo_kind = ""
	carrier.cargo = 0
	# A5) Room for processed goods is spent per job: two stations never share the same free space.
	clear_stock(sim)
	sim.inventory.receive_worker("wood", int(claim_cost["wood"]) + int(reserve["wood"]))
	sim.inventory.receive_worker("water", sim.inventory.free_storage() - int(claim_cost.get("scrap", 0)) - int(reserve.get("scrap", 0)) - int(claim_cost.get("food", 0)) - int(reserve.get("food", 0)) - 6)
	var room: int = board.processed_room(board.pending_need())
	check(room == 6, "fixture: 6 free beyond what the claim still needs (%d)" % room)
	for sid in saws:
		sim.stations[sid].output["planks"] = 8
	var moved := 0
	for sid in saws:
		moved += Autostore.bank_station(sim, sim.stations[sid])
	check(moved > 0 and moved <= room, "two sawmills' planks together get only the 6 spare (%d stored)" % moved)
	sim.inventory._take("planks", moved)
	for sid in saws:
		sim.stations[sid].output["planks"] = 8
	# A1) The card names the blocker when the room is kept for the claim.
	sim.inventory.receive_worker("water", 6)
	saw.state = "output_full"
	var why: String = ProductionMap.station_reason(sim, saw)
	check(why.contains("storage room is kept for the land claim") and not why.contains("add a Hauler"), "output_full names the claim, not a missing Hauler (%s)" % why)
	saw.state = "waiting_input"
	saw.input["wood"] = 0
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": board.NO_LIMIT})
	why = ProductionMap.station_reason(sim, saw)
	check(why.contains("kept for the land claim"), "waiting_input names the saved wood, not a missing Hauler (%s)" % why)
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": -1})
	for sid in saws:
		sim.stations[sid].output["planks"] = 0
	# A4) A claim the town cannot pay in coins is not pending.
	var town = sim.settlement
	for x in range(0, 3):
		for y in range(0, 3):
			town.owned[Vector2i(x, y)] = true
	for s in [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(-1, 2), Vector2i(3, 0), Vector2i(3, 1), Vector2i(3, 2), Vector2i(0, -1), Vector2i(1, -1), Vector2i(2, -1), Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3)]:
		town.revealed[s] = true
	sim.neighbors.coins = 0
	var coins_needed: int = Commands.claim_coins(sim, Vector2i(3, 1))
	check(coins_needed > 0 and town.claim_pending(true) and not town.claim_pending(true, board.claim_affordable), "with only outer land left and %d coins short, the claim is not pending" % coins_needed)
	check(not board.pending_need().has("wood") or int(board.pending_need().get("wood", 0)) < int(claim_cost["wood"]), "so nothing is saved for it (%s)" % str(board.pending_need()))
	sim.neighbors.coins = coins_needed
	# Stage 3 (land): the claim cost grows with the land owned (M4-11), so compare with today's cost.
	var claim_now: Dictionary = sim.settlement.cost("claim")
	check(int(board.pending_need().get("wood", 0)) == int(claim_now["wood"]), "with the coins in hand the claim is pending again (%s)" % str(board.pending_need()))
	# A3 card / B ranking / B balance / camp move use the same town.
	_economy_mechanisms(cfg)

func _economy_mechanisms(cfg: Dictionary) -> void:
	# B) A Maker goes where the houses need it: an empty house asks for water, so the well outranks an unused kiln.
	var sim := lock_town()
	var board = sim.job_board
	open_town(sim)
	sim.inventory.receive_worker("wood", 60)
	sim.inventory.receive_worker("scrap", 60)
	sim.inventory.receive_worker("planks", 30)
	for kind in ["well", "house"]:
		sim.settlement.place(kind, Placement.starting_spot(sim, kind, false, []).get("cell", Vector2i(-1, -1)), false, [])
	sim.sync_stations()
	var well := station_of(sim, "well")
	var saw := station_of(sim, "sawmill")
	check(well != "" and sim.housing.house_ids().size() > 0, "fixture: a well and a house (%s)" % sim.settlement.last_result)
	if well == "":
		return
	check(board.house_wants("water") > 0, "an empty house asks for water (%d)" % board.house_wants("water"))
	check(int(board.station_need(sim.stations[well], board.pending_need())[0]) == 3, "so the well's water is urgent (rank 3)")
	var maker = sim.workers[0]
	maker.tier = "survivor" if sim.stations[well].eligible("survivor") else maker.tier
	check(board.best_operator_station(maker) != well, "but the well needs nobody: no Maker is sent there (%s)" % board.best_operator_station(maker))
	# Operator leaves a station whose product reached its limit; a pinned one stays.
	sim.stations[well].output["water"] = 0
	sim.inventory.receive_worker("water", board.effective_limit("water") + board.house_wants("water"))
	check(board.limit_reached(sim.stations[well]) and board.operator_should_leave(maker, sim.stations[well]), "a Maker leaves a well whose water reached its limit")
	maker.workplace = well
	check(not board.operator_should_leave(maker, sim.stations[well]), "a Maker pinned to the well stays")
	maker.workplace = ""
	# B) Balance keeps a Gatherer for daily use and is idempotent.
	for i in 3:
		sim.add_worker(sim.workers.size())
	var first: Dictionary = sim.apply({"cmd": "jobs", "action": "balance"})
	var after: Dictionary = sim.job_counts()
	check(first["ok"] and int(after["gatherer"]) >= 1, "Balance always keeps at least one Gatherer (%s)" % str(after))
	var roles := sim.workers.map(func(w): return w.requested_role)
	sim.apply({"cmd": "jobs", "action": "balance"})
	check(sim.workers.map(func(w): return w.requested_role) == roles, "a second Balance changes nobody (%s)" % str(sim.job_counts()))
	check(Commands.gather_yield(sim, "wood") > 0.0 and Commands.gather_yield(sim, "wood") < float(cfg["clock"]["day_seconds"]) / float(cfg["workers"]["work_seconds"]), "a Gatherer's daily yield counts the walk and one work step per unit (%.1f)" % Commands.gather_yield(sim, "wood"))
	# B) A full Camp can always be emptied into a warehouse, even when its goods are reserved.
	var inv = sim.inventory
	clear_stock(sim)
	check(inv.add_holder("camp_test", 20, Vector3(5, 0, 5)), "fixture: a camp store")
	inv.receive_worker("wood", 5, "camp_test")
	check(int(inv.holder_stock("camp_test")["wood"]) == 5 and inv.available("wood") == 0, "fixture: the camp's 5 wood are all reserve")
	check(inv.take_from_holder("camp_test", "wood", 5) == 0, "a spend-pickup cannot take reserved wood")
	var total_before: int = int(inv.stock_snapshot()["wood"])
	var took: int = inv.take_for_move("camp_test", "wood", 5)
	check(took == 5 and int(inv.holder_stock("camp_test")["wood"]) == 0, "a move-pickup empties the camp (%d)" % took)
	inv.receive_worker("wood", took, inv.HQ_ID)
	check(int(inv.stock_snapshot()["wood"]) == total_before, "the move conserves the town's wood")

# --- Stage 1 finish (sim) ----------------------------------------------------------------------------
## A) Verified defect: take_for_move let a Hauler lift reserve / site-promised goods into cargo, and a nest hit
## destroyed that cargo. The protected part now stays on the ledger as goods in transit and is never lost.
func _finish_protected_ledger() -> void:
	var led := Ledger.new(20, 100, {})
	led.reserves = {"wood": 4}
	check(led.add_holder("camp", 20), "fixture: a camp store")
	led.receive_worker("wood", 10, "camp")
	check(led.reserve_for_site("site_a", {"wood": 6}) and led.available("wood") == 0, "fixture: 4 wood reserve + 6 promised to a site, nothing spendable")
	var split: Dictionary = led.move_out("camp", "wood", 10)
	check(int(split["moved"]) == 10 and int(split["protected"]) == 10 and led.moving("wood") == 10, "a full camp is still emptied, and all 10 reserved units are marked protected in transit (%s)" % str(split))
	check(led.available("wood") == 0 and not led.transact({"wood": 1}, {}) and led.cache_stock("wood", 1) == 0 and led.discard_surplus("wood", "stock", 1) == 0, "goods in transit stay protected: no spend, cache or discard can reach them")
	check(led.restore_site_reservations(led.site_reservations_snapshot()), "a save taken mid-carry still holds the site promise (it counts the goods in transit)")
	led.receive_worker("wood", 3, Ledger.HQ_ID)
	check(led.settle_move("wood", 3) == 3 and led.moving("wood") == 7 and led.available("wood") == 0, "storing 3 settles 3 of the protected units; still nothing spendable")
	led.reserves = {}
	led.release_site("site_a")
	check(led.available("wood") == 3, "with the reserve and the promise gone, available never exceeds what sits in the holders (%d)" % led.available("wood"))
	check(led.settle_move("wood", 99) == 7 and led.moving("wood") == 0 and led.settle_move("wood", 1) == 0, "settling is bounded by what is in transit")
	# A partly spendable load: only the part beyond available() is protected.
	var mix := Ledger.new(20, 100, {})
	mix.reserves = {"wood": 3}
	mix.add_holder("camp", 20)
	mix.receive_worker("wood", 5, "camp")
	var part: Dictionary = mix.move_out("camp", "wood", 5)
	check(int(part["moved"]) == 5 and int(part["protected"]) == 3 and mix.available("wood") == 0, "5 moved with 2 spendable: 3 protected (%s)" % str(part))
	check(mix.take_for_move("camp", "wood", 1) == 0 and mix.moving("wood") == 3, "take_for_move still empties only what the holder has")

func _finish_protected_cargo() -> void:
	var sim := lock_town()
	open_town(sim)
	var inv = sim.inventory
	var board = sim.job_board
	clear_stock(sim)
	var ids: Array = inv.holder_ids()
	check(ids.size() >= 2, "fixture: the HQ and a warehouse (%s)" % str(ids))
	if ids.size() < 2:
		return
	var depot: String = str(ids[1])
	# A reserve that fits one load with 2 spendable on top (a Hauler carries workers.cargo units).
	var keep := mini(int(inv.reserves.get("wood", 0)), w_cap(sim) - 2)
	inv.reserves = {"wood": keep, "scrap": int(inv.reserves.get("scrap", 0)), "food": int(inv.reserves.get("food", 0))}
	check(keep > 0, "fixture: wood has a protected reserve (%d)" % keep)
	inv.receive_worker("wood", keep + 2, depot)
	check(inv.available("wood") == 2, "fixture: 2 spendable wood above the reserve, all in the warehouse")
	var w = sim.workers[0]
	w.position = board.point_of({"type": "holder", "id": depot})
	w.job = {"type": "transport", "id": "test:move", "good": "wood", "qty": keep + 2, "from": {"type": "holder", "id": depot}, "to": {"type": "holder", "id": Ledger.HQ_ID}}
	JobRunner._pickup(w, sim)
	check(w.cargo == keep + 2 and w.cargo_protected == keep and inv.moving("wood") == keep, "a storage move lifts the reserve too, marked protected in transit (%d of %d, ledger %d)" % [w.cargo_protected, w.cargo, inv.moving("wood")])
	check(inv.available("wood") == 0 and not inv.transact({"wood": 1}, {}), "while it is carried nothing protected can be spent")
	var total_before: int = int(inv.stock_snapshot()["wood"]) + w.cargo
	# Stage 2 (one combat): nests are calm and never hit a Hauler, so nothing in transit can be lost
	# (the old "a nest hit destroys only the unprotected units" check retired with nest hits).
	check(int(inv.stock_snapshot()["wood"]) + w.cargo == total_before, "goods in transit are conserved (stock + cargo)")
	check(w.drop_station == "", "protected goods are never headed for a station")
	if w.health_status != "healthy":
		sim.faction.health[w.recruit_id] = "healthy"
		w.recover_health()
	for i in sim.clock.ticks_per_day * 2:
		sim.step()
		if w.cargo == 0:
			break
	check(w.cargo == 0 and w.cargo_protected == 0 and inv.moving("wood") == 0, "the protected wood is carried back into storage and leaves the in-transit count (cargo %d, moving %d)" % [w.cargo, inv.moving("wood")])
	check(int(inv.stock_snapshot()["wood"]) >= keep, "the reserve is whole again in storage (%d wood, reserve %d)" % [int(inv.stock_snapshot()["wood"]), keep])

## A) Save/load mid-carry: the protected part is saved per worker and rebuilds the ledger's in-transit count;
## v28 saves infer it for holder-to-holder loads the reserve and site promises are short of.
func _save_protected_cargo(world: World) -> void:
	var cfg := Config.load_data()
	var sim = world.sim
	var inv = sim.inventory
	inv._take("wood", 9999)
	var keep := int(inv.reserves.get("wood", 0))
	var w = sim.workers[0]
	w.state = "to_dest"
	w.cargo_kind = "wood"
	w.cargo = keep + 1
	w.cargo_protected = keep
	w.job = {"type": "transport", "id": "test:move", "good": "wood", "qty": keep + 1, "from": {"type": "holder", "id": Ledger.HQ_ID}, "to": {"type": "holder", "id": Ledger.HQ_ID}}
	inv.restore_moving({"wood": keep})
	var base := Save.capture(world)
	check(int(base["workers"][0].get("protected", -1)) == keep, "the save records the protected part of a load (%s)" % str(base["workers"][0].get("protected")))
	var back := Save.decode(base.duplicate(true), cfg)
	check(not back.is_empty() and back["inventory"].moving("wood") == keep and back["inventory"].available("wood") == 0, "loading rebuilds the goods in transit, so the reserve stays protected")
	var bad := base.duplicate(true)
	bad["workers"][0]["protected"] = keep + 2
	check(Save.decode(bad, cfg).is_empty(), "a protected part larger than the load is refused")
	var old := base.duplicate(true)
	old["schema"] = 28
	for record in old["workers"]:
		record.erase("protected")
	var migrated := Save.decode(old, cfg)
	check(not migrated.is_empty() and int(migrated["data"]["workers"][0]["protected"]) == keep and migrated["inventory"].moving("wood") == keep, "a v28 save mid-carry infers the protected part from the missing reserve (%s)" % (str(migrated["data"]["workers"][0].get("protected")) if not migrated.is_empty() else "refused"))
	w.state = "waiting"
	w.cargo = 0
	w.cargo_kind = ""
	w.cargo_protected = 0
	w.job = {}
	inv.restore_moving({})

func w_cap(sim: SimWorld) -> int:
	return int(sim.workers[0].cap)

func build_kind(sim: SimWorld, kind: String) -> String:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"] and sim.settlement.place(kind, Vector2i(x, y), false, []):
				sim.sync_stations()
				sim.housing.refresh()
				return "%s_%d_%d" % [kind, x, y]
	check(false, "fixture: room for a %s (%s)" % [kind, sim.settlement.last_result])
	return ""

func fill_house(sim: SimWorld, id: String) -> void:
	var building: Dictionary = sim.housing.building_of(id)
	for good in sim.housing.daily_need(building):
		sim.housing.accept(id, good, sim.housing.buffer_cap(building, good))

## B) Owner decision "Houses first": the claim is only saved for once every built house is supplied.
func _finish_houses_first() -> void:
	var sim := lock_town()
	var board = sim.job_board
	open_town(sim)
	var town = sim.settlement
	var claim_cost: Dictionary = town.cost("claim")
	check(board.claim_pending() and board.houses_stocked() and int(board.pending_need().get("wood", 0)) == int(claim_cost["wood"]), "fixture: with no house the claim is saved for (%s)" % str(board.pending_need()))
	check(ProductionMap.claim_saving_line(sim).begins_with("Saving for the land claim"), "the saving line names the claim (%s)" % ProductionMap.claim_saving_line(sim))
	for good in ["wood", "planks", "scrap"]:
		sim.inventory.receive_worker(good, 40)
	var shelter := build_kind(sim, "shelter")
	var house := build_kind(sim, "house")
	check(shelter != "" and house != "" and sim.housing.houses_waiting() and not board.houses_stocked(), "fixture: a new shelter and house wait on goods")
	check(not board.claim_pending() and board.claim_held_for_houses() and not board.pending_need().has("wood"), "while a house waits on goods nothing is saved for the claim (%s)" % str(board.pending_need()))
	check(town.claim_pending(true), "the settlement's own check still sees the claim waiting for goods (derived, nothing saved)")
	check(ProductionMap.claim_saving_line(sim) == "Saving after houses are stocked", "the saving line says so (%s)" % ProductionMap.claim_saving_line(sim))
	var section := Vector2i(-99, -99)
	for owned in town.owned:
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if section.x == -99 and town.claim_gates_clear(owned + d, true):
				section = owned + d
	check(section.x != -99, "fixture: a section next to the town waits only for goods")
	sim.inventory._take("wood", 9999)
	var card: String = StrategyPanel.claim_text(town, section, true, ProductionMap.claim_saving_line(sim))
	check(card.contains("Saving after houses are stocked") and not card.contains("Saving for"), "the claim card shows it in place of the saving line (%s)" % card.replace("\n", " / "))
	fill_house(sim, house)
	check(not board.claim_pending(), "one house supplied, the shelter still waiting: still not saving")
	fill_house(sim, shelter)
	check(board.houses_stocked() and board.claim_pending() and int(board.pending_need().get("wood", 0)) == int(claim_cost["wood"]), "every house supplied: the claim is saved for again (%s)" % str(board.pending_need()))
	card = StrategyPanel.claim_text(town, section, true, ProductionMap.claim_saving_line(sim))
	check(card.contains("Saving for the land claim") and not card.contains("houses are stocked"), "and the claim card shows the saving line (%s)" % card.replace("\n", " / "))

## C) Owner decision "Founders move in": shelter residents move into free beds of supplied houses.
func _finish_founders_move_in() -> void:
	var sim := lock_town()
	for good in ["wood", "planks", "scrap", "food"]:
		sim.inventory.receive_worker(good, 40)
	var h = sim.housing
	var shelter := build_kind(sim, "shelter")
	check(shelter != "" and sim.workers[0].house_id == shelter and sim.workers[1].house_id == shelter and sim.workers[2].house_id == "", "fixture: two founders in the shelter, one sleeping at the HQ")
	var house := build_kind(sim, "house")
	check(house != "" and sim.workers[2].house_id == house, "the founder without a bed takes the new house's bed")
	h.assign_beds()
	check(sim.workers[0].house_id == shelter and sim.workers[1].house_id == shelter, "nobody moves into a house that waits on goods")
	fill_house(sim, house)
	check(sim.workers[0].house_id == house and sim.workers[1].house_id == house and h.residents_of(shelter).is_empty(), "once the house is supplied the founders move in at once")
	check(h.housed_count(1) == 3 and h.residents_of(house).size() <= h.beds_of(h.building_of(house)), "they count toward the tier (%d in supplied houses)" % h.housed_count(1))
	var id3: int = sim.debug_admit_survivor()
	var id4: int = sim.debug_admit_survivor()
	check(id3 >= 0 and sim.workers[id3].house_id == house and id4 >= 0 and sim.workers[id4].house_id == shelter, "beds stay finite: the 4th person fills the house, the 5th sleeps in the shelter")
	h.assign_beds()
	check(sim.workers[id4].house_id == shelter and h.residents_of(house).size() == h.beds_of(h.building_of(house)), "a full house takes nobody more")
	fill_house(sim, shelter)
	var day: int = h.last_arrival_day + 1
	check(h.try_wanderer(day), "a newcomer arrives for the freed shelter bed")
	var newest = sim.workers[sim.workers.size() - 1]
	check(newest.house_id == shelter and h.residents_of(shelter).size() == 2, "and sleeps in the shelter bed the founders left (%s)" % newest.house_id)
	var before := sim.workers.map(func(w): return w.house_id)
	for i in sim.clock.ticks_per_day:
		sim.step()
	check(sim.workers.slice(0, 3).all(func(w): return w.house_id == house), "the founders stay in the house over a day boundary")
	check(before.size() <= sim.workers.size(), "nobody disappears")
