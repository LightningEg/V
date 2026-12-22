extends "res://tests/automation_tests.gd"
## Production goals (owner, 2026-12-22): a machine from level 2 on can be Fast, Thrifty or work Alone, and a Feast
## table turns what the town makes into days of faster work. Goods are never made from nothing, nothing is forced,
## and a town that uses neither plays exactly as before.
const Content = preload("res://scripts/core/content.gd")
const Feast = preload("res://scripts/sim/sim_feast.gd")

func _run() -> void:
	_choice()
	_thrifty()
	_fast_and_alone()
	_table()
	_eat()
	_laid_by_haulers()
	_tailor_leaves_cloth()
	_bad_data()
	_review()
	await _whole_save()
	await _many_sites()
	print("Goals: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func special(sim, sid: String, value: String) -> Dictionary:
	return sim.apply({"cmd": "jobs", "action": "special", "station": sid, "value": value})

func fill(st) -> int:
	var given := 0
	for good in st.recipe_in:
		given += st.accept_input(good, 99)
	return given

# --- machines ---------------------------------------------------------------------------------------
func _choice() -> void:
	var sim := town()
	var saw = machine(sim, "sawmill", 1)
	check(not special(sim, saw.id, "fast")["ok"] and saw.special == "", "a level 1 machine has no choice yet")
	saw = machine(sim, "sawmill", 2)
	check(not special(sim, saw.id, "alone")["ok"] and not special(sim, saw.id, "gold")["ok"], "it cannot become what it does not offer")
	check(special(sim, saw.id, "fast")["ok"] and saw.special == "fast" and is_equal_approx(saw.batch_seconds(), 16.0), "a level 2 Sawmill can be Fast: 16 s instead of 24")
	saw.accept_input("wood", 6)
	saw.progress = 23.0
	check(special(sim, saw.id, "thrifty")["ok"] and saw.progress == 23.0 and saw.input_total() == 6 and saw.special == "thrifty", "changing the mind is free and keeps the batch in work")
	var snap: Dictionary = saw.snapshot()
	var twin = load("res://scripts/sim/sim_station.gd").for_building(sim.config, sim.settlement, sim.settlement.buildings[sim.settlement.building_at_anchor(saw.anchor)])
	check(twin.restore(snap) and twin.special == "thrifty" and twin.progress == 23.0 and twin.snapshot()["input"] == snap["input"], "a save keeps the choice")
	for bad in [{"special": 5}, {"spared": -1}, {"spared": "x"}]:
		check(not twin.restore(snap.merged(bad, true)), "a bad choice record is refused (%s)" % str(bad))
	check(twin.restore(snap.merged({"special": "gone"}, true)) and twin.special == "", "a choice this machine no longer offers is dropped, and the town loads")
	check(special(sim, saw.id, "")["ok"] and saw.special == "" and not saw.snapshot().has("special"), "tapping it again takes the choice back")
	for b in sim.config["content"]["buildings"]["buildings"]:
		if b.has("station") and not b.has("specials"):
			check(false, "%s offers a choice" % b["id"])

func _thrifty() -> void:
	var sim := town()
	var saw = machine(sim, "sawmill", 3)
	special(sim, saw.id, "thrifty")
	var given := 0
	while saw.cycles < 30:
		given += fill(saw)
		saw.step(1.0, 3.0)
		saw.take_output("planks", 99)
	check(int(saw.produced["planks"]) == 30 and int(saw.consumed["wood"]) == 40 and given == 40 + saw.input_total(), "Thrifty: 30 planks from 40 wood instead of 60, every piece accounted for")
	# Tapping it on and off never gives a batch for nothing.
	saw = machine(sim, "sawmill", 3)
	var free := 0
	for i in 12:
		special(sim, saw.id, "" if i % 2 else "thrifty")
		fill(saw)
		var used := int(saw.consumed["wood"])
		var before: int = saw.cycles
		while saw.cycles == before:
			saw.step(1.0, 3.0)
		free += 1 if int(saw.consumed["wood"]) == used else 0
		saw.take_output("planks", 99)
	check(free == 0, "switching to and fro never makes a free batch")
	# Two cheap batches do not pay for a dear one.
	var shop = machine(sim, "workshop", 3)
	shop.change_recipe(Content.recipe(sim.config["content"], "backpack_12"))
	special(sim, shop.id, "thrifty")
	while shop.cycles < 2:
		fill(shop)
		shop.step(0.5, 1.0)
		shop.take_output("backpack_12", 9)
	shop.input["planks"] = 0
	shop.input["scrap"] = 0
	shop.progress = 0.0
	check(shop.spared == 2 and shop.change_recipe(Content.recipe(sim.config["content"], "backpack_24")) and shop.special == "thrifty" and shop.spared == 0, "a new recipe keeps the choice and starts counting again")

func _fast_and_alone() -> void:
	var sim := town()
	var made := {}
	for choice in ["", "fast"]:
		var saw = machine(sim, "sawmill", 2)
		special(sim, saw.id, choice)
		for i in 7200:
			fill(saw)
			saw.step(0.1, 1.0)
			saw.take_output("planks", 9)
		made[choice] = saw.cycles
	check(absi(int(made["fast"]) * 2 - int(made[""]) * 3) <= 2, "Fast makes half as much again (%s)" % str(made))
	var well = machine(sim, "well", 2)
	special(sim, well.id, "alone")
	check(is_equal_approx(well.own_rate(), 1.0) and well.auto_rate == 0.5, "a Well that works Alone does a whole Maker's work at level 2")
	for i in 240:
		well.step(0.1, 0.0)
	check(well.cycles == 1, "one bucket in 24 s with nobody there")
	var saw2 = machine(sim, "sawmill", 3)
	var plain: float = sim.job_board.static_use_per_day("wood")
	special(sim, saw2.id, "fast")
	check(is_equal_approx(sim.job_board.static_use_per_day("wood"), plain + 5.0), "the town knows a Fast machine uses more")

# --- the feast --------------------------------------------------------------------------------------
func festive(people: int = 12) -> Array:
	var sim := town()
	sim.inventory.storage_capacity += 2000
	var at := put(sim, "feast_table")
	while sim.workers.size() < people:
		sim.add_worker(sim.workers.size())
	return [sim, "feast_table_%d_%d" % [at.x, at.y]]

func dish(sim, id: String, good: String, on: bool = true) -> Dictionary:
	return sim.apply({"cmd": "feast", "action": "dish", "table": id, "good": good, "on": on})

func _table() -> void:
	var sim := town()
	check(sim.feast.snapshot().is_empty() and sim.feast.percent() == 0 and sim.feast.table_ids().is_empty(), "a town without a table is as before")
	var made := festive()
	sim = made[0]
	var id: String = made[1]
	check(sim.workers.size() == 12 and sim.feast.need("bread") == 6 and sim.feast.need("fuel") == 3 and sim.feast.need("clothes") == 2, "12 people: 6 Bread, 3 Fuel, 2 Clothes")
	check(sim.feast.accept(id, "bread", 6) == 0, "nothing is taken that was not picked")
	check(not dish(sim, id, "wood")["ok"] and not dish(sim, "feast_table_0_0", "bread")["ok"], "wood is no dish, and there must be a table")
	dish(sim, id, "clothes")
	dish(sim, id, "bread")
	check(sim.feast.picked(id) == ["bread", "clothes"] and sim.feast.missing("bread") == 6, "picked dishes are waited for")
	check(sim.feast.accept(id, "bread", 4) == 4 and sim.feast.accept(id, "bread", 9) == 2, "a dish takes what is needed, no more")
	check(not sim.apply({"cmd": "feast", "action": "start", "table": "nope"})["ok"], "no table, no feast")
	sim.inventory.receive_worker("fuel", 3)
	var cell: Vector2i = sim.feast.building_of(id)["anchor"]
	var before: int = sim.inventory.stock_of("bread")
	var room: int = sim.inventory.storage_capacity
	sim.inventory.set_holder_capacity(Ledger.HQ_ID, sim.inventory.holder_total(Ledger.HQ_ID) + 2)
	check(not sim.apply({"cmd": "strategy", "action": "demolish", "id": "", "cell": cell})["ok"] and sim.feast.held(id, "bread") == 6, "with full storage the laid table stays")
	sim.inventory.set_holder_capacity(Ledger.HQ_ID, room)
	check(sim.apply({"cmd": "strategy", "action": "demolish", "id": "", "cell": cell})["ok"] and sim.inventory.stock_of("bread") == before + 6 and sim.feast.tables.is_empty(), "a removed table gives its food back")

func _eat() -> void:
	var made := festive()
	var sim = made[0]
	var id: String = made[1]
	var w = sim.workers[0]
	var h = sim.housing
	var plain: float = h.work_bonus(w, "operate")
	var walk: float = h.speed_for(w)
	check(not sim.apply({"cmd": "feast", "action": "start", "table": id})["ok"] and sim.feast.feasts.is_empty(), "an empty table is no feast")
	for good in sim.feast.dishes():
		dish(sim, id, good)
	sim.feast.accept(id, "bread", 6)
	sim.feast.accept(id, "clothes", 2)
	sim.feast.accept(id, "fuel", 1)
	check(sim.feast.ready_percent(id) == 13 and sim.apply({"cmd": "feast", "action": "start", "table": id})["ok"], "two full dishes make a feast of +13%")
	check(sim.feast.held(id, "bread") == 0 and sim.feast.held(id, "fuel") == 1 and int(sim.feast.eaten["bread"]) == 6 and int(sim.facts.totals_used()["bread"]) == 6, "they are eaten; the half-full dish waits for the next one")
	check(is_equal_approx(h.work_bonus(w, "operate"), plain + 0.13) and is_equal_approx(h.work_bonus(w, "gather"), 1.13 + plain - 1.0) and is_equal_approx(h.speed_for(w), walk * 1.13), "everybody works and walks 13% faster")
	check(sim.feast.days_left() == 3, "for three days")
	sim.feast.accept(id, "fuel", 2)
	sim.apply({"cmd": "feast", "action": "start", "table": id})
	check(sim.feast.feasts == [13, 4] and sim.feast.percent() == 13 and sim.feast.days_left() == 3, "a second feast waits its turn and loses nothing")
	var ticks := 0
	var first := 0
	while not sim.feast.feasts.is_empty() and ticks < 9000:
		sim.clock.advance(1)
		sim.feast.tick()
		ticks += 1
		first += 1 if sim.feast.percent() == 13 else 0
	check(ticks == 7201 and first == 3600, "three days each, to the tick (%d, %d)" % [ticks, first])
	check(is_equal_approx(h.work_bonus(w, "operate"), plain) and is_equal_approx(h.speed_for(w), walk), "afterwards everything is as before")

## Review 2026-12-22: these four went wrong in the first version.
func _review() -> void:
	# A feast and home comforts must also help a machine whose places are all taken.
	var made := festive(1)
	var sim = made[0]
	var mill = machine(sim, "sawmill", 1)
	var cycles := []
	for treat in [0.0, 0.35]:
		mill.cycles = 0
		mill.progress = 0.0
		for i in 4800:
			fill(mill)
			mill.output = {"planks": 0}
			mill.step(0.1, 1.0 + treat, 0.0, 1.0, treat)
		cycles.append(mill.cycles)
	check(cycles[0] > 0 and absf(float(cycles[1]) / float(cycles[0]) - 1.35) < 0.08, "a feast speeds up a machine with every place taken (%s)" % str(cycles))
	mill.cycles = 0
	mill.progress = 0.0
	for i in 4800:
		fill(mill)
		mill.output = {"planks": 0}
		mill.step(0.1, 1.35, 0.0, 1.0, 0.0)
	check(mill.cycles == cycles[0], "traits still fill the places of a machine and no more, as before")
	# What somebody is already fetching is not spare.
	made = festive(12)
	sim = made[0]
	var id: String = made[1]
	empty(sim)
	sim.inventory.receive_worker("bread", 6)
	dish(sim, id, "bread")
	var asks := func(): return sim.job_board.transport_jobs().filter(func(j): return j["to"]["type"] == "table").size()
	check(asks.call() == 1, "six Bread are spare")
	var w = sim.workers[0]
	w.job = {"type": "transport", "id": "x", "good": "bread", "qty": 6, "from": {"type": "holder", "id": "hq"}, "to": {"type": "house", "id": "h"}}
	w.state = "to_source"
	check(sim.job_board.being_fetched("bread") == mini(6, w.cap), "a load on its way out is counted")
	w.cap = 6
	check(asks.call() == 0, "the table does not ask for goods somebody is already fetching")
	w.job = {}
	w.state = "idle"
	# A refused removal leaves the table as it was.
	sim.feast.accept(id, "bread", 6)
	var building: Dictionary = sim.feast.building_of(id)
	sim.inventory.storage_capacity = sim.inventory.stock_total() + 8
	var gone: Dictionary = sim.apply({"cmd": "strategy", "action": "demolish", "cell": building["anchor"]})
	check(not gone["ok"] and sim.feast.held(id, "bread") == 6 and sim.feast.picked(id) == ["bread"], "no room for everything: the table stays laid (%s)" % str(gone["reason"]))

func total(sim, id: String, good: String) -> int:
	var sum: int = sim.inventory.stock_of(good) + sim.feast.held(id, good) + int(sim.feast.eaten.get(good, 0)) + int(sim.inventory.cargo_snapshot().get(good, 0))
	for w in sim.workers:
		sum += w.cargo if w.cargo_kind == good else 0
	return sum

func _laid_by_haulers() -> void:
	var made := festive(4)
	var sim = made[0]
	var id: String = made[1]
	empty(sim)
	sim.hero.position = Vector3(-30, 0, -30)
	sim.inventory.receive_worker("bread", 10)
	sim.inventory.receive_worker("fuel", 5)
	sim.inventory.reserves = {"fuel": 5}
	dish(sim, id, "bread")
	dish(sim, id, "fuel")
	var jobs: Array = sim.job_board.transport_jobs().filter(func(j): return j["to"]["type"] == "table")
	check(jobs.size() == 1 and jobs[0]["good"] == "bread" and int(jobs[0]["qty"]) == 2, "Haulers are asked for the Bread; the protected fuel stays")
	seconds(sim, 20.0, func(): return false)
	check(sim.feast.held(id, "bread") == 0, "nothing gets to the table by itself")
	for w in sim.workers:
		w.recover_health()
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "hauler", "quantity": 1})
	var whole := true
	for i in 900:
		sim.step()
		whole = whole and total(sim, id, "bread") == 10
		if sim.feast.held(id, "bread") >= 2:
			break
	check(sim.feast.held(id, "bread") == 2 and whole, "a Hauler lays the table and no loaf is lost on the way")
	# The table goes while somebody is on the way to it.
	dish(sim, id, "bread", false)
	sim.feast.tables[id]["goods"] = {}
	sim.inventory.receive_worker("bread", 2)
	dish(sim, id, "bread")
	for i in 900:
		sim.step()
		if sim.workers.any(func(w): return w.cargo > 0 and w.job.get("to", {}).get("type", "") == "table"):
			break
	check(sim.workers.any(func(w): return w.cargo > 0 and w.cargo_kind == "bread"), "fixture: somebody carries Bread to the table")
	sim.apply({"cmd": "strategy", "action": "demolish", "id": "", "cell": sim.feast.building_of(id)["anchor"]})
	seconds(sim, 40.0, func(): return sim.workers.all(func(w): return w.cargo == 0))
	check(sim.inventory.stock_of("bread") == 10 and sim.feast.table_ids().is_empty(), "with the table gone the Bread comes back to storage")

