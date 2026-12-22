extends SceneTree
## Owner, 2026-12-22: "machines can be automated at a certain level", "hauling to be input only, output is
## auto deposited", "test the drop points", and hiring that says what is missing. Level 1 needs a Maker, level 2
## runs alone at half speed, level 3 at full speed; what is made goes straight into storage inside every limit;
## a real Deposit tap at a Drop point reaches the Warehouse in seconds, whole. Desktop / headless.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Growth = preload("res://scripts/sim/sim_growth.gd")
const Autostore = preload("res://scripts/sim/sim_autostore.gd")
## One file for each suite built on this one: the gate runs them side by side.
var SAVE_PATH: String = "user://%s.dat" % (get_script() as Script).resource_path.get_file().get_basename()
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
	_levels()
	_limits()
	_ammo_and_packs()
	_camp()
	_old_load()
	_hiring()
	for test in [_drop_point, _save]:
		var world := MAIN.instantiate() as World
		world.autosave_enabled = false
		world.save_path = SAVE_PATH
		root.add_child(world)
		world.set_physics_process(false)
		world.player.set_physics_process(false)
		for i in 3:
			await process_frame
		world.close_guide()
		world.set_free_play(true)
		test.call(world)
		Save.clear(SAVE_PATH)
		world.queue_free()
		await process_frame
	print("Automation: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

# --- fixtures -------------------------------------------------------------------------------------
func empty(sim) -> void:
	sim.inventory.reserves = {}
	for kind in Ledger.KINDS:
		sim.inventory._take(kind, 9999)

func town() -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 1)
	sim.settlement.owned[Vector2i(2, 0)] = true
	sim.settlement.owned[Vector2i(2, 1)] = true
	empty(sim)
	rest(sim)
	return sim

func rest(sim) -> void:
	for w in sim.workers:
		w.health_status = "injured"
		w.state = "injured"

## Build one at the free spot nearest to a cell; returns its anchor.
func put(sim, kind: String, near := Vector2i(12, 12)) -> Vector2i:
	var cells: Array = []
	for x in range(8, 24):
		for y in range(0, 16):
			cells.append(Vector2i(x, y))
	cells.sort_custom(func(a, b): return (a - near).length_squared() < (b - near).length_squared())
	if not sim.settlement.has_blueprint(kind):
		sim.settlement.blueprints[kind] = true
	for cell in cells:
		if sim.settlement.preview(kind, cell, false, [])["ok"]:
			var cost: Dictionary = sim.settlement.cost(kind)
			for good in cost:
				sim.inventory.receive_worker(good, int(cost[good]), Ledger.HQ_ID)
			if sim.settlement.place(kind, cell, false, []):
				sim.sync_stations()
				return cell
	return Vector2i(-1, -1)

func machine(sim, kind: String, level: int):
	var at := put(sim, kind)
	var st = sim.stations[sim.station_id(kind, at)]
	sim.settlement.buildings[sim.settlement.building_at(at)]["level"] = level
	sim.sync_stations()
	st.apply_level(sim.settlement.level_spec(kind, level))
	return st

func seconds(sim, amount: float, until: Callable = Callable()) -> float:
	var steps := 0
	while steps * sim.fixed_step < amount:
		if until.is_valid() and bool(until.call()):
			break
		sim.step()
		steps += 1
	return steps * sim.fixed_step

func units(sim) -> int:
	var total: int = sim.inventory.stock_total() + sim.inventory.cargo_total() + sim.carts.loaded_total()
	for w in sim.workers:
		total += int(w.cargo)
	return total

