extends SceneTree
## Owner, 2026-12-22: a big Warehouse, and Drop points whose carts bring goods to it by themselves.
## Drop here -> cart -> Warehouse, units conserved in every step, real routes, full storage, removal
## while a cart is out, protected goods, Camps and Gatherers using a Drop point, and save / load.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Autostore = preload("res://scripts/sim/sim_autostore.gd")
const Carts = preload("res://scripts/sim/sim_carts.gd")
const SAVE_PATH := "user://storage-routes-test.dat"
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

func _run() -> void:
	root.size = Vector2i(540, 960)
	_content()
	_claim_gate()
	_cart_trip()
	_warehouse_first()
	_full_storage()
	_protected_goods()
	_removed_while_out()
	_store_removed_while_out()
	_workers_use_it()
	_determinism()
	var world := MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = SAVE_PATH
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	_save(world)
	Save.clear(SAVE_PATH)
	world.queue_free()
	await process_frame
	print("Storage routes: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

# --- fixtures -------------------------------------------------------------------------------------
func town() -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 1)
	sim.settlement.owned[Vector2i(2, 0)] = true
	sim.settlement.owned[Vector2i(2, 1)] = true
	sim.inventory.reserves = {}
	for kind in Ledger.KINDS:
		sim.inventory._take(kind, 9999)
	return sim

func put(sim: SimWorld, kind: String, xs: Array, ys: Array) -> String:
	for x in xs:
		for y in ys:
			var cell := Vector2i(x, y)
			if sim.settlement.preview(kind, cell, false, [])["ok"]:
				var cost: Dictionary = sim.settlement.cost(kind)
				for good in cost:
					sim.inventory.receive_worker(good, int(cost[good]), Ledger.HQ_ID)
				if sim.settlement.place(kind, cell, false, []):
					sim.sync_stations()
					return sim.settlement.holder_id(kind, cell)
	return ""

func cell_of(id: String) -> Vector2i:
	var parts := id.split("_")
	return Vector2i(int(parts[parts.size() - 2]), int(parts[parts.size() - 1]))

## Every unit there is: stores, the backpack, people's hands and carts.
func all_units(sim: SimWorld) -> int:
	var total: int = sim.inventory.stock_total() + sim.inventory.cargo_total() + sim.carts.loaded_total()
	for w in sim.workers:
		total += int(w.cargo)
	return total

## Nobody works, so only the cart moves goods.
func idle(sim: SimWorld) -> void:
	for w in sim.workers:
		w.health_status = "injured"
		w.state = "injured"

func far_town() -> Dictionary:
	var sim := town()
	idle(sim)
	var store := put(sim, "warehouse", range(22, 15, -1), range(0, 7))
	var drop := put(sim, "drop_point", range(8, 16), range(8, 16))
	check(store != "" and drop != "", "fixture: a far Warehouse and a Drop point near HQ (%s, %s)" % [store, drop])
	return {"sim": sim, "store": store, "drop": drop}

func run(sim: SimWorld, seconds: float, until: Callable = Callable()) -> float:
	var steps := 0
	while steps * sim.fixed_step < seconds:
		if until.is_valid() and bool(until.call()):
			break
		sim.step()
		steps += 1
	return steps * sim.fixed_step

# --- checks ---------------------------------------------------------------------------------------
func _content() -> void:
	var sim := town()
	var t = sim.settlement
	var cap := func(kind: String) -> int: return int(t.level_spec(kind, 1)["capacity"])
	check(cap.call("warehouse") >= cap.call("depot") * 3 and cap.call("drop_point") <= cap.call("depot") and cap.call("drop_point") >= 2 * int(sim.config["player"]["backpack_capacity"]), "the Warehouse is much bigger than a Depot; a Drop point holds two full bags, no more than a Depot (%d / %d / %d)" % [cap.call("warehouse"), cap.call("depot"), cap.call("drop_point")])
	check(str(t.spec("warehouse")["name"]) == "Warehouse" and str(t.spec("depot")["name"]) == "Depot", "names: the big store is the Warehouse, the small one the Depot")
	check(int(t.level_spec("drop_point", t.max_level("drop_point"))["capacity"]) <= Carts.MAX_LOAD, "one cart load empties a Drop point at any level")
	var total := 0
	for good in t.cost("warehouse"):
		total += int(t.cost("warehouse")[good])
	check(total <= int(sim.config["economy"]["storage_capacity"]), "HQ alone can hold what the first Warehouse costs (%d)" % total)
	check(not t.spec("warehouse")["requires_blueprint"] and not t.spec("drop_point")["requires_blueprint"], "neither needs a blueprint")
	check(Hubs.is_hub("warehouse_1_1") and Hubs.is_hub("depot_1_1") and not Hubs.is_hub("drop_point_1_1") and not Hubs.is_hub("camp_1_1"), "Warehouses and Depots are hubs; Drop points and Camps are not")

