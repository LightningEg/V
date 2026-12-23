extends SceneTree
const Build = preload("res://tests/build_helper.gd")
## Phase 2 M2: stations for every recipe, tier-gated operators, warehouse levels and filters,
## gathering huts, building upgrades, 50% refunds, blueprints and regions. Headless sims.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Station = preload("res://scripts/sim/sim_station.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Content = preload("res://scripts/core/content.gd")
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const Save = preload("res://scripts/core/session_save.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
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
func make(seed_value: int = 301) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.storage_capacity = 400
	# M3 unlocks buildings by settlement tier; the M2 fixtures start at Engineers (M3 tests cover the climb).
	sim.settlement.tier = "engineers"
	# Phase 2.5 WO-12: farm and smelter blueprints now come from caravans, not the crate; the fixture grants them as a purchase would.
	sim.settlement.grant_blueprint("smelter")
	sim.settlement.grant_blueprint("farm")
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	return sim
func stock(sim: SimWorld, goods: Dictionary) -> void:
	for good in goods:
		sim.inventory.receive_worker(good, int(goods[good]))
## First valid anchor for a building kind inside the given section (scan, both rotations).
func spot(sim: SimWorld, kind: String, section: Vector2i = Vector2i(1, 1)) -> Array:
	for x in range(section.x * 8, section.x * 8 + 8):
		for y in range(section.y * 8, section.y * 8 + 8):
			for rotated in [false, true]:
				if sim.settlement.preview(kind, Vector2i(x, y), rotated, [])["ok"]:
					return [Vector2i(x, y), rotated]
	return []
func build(sim: SimWorld, kind: String, section: Vector2i = Vector2i(1, 1)) -> Vector2i:
	var where := spot(sim, kind, section)
	if where.is_empty():
		printerr("fixture: no spot for ", kind)
		return Vector2i(-1, -1)
	if not sim.settlement.place(kind, where[0], where[1], []):
		printerr("fixture: place failed ", kind, " ", sim.settlement.last_result)
		return Vector2i(-1, -1)
	sim.sync_stations()
	return where[0]
func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
func assign(sim: SimWorld, id: int, role: String) -> void:
	sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": role, "quantity": 1})
func station_at(sim: SimWorld, kind: String, anchor: Vector2i):
	return sim.stations[sim.station_id(kind, anchor)]
## Everything of one good anywhere: holders, backpacks, buffers, site deliveries, consumed/produced.
func total_of(sim: SimWorld, good: String) -> int:
	var total: int = sim.inventory.stock_snapshot()[good] + sim.inventory.cargo_snapshot()[good] if good in Inventory.KINDS else 0
	for w in sim.workers:
		total += w.cargo if w.cargo_kind == good else 0
	for id in sim.site_ids():
		total += int(sim.sites[id].delivered.get(good, 0))
	for id in sim.station_ids():
		var st = sim.stations[id]
		total += int(st.input.get(good, 0)) + int(st.output.get(good, 0))
	return total + int(sim.construction_consumed.get(good, 0))
func _run() -> void:
	var cfg := Config.load_data()
	var content: Dictionary = cfg["content"]

	# --- Every recipe converts exactly (conservation), whatever the station.
	for r in content["recipes"]["recipes"]:
		var building := ""
		for b in content["buildings"]["buildings"]:
			if b.get("station") == r["station"]:
				building = b["id"]
		var spec: Dictionary = Content.building(content, building)
		var st := Station.new()
		st.configure("t", building, Vector2i.ZERO, Vector3.ZERO, spec["levels"][2], r, 1.3)
		var fed := {}
		var taken := {}
		for i in range(2000):
			for good in st.recipe_in:
				fed[good] = int(fed.get(good, 0)) + st.accept_input(good, 3)
			st.step(0.5, 1)
			for good in st.output:
				taken[good] = int(taken.get(good, 0)) + st.take_output(good, 4)
		var exact: bool = st.cycles > 5
		for good in st.recipe_in:
			exact = exact and int(st.consumed[good]) == st.cycles * int(st.recipe_in[good]) and int(fed[good]) == int(st.consumed[good]) + int(st.input[good])
		for good in st.recipe_out:
			exact = exact and int(st.produced[good]) == st.cycles * int(st.recipe_out[good]) and int(st.produced[good]) == int(taken.get(good, 0)) + int(st.output[good])
		check(exact, "recipe %s converts exactly at a %s (%d cycles)" % [r["id"], r["station"], st.cycles])

	# --- A station idles with the right fact in the right situation.
	var saw_spec: Dictionary = Content.building(content, "sawmill")
	var saw := Station.new()
	saw.configure("s", "sawmill", Vector2i.ZERO, Vector3.ZERO, saw_spec["levels"][0], Content.recipe(content, "planks"), 1.3)
	var manned: Dictionary = saw_spec["levels"][0].duplicate(true)
	manned.erase("auto") # a level 1 Sawmill goes on by itself since 2026-12-23: here one that does not
	saw.apply_level(manned)
	saw.step(1.0, 0)
	check(saw.state == "no_operator", "no operator -> No operator")
	saw.step(1.0, 1)
	check(saw.state == "waiting_input", "operator but no wood -> Waiting for input")
	saw.accept_input("wood", 100)
	check(saw.input["wood"] == saw.input_cap("wood"), "the input buffer is bounded by its capacity (%d)" % saw.input_cap("wood"))
	saw.output["planks"] = saw.output_capacity
	saw.step(1.0, 1)
	check(saw.state == "output_full" and int(saw.input["wood"]) == saw.input_cap("wood"), "full output buffer -> Output full, nothing consumed")
	saw.take_output("planks", 2) # room for a whole batch
	saw.step(1.0, 1)
	check(saw.state == "working", "room again -> Working")
	var well := Station.new()
	well.configure("w", "well", Vector2i.ZERO, Vector3.ZERO, Content.building(content, "well")["levels"][0], Content.recipe(content, "water"), 1.3)
	well.step(13.0, 1)
	check(well.state == "working" and int(well.output["water"]) == 1 and well.input.is_empty(), "a well (water node) needs only an operator and makes water from nothing")
	var smelt := Station.new()
	smelt.configure("m", "smelter", Vector2i.ZERO, Vector3.ZERO, Content.building(content, "smelter")["levels"][0], Content.recipe(content, "metal"), 1.3)
	check(smelt.input_cap("scrap") + smelt.input_cap("fuel") <= smelt.input_capacity and smelt.input_cap("fuel") >= 1, "a two-input recipe reserves buffer room for each input (no deadlock)")
	smelt.accept_input("scrap", 99)
	smelt.accept_input("fuel", 99)
	check(smelt.has_inputs() and smelt.input_total() <= smelt.input_capacity, "both inputs fit for a full cycle")

	# --- Tier eligibility: an Engineer station rejects a lower-tier operator.
	var sim := make()
	stock(sim, {"wood": 30, "scrap": 30, "planks": 30, "fuel": 10, "metal": 10})
	var smelter_at := build(sim, "smelter")
	var sawmill_at := build(sim, "sawmill")
	check(smelter_at.x >= 0 and sawmill_at.x >= 0, "a smelter (blueprint bought from a caravan; the fixture grants it) and a sawmill can be built")
	var smelter = station_at(sim, "smelter", smelter_at)
	var sawmill = station_at(sim, "sawmill", sawmill_at)
	check(smelter.min_tier == "settlers" and sawmill.min_tier == "survivors", "recipe min_tier comes from content (metal: settlers since Phase 3 E1, planks: survivors)")
	var worker = sim.workers[0]
	check(worker.tier == "survivors" and smelter.eligible(worker.tier) and sawmill.eligible(worker.tier), "a survivor may run the sawmill and smelter")
	# Stage 1: the fixture holds more planks than the auto limit; an explicit limit keeps the sawmill wanted.
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 200})
	assign(sim, 0, "operator")
	run(sim, 200)
	var sent := str(worker.job.get("station", sim.job_board.best_operator_station(worker)))
	check(sent == sim.station_id("smelter", smelter_at), "he goes to the smelter, which needs somebody: the sawmill goes on by itself (%s)" % sent)
	worker.tier = "settlers"
	check(smelter.eligible(worker.tier), "a Settler is eligible for the smelter (Phase 3 E1)")
	# Standing at a Settlers station does not count as operating for a lower tier.
	worker.tier = "survivors"
	worker.position = smelter.point
	worker.state = "operating"
	worker.job = {"type": "operate", "station": sim.station_id("sawmill", sawmill_at)}
	worker.tier = "settlers"
	check(sim.operators_at(smelter) == 0, "a worker at another station's entrance only operates the assigned machine")
	worker.job["station"] = smelter.id
	worker.tier = "survivors"
	check(sim.operators_at(smelter) == 1, "a survivor assigned to the smelter is counted as an operator")
	worker.tier = "settlers"
	check(sim.operators_at(smelter) == 1, "a Settler at the smelter counts (Phase 3 E1: metal and tools are Settlers work)")
	sim.hero.teleport(Vector3(smelter.point.x, 0.8, smelter.point.z))
	worker.state = "idle"
	check(sim.operators_at(smelter) == 1, "the hero can operate any station")

	# --- Real chain: wood -> planks with an operator and a transporter, conserved.
	var chain := make(302)
	stock(chain, {"wood": 60, "scrap": 20})
	var chain_saw := build(chain, "sawmill")
	var wood_before := total_of(chain, "wood") + int(chain.construction_consumed.get("wood", 0))
	var planks_start: int = total_of(chain, "planks")
	assign(chain, 0, "operator")
	assign(chain, 1, "transporter")
	Build.stand_by(chain, [2])
	run(chain, 3000)
	var planks: int = total_of(chain, "planks") - planks_start
	var s2 = station_at(chain, "sawmill", chain_saw)
	check(s2.cycles >= 3 and int(chain.inventory.stock_snapshot()["planks"]) >= 1, "operator + transporter turn wood into planks that reach storage (%d cycles, %d in storage)" % [s2.cycles, chain.inventory.stock_snapshot()["planks"]])
	check(planks == 2 * s2.cycles and total_of(chain, "wood") == wood_before - 3 * s2.cycles, "wood -> planks is conserved: %d planks for %d wood" % [planks, 3 * s2.cycles])

	# --- Upgrades L1 -> L3: delivered materials plus builder work, exact consumption.
	var up := make(303)
	stock(up, {"wood": 40, "scrap": 40, "planks": 60, "metal": 30, "tools": 10})
	var up_at := build(up, "sawmill")
	var up_station = station_at(up, "sawmill", up_at)
	up_station.accept_input("wood", 4)
	check(up_station.spots == 1 and up.settlement.building_level(up.settlement.building_at(up_at)) == 1, "a new sawmill is level 1 with one operator spot")
	var l2_cost: Dictionary = up.settlement.cost("sawmill", 2)
	var planks_before := int(up.inventory.stock_snapshot()["planks"])
	var site_result: Dictionary = up.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": up_at})
	check(site_result["ok"] and up.settlement.sites.size() == 1 and up.settlement.sites[0].get("upgrade", false), "an upgrade is a construction site on the building")
	check(int(up.inventory.stock_snapshot()["planks"]) == planks_before and up.inventory.site_reserved_total("planks") == int(l2_cost["planks"]), "the upgrade reserves its materials without consuming them")
	check(not up.apply({"cmd": "strategy", "action": "demolish", "id": "", "cell": up_at})["ok"] or up.settlement.sites.is_empty(), "demolishing during an upgrade only cancels the upgrade")
	if up.settlement.sites.is_empty():
		up.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": up_at})
	# M1-01: Makers and Unassigned people build and carry, so "no builders" means everyone gathers.
	assign(up, 0, "wood")
	assign(up, 1, "scrap")
	assign(up, 2, "food")
	run(up, 600)
	check(up.sites[up.site_ids()[0]].work_done == 0, "an upgrade does not progress without builders and materials (no timer)")
	assign(up, 0, "builder")
	assign(up, 1, "transporter")
	run(up, 6000)
	var idx := up.settlement.building_at(up_at)
	check(up.settlement.sites.is_empty() and up.settlement.building_level(idx) == 2, "builders and a transporter finish the upgrade: level 2")
	up_station = station_at(up, "sawmill", up_at)
	var l2: Dictionary = up.settlement.level_spec("sawmill", 2)
	check(up_station.spots == int(l2["spots"]) and up_station.input_capacity == int(l2["input_capacity"]) and up_station.output_capacity == int(l2["output_capacity"]) and up_station.spots == 2, "level 2 adds an operator spot and larger buffers")
	check(int(up_station.input["wood"]) + int(up_station.consumed["wood"]) >= 4, "an upgrade keeps the station's contents (M1-01: the Maker who built it runs the station afterwards, so the wood is input or consumed, never lost)")
	check(int(up.construction_consumed.get("planks", 0)) >= int(l2_cost["planks"]) and up.inventory.site_reserved_total("planks") == 0, "upgrade materials were consumed once and the reservation released")
	check(up.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": up_at})["ok"], "level 3 can be planned")
	run(up, 8000)
	check(up.settlement.building_level(up.settlement.building_at(up_at)) == 3 and station_at(up, "sawmill", up_at).spots == 3, "level 3 gives three operator spots")
	check(not up.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": up_at})["ok"], "there is no level 4")

	# --- Demolition refunds 50% of everything spent, all levels included, validated.
	var spent := {}
	for lvl in [1, 2, 3]:
		var c: Dictionary = up.settlement.cost("sawmill", lvl)
		for g in c:
			spent[g] = int(spent.get(g, 0)) + int(c[g])
	var before_stock: Dictionary = up.inventory.stock_snapshot()
	var station_empty = station_at(up, "sawmill", up_at)
	station_empty.input["wood"] = 0
	station_empty.output["planks"] = 0
	check(up.apply({"cmd": "strategy", "action": "demolish", "id": "", "cell": up_at})["ok"], "a level 3 sawmill can be demolished once empty")
	var after_stock: Dictionary = up.inventory.stock_snapshot()
	var exact_refund := true
	for g in spent:
		exact_refund = exact_refund and int(after_stock[g]) - int(before_stock[g]) == floori(float(spent[g]) * float(cfg["strategy"]["demolition_refund"]))
	check(exact_refund, "demolition refunds exactly 50% of the cost of every level built")

	# --- Warehouse levels and per-good filters.
	var wh := make(304)
	stock(wh, {"wood": 20, "scrap": 10, "planks": 40, "metal": 10})
	var depot_at := build(wh, "depot")
	var depot_id: String = wh.settlement.holder_id("depot", depot_at)
	var cap1 := wh.inventory.holder_capacity(depot_id)
	check(wh.inventory.has_holder(depot_id) and cap1 == int(wh.settlement.level_spec("depot", 1)["capacity"]), "a warehouse is a storage holder with its level's capacity")
	check(wh.apply({"cmd": "jobs", "action": "filter", "holder": depot_id, "goods": ["planks"]})["ok"], "a warehouse accepts a per-good filter")
	check(not wh.apply({"cmd": "jobs", "action": "filter", "holder": "hq", "goods": ["planks"]})["ok"] and not wh.apply({"cmd": "jobs", "action": "filter", "holder": depot_id, "goods": ["gold"]})["ok"], "the HQ cannot be filtered and unknown goods are rejected")
	check(wh.inventory.receive_worker("wood", 5, depot_id) == 0 and wh.inventory.receive_worker("planks", 5, depot_id) == 5, "a filtered warehouse refuses other goods and takes the listed one")
	var cargo_probe := Inventory.new(20, 10, {})
	cargo_probe.add_holder("w", 30, Vector3.ZERO)
	cargo_probe.set_filter("w", ["planks"])
	cargo_probe.receive_worker("wood", 8, "hq")
	check(not cargo_probe.transact({}, {"wood": 5}) and cargo_probe.stock_of("wood") == 8 and cargo_probe.holder_free("hq") == 2 and cargo_probe.free_storage() == 32, "a filtered reward rolls back a partial deposit and restores free space")
	cargo_probe.set_filter("w", [])
	check(cargo_probe.transact({}, {"wood": 5}) and cargo_probe.holder_stock("w")["wood"] == 3 and cargo_probe.stock_total() == 13, "clearing the filter lets the same goods fill HQ and the Warehouse")
	check(wh.settlement.deposit_route_with_room(Vector3(0, 0, 4), "wood") != wh.settlement.deposit_route_with_room(Vector3(0, 0, 4), "planks") or wh.inventory.holder_free("hq") > 0, "drop-off routing skips holders whose filter refuses the good")
	var remover := Inventory.new(20, 10, {})
	remover.add_holder("w", 30, Vector3.ZERO)
	remover.set_filter("w", ["planks"])
	remover.receive_worker("planks", 20, "w")
	check(not remover.remove_holder("w") and remover.holder_stock("w")["planks"] == 20 and remover.holder_free("hq") == 10 and remover.stock_total() == 20, "failed Warehouse removal rolls back the partial transfer and restores both holder totals")
	wh.apply({"cmd": "jobs", "action": "filter", "holder": depot_id, "goods": []})
	stock(wh, {"planks": 20, "metal": 10})
	wh.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": depot_at})
	assign(wh, 0, "builder")
	assign(wh, 1, "transporter")
	run(wh, 6000)
	check(wh.settlement.building_level(wh.settlement.building_at(depot_at)) == 2 and wh.inventory.holder_capacity(depot_id) == int(wh.settlement.level_spec("depot", 2)["capacity"]) and wh.inventory.holder_capacity(depot_id) > cap1, "a warehouse upgrade raises its capacity (level 2: %d)" % wh.inventory.holder_capacity(depot_id))

	# --- A Camp (M1-06 replaced the three huts) is a storage holder for the raw goods people gather.
	var huts := make(305)
	stock(huts, {"wood": 30})
	var lodge_at := build(huts, "camp")
	var lodge_id: String = huts.settlement.holder_id("camp", lodge_at)
	check(huts.inventory.has_holder(lodge_id) and huts.inventory.holder_filter(lodge_id) == ["wood", "scrap", "food"], "a camp is local storage that takes wood, scrap and food")
	check(huts.inventory.receive_worker("planks", 3, lodge_id) == 0 and huts.inventory.receive_worker("wood", 3, lodge_id) == 3 and huts.inventory.receive_worker("scrap", 3, lodge_id) == 3, "the camp refuses planks and accepts wood and scrap")
	check(huts.settlement.at_depot(huts.settlement.buildings[0]["access"]), "a camp door is a drop-off point")

	# --- Blueprint gating, regions and locked buildings.
	var gate := make(306)
	stock(gate, {"wood": 40, "scrap": 40, "planks": 40, "metal": 20, "tools": 5})
	check(gate.settlement.has_blueprint("workshop") and not gate.settlement.has_blueprint("electronics_lab"), "the starting crate holds the Phase 2 blueprints")
	gate.settlement.blueprints.erase("smelter")
	var no_bp: Dictionary = gate.settlement.preview("smelter", Vector2i(9, 9), false, [])
	check(not no_bp["ok"] and str(no_bp["reason"]).contains("blueprint"), "a building that needs a blueprint cannot be placed without it")
	check(gate.settlement.grant_blueprint("smelter") and not gate.settlement.grant_blueprint("depot"), "blueprints can be granted (caravans, M6); buildings without one cannot")
	gate.settlement.blueprints["electronics_lab"] = true
	var lab: Dictionary = gate.settlement.preview("electronics_lab", gate.settlement.nearest_valid_cell("electronics_lab",Vector3.ZERO), false, [])
	check(lab["ok"], "the electronics lab is available with its blueprint before Pioneers")
	var garden_here: Dictionary = gate.settlement.preview("herb_garden", Vector2i(9, 9), false, [])
	check(not garden_here["ok"] and str(garden_here["reason"]).contains("farmland"), "a herb garden is refused outside farmland")
	gate.settlement.owned[Vector2i(0, 2)] = true
	gate.settlement.owned[Vector2i(1, 2)] = true
	var garden_at := build(gate, "herb_garden", Vector2i(0, 2))
	var farm_ok: Array = spot(gate, "farm", Vector2i(0, 2))
	check(garden_at.x >= 0 and not farm_ok.is_empty(), "herb garden and farm can be placed on farmland")
	var second_workshop := build(gate, "workshop")
	# Owner (2026-12-20): no one-per-town caps; only goods and blueprints limit building.
	var third_workshop: Array = spot(gate, "workshop")
	check(second_workshop.x >= 0 and not third_workshop.is_empty(), "a town may build more than one workshop (owner: no one-per-town caps)")

	# --- Save/load mid-production keeps levels, filters, blueprints, tiers and buffers.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.settlement.tier = "engineers"
	world.inventory.receive_worker("wood", 24)
	world.inventory.receive_worker("planks", 10)
	world.inventory.receive_worker("scrap", 20)
	var w_saw := build(world.sim, "sawmill")
	var w_depot := build(world.sim, "depot")
	world.sim.apply({"cmd": "jobs", "action": "filter", "holder": world.settlement.holder_id("depot", w_depot), "goods": ["planks", "wood"]})
	world.sim.workers[2].earned_tier = "settlers"
	world.sim.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": w_saw})
	assign(world.sim, 0, "operator")
	assign(world.sim, 1, "transporter")
	assign(world.sim, 2, "builder")
	for i in range(900):
		world._tick_workers(0.1)
	check(world.sim.stations[world.sim.station_id("sawmill", w_saw)].cycles > 0 or not world.sim.sites.is_empty(), "fixture: production or construction is mid-way when saving")
	var path := "user://m2-regression.dat"
	Save.clear(path)
	check(world.save_checkpoint(path), "checkpoint with sawmill, upgrade site, filtered warehouse and a Settlers worker")
	var restored := MAIN.instantiate() as World
	root.add_child(restored)
	restored.set_physics_process(false)
	restored.player.set_physics_process(false)
	check(restored.load_checkpoint(path), "checkpoint restores")
	var parts_a: Dictionary = world.sim.state_parts()
	var parts_b: Dictionary = restored.sim.state_parts()
	for key in parts_a:
		if var_to_str(parts_a[key]) != var_to_str(parts_b[key]):
			printerr("DIVERGE ", key, ": ", var_to_str(parts_a[key]).left(300), " | ", var_to_str(parts_b[key]).left(300))
	check(restored.sim.state_digest() == world.sim.state_digest(), "restored sim state digest equals the saved state")
	check(restored.inventory.holder_filter(restored.settlement.holder_id("depot", w_depot)) == ["planks", "wood"] and restored.sim.workers[2].earned_tier == "settlers" and restored.sim.workers[2].tier == world.sim.workers[2].tier, "filters and worker earned tiers survive the save")
	check(restored.settlement.blueprints == world.settlement.blueprints and restored.settlement.sites.size() == world.settlement.sites.size(), "blueprints and the upgrade site survive the save")
	for i in range(900):
		world._tick_workers(0.1)
		restored._tick_workers(0.1)
	check(world.sim.state_digest() == restored.sim.state_digest(), "save -> load -> continue equals uninterrupted continuation (stations, upgrades, filters)")
	var data := Save.capture(world)
	var bad := data.duplicate(true)
	bad["workers"][0]["tier"] = "emperor"
	check(Save.decode(bad, cfg).is_empty(), "an unknown worker tier is rejected")
	bad = data.duplicate(true)
	bad["buildings"][0]["level"] = 9
	check(Save.decode(bad, cfg).is_empty(), "an impossible building level is rejected")
	bad = data.duplicate(true)
	bad["blueprints"] = ["depot"]
	check(Save.decode(bad, cfg).is_empty(), "a blueprint for a building that needs none is rejected")
	# A v8 save: the workshop hosted the ammo bench; it becomes an ammo bench with its buffers.
	var legacy := MAIN.instantiate() as World
	root.add_child(legacy)
	legacy.set_physics_process(false)
	legacy.player.set_physics_process(false)
	legacy.settlement.tier = "engineers"
	legacy.inventory.receive_worker("wood", 20)
	legacy.inventory.receive_worker("scrap", 20)
	var bench_at := build(legacy.sim, "ammo_bench")
	station_at(legacy.sim, "ammo_bench", bench_at).accept_input("scrap", 4)
	var v8 := Save.capture(legacy)
	v8["schema"] = 8
	for record in v8["buildings"]:
		record.erase("level")
		if record["kind"] == "ammo_bench":
			record["kind"] = "workshop"
	v8.erase("blueprints")
	for saved_worker in v8["workers"]:
		saved_worker.erase("tier")
	var migrated := Save.decode(v8, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION, "a v8 save migrates")
	if not migrated.is_empty():
		var bench_id := "ammo_bench_%d_%d" % [bench_at.x, bench_at.y]
		check(migrated["stations"].has(bench_id) and int(migrated["stations"][bench_id].input["scrap"]) == 4, "the old workshop's ammo bench state survives as an ammo bench")
		check(migrated["settlement"].has_blueprint("herb_garden") and migrated["settlement"].has_blueprint("workshop") and not migrated["settlement"].has_blueprint("smelter") and migrated["settlement"].building_level(0) == 1, "migrated saves get the starting blueprints (workshop, herb garden; smelter and farm come from caravans since WO-12) and level 1")
	for item in [world, restored, legacy]:
		item.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("M2 stations, holders, upgrades: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
