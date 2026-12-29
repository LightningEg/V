extends SceneTree
## Economy audit regressions (2026-12-08): the soft-locks found by running the reference bot
## for 120 simulated minutes, and the rules that remove them.
##  1. First winter: heating needs fuel before the Settlers tier exists -> the kiln is a start
##     building that Survivors may operate.
##  2. Tier pause trap: since PD-19 a tier never drops, so residents of a house short of
##     supplies keep running the stations that fix it.
##  3. Storage flood: station output is hauled into storage only up to a stock limit
##     ("make until stored"), so a well or a sawmill cannot fill shared storage and block
##     every gatherer.
##  4. The whole economy keeps moving for 70 minutes under the reference bot.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Station = preload("res://scripts/sim/sim_station.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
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
func make(seed_value: int = 501) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.storage_capacity = 400
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	return sim
func stock(sim: SimWorld, goods: Dictionary) -> void:
	for good in goods:
		sim.inventory.receive_worker(good, int(goods[good]))
func spot(sim: SimWorld, kind: String, section: Vector2i = Vector2i(1, 1)) -> Vector2i:
	for x in range(section.x * 8, section.x * 8 + 8):
		for y in range(preload("res://scripts/core/valley.gd").first_cell(section).y, preload("res://scripts/core/valley.gd").first_cell(section).y + 9):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)
func build(sim: SimWorld, kind: String) -> String:
	var anchor := spot(sim, kind)
	if anchor.x < 0 or not sim.settlement.place(kind, anchor, false, []):
		printerr("fixture: cannot build ", kind, " ", sim.settlement.last_result)
		return ""
	sim.sync_stations()
	sim.housing.refresh()
	return "%s_%d_%d" % [kind, anchor.x, anchor.y]
func fake_station(outputs: Dictionary, tier: String) -> Station:
	var s := Station.new()
	s.recipe_out = outputs
	s.min_tier = tier
	return s

