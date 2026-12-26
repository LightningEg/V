extends "res://tests/lines_tests.gd"
## Steady supply (owner, 2026-12-23: "you start your own scrap machine that produces a steady stream so that you don't
## have to depend on gathering. Same with food, same with wood. It wouldn't need an input"): every building that gives a
## raw good needs no goods and nobody there, from level 1. Desktop / headless.
const BEFORE := "res://tests/fixtures/supply_before.save"
const Content := preload("res://scripts/core/content.gd")
const Info := preload("res://scripts/ui/building_info.gd")
const Map := preload("res://scripts/core/production_map.gd")
const Card := preload("res://scripts/ui/card_data.gd")
const RAW_KINDS := {"lumber_yard": "wood", "scrap_yard": "scrap", "farm": "food", "well": "water", "quarry": "stone", "flax_field": "flax"}

func _run() -> void:
	_rates()
	_own_land()
	_nobody_sent()
	_stops()
	_keeps_all()
	_prices()
	_sawmill()
	_words()
	await _old_farm()
	await _pages()
	print("Steady supply: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## What a machine makes in five minutes, all that is made being carried off at once.
func made_in(sim, line, seconds: float = 300.0) -> int:
	var good := str(line.recipe_out.keys()[0])
	var before := int(line.produced.get(good, 0))
	for i in roundi(seconds / 0.1):
		line.output[good] = 0
		line.step(0.1, 0.0, 0.0, sim.run_factor(line))
	return int(line.produced.get(good, 0)) - before

func _rates() -> void:
	for kind in RAW_KINDS:
		var t := raw_town(kind)
		var sim = t[0]
		var line = sim.stations[t[1]]
		var good: String = RAW_KINDS[kind]
		var alone: Array = Content.recipe(sim.config["content"], line.recipe_id)["alone"]
		check(line.recipe_out.has(good) and line.recipe_in.is_empty() and sim.places(t[1]) == 0, "%s gives %s from nothing, with nobody" % [kind, good])
		check(alone.size() == 5 and range(4).all(func(i): return float(alone[i]) < float(alone[i + 1])), "%s: every level gives more" % kind)
		var right := true
		for level in [1, 2, 3, 4, 5]:
			t[2]["level"] = level
			sim.sync_stations()
			var want: float = float(alone[level - 1]) * 300.0 / line.batch_seconds() * float(line.recipe_out[good]) * sim.run_factor(line)
			var got := made_in(sim, line)
			right = right and absf(float(got) - want) <= 2.0
			if absf(float(got) - want) > 2.0:
				print("  ", kind, " level ", level, " made ", got, " not ", want)
		check(right, "%s: what it makes at levels 1 to 5 is what the data says" % kind)
	for good in ["wood", "scrap", "food"]:
		var r := Content.recipe(Config.load_data()["content"], {"wood": "wood_yard", "scrap": "scrap_yard", "food": "food_farm"}[good])
		# Owner, 2026-12-26: "bump the numbers of scrap yard and lumber yards they are very slow".
		var want: Array = [6.0, 60.0] if good == "food" else [12.0, 96.0]
		check(is_equal_approx(Info.alone_per_minute(r, 1), want[0]) and is_equal_approx(Info.alone_per_minute(r, 5), want[1]), "%s: %d a minute at level 1, %d at level 5" % [good, want[0], want[1]])

## All nine sections owned: a Farm stands on farm land only.
func all_land() -> SimWorld:
	var sim := quiet()
	for x in 3:
		for y in 3:
			sim.settlement.owned[Vector2i(x, y)] = true
	return sim

func raw_town(kind: String) -> Array:
	var sim := all_land()
	sim.settlement.grant_blueprint(kind)
	var b := built(sim, kind, Vector3(-8, 0, 20))
	return [sim, sim.station_id(kind, b["anchor"]), b]

func _own_land() -> void:
	for row in [["lumber_yard", "forest"], ["scrap_yard", "scrap"], ["farm", "farm"]]:
		var sim := quiet()
		var land = sim.land
		var home := Vector2i(-1, -1)
		var other := Vector2i(-1, -1)
		for x in 3:
			for y in 3:
				var cell := Vector2i(x, y) * sim.settlement.SECTION + Vector2i(2, 2)
				if land.at_home(row[0], sim.settlement.section_of(cell)):
					home = cell
				else:
					other = cell
		check(home.x >= 0 and other.x >= 0, "%s: there is land it likes and other land" % row[0])
		var there: float = land.work_factor(row[0], home) / maxf(0.01, land.work_factor("ammo_bench" if row[1] != "scrap" else "sawmill", home))
		check(is_equal_approx(land.home_work(row[0]), 1.5) and there >= 1.45, "%s works half as fast again on %s land (%.2f)" % [row[0], row[1], there])
		check(land.work_factor(row[0], home) > land.work_factor(row[0], other), "and not elsewhere")

func _nobody_sent() -> void:
	var sim := all_land()
	for kind in RAW_KINDS:
		sim.settlement.grant_blueprint(kind)
		built(sim, kind, Vector3(8, 0, 12))
	for i in 6 - sim.workers.size():
		sim.add_worker(sim.workers.size())
	sim.sync_stations()
	check(int(sim.job_capacity()["maker"]["stations"]) == 0, "machines that need nobody count no places")
	check(sim.jobs_snapshot()["pin_targets"].all(func(id): return not sim.stations.has(id)), "nobody can be given one as a workplace")
	var well: String = sim.machine_ids().filter(func(id): return id.begins_with("well"))[0]
	var no: Dictionary = sim.apply({"cmd": "jobs", "action": "workplace", "id": sim.workers[0].recruit_id, "target": well})
	check(not no["ok"] and str(no["reason"]) != "", "and the refusal says so: %s" % no["reason"])
	no = sim.apply({"cmd": "jobs", "action": "staff", "target": well, "delta": 1})
	check(not no["ok"] and "by itself" in str(no["reason"]), "nor sent there from its card: %s" % no["reason"])
	for w in sim.workers:
		w.request_role("maker")
	var went := false
	for i in 900:
		sim.step()
		went = went or sim.workers.any(func(w): return w.job.get("type", "") == "operate")
	check(not went, "no Maker ever goes there by himself")
	var moved: int = sim.stations.values().reduce(func(sum, st): return sum + int(st.produced.values().reduce(func(a, b): return a + b, 0)), 0)
	check(moved > 5, "and still they work (%d)" % moved)
	check(sim.stations.values().all(func(st): return st.state not in ["no_operator", "waiting_input"]), "none of them waits for anybody or anything")
	# The hero may stand there: nothing breaks.
	sim.hero.teleport(sim.stations[well].point)
	for i in 50:
		sim.step()
	check(sim.stations[well].state in ["working", "stock_reached", "output_full"], "the hero beside it changes nothing for the worse")
	# With yards, fewer have to gather; without, more.
	check(sim.made_alone("wood") >= 24.0 and sim.made_alone("scrap") >= 24.0, "a level 1 yard gives 24 a day")
	for id in sim.machine_ids():
		if id.begins_with("lumber_yard"):
			sim.apply({"cmd": "jobs", "action": "line", "station": id, "off": true})
	check(sim.made_alone("wood") == 0.0, "one that is switched off gives nothing")

func _stops() -> void:
	var t := town_with("scrap_yard", 5)
	var sim = t[0]
	var line = sim.stations[t[1]]
	var board = sim.job_board
	for good in ["wood", "scrap", "food", "planks", "metal", "steel", "tools", "cloth", "clothes", "components", "medicine", "bricks", "fuel"]:
		var have: int = sim.inventory.available(good)
		if have > 0:
			sim.inventory.transact({good: have}, {})
	sim.inventory.set_holder_capacity("hq", 400)
	var most: int = board.effective_limit("scrap")
	check(most > 0 and most < 200, "a yard has an amount to stop at (%d of 400)" % most)
	check(not board.limit_reached(line), "with an empty store it works")
	sim.inventory.receive_worker("scrap", most, "hq")
	check(board.limit_reached(line), "at its share of storage it rests")
	sim.inventory.transact({"scrap": 10}, {})
	check(not board.limit_reached(line), "and goes on when some is used")
	# The other raw goods lie to the roof: it leaves room for planks and the like.
	sim.inventory.receive_worker("wood", 130, "hq")
	sim.inventory.receive_worker("food", 100, "hq")
	check(sim.inventory.free_storage() > 0 and board.limit_reached(line), "raw goods together never fill the store")
	check(Map.crowded(sim, line), "and it is told apart from having enough")
	# Next to none of it: it goes on.
	sim.inventory.transact({"scrap": maxi(0, sim.inventory.available("scrap") - 2)}, {})
	check(not board.limit_reached(line), "with next to no scrap it works all the same")

## "All", or a high amount of the player's own: it may fill its good up, never the whole store. An older save can hold
## "All" for water too, and a Well needs nobody now.
func _keeps_all() -> void:
	for row in [["scrap_yard", "scrap", -2], ["scrap_yard", "scrap", 395], ["well", "water", -2]]:
		var t := town_with(row[0], 5)
		var sim = t[0]
		var line = sim.stations[t[1]]
		for good in sim.inventory.stock_snapshot():
			sim.inventory._take(good, 100000)
		sim.inventory.set_holder_capacity("hq", 400)
		sim.apply({"cmd": "jobs", "action": "max_stock", "good": row[1], "amount": row[2]})
		for w in sim.workers:
			w.health_status = "injured" # only the machine brings anything
		for i in 6000:
			sim.tick_stations(0.1)
		var free: int = sim.inventory.free_storage()
		check(sim.inventory.stock_of(row[1]) > 200 and free > 0 and free >= sim.job_board.raw_most("free") - 30, "%s keeps %s: %d in store, %d still free" % [row[0], "all" if row[2] < 0 else str(row[2]), sim.inventory.stock_of(row[1]), free])
		check(line.state == "stock_reached" and Map.crowded(sim, line) and Card.stands_still(sim, line).begins_with("Storage keeps room"), "and its card says why it rests")
	# Stone, flax and water stop at the same free part, below their own amount, but never when there is next to none.
	for row in [["quarry", "stone"], ["flax_field", "flax"], ["well", "water"]]:
		var t := raw_town(row[0])
		var sim = t[0]
		var line = sim.stations[t[1]]
		for good in sim.inventory.stock_snapshot():
			sim.inventory._take(good, 100000)
		sim.inventory.set_holder_capacity("hq", 400)
		sim.inventory.receive_worker("planks", 330, "hq")
		var few: bool = not sim.job_board.limit_reached(line)
		sim.inventory.receive_worker(row[1], sim.job_board.FEW, "hq")
		check(few and sim.job_board.stock_room(row[1]) > 0 and sim.job_board.limit_reached(line), "a nearly full store: the %s brings a few %s and rests" % [row[0], row[1]])

func _prices() -> void:
	var cfg := Config.load_data()
	var content: Dictionary = cfg["content"]
	var yard: Dictionary = Content.building(content, "scrap_yard")
	var lumber: Dictionary = Content.building(content, "lumber_yard")
	check(not yard["levels"][0]["cost"].has("scrap") and not yard["levels"][1]["cost"].has("scrap"), "a Scrap Yard never costs scrap: nobody is stuck without")
	check(not lumber["levels"][0]["cost"].has("wood") and not lumber["levels"][1]["cost"].has("wood"), "a Lumber Yard never costs wood")
	check(yard["levels"].size() == 5 and lumber["levels"].size() == 5 and [yard, lumber].all(func(b): return b["size"].all(func(v): return int(v) == 2)), "five levels, four cells")
	# A town with not one piece of scrap: Sawmill standing, people gather wood, planks come, the yard stands.
	var sim := SimWorld.new()
	sim.setup(cfg, 5)
	sim.settlement.grant_blueprint("scrap_yard")
	var scrap: int = sim.inventory.available("scrap")
	if scrap > 0:
		sim.inventory.transact({"scrap": scrap}, {})
	for good in yard["levels"][0]["cost"]:
		sim.inventory.receive_worker(good, int(yard["levels"][0]["cost"][good]) + int(sim.inventory.reserves.get(good, 0)), "hq")
	check(not built(sim, "scrap_yard", Vector3(8, 0, 12)).is_empty() and sim.inventory.available("scrap") == 0, "with no scrap at all it can be built")
	# Fewer planks for levels 2 and 3, never fewer than 2.
	var fine := true
	for b in content["buildings"]["buildings"]:
		for i in mini(3, b["levels"].size()):
			var planks := int(b["levels"][i].get("cost", {}).get("planks", 2))
			fine = fine and planks >= 2
	check(fine, "no level costs less than 2 planks where it costs planks")

func _sawmill() -> void:
	var t := town_with("sawmill", 1)
	var sim = t[0]
	var line = sim.stations[t[1]]
	check(line.recipe_in == {"wood": 3} and int(line.recipe_out["planks"]) == 2 and is_equal_approx(line.batch_seconds(), 12.0), "3 wood make 2 planks in 12 seconds")
	check(is_equal_approx(line.base_auto, 0.5) and is_equal_approx(line.own_rate(), 0.5) and line.spots > 0, "a level 1 Sawmill runs by itself at half speed, people make it faster")
	line.accept_input("wood", 6)
	for i in 250:
		line.step(0.1, 0.0, 0.0, 1.0)
	check(int(line.produced.get("planks", 0)) == 2, "with nobody there: 2 planks in 25 seconds")
	sim.skills.perks["m_early"] = true
	sim.skills._apply()
	sim.sync_stations()
	check(line.own_rate() > 0.5, "Self-starters still helps it (%.2f)" % line.own_rate())

func _words() -> void:
	var content: Dictionary = Config.load_data()["content"]
	check(Info.rate_line(content, "lumber_yard") == "12 wood a minute, on its own", "the build page: %s" % Info.rate_line(content, "lumber_yard"))
	check(Info.rate_line(content, "scrap_yard", 1.5) == "18 scrap a minute, on its own", "on its own land: %s" % Info.rate_line(content, "scrap_yard", 1.5))
	check("24 scrap a minute" in Info.gain_line(content, "scrap_yard", 2), "the next level: %s" % Info.gain_line(content, "scrap_yard", 2))
	check(Map.yard_for(content, "scrap") == "scrap_yard" and Map.yard_for(content, "planks") == "", "which building brings a good by itself")
	for kind in ["lumber_yard", "scrap_yard"]:
		check(Info.about(content, kind) != "" and Info.about(content, kind).length() < 90, "%s: a short line about it" % kind)

## A town from before: water in a Farm and a Flax field, people at a Well and a Quarry, water on its way to a Farm.
func _old_farm() -> void:
	var w = await scene_world()
	DirAccess.copy_absolute(ProjectSettings.globalize_path(BEFORE), ProjectSettings.globalize_path(w.save_path))
	var staged: Dictionary = Save.read_best(w.save_path, w.config)
	check(not staged.is_empty(), "a save from before the yards opens")
	if not staged.is_empty():
		w._restore_session(staged)
		var sim = w.sim
		var held := func(good: String) -> int:
			var total: int = sim.inventory.stock_of(good) + int(sim.inventory.cache_snapshot().get(good, 0))
			for st in sim.stations.values():
				total += int(st.input.get(good, 0)) + int(st.output.get(good, 0))
			for x in sim.workers:
				total += x.cargo if x.cargo_kind == good else 0
			for site in sim.sites.values():
				total += int(site.delivered.get(good, 0))
			return total
		check(sim.stations.values().all(func(st): return st.alone.is_empty() or st.input.is_empty()), "no such machine holds water any more")
		check(held.call("water") == 5 + 4 + 2 + 4, "and all of it is still there (%d)" % held.call("water"))
		check(held.call("food") == 10 + 3 and held.call("planks") == 18 + 6 and held.call("wood") == 24, "so is everything else (food %d, planks %d, wood %d)" % [held.call("food"), held.call("planks"), held.call("wood")])
		var saw = sim.sites.values().filter(func(s): return str(s.id).begins_with("upgrade_sawmill"))
		check(saw.size() == 1 and int(saw[0].delivered.get("planks", 0)) <= int(saw[0].needs["planks"]), "an upgrade that is cheaper now holds no more than it needs")
		var big: String = sim.station_ids().filter(func(id): return sim.stations[id].kind == "farm" and sim.places(id) > 0)[0]
		check(sim.workers.any(func(x): return x.workplace == big) and not sim.workers.any(func(x): return x.workplace.begins_with("well")), "who was pinned to the Well is free, who bakes at the big Farm stays")
		for i in 600:
			sim.step()
		check(not sim.workers.any(func(x): return x.job.get("type", "") == "operate" and sim.places(str(x.job["station"])) == 0), "nobody goes back there")
		check(held.call("food") > 13, "and the Farms work")
		check(w.save_checkpoint(w.save_path) and not Save.read_best(w.save_path, w.config).is_empty(), "it saves and opens again")
	w.queue_free()
	await process_frame

func _pages() -> void:
	var w = await scene_world()
	var sim = w.sim
	rich(sim, 200)
	for kind in ["lumber_yard", "scrap_yard"]:
		sim.settlement.blueprints[kind] = true
	var b := built(sim, "scrap_yard", Vector3(8, 0, 12))
	var other := built(sim, "lumber_yard", Vector3(-20, 0, -20))
	sim.sync_stations()
	w._sync_buildings()
	w.selection = {"type": "building", "id": sim.settlement.buildings.find(b)}
	w._refresh_selection()
	var model: Dictionary = Card.building(w, w.selection["id"], false)
	check(model["steppers"].all(func(row): return row["id"] != "staff"), "its card asks for no Makers")
	check(model["lines"].has("Runs on its own") and str(model["products"][0]["text"]) in ["6 a minute", "9 a minute"], "and says what it brings (%s)" % model["products"][0]["text"])
	# The amount now and the amount of the next level are counted alike, on any ground.
	for x in 3:
		for y in 3:
			sim.settlement.owned[Vector2i(x, y)] = true
	sim.settlement.grant_blueprint("farm")
	var farm := built(sim, "farm", Vector3(-8, 0, 20))
	var at: int = sim.settlement.buildings.find(farm)
	var right := true
	for level in [1, 2, 3, 4]:
		var said: Array = []
		for each in [level, level + 1]:
			farm["level"] = each
			sim.sync_stations()
			var card: Dictionary = Card.building(w, at, false)
			said.append([str(card["products"][0]["text"]).get_slice(" ", 0), " ".join(PackedStringArray(card["more_lines"].map(func(l): return str(l))))])
		right = right and said[0][1].contains("Level %d: %s food a minute (up from %s)" % [level + 1, said[1][0], said[0][0]])
	check(sim.run_factor(sim.stations[sim.station_id("farm", farm["anchor"])]) > 1.4 and right, "on farm land too, what its card promises for the next level is what that level shows")
	var chains: Array = Map.by_chain()
	check(Map.CHAINS[0]["buildings"][0] == "lumber_yard" and Map.CHAINS[1]["buildings"][0] == "scrap_yard", "first in the wood chain and in the scrap chain")
	check(Map.CHAINS.any(func(c): return c["raw"] == "food" and c["buildings"].has("farm")) and not chains.is_empty(), "the Farm is in the food chain")
	check(Map.chain_steps(w.config["content"], "planks", sim).any(func(s): return JSON.stringify(s).contains("lumber_yard") or JSON.stringify(s).contains("wood_yard") or JSON.stringify(s).contains("Lumber Yard")), "the way to planks starts at the Lumber Yard")
	check(not b.is_empty() and not other.is_empty(), "both stand in the scene")
	for i in 3:
		await process_frame
	w.queue_free()
	await process_frame
