extends SceneTree
## Phase 2 M7: runs the reference bot headless and prints the baseline report. Targets are
## measurements, not gates; this script only fails on engine errors or when the bot does not
## reach Settlers within the acceptance window (15-25 simulated minutes).
## Report mode: --seed=1,2,3 [--minutes=N] [--mode=legacy|counts|balance|trade]
##   [--counts-plan=house_first|legacy_order] (default house_first; legacy_order is the M1-13 build order,
##   claim before the first house, so the old plan can be measured on the current sim).
##   [--orders | --orders=climb] trade mode that also accepts village orders and learns skills: levels, gifts and skills over time.
##   Plain: always the cheapest open skill; climb: the highest open row first, so steel and furniture get used.
## Stage 3 (M5-09): every report ends with an "Engineers summary" block: the Engineers minute, the first
## route minute, idle per job and coins (the targets: route by minute 40, Engineers in 60-100 min; a miss is
## reported for the owner, not retuned). Example: --seed=1,2,3 --minutes=120 --mode=trade
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var minutes := 30
	var seed_value := -1
	var seeds: Array = []
	var mode := "legacy"
	var counts_plan := "house_first"
	var orders := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			minutes = int(a.substr(10))
		if a.begins_with("--seed="):
			for part in a.substr(7).split(","):
				seeds.append(int(part))
			seed_value = int(seeds[0])
		if a.begins_with("--mode="):
			mode = a.substr(7)
		if a.begins_with("--counts-plan="):
			counts_plan = a.substr(14)
		if a in ["--orders", "--orders=climb"]:
			orders = a.trim_prefix("--")
	if not Bot.MODES.has(mode):
		printerr("FAIL: unknown --mode=%s (legacy|counts|balance|trade)" % mode)
		quit(1)
		return
	if not Bot.COUNTS_PLANS.has(counts_plan):
		printerr("FAIL: unknown --counts-plan=%s (house_first|legacy_order)" % counts_plan)
		quit(1)
		return
	if seed_value < 0:
		# Gate mode: Settlers must land in 15-25 min for the median of three seeds.
		var times: Array = []
		for sd in [1, 2, 3]:
			times.append(_settlers_time(sd, 30))
		times.sort()
		var median: float = times[1]
		print("Settlers minutes for seeds 1-3 (sorted): %s, median %.1f" % [str(times), median])
		var good: bool = times[0] >= 0.0 and median >= 15.0 and median <= 25.0
		if not good:
			printerr("FAIL: reference bot Settlers median outside 15-25 min")
		print("M7 reference bot: %d/1 checks passed" % (1 if good else 0))
		quit(0 if good else 1)
		return
	var all_ok := true
	for sd in seeds:
		all_ok = _report(int(sd), minutes, mode, counts_plan, orders) and all_ok
	quit(0 if all_ok else 1)

