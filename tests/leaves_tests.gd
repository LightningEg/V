extends "res://tests/meaning_tests.gd"
## What beaten attackers leave (owner, 2026-12-28: "Attacks leave a prize", "A clean defence"). Simulation only; desktop /
## headless.

func _run() -> void:
	_what_they_leave()
	_clean_or_not()
	_nothing()
	_kept()
	print("What attackers leave: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## A big attack is here, its leftovers as given.
func attacked(leaves := {"sinew": 3, "gun_parts": 5}):
	var sim := place()
	sim.raids.enabled = true
	sim.raids.clock = 900.0
	sim.raids._arrive()
	sim.raids.raid["leaves"] = leaves.duplicate()
	sim.raids.raid["boss"] = ""
	sim.spoils.have = {}
	return sim

func beat(sim) -> Dictionary:
	sim.drain_events()
	sim.raids.queue = []
	sim.raids.units = []
	sim.raids._end(true)
	return sim.drain_events().filter(func(e): return e["type"] == "raid_over")[0]

func all_of(sim, good: String) -> int:
	return sim.inventory.stock_of(good) + int(sim.inventory._cache.get(good, 0)) + int(sim.inventory.cargo_snapshot().get(good, 0))

func _what_they_leave() -> void:
	var sim := place()
	var leaves: Dictionary = sim.spoils.raid_leaves(["runner", "leaper", "bearer", "crusher", "walker"], 40)
	check(leaves.get("sinew", 0) == 2 and leaves.get("plate", 0) == 6 and not leaves.has("gland"), "of those who came (%s)" % str(leaves))
	check(leaves == sim.spoils.raid_leaves(["runner", "leaper", "bearer", "crusher", "walker"], 40), "the same however often it is asked")
	var seen := {"gun_parts": 0, "part": 0, "nothing": 0}
	for i in 200:
		sim.raids.count = i
		var one: Dictionary = sim.spoils.raid_leaves(["walker"], 40)
		if one.is_empty():
			seen["nothing"] += 1
		elif one.has("gun_parts"):
			seen["gun_parts"] += 1
			check(one == {"gun_parts": 5}, "gun parts by strength")
		else:
			seen["part"] += 1
			check(one.values() == [1] and sim.trips.part_rules().has(one.keys()[0]), "a machine part there is")
	check(seen["gun_parts"] > 35 and seen["part"] > 20 and seen["nothing"] > 70, "now and then (%s)" % str(seen))
	sim.raids.danger = 8.0
	var tiers := {}
	for i in 60:
		sim.raids.count = i
		for id in sim.spoils.raid_leaves(["walker"], 40):
			tiers[sim.trips.tier_of(id) if id != "gun_parts" else 0] = true
	check(tiers.has(3) and not tiers.has(1), "a better part from the more dangerous (%s)" % str(tiers.keys()))

func _clean_or_not() -> void:
	var sim = attacked()
	var guns := all_of(sim, "gun_parts")
	var coins: int = sim.neighbors.coins
	var points := int(sim.raids.raid["points"])
	check(sim.raids.view()["leaves"] == {"sinew": 5, "gun_parts": 8} and sim.raids.view()["clean"], "the page shows it as it stands")
	var told := beat(sim)
	check(told["clean"] and told["leaves"] == {"sinew": 5, "gun_parts": 8} and sim.spoils.have == {"sinew": 5} and all_of(sim, "gun_parts") == guns + 8, "nothing broken: half as much again")
	check(sim.neighbors.coins == coins + ceili(points * 1.5) and told["better"] == ["sinew"], "coins too, and a new level is told")
	sim = attacked({"sinew": 3, "motor": 1})
	points = int(sim.raids.raid["points"])
	coins = sim.neighbors.coins
	sim.raids.raid["lost"] = 1
	check(not sim.raids.view()["clean"], "something broke")
	told = beat(sim)
	check(not told["clean"] and told["leaves"] == {"sinew": 3, "motor": 1} and sim.trips.parts == {"motor": 1} and sim.neighbors.coins == coins + points, "the plain prize")

func _nothing() -> void:
	# What if they are paid off, walk away, or it is the practice land?
	for bought in [true, false]:
		var sim = attacked()
		sim.raids._end(false, bought)
		check(sim.spoils.have.is_empty(), "%s: nothing" % ("paid off" if bought else "they walked away"))
	var sim := place()
	sim.settlement.land.number = 0
	check(sim.spoils.raid_leaves(["runner"], 40).is_empty(), "nothing in the practice land")
	sim.raids.enabled = true
	sim.raids.clock = 900.0
	sim.raids._arrive()
	check(not sim.raids.raid.has("leaves") and beat(sim)["leaves"].is_empty(), "and its attacks end as before")

func _kept() -> void:
	var sim = attacked()
	var content: Dictionary = sim.config["content"]["combat"]
	var record: Dictionary = sim.raids.snapshot()
	check(Raids.valid_data(record, content), "it can be saved in the middle of it")
	for wrong in [{"sinew": -1}, {"sinew": 1.5}, {3: 1}, 7]:
		var bad := record.duplicate(true)
		bad["raid"]["leaves"] = wrong
		check(not Raids.valid_data(bad, content), "refused: %s" % str(wrong))
	record["raid"]["leaves"]["wheel"] = 2
	sim.raids.restore(record)
	check(sim.raids.raid["leaves"] == {"sinew": 3, "gun_parts": 5}, "what nobody knows is left out")
	record["raid"].erase("leaves")
	sim.raids.restore(record)
	check(beat(sim)["leaves"].is_empty(), "an attack from an older save ends as it began")
