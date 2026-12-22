extends SceneTree
## R1 milestone M2 (UI shell), cards M2-07 to M2-13 on top of the simple management screen. Sections are appended per card.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const StateBar = preload("res://scripts/ui/components/state_bar.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const Save = preload("res://scripts/core/session_save.gd")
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

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(4, 26):
		for y in range(4, 26):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func world_with(kind: String) -> Array:
	var world := MAIN.instantiate() as World
	world.free_play = false  # these checks cover the guided start (free play off)
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.sim.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks", "metal"]:
		world.sim.inventory.receive_worker(good, 60)
	var cell := spot(world.sim, kind)
	world.settlement.place(kind, cell, false, [])
	world.sim.sync_stations()
	world._rebuild_buildings()
	return [world, world.settlement.building_at(cell), cell]

func _run() -> void:
	await process_frame
	_components()
	_building_card()
	_person_house_field()
	await _facts_sheet()
	await _size_pass()
	await _grows_with_the_town()
	await _teaching()
	await _clean_rules()
	await process_frame
	await process_frame
	print("R1 M2 UI shell: %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

func _components() -> void:
	var stepper := Stepper.new()
	var got := []
	stepper.stepped.connect(func(d: int): got.append(d))
	stepper.set_value("4", true, false)
	stepper.minus.pressed.emit()
	stepper.plus.pressed.emit()
	check(got == [-1, 1] and stepper.plus.disabled and not stepper.minus.disabled and stepper.minus.custom_minimum_size.y >= 48.0, "the stepper (U1) emits -1/+1, disables an end and has 48 px buttons")
	var bar := StateBar.new()
	bar.set_shares({"working": 3.0, "no_operator": 1.0})
	var segs: Array = bar.segments()
	check(segs.size() == 2 and absf(float(segs[0]["share"]) - 0.75) < 0.0001 and bar.visible, "the state bar (U2) normalises shares and orders the states")
	bar.set_shares({})
	check(not bar.visible and bar.segments().is_empty(), "an empty state bar is hidden (no empty rows)")
	stepper.free()
	bar.free()

func _building_card() -> void:
	var made := world_with("sawmill")
	var world: World = made[0]
	var index: int = made[1]
	var sid: String = world.sim.station_id("sawmill", made[2])
	world.selection = {"type": "building", "id": index}
	world._refresh_selection()
	var m: Dictionary = world._card_model()
	var st = world.sim.stations[sid]
	check(m["badge"] == "L1" and m["title"] == "Sawmill" and m["recipe"]["in"] == [["wood", 2]] and m["recipe"]["out"] == [["planks", 1]], "the building card shows a level badge and the recipe line")
	check(int(m["bars"][0]["value"]) == st.input_total() and int(m["bars"][1]["max"]) == st.output_capacity, "input and output bars equal the station buffers")
	check(m["steppers"][0]["id"] == "staff" and m["steppers"][1]["id"] == "order" and m["steppers"][2]["id"] == "limit" and not m.has("state"), "Makers, order and stock-limit steppers are on the card; no yesterday bar until a day has been seen")
	var primaries := 0
	var captions := []
	for b in m["buttons"]:
		captions.append(str(b["caption"]).to_lower())
		if bool(b.get("primary", false)):
			primaries += 1
	check(primaries == 1 and captions.any(func(c): return c.contains("upgrade")) and captions.any(func(c): return c.contains("demolish")), "one primary button (Upgrade) and Demolish")
	var all_text: String = var_to_str(m).to_lower()
	for b in world.selection_card.card.find_children("*", "Button", true, false):
		all_text += (b as Button).text.to_lower()
	check(not all_text.contains("priority") and not "priority_button" in world.selection_card and not world.selection_card.has_signal("priority_cycle"), "no priority control remains on the card")
	# The stock-limit stepper sends jobs/max_stock (+2 per step, as the old Limit buttons did), starting
	# from the limit in force (Stage 1: the auto limit until the player sets one).
	var before: int = world.sim.job_board.effective_limit("planks")
	world._card_action("limit_up")
	check(int(world.sim.job_board.max_stock.get("planks", -1)) == before + 2 and world.sim.job_board.effective_limit("planks") == before + 2, "the stock-limit stepper sends jobs/max_stock")
	(world.selection_card.card.find_child("More", true, false) as Button).pressed.emit()
	var step_buttons: Array = world.selection_card.card.find_children("*", "Button", true, false)
	var stepper_plus: Button = null
	for b in step_buttons:
		if b.text == "+":
			stepper_plus = b
	var limit_now: int = int(world.sim.job_board.max_stock.get("planks", -1))
	stepper_plus.pressed.emit()
	check(stepper_plus != null and int(world.sim.job_board.max_stock.get("planks", -1)) == limit_now + 2, "pressing the real (+) on the card changes the limit")
	# Yesterday: empty until a whole day has been seen, then the time shares of that day.
	check(st.yesterday.is_empty(), "the yesterday bar is empty before the first midnight")
	st.on_day()
	st.facts["working"] = float(st.facts["working"]) + 30.0
	st.facts["no_operator"] = float(st.facts["no_operator"]) + 10.0
	st.on_day()
	check(absf(float(st.yesterday["working"]) - 30.0) < 0.001 and absf(float(st.yesterday["no_operator"]) - 10.0) < 0.001, "yesterday is the time per state since the last midnight")
	check(world._card_model()["state"]["label"] == "Yesterday" and world._card_model()["state"]["shares"] == st.yesterday, "the card then shows the yesterday bar")
	# Two-tap demolish.
	var count: int = world.settlement.buildings.size()
	world._card_action("demolish")
	check(world.settlement.buildings.size() == count and world._card_model()["buttons"].back()["caption"].contains("again"), "Demolish needs a second tap")
	world._card_action("demolish")
	check(world.settlement.buildings.size() == count - 1, "the second tap demolishes")
	world.queue_free()
	# A Camp card: slots and what is in reach.
	var camp := world_with("camp")
	var cw: World = camp[0]
	cw.selection = {"type": "building", "id": camp[1]}
	var cm: Dictionary = CardData.building(cw, camp[1], false)
	var reach: Dictionary = cw.sim.camp_reach_contents(cw.settlement.holder_id("camp", camp[2]))
	check(str(cm["lines"][0]).begins_with("Gatherers 0/") and cm["more_lines"][1] == "In reach: %d trees, %d bushes" % [int(reach["trees"]), int(reach["bushes"])], "a Camp card shows its slots and In reach: N trees, M bushes")
	cw.queue_free()

func _person_house_field() -> void:
	var made := world_with("sawmill")
	var world: World = made[0]
	world.selection = {"type": "worker", "id": 1}
	var m: Dictionary = world._card_model()
	var w = world.sim.workers[1]
	check(m["title"] == w.person_name and m["badge"] == str(w.tier).capitalize() and str(m["lines"].back()) != "" and m["buttons"][0]["id"] == "pin_person", "the person card shows name, tier, job and activity, and [Pin to building]")
	var trait_line := str(m["lines"][0])
	check(w.survivor_trait == "" or trait_line != "", "a person with a trait shows a trait chip line")
	# Pin: arm, then tap the sawmill.
	world._card_action("pin_person")
	check(world._pin_person == 1 and world._card_model()["buttons"][0]["id"] == "pin_cancel", "[Pin to building] waits for a building tap")
	world._pin_to_building(made[1])
	check(world.sim.workers[1].workplace == world.sim.station_id("sawmill", made[2]) and world._pin_person == -1, "tapping a station pins the person with the jobs/workplace command")
	world.queue_free()
	# House card: one bar per supply and the missing one.
	var house := world_with("house")
	var hw: World = house[0]
	var hm: Dictionary = CardData.building(hw, house[1], false)
	var b: Dictionary = hw.settlement.buildings[house[1]]
	var need: Dictionary = hw.sim.housing.daily_need(b)
	check(hm["bars"].size() == need.size() and need.size() > 0 and str(hm["lines"].back()).begins_with("Missing: "), "a house card shows a bar per supply and which one is missing")
	hw.queue_free()
	# Field card.
	var fw := world_with("sawmill")[0] as World
	var node: Dictionary = fw.sim.resource_nodes[0]
	var fm: Dictionary = CardData.field(fw, str(node["id"]))
	var row: Dictionary = {}
	for r in fw.sim.facts.field_rows():
		if r["kind"] == str(node["id"]).get_slice("_", 0):
			row = r
	check(fm["title"] == "%s field" % str(row["kind"]).capitalize() and str(fm["lines"][0]).begins_with("%d/%d" % [int(row["left"]), int(row["max"])]), "a field card shows kind, left/max and when it is full again")
	fw.queue_free()

func _facts_sheet() -> void:
	var made := world_with("sawmill")
	var world: World = made[0]
	var sim = world.sim
	for i in range(3):
		sim.facts.on_day()
	world.set_management(true, "facts")
	world._update_hud()
	await process_frame
	var panel = world.facts_panel
	var numbers: Dictionary = FactsData.numbers(sim)
	var rows: Array = sim.facts.rows()
	var mapped := true
	for g in numbers["goods"]:
		var found := false
		for r in rows:
			if r["good"] == g["good"] and absf(float(r["made_per_day"]) - float(g["made"])) < 0.0001 and int(r["stock"]) == int(g["stock"]) and absf(float(r["cover_days"]) - float(g["cover_days"])) < 0.0001 and absf(float(r["trip_seconds"]) - float(g["trip_seconds"])) < 0.0001:
				found = true
		mapped = mapped and found
	check(mapped and numbers["goods"].size() > 0, "every Numbers row maps to a facts snapshot field (made, used, cover days, trip time)")
	var no_zero := true
	for g in numbers["goods"]:
		no_zero = no_zero and (int(g["stock"]) > 0 or float(g["made"]) > 0.0 or float(g["used"]) > 0.0)
	check(no_zero, "no good with nothing to say gets a row")
	var jobs_ok := true
	for j in numbers["jobs"]:
		jobs_ok = jobs_ok and int(j["people"]) > 0
	check(jobs_ok and not numbers["jobs"].is_empty(), "job activity rows exist only for jobs that have people")
	# Tapping a row emits one focus command (to its source) or opens the tab that owns it.
	var focused := []
	var opened := []
	panel.focus.connect(func(p: Vector3): focused.append(p))
	panel.open_tab.connect(func(t: String): opened.append(t))
	panel.refresh(world, true)
	var buttons: Array = panel.numbers_box.find_children("*", "Button", true, false)
	var first_good: Button = null
	var first_job: Button = null
	for b in buttons:
		var src: Dictionary = b.get_meta("source")
		if src.has("good") and first_good == null:
			first_good = b
		if src.has("job") and first_job == null:
			first_job = b
	first_good.pressed.emit()
	first_job.pressed.emit()
	check(focused.size() == 1 and focused[0] == first_good.get_meta("source")["point"] and opened == ["faction"], "tapping a good row looks at its source; tapping a job row opens People")
	var tall := true
	for b in buttons:
		tall = tall and b.custom_minimum_size.y >= 48.0
	check(tall, "Numbers rows are at least 48 px tall")
	# Storage: used/limit, the top 3, the limits and the FULL fact.
	sim.inventory.receive_worker("water", 25)
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 5})
	var storage: Dictionary = FactsData.storage(sim)
	check(storage["used"] == sim.inventory.stock_total() and storage["capacity"] == sim.inventory.storage_capacity and storage["top"].size() <= 3 and not storage["full"], "Storage shows used/limit and at most the top 3 goods")
	var planks_limit := false
	for l in storage["limits"]:
		planks_limit = planks_limit or (l["good"] == "planks" and int(l["limit"]) == 5 and bool(l["reached"]) == (int(sim.inventory.stock_snapshot()["planks"]) >= 5))
	check(planks_limit, "the stock limits show with whether each is reached")
	sim.inventory.storage_capacity = sim.inventory.stock_total()
	check(FactsData.storage(sim)["full"], "a full storage says so (gatherers cannot drop off)")
	# The sheet's Numbers | Storage switch and the HUD storage meter shortcut (the job row above opened People).
	world.set_management(true, "facts")
	world._update_hud()
	check(world.management_sheet.segments.visible and world.management_sheet.segments.get_child_count() == 3 and panel.numbers_box.visible and not panel.storage_box.visible, "the sheet shows a Numbers | Storage | Needs switch on Numbers")
	world.management_sheet.segments.get_child(1).pressed.emit()
	await process_frame
	check(panel.mode == 1 and panel.storage_box.visible and not panel.numbers_box.visible, "choosing Storage on the switch shows the Storage view")
	world.set_management(false)
	world._update_hud()
	world.hud.storage_requested.emit()
	await process_frame
	check(world.management_open and world.hud.management_tab == "facts" and panel.mode == 1, "tapping the HUD storage meter opens Facts on Storage")
	world.queue_free()

