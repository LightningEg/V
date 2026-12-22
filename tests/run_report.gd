extends SceneTree
## A whole run as the game starts it (attacks on, every building known), played by the reference bot: how the town
## grows, what attacks do, what stands and lies in storage every five minutes. A measurement, not a gate.
##   godot --headless --path . --script res://tests/run_report.gd -- seed=1 minutes=30 play=defend|trade|hero|nothing
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
const Orders = preload("res://scripts/tools/bot_orders.gd")
const Defence = preload("res://scripts/tools/bot_defence.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var asked := {"seed": "1", "minutes": "30", "play": "defend"}
	for arg in OS.get_cmdline_user_args():
		if "=" in arg:
			asked[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), int(asked["seed"]))
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	for b in sim.config["content"]["buildings"]["buildings"]:
		if bool(b.get("requires_blueprint", false)):
			sim.settlement.grant_blueprint(str(b["id"]))
	sim.raids.enable()
	var bot = Bot.new()
	bot.mode = "trade"
	bot.orders = Orders.new(bot)
	bot.defence = Defence.new(bot)
	bot.defence.spends = asked["play"] == "defend"
	bot.defence.pays = asked["play"] == "trade"
	bot.defence.fights = asked["play"] != "nothing"
	var knocked := 0
	var steps := int(float(asked["minutes"]) * 60.0 / sim.fixed_step)
	for i in steps:
		bot.act(sim)
		sim.step()
		for e in sim.drain_events():
			knocked += 1 if e["type"] == "hero_retreat" else 0
			if asked.has("log") and e["type"] in ["building_fell", "hq_fell", "band_came", "raid_started"]:
				print("  %.1f min %s %s" % [sim.clock.seconds() / 60.0, e["type"], str(e.get("kind", e.get("sides", e.get("points", ""))))])
		if (i + 1) % int(300.0 / sim.fixed_step) == 0:
			var kinds := {}
			for b in sim.settlement.buildings:
				kinds[b["kind"]] = int(kinds.get(b["kind"], 0)) + 1
			var stock: Dictionary = sim.inventory.stock_snapshot()
			var shown: Array = stock.keys().filter(func(g): return int(stock[g]) > 0).map(func(g): return "%s %d" % [g, int(stock[g])])
			var jobs := {}
			for w in sim.workers:
				jobs[w.requested_role] = int(jobs.get(w.requested_role, 0)) + 1
			var made := 0
			var used := 0
			var full := 0
			var idle := 0
			for sid in sim.stations:
				for good in sim.stations[sid].produced:
					made += int(sim.stations[sid].produced[good])
				for good in ["wood", "scrap", "food"]:
					used += int(sim.stations[sid].consumed.get(good, 0))
				full += 1 if sim.stations[sid].state == "working" else 0
				idle += 1
			for sid in sim.station_ids():
				var st = sim.stations[sid]
				var row: PackedStringArray = []
				for state in st.facts:
					if float(st.facts[state]) > 1.0:
						row.append("%s %d%%" % [state, roundi(100.0 * float(st.facts[state]) / maxf(1.0, (sim.clock.seconds())))])
				print("   ", sid, " limit ", sim.job_board.effective_limit(sim.job_board._product_of(st)), " have ", sim.inventory.stock_of(sim.job_board._product_of(st)), ": ", ", ".join(row))
			print("   jobs %s | made so far %d from %d raw | machines at work now %d of %d" % [str(jobs), made, used, full, idle])
			print("seed %s %2d min: people %d %s | coins %d | ammo %d | guards %d | bag+stock: %s (free %d) | %s" % [asked["seed"], roundi((i + 1) * sim.fixed_step / 60.0), sim.workers.size(), sim.housing.settlement_tier, int(sim.neighbors.coins), sim.strategy.ammo_total(), sim.guards.units.size(), ", ".join(PackedStringArray(shown)), sim.inventory.free_storage(), str(kinds)])
	print("seed %s attacks [minute, side, points, won, buildings lost, people gone]: %s · hero knocked out %d" % [asked["seed"], str(bot.defence.raids), knocked])
	if asked.has("log"):
		print("\n".join(PackedStringArray(bot.log)))
	print("seed %s coins spent on defence %s" % [asked["seed"], str(bot.defence.spent)])
	print("seed %s skills %s" % [asked["seed"], str(bot.orders.learned)])
	quit()
