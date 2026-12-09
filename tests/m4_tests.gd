extends SceneTree
## Phase 2 M4: day and night, sleep, lamps, seasons and winter heating. Headless sims.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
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
const DAY := 1200
const DUSK := 900
func make(seed_value: int = 501, day: int = 0) -> SimWorld:
	# M0-05: fixture keeps the old 1 s gather time; this suite checks mechanics, not pace.
	var fixture_cfg := Config.load_data()
	fixture_cfg["workers"]["work_seconds"] = 1
	var sim := SimWorld.new()
	sim.setup(fixture_cfg, seed_value)
	# Season rules are checked on the compact fixture calendar (3/3/2/3 days); the shipped
	# calendar (PD-18, 6/6/5/6) is checked in sim_tests.
	sim.clock.season_days = [3, 3, 2, 3]
	# PD-20: the shipped game has cosmetic night and no lamp posts. These fixtures test the old
	# bed/lamp rules, so they switch them back on (night_sleep) and allow the retired lamp post.
	sim.daynight.night_sleep = true
	sim.settlement.allow_retired = true
	sim.inventory.storage_capacity = 400
	sim.settlement.tier = "engineers"
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	sim.clock.ticks = day * DAY
	deep_start_nodes(sim)
	return sim
## Phase 3 nodes deplete and are scattered; these checks measure season and night rules at the
## starting clusters (lamps light the wood goal), so the fixtures keep only the starting nodes and
## make them deep enough that nobody runs out or walks off to another tree.
func deep_start_nodes(sim: SimWorld) -> void:
	for id in sim.fields.order.duplicate():
		if str(id) in ["wood_0", "wood_1", "wood_2", "scrap_0", "scrap_1", "scrap_2", "food_0", "food_1", "food_2"]:
			sim.fields.nodes[id]["units"] = 900
			sim.fields.nodes[id]["max"] = 900
		else:
			sim.fields._remove(id)
	sim.fields._sync_blocking()
func stock(sim: SimWorld, goods: Dictionary) -> void:
	for good in goods:
		sim.inventory.receive_worker(good, int(goods[good]))
func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
func run_to(sim: SimWorld, tick_of_day: int) -> void:
	while sim.clock.tick_of_day() != tick_of_day:
		sim.step()
func assign(sim: SimWorld, id: int, role: String) -> void:
	sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": role, "quantity": 1})
## A lamp post whose light covers the given point (scan the starting territory).
func lamp_near(sim: SimWorld, point: Vector3, radius: float) -> String:
	# Nearest cells first, so the first valid preview is the answer (previews are the slow part).
	var cells: Array = []
	for x in range(8, 16):
		for y in range(8, 16):
			var c := sim.settlement.cell_center(Vector2i(x, y))
			var d := Vector3(c.x - point.x, 0.0, c.z - point.z).length()
			if d <= radius - 0.5:
				cells.append([d, Vector2i(x, y)])
	cells.sort_custom(func(a, b): return a[0] < b[0])
	for entry in cells:
		var cell: Vector2i = entry[1]
		var p: Dictionary = sim.settlement.preview("lamp_post", cell, false, [])
		if p["ok"]:
			var access: Vector3 = p["access"]
			if Vector3(access.x - point.x, 0.0, access.z - point.z).length() <= radius - 0.3 and sim.settlement.place("lamp_post", cell, false, []):
				return "lamp_post_%d_%d" % [cell.x, cell.y]
	return ""
func asleep(sim: SimWorld, id: int) -> bool:
	return sim.workers[id].state == "sleeping" and sim.workers[id].position.distance_to(sim.daynight.sleep_point(sim.workers[id])) < 0.3
