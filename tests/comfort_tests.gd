extends "res://tests/automation_tests.gd"
## "Good life" (2026-12-22): Houses enjoy Bread and Clothes; the people living there work faster. Only a bonus.
const Comforts = preload("res://scripts/sim/sim_comforts.gd")

func _run() -> void:
	_rules()
	_hauled()
	_chain()
	_saved()
	await _whole_save()
	print("Comforts: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

## A town with one supplied House that somebody lives in. Returns [sim, house id].
func homely() -> Array:
	var sim := town()
	sim.inventory.storage_capacity += 500
	var at := put(sim, "house")
	var id: String = "house_%d_%d" % [at.x, at.y]
	sim.housing.refresh()
	for good in sim.housing.daily_need(sim.housing.building_of(id)):
		sim.housing.accept(id, good, 99)
	for w in sim.workers:
		w.recover_health()
		w.survivor_trait = ""
	sim.workers[0].house_id = id
	sim.housing.refresh()
	return [sim, id]

func _rules() -> void:
	var made := homely()
	var sim = made[0]
	var id: String = made[1]
	var h = sim.housing
	var w = sim.workers.filter(func(x): return x.house_id == id)[0]
	check(h.supplied(id) and is_equal_approx(h.work_bonus(w, "operate"), 1.0), "a House without comforts is supplied, and nobody works slower")
	check(h.accept(id, "bread", 1) == 1 and Comforts.enjoyed(h, id).is_empty(), "one Bread is not a helping yet")
	check(h.accept(id, "bread", 9) == 3 and Comforts.enjoyed(h, id) == ["bread"] and h.supply_count(id, "bread") == 2, "with two it is enjoyed at once; two more wait")
	check(is_equal_approx(h.work_bonus(w, "operate"), 1.1) and is_equal_approx(h.work_bonus(w, "gather"), 1.1) and is_equal_approx(h.work_bonus(w, "build"), 1.1), "everybody who lives there works 10% faster")
	h.accept(id, "clothes", 1)
	check(is_equal_approx(h.work_bonus(w, "operate"), 1.2), "Clothes add another 10%")
	var elsewhere = sim.workers.filter(func(x): return x.house_id != id)
	check(elsewhere.is_empty() or is_equal_approx(h.work_bonus(elsewhere[0], "operate"), 1.0), "people who live elsewhere do not")
	var day: int = sim.clock.day_index()
	for step in 3:
		for i in 1200:
			sim.clock.ticks += 1
		for good in h.daily_need(h.building_of(id)):
			h.accept(id, good, 99)
		h.on_day(sim.clock.day_index())
		if step == 0:
			check(sim.clock.day_index() == day + 1 and Comforts.enjoyed(h, id) == ["bread", "clothes"] and h.supply_count(id, "bread") == 0, "the next day uses the second helping; Clothes last three days")
	check(Comforts.enjoyed(h, id).is_empty() and h.supplied(id) and is_equal_approx(h.work_bonus(w, "operate"), 1.0), "without more the bonus ends and the House stays supplied")
	var shelter := put(sim, "shelter")
	check(h.accept("shelter_%d_%d" % [shelter.x, shelter.y], "bread", 5) == 0, "a Shelter takes no Bread")

func _hauled() -> void:
	var made := homely()
	var sim = made[0]
	var id: String = made[1]
	empty(sim)
	sim.inventory.receive_worker("bread", 30)
	sim.inventory.receive_worker("food", 30)
	var wants: Array = sim.job_board.transport_jobs().filter(func(j): return j["to"]["id"] == id)
	check(wants.any(func(j): return j["good"] == "bread" and int(j["qty"]) == 4), "Haulers are asked to bring Bread to the House")
	sim.housing.state_of(id)["supplies"]["food"] = 0
	wants = sim.job_board.transport_jobs().filter(func(j): return j["to"]["id"] == id)
	var weight := func(good): return float(wants.filter(func(j): return j["good"] == good)[0]["weight"])
	check(weight.call("food") > weight.call("bread"), "what the House needs comes before what it enjoys")
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "hauler", "quantity": 1})
	sim.hero.position = Vector3(-30, 0, -30)
	var before: int = sim.inventory.stock_of("bread")
	seconds(sim, 60.0, func(): return Comforts.enjoys(sim.housing, id, "bread"))
	var state: Dictionary = sim.housing.state_of(id)
	var carried := 0
	for w in sim.workers:
		carried += w.cargo if w.cargo_kind == "bread" else 0
	check(Comforts.enjoys(sim.housing, id, "bread"), "a Hauler brings it and the House enjoys it")
	check(sim.inventory.stock_of("bread") + carried + sim.housing.supply_count(id, "bread") + int(state["consumed"].get("bread", 0)) == before, "no Bread is lost or made on the way")

