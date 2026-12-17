extends SceneTree
## Audit (logs/14): does a town reach Settlers when the player only builds and sets job counts?
## Headless: "$GODOT" --headless --path . --script res://tests/audit/auto_jobs_run.gd -- --minutes=40 [--variant=counts|auto] [--seeds=1,2,3]
##   [--counts-plan=house_first|legacy_order] (default house_first; legacy_order is the M1-13 build order,
##   claim before the first house, to measure the old plan on the current sim)
## variant auto: Automatic jobs ON (the town reruns Balance for me on every change); counts: the reference
## bot's job-count player. Both build PLAN_COUNTS and the hero only does the opening deposit.
## Prints per seed: first claim, Settlers, people at 25 min, idle % per job (people-weighted share of
## waiting in sim.jobs_activity, sampled once a day), hero carry % (hero gathered / all gathered) and end stock.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Bot = preload("res://tests/audit/auto_jobs_bot.gd")
const RefBot = preload("res://scripts/tools/reference_bot.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var minutes := 60
	var variant := "auto"
	var seeds := [1, 2, 3]
	var counts_plan := "house_first"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			minutes = int(a.substr(10))
		if a.begins_with("--variant="):
			variant = a.substr(10)
		if a.begins_with("--seeds="):
			seeds = Array(a.substr(8).split(",")).map(func(s): return int(s))
		if a.begins_with("--counts-plan="):
			counts_plan = a.substr(14)
	if not RefBot.COUNTS_PLANS.has(counts_plan):
		printerr("FAIL: unknown --counts-plan=%s (house_first|legacy_order)" % counts_plan)
		quit(1)
		return
	var table: Array = []
	for sd in seeds:
		var sim := SimWorld.new()
		sim.setup(Config.load_data(), sd)
		for i in range(3):
			sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
			sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
			sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
		var bot
		if variant == "auto":
			sim.autostaff.set_enabled(true)
			bot = Bot.new()
			bot.mode = "counts"
		else:
			bot = load("res://scripts/tools/reference_bot.gd").new()
			bot.mode = "counts"
		bot.counts_plan = counts_plan
		var steps := int(minutes * 60.0 / sim.fixed_step)
		var day_steps := int(float(sim.config["clock"]["day_seconds"]) / sim.fixed_step)
		var line := []
		var people_25 := -1
		var waited := {}
		var counted := {}
		for i in range(steps):
			bot.act(sim)
			sim.step()
			sim.drain_events()
			if i > 0 and i % day_steps == 0:
				var activity: Dictionary = sim.jobs_activity()
				for job in activity:
					var heads: int = int(activity[job]["people"])
					if heads > 0:
						waited[job] = float(waited.get(job, 0.0)) + float(activity[job]["waiting"]) * heads
						counted[job] = int(counted.get(job, 0)) + heads
			if i == int(25.0 * 60.0 / sim.fixed_step):
				people_25 = sim.workers.size()
			if i > 0 and i % int(300.0 / sim.fixed_step) == 0:
				var st: Dictionary = sim.inventory.stock_snapshot()
				var jc: Dictionary = sim.job_counts()
				line.append("t%d: ppl %d (g%d h%d m%d u%d) hs %d st %d own %d | w%d s%d f%d pl%d wa%d fu%d | used %d/%d" % [int(i * sim.fixed_step / 60), sim.workers.size(), jc["gatherer"], jc["hauler"], jc["maker"], jc["unassigned"], sim.housing.house_ids().size(), sim.station_ids().size(), sim.settlement.owned.size(), int(st["wood"]), int(st["scrap"]), int(st["food"]), int(st["planks"]), int(st["water"]), int(st["fuel"]), sim.inventory.stock_total(), sim.inventory.storage_capacity])
		var wg := 0
		for k in sim.facts.gathered:
			wg += int(sim.facts.gathered[k])
		var carry := 100.0 * float(bot.hero_gathered) / float(maxi(1, bot.hero_gathered + wg))
		var idle: PackedStringArray = []
		for job in ["gatherer", "hauler", "maker", "unassigned"]:
			if int(counted.get(job, 0)) > 0:
				idle.append("%s %d%%" % [job, roundi(100.0 * float(waited[job]) / float(counted[job]))])
		var jobs := {}
		for w in sim.workers:
			var j := "%s/%s/%s" % [w.role, w.state, w.wait_reason]
			jobs[j] = int(jobs.get(j, 0)) + 1
		print("SEED %d variant %s plan %s: settlers %s first_claim %s | people %d (at 25 min %d) tier %s | hero gathered %d workers %d (hero carry %.0f%%) | idle %s | autostaff %s balances %d" % [sd, variant, counts_plan, _min(bot.report["settlers"]), _min(bot.report["first_claim"]), sim.workers.size(), people_25, sim.housing.settlement_tier, bot.hero_gathered, wg, carry, ", ".join(idle), str(sim.autostaff.enabled), sim.autostaff.balances])
		print("   jobs ", jobs)
		for l in line:
			print("   ", l)
		var stk: Dictionary = sim.inventory.stock_snapshot()
		var nonzero := {}
		for g in stk:
			if int(stk[g]) > 0:
				nonzero[g] = int(stk[g])
		print("   end stock ", nonzero, " · avail wood ", sim.inventory.available("wood"), " scrap ", sim.inventory.available("scrap"), " · storage ", sim.inventory.stock_total(), "/", sim.inventory.storage_capacity)
		print("   plan_index %d log tail: %s" % [bot.plan_index, str(bot.log.slice(max(0, bot.log.size() - 4)))])
		table.append("| %s %s | %d | %s | %s | %d | %s | %.0f%% | %s |" % [variant, counts_plan, sd, _min(bot.report["first_claim"]), _min(bot.report["settlers"]), people_25, ", ".join(idle), carry, str(nonzero)])
	print("| bot | seed | first claim | Settlers | people @25 | idle % per job | hero carry | end stock |")
	for row in table:
		print(row)
	quit(0)

func _min(value) -> String:
	return "never" if float(value) < 0.0 else "%.1f" % float(value)