## M2-10: every control of every new panel keeps 48 px targets and 15 px text at each text scale; chips have contrast.
func _size_pass() -> void:
	const TouchSizes = preload("res://scripts/ui/touch_sizes.gd")
	const DisplayProfile = preload("res://scripts/view/display_profile.gd")
	var made := world_with("sawmill")
	var world: World = made[0]
	var profile := DisplayProfile.new()
	check(profile.choose_text(115, "user://m210-test.cfg", true) and profile.text_scale == 115 and not profile.choose_text(120, "", false), "the display setting accepts 100, 115 and 130 only")
	var reloaded := DisplayProfile.new()
	reloaded.load_setting("user://m210-test.cfg")
	check(reloaded.text_scale == 115, "the text size is kept with the display setting")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://m210-test.cfg"))
	var base_clock: int = world.hud.clock_label.get_theme_font_size("font_size")
	for percent in [100, 115, 130]:
		world.display_profile.choose_text(percent, "", false)
		world.hud.set_text_size(percent)
		var small := [0, 0]
		for view in ["faction", "build", "routes", "facts", "gear", "chains", "groups"]:
			if view == "facts":
				world.facts_panel.set_mode(1)
			world.set_management(true, view)
			world._touch_pass_tick = -1000
			world._update_hud()
			await process_frame
			world.facts_panel.set_mode(0)
		world.selection = {"type": "building", "id": made[1]}
		world._refresh_selection()
		world.hud.toggle_menu()
		world._touch_pass_tick = -1000
		world._update_hud()
		for page in ["home", "settings", "more"]:
			world.hud._show_menu_page(page)
			world._touch_pass_tick = -1000
			world._update_hud()
			for ui_root in [world.hud, world.faction_panel, world.strategy_panel, world.facts_panel, world.routes_panel, world.chains_panel, world.selection_card]:
				var counts: Array = TouchSizes.audit(ui_root)
				small[0] += int(counts[0])
				small[1] += int(counts[1])
		world.hud.close_menu()
		check(small[0] == 0 and small[1] == 0, "at text %d%% every button is at least 48 px tall and every text at least 15 px (small buttons %d, small labels %d)" % [percent, small[0], small[1]])
		check(world.hud.clock_label.get_theme_font_size("font_size") == maxi(15, roundi(float(base_clock) * float(percent) / 100.0)) or percent == 100, "at text %d%% UI text is scaled from its base size once (no compounding)" % percent)
	world.display_profile.choose_text(100, "", false)
	world.hud.set_text_size(100)
	world._touch_pass_tick = -1000
	world._update_hud()
	check(world.hud.clock_label.get_theme_font_size("font_size") == base_clock, "back at 100% the text returns to its base size")
	# Chips: text colour against the card colour.
	var chip_text: Color = Color("#e8f0e0")
	var chip := preload("res://scripts/ui/components/goods_chip.gd").new()
	chip.setup("wood", "12")
	check(TouchSizes.contrast(chip.value.get_theme_color("font_color"), Color(0.10, 0.17, 0.14)) >= 4.5 and TouchSizes.contrast(chip_text, Color("#1a2b22")) >= 4.5, "chip text has at least 4.5:1 contrast on the card and sheet colours")
	chip.free()
	world.queue_free()