func _claim_gate() -> void:
	var sim := town()
	check(not sim.settlement.has_store(), "HQ alone: no store built yet")
	put(sim, "drop_point", range(8, 16), range(8, 16))
	check(not sim.settlement.has_store(), "a Drop point is not a store")
	put(sim, "warehouse", range(22, 15, -1), range(0, 7))
	check(sim.settlement.has_store(), "a Warehouse counts as a store, like a Depot")

func _cart_trip() -> void:
	var f := far_town()
	var sim: SimWorld = f["sim"]
	var ledger = sim.inventory
	var before_capacity: int = ledger.holder_capacity(f["store"]) + ledger.holder_capacity(Ledger.HQ_ID) + ledger.holder_capacity(f["drop"])
	check(ledger.storage_capacity == before_capacity, "all three count in one storage number")
	# The hero stands at the Drop point and taps Deposit.
	sim.hero.position = ledger.holder_position(f["drop"])
	ledger.accept_cargo({"wood": 12, "scrap": 6})
	var total := all_units(sim)
	var done: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(done["ok"] and ledger.holder_total(f["drop"]) == 18 and ledger.cargo_total() == 0, "Deposit works at a Drop point (%s)" % str(done.get("reason", "")))
	var walk: float = Hubs.walk_seconds(sim, ledger.holder_position(f["drop"]), f["store"])
	var left_at := run(sim, 10.0, func(): return sim.carts.loaded_total() > 0)
	check(absf(left_at - Carts.LOAD_WAIT) <= 0.3, "the cart waits a moment for more goods, then leaves (%.1f s)" % left_at)
	check(ledger.holder_total(f["drop"]) == 0 and sim.carts.incoming("wood", f["store"]) == 12 and sim.job_board.in_transit_to("wood", "holder", f["store"]) == 12 and sim.job_board.in_transit_to_storage("scrap") == 6, "the whole load is on the cart and counted as on its way")
	check(all_units(sim) == total, "nothing is created or lost when it loads")
	var cart: Dictionary = sim.carts.carts[f["drop"]]
	var worst := 0.0
	var last: Vector3 = cart["position"]
	var moved := 0.0
	while ledger.holder_total(f["store"]) == 0 and moved < 400.0:
		sim.step()
		var step: float = last.distance_to(cart["position"])
		worst = maxf(worst, step)
		moved += maxf(step, 0.01)
		last = cart["position"]
	check(worst <= float(sim.config["workers"]["speed"]) * 1.6 * sim.fixed_step + 0.001, "it rolls at a walking pace and never jumps (%.2f m a step)" % worst)
	check(ledger.holder_stock(f["store"])["wood"] == 12 and ledger.holder_stock(f["store"])["scrap"] == 6 and ledger.holder_total(Ledger.HQ_ID) == 0, "everything arrives in the far Warehouse")
	check(all_units(sim) == total, "and the count is still right")
	var back := run(sim, walk * 2.0 + 10.0, func(): return cart["state"] == "home")
	check(cart["state"] == "home" and Vector3(cart["position"]).distance_to(ledger.holder_position(f["drop"])) < 0.05, "the cart comes back for the next load (%.1f s, one way is %.1f s)" % [back, walk])
	check(sim.carts.destination(f["drop"])["target"] == f["store"] and absf(float(sim.carts.destination(f["drop"])["seconds"]) - walk) < 0.01, "the card can say where goods go and how far that is")

func _warehouse_first() -> void:
	var sim := town()
	idle(sim)
	var drop := put(sim, "drop_point", range(8, 16), range(8, 16))
	sim.inventory.receive_worker("wood", 10, drop)
	run(sim, 60.0, func(): return sim.inventory.holder_total(Ledger.HQ_ID) == 10)
	check(sim.inventory.holder_stock(Ledger.HQ_ID)["wood"] == 10, "without a Warehouse the cart brings goods to HQ")
	put(sim, "depot", range(8, 16), range(8, 16))
	var store := put(sim, "warehouse", range(22, 15, -1), range(0, 7))
	check(Carts.store_order(sim, sim.inventory.holder_position(drop))[0] == store, "with one, the Warehouse comes first even when HQ and a Depot are nearer")
	sim.inventory.set_filter(store, ["planks"])
	sim.inventory.receive_worker("planks", 4, drop)
	sim.inventory.receive_worker("scrap", 4, drop)
	run(sim, 240.0, func(): return sim.inventory.holder_total(drop) == 0 and sim.carts.loaded_total() == 0)
	check(sim.inventory.holder_stock(store)["planks"] == 4 and sim.inventory.holder_stock(store)["scrap"] == 0 and sim.inventory.holder_total(drop) == 0, "a Warehouse that only takes planks gets the planks; the scrap goes to another store")

