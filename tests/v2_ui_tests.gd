extends SceneTree
## V2 sheets in the real scene (hosted in the management sheet; Stage 2 hides them until their release):
## their buttons go through the sim commands, and the People sheet's Automatic jobs switch works.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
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

func spot(world: World, kind: String) -> Vector2i:
	for section in [Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)]:
		for x in range(8):
			for y in range(8):
				var cell: Vector2i = section * 8 + Vector2i(x, y)
				if world.settlement.preview(kind, cell, false, [])["ok"]:
					return cell
	return Vector2i(-1, -1)

func build(world: World, kind: String) -> bool:
	for good in world.settlement.cost(kind):
		world.sim.inventory.receive_worker(good, int(world.settlement.cost(kind)[good]))
	var cell := spot(world, kind)
	if cell.x < 0 or not world.settlement.place(kind, cell, false, []):
		printerr("could not build ", kind, ": ", world.settlement.last_result)
		return false
	world.sim.sync_stations()
	return true

func show_tab(world: World, tab: String) -> void:
	world.set_management(true)
	world.hud.management_tab = tab
	world._update_hud()

func _run() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	var hud = world.hud
	var sim = world.sim
	# Stage 2 (owner Q2): the V2 army and expeditions wait for R2, the frontier for R3, and the Market
	# sheet is gone (its fields live on the Trade sheet). Their code stays; the checks below drive it directly.
	check(not hud.more_buttons.has("market"), "the menu has no Market entry")
	for key in ["army", "explore"]:
		check(hud.more_buttons.has(key) and not hud.more_buttons[key].visible, "the R1 menu does not offer %s" % key)
	world._open_management_tab("army")
	check(not world.management_open, "Army cannot be opened in R1 (it waits for R2)")
	sim.inventory.storage_capacity = 600
	sim.settlement.tier = "settlers"
	for s in [Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)]:
		sim.settlement.owned[s] = true
	sim.settlement.rebuild_navigation()

	# --- Market
	show_tab(world, "market")
	await process_frame
	var market = world.market_panel
	check(market.panel.visible and not world.army_panel.panel.visible and market.summary.text.contains("Trading post"), "the Market sheet opens and asks for a Trading post first")
	market.edit("wood")
	market.form_mode = "sell"
	market.form_keep = 25
	market.save_button.pressed.emit()
	check(sim.trade_post.rule_of("wood")["mode"] == "sell" and int(sim.trade_post.rule_of("wood")["keep"]) == 25, "Save puts the line on the trading list")
	check(market.message.text.contains("Sell wood above 25"), "the sheet says what the line does (%s)" % market.message.text)
	world._update_hud()
	check(market.rules_box.get_child_count() == 1, "the list shows the saved line")
	var floor_before: int = sim.trade_post.coin_floor
	(market.floor_label.get_parent().get_child(2) as Button).pressed.emit()
	check(sim.trade_post.coin_floor == floor_before + 10, "the floor stepper moves the coin floor")
	check(build(world, "trading_post"), "fixture: a trading post")
	sim.neighbors.coins = 500
	sim.inventory.receive_worker("planks", 20)
	world._update_hud()
	check(market.summary.text.contains("routes 0/"), "with a post the summary counts Trader routes (%s)" % market.summary.text)
	check(market.carts_box.get_child_count() == 1 and (market.carts_box.get_child(0) as Label).text.contains("safe"), "with no route beyond the valley the sheet says valley routes are safe")

	# --- Army
	show_tab(world, "army")
	await process_frame
	var army = world.army_panel
	check(army.panel.visible and not market.panel.visible and army.summary.text.contains("Barracks"), "the Army sheet opens and asks for a Barracks first")
	check(army.train_button.disabled and army.train_button.text.contains("Barracks"), "Train says why it cannot train yet")
	check(build(world, "barracks"), "fixture: a barracks")
	sim.inventory.receive_worker("metal", 10)
	sim.inventory.receive_worker("planks", 10)
	world._update_hud()
	check(army.about_label.text.contains("Blade") and army.cost_label.text.contains("coins"), "the form shows what the fighter does and costs")
	army.train_button.pressed.emit()
	world._update_hud()
	check(sim.army.fighters.size() == 1 and army.roster_box.get_child_count() == 1 and army.message.text.contains("training"), "Train starts a fighter and lists them (%s)" % army.message.text)
	army.type_button.pressed.emit()
	world._update_hud()
	check(army.type_button.text.contains("Shotgunner") and army.about_label.text.contains("hits up to 3"), "the type button cycles to the Shotgunner")

	# --- Explore
	show_tab(world, "explore")
	await process_frame
	var explore = world.explore_panel
	check(explore.panel.visible and explore.map.cells.size() >= 100, "the Explore sheet draws the valley and the land around it (%d squares)" % explore.map.cells.size())
	explore.map.picked.emit(Vector2i(1, -2))
	world._update_hud()
	check(explore.card.text.contains("Unknown land") and explore.card.text.contains("scout"), "picking frontier land next to the valley offers a scouting trip")
	check(explore.send_button.disabled and explore.preview_label.text != "", "Send waits for a ready fighter and says why")
	for i in range(700):
		sim.step()
	world._update_hud()
	check(sim.army.ready_ids().size() == 1 and not explore.send_button.disabled, "a trained fighter can be sent")
	explore.send_button.pressed.emit()
	world._update_hud()
	check(sim.expeditions.parties.size() == 1 and explore.parties_label.text.contains("Party 1"), "Send starts an expedition that shows under Out now")
	for i in range(int(sim.expeditions.seconds_to(Vector2i(1, -2)) * 20.0) + 20):
		sim.step()
	world._update_hud()
	check(sim.frontier.known(Vector2i(1, -2)) and explore.reports_label.text.contains("Expedition 1"), "the party comes home and reports (%s)" % explore.reports_label.text)

	# --- People: automatic jobs
	show_tab(world, "faction")
	await process_frame
	var people = world.faction_panel
	var was: bool = sim.autostaff.enabled
	people.auto_jobs_button.pressed.emit()
	world._update_hud()
	check(sim.autostaff.enabled != was and people.auto_jobs_button.text.contains("ON" if not was else "OFF"), "the Automatic jobs switch flips (%s)" % people.auto_jobs_button.text)
	check(people.more_box.is_ancestor_of(people.auto_jobs_button), "the Automatic jobs switch sits under More (Advanced)")
	check(people.balance_button.is_visible_in_tree() and not people.balance_button.disabled, "Balance for me stays visible whether jobs are automatic or not (auto %s)" % sim.autostaff.enabled)
	people.auto_jobs_button.pressed.emit()
	world._update_hud()
	check(sim.autostaff.enabled == was and people.balance_button.is_visible_in_tree(), "the switch flips back and Balance for me is still shown")
	world.set_management(false)
	world._update_hud()
	check(not market.panel.visible and not army.panel.visible and not explore.panel.visible, "closing management hides the V2 sheets")
	print("V2 sheets: %d/%d" % [n - fail, n])
	world.queue_free()
	await process_frame
	quit(1 if fail > 0 else 0)
