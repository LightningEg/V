extends SceneTree
## Owner, 2026-12-22: a big Warehouse, and Drop points to leave goods at. Since 2026-12-26 a Drop point holds nothing and
## has no cart: what is left there is in storage at once (one stock for the whole town, see shared_store_tests). Here: what
## the stores are, full storage, removal, protected goods, Camps and Gatherers using a Drop point, and an old save.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Autostore = preload("res://scripts/sim/sim_autostore.gd")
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
	_leave_goods()
	_full_storage()
	_store_removed()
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

## Every unit there is: stores, the backpack, people's hands.
func all_units(sim: SimWorld) -> int:
	var total: int = sim.inventory.stock_total() + sim.inventory.cargo_total()
	for w in sim.workers:
		total += int(w.cargo)
	return total

## Nobody works.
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
	check(cap.call("warehouse") >= cap.call("depot") * 3 and cap.call("drop_point") == 0, "the Warehouse is much bigger than a Depot; a Drop point holds nothing (%d / %d / %d)" % [cap.call("warehouse"), cap.call("depot"), cap.call("drop_point")])
	check(str(t.spec("warehouse")["name"]) == "Warehouse" and str(t.spec("depot")["name"]) == "Depot", "names: the big store is the Warehouse, the small one the Depot")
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

func _leave_goods() -> void:
	var f := far_town()
	var sim: SimWorld = f["sim"]
	var ledger = sim.inventory
	check(ledger.storage_capacity == ledger.holder_capacity(f["store"]) + ledger.holder_capacity(Ledger.HQ_ID), "a Drop point adds nothing to the storage number")
	sim.hero.position = ledger.holder_position(f["drop"])
	ledger.accept_cargo({"wood": 12, "scrap": 6})
	var total := all_units(sim)
	var done: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(done["ok"] and ledger.stock_of("wood") == 12 and ledger.stock_of("scrap") == 6 and ledger.holder_total(f["drop"]) == 0 and ledger.cargo_total() == 0, "Deposit at a Drop point puts it into storage at once (%s)" % str(done.get("reason", "")))
	check(all_units(sim) == total and ledger.held(f["store"], "wood") == 12, "and it is there at the far Warehouse")

func _full_storage() -> void:
	var f := far_town()
	var sim: SimWorld = f["sim"]
	var ledger = sim.inventory
	ledger.receive_worker("wood", ledger.free_storage() - 5, Ledger.HQ_ID)
	sim.hero.position = ledger.holder_position(f["drop"])
	ledger.accept_cargo({"scrap": 12})
	var done: Dictionary = sim.apply({"cmd": "hero", "action": "deposit"})
	check(done["ok"] and ledger.stock_of("scrap") == 5 and ledger.cargo_total() == 7 and ledger.free_storage() == 0, "with little room only what fits is stored (%s)" % str(done["reason"]))
	check(not sim.apply({"cmd": "hero", "action": "deposit"})["ok"] and ledger.cargo_total() == 7, "with none it stays in the bag")

func _store_removed() -> void:
	var f := far_town()
	var sim: SimWorld = f["sim"]
	sim.inventory.receive_worker("wood", sim.inventory.holder_capacity(Ledger.HQ_ID) + 10, Ledger.HQ_ID)
	check(not sim.settlement.demolish(cell_of(f["store"])), "a Warehouse whose goods fit nowhere else stays")
	sim.inventory._take("wood", 60)
	var wood: int = sim.inventory.stock_of("wood")
	check(sim.settlement.demolish(cell_of(f["store"])) and sim.inventory.stock_of("wood") >= wood, "else it can go and nothing is lost")
	check(sim.settlement.demolish(cell_of(f["drop"])), "a Drop point can always go")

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
	check(ledger.held(Ledger.HQ_ID, "wood") == 8, "what Gatherers leave at a Camp can be used anywhere")
	check(Hubs.drop_target(sim, ledger.holder_position(drop), 1) == drop, "goods made nearby are left at the Drop point")
	check(Hubs.pickup(sim, ledger.holder_position(drop)) == drop and Hubs.pickup(sim, ledger.holder_position(camp)) != camp, "and fetched there, but never at a Camp")
	ledger.receive_worker("scrap", ledger.free_storage(), Ledger.HQ_ID)
	check(Hubs.drop_target(sim, ledger.holder_position(drop), 1) == "", "full storage takes nothing anywhere")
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
	var store := put(sim, "warehouse", range(16, 24), range(8, 16))
	var drop := put(sim, "drop_point", range(8, 16), range(8, 16))
	check(store != "" and drop != "", "fixture: a played town with a Warehouse and a Drop point")
	run(sim, 1.0)
	var data := Save.capture(world)
	check(int(data["schema"]) == Save.VERSION and not data.has("carts") and not Save.decode(data.duplicate(true), world.config).is_empty(), "it is saved without carts")
	check(world.save_checkpoint(SAVE_PATH) and world.load_checkpoint(SAVE_PATH), "it writes and loads")
	var old := data.duplicate(true)
	old["schema"] = 34
	old["buildings"] = old["buildings"].filter(func(b): return b["kind"] != "drop_point")
	old["ledger"]["holders"].erase(drop)
	var migrated := Save.decode(old, world.config)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION, "a schema 34 save loads")