# --- machines -------------------------------------------------------------------------------------
func _levels() -> void:
	var made := {}
	for level in [1, 2, 3]:
		var sim := town()
		var saw = machine(sim, "sawmill", level)
		saw.input["wood"] = saw.input_capacity
		sim.hero.position = Vector3(-30, 0, -30)
		var before: int = saw.cycles
		seconds(sim, saw.work_seconds * 4.0 + 0.5, func():
			saw.input["wood"] = saw.input_capacity
			return false)
		made[level] = saw.cycles - before
		if level == 1:
			check(saw.state == "no_operator", "a level 1 Sawmill says that nobody runs it")
		else:
			check(sim.inventory.stock_of("planks") > 0 and saw.output_total() == 0, "level %d planks are in storage and none wait in the machine (%d)" % [level, sim.inventory.stock_of("planks")])
	check(made[1] == 0 and made[2] == 2 and made[3] == 4, "in the time of 4 batches: level 1 alone makes 0, level 2 makes 2, level 3 makes 4 (%s)" % str(made))
	var sim := town()
	var saw = machine(sim, "sawmill", 2)
	saw.input["wood"] = saw.input_capacity
	saw.step(saw.work_seconds * 0.5, 1.0)
	check(is_equal_approx(saw.progress, saw.work_seconds * 0.75) or is_equal_approx(saw.progress, 0.75), "a Maker works on top of the machine (%s)" % saw.progress)
	saw.input["wood"] = 0
	saw.progress = 0.0
	saw.step(5.0, 0.0)
	check(saw.cycles == 0 and saw.state == "waiting_input", "without wood it makes nothing and says so")

func _limits() -> void:
	var sim := town()
	var saw = machine(sim, "sawmill", 1)
	empty(sim)
	var board = sim.job_board
	check(sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 5})["ok"], "fixture: keep 5 planks")
	saw.output["planks"] = 8
	check(Autostore.bank_station(sim, saw) == 5 and saw.output["planks"] == 3 and sim.inventory.stock_of("planks") == 5, "the Keep limit holds: 5 stored, 3 wait")
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": board.NO_LIMIT})
	sim.inventory.receive_worker("water", sim.inventory.free_storage())
	check(sim.inventory.free_storage() == 0 and Autostore.bank_station(sim, saw) == 0 and saw.output["planks"] == 3, "full storage takes nothing and nothing is lost")
	sim.inventory._take("water", 9999)
	seconds(sim, 1.5)
	check(saw.output_total() == 0 and sim.inventory.stock_of("planks") == 8, "it goes in by itself once there is room")
	check(board.transport_jobs().all(func(j): return j["from"]["type"] != "station"), "Haulers get no output trips")
	var far := put(sim, "drop_point", saw.anchor)
	check(far.x >= 0 and Hubs.is_hub(board.output_holder(saw, "planks")), "machines store in a real store, never in a Drop point")

func _ammo_and_packs() -> void:
	var sim := town()
	var bench = machine(sim, "ammo_bench", 1)
	sim.hero.position = Vector3(-30, 0, -30)
	bench.output["ammo"] = 6
	var locker: int = sim.strategy.ammo_locker
	check(Autostore.bank_station(sim, bench) == 6 and sim.strategy.ammo_locker == locker + 6, "ammo goes to the locker")
	var shop = machine(sim, "workshop", 1)
	var packs: Array = sim.settlement.spec("workshop")["recipes"].filter(func(r): return str(r).contains("pack"))
	check(not packs.is_empty() and sim.apply({"cmd": "jobs", "action": "recipe", "station": shop.id, "recipe": packs[0]})["ok"], "fixture: the Workshop makes %s" % str(packs))
	var item := str(shop.recipe_out.keys()[0])
	shop.output[item] = 1
	check(Autostore.bank_station(sim, shop) == 1 and shop.output_total() == 0 and sim.strategy.gear_count(item) == 1, "a pack goes to the gear store")

func _camp() -> void:
	var sim := town()
	var at := put(sim, "camp", Vector2i(18, 3))
	empty(sim)
	var camp: String = sim.settlement.holder_id("camp", at)
	sim.inventory.receive_worker("wood", 6, camp)
	sim.inventory.receive_worker("food", 3, camp)
	var total := units(sim)
	seconds(sim, 1.5)
	check(sim.inventory.holder_total(camp) == 0 and sim.inventory.holder_stock(Ledger.HQ_ID)["wood"] == 6 and sim.inventory.holder_stock(Ledger.HQ_ID)["food"] == 3 and units(sim) == total, "a Camp empties itself into storage, every unit counted")
	# Goods the town protects stay protected on the way.
	sim.inventory.receive_worker("food", 4, camp)
	sim.inventory.reserves = {"food": 5}
	var free: int = sim.inventory.available("food")
	seconds(sim, 1.5)
	check(sim.inventory.available("food") == free and free == 2, "the reserve is the same before and after")