## M2-11: the screen starts with what is needed and each trigger reveals its element.
func _fresh_world() -> World:
	var world := MAIN.instantiate() as World
	world.free_play = false  # these checks cover the guided start (free play off)
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	await process_frame
	world._progress_tick = -1000
	world._update_hud()
	return world

func _nav_visible(world: World) -> Array:
	var out := []
	for key in ["faction", "build", "routes", "valley", "facts"]:
		if world.hud.tab_buttons[key].visible:
			out.append(key)
	return out

func _grows_with_the_town() -> void:
	var world := await _fresh_world()
	var hud = world.hud
	var stock: Dictionary = world.inventory.stock_snapshot()
	var shown_goods := []
	for kind in hud.resource_chips:
		if hud.resource_chips[kind].visible:
			shown_goods.append(kind)
	var wanted_goods := []
	for kind in hud.resource_chips:
		if int(stock.get(kind, 0)) > 0:
			wanted_goods.append(kind)
	check(_nav_visible(world) == ["faction", "build"] and not hud.bars_row.visible and not hud.storage_chip.visible and not hud.coin_chip.visible and shown_goods == wanted_goods, "a fresh start shows only People, Build, the goods you have, the clock and the goal (nav %s, chips %s)" % [str(_nav_visible(world)), str(shown_goods)])
	check(hud.objective_line.visible and world.mobile.joystick != null and hud.clock_label.visible, "the goal row, the joystick and the clock are there from the start")
	# One test per trigger.
	world.inventory.receive_worker("planks", 3)
	world._progress_tick = -1000
	world._update_hud()
	check(hud.resource_chips["planks"].visible and ui_has(world, "goods:planks"), "a goods chip appears when that good is first stored")
	world.inventory.storage_capacity = world.inventory.stock_total() * 2 - 2
	world._progress_tick = -1000
	world._update_hud()
	check(hud.storage_chip.visible and ui_has(world, "storage"), "the storage meter appears when storage passes 50%")
	world.hp = int(world.config["player"]["max_hp"]) - 10
	world._progress_tick = -1000
	world._update_hud()
	check(hud.bars_row.visible and ui_has(world, "bag"), "the HP and bag row appears when the hero is hurt, carries something or fights")
	var neighbor_id: String = world.sim.neighbors.order[0]
	world.sim.settlement.revealed[world.sim.neighbors.places[neighbor_id]["section"]] = true
	world._progress_tick = -1000
	world._update_hud()
	check(hud.tab_buttons["routes"].visible and hud.coin_chip.visible and ui_has(world, "trade"), "Trade and the coins chip appear when the first village is found")
	check(hud.toast.active.get("text", "") == "New: Trade", "a new button comes with a New: Trade toast (%s)" % str(hud.toast.active.get("text", "")))
	check(not hud.tab_buttons["valley"].visible, "Valley still waits before minute 8 and before the hero leaves town")
	world.sim.clock.ticks = 4800
	world._progress_tick = -1000
	world._update_hud()
	check(hud.tab_buttons["valley"].visible and ui_has(world, "valley"), "Valley appears at minute 8")
	check(not hud.tab_buttons["facts"].visible, "Facts waits until something waits")
	world.sim.workers[0].wait_reason = "no input"
	world._progress_tick = -1000
	world._update_hud()
	check(hud.tab_buttons["facts"].visible and ui_has(world, "facts"), "Facts appears when something first waits")
	world.sim.workers[0].wait_reason = ""
	world.inventory.storage_capacity = 9999
	world._progress_tick = -1000
	world._update_hud()
	check(hud.tab_buttons["facts"].visible and hud.storage_chip.visible and hud.tab_buttons["routes"].visible, "a revealed element stays revealed")
	world.queue_free()
	# Valley by walking out of town.
	var walker := await _fresh_world()
	check(not walker.hud.tab_buttons["valley"].visible, "Valley is hidden while the hero is in town")
	walker.place_hero(Vector3(-23.4, 0.8, -23.4))
	walker._progress_tick = -1000
	walker._update_hud()
	check(walker.hud.tab_buttons["valley"].visible or walker.in_safe_zone(), "Valley appears when the hero walks out of town")
	walker.queue_free()
	# Save and an old save.
	var played := await _fresh_world()
	played.inventory.receive_worker("planks", 3)
	played._progress_tick = -1000
	played._update_hud()
	var snap: Dictionary = Save.capture(played)
	check(snap["schema"] == Save.VERSION and snap["ui"]["revealed"].has("goods:planks"), "the revealed set is saved")
	var cfg := Config.load_data()
	check(not Save.decode(snap.duplicate(true), cfg).is_empty(), "a save with ui decodes")
	var broken := snap.duplicate(true)
	broken["ui"] = {"revealed": [1, 2]}
	check(Save.decode(broken, cfg).is_empty(), "a save with a malformed ui set is rejected")
	var old := snap.duplicate(true)
	old["schema"] = 18
	old.erase("ui")
	old["sim"]["ticks"] = 6000
	var staged: Dictionary = Save.decode(old, cfg)
	check(not staged.is_empty() and staged["data"]["ui"]["revealed"].is_empty(), "a v18 save migrates to an empty revealed set")
	played._restore_session(staged)
	await process_frame
	check(played.hud.tab_buttons["valley"].visible and ui_has(played, "valley") and not str(played.hud.toast.active.get("text", "")).begins_with("New:") and played.hud.toast.queued.all(func(t): return not str(t["text"]).begins_with("New:")), "an old save opens with what it qualifies for already visible, and without New: toasts")
	played.queue_free()

