extends SceneTree
## Audit probe: do machines of a late town wait for goods because nobody brings them, or because there are none?
## (owner, 2026-12-29: "In the end game a lot of stations stay waiting for materials / I think haulers might need a
## bump"). A town of about 24 lands and 70 buildings on level 4 with automatic jobs, no attacks.
## godot --headless --path . --script res://tests/audit/haul_probe.gd -- [--land=7] [--people=36] [--minutes=8] [--skill=0]
const Config = preload("res://scripts/core/balance_config.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Roles = preload("res://scripts/core/roles.gd")
const KINDS := ["house", "warehouse", "house", "sawmill", "farm", "house", "smelter", "well", "lumber_yard", "house", "workshop", "scrap_yard", "warehouse", "herb_garden", "kiln", "drop_point", "ammo_bench", "loom", "flax_field", "quarry"]

func _arg(name: String, usual: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return usual

func _init() -> void:
	var sim := SimWorld.new()
	var cfg: Dictionary = Config.load_data()
	for key in cfg["workers"]["hauler"]: # to try others: --carry= --speed= --stops=
		cfg["workers"]["hauler"][key] = float(_arg(key, str(cfg["workers"]["hauler"][key])))
	sim.setup(cfg, 41, int(_arg("land", "7")))
	sim.raids.enable()
	sim.raids.enabled = false
	sim.gear.picking = false
	var town = sim.settlement
	for s in Valley.all_sections():
		if Valley.depth(s) <= 2:
			town.revealed[s] = true
	while town.owned.size() < int(_arg("lands", "24")):
		var next: Array = Valley.all_sections().filter(func(s): return town.adjacent(s) and not town.nest_sections.has(s) and not town.village_sections.has(s))
		if next.is_empty():
			break
		next.sort_custom(func(a, b): return Valley.section_center(a).length() < Valley.section_center(b).length())
		town.owned[next[0]] = true
		if town.land.bonus_of(next[0]) != "":
			town.give_job(next[0], town.land.bonus_of(next[0]))
	town.revision += 1
	for kind in KINDS:
		town.grant_blueprint(kind)
	var i := 0
	var misses := 0
	sim.inventory.storage_capacity += 6000
	while town.buildings.size() < int(_arg("buildings", "70")) and misses < KINDS.size():
		for good in ["wood", "scrap", "planks", "metal", "bricks", "tools", "cloth"]:
			sim.inventory.receive_worker(good, 60)
		var kind: String = KINDS[i % KINDS.size()]
		var cell: Vector2i = town.nearest_valid_cell(kind, Valley.section_center(town.owned.keys()[i % town.owned.size()]))
		misses = 0 if cell.x > -999 and town.place(kind, cell, false) else misses + 1
		i += 1
	for b in town.buildings:
		b["level"] = mini(4, town.max_level(b["kind"]))
	sim.sync_stations()
	while sim.workers.size() < int(_arg("people", "36")) and sim.debug_admit_survivor() >= 0:
		pass
	sim.inventory.storage_capacity -= 6000
	for good in sim.inventory.stock_snapshot():
		sim.inventory._take(good, maxi(0, sim.inventory.stock_of(good) - 60))
	var level := int(_arg("skill", "0"))
	if level > 0:
		sim.skills.levels["w_haul"] = level
		sim.skills.renew() if sim.skills.has_method("renew") else null
	sim.autostaff.set_enabled(true)
	var steps := int(float(_arg("minutes", "8")) * 600.0)
	var sum := {"works": 0, "waits, goods in store": 0, "waits, on the way": 0, "waits, none in store": 0, "nobody": 0, "enough": 0, "full": 0}
	var none := {}
	var held := {}
	var trips := 0
	var carried := 0
	var room := 0
	var had := {}
	var crew := {"gatherer": 0, "hauler": 0, "maker": 0, "looks": 0, "idle": 0, "empty": 0, "full": 0}
	for n in steps:
		sim.step()
		for w in sim.workers: # a load is counted when it is picked up
			if Roles.job_of(w.requested_role) == "hauler":
				var was: int = had.get(w.recruit_id, 0)
				if w.cargo > was and was == 0:
					trips += 1
					carried += w.cargo
					room += w.cap
				had[w.recruit_id] = w.cargo
		if n < steps / 4 or n % 20 != 0:
			sim.drain_events() if n % 20 == 0 else null
			continue
		sim.drain_events()
		crew["looks"] += 1
		for w in sim.workers:
			var job: String = Roles.job_of(w.requested_role)
			if crew.has(job):
				crew[job] += 1
			if job == "hauler":
				crew["idle" if w.state in ["waiting", "going_home"] else ("empty" if w.cargo == 0 else "full")] += 1
		sim.job_board.begin_step()
		for sid in sim.stations:
			var st = sim.stations[sid]
			if st.recipe_in.is_empty() or st.paused:
				continue
			match st.state:
				"working": sum["works"] += 1
				"no_operator": sum["nobody"] += 1
				"stock_reached": sum["enough"] += 1
				"output_full": sum["full"] += 1
				"waiting_input":
					if sim.job_board.limit_reached(st):
						sum["enough"] += 1
						continue
					var lacks: Array = st.recipe_in.keys().filter(func(g): return int(st.input.get(g, 0)) < int(st.recipe_in[g]))
					if lacks.all(func(g): return sim.job_board.in_transit_to(g, "station", sid) > 0):
						sum["waits, on the way"] += 1
					elif lacks.all(func(g): return sim.job_board.in_transit_to(g, "station", sid) > 0 or sim.inventory.available(g) - sim.job_board.being_fetched(g) >= int(st.recipe_in[g])):
						sum["waits, goods in store"] += 1
						for g in lacks:
							if sim.job_board.in_transit_to(g, "station", sid) > 0:
								continue
							var asked: bool = sim.job_board.transport_jobs().any(func(j): return j["to"].get("id", "") == sid and j["good"] == g)
							var why := "%s %s: %s" % [st.kind, g, "asked for" if asked else "kept back"]
							held[why] = int(held.get(why, 0)) + 1
					else:
						sum["waits, none in store"] += 1
						for g in lacks:
							if sim.inventory.available(g) < int(st.recipe_in[g]):
								none[g] = int(none.get(g, 0)) + 1
		sim.job_board.end_step()
	var all: float = sum.values().reduce(func(a, b): return a + b, 0)
	var looks: float = crew["looks"]
	var hands: float = maxf(1.0, crew["hauler"])
	print("HAUL land %s, %d people, %d machines with input a look" % [_arg("land", "7"), sim.workers.size(), roundi(all / looks)])
	print("  machines: ", ", ".join(PackedStringArray(sum.keys().map(func(k): return "%s %.0f%%" % [k, 100.0 * sum[k] / all]))))
	print("  none in store of: ", none)
	var why: Array = held.keys()
	why.sort_custom(func(a, b): return held[a] > held[b])
	print("  in store, but: ", ", ".join(PackedStringArray(why.slice(0, 14).map(func(k): return "%s %d" % [k, held[k]]))))
	print("  people: %.1f Gatherers, %.1f Haulers, %.1f Makers; Haulers %.0f%% idle, %.0f%% on the way empty, %.0f%% with a load" % [crew["gatherer"] / looks, crew["hauler"] / looks, crew["maker"] / looks, 100.0 * crew["idle"] / hands, 100.0 * crew["empty"] / hands, 100.0 * crew["full"] / hands])
	print("  loads a minute %.1f, %.1f of %.1f taken" % [trips / float(_arg("minutes", "8")), carried / maxf(1, trips), room / maxf(1, trips)])
	print("  stock: ", sim.inventory.stock_snapshot())
	quit()