## A save from before this rule may hold a Hauler on the way to fetch planks: that load is left for them.
func _old_load() -> void:
	var sim := town()
	var saw = machine(sim, "sawmill", 1)
	empty(sim)
	saw.output["planks"] = 8
	var w = sim.workers[0]
	w.job = {"type": "transport", "id": "out:%s:planks" % saw.id, "good": "planks", "qty": 5, "from": {"type": "station", "id": saw.id}, "to": {"type": "holder", "id": Ledger.HQ_ID}, "category": "supply", "weight": 1.0}
	w.state = "to_source"
	var promised: int = sim.job_board.in_transit_from("planks", "station", saw.id)
	check(promised == 5 and Autostore.bank_station(sim, saw) == 3 and int(saw.output["planks"]) == promised, "planks somebody is already coming for are left (%d)" % promised)

# --- hiring --------------------------------------------------------------------------------------
func _hiring() -> void:
	var sim := town()
	var why := Growth.hire_blocker(sim)
	check(why["act"] == "build" and str(why["text"]).contains("House"), "no bed: build a House (%s)" % why["text"])
	var at := put(sim, "house")
	empty(sim)
	sim.housing.refresh()
	why = Growth.hire_blocker(sim)
	check(why["act"] == "look" and why.has("point") and str(why["text"]).contains("needs"), "a bed without supplies names the good (%s)" % why["text"])
	var b: Dictionary = sim.settlement.buildings[sim.settlement.building_at(at)]
	var id: String = sim.housing.house_id(b)
	for good in sim.housing.daily_need(b):
		sim.housing.accept(id, good, sim.housing.buffer_cap(b, good))
	sim.housing.refresh()
	sim.inventory.receive_worker("food", 1)
	why = Growth.hire_blocker(sim)
	check(why["act"] == "food" and str(why["text"]).begins_with("3 more food"), "then only the missing food (%s)" % why["text"])
	sim.inventory.receive_worker("food", 3)
	check(Growth.hire_blocker(sim).is_empty() and Growth.hire_problem(sim) == "", "then nothing")

