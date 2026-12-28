extends "res://tests/meaning_tests.gd"
## The right Guard for the place (owner, 2026-12-28): dangers and who handles them, the group the game fills and the
## player changes, and a thing of its own from every place. Simulation only; desktop / headless.

func _run() -> void:
	_who_handles()
	_the_group()
	_what_comes_home()
	_practice_land()
	print("The right Guard: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func with(sim, kinds: Array) -> Array:
	return kinds.map(func(kind): return sim.guards.add(kind).id)

func _who_handles() -> void:
	var sim := place()
	var trips = sim.trips
	check(trips.dangers_of("bus_yard", 0) == ["narrow"] and trips.dangers_of("bus_yard", 1).size() == 2 and trips.dangers_of("bus_yard", 2).size() == 2 and trips.dangers_of("bus_yard", 3).size() == 3, "one danger at first, three at most")
	var ids := with(sim, ["shooter", "tank", "shooter"])
	check(trips.handled("bus_yard", 0, [ids[0]]) == {"narrow": 0} and trips.handled("bus_yard", 0, ids) == {"narrow": ids[1]}, "a Tank handles the narrow way, a Shooter does not")
	sim.guards.by_id(ids[0]).fights = 6
	check(trips.handled("bus_yard", 0, [ids[0]]) == {"narrow": ids[0]}, "a Guard with three stripes does")
	check(trips.handled("bus_yard", 1, [ids[0]]).values().count(0) == 1, "but only one danger")
	check(trips.handled("bus_yard", 1, ids) == {"narrow": ids[1], "crowd": ids[2]}, "whoever has the stripes is kept for what nobody else can")
	check(trips.handled("bus_yard", 3, ids)["gate"] == ids[0], "and takes it")

func _the_group() -> void:
	var sim := place()
	var trips = sim.trips
	check(trips.fill("bus_yard", 0).is_empty(), "nobody there: an empty group")
	var ids := with(sim, ["shooter", "shooter", "shooter", "tank"])
	var crew: Array = trips.fill("bus_yard", 0)
	check(crew.has(ids[3]) and crew.size() == 3 or crew.size() == 2, "the Tank goes, and no more than it takes (%s)" % str(crew))
	check(trips._judge("bus_yard", crew, 0)["hurt"] == 0 and trips._judge("bus_yard", crew, 0)["won"], "nobody gets hurt")
	check(trips.fill("bus_yard", 60).size() == 4, "too strong: everybody")
	with(sim, ["shooter", "shooter", "shooter", "shooter"])
	check(trips.fill("bus_yard", 60).size() == 6, "six at most")
	# What if somebody is sent who cannot go, or twice?
	check(not trips.send("bus_yard", 0, 0, {}, [ids[0], 999])["ok"] and not trips.send("bus_yard", 0, 0, {}, [ids[0], ids[0]])["ok"], "nobody unknown, nobody twice")
	check(sim.apply({"cmd": "trips", "action": "send", "place": "bus_yard", "crew": [ids[0], ids[1], ids[2]]})["ok"] and trips.trip["members"].size() == 3 and not trips.trip["members"].has(ids[3]), "the group the player picked goes")
	check(home(sim) and trips.parts == {"motor": 1}, "without the Tank it is the plain prize")
	trips.rests = {}
	sim.apply({"cmd": "trips", "action": "send", "place": "bus_yard", "crew": [ids[0], ids[1], ids[3]]})
	check(home(sim) and trips.parts == {"motor": 3}, "with him half as much again, rounded up (%s)" % str(trips.parts))
	# What if the one who handles it falls on the way?
	trips.rests = {}
	sim.apply({"cmd": "trips", "action": "send", "place": "bus_yard", "crew": [ids[0], ids[1], ids[3]]})
	sim.guards.by_id(ids[3]).hp = 0
	check(home(sim) and trips.parts == {"motor": 4}, "he fell before the edge: the plain prize")

func _what_comes_home() -> void:
	var sim := place()
	var trips = sim.trips
	check(trips.find_of("old_barracks", 0) == {"gun_parts": 6} and trips.find_of("old_barracks", 2) == {"gun_parts": 12} and trips.find_of("old_barracks", 0, true) == {"gun_parts": 9}, "goods: half as much more for a stage or an Engineer")
	check(trips.find_of("rail_tunnel", 0, false, true) == {"sinew": 5, "plate": 5, "gland": 5} and trips.coins_of("rail_tunnel", 0, true) == 75, "all handled: half as much again")
	for nest in sim.nests.nests:
		nest["cleared"] = true
	with(sim, ["shooter", "shooter", "shooter", "shooter", "shooter", "shooter"])
	for g in sim.guards.units:
		g.fights = 6
	sim.spoils.have = {}
	for id in ["old_barracks", "rail_tunnel", "power_dam"]:
		for good in trips.pack_of(id, 0):
			sim.inventory.receive_worker(good, 40)
		var guns: int = sim.inventory.stock_of("gun_parts")
		var steel: int = sim.inventory.stock_of("steel") + int(sim.inventory._cache.get("steel", 0))
		check(trips.send(id, 0, 0, {}, trips.fill(id, 0))["ok"] and home(sim), "%s: there and back" % id)
		match id:
			"old_barracks":
				check(sim.inventory.stock_of("gun_parts") + int(sim.inventory._cache.get("gun_parts", 0)) > guns, "gun parts")
			"rail_tunnel":
				check(int(sim.spoils.have.get("sinew", 0)) >= 3 and int(sim.spoils.have.get("gland", 0)) >= 3, "what monsters leave")
			"power_dam":
				check(sim.inventory.stock_of("steel") + int(sim.inventory._cache.get("steel", 0)) > steel, "rare goods")
	var ids: Array = sim.guards.units.map(func(one): return one.id)
	var record: Dictionary = trips.snapshot()
	check(Trips.valid_data(record, ids, sim.config["content"], sim.workers.size()), "it can be saved")
	trips.rests = {}
	trips.send("bus_yard", 3)
	record = trips.snapshot()
	record["trip"].erase("full")
	check(Trips.valid_data(record, ids, sim.config["content"], sim.workers.size()), "a trip from an older save loads")
	trips.restore(record)
	check(trips.trip["full"] == false and home(sim), "and comes home")
	record["trip"]["full"] = 3
	check(not Trips.valid_data(record, ids, sim.config["content"], sim.workers.size()), "nonsense does not")

func _practice_land() -> void:
	var sim := place()
	sim.settlement.land.number = 0
	check(sim.trips.dangers_of("bus_yard", 5).is_empty() and not sim.trips.here("old_barracks") and sim.trips.find_of("rail_tunnel", 0) == {"motor": 1, "gauge": 1}, "the practice land is as it was")
	check(sim.trips.view(3)["places"].size() == 5, "with its five places")
