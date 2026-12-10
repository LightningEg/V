extends SceneTree
## M1-13 section acceptance: a scripted 30-minute run (sim only, seeds 1-3) whose only actions are job counts,
## Camp placements and the buildings houses and the sawmill need (with their land claims). The hero does the
## opening deposit and then gathers nothing. The Settlers minute is a MEASUREMENT recorded in
## logs/09_BOT_BASELINE.md; this script fails only on engine errors or if the hero gathers after the opening.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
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

func play(seed_value: int, minutes: int) -> Dictionary:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	var bot = Bot.new()
	bot.mode = "counts"
	for i in range(int(minutes * 60.0 / sim.fixed_step)):
		bot.act(sim)
		sim.step()
		sim.drain_events()
	var camps := 0
	for b in sim.settlement.buildings:
		if str(b["kind"]) == "camp":
			camps += 1
	var worker_gathered := 0
	for k in sim.facts.gathered:
		worker_gathered += int(sim.facts.gathered[k])
	return {"settlers": float(bot.report["settlers"]), "first_claim": float(bot.report["first_claim"]), "hero_after": int(bot.hero_gathered_after_opening), "hero": int(bot.hero_gathered), "workers": worker_gathered, "camps": camps, "people": sim.workers.size(), "houses": sim.housing.house_ids().size(), "stations": sim.station_ids().size(), "tier": sim.housing.settlement_tier, "jobs": sim.job_counts(), "idle": sim.jobs_activity(), "stock": sim.inventory.stock_snapshot(), "free_storage": sim.inventory.free_storage()}

func _run() -> void:
	var times: Array = []
	for seed_value in [1, 2, 3]:
		var r := play(seed_value, 30)
		times.append(r["settlers"])
		print("seed %d: Settlers %s min · first claim %.1f · people %d · houses %d · stations %d · camps %d · tier %s" % [seed_value, ("%.1f" % r["settlers"]) if r["settlers"] >= 0.0 else "not reached", r["first_claim"], r["people"], r["houses"], r["stations"], r["camps"], r["tier"]])
		print("  carry: hero %d (after the opening: %d) / workers %d · jobs %s" % [r["hero"], r["hero_after"], r["workers"], str(r["jobs"])])
		print("  stock: %s · free storage: %d" % [str(r["stock"]), r["free_storage"]])
		check(r["hero_after"] == 0, "seed %d: the hero gathers nothing after the opening deposit (%d)" % [seed_value, r["hero_after"]])
	times.sort()
	var median: float = times[1]
	print("Settlers minutes for seeds 1-3 (sorted): %s, median %s" % [str(times), ("%.1f" % median) if median >= 0.0 else "not reached"])
	print("section acceptance (Settlers within 30 min on the median seed): %s" % ("MET" if median >= 0.0 and median <= 30.0 else "NOT MET (recorded, not retuned)"))
	print("R1 M1 counts-only run: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)