func _run() -> void:
	var cfg := Config.load_data()
	check(Config.validate(cfg).is_empty() and float(cfg["clock"]["daylight_seconds"]) == 90.0, "balance validates: 90 s of daylight in a 120 s day")
	var bad: Dictionary = cfg["clock"].duplicate(true)
	bad["season_days"] = [3, 3, 2]
	check(not Config.validate_clock(bad).is_empty(), "season lengths must cover every season")
	bad = cfg["clock"].duplicate(true)
	bad["daylight_seconds"] = 120
	check(not Config.validate_clock(bad).is_empty(), "daylight must be shorter than the day")

	# --- Seasons modify the right things on the right days.
	var factors := make(502)
	var by_day := {}
	for day in range(11):
		factors.clock.ticks = day * DAY
		by_day[day] = [factors.clock.season(), factors.daynight.gather_factor("wood"), factors.daynight.gather_factor("food"), factors.daynight.farm_factor("farm"), factors.daynight.build_factor()]
	check(by_day[0][0] == "spring" and by_day[2][0] == "spring" and by_day[3][0] == "summer" and by_day[5][0] == "summer" and by_day[6][0] == "autumn" and by_day[7][0] == "autumn" and by_day[8][0] == "winter" and by_day[10][0] == "winter", "spring days 1-3, summer 4-6, autumn 7-8, winter 9-11")
	check(by_day[1][1] == 1.0 and by_day[4][1] == 1.15 and by_day[4][2] == 1.15 and by_day[9][1] == 1.0, "summer: gathering +15%, other seasons unchanged for wood")
	check(by_day[9][2] == 0.7 and by_day[4][2] == 1.15 and by_day[1][2] == 1.0, "winter: food gathering -30%")
	check(by_day[7][3] == 1.25 and by_day[4][3] == 1.0 and by_day[9][3] == 1.0 and factors.daynight.farm_factor("sawmill") == 1.0, "autumn: farms +25% (only farms)")
	check(by_day[9][4] == 0.85 and by_day[1][4] == 1.0 and by_day[7][4] == 1.0, "winter: outdoor building -15%")
	var spring := make(503, 0)
	var summer := make(503, 3)
	var cold := make(503, 8)
	for sim in [spring, summer, cold]:
		sim.faction.set_target("wood", 300)
		sim.faction.set_target("food", 300)
		assign(sim, 0, "wood")
		assign(sim, 1, "food")
		run(sim, 800)
	check(summer.workers[0].produced > spring.workers[0].produced and absf(float(summer.workers[0].produced) / float(spring.workers[0].produced) - 1.15) < 0.12, "a summer gatherer really produces about 15%% more (%d vs %d units)" % [summer.workers[0].produced, spring.workers[0].produced])
	check(cold.workers[1].produced < spring.workers[1].produced and cold.workers[0].produced == spring.workers[0].produced, "a winter food gatherer produces less, wood is unaffected (%d vs %d units, trips included)" % [cold.workers[1].produced, spring.workers[1].produced])
	check(absf(cold.workers[1].work_factor / spring.workers[1].work_factor - 1.0 / 0.7) < 0.01 and absf(cold.workers[0].work_factor - spring.workers[0].work_factor) < 0.0001, "winter lengthens the food gathering action by exactly 1/0.7 and leaves wood alone")
	var builds := {}
	for pair in [[0, "spring"], [8, "winter"]]:
		var b := make(504, pair[0])
		stock(b, {"wood": 40, "scrap": 30})
		var placed: bool = b.place_site("depot", Vector2i(8, 10), false)
		var site = b.sites[b.site_ids()[0]]
		for good in site.needs:
			site.accept(good, int(site.needs[good]))
		b.hero.teleport(Vector3(site.point.x, 0.8, site.point.z))
		var steps := 0
		while not b.sites.is_empty() and steps < 4000:
			b.step()
			steps += 1
		builds[pair[1]] = steps if placed else -1
	check(builds["spring"] > 0 and builds["winter"] > builds["spring"] and absf(float(builds["winter"]) / float(builds["spring"]) - 1.0 / 0.85) < 0.12, "winter outdoor building takes about 18%% longer (%d vs %d steps)" % [builds["winter"], builds["spring"]])

	# --- Night: people walk home and sleep; they work again at dawn.
	var night := make(505)
	for id in [0, 1, 2]:
		night.faction.set_target(["wood", "scrap", "food"][id], 300)
		assign(night, id, ["wood", "scrap", "food"][id])
	run_to(night, DUSK - 1)
	check(not night.clock.is_night() and night.workers.all(func(w): return w.state != "sleeping"), "nobody sleeps in daylight")
	run_to(night, DUSK + 200)
	check(night.clock.is_night() and night.workers.all(func(w): return w.sleeping), "once any delivery is finished every unlit worker has gone to bed")
	run_to(night, DUSK + 260)
	check([0, 1, 2].all(func(id): return asleep(night, id)), "they sleep at home (state sleeping, at their bed)")
	var produced_at_night := [night.workers[0].produced, night.workers[1].produced, night.workers[2].produced]
	run_to(night, DUSK + 290)
	check(produced_at_night == [night.workers[0].produced, night.workers[1].produced, night.workers[2].produced], "nobody produces anything while asleep")
	run_to(night, 5)
	check(not night.clock.is_night() and night.workers.all(func(w): return not w.sleeping and w.state != "sleeping"), "everyone is up at dawn")
	run(night, 300)
	check(night.workers[0].produced > produced_at_night[0], "and back at work")
	var awake_nights := make(505)
	awake_nights.daynight.enabled = false
	for id in [0, 1, 2]:
		awake_nights.faction.set_target(["wood", "scrap", "food"][id], 300)
		assign(awake_nights, id, ["wood", "scrap", "food"][id])
	run(awake_nights, DAY + 600)
	check(awake_nights.workers.all(func(w): return not w.sleeping), "with night switched off (test fixtures) nobody sleeps")

	# --- Lamps: a burning lamp keeps its own workplace working; others sleep.
	var lit := make(506)
	stock(lit, {"wood": 30, "scrap": 20, "fuel": 6})
	var wood_goal: Vector3 = lit.settlement.GOALS["wood"]
	var lamp := lamp_near(lit, wood_goal, 6.0)
	check(not lamp.is_empty(), "a lamp post can be placed so that it covers the wood goal")
	lit.daynight.sync_lamps()
	lit.daynight.lamp_accept(lamp, "fuel", 2)
	lit.inventory.transact({"fuel": 2}, {})
	var fuel_total: int = lit.inventory.stock_snapshot()["fuel"] + lit.daynight.lamp_fuel(lamp)
	for id in [0, 1]:
		lit.faction.set_target(["wood", "scrap"][id], 300)
		assign(lit, id, ["wood", "scrap"][id])
	run_to(lit, DUSK + 60)
	check(bool(lit.daynight.lamps[lamp]["lit"]) and lit.daynight.lamp_fuel(lamp) == 1 and int(lit.daynight.lamps[lamp]["burned"]) == 1, "at dusk a lamp with fuel burns exactly one unit and lights up")
	check(lit.workers[0].sleeping == false and lit.workers[1].sleeping, "the wood worker's workplace is lit so they keep working; the scrap worker goes to bed")
	var wood_before: int = lit.workers[0].produced
	run(lit, 150)
	check(lit.workers[0].produced > wood_before, "work really continues in the lit area at night")
	check(lit.inventory.stock_snapshot()["fuel"] + lit.daynight.lamp_fuel(lamp) + int(lit.daynight.lamps[lamp]["burned"]) == fuel_total, "fuel is conserved: storage + lamp + burned never changes")
	run_to(lit, 3)
	check(not bool(lit.daynight.lamps[lamp]["lit"]), "lamps go out at dawn")
	var dark := make(506)
	stock(dark, {"wood": 30, "scrap": 20})
	var dark_lamp := lamp_near(dark, dark.settlement.GOALS["wood"], 6.0)
	dark.daynight.sync_lamps()
	dark.faction.set_target("wood", 300)
	assign(dark, 0, "wood")
	run_to(dark, DUSK + 60)
	check(not bool(dark.daynight.lamps[dark_lamp]["lit"]) and dark.workers[0].sleeping, "a lamp without fuel gives no light: the worker sleeps")
	# Transporters bring fuel to lamps through normal requests.
	var haul := make(507)
	stock(haul, {"wood": 30, "scrap": 20, "fuel": 5})
	var haul_lamp := lamp_near(haul, haul.settlement.GOALS["wood"], 6.0)
	haul.daynight.sync_lamps()
	assign(haul, 0, "transporter")
	run(haul, 700)
	check(haul.daynight.lamp_fuel(haul_lamp) == haul.daynight.LAMP_FUEL_CAP, "a transporter fuels the lamp on its own (%d fuel)" % haul.daynight.lamp_fuel(haul_lamp))
	check(haul.job_board.transport_jobs().all(func(j): return j["to"]["type"] != "lamp"), "a full lamp opens no further requests")

	# --- Early bird: works into the first third of the night, then sleeps.
	var bird := make(508)
	bird.workers[0].survivor_trait = "early_bird"
	bird.housing.apply_traits(bird.workers[0])
	for id in [0, 1]:
		bird.faction.set_target(["wood", "scrap"][id], 300)
		assign(bird, id, ["wood", "scrap"][id])
	run_to(bird, DUSK + 60)
	check(bird.clock.night_progress() < 0.33 and not bird.workers[0].sleeping and bird.workers[1].sleeping, "an Early bird is still at work early in the night while everyone else sleeps")
	run_to(bird, DUSK + 150)
	check(bird.clock.night_progress() > 0.33 and bird.workers[0].sleeping, "after the first third of the night the Early bird goes to bed too")

	# --- The hero can act at night.
	var hero_night := make(509, 0)
	stock(hero_night, {"wood": 40, "scrap": 30})
	hero_night.place_site("depot", Vector2i(8, 10), false)
	var site2 = hero_night.sites[hero_night.site_ids()[0]]
	for good in site2.needs:
		site2.accept(good, int(site2.needs[good]))
	run_to(hero_night, DUSK + 10)
	hero_night.hero.teleport(Vector3(site2.point.x, 0.8, site2.point.z))
	var work_before: int = site2.work_done
	run(hero_night, 100)
	check(hero_night.clock.is_night() and (site2.work_done > work_before or hero_night.sites.is_empty()), "the hero builds in the dark")

	# --- Winter heating: +1 fuel per house per day, stocked from the day before.
	var heat := make(510, 6)
	stock(heat, {"wood": 40, "planks": 40, "fuel": 10, "water": 10})
	var house_anchor := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if house_anchor.x < 0 and heat.settlement.preview("shelter", Vector2i(x, y), false, [])["ok"]:
				house_anchor = Vector2i(x, y)
	heat.settlement.place("shelter", house_anchor, false, [])
	heat.housing.refresh()
	var hid: String = heat.housing.house_ids()[0]
	var building: Dictionary = heat.housing.building_of(hid)
	check(heat.clock.season() == "autumn" and not heat.housing.daily_need(building).has("fuel") and heat.housing.heating_soon() == false, "autumn day 1: no heating yet")
	heat.clock.ticks = 7 * DAY
	check(heat.housing.heating_soon() and not heat.housing.daily_need(building).has("fuel") and heat.housing.wanted_goods(building).has("fuel") and heat.housing.buffer_cap(building, "fuel") == 2, "the day before winter: fuel is requested and buffered, but not used yet")
	heat.housing.accept(hid, "food", 4)
	heat.housing.accept(hid, "fuel", 2)
	run_to(heat, 1)
	run(heat, DAY - 1)
	check(heat.clock.season() == "winter" and heat.housing.daily_need(building)["fuel"] == 1, "winter day 1: the house needs 1 fuel a day")
	check(int(heat.housing.state_of(hid)["consumed"].get("fuel", 0)) == 1 and heat.housing.supply_count(hid, "fuel") == 1 and heat.housing.supply_count(hid, "food") == 2, "the first winter day used exactly one fuel and 2 food")
	run(heat, DAY)
	check(int(heat.housing.state_of(hid)["consumed"].get("fuel", 0)) == 2 and heat.housing.supply_count(hid, "fuel") == 0, "the second winter day used one more fuel; the buffer is empty")
	check(not heat.housing.supplied(hid), "a winter house without fuel is not supplied (tier paused, no wanderers)")
	var cold_start := make(511, 8)
	stock(cold_start, {"wood": 40})
	cold_start.settlement.place("shelter", house_anchor, false, [])
	cold_start.housing.refresh()
	var cold_id: String = cold_start.housing.house_ids()[0]
	cold_start.housing.accept(cold_id, "food", 4)
	check(not cold_start.housing.supplied(cold_id), "food alone does not supply a house in winter")
	cold_start.housing.accept(cold_id, "fuel", 2)
	check(cold_start.housing.supplied(cold_id), "with fuel it is supplied")

	# --- Determinism at 16x across a whole day and night, with a lamp and sleepers.
	var one := make(512)
	var sixteen := make(512)
	for pair in [one, sixteen]:
		stock(pair, {"wood": 30, "scrap": 20, "fuel": 4})
		lamp_near(pair, pair.settlement.GOALS["wood"], 6.0)
		pair.daynight.sync_lamps()
		for lamp_name in pair.daynight.lamp_ids():
			pair.daynight.lamp_accept(lamp_name, "fuel", 2)
		for id in [0, 1, 2]:
			pair.faction.set_target(["wood", "scrap", "food"][id], 300)
			assign(pair, id, ["wood", "scrap", "food"][id])
	var total := 34 * 48
	for i in range(total):
		one.step()
	var frames := 0
	while sixteen.clock.ticks < total:
		sixteen.advance(0.3, 16)
		frames += 1
	check(sixteen.clock.ticks == one.clock.ticks and one.state_digest() == sixteen.state_digest(), "16x and 1x runs are identical across a full day and night (%d frames at 16x)" % frames)

	# --- Save and load mid-night: lamps, sleepers and the continuation.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.night_sleep = true
	world.sim.settlement.allow_retired = true
	world.settlement.tier = "engineers"
	world.inventory.receive_worker("wood", 24)
	world.inventory.receive_worker("fuel", 4)
	world.inventory.receive_worker("scrap", 10)
	var w_lamp := lamp_near(world.sim, world.sim.settlement.GOALS["wood"], 6.0)
	world.sim.daynight.sync_lamps()
	world.sim.daynight.lamp_accept(w_lamp, "fuel", 2)
	for id in [0, 1, 2]:
		world.faction.set_target(["wood", "scrap", "food"][id], 300)
		world.sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": ["wood", "scrap", "food"][id], "quantity": 1})
	run_to(world.sim, DUSK + 100)
	check(world.sim.workers.any(func(w): return w.sleeping) and bool(world.sim.daynight.lamps[w_lamp]["lit"]), "fixture: sleepers and a burning lamp in the middle of the night")
	var path := "user://m4-regression.dat"
	Save.clear(path)
	check(world.save_checkpoint(path), "checkpoint in the middle of the night")
	var restored := MAIN.instantiate() as World
	root.add_child(restored)
	restored.set_physics_process(false)
	restored.player.set_physics_process(false)
	restored.sim.daynight.night_sleep = true
	check(restored.load_checkpoint(path), "checkpoint restores")
	var parts_a: Dictionary = world.sim.state_parts()
	var parts_b: Dictionary = restored.sim.state_parts()
	for key in parts_a:
		if var_to_str(parts_a[key]) != var_to_str(parts_b[key]):
			printerr("DIVERGE ", key)
			if key == "workers":
				for i in range(parts_a[key].size()):
					if var_to_str(parts_a[key][i]) != var_to_str(parts_b[key][i]):
						printerr("  worker ", i, ": ", var_to_str(parts_a[key][i]), " | ", var_to_str(parts_b[key][i]))
	check(restored.sim.state_digest() == world.sim.state_digest(), "restored state digest equals the saved state")
	for i in range(DAY):
		world.sim.step()
		restored.sim.step()
	check(world.sim.state_digest() == restored.sim.state_digest(), "save -> load -> continue through dawn and the next dusk equals an uninterrupted run")
	var data := Save.capture(world)
	var corrupt := data.duplicate(true)
	corrupt["daynight"]["lamps"][w_lamp]["fuel"] = 99
	check(Save.decode(corrupt, cfg).is_empty(), "a lamp holding more fuel than it can is rejected")
	corrupt = data.duplicate(true)
	corrupt["daynight"]["lamps"]["lamp_post_0_0"] = {"fuel": 0, "lit": false, "burned": 0}
	check(Save.decode(corrupt, cfg).is_empty(), "lamp data for a lamp that does not exist is rejected")
	corrupt = data.duplicate(true)
	corrupt["workers"][0]["sleeping"] = "yes"
	check(Save.decode(corrupt, cfg).is_empty(), "a non-boolean sleeping flag is rejected")
	var v10 := data.duplicate(true)
	v10["schema"] = 10
	v10.erase("daynight")
	for record in v10["workers"]:
		record.erase("sleeping")
	var migrated := Save.decode(v10, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION and migrated["data"]["daynight"]["lamps"].is_empty(), "a v10 save migrates: nobody is asleep, and (PD-20, owner rule change: lamp posts are retired) its lamp post is removed and refunded")
	for item in [world, restored]:
		item.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("M4 night, lamps, seasons: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