# --- Drop points, through the real button ----------------------------------------------------------
func _drop_point(world: World) -> void:
	var sim = world.sim
	sim.settlement.owned[Vector2i(2, 0)] = true
	sim.settlement.owned[Vector2i(2, 1)] = true
	empty(sim)
	rest(sim)
	var store_at := put(sim, "warehouse", Vector2i(20, 3))
	var near_at := put(sim, "drop_point", store_at + Vector2i(-2, 3))
	var far_at := put(sim, "drop_point", Vector2i(8, 14))
	empty(sim)
	check(store_at.x >= 0 and near_at.x >= 0 and far_at.x >= 0, "fixture: a Warehouse, a Drop point near it and one far away")
	var store: String = sim.settlement.holder_id("warehouse", store_at)
	var times := {}
	for row in [["near", near_at], ["far", far_at]]:
		var drop: String = sim.settlement.holder_id("drop_point", row[1])
		var ground: Vector3 = sim.settlement.buildings[sim.settlement.building_at(row[1])]["access"]
		empty(sim)
		world.place_hero(ground)
		var bag: int = sim.inventory.cargo_capacity
		sim.inventory.accept_cargo({"wood": bag - 5, "scrap": 5})
		var total := units(sim)
		check(sim.inventory.cargo_total() == bag and total == bag, "%s: the bag is full (%d)" % [row[0], bag])
		world._update_hud()
		check(world.mobile.deposit_button.visible, "%s: standing at the Drop point shows the Deposit button" % row[0])
		world.mobile.deposit_button.pressed.emit()
		check(sim.inventory.cargo_total() == 0 and sim.inventory.holder_total(drop) == bag, "%s: one tap leaves the whole bag there" % row[0])
		var whole := true
		var steps := 0
		while int(sim.inventory.holder_total(store)) < bag and steps * sim.fixed_step < 120.0:
			sim.step()
			steps += 1
			whole = whole and units(sim) == total
		times[row[0]] = steps * sim.fixed_step
		check(sim.inventory.holder_stock(store)["wood"] == bag - 5 and sim.inventory.holder_stock(store)["scrap"] == 5, "%s: everything is in the Warehouse %.1f s later (%.0f m away)" % [row[0], times[row[0]], ground.distance_to(sim.inventory.holder_position(store))])
		check(whole, "%s: no unit is missing at any moment" % row[0])
	check(times["near"] >= 1.0 and times["near"] <= 15.0 and times["far"] > times["near"] and times["far"] <= 40.0, "it takes some seconds: near %.1f s, far %.1f s" % [times["near"], times["far"]])
	print("DROP POINT SECONDS near=%.1f far=%.1f" % [times["near"], times["far"]])
	# Three bags, one after the other, while the cart is still travelling.
	empty(sim)
	var left := 0
	var gone := 0
	for i in 3:
		sim.inventory.accept_cargo({"wood": 13})
		gone += 13
		world._update_hud()
		world.mobile.deposit_button.pressed.emit()
		seconds(sim, 4.0)
	left = sim.inventory.cargo_total()
	seconds(sim, 120.0, func(): return sim.inventory.holder_total(store) >= gone - left)
	check(left == 0 and sim.inventory.holder_stock(store)["wood"] == gone, "three quick drops all arrive (%d of %d)" % [sim.inventory.holder_stock(store)["wood"], gone])
	# A second full bag while the cart is on its long way: it fits.
	empty(sim)
	seconds(sim, 60.0, func(): return sim.carts.ids().all(func(id): return sim.carts.carts[id]["state"] == "home"))
	for i in 2:
		sim.inventory.accept_cargo({"scrap": sim.inventory.cargo_capacity})
		world._update_hud()
		world.mobile.deposit_button.pressed.emit()
		seconds(sim, 6.0)
	check(sim.inventory.cargo_total() == 0, "a second full bag fits while the cart is away")
	seconds(sim, 120.0, func(): return int(sim.inventory.holder_stock(store)["scrap"]) == 2 * sim.inventory.cargo_capacity)
	check(int(sim.inventory.holder_stock(store)["scrap"]) == 2 * sim.inventory.cargo_capacity, "and both bags arrive")
	seconds(sim, 60.0, func(): return sim.carts.ids().all(func(id): return sim.carts.carts[id]["state"] == "home"))
	# With every store full it waits, says so, and nothing is lost.
	empty(sim)
	for id in Hubs.hub_ids(sim):
		sim.inventory.receive_worker("water", sim.inventory.holder_free(id), id)
	sim.inventory.accept_cargo({"wood": 10})
	world._update_hud()
	world.mobile.deposit_button.pressed.emit()
	seconds(sim, 20.0)
	var far_id: String = sim.settlement.holder_id("drop_point", far_at)
	check(sim.inventory.stock_of("wood") + sim.carts.loaded("wood") == 10 and bool(sim.carts.carts[far_id]["blocked"]), "with full stores the goods wait at the Drop point and the cart says it is blocked")
	sim.inventory._take("water", 40)
	seconds(sim, 120.0, func(): return sim.inventory.holder_total(far_id) == 0 and sim.carts.loaded_total() == 0)
	check(sim.inventory.holder_total(far_id) == 0 and sim.inventory.stock_of("wood") == 10, "and move on once there is room")

func _save(world: World) -> void:
	var sim = world.sim
	empty(sim)
	var saw = machine(sim, "sawmill", 2)
	saw.input["wood"] = 4
	saw.output["planks"] = 3
	saw.progress = 0.5
	var data := Save.capture(world)
	var back := Save.decode(data, sim.config)
	check(not back.is_empty() and world.save_checkpoint(SAVE_PATH) and world.load_checkpoint(SAVE_PATH), "a town with a self-running machine saves and loads")
	var loaded = world.sim.stations[saw.id]
	check(loaded != saw and loaded.auto_rate == 0.5 and int(loaded.input["wood"]) == 4 and int(loaded.output["planks"]) == 3, "it still runs by itself, with what was in it")
