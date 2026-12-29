extends SceneTree
## After the owner's first run (2026-12-22): small random groups and a rare big wave, walls that move out with the
## land, fallen buildings for half, machines that get their people. Simulation only; desktop / headless.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Raids = preload("res://scripts/sim/sim_raids.gd")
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

func make(seed_value: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	sim.inventory.set_holder_capacity("hq", 5000)
	for good in ["wood", "scrap", "food", "planks", "metal", "bricks"]:
		sim.inventory.receive_worker(good, 600, "hq")
	return sim

func _run() -> void:
	_bands()
	_walls()
	_half_price()
	_hands()
	print("Bands, walls that move, half price, hands: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func _bands() -> void:
	var sizes: Array = []
	var gaps: Array = []
	var sides := {}
	for s in [3, 4]:
		var sim := make(s)
		sim.raids.enable()
		sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
		var waves := 0
		var last := 0.0
		var wrong := 0
		for i in 7000: # up to the first wave
			sim.step()
			for e in sim.drain_events():
				if e["type"] == "band_came":
					var many := 0
					for side in e["sides"]:
						many += int(e["sides"][side])
						sides[side] = true
					sizes.append(many)
					gaps.append(sim.raids.clock - last)
					last = sim.raids.clock
					wrong += 1 if sim.raids.here() or sim.raids.wait < float(sim.raids.rules()["bands"]["rest"]) - 1.0 else 0
				waves += 1 if e["type"] == "raid_started" else 0
			if i == 2850: # a band is about: it survives saving, and an older save without bands loads
				var saved: Dictionary = sim.raids.snapshot()
				check(saved["units"].any(func(u): return u["band"]) and Raids.valid_data(saved, sim.raids.cfg), "a save with a band about is valid")
				var old := saved.duplicate(true)
				for key in ["band_wait", "bands"]:
					old.erase(key)
				old["units"] = []
				check(Raids.valid_data(old, sim.raids.cfg), "an older save without bands is valid")
				var other := make(s)
				other.raids.restore(saved)
				check(other.raids.snapshot() == saved, "bands come back from a save as they were")
		check(waves == 0 and wrong == 0, "no wave in the first %d minutes and no band right before one" % (7000 / 600))
		check(sim.settlement.buildings.is_empty() and sim.combat.hq_hurt < sim.combat.hq_most() * 0.5, "bands alone never bring HQ down")
	check(sizes.size() >= 6 and sizes.max() <= 5 and sizes.min() >= 1, "bands are small: %s" % str(sizes))
	check(sides.size() >= 3 and gaps.max() - gaps.min() > 20.0, "they come from all sides at uneven times")
	# One guard is enough for the first bands.
	var sim := make(6)
	sim.raids.enable()
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	sim.strategy.ammo_locker = sim.strategy.locker_capacity()
	sim.guards.add("shooter")
	var beaten := 0
	for i in 6600:
		sim.step()
		beaten += sim.drain_events().filter(func(e): return e["type"] == "band_beaten").size()
	check(beaten >= 3 and not sim.guards.own().is_empty(), "one guard deals with the bands (%d beaten)" % beaten)

func _claim(sim, section: Vector2i) -> Dictionary:
	sim.settlement.revealed[section] = true
	sim.neighbors.coins = 500
	return sim.apply({"cmd": "strategy", "action": "claim", "cell": section})

func _walls() -> void:
	var sim := make(1)
	var town = sim.settlement
	var ring: Array = []
	for i in range(8, 17): # 8 tiles wide, 9 deep
		for c in [Vector2i(mini(i, 15), 8), Vector2i(mini(i, 15), 16), Vector2i(8, i), Vector2i(15, i)]:
			if not ring.has(c):
				ring.append(c)
	town.place("guard_tower", Vector2i(10, 8), false)
	for c in ring:
		if c != Vector2i(10, 8): # the tower takes its place in the row
			town.place("wall", c, false)
	var tower: Vector2i = Vector2i(10, 8)
	sim.sync_stations()
	var north: Array = town.buildings.filter(func(b): return b["anchor"].y == 8).map(func(b): return b["anchor"]).filter(func(c): return c.x not in [8, 15])
	var south: Array = town.buildings.filter(func(b): return b["anchor"].y == 16).map(func(b): return b["anchor"])
	var many: int = town.buildings.size()
	var nodes: int = sim.fields.order.size()
	sim.combat.hurt[north[0]] = 40.0
	town.buildings[town.building_at_anchor(north[1])]["level"] = 2
	var out := _claim(sim, Vector2i(1, 0))
	check(out["ok"] and out["events"].any(func(e): return e["type"] == "walls_moved" and e["moves"].size() == north.size()), "claiming the north moves the wall and the tower there")
	check(north.all(func(c): return town.building_at_anchor(c) < 0 and town.building_at_anchor(c - Vector2i(0, 9)) >= 0) and town.building_at_anchor(tower - Vector2i(0, 9)) >= 0, "they stand at the far side in the same order")
	check(town.building_at_anchor(Vector2i(8, 8)) >= 0 and town.building_at_anchor(Vector2i(15, 8)) >= 0, "the corners stay with the sides that go on")
	check(south.all(func(c): return town.building_at_anchor(c) >= 0), "the other sides stay")
	check(town.buildings.size() == many and sim.fields.order.size() == nodes, "no wall and no tree is lost")
	check(town.building_level(town.building_at_anchor(north[1] - Vector2i(0, 9))) == 2 and is_equal_approx(float(sim.combat.hurt.get(north[0] - Vector2i(0, 9), 0.0)), 40.0), "level and damage move along")
	check(sim.workers.all(func(w): return town.gets_home(w.position)), "nobody is shut in")
	_claim(sim, Vector2i(0, 1))
	_claim(sim, Vector2i(0, 0))
	var fresh := make(1)
	fresh.settlement.revealed = town.revealed.duplicate()
	check(fresh.settlement.restore_layout(town.owned.keys(), town.buildings.duplicate(true)), "the moved walls load from a save")

func _half_price() -> void:
	var sim := make(2)
	var town = sim.settlement
	var cell: Vector2i = town.nearest_valid_cell("sawmill", Vector3(0, 0, 0))
	town.place("sawmill", cell, false)
	sim.sync_stations()
	var full: Dictionary = town.cost("sawmill")
	check(town.price("sawmill", cell) == full, "a building costs its price")
	sim.combat.hurt_building(cell, 100000.0)
	check(town.building_at_anchor(cell) < 0 and town.price("sawmill", cell).keys().all(func(g): return int(town.price("sawmill", cell)[g]) == ceili(float(full[g]) / 2.0)), "where it fell the same one costs half")
	var id: String = town.start_next_plan([])
	sim.sync_sites()
	check(id != "" and sim.sites[id].needs == town.price("sawmill", cell) and sim.inventory.site_reservation(id) == sim.sites[id].needs, "its site asks for half")
	town.complete_site(id)
	check(town.price("sawmill", cell) == full and town.fallen.is_empty(), "and only once")

func _hands() -> void:
	var sim := make(5)
	var town = sim.settlement
	for kind in ["sawmill", "sawmill", "kiln"]:
		town.place(kind, town.nearest_valid_cell(kind, Vector3(0, 0, 0)), false)
	sim.sync_stations()
	while sim.workers.size() < 14 and sim.debug_admit_survivor() >= 0:
		pass
	sim.apply({"cmd": "jobs", "action": "balance"})
	var jobs := {}
	for w in sim.workers:
		jobs[w.requested_role] = int(jobs.get(w.requested_role, 0)) + 1
	check(int(jobs.get("maker", 0)) >= 6 and int(jobs.get("gatherer", 0)) >= 1, "spare people go to the machines first: %s" % str(jobs))
	check(sim.job_board.effective_limit("planks") > 100, "a town with a lot of storage keeps its machines going")
