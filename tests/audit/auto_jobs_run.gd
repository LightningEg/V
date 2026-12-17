extends SceneTree
## Audit (logs/14): does a town with Automatic jobs ON reach Settlers when the player only builds?
## Headless: "$GODOT" --headless --path . --script res://tests/audit/auto_jobs_run.gd -- --minutes=60 [--variant=counts]
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Bot = preload("res://tests/audit/auto_jobs_bot.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var minutes := 60
	var variant := "auto"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			minutes = int(a.substr(10))
		if a.begins_with("--variant="):
			variant = a.substr(10)
	for sd in [1, 2, 3]:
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
		var steps := int(minutes * 60.0 / sim.fixed_step)
		var line := []
		for i in range(steps):
			bot.act(sim)
			sim.step()
			sim.drain_events()
			if i > 0 and i % int(600.0 / sim.fixed_step) == 0:
				var st: Dictionary = sim.inventory.stock_snapshot()
				line.append("t%d: ppl %d hs %d st %d own %d w%d s%d f%d" % [int(i * sim.fixed_step / 60), sim.workers.size(), sim.housing.house_ids().size(), sim.station_ids().size(), sim.settlement.owned.size(), int(st["wood"]), int(st["scrap"]), int(st["food"])])
		var wg := 0
		for k in sim.facts.gathered:
			wg += int(sim.facts.gathered[k])
		var jobs := {}
		for w in sim.workers:
			var j := "%s/%s/%s" % [w.role, w.state, w.wait_reason]
			jobs[j] = int(jobs.get(j, 0)) + 1
		print("SEED %d variant %s: settlers %s first_claim %s | people %d tier %s | hero gathered %d (after opening %d) workers %d | jobs %s | autostaff %s" % [sd, variant, str(bot.report["settlers"]), str(bot.report["first_claim"]), sim.workers.size(), sim.housing.settlement_tier, bot.hero_gathered, bot.hero_gathered_after_opening, wg, str(jobs), str(sim.autostaff.enabled)])
		for l in line:
			print("   ", l)
		var stk: Dictionary = sim.inventory.stock_snapshot()
		print("   stock ", stk, " avail wood ", sim.inventory.available("wood"), " scrap ", sim.inventory.available("scrap"), " cap ", sim.inventory.storage_capacity if "storage_capacity" in sim.inventory else "?")
		print("   plan_index %d log tail: %s" % [bot.plan_index, str(bot.log.slice(max(0, bot.log.size() - 4)))])
	quit(0)
