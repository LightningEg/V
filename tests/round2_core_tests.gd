extends "res://tests/rhythm_walls_tests.gd"
## Owner, 2026-12-23: two swings (one with Sharp axe) take a whole tree, bush or pile; what is used up grows again on a random empty cell of
## its land; building over it is allowed; blocked cells say what blocks them; the wave comes unannounced after 10-15
## minutes; lands help their own trade; machines go up to level 5.
## Simulation only; desktop / headless.
const Settlement = preload("res://scripts/systems/settlement.gd")

func _run() -> void:
	_one_swing()
	_growing()
	_building_over()
	_surprise()
	_lands()
	_levels()
	print("Round 2 core: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func first_of(sim, kind: String) -> String:
	for id in sim.fields.order:
		if sim.fields.nodes[id]["kind"] == kind and not sim.fields.is_valley_node(id):
			return id
	return ""

func _one_swing() -> void:
	var sim := make(5)
	sim.fields.restore(sim.fields.snapshot()) # the helper puts the old starting spots there, as an older save has them
	check(not sim.fields.order.any(func(id): return id in sim.fields.OLD_STARTS), "the nine starting spots are gone, from older saves too")
	for kind in ["wood", "scrap", "food"]:
		var id := first_of(sim, kind)
		sim.hero.teleport(sim.fields.nodes[id]["point"] + Vector3(0.6, 0.8, 0))
		var vein: Array = sim.fields.vein_of(id)
		var holds: int = vein.reduce(func(sum, x): return sum + sim.fields.units_of(x), 0)
		sim.inventory.cargo_capacity = 60
		var had := int(sim.inventory.cargo_snapshot()[kind])
		sim.hero_work.gather_once(sim)
		check(vein.all(func(x): return sim.fields.cut.has(x) and sim.fields.nodes.has(x)) and int(sim.inventory.cargo_snapshot()[kind]) == had, "the first swing cuts all of the %s" % kind)
		var kept: Dictionary = sim.fields.snapshot()
		check(sim.fields.valid_data(kept) and sim.fields.restore(kept) and vein.all(func(x): return sim.fields.cut.has(x)), "and that is saved")
		sim.hero_work.gather_once(sim)
		check(not vein.any(func(x): return sim.fields.nodes.has(x)) and int(sim.inventory.cargo_snapshot()[kind]) == had + holds, "the second takes the whole %s, and what stands in one vein with it (%d)" % [kind, vein.size()])
	sim.skills.perks["g_axe"] = true
	sim.skills._apply()
	sim.inventory.cargo_capacity = 60
	# A full bag leaves the rest where it is.
	var tree := first_of(sim, "wood")
	sim.inventory.accept_cargo({"wood": sim.inventory.cargo_capacity - sim.inventory.cargo_total() - 1})
	sim.hero.teleport(sim.fields.nodes[tree]["point"] + Vector3(0.3, 0.8, 0))
	var before: int = sim.fields.units_of(tree)
	sim.hero_work.gather_once(sim)
	check(sim.fields.units_of(tree) == before - 1 and sim.inventory.cargo_total() == sim.inventory.cargo_capacity, "what does not fit stays on the tree")

func _growing() -> void:
	var sim := make(5)
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	var id := first_of(sim, "wood")
	sim.fields.nodes[id]["group"] = 0
	var at: Vector3 = sim.fields.nodes[id]["point"]
	var section: Vector2i = sim.settlement.section_of(sim.settlement.cell_at(at))
	var live: int = sim.fields.live_count("wood")
	sim.fields.take_node(id, 99)
	check(sim.fields.live_count("wood") == live - 1 and sim.fields.wild.size() == 1, "a cut tree is gone and waits to grow again")
	var saved: Dictionary = sim.fields.snapshot()
	check(sim.fields.valid_data(saved) and sim.fields.restore(saved) and sim.fields.wild.size() == 1, "and that is saved")
	for i in 1200 * 3 + 5:
		sim.clock.ticks += 1
		sim.fields.step()
	var grown: Array = sim.fields.order.filter(func(x): return str(x).begins_with("wood_r"))
	check(sim.fields.wild.is_empty() and grown.size() == 1 and sim.settlement.section_of(sim.settlement.cell_at(sim.fields.nodes[grown[0]]["point"])) == section, "a new one grew on the same land")
	var free := true
	for x in sim.fields.order:
		var cell: Vector2i = sim.settlement.cell_at(sim.fields.nodes[x]["point"])
		free = free and not sim.settlement.occupied.has(cell)
	check(free, "only on empty cells")

	# Veins, clumps, big ones and single ones; a vein that went comes back as one.
	var seen := {"alone": 0, "big": 0, "vein": 0}
	var groups := {}
	for x in sim.fields.order:
		var group := int(sim.fields.nodes[x].get("group", 0))
		if group > 0:
			groups[group] = int(groups.get(group, 0)) + 1
		else:
			seen["big" if sim.fields.worth_of(x) == 3 else "alone"] += 1
	seen["vein"] = groups.size()
	check(seen.values().min() >= 8 and groups.values().min() >= 3 and groups.values().max() <= 6, "things stand alone, big and in veins (%s)" % str(seen))
	var vein: Array = sim.fields.order.filter(func(x): return int(sim.fields.nodes[x].get("group", 0)) > 0 and str(x).begins_with("wood_v"))
	vein = sim.fields.vein_of(vein[0])
	for x in vein:
		sim.fields.take_node(x, 99)
	check(sim.fields.wild.size() == vein.size() and sim.fields.wild.all(func(row): return row[3] == sim.fields.wild[0][3]), "a vein comes back at one time")
	check(sim.fields.valid_data(sim.fields.snapshot()) and not sim.fields.snapshot()["groups"].is_empty(), "veins are saved")

func _building_over() -> void:
	var sim := make(5)
	for s in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		sim.settlement.owned[s] = true
	for good in ["wood", "scrap", "planks"]:
		sim.inventory.receive_worker(good, 20)
	var goods: Dictionary = sim.inventory.stock_snapshot()
	var done := false
	for id in sim.fields.order.duplicate():
		var cell: Vector2i = sim.settlement.cell_at(sim.fields.nodes[id]["point"])
		if not sim.settlement.owned.has(sim.settlement.section_of(cell)) or not sim.settlement.preview("shelter", cell, false)["ok"]:
			continue
		done = sim.place_site("shelter", cell, false) and not sim.fields.nodes.has(id)
		var said: String = sim.settlement.preview("shelter", cell, false)["reason"]
		check(said == "Shelter stands here.", "a taken cell says what stands there (%s)" % said)
		break
	check(done, "a building may stand where a tree grew")
	check(sim.inventory.stock_snapshot() == goods, "and that gives no goods")
	var hq: Dictionary = sim.settlement.preview("shelter", Vector2i(11, 11), false)
	check(not hq["ok"] and not "guard" in str(hq["reason"]), "nothing speaks of guard routes (%s)" % hq["reason"])
	# In the whole of an empty home land only what can be seen is in the way.
	var closed: Array = []
	for x in range(8, 16):
		for y in range(8, 16):
			var p: Dictionary = sim.settlement.preview("drop_point", Vector2i(x, y), false)
			if not p["ok"]:
				closed.append(p["reason"])
	check(closed.size() <= 28, "%d of 64 cells round HQ are closed (%s)" % [closed.size(), str(closed.slice(0, 3))])

func _surprise() -> void:
	var waits: Array = []
	for s in 12:
		var sim := make(s + 1)
		sim.raids.enable()
		waits.append(sim.raids.wait)
		sim.raids._next(200.0)
		waits.append(sim.raids.wait)
	check(waits.min() >= 600.0 and waits.max() <= 900.0 and waits.max() - waits.min() > 120.0, "a wave every 10 to 15 minutes, never at the same time (%d..%d s)" % [waits.min(), waits.max()])
	var sim := make(3)
	sim.raids.enable()
	sim.raids.band_wait = 99999.0
	sim.raids.wait = 100.0
	sim.drain_events()
	var before: Array = []
	while not sim.raids.here():
		sim.step()
		for e in sim.drain_events():
			if str(e["type"]).begins_with("raid"):
				before.append(e["type"])
	check(before == ["raid_started"], "nothing is said before it is there (%s)" % str(before))

func _lands() -> void:
	var sim := make(5)
	var land = sim.settlement.land
	var wood := land.gather_bonus("wood", {Settlement.Valley.section_at(Vector3.ZERO): true}) as float
	var forests := {}
	for s in Settlement.Valley.all_sections():
		if land.type_of(s) == "forest":
			forests[s] = true
	check(wood == 1.0 and land.gather_bonus("wood", forests) > 1.2 and land.gather_bonus("wood", forests) <= 2.0 and land.gather_bonus("scrap", forests) == 1.0, "every wood land owned brings wood in faster")
	var s: Vector2i = forests.keys()[0]
	check(is_equal_approx(land.work_factor("sawmill", s * 8), 1.25) or land.work_factor("sawmill", s * 8) > 1.25, "a Sawmill in the woods is faster")
	check(not land.at_home("smelter", s), "a Smelter is not")

func _levels() -> void:
	var sim := make(5)
	var town = sim.settlement
	var ok := true
	# (A Farm grows food with nobody there at all: supply_tests.)
	for kind in ["sawmill", "kiln", "smelter", "workshop", "herb_garden", "loom"]:
		var last := 0.0
		for level in range(2, 6):
			var auto := float(town.level_spec(kind, level)["auto"])
			ok = ok and auto > last
			last = auto
		ok = ok and town.max_level(kind) == 5 and last == 5.0
	check(ok, "machines have five levels, each much faster by itself")
	check(town.max_level("warehouse") == 5 and int(town.level_spec("warehouse", 5)["capacity"]) > 800, "a Warehouse too")
