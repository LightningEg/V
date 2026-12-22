extends "res://tests/automation_tests.gd"
## The whole loop of 2026-12-22 in one town, with the commands the screens send: a village asks, the player accepts,
## the town makes the goods, a Trader and then the hero bring them, gifts and a star arrive, a skill opens a recipe,
## a machine changes to it and works, the game is saved, loaded and goes on the same, and the skill is taken back.
## Fixtures: land, machines and raw goods are given. Experience, gifts, coins and stars are all earned here.
const TEACH := {"make": ["m_hands", "m_furn"]}

func _run() -> void:
	root.size = Vector2i(540, 960)
	var world := MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = SAVE_PATH
	Save.clear(SAVE_PATH)
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	_play(world)
	Save.clear(SAVE_PATH)
	world.queue_free()
	await process_frame
	print("Order loop: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func order(world: World, action: String, id: String, more: Dictionary = {}) -> Dictionary:
	return world.sim.apply({"cmd": "order", "action": action, "id": id}.merged(more))

func shown(world: World, id: String) -> Array:
	return world.sim.village_orders.view(id).get("lines", []).map(func(l): return "%s %d/%d" % [l["good"], l["done"], l["need"]])

## Raw goods as if the Gatherers had brought them. Nothing that a machine makes is ever given here.
func raw(sim) -> void:
	for good in ["wood", "scrap", "food", "water", "stone", "flax"]:
		var low: int = 30 - sim.inventory.stock_of(good)
		if low > 0:
			sim.inventory.receive_worker(good, low)

func days(world: World, most: int, until: Callable) -> int:
	var sim = world.sim
	for day in most:
		raw(sim)
		for i in sim.clock.ticks_per_day:
			if until.call():
				return day
			sim.step()
		world._apply_sim_events()
	return most if until.call() else -1

func finished(sim, id: String) -> int:
	return int(sim.village_orders.finished.get(id, 0))

func owned(sim) -> Dictionary:
	var out: Dictionary = sim.inventory.stock_snapshot()
	for pile in [sim.inventory.cargo_snapshot()] + sim.stations.values().map(func(s): return s.input) + sim.stations.values().map(func(s): return s.output) + sim.workers.map(func(w): return {w.cargo_kind: w.cargo}):
		for good in pile:
			if out.has(good):
				out[good] += int(pile[good])
	return out

func _play(world: World) -> void:
	var sim = world.sim
	# Side by side, as the player would buy them: the save checks the order.
	for section in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(0, 0), Vector2i(2, 0), Vector2i(0, 2), Vector2i(2, 2)]:
		sim.settlement.owned[section] = true
	for i in 7:
		sim.debug_admit_survivor()
	for kind in ["warehouse", "warehouse", "warehouse", "trading_post", "sawmill", "kiln", "smelter", "workshop", "loom", "bakery", "house", "house"]:
		check(put(sim, kind, Vector2i(16, 8)).x >= 0, "fixture: %s stands" % kind)
	sim.housing.refresh()
	world._rebuild_buildings()
	for i in sim.workers.size():
		sim.apply({"cmd": "faction", "action": "assign", "id": i, "value": "trader" if i == 0 else ("hauler" if i in [1, 2] else "maker"), "quantity": 1})
	for good in ["bread", "planks"]:
		sim.inventory.receive_worker(good, 10)

	# 1. A village is opened by walking to its stall, and asks at once.
	var id: String = sim.neighbors.order[0]
	var home: Vector3 = sim.hero.position
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	sim.hero.teleport(sim.neighbors.post(id) + Vector3.UP * home.y)
	sim.step()
	sim.neighbors.visit_stall()
	check(sim.village_orders.open.has(id) and not sim.village_orders.accepted(id), "%s is open and asks for %s" % [id, str(shown(world, id))])
	sim.hero.teleport(home)
	var first: Dictionary = sim.village_orders.view(id)
	var coins: int = sim.neighbors.coins

	# 2. Accept and send the Trader; the town makes what is missing.
	check(order(world, "accept", id, {"on": true})["ok"], "accepted")
	var status: Dictionary = sim.village_orders.view(id)["status"]
	check(status["kind"] == "send" and status["trader"] == 0, "the row offers the free Trader (%s)" % str(status))
	check(order(world, "route", id, {"trader": status["trader"]})["ok"], "he gets the route")
	var took := days(world, 20, func(): return finished(sim, id) == 1)
	check(took >= 0, "goods are made and the Trader delivers in %d days (%s)" % [took, str(shown(world, id))])
	check(sim.village_orders.gifts == {first["gift"]: first["gifts"]}, "the gift arrives (%s)" % str(sim.village_orders.gifts))
	check(sim.neighbors.coins >= coins + int(first["coins"]), "all promised coins are paid (%d -> %d, promised %d)" % [coins, sim.neighbors.coins, first["coins"]])
	check(sim.skills.xp["trade"] >= int(first["coins"]) + 20 * int(first["gifts"]) and sim.skills.level("trade") >= 1 and sim.skills.points() >= 1, "Trade grew and a star came (%s)" % str(sim.skills.xp))

	# 3. The next order comes at dawn; this time the hero carries it.
	check(days(world, 2, func(): return sim.village_orders.open.has(id)) >= 0, "the next order comes at dawn: %s" % str(shown(world, id)))
	for r in sim.neighbors.routes.duplicate():
		sim.neighbors.set_trader(int(r["id"]), -1)
	order(world, "accept", id, {"on": true})
	var trips := 0
	while finished(sim, id) == 1 and trips < 12:
		trips += 1
		days(world, 1, func(): return false)
		# To the store that holds most of it, like the player.
		var good := str(sim.village_orders.open[id]["lines"].filter(func(l): return l["done"] < l["need"])[0]["good"])
		var stores: Array = sim.inventory.holder_ids()
		stores.sort_custom(func(a, b): return sim.inventory.held(a, good) > sim.inventory.held(b, good))
		sim.hero.teleport(sim.job_board.holder_point(stores[0]) * Vector3(1, 0, 1) + Vector3.UP * home.y)
		sim.apply({"cmd": "hero", "action": "return_supplies"})
		sim.apply({"cmd": "hero", "action": "deposit"})
		if sim.apply({"cmd": "hero", "action": "fetch_order"})["ok"]:
			sim.hero.teleport(sim.neighbors.post(id) + Vector3.UP * home.y)
			var bag: int = sim.inventory.cargo_total()
			var given := order(world, "give", id)
			check(given["ok"] and sim.inventory.cargo_total() < bag, "the hero gives (%s)" % given["reason"])
			sim.hero.teleport(home)
	check(finished(sim, id) == 2 and sim.village_orders.gifts[first["gift"]] >= 2, "the hero finishes an order in %d trips" % trips)
	world._apply_sim_events()

	# 4. Work in the machines brings Make to level 2; two skills are learned, the second opens Furniture.
	var shop = null
	for st in sim.stations.values():
		if st.kind == "workshop":
			shop = st
	check(not sim.switch_recipe(shop.id, "furniture")["ok"], "Furniture is still locked")
	took = days(world, 40, func(): return sim.skills.level("make") >= 2)
	check(took >= 0, "Make reaches level 2 in %d more days of work (day %d, %s)" % [took, sim.clock.day_index(), str(sim.skills.xp)])
	for perk in TEACH["make"]:
		var waited := days(world, 20, func(): return sim.skills.problem(perk) == "")
		var done: Dictionary = world.world_skills.skills_command({"cmd": "skills", "action": "learn", "id": perk})
		check(done["ok"], "%s learned after %d days (%s)" % [perk, waited, done["reason"]])

	# 5. The Workshop changes to the new recipe with goods in it; nothing is lost; goods come out.
	var had := owned(sim)
	var switched: Dictionary = sim.apply({"cmd": "jobs", "action": "recipe", "station": shop.id, "recipe": "furniture"})
	check(switched["ok"] and shop.recipe_id == "furniture" and owned(sim) == had, "the Workshop changes and no good is lost (%s)" % switched["reason"])
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "furniture", "qty": 30})
	took = days(world, 12, func(): return sim.inventory.stock_of("furniture") >= 2)
	check(took >= 0, "Furniture comes out in %d days" % took)

	# 6. Save, load, go on: twice the same.
	check(world.save_checkpoint(SAVE_PATH), "saved")
	var before: Dictionary = sim.state_parts()
	check(world.load_checkpoint(SAVE_PATH), "loaded")
	var after: Dictionary = world.sim.state_parts()
	check(before["village_orders"] == after["village_orders"] and before["skills"] == after["skills"] and before["ledger"] == after["ledger"], "orders, gifts, skills and goods are the same")
	var digests: Array = []
	for i in 2:
		check(world.load_checkpoint(SAVE_PATH), "loaded again")
		for k in 1500:
			world.sim.step()
		digests.append(world.sim.state_digest())
	check(digests[0] == digests[1], "both go on the same for 1500 steps")
	check(sim == world.sim and world.save_checkpoint(SAVE_PATH), "and the town saves again")

	# 7. Take the skill back: the machine returns to its first recipe, the goods stay, the star comes back.
	for st in sim.stations.values():
		if st.kind == "workshop":
			shop = st
	had = owned(sim)
	var stars: int = sim.skills.points()
	var back: Dictionary = world.world_skills.skills_command({"cmd": "skills", "action": "forget", "id": "m_furn"})
	check(back["ok"] and shop.recipe_id == "tools" and sim.skills.points() == stars + 1 and owned(sim) == had, "taken back: tools again, one star more, no good lost (%s)" % back["reason"])
	check(days(world, 2, func(): return false) == -1 and world.save_checkpoint(SAVE_PATH) and world.load_checkpoint(SAVE_PATH), "the town goes on, saves and loads")