func _run() -> void:
	# --- 1. The kiln is there for the first winter.
	var early := make()
	stock(early, {"wood": 40, "scrap": 40})
	check(early.housing.settlement_tier == "survivors" and spot(early, "kiln").x >= 0, "a Survivors settlement can place a kiln before its first winter")
	var kiln_id := build(early, "kiln")
	check(kiln_id != "" and early.stations[kiln_id].eligible("survivors"), "a Survivor may operate the kiln (fuel heats shelters too)")

	# --- 2. Recovery exemption.
	var tiers := make(502)
	stock(tiers, {"wood": 80, "planks": 120, "scrap": 60, "water": 60, "food": 60})
	var houses: Array = []
	for i in range(2):
		houses.append(build(tiers, "house"))
	for i in range(5):
		tiers.debug_admit_survivor()
	tiers.housing.refresh()
	for id in houses:
		for good in ["food", "water"]:
			tiers.housing.accept(id, good, tiers.housing.room_for(id, good))
	tiers.housing.refresh()
	var resident = tiers.workers[tiers.housing.residents_of(houses[0])[0]]
	check(resident.earned_tier == "settlers" and resident.tier == "settlers", "fixture: a supplied L1 house makes its residents Settlers")
	# PD-19 (owner decision 2026-12-08) replaced the recovery exemption: a tier never drops, so
	# the people a shortage affects can always run the stations that fix it.
	var farm := fake_station({"food": 2}, "settlers")
	var smelter := fake_station({"metal": 1}, "engineers")
	tiers.housing.state_of(houses[0])["supplies"]["food"] = 0
	tiers.housing.refresh()
	check(not tiers.housing.supplied(houses[0]), "fixture: the house is missing food")
	check(resident.tier == "settlers" and resident.earned_tier == "settlers", "missing food keeps the resident a Settler (tier never drops)")
	check(farm.eligible(resident.tier), "so they can still run the farm that fixes the shortage")
	check(smelter.eligible(resident.tier), "operating a smelter no longer requires a promotion")
	var before := tiers.housing.housed_count(1)
	check(before == tiers.housing.residents_of(houses[1]).size(), "an unsupplied house's residents don't count toward the next tier (%d counted)" % before)
	var other = tiers.workers[tiers.housing.residents_of(houses[1])[0]]
	check(other.tier == "settlers", "a resident of a supplied house is unaffected")

	# --- 3. Stock limits stop station output from flooding storage.
	var flood := make(503)
	stock(flood, {"wood": 40, "scrap": 40})
	var well_id := build(flood, "well")
	var well = flood.stations[well_id]
	var water_limit: int = flood.job_board.effective_limit("water")
	check(flood.job_board.is_auto("water") and water_limit == int(Config.load_data()["jobs"]["min_stock"]["water"]), "auto limit: with no use yet, stations store water only up to min_stock (%d)" % water_limit)
	well.output["water"] = well.output_capacity
	var hauls := func(sim: SimWorld) -> int:
		var count := 0
		for job in sim.job_board.transport_jobs():
			if str(job["id"]).begins_with("out:%s:water" % well_id):
				count += int(job["qty"])
		return count
	# Owner, 2026-12-22: outputs go into storage by themselves, Haulers carry inputs only.
	var stores := func(sim: SimWorld) -> bool:
		well.output["water"] = well.output_capacity
		var held: int = sim.inventory.stock_of("water")
		load("res://scripts/sim/sim_autostore.gd").bank_station(sim, well)
		return sim.inventory.stock_of("water") > held
	check(hauls.call(flood) == 0 and stores.call(flood), "below the limit, the well's output goes into storage by itself")
	stock(flood, {"water": water_limit})
	check(not stores.call(flood), "at the limit, nothing more is stored: the well fills up and shows Output full")
	check(flood.apply({"cmd": "jobs", "action": "max_stock", "good": "water", "amount": 60})["ok"] and stores.call(flood), "the player can raise the limit")
	check(flood.apply({"cmd": "jobs", "action": "max_stock", "good": "water", "amount": -1})["ok"] and not flood.job_board.max_stock.has("water") and flood.job_board.effective_limit("water") == water_limit and not stores.call(flood), "and reset it to auto (the well stops again)")
	check(not flood.apply({"cmd": "jobs", "action": "max_stock", "good": "gold", "amount": 5})["ok"], "unknown goods are rejected")
	var room: int = flood.job_board.stock_room("planks")
	var planks_limit: int = flood.job_board.effective_limit("planks")
	check(room == planks_limit - int(flood.inventory.stock_snapshot()["planks"]) and planks_limit == int(Config.load_data()["jobs"]["min_stock"]["planks"]), "planks: room up to the auto limit of %d (%d)" % [planks_limit, room])

	# --- 4. Seventy minutes of the reference bot: nothing freezes, storage never jams full.
	var live := SimWorld.new()
	live.setup(Config.load_data(), 7)
	for i in range(3):
		live.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		live.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		live.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	var bot = Bot.new()
	var per_min := int(60.0 / live.fixed_step)
	var snapshots: Array = []
	var full_minutes := 0
	var unsupplied_by_minute: Array = []
	for minute in range(70):
		for i in range(per_min):
			bot.act(live)
			live.step()
			live.drain_events()
		if live.inventory.stock_total() >= live.inventory.storage_capacity:
			full_minutes += 1
		if minute >= 49:
			snapshots.append(live.inventory.stock_snapshot())
		var waiting := 0
		for id in live.housing.house_ids():
			if not live.housing.supplied(id):
				waiting += 1
		unsupplied_by_minute.append(waiting)
	var changed := false
	for s in snapshots:
		changed = changed or s != snapshots[0]
	check(changed, "minutes 50-70: the stock still changes (no frozen economy)")
	check(full_minutes <= 5, "storage is full in at most 5 of 70 minutes (%d)" % full_minutes)
	# Owner decision 2026-12-09 (M0-02): a day is 120 s, so minute 70 is a day boundary, where one
	# house that took a partial delivery is still waiting for its refill. The check now reads the last
	# five one-minute samples: all houses supplied in at least four of minutes 65-69, and at most one
	# house waiting at minute 70.
	var clean := 0
	for m in range(64, 69):
		if int(unsupplied_by_minute[m]) == 0:
			clean += 1
	check(clean >= 4, "minutes 65-69: every house is supplied in at least 4 of the 5 one-minute samples (%d: %s)" % [clean, str(unsupplied_by_minute.slice(64, 69))])
	check(int(unsupplied_by_minute[69]) <= 1, "after 70 minutes at most one house is waiting for a refill (%d of %d)" % [unsupplied_by_minute[69], live.housing.house_ids().size()])
	check(bot.report["settlers"] > 0.0 and bot.report["settlers"] < 22.0, "Settlers is reached by play, before the first winter ends (%.1f min)" % bot.report["settlers"])

	print("Economy audit: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)