func _full_storage() -> void:
	var f := far_town()
	var sim: SimWorld = f["sim"]
	var ledger = sim.inventory
	ledger.receive_worker("wood", ledger.holder_free(f["store"]), f["store"])
	ledger.receive_worker("wood", ledger.holder_free(Ledger.HQ_ID), Ledger.HQ_ID)
	ledger.receive_worker("scrap", 20, f["drop"])
	var total := all_units(sim)
	run(sim, 20.0)
	check(ledger.holder_total(f["drop"]) == 20 and sim.carts.carts[f["drop"]]["blocked"] and sim.carts.loaded_total() == 0, "with every store full the goods wait at the Drop point")
	ledger._change_holder_stock(f["store"], "wood", -50)
	run(sim, 120.0, func(): return ledger.holder_stock(f["store"])["scrap"] == 20)
	check(ledger.holder_stock(f["store"])["scrap"] == 20 and not sim.carts.carts[f["drop"]]["blocked"], "once there is room it goes on by itself")
	# The store fills up while the cart is on its way: the goods turn to another store, none are lost.
	ledger.receive_worker("scrap", 20, f["drop"])
	run(sim, 60.0, func(): return sim.carts.loaded_total() > 0)
	total = all_units(sim)
	total += ledger.receive_worker("wood", ledger.holder_free(f["store"]), f["store"])
	run(sim, 120.0, func(): return sim.carts.loaded_total() == 0)
	run(sim, 60.0)
	check(all_units(sim) == total and sim.carts.loaded_total() == 20 and sim.carts.carts[f["drop"]]["state"] == "holding", "nowhere to go: the cart holds its load")
	ledger._change_holder_stock(Ledger.HQ_ID, "wood", -30)
	run(sim, 120.0, func(): return sim.carts.loaded_total() == 0)
	check(ledger.holder_stock(Ledger.HQ_ID)["scrap"] == 20 and all_units(sim) == total - 30, "and unloads at the first store that has room")

func _protected_goods() -> void:
	var f := far_town()
	var sim: SimWorld = f["sim"]
	var ledger = sim.inventory
	for kind in Ledger.KINDS:
		ledger._take(kind, 9999)
	ledger.reserves = {"food": 10}
	ledger.receive_worker("food", 14, f["drop"])
	check(ledger.available("food") == 4, "fixture: 10 of 14 food are the reserve")
	run(sim, 10.0, func(): return sim.carts.loaded_total() > 0)
	check(sim.carts.loaded("food") == 14 and ledger.moving("food") == 10 and ledger.available("food") == 0, "the reserve stays protected while the cart carries it")
	run(sim, 120.0, func(): return sim.carts.loaded_total() == 0)
	check(ledger.moving("food") == 0 and ledger.available("food") == 4 and ledger.holder_stock(f["store"])["food"] == 14, "and is whole again in the Warehouse")

func _removed_while_out() -> void:
	var f := far_town()
	var sim: SimWorld = f["sim"]
	sim.inventory.receive_worker("wood", 16, f["drop"])
	run(sim, 10.0, func(): return sim.carts.loaded_total() > 0)
	run(sim, 2.0)
	var refund := 0
	for good in sim.settlement.demolition_preview(cell_of(f["drop"]))["refund"].values():
		refund += int(good)
	var total := all_units(sim)
	check(sim.apply({"cmd": "strategy", "action": "demolish", "kind": "", "cell": cell_of(f["drop"]), "rotated": false})["ok"], "a Drop point can be removed while its cart is out (%s)" % sim.settlement.last_result)
	check(all_units(sim) == total + refund, "no load is lost with it")
	run(sim, 120.0, func(): return sim.carts.carts.is_empty())
	check(sim.carts.carts.is_empty() and sim.inventory.holder_stock(f["store"])["wood"] >= 16 and all_units(sim) == total + refund, "the cart finishes its delivery and is gone")

func _store_removed_while_out() -> void:
	var f := far_town()
	var sim: SimWorld = f["sim"]
	sim.inventory.receive_worker("wood", 16, f["drop"])
	run(sim, 10.0, func(): return sim.carts.loaded_total() > 0)
	check(sim.settlement.demolish(cell_of(f["store"])), "the Warehouse is removed under way")
	var total := all_units(sim)
	run(sim, 120.0, func(): return sim.carts.loaded_total() == 0)
	check(sim.carts.loaded_total() == 0 and all_units(sim) == total and sim.inventory.holder_stock(Ledger.HQ_ID)["wood"] >= 16, "the cart turns to HQ with its whole load")

