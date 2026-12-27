extends "res://tests/lines_tests.gd"
## Owner, 2026-12-26, at 32 people: every store holds the goods of the whole town; Drop points only take goods in, with no
## cart; a good can be kept safe, in units or as a share of storage, counting only what is free; building sites get their
## goods first; prices grow slowly; more people, more scrap; one tap repairs everything. Desktop / headless.
const HeroWork := preload("res://scripts/sim/sim_hero_work.gd")
const Hubs := preload("res://scripts/sim/sim_hubs.gd")
const Card := preload("res://scripts/ui/card_data.gd")
const StockPage := preload("res://scripts/ui/stock_page.gd")
const STORES := "res://tests/fixtures/stores_before.save"
## What that save held in stores and on its cart (written by the version before).
const HELD := {"wood": 85, "scrap": 66, "food": 34, "planks": 120, "fuel": 5, "metal": 5, "tools": 5, "medicine": 5, "components": 5, "cloth": 5, "bricks": 5, "clothes": 5, "steel": 5}

func _run() -> void:
	_one_stock()
	_drop_point()
	_safe()
	_safe_machine()
	_sites_first()
	_prices()
	_scrap()
	_two_ways()
	_repair_all()
	_arm()
	await _old_save()
	await _pages()
	print("Shared store: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func safe(sim, good: String, what: Dictionary) -> Dictionary:
	return sim.apply({"cmd": "jobs", "action": "safe", "good": good}.merged(what))

func _one_stock() -> void:
	var sim := quiet()
	var led = sim.inventory
	var b := built(sim, "warehouse", Vector3(10, 0, 10))
	var store: String = sim.settlement.holder_id("warehouse", b["anchor"])
	led.take_from_holder("hq", "furniture", 9999)
	for good in ["bricks", "medicine", "cloth"]:
		led.take_from_holder("hq", good, 9999)
	var room: int = led.free_storage()
	check(led.held(store, "wood") == led.stock_of("wood") and led.held("hq", "wood") == led.stock_of("wood"), "every store reaches all of the wood")
	check(led.holder_free(store) == room and led.holder_free("hq") == room and room > 0, "and all of the room")
	var under: int = led.holder_capacity(store) - led.holder_total(store)
	check(led.receive_worker("wood", under + 50, store) == under + 50, "more than fits under one roof goes in at its door")
	var all: int = led.stock_of("wood")
	check(led.take_from_holder(store, "wood", all) == all - int(led.reserves.get("wood", 0)), "and comes out again there, but for the reserve")
	sim.hero.teleport(sim.job_board.holder_point(store))
	check(HeroWork.takeable(sim, store).has("steel"), "the hero takes anything at any Warehouse")

func _drop_point() -> void:
	var sim := quiet()
	var led = sim.inventory
	var before: int = led.storage_capacity
	var b := built(sim, "drop_point", Vector3(-8, 0, 12))
	var id: String = sim.settlement.holder_id("drop_point", b["anchor"])
	check(led.has_holder(id) and led.holder_capacity(id) == 0 and led.storage_capacity == before, "a Drop point adds no room")
	check(sim.settlement.max_level("drop_point") == 1, "and has no levels")
	for good in led.cargo_snapshot():
		led.remove_cargo(good, int(led.cargo_snapshot()[good]))
	led.accept_cargo({"wood": 9})
	var wood: int = led.stock_of("wood")
	sim.hero.teleport(Vector3(b["access"].x, 0, b["access"].z))
	check(HeroWork.storage_in_reach(sim) == id, "the hero stands at it")
	check(HeroWork.deposit(sim)["ok"] and led.stock_of("wood") == wood + 9 and led.cargo_total() == 0, "what he leaves there is in storage at once")
	# Owner, 2026-12-26: "the drop points should act as hauling points so i can take stuff from there".
	var all: int = led.stock_total() + led.cargo_total()
	check(HeroWork.takeable(sim, id).has("wood") and HeroWork.take(sim, "wood", 5)["ok"] and led.cargo_snapshot().get("wood", 0) == 5 and led.stock_of("wood") == wood + 4, "and he can take goods out of storage there")
	check(led.stock_total() + led.cargo_total() == all and led.holder_total(id) == 0, "nothing is made or lost by it")
	check(Hubs.pickup(sim, Vector3(b["access"].x, 0, b["access"].z)) == id, "Haulers fetch goods there too")

func _safe() -> void:
	var sim := quiet()
	var led = sim.inventory
	var board = sim.job_board
	check(safe(sim, "metal", {"amount": 200})["ok"] and board.safe_of("metal") == 200, "keep 200 metal")
	check(safe(sim, "planks", {"share": 10})["ok"] and board.safe_of("planks") == ceili(led.storage_capacity * 0.1), "keep a tenth of storage in planks")
	var was: int = board.safe_of("planks")
	built(sim, "warehouse", Vector3(10, 0, 10))
	check(board.safe_of("planks") > was, "a share grows with the storage")
	for bad in [{"amount": -1}, {"amount": 10000}, {"share": 101}, {"amount": 2.5}, {}]:
		check(not safe(sim, "metal", bad)["ok"] and board.safe_of("metal") == 200, "refused: %s" % str(bad))
	check(not safe(sim, "gold", {"amount": 5})["ok"], "refused: no such good")
	check(safe(sim, "metal", {"amount": 0})["ok"] and not board.safe.has("metal"), "0 lifts it")

## "I have 10, 5 reserved: free is 5, so it should make 5 more."
func _safe_machine() -> void:
	var t := town_with("smelter", 3)
	var sim = t[0]
	var led = sim.inventory
	var board = sim.job_board
	var steel = sim.lines(t[1])[1]
	var iron = sim.stations[t[1]]
	led.reserves["metal"] = 0
	led.take_from_holder("hq", "metal", led.stock_of("metal") - 10)
	led.reserve_for_site("x", {"metal": 5})
	safe(sim, "metal", {"amount": 10})
	check(led.available("metal") == 5 and board.unsafe("metal") + board._on_the_way_in("metal") == 5, "10 there, 5 set aside for building: 5 more are wanted to keep 10")
	check(board.for_machines(steel, "metal") == 0, "steel gets no metal below that")
	sim.job_board.forget()
	check(not board.has_limit("metal") or board.base_limit("metal") >= 15, "and the Smelter goes on until 10 are free (limit %d)" % board.base_limit("metal"))
	led.receive_worker("metal", 12, "hq")
	board.forget()
	check(board.for_machines(steel, "metal") == 7, "of 17 free it may use 7 (%d)" % board.for_machines(steel, "metal"))
	check(sim.village_orders.for_traders("metal") <= 7, "Traders carry none of it off either")
	check(iron.recipe_out.has("metal"), "fixture: the first line makes metal")
	led.release_site("x")
	# A price the player pays himself may use it.
	check(led.available("metal") == 22, "building and prices still have all of it")
	# Played: the machine never takes the last ones.
	board.max_stock["metal"] = 0
	var low := 999
	for i in 900:
		sim.step()
		low = mini(low, led.available("metal"))
	check(low >= 10, "a minute and a half of work: never fewer than 10 free (%d)" % low)

func _sites_first() -> void:
	var sim := quiet()
	var board = sim.job_board
	check(board.load_order[0] == "sites", "goods for building sites are carried first")
	var cell: Vector2i = sim.settlement.nearest_valid_cell("shelter", Vector3(6, 0, 14))
	sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": cell, "rotated": false})
	var done := until(sim, func(): return sim.settlement.building_count("shelter") > 0 and sim.site_ids().is_empty(), 2400)
	check(done, "a Shelter stands within four minutes with nobody helping")

func _prices() -> void:
	var sim := quiet()
	var town = sim.settlement
	for kind in ["sawmill", "house", "warehouse", "scrap_yard"]:
		check(town._times(kind, 1, 40) <= 3.0, "%s: never more than three times the first price" % kind)
	check(town._times("sawmill", 1, 1) <= 1.25 and town._times("sawmill", 5, 0) <= 1.5, "the next one and the last level cost a little more, not double")
	for i in 60:
		sim.skills.perks["x%d" % i] = 1
	check(sim.skills.dearer() <= 1.4, "sixty skills later everything costs at most 1.4 times as much")

func _scrap() -> void:
	var sim := quiet()
	var few := new_piles(sim)
	while sim.workers.size() < 32:
		sim.workers.append(sim.workers[0]) # only the count matters here
	var many := new_piles(sim)
	check(few == 3 and many == 7, "half a day brings %d piles to a small town and %d to 32 people" % [few, many])

func new_piles(sim) -> int:
	for id in sim.fields.order.duplicate():
		if sim.fields.nodes[id]["kind"] == "scrap":
			sim.fields.nodes.erase(id)
			sim.fields.order.erase(id)
	sim.clock.ticks = 0
	sim.fields._new_scrap(sim.settlement)
	return sim.fields.live_count("scrap", true)

## Owner, 2026-12-26: "it is hard to know if i am using materials or coins". Two buttons, two ways to pay.
func _two_ways() -> void:
	var sim := quiet()
	var gear = sim.gear
	sim.neighbors.coins = 1000
	for good in ["cloth", "scrap", "metal", "planks"]:
		sim.inventory._take(good, 9999)
	var boots: Dictionary = gear.rule("boots")["cost"]
	var all: int = gear.price(boots)["missing"]
	check(all > 0 and gear.price(boots)["ok"] and not gear.price(boots)["own"], "with no goods boots can only be had for coins (%d)" % all)
	check(not sim.apply({"cmd": "gear", "action": "buy", "kind": "boots"})["ok"] and sim.neighbors.coins == 1000, "the plain button takes no coins, ever")
	check(sim.apply({"cmd": "gear", "action": "buy", "kind": "boots", "coins": true})["ok"] and sim.neighbors.coins == 1000 - all, "the coin button takes what it says")
	for good in boots:
		sim.inventory.receive_worker(good, int(boots[good]) + int(sim.inventory.reserves.get(good, 0)))
	var coins: int = sim.neighbors.coins
	check(gear.price(boots)["own"] and sim.apply({"cmd": "gear", "action": "buy", "kind": "boots"})["ok"] and sim.neighbors.coins == coins, "with the goods there the plain button does it, for no coins")
	for good in ["cloth", "scrap", "metal", "planks"]:
		sim.inventory._take(good, 9999)
	for id in gear.items:
		gear.items[id]["wear"] = int(gear.most_wear(id) * 0.8)
	check(gear.repair_plan()["ids"].is_empty() and gear.repair_plan(true)["ids"].size() == gear.items.size(), "repair all: nothing for goods, everything for coins")
	check(not sim.apply({"cmd": "gear", "action": "repair_all"})["ok"] and sim.neighbors.coins == coins, "and the plain button leaves the coins alone")
	var due: int = gear.repair_plan(true)["coins"]
	check(sim.apply({"cmd": "gear", "action": "repair_all", "coins": true})["ok"] and sim.neighbors.coins == coins - due and gear.damaged().is_empty(), "for %d coins all is repaired" % due)
	# What is always kept has to be gathered: more Gatherers when jobs are balanced.
	var Commands = load("res://scripts/sim/sim_commands.gd")
	var before: int = Commands.gatherers_needed(sim, true)
	safe(sim, "scrap", {"amount": 200})
	check(Commands.gatherers_needed(sim, true) > before, "keeping 200 scrap calls for more Gatherers (%d, then %d)" % [before, Commands.gatherers_needed(sim, true)])

func _repair_all() -> void:
	var sim := quiet()
	var gear = sim.gear
	sim.neighbors.coins = 0
	var mine: int = gear.worn["weapon"]
	var spare: int = gear.add("rifle")
	var vest: int = gear.add("vest")
	gear.items[mine]["wear"] = 80
	gear.items[spare]["wear"] = 9999
	check(gear.damaged() == [mine, spare], "what the hero wears comes first")
	var plan: Dictionary = gear.repair_plan()
	var before: Dictionary = sim.inventory.stock_snapshot()
	var done: Dictionary = sim.apply({"cmd": "gear", "action": "repair_all"})
	check(done["ok"] and gear.damaged().is_empty(), "one tap repairs everything (%s)" % done["reason"])
	check(plan["cost"].keys().all(func(good): return sim.inventory.stock_of(good) == int(before[good]) - int(plan["cost"][good])), "for exactly the price it said")
	check(not sim.apply({"cmd": "gear", "action": "repair_all"})["ok"], "nothing left to repair")
	gear.items[mine]["wear"] = 80
	gear.items[vest]["wear"] = 9999
	sim.inventory.reserves = {}
	for good in ["scrap"]:
		sim.inventory.take_from_holder("hq", good, 9999)
	done = sim.apply({"cmd": "gear", "action": "repair_all"})
	check(done["ok"] and gear.items[mine]["wear"] == 0 and gear.damaged() == [vest], "what cannot be paid waits, the rest is repaired (%s)" % done["reason"])

func _arm() -> void:
	var sim := quiet()
	sim.neighbors.coins = 9999
	var kind := ""
	for k in sim.guards.cfg["guards"]:
		if sim.guards.hire_problem(k) == "":
			kind = k
			break
	sim.apply({"cmd": "guards", "action": "hire", "kind": kind})
	var g = sim.guards.own()[0]
	sim.gear.items[g.gun]["wear"] = 9999
	var fresh: int = sim.gear.add(str(sim.gear.items[g.gun]["kind"]))
	check(sim.apply({"cmd": "gear", "action": "arm_best"})["ok"] and g.gun == fresh, "a guard with a broken gun gets the good spare one")
	check(not sim.apply({"cmd": "gear", "action": "arm_best"})["ok"], "and keeps it")

func _old_save() -> void:
	var w = await scene_world()
	DirAccess.copy_absolute(ProjectSettings.globalize_path(STORES), ProjectSettings.globalize_path(w.save_path))
	var staged: Dictionary = Save.read_best(w.save_path, w.config)
	check(not staged.is_empty(), "a save with carts and full Drop points opens")
	if not staged.is_empty():
		var promised: int = staged["inventory"].site_reserved_total("wood")
		w._restore_session(staged)
		var led = w.sim.inventory
		var cache: Dictionary = led.cache_snapshot()
		var kept := true
		for good in led.KINDS:
			var now: int = led.stock_of(good) + int(cache.get(good, 0))
			if now != int(HELD.get(good, 0)):
				kept = false
				print("  ", good, " ", now, " of ", HELD.get(good, 0))
		check(kept, "not one unit is lost: what has no room waits in the cache")
		check(promised == 12 and led.site_reserved_total("wood") == 12, "what the building site was promised is still promised")
		check(led.stock_total() <= led.storage_capacity and w.sim.inventory.holder_ids().filter(func(id): return Hubs.is_drop_point(id)).all(func(id): return led.holder_total(id) == 0), "Drop points are empty and storage is not over full")
		check(w.sim.job_board.load_order[0] == "sites", "the old order of carrying becomes the new one")
		safe(w.sim, "scrap", {"share": 15})
		safe(w.sim, "metal", {"amount": 40})
		for i in 50:
			w.sim.step()
		var again: Dictionary = Save.decode(Save.capture(w).duplicate(true), w.config)
		check(not again.is_empty() and again["data"]["jobs"]["safe"] == {"scrap": {"share": 15}, "metal": {"n": 40}}, "it is saved again, with what is kept safe")
		for bad in [{"scrap": {"share": 200}}, {"scrap": {"n": -3}}, {"gold": {"n": 3}}, {"scrap": 5}]:
			var broken: Dictionary = Save.capture(w).duplicate(true)
			broken["jobs"]["safe"] = bad
			check(Save.decode(broken, w.config).is_empty(), "a damaged record is refused: %s" % str(bad))
	w.queue_free()
	await process_frame

func _pages() -> void:
	root.size = Vector2i(540, 960)
	var w = await scene_world()
	var sim = w.sim
	w.set_free_play(true)
	rich(sim, 60)
	var b := built(sim, "warehouse", Vector3(10, 0, 10))
	w.open_stock("planks")
	await process_frame
	var page = w.facts_panel.storage_box
	check(page.is_visible_in_tree() and page.has_node("Stock_planks") and page.has_node("Keep"), "the Storage page opens on a good")
	var before: int = sim.shelf.floor_of("planks")
	page.find_child("Floor", true, false).plus.pressed.emit()
	await process_frame
	check(sim.shelf.own["planks"].has("floor") and sim.shelf.floor_of("planks") > before, "+ on the floor keeps more (%d, then %d)" % [before, sim.shelf.floor_of("planks")])
	page.find_child("Ceiling", true, false).plus.pressed.emit()
	await process_frame
	check(sim.shelf.own["planks"].has("ceiling") and page.find_child("Stock_planks", true, false).find_child("Marks", true, false).text == "%d – %d" % [sim.shelf.floor_of("planks"), sim.shelf.ceiling("planks")], "the row says both")
	page.find_child("Lock", true, false).pressed.emit()
	await process_frame
	check(sim.job_board.safe_of("planks") == sim.shelf.floor_of("planks"), "locked: machines leave the floor")
	page.find_child("Automatic", true, false).pressed.emit()
	await process_frame
	check(sim.shelf.own.is_empty() and sim.shelf.floor_of("planks") == before and page.find_child("Automatic", true, false) == null, "one tap and the game works it out again")
	page.find_child("SellOver", true, false).pressed.emit()
	await process_frame
	check(not sim.shelf.sells, "selling above the ceiling can be turned off")
	check(StockPage._next(0, 1) == 1 and StockPage._next(10, 1) == 15 and StockPage._next(10, -1) == 9 and StockPage._next(15, -1) == 10 and StockPage._next(100, 1) == 100 and StockPage._next(0, -1) == 0, "steps are round numbers")
	w.set_management(false)
	var card: Dictionary = Card.building(w, sim.settlement.buildings.find(b), false)
	check(card["stock"].size() == sim.inventory.KINDS.filter(func(good): return sim.inventory.stock_of(good) > 0).size(), "the card of a Warehouse shows all goods of the town")
	check(w.get_node_or_null("Carts") == null, "there are no carts")
	# Gear: one button for all that is worn, small tiles, one open card.
	sim.gear.items[sim.gear.worn["weapon"]]["wear"] = 100
	for i in 6:
		sim.gear.items[sim.gear.add("rifle")]["wear"] = 50
	w.set_management(true, "gear")
	w._update_hud()
	await process_frame
	var gear = w.gear_panel
	check(gear.page.get_children().filter(func(x): return str(x.name).begins_with("Kind_") and not x.is_queued_for_deletion()).size() == 1, "one weapon is open, the others are tiles")
	gear.find_child("RepairAll", true, false).pressed.emit()
	await process_frame
	check(sim.gear.damaged().is_empty(), "Repair all on the page")
	w.queue_free()
	await process_frame