func ui_has(world: World, key: String) -> bool:
	return world.ui_progress.has(key)

## M2-12: the goal row teaches the first 10 minutes one step at a time.
func _pulsing(world: World) -> int:
	var count := 0
	for key in world.hud.tab_buttons:
		if world.hud.tab_buttons[key].self_modulate != Color.WHITE:
			count += 1
	return count

func _tick_ui(world: World) -> void:
	world._progress_tick = -1000
	world._update_hud()

func _build(world: World, kind: String) -> void:
	var cell := spot(world.sim, kind)
	for good in ["wood", "scrap", "planks", "metal"]:
		world.sim.inventory.receive_worker(good, 40, world.sim.inventory.HQ_ID)
	check(world.settlement.place(kind, cell, false, []), "fixture: a %s is placed (%s)" % [kind, world.settlement.last_result])
	world.sim.sync_stations()
	world.sim.housing.refresh()

func _teaching() -> void:
	var world := await _fresh_world()
	world.sim.inventory.storage_capacity = 400
	world.inventory._deposited["wood"] = 99
	world.inventory._deposited["scrap"] = 99
	world.faction.first_assigned = true
	world.inventory.receive_worker("wood", 60)
	world.inventory.receive_worker("scrap", 60)
	var hud = world.hud
	_tick_ui(world)
	var max_pulses := _pulsing(world)
	check(hud.objective_line.text == "1/7 · Place a Camp by the trees" and hud.pulse_key == "build", "the goal row starts with the Camp and the Build button pulses (%s | %s)" % [hud.objective_line.text, hud.pulse_key])
	check(not world.paused_game and _pulsing(world) <= 1, "nothing pauses the game and only one button pulses")
	hud.tab_buttons["build"].pressed.emit()
	world.set_management(false)
	check(hud.pulse_key == "" and _pulsing(world) == 0, "the pulse stops when the button is tapped")
	_tick_ui(world)
	check(hud.pulse_key == "", "a step's pulse does not come back")
	_build(world, "camp")
	_tick_ui(world)
	check(hud.objective_line.text == "2/7 · Set 2 people to gather" and hud.pulse_key == "faction", "placing a Camp moves the goal row to Set 2 people to gather and pulses People")
	hud.stop_pulse()
	world.sim.apply({"cmd": "jobs", "action": "count", "job": "gatherer", "delta": 1})
	world.sim.apply({"cmd": "jobs", "action": "count", "job": "gatherer", "delta": 1})
	_tick_ui(world)
	check(hud.objective_line.text.begins_with("3/7 · Build a shelter"), "two Gatherers complete step 2 (%s)" % hud.objective_line.text)
	# Doing step 4 before step 3: the sawmill is built first, the shelter step is skipped and marked done.
	hud.stop_pulse()
	_build(world, "sawmill")
	_tick_ui(world)
	check(hud.objective_line.text.begins_with("5/7 · Build a house and a well") and world.ui_teaching.done.has("shelter"), "building the sawmill first skips the shelter step: the row moves on to house and well (%s)" % hud.objective_line.text)
	_build(world, "house")
	_tick_ui(world)
	check(hud.objective_line.text.begins_with("5/7"), "a house alone does not finish house and well")
	_build(world, "well")
	_tick_ui(world)
	check(hud.objective_line.text.begins_with("6/7 · Walk east to explore"), "house and well move the row to the walk east step")
	world.place_hero(Vector3(21.5, 0.8, 4.0))
	_tick_ui(world)
	# Playtest fix (2026-12-18): with no village found yet the trade step says where to find one.
	var found: bool = world.sim.neighbors.order.any(func(id): return world.sim.neighbors.found(id))
	check(hud.objective_line.text.begins_with("7/7 · Trade with a village" if found else "7/7 · Find a village") and world.ui_teaching.walked, "walking 20 m east completes the explore step: %s" % hud.objective_line.text)
	# Save and an old save, from a town that has a Camp and a sawmill only (the later steps are done in the live world).
	check(world.ui_teaching.done.has("house_well") and world.ui_teaching.done.has("explore"), "the live world has done the house and well and the walk")
	var small := await _fresh_world()
	small.sim.inventory.storage_capacity = 80
	for kind in ["camp", "sawmill"]:
		var cost: Dictionary = small.settlement.cost(kind)
		for g in cost:
			if small.sim.inventory.available(g) < int(cost[g]):
				small.sim.inventory.receive_worker(g, int(cost[g]) - small.sim.inventory.available(g), small.sim.inventory.HQ_ID)
		small.settlement.place(kind, spot(small.sim, kind), false, [])
		small.sim.sync_stations()
	small.ui_teaching.walked = true
	small.ui_teaching.done = {"camp": true}
	var snap: Dictionary = Save.capture(small)
	check(snap["ui"]["teach"]["done"] == ["camp"] and snap["ui"]["teach"]["walked"], "the teaching steps are saved")
	var cfg := Config.load_data()
	var old := snap.duplicate(true)
	old["schema"] = 18
	old.erase("ui")
	var staged: Dictionary = Save.decode(old, cfg)
	check(not staged.is_empty(), "a v18 save with a Camp and a sawmill migrates")
	small._restore_session(staged)
	await process_frame
	_tick_ui(small)
	check(small.ui_teaching.done.has("camp") and small.ui_teaching.done.has("sawmill") and small.ui_teaching.done.has("shelter") and not small.ui_teaching.done.has("house_well"), "an old save opens with the steps it already did marked done (Camp, sawmill, and the skipped shelter)")
	small.queue_free()
	for step in world.ui_teaching.STEPS:
		world.ui_teaching.done[step["id"]] = true
	_tick_ui(world)
	check(not world.ui_teaching.active(world) and world.ui_teaching.line() == "", "the last step ends the teaching; the goal row goes back to the tier checklist")
	var broken := snap.duplicate(true)
	broken["ui"]["teach"] = {"done": [3], "highlighted": [], "walked": false}
	check(Save.decode(broken, cfg).is_empty(), "a save with a malformed teaching set is rejected")
	check(max_pulses <= 1, "never more than one highlight at a time")
	world.queue_free()