func _workers_use_it() -> void:
	var sim := town()
	var camp := put(sim, "camp", range(16, 24), range(0, 8))
	var at: Vector2i = cell_of(camp)
	var drop := put(sim, "drop_point", range(maxi(16, at.x - 4), mini(24, at.x + 5)), range(0, 8))
	check(camp != "" and drop != "", "fixture: a Camp far from HQ with a Drop point next to it")
	var ledger = sim.inventory
	ledger._take("wood", 9999)
	ledger.receive_worker("wood", 8, camp)
	check(sim.job_board.transport_jobs().all(func(job): return job["from"].get("id", "") != camp), "nobody is sent to empty a Camp")
	check(Autostore.bank_camp(sim, camp) == 8 and ledger.holder_stock(Ledger.HQ_ID)["wood"] == 8 and ledger.holder_stock(camp)["wood"] == 0, "a Camp's goods go straight into a store")
	ledger._take("wood", 9999)
	check(Hubs.drop_target(sim, "planks", ledger.holder_position(camp), 1) == drop, "so do other goods made nearby")
	ledger.receive_worker("scrap", ledger.holder_free(drop) - 3, drop)
	check(Hubs.drop_target(sim, "planks", ledger.holder_position(camp), 1) == Ledger.HQ_ID, "with no room for a full load people walk on to a store instead")
	check(Hubs.hub_ids(sim) == [Ledger.HQ_ID], "it never becomes a hub")
	check(sim.settlement.is_dropoff(ledger.holder_position(drop)), "Gatherers may unload there")

func _determinism() -> void:
	var a := far_town()
	var b := far_town()
	for f in [a, b]:
		f["sim"].inventory.receive_worker("wood", 20, f["drop"])
		run(f["sim"], 25.0)
	check(a["sim"].state_digest() == b["sim"].state_digest(), "two equal towns stay equal")

func _save(world: World) -> void:
	world._run_command({"cmd": "pause", "value": false})
	var sim = world.sim
	sim.settlement.owned[Vector2i(2, 1)] = true
	sim.inventory.reserves = {"medicine": 10}
	sim.inventory._take("medicine", 9999)
	var store := put(sim, "warehouse", range(16, 24), range(8, 16))
	var drop := put(sim, "drop_point", range(8, 16), range(8, 16))
	check(store != "" and drop != "", "fixture: a played town with a Warehouse and a Drop point")
	sim.inventory.receive_worker("medicine", 14, drop)
	run(sim, 10.0, func(): return sim.carts.loaded_total() > 0)
	run(sim, 1.0)
	var data := Save.capture(world)
	check(int(data["schema"]) == Save.VERSION and data["carts"].size() == 1 and int(data["carts"][0]["load"]["medicine"]) == 14 and int(data["carts"][0]["guarded"]["medicine"]) == 10, "a cart under way is saved with its load")
	var staged := Save.decode(data.duplicate(true), world.config)
	check(not staged.is_empty(), "and the save is accepted")
	if staged.is_empty():
		return
	check(staged["inventory"].moving("medicine") == 10, "the protected part is on the ledger again")
	check(world.save_checkpoint(SAVE_PATH), "it writes")
	var before: Dictionary = sim.carts.carts[drop].duplicate(true)
	check(world.load_checkpoint(SAVE_PATH), "it loads")
	var after: Dictionary = world.sim.carts.carts[drop]
	check(after["position"] == before["position"] and after["route"] == before["route"] and after["load"] == before["load"] and after["target"] == before["target"], "the cart goes on from the same spot on the same route")
	run(world.sim, 120.0, func(): return world.sim.carts.loaded_total() == 0)
	check(world.inventory.holder_stock(store)["medicine"] == 14 and world.inventory.moving("medicine") == 0, "and delivers after loading")
	# Older saves, and tampered ones.
	var old := data.duplicate(true)
	old["schema"] = 34
	old.erase("carts")
	old["buildings"] = old["buildings"].filter(func(b): return b["kind"] != "drop_point")
	old["ledger"]["holders"].erase(drop)
	var migrated := Save.decode(old, world.config)
	check(not migrated.is_empty() and migrated["data"]["carts"] == [] and migrated["data"]["schema"] == Save.VERSION, "a schema 34 save loads with no carts")
	for change in [["load", {"medicine": 999}], ["load", {"gold": 4}], ["guarded", {"medicine": 15}], ["target", "warehouse_99_99"], ["target", ""], ["state", "flying"], ["id", "depot_1_1"], ["position", Vector3(9999, 0, 0)], ["timer", INF]]:
		var bad := data.duplicate(true)
		bad["carts"][0][change[0]] = change[1]
		check(Save.decode(bad, world.config).is_empty(), "a broken cart record is refused (%s = %s)" % change)
