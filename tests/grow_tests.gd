extends "res://tests/meaning_tests.gd"
## The town grows by itself (owner, 2026-12-28): hiring, new Houses and better ones, and all the times it must not.
## Simulation only; desktop / headless.

func _run() -> void:
	_off()
	_hires()
	_builds()
	_far_away()
	_raises()
	_must_not()
	_kept()
	print("The town grows: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func on(sim) -> void:
	for good in ["water", "bread", "furniture"]: # what the plain fixture does not have
		sim.inventory.receive_worker(good, 300, "hq")
	sim.apply({"cmd": "chores", "name": "grow", "on": true})

func a_house(sim) -> String:
	built(sim, "house", Vector3(-8, 0, 8))
	sim.housing.refresh()
	for id in sim.housing.house_ids():
		if sim.housing.building_of(id)["kind"] == "house":
			feed(sim, id)
			return id
	return ""

func feed(sim, id: String) -> void:
	for good in sim.housing.daily_need(sim.housing.building_of(id)):
		sim.housing.accept(id, good, 50)

func homes(sim) -> int:
	return sim.settlement.copies("house")

func _off() -> void:
	var sim := place(3, 0, 0)
	check(not sim.chores.does("grow"), "off until the player says so")
	a_house(sim)
	var people: int = sim.faction.living_count()
	go(sim, 200)
	check(sim.faction.living_count() == people and sim.grow.says == "", "nothing happens")

func _hires() -> void:
	var sim := place(3, 0, 0)
	a_house(sim)
	a_house(sim)
	for id in sim.housing.house_ids():
		feed(sim, id)
	on(sim)
	var people: int = sim.faction.living_count()
	var food: int = sim.inventory.available("food")
	var coins: int = sim.neighbors.coins
	sim.grow.look()
	check(sim.faction.living_count() == people + 1 and sim.inventory.available("food") == food - 4 and sim.neighbors.coins == coins, "a free bed: one is hired, for food (%s)" % sim.grow.says)
	# What if there is hardly any food?
	sim.settlement._lift("house", sim.settlement.max_level("house"))
	sim.sync_stations()
	for id in sim.housing.house_ids():
		feed(sim, id)
	sim.inventory.transact({"food": sim.inventory.available("food") - 10}, {})
	sim.grow.look()
	check(sim.faction.living_count() == people + 1 and sim.grow.says.contains("food"), "too little food: nobody (%s)" % sim.grow.says)

func _full_town():
	var sim := place(3, 0, 0)
	own_land(sim)
	own_land(sim, ["open"])
	var id := a_house(sim)
	on(sim)
	for i in 40:
		feed(sim, id)
		if sim.housing.free_beds(id) == 0:
			break
		sim.grow.look()
	return sim

func _builds() -> void:
	var sim = _full_town()
	var before := homes(sim)
	sim.settlement._lift("house", sim.settlement.max_level("house")) # nothing better to raise
	sim.sync_stations()
	for i in 30:
		for id in sim.housing.house_ids():
			feed(sim, id)
		if homes(sim) > before:
			break
		sim.grow.look()
	check(homes(sim) == before + 1, "no free bed: a new House (%s)" % sim.grow.says)
	var site: Dictionary = sim.settlement.sites.filter(func(s): return s["kind"] == "house")[0]
	check(sim.settlement.buildings.any(func(b): return b["kind"] == "house" and maxi(absi(b["anchor"].x - site["anchor"].x), absi(b["anchor"].y - site["anchor"].y)) <= 5), "beside the others")
	check(not site["cells"].any(func(c): return sim.settlement.is_edge(c)), "the edge stays free for walls")
	sim.grow.look()
	check(homes(sim) == before + 1, "one at a time")

## No room beside the Houses, or no House yet: the free place farthest from HQ.
func _far_away() -> void:
	var sim := place(3, 0, 0)
	own_land(sim)
	own_land(sim, ["open"])
	var best := 0.0
	for land in sim.settlement.owned:
		for x in 8:
			for y in 8:
				var cell: Vector2i = preload("res://scripts/core/valley.gd").first_cell(land) + Vector2i(x, y)
				if sim.grow._fits(cell) and sim.settlement.preview("house", cell, false)["ok"]:
					best = maxf(best, sim.grow._from_hq(cell))
	var done := false
	for i in 60:
		if sim.grow._no_place():
			break
		done = sim.grow._build()
		if done:
			break
	check(done, "a place was found with no House there")
	if done:
		var got: float = sim.grow._from_hq(sim.settlement.sites.back()["anchor"])
		check(sqrt(got) >= sqrt(best) - 24.0, "on the farthest land (%.0f of %.0f m)" % [sqrt(got), sqrt(best)])
	# What if there is no room anywhere?
	sim.grow._look_round()
	sim.grow._spots = []
	sim.grow._far = []
	check(sim.grow._no_place() and not sim.grow._build(), "no room at all: nothing is built")

func _raises() -> void:
	var sim = _full_town()
	sim.chores.most = 20
	while sim.faction.living_count() < 20 and sim.debug_admit_survivor() >= 0:
		pass
	var before := homes(sim)
	sim.grow.look()
	check(homes(sim) == before and not sim.settlement.raise_of("house").is_empty(), "as many people as set: better Houses instead (%s)" % sim.grow.says)
	# What if the next level uses what nobody makes and the store has little of?
	sim = _full_town()
	sim.chores.most = 20
	while sim.faction.living_count() < 20 and sim.debug_admit_survivor() >= 0:
		pass
	sim.inventory.transact({"medicine": sim.inventory.available("medicine")}, {})
	sim.grow.look()
	check(sim.settlement.raise_of("house").is_empty() and sim.grow.says.contains("medicine"), "not what it could not feed (%s)" % sim.grow.says)

func _must_not() -> void:
	var sim = _full_town()
	var before := homes(sim)
	sim.settlement.wait_raise(sim.settlement.buildings.filter(func(b): return b["kind"] == "sawmill")[0]["anchor"])
	for i in 5:
		sim.grow.look()
	check(homes(sim) == before, "never before what the player has in line (%s)" % sim.grow.says)
	sim = _full_town()
	sim.combat.hero_rest = 0.0 # the hero is fighting
	sim.grow.look()
	check(homes(sim) == before and sim.grow.says.contains("attack"), "not while there is fighting")
	sim = _full_town()
	sim.settlement.land.number = 0
	sim.grow.look()
	check(homes(sim) == before and sim.grow.says == "", "not in the practice land")
	# What if there is too little of the goods? It saves up, and machines leave that alone.
	sim = _full_town()
	sim.inventory.transact({"planks": sim.inventory.available("planks") - 1}, {})
	for i in 5:
		sim.grow.look()
	check(homes(sim) == before and sim.grow.wants.has("planks") and sim.grow.says.begins_with("Saves up"), "it saves up (%s)" % sim.grow.says)
	check(sim.grow._never({"planks": 5000}) == "" and sim.grow._never({"furniture": 5000}) == "furniture", "never for what nobody here makes")
	sim.apply({"cmd": "chores", "name": "grow", "on": false})
	check(sim.grow.wants.is_empty() and sim.grow.says == "", "switched off: nothing is kept for it")
	# What if many have nothing to do?
	sim = place(3, 0, 0)
	a_house(sim)
	on(sim)
	sim.autostaff.looks = sim.autostaff.LOOKS
	sim.autostaff.idle = {"gatherer": 0.6, "hauler": 0.5, "maker": 0.9}
	var people: int = sim.faction.living_count()
	sim.grow.look()
	check(sim.autostaff.enabled and sim.faction.living_count() == people, "nobody new while many have nothing to do")

func _kept() -> void:
	var sim := place(3, 0, 0)
	on(sim)
	check(sim.apply({"cmd": "chores", "most": 100})["ok"] and not sim.apply({"cmd": "chores", "most": 61})["ok"], "the number of people is one of six")
	var record: Dictionary = sim.chores.snapshot()
	check(Chores.valid_data(record) and record["most"] == 100, "saved")
	sim.chores.restore({})
	check(sim.chores.most == 60 and not sim.chores.does("grow"), "an older save: off, 60")
	sim.chores.restore(record)
	check(sim.chores.most == 100 and sim.chores.does("grow"), "back as it was")
	record["most"] = 7
	check(not Chores.valid_data(record), "a wrong number is refused")
