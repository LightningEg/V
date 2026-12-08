extends SceneTree
## Phase 2 M7: runs the reference bot headless and prints the baseline report. Targets are
## measurements, not gates; this script only fails on engine errors or when the bot does not
## reach Settlers within the acceptance window (15-25 simulated minutes).
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var minutes := 30
	var seed_value := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			minutes = int(a.substr(10))
		if a.begins_with("--seed="):
			seed_value = int(a.substr(7))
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
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	# The three fixed resource clusters of the default map (mirrors bootstrap_world.gd).
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	var bot = Bot.new()
	var steps := int(minutes * 60.0 / sim.fixed_step)
	var samples: Array = []
	for i in range(steps):
		bot.act(sim)
		sim.step()
		sim.drain_events()
		if i % int(600.0 / sim.fixed_step) == 0 and i > 0:
			samples.append(_sample(sim, bot))
	print("=== Reference bot report: seed %d, %d simulated minutes ===" % [seed_value, minutes])
	for key in ["first_station", "first_claim", "settlers", "engineers"]:
		var v = bot.report[key]
		print("%s: %s" % [key, "%.1f min" % v if v >= 0 else "not reached"])
	print("people: %d, houses: %d, stations: %d, tier: %s" % [sim.workers.size(), sim.housing.house_ids().size(), sim.station_ids().size(), sim.housing.settlement_tier])
	for line in bot.log:
		print("  ", line)
	var worker_gathered := 0
	for k in sim.facts.gathered:
		worker_gathered += int(sim.facts.gathered[k])
	var total: int = worker_gathered + int(bot.hero_gathered)
	print("carry share: hero %d / workers %d (hero %d%%)" % [bot.hero_gathered, worker_gathered, 100 * bot.hero_gathered / maxi(1, total)])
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
	var ok: bool = bot.report["settlers"] >= 0.0 and bot.report["settlers"] <= 25.0 and bot.report["settlers"] >= 15.0
	print("settlers window 15-25 min: %s" % ("OK" if ok else "OUTSIDE"))
	if not ok:
		printerr("FAIL: reference bot Settlers time outside 15-25 min")
	print("M7 reference bot: %d/1 checks passed" % (1 if ok else 0))
	quit(0 if ok else 1)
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