func _tailor_leaves_cloth() -> void:
	var made := festive(4)
	var sim = made[0]
	var id: String = made[1]
	var tailor = machine(sim, "tailor", 3)
	empty(sim)
	sim.hero.position = Vector3(-30, 0, -30)
	sim.inventory.receive_worker("cloth", 1)
	var wants := func(type): return sim.job_board.transport_jobs().filter(func(j): return j["good"] == "cloth" and j["to"]["type"] == type).size()
	check(wants.call("station") == 1, "a Tailor takes the last Cloth")
	dish(sim, id, "cloth")
	check(wants.call("station") == 0 and wants.call("table") == 1, "unless a table waits for it")
	dish(sim, id, "cloth", false)
	check(wants.call("station") == 1 and tailor != null, "left out again, the Tailor gets it")

func _bad_data() -> void:
	var data := Config.load_data()
	check(Feast.problem(data["content"], goods_of(data)) == "", "the shipped dishes are sound")
	var broken: Dictionary = data["content"].duplicate(true)
	broken["tiers"]["feast"]["dishes"]["bread"]["percent"] = 20
	broken["tiers"]["feast"]["dishes"]["cloth"]["percent"] = 20
	check(Feast.problem(broken, goods_of(data)) != "", "more than 50 percent is refused")
	broken = data["content"].duplicate(true)
	broken["buildings"]["buildings"][0]["specials"] = ["fast", "fast"]
	check(load("res://scripts/sim/sim_station.gd").specials_problem(broken) != "", "a machine must offer two different things")

