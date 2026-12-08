extends SceneTree
## Economy audit regressions (2026-12-08): the soft-locks found by running the reference bot
## for 120 simulated minutes, and the rules that remove them.
##  1. First winter: heating needs fuel before the Settlers tier exists -> the kiln is a start
##     building that Survivors may operate.
##  2. Tier pause trap: residents paused by missing supplies keep running the stations that
##     make what their own house is short of (recovery exemption), nothing else.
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
		for y in range(section.y * 8, section.y * 8 + 8):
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
	var farm := fake_station({"food": 2}, "settlers")
	var herb := fake_station({"medicine": 1}, "settlers")
	var smelter := fake_station({"metal": 1}, "engineers")
	check(tiers.housing.operating_tier(resident, farm) == "settlers", "supplied: the operating tier is the person's tier")
	tiers.housing.state_of(houses[0])["supplies"]["food"] = 0
	tiers.housing.refresh()
	check(resident.tier == "survivors" and resident.earned_tier == "settlers", "missing food pauses the tier (unchanged rule)")
	check(farm.eligible(tiers.housing.operating_tier(resident, farm)), "a paused Settler may still run the farm: it makes the food their house is missing")
	check(not herb.eligible(tiers.housing.operating_tier(resident, herb)), "a paused Settler may NOT run the herb garden: medicine does not fix their house")
	check(not smelter.eligible(tiers.housing.operating_tier(resident, smelter)), "the exemption never lifts anyone above their earned tier")
	var chain: Dictionary = tiers.housing.supply_chain(["tools"])
	check(chain.has("tools") and chain.has("metal") and chain.has("planks") and chain.has("fuel") and chain.has("scrap") and chain.has("wood") and not chain.has("medicine"), "the supply chain of tools is tools, metal, planks, scrap, fuel, wood")
	var other = tiers.workers[tiers.housing.residents_of(houses[1])[0]]
	check(other.tier == "settlers" and tiers.housing.operating_tier(other, herb) == "settlers", "a resident of a supplied house is unaffected")

	# --- 3. Stock limits stop station output from flooding storage.
	var flood := make(503)
	stock(flood, {"wood": 40, "scrap": 40})
	var well_id := build(flood, "well")
	var well = flood.stations[well_id]
	check(int(flood.job_board.max_stock.get("water", -1)) == 20, "data default: stations store water only up to 20")
	well.output["water"] = well.output_capacity
	var hauls := func(sim: SimWorld) -> int:
		var count := 0
		for job in sim.job_board.transport_jobs():
			if str(job["id"]).begins_with("out:%s:water" % well_id):
				count += int(job["qty"])
		return count
	check(hauls.call(flood) > 0, "below the limit, the well's output is hauled to storage")
	stock(flood, {"water": 20})
	check(hauls.call(flood) == 0, "at the limit, nothing more is hauled: the well fills up and shows Output full")
	check(flood.apply({"cmd": "jobs", "action": "max_stock", "good": "water", "amount": 60})["ok"] and hauls.call(flood) > 0, "the player can raise the limit")
	check(flood.apply({"cmd": "jobs", "action": "max_stock", "good": "water", "amount": -1})["ok"] and not flood.job_board.max_stock.has("water"), "and remove it")
	check(not flood.apply({"cmd": "jobs", "action": "max_stock", "good": "gold", "amount": 5})["ok"], "unknown goods are rejected")
	var room: int = flood.job_board.stock_room("planks")
	check(room == 30, "planks: room up to the limit of 30 (%d)" % room)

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
	for minute in range(70):
		for i in range(per_min):
			bot.act(live)
			live.step()
			live.drain_events()
		if live.inventory.stock_total() >= live.inventory.storage_capacity:
			full_minutes += 1
		if minute >= 49:
			snapshots.append(live.inventory.stock_snapshot())
	var changed := false
	for s in snapshots:
		changed = changed or s != snapshots[0]
	check(changed, "minutes 50-70: the stock still changes (no frozen economy)")
	check(full_minutes <= 5, "storage is full in at most 5 of 70 minutes (%d)" % full_minutes)
	var supplied := 0
	for id in live.housing.house_ids():
		if live.housing.supplied(id):
			supplied += 1
	check(supplied == live.housing.house_ids().size(), "after 70 minutes every house is supplied (%d/%d)" % [supplied, live.housing.house_ids().size()])
	check(bot.report["settlers"] > 0.0 and bot.report["settlers"] < 22.0, "Settlers is reached by play, before the first winter ends (%.1f min)" % bot.report["settlers"])

	print("Economy audit: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)
