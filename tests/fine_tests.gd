extends "res://tests/meaning_tests.gd"
## Fine goods (owner, 2026-12-28): how often a machine makes a fine piece, weapons that begin at II, double pay.
## Simulation only; desktop / headless.
const FineGoods = preload("res://scripts/sim/sim_fine.gd")

func _run() -> void:
	_how_often()
	_a_weapon()
	_a_sale()
	_kept_safe()
	print("Fine goods: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func a_saw(sim, level: int):
	for st in sim.stations.values():
		if st.recipe_out.has("planks"):
			st.level_now = level
			return st
	return null

func _how_often() -> void:
	var sim := place()
	var saw = a_saw(sim, 2)
	check(saw != null, "a Sawmill stands there")
	if saw == null:
		return
	check(sim.fine.share(saw) == 0.0, "none below level 3")
	saw.level_now = 3
	var plain: float = sim.fine.share(saw)
	saw.level_now = 8
	var best: float = sim.fine.share(saw)
	check(plain > 0.0 and best > plain, "the better the machine the more often (%.3f, %.3f)" % [plain, best])
	sim.masters.better["sawmill"] = [1000, 0.0]
	check(sim.fine.share(saw) <= 0.12, "never more than the most")
	sim.masters.better.erase("sawmill")
	# A thousand batches at once count like a thousand one by one, and there is an end.
	sim.fine._seen[saw.id] = saw.cycles
	sim.clock.ticks = 20
	var stock: int = sim.inventory.stock_of("planks")
	saw.cycles += 100
	sim.fine.step()
	check(sim.fine.have.get("planks", 0) == floori(best * 100.0 + 0.0001) and sim.inventory.stock_of("planks") == stock, "by count, and no goods out of nothing (%s)" % str(sim.fine.have))
	check(sim.drain_events().any(func(e): return e["type"] == "first_fine"), "the first one is told")
	saw.cycles += 100000
	sim.fine.step()
	check(sim.fine.have["planks"] == 20, "twenty of a good at most")
	saw.cycles = 0 # what if the machine was built anew?
	sim.fine.step()
	check(sim.fine.have["planks"] == 20 and sim.fine._seen[saw.id] == 0, "a new machine begins at nothing")
	sim.settlement.land.number = 0
	check(sim.fine.share(saw) == 0.0 and sim.fine.there("planks") == 0, "nothing in the practice land")

func _a_weapon() -> void:
	var sim := place()
	check(sim.fine.wanted_by("rifle") == {"good": "tools", "n": 2} and sim.fine.wanted_by("sniper") == {"good": "steel", "n": 3} and sim.fine.wanted_by("vest").is_empty(), "the dearest good, three at most; weapons only")
	sim.fine.have = {"tools": 1}
	var one: Dictionary = sim.gear.buy("rifle")
	check(one["ok"] and sim.gear.mark_of(one["item"]) == 1 and sim.fine.have == {"tools": 1}, "too few: a plain one, the fine one stays (%s)" % str(one))
	sim.fine.have = {"tools": 5}
	var tools: int = sim.inventory.available("tools")
	var two: Dictionary = sim.gear.buy("rifle")
	check(two["ok"] and sim.gear.mark_of(two["item"]) == 2 and sim.fine.have == {"tools": 3} and sim.inventory.available("tools") == tools - 2, "it starts as II for the same price")
	# What if fine ones are counted but the store is empty and coins pay?
	for id in sim.inventory._order.duplicate():
		sim.inventory.take_from_holder(id, "tools", 100000)
	check(sim.fine.there("tools") == 0, "none in the store, none to use")
	sim.neighbors.coins = 100000
	var three: Dictionary = sim.gear.buy("rifle", true)
	check(three["ok"] and sim.gear.mark_of(three["item"]) == 1, "bought with coins: a plain one")

func _a_sale() -> void:
	var sim := place()
	sim.fine.have = {"tools": 5, "bread": 2}
	check(sim.fine.sold("tools", 10, 200) == {"n": 3, "coins": 60} and sim.fine.have == {"tools": 2, "bread": 2}, "double for the fine ones, two are kept for a weapon")
	check(sim.fine.sold("tools", 10, 200) == {"n": 0, "coins": 0}, "the kept ones are not sold")
	check(sim.fine.sold("bread", 1, 4) == {"n": 1, "coins": 4} and sim.fine.have["bread"] == 1, "never more than were sold")
	check(sim.fine.sold("wood", 5, 5)["n"] == 0, "nothing of what is never fine")

func _kept_safe() -> void:
	var sim := place()
	var content: Dictionary = sim.config["content"]
	check(sim.fine.snapshot().is_empty(), "nothing yet: nothing in the save")
	sim.fine.told = true
	sim.fine.have = {"tools": 4}
	sim.fine.work = {"tools": 0.5}
	var record: Dictionary = sim.fine.snapshot()
	check(FineGoods.valid_data(record, content) and FineGoods.valid_data({}, content), "with and without")
	for bad in [{"have": {"wood": 1}}, {"have": {"tools": 0}}, {"have": {"tools": 21}}, {"work": {"tools": 1.0}}, {"work": {"tools": NAN}}, {"more": 1}, 3]:
		check(not FineGoods.valid_data(bad, content), "refused: %s" % str(bad))
	sim.fine.have = {}
	sim.fine.restore(record)
	check(sim.fine.have == {"tools": 4} and sim.fine.work == {"tools": 0.5} and sim.fine.told, "back as it was")