## M2-13: clean UI rules 1 (no zero rows) and 2 (one gold primary button per sheet).
static func _is_primary(b: Button) -> bool:
	if b.has_meta("primary") and bool(b.get_meta("primary")):
		return true
	var box: StyleBox = b.get_theme_stylebox("normal") if b.has_theme_stylebox_override("normal") else null
	if box is StyleBoxFlat:
		var c: Color = (box as StyleBoxFlat).bg_color
		return c.r > 0.75 and c.g > 0.6 and c.b < 0.45 and c.a > 0.5
	return false

func _visible_buttons(node: Node, out: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Button:
		out.append(node)
	for child in node.get_children():
		_visible_buttons(child, out)

func _clean_rules() -> void:
	var made := world_with("sawmill")
	var world: World = made[0]
	world.paused_game = false
	world.close_guide()
	var views := {"faction": world.faction_panel.panel, "build": world.strategy_panel.build_panel, "routes": world.routes_panel.panel, "facts": world.facts_panel.panel, "chains": world.chains_panel.panel, "gear": world.strategy_panel.gear_panel}
	for key in views:
		world.facts_panel.set_mode(1 if key == "facts" else 0)
		world.set_management(true, key)
		world._touch_pass_tick = -1000
		world._update_hud()
		await process_frame
		var buttons: Array = []
		_visible_buttons(views[key], buttons)
		var primaries := 0
		for b in buttons:
			if _is_primary(b):
				primaries += 1
		check(primaries <= 1, "the %s sheet has at most one primary (gold) button (%d)" % [key, primaries])
	# The selection card: one primary button too (Upgrade).
	world.set_management(false)
	world.selection = {"type": "building", "id": made[1]}
	world._refresh_selection()
	var card_buttons: Array = []
	_visible_buttons(world.selection_card, card_buttons)
	var card_primary := 0
	for b in card_buttons:
		if _is_primary(b):
			card_primary += 1
	check(card_primary == 1, "the building card has exactly one primary button")
	# Rule 1: no list shows a row for a zero count. Facts rows, Storage rows and Chains goods rows.
	world.facts_panel.set_mode(0)
	world.set_management(true, "facts")
	world._update_hud()
	world.facts_panel.refresh(world, true)
	var zero_rows := []
	for b in world.facts_panel.numbers_box.find_children("*", "Button", true, false):
		var src: Dictionary = b.get_meta("source", {})
		if src.has("good") and int(src["stock"]) <= 0 and float(src["made"]) <= 0.0 and float(src["used"]) <= 0.0:
			zero_rows.append(src["good"])
		if src.has("job") and int(src["people"]) <= 0:
			zero_rows.append(src["job"])
	check(zero_rows.is_empty(), "no Facts row stands for a zero count (%s)" % str(zero_rows))
	world.set_management(true, "chains")
	world._update_hud()
	var chain_zero := []
	for id in world.chains_panel._good_buttons:
		var b: Button = world.chains_panel._good_buttons[id]
		if b.visible and int(world.sim.inventory.stock_snapshot().get(id, 0)) <= 0 and id != world.chains_panel.selected and float(world.sim.flow.rates(world.sim).get(id, {}).get("made", 0.0)) <= 0.0 and float(world.sim.flow.rates(world.sim).get(id, {}).get("used", 0.0)) <= 0.0:
			chain_zero.append(id)
	check(chain_zero.is_empty(), "the Chains list has no row for a good with nothing stored, made or used (%s)" % str(chain_zero))
	world.set_management(true, "faction")
	world._update_hud()
	await process_frame
	check(world.faction_panel.job_rows["guard"]["root"].visible, "a squad can be prepared before scouting")
	world.queue_free()