## The town makes what its Houses enjoy without being told how much.
func _chain() -> void:
	var made := homely()
	var sim = made[0]
	check(is_equal_approx(sim.job_board.static_use_per_day("bread"), 2.0) and is_equal_approx(sim.job_board.static_use_per_day("clothes"), 1.0 / 3.0), "one House counts as 2 Bread a day and 1 Clothes every 3 days")
	# From food and fuel to a good home without a hand from the player: Bakery by itself, a Hauler for the rest.
	empty(sim)
	var bakery = machine(sim, "bakery", 3)
	empty(sim)
	sim.inventory.receive_worker("food", 40)
	sim.inventory.receive_worker("fuel", 10)
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "hauler", "quantity": 1})
	sim.hero.position = Vector3(-30, 0, -30)
	var took := seconds(sim, 240.0, func(): return Comforts.enjoys(sim.housing, made[1], "bread"))
	check(Comforts.enjoys(sim.housing, made[1], "bread") and bakery.cycles > 0, "food and fuel become Bread on the table with one Hauler (%.0f s)" % took)
	var map = load("res://scripts/core/production_map.gd")
	for good in ["bread", "clothes"]:
		check(map.users(sim.config["content"], good).any(func(u): return u["type"] == "comfort"), "%s says what it is for" % good.capitalize())

func _whole_save() -> void:
	var world := MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = "user://comfort-test.dat"
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	var sim = world.sim
	for good in sim.settlement.cost("house"):
		sim.inventory.receive_worker(good, int(sim.settlement.cost("house")[good]))
	var at: Vector2i = sim.settlement.nearest_valid_cell("house", Vector3(12, 0, 0), sim.actor_points())
	check(sim.settlement.place("house", at, false, sim.actor_points()), "fixture: a House")
	var id: String = "house_%d_%d" % [at.x, at.y]
	empty(sim)
	sim.housing.refresh()
	sim.housing.accept(id, "bread", 4)
	sim.housing.accept(id, "clothes", 1)
	check(Comforts.enjoyed(sim.housing, id).size() == 2 and world.save_checkpoint(world.save_path), "a town with Bread and Clothes at home saves")
	sim.housing.state_of(id)["enjoys"] = {}
	check(world.load_checkpoint(world.save_path) and Comforts.enjoyed(world.sim.housing, id).size() == 2 and world.sim.housing.supply_count(id, "bread") == 2, "and loads with both still enjoyed")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

func _saved() -> void:
	var made := homely()
	var sim = made[0]
	var id: String = made[1]
	sim.housing.accept(id, "bread", 4)
	var data: Dictionary = sim.housing.snapshot()
	var town_data = sim.settlement
	var content: Dictionary = sim.config["content"]
	var valid := func(d): return sim.housing.get_script().valid_data(d, town_data, content)
	check(valid.call(data) and sim.housing.restore(data.duplicate(true)) and Comforts.enjoys(sim.housing, id, "bread") and sim.housing.supply_count(id, "bread") == 2, "a save keeps the comforts")
	for bad in [{"gold": 3}, {"bread": -1}, {"bread": "x"}, 5]:
		var wrong := data.duplicate(true)
		wrong["houses"][id]["enjoys"] = bad
		check(not valid.call(wrong) and not sim.housing.restore(wrong), "a bad record is refused (%s)" % str(bad))
	var old := data.duplicate(true)
	old["houses"][id].erase("enjoys")
	check(valid.call(old) and sim.housing.restore(old), "a save from before comforts loads")