## Stage 1: one seed, one mode; checkpoints every 30 simulated minutes (bot.snapshot).
func _report(seed_value: int, minutes: int, mode: String, counts_plan: String = "house_first", orders: String = "") -> bool:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	# The three fixed resource clusters of the default map (mirrors bootstrap_world.gd).
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	var bot = Bot.new()
	bot.mode = mode
	bot.counts_plan = counts_plan
	if orders != "":
		bot.mode = "trade"
		bot.orders = Bot.Orders.new(bot)
		bot.orders.climb = orders == "orders=climb"
	var steps := int(minutes * 60.0 / sim.fixed_step)
	var samples: Array = []
	var checkpoints: Array = []
	for i in range(steps):
		bot.act(sim)
		sim.step()
		sim.drain_events()
		if i % int(600.0 / sim.fixed_step) == 0 and i > 0:
			samples.append(_sample(sim, bot))
		if (i + 1) % roundi(1800.0 / sim.fixed_step) == 0:
			checkpoints.append(Bot.snapshot_text(bot.snapshot(sim)))
			if orders != "":
				print("seed %d orders and skills: %s" % [seed_value, bot.orders.text(sim)])
	print("=== Reference bot report: seed %d, mode %s, counts plan %s, %d simulated minutes ===" % [seed_value, mode, counts_plan, minutes])
	for key in ["first_station", "first_claim", "settlers", "first_route", "engineers"]:
		var v = bot.report[key]
		print("%s: %s" % [key, "%.1f min" % v if v >= 0 else "not reached"])
	print("people: %d, houses: %d, stations: %d, tier: %s" % [sim.workers.size(), sim.housing.house_ids().size(), sim.station_ids().size(), sim.housing.settlement_tier])
	for line in bot.log:
		print("  ", line)
	if orders != "":
		print("levels reached (min): %s" % str(bot.orders.levels))
		print("skills learned: %s" % str(bot.orders.learned))
		print("orders finished: %s (given by the hero %d times)" % [str(bot.orders.orders), bot.orders.hero_given])
		print("waiting for a skill (5 s each): %s" % str(bot.orders.waits))
	var worker_gathered := 0
	for k in sim.facts.gathered:
		worker_gathered += int(sim.facts.gathered[k])
	var total: int = worker_gathered + int(bot.hero_gathered)
	print("carry share: hero %d / workers %d (hero %d%%)" % [bot.hero_gathered, worker_gathered, 100 * bot.hero_gathered / maxi(1, total)])
	print("checkpoints (every 30 min):")
	for line in checkpoints:
		print("  ", line)
	var last: Dictionary = bot.snapshot(sim)
	print("final: ", Bot.snapshot_text(last))
	print("idle (people-weighted, last in-game day): %d%%; whole run: %d%%" % [roundi(float(last["idle"]) * 100.0), roundi(float(last["idle_run"]) * 100.0)])
	print("idle per job (last in-game day):")
	for job in last["idle_by_job"]:
		var row: Dictionary = last["idle_by_job"][job]
		print("  %s x%d idle %d%% (top: %s)" % [job, int(row["people"]), roundi(float(row["idle"]) * 100.0), row["why"]])
	print("idle per job (whole run, Maker at a station that makes nothing = idle):")
	for job in last["idle_by_job_run"]:
		var run_row: Dictionary = last["idle_by_job_run"][job]
		print("  %s idle %d%% over %.0f person-min" % [job, roundi(float(run_row["idle"]) * 100.0), float(run_row["person_minutes"])])
	print("route refusals: %d" % int(last["route_refusals"]))
	print("route_report: %s" % str(last["route"]))
	print("commands: %s" % str(bot.sent))
	for s in samples:
		print(s)
	print("roles (working / walking / idle):")
	for r in sim.facts.role_rows():
		print("  %s x%d  %d%% / %d%% / %d%%" % [r["role"], r["count"], roundi(r["working"] * 100.0), roundi(r["walking"] * 100.0), roundi(r["idle"] * 100.0)])
	print("fields:")
	for f in sim.facts.field_rows():
		print("  %s %d/%d" % [f["id"], f["left"], f["max"]])
	print("houses:")
	for h in sim.housing.house_ids():
		print("  %s residents %d supplied %s buffer %d" % [h, sim.housing.residents_of(h).size(), sim.housing.supplied(h), sim.housing.supply_total(h)])
	print("stations:")
	for r in sim.facts.station_rows():
		var parts: Array = []
		for k in r["shares"]:
			if float(r["shares"][k]) >= 0.005:
				parts.append("%s %d%%" % [k, roundi(float(r["shares"][k]) * 100.0)])
		print("  %s %s: %s" % [r["kind"], r["recipe"], ", ".join(parts)])
	_engineers_summary(seed_value, sim, bot, last)
	var ok: bool = bot.report["settlers"] >= 0.0 and bot.report["settlers"] <= 25.0 and bot.report["settlers"] >= 15.0
	print("settlers window 15-25 min: %s" % ("OK" if ok else "OUTSIDE"))
	if not ok:
		printerr("FAIL: reference bot Settlers time outside 15-25 min")
	print("M7 reference bot: %d/1 checks passed" % (1 if ok else 0))
	return ok
## Stage 3 (M5-09): the numbers the 120-minute report must print, together, with the targets beside them.
func _engineers_summary(seed_value: int, sim, bot, last: Dictionary) -> void:
	var eng: float = float(bot.report["engineers"])
	var route: float = float(bot.report["first_route"])
	print("--- Engineers summary (seed %d, mode %s) ---" % [seed_value, bot.mode])
	print("engineers: %s (target 60-100 min: %s)" % ["%.1f min" % eng if eng >= 0.0 else "not reached", "met" if eng >= 60.0 and eng <= 100.0 else "MISSED"])
	print("first route: %s (target by minute 40: %s)" % ["%.1f min" % route if route >= 0.0 else "none", "met" if route >= 0.0 and route <= 40.0 else "MISSED"])
	print("settlers %s · L2 house supplied %s · second route %s (%s) · clearing %s" % [Bot.minute_text(float(bot.report["settlers"])), Bot.minute_text(float(bot.report["l2_house"])), Bot.minute_text(float(bot.report["second_route"])), bot.sell_village if bot.sell_village != "" else "-", Bot.minute_text(float(bot.report["clearing"]))])
	print("road: %s (changes %d)" % [bot.road if bot.road != "" else "-", bot.road_changes])
	print("coins: %d · trades %d · ambitions paid %s" % [int(sim.neighbors.coins), int(sim.neighbors.trades), str(last.get("ambitions_done", []))])
	print("route_report: tools %s · selling %s" % [str(last["route"]), str(last.get("sell_route", {}))])
	var parts: Array = []
	for job in last["idle_by_job_run"]:
		parts.append("%s %d%%" % [job, roundi(float(last["idle_by_job_run"][job]["idle"]) * 100.0)])
	print("idle per job (whole run): %s" % (", ".join(parts) if not parts.is_empty() else "-"))
	var day_parts: Array = []
	for job in last["idle_by_job"]:
		day_parts.append("%s x%d %d%%" % [job, int(last["idle_by_job"][job]["people"]), roundi(float(last["idle_by_job"][job]["idle"]) * 100.0)])
	print("idle per job (last in-game day): %s" % (", ".join(day_parts) if not day_parts.is_empty() else "-"))

func _sample(sim, bot) -> String:
	return "t=%2d min  stock %s  people %d  tier %s" % [roundi(sim.clock.seconds() / 60.0), sim.inventory.stock_snapshot(), sim.workers.size(), sim.housing.settlement_tier]

func _settlers_time(seed_value: int, minutes: int) -> float:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	var bot = Bot.new()
	for i in range(int(minutes * 60.0 / sim.fixed_step)):
		bot.act(sim)
		sim.step()
		sim.drain_events()
		if bot.report["settlers"] >= 0.0:
			break
	return bot.report["settlers"]
