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
	# Elsewhere in the thumb zone the joystick still takes the touch.
	var free_point := Vector2(84.0, vh - 160.0)
	check(not world.mobile.joystick.over_ui(free_point) and world.mobile.joystick.begin_drag(8, free_point), "an empty spot in the thumb zone still moves the hero")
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
	check(world.guide.map != null and world.guide.map.is_inside_tree(), "the guide keeps its map as a picture")
	world.close_guide()
	world.paused_game = false
	# A safe, idle spot in the field, away from HQ, the nest and the sites.
	world.place_hero(Vector3(-5.0, 0.8, 7.0))
	world.player.manual_intent = Vector2.ZERO
	world._update_hud()
	check(not world.in_safe_zone() and not world.encounter_active and not world.risk.is_active(), "fixture: the hero idles in the safe field")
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
	check(world.begin_encounter() and world.start_guided_return(), "fixture: a retreat walk is running")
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
	world.sim.combat_active = true  # set after the HUD pass, which copies the encounter flag into the sim
	var refused: Dictionary = world.sim.apply({"cmd": "hero", "action": "deposit"})
	check(not world._deposit_offered() and not refused["ok"] and world.inventory.cargo_total() == 2, "in combat neither the button nor the command deposits")
	world.sim.combat_active = false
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
	check(skin is StyleBoxFlat and (skin as StyleBoxFlat).bg_color == Color("#d6b04a"), "Balance for me has the primary (accent) style")
	check(people.more_box.is_ancestor_of(people.auto_jobs_button) and not people.auto_jobs_button.is_visible_in_tree(), "the Automatic jobs switch lives inside More (hidden until More opens)")
	people.more_toggle.pressed.emit()
	await process_frame
	check(people.auto_jobs_button.is_visible_in_tree() and people.auto_jobs_button.text.contains("OFF"), "opening More shows the switch, reading OFF (%s)" % people.auto_jobs_button.text)
	people.auto_jobs_button.pressed.emit()
	world._update_hud()
	check(world.sim.autostaff.enabled and people.auto_jobs_button.text.contains("ON"), "the switch inside More still turns automatic jobs on (%s)" % people.auto_jobs_button.text)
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
	check(not world.sim.autostaff.enabled and people.auto_jobs_button.text.contains("OFF"), "the switch turns automatic jobs off again")
	people.balance_button.pressed.emit()
	world._update_hud()
	check(not world.sim.autostaff.enabled, "Balance for me while manual leaves automatic jobs off")
	people.more_toggle.pressed.emit()
	world.set_management(false)
	world._update_hud()