func goods_of(data: Dictionary) -> Dictionary:
	var out := {}
	for g in data["content"]["goods"]["goods"]:
		out[g["id"]] = g
	return out

# --- the whole game ---------------------------------------------------------------------------------
func open_world() -> World:
	var world := MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = "user://goals-test.dat"
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	return world

func _whole_save() -> void:
	var world: World = await open_world()
	var sim = world.sim
	for good in sim.settlement.cost("feast_table"):
		sim.inventory.receive_worker(good, int(sim.settlement.cost("feast_table")[good]) + 5)
	var at: Vector2i = sim.settlement.nearest_valid_cell("feast_table", Vector3(10, 0, 4), sim.actor_points())
	check(sim.settlement.place("feast_table", at, false, sim.actor_points()), "fixture: a table")
	world._rebuild_buildings()
	var id := "feast_table_%d_%d" % [at.x, at.y]
	for good in ["bread", "fuel", "medicine"]:
		dish(sim, id, good)
	sim.feast.accept(id, "bread", 99)
	sim.apply({"cmd": "feast", "action": "start", "table": id})
	sim.feast.accept(id, "bread", 1)
	sim.inventory.receive_worker("medicine", 5)
	for w in sim.workers:
		w.recover_health()
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "hauler", "quantity": 1})
	for i in 600:
		sim.step()
		if sim.workers.any(func(w): return w.job.get("to", {}).get("type", "") == "table"):
			break
	check(sim.workers.any(func(w): return w.job.get("to", {}).get("type", "") == "table"), "fixture: a Hauler on the way to the table")
	var was: Dictionary = sim.feast.snapshot()
	check(world.save_checkpoint(world.save_path), "a town in the middle of a feast saves")
	for i in 50:
		sim.step()
	check(world.load_checkpoint(world.save_path) and world.sim.feast.snapshot() == was and world.sim.feast.percent() == 5, "and loads as it was")
	# A big order (40 people: 20 Bread for one table; 30 wood for a site) and a loaded 24 pack must not stop saving.
	var hauler = null
	for w in world.sim.workers:
		if w.job.get("to", {}).get("type", "") == "table":
			hauler = w
	hauler.job["qty"] = 30
	check(world.save_checkpoint(world.save_path) and world.load_checkpoint(world.save_path), "a town saves while a Hauler works on an order of 30")
	for w in world.sim.workers:
		if w.job.get("to", {}).get("type", "") == "table":
			hauler = w
	hauler.cargo = 24
	hauler.cargo_kind = "medicine"
	hauler.state = "to_dest"
	check(world.save_checkpoint(world.save_path), "and while one carries a full 24 pack")
	var raw: Dictionary = Save.read_raw(world.save_path)
	for change in [{"until": -1}, {"feasts": ["x"]}, {"tables": {"feast_table_99_99": {"dishes": [], "goods": {}}}}, {"eaten": {"gold": 1}}]:
		var bad := raw.duplicate(true)
		bad["feast"].merge(change, true)
		check(Save.decode(bad, world.config, false).is_empty(), "a bad feast record is refused (%s)" % str(change.keys()))
	var old := raw.duplicate(true)
	old.erase("feast")
	check(Save.decode(old, world.config, false).size() > 0, "a save from before the feasts loads")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

## A town with many open sites (road tiles, upgrades) must never stop saving.
func _many_sites() -> void:
	var world: World = await open_world()
	var sim = world.sim
	empty(sim)
	print("INFO paving costs ", sim.settlement.cost("paving"), ", storage holds ", sim.inventory.storage_capacity)
	var placed := 0
	for x in range(2, 22):
		for y in range(2, 22):
			for good in sim.settlement.cost("paving"):
				if sim.inventory.available(good) < int(sim.settlement.cost("paving")[good]):
					sim.inventory.receive_worker(good, int(sim.settlement.cost("paving")[good]))
			if placed < 20 and sim.settlement.owned.has(sim.settlement.section_of(Vector2i(x, y))) and sim.place_paving(Vector2i(x, y)):
				placed += 1
	check(placed == 16 and world.save_checkpoint(world.save_path), "%d road tiles planned at once: the game still saves (%s)" % [placed, sim.settlement.last_result])
	check(world.load_checkpoint(world.save_path) and world.sim.settlement.sites.size() == placed, "and loads them all")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
