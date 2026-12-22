extends SceneTree
const Build = preload("res://tests/build_helper.gd")
## Phase 2 M5: transporter routes, storage rules, desire paths and paving, backpacks.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Content = preload("res://scripts/core/content.gd")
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
func make(seed_value: int = 601) -> SimWorld:
	# M0-05: fixture keeps the old 1 s gather time; this suite checks mechanics, not pace.
	var fixture_cfg := Config.load_data()
	fixture_cfg["workers"]["work_seconds"] = 1
	var sim := SimWorld.new()
	sim.setup(fixture_cfg, seed_value)
	sim.inventory.storage_capacity = 400
	sim.settlement.tier = "engineers"
	sim.daynight.enabled = false
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	return sim
func stock(sim: SimWorld, goods: Dictionary) -> void:
	for good in goods:
		sim.inventory.receive_worker(good, int(goods[good]))
func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
func assign(sim: SimWorld, id: int, role: String) -> void:
	sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": role, "quantity": 1})
func cmd(sim: SimWorld, c: Dictionary) -> Dictionary:
	return sim.apply(c)
## The valid cell of a kind whose door is nearest to a point (previews are slow: nearest first).
func place_near(sim: SimWorld, kind: String, point: Vector3, radius: float, max_walk: float = 1000.0) -> String:
	var cells: Array = []
	for x in range(8, 16):
		for y in range(8, 16):
			var c := sim.settlement.cell_center(Vector2i(x, y))
			var d := Vector3(c.x - point.x, 0.0, c.z - point.z).length()
			if d <= radius:
				cells.append([d, Vector2i(x, y)])
	cells.sort_custom(func(a, b): return a[0] < b[0])
	for entry in cells:
		var cell: Vector2i = entry[1]
		var look: Dictionary = sim.settlement.preview(kind, cell, false, [])
		if look["ok"] and sim.settlement.route_length(point, sim.settlement.worker_path(point, look["access"])) <= max_walk and sim.settlement.place(kind, cell, false, []):
			sim.sync_stations()
			sim.housing.refresh()
			return "%s_%d_%d" % [kind, cell.x, cell.y]
	return ""
func everywhere(sim: SimWorld, good: String) -> int:
	var total: int = sim.inventory.stock_snapshot()[good] + sim.inventory.cargo_snapshot()[good]
	for w in sim.workers:
		total += w.cargo if w.cargo_kind == good else 0
	for id in sim.housing.house_ids():
		total += sim.housing.supply_count(id, good) + int(sim.housing.state_of(id)["consumed"].get(good, 0))
	for id in sim.station_ids():
		total += int(sim.stations[id].input.get(good, 0)) + int(sim.stations[id].output.get(good, 0)) + int(sim.stations[id].consumed.get(good, 0))
	for id in sim.site_ids():
		total += int(sim.sites[id].delivered.get(good, 0))
	return total + int(sim.construction_consumed.get(good, 0))
func _run() -> void:
	var cfg := Config.load_data()
	check(Config.validate(cfg).is_empty() and float(cfg["paths"]["bonus"][2]) == 0.3, "balance validates: dirt +10%, worn +20%, paved +30%")
	var bad: Dictionary = cfg.duplicate(true)
	bad["paths"]["worn_walks"] = 10
	check(not Config.validate(bad).is_empty(), "worn roads must need more walking than dirt paths")

	# --- Transporter routes: loop only on the route.
	var routes := make()
	stock(routes, {"wood": 60, "planks": 40, "scrap": 30, "food": 30})
	var depot := place_near(routes, "depot", Vector3(0, 0, 8), 8.0)
	var shelter := place_near(routes, "shelter", Vector3(-4, 0, 8), 8.0)
	check(depot != "" and shelter != "", "fixture: a depot and a shelter")
	Build.stand_by(routes, [1, 2])
	assign(routes, 0, "transporter")
	var wood_hq_before: int = routes.inventory.holder_stock("hq")["wood"]
	var wood_baseline := everywhere(routes, "wood")
	check(not cmd(routes, {"cmd": "jobs", "action": "route", "id": 1, "good": "wood", "from": {"type": "holder", "id": "hq"}, "to": {"type": "holder", "id": depot}})["ok"], "a route needs a transporter")
	check(not cmd(routes, {"cmd": "jobs", "action": "route", "id": 0, "good": "wood", "from": {"type": "holder", "id": "hq"}, "to": {"type": "holder", "id": "nowhere"}})["ok"] and not cmd(routes, {"cmd": "jobs", "action": "route", "id": 0, "good": "gold", "from": {"type": "holder", "id": "hq"}, "to": {"type": "holder", "id": depot}})["ok"] and not cmd(routes, {"cmd": "jobs", "action": "route", "id": 0, "good": "wood", "from": {"type": "house", "id": shelter}, "to": {"type": "holder", "id": depot}})["ok"], "routes with unknown endpoints, unknown goods or a house as source are rejected")
	check(cmd(routes, {"cmd": "jobs", "action": "route", "id": 0, "good": "wood", "from": {"type": "holder", "id": "hq"}, "to": {"type": "holder", "id": depot}})["ok"], "a transporter can be given a route HQ -> depot for wood")
	run(routes, 1500)
	check(routes.inventory.holder_stock(depot)["wood"] > 0 and routes.inventory.holder_stock("hq")["wood"] < wood_hq_before, "the routed transporter moves wood from the HQ to the depot (%d wood there)" % routes.inventory.holder_stock(depot)["wood"])
	check(routes.housing.supply_count(shelter, "food") == 0 and routes.job_board.transport_jobs().any(func(j): return j["to"]["type"] == "house"), "while routed it ignores open requests: the shelter's food request stays open")
	check(everywhere(routes, "wood") == wood_baseline, "a route conserves goods (wood everywhere stays %d)" % everywhere(routes, "wood"))
	cmd(routes, {"cmd": "jobs", "action": "route_clear", "id": 0})
	run(routes, 1500)
	check(routes.housing.supply_count(shelter, "food") > 0, "clearing the route returns the transporter to open requests (the shelter gets food)")
	var to_house := make()
	stock(to_house, {"wood": 30, "food": 20})
	var route_shelter := place_near(to_house, "shelter", Vector3(-4, 0, 8), 8.0)
	assign(to_house, 0, "transporter")
	cmd(to_house, {"cmd": "jobs", "action": "route", "id": 0, "good": "food", "from": {"type": "holder", "id": "hq"}, "to": {"type": "house", "id": route_shelter}})
	run(to_house, 900)
	check(to_house.housing.supply_count(route_shelter, "food") == to_house.housing.buffer_cap(to_house.housing.building_of(route_shelter), "food"), "a route can end at a house: its supply buffer fills")
	var jobs_listed := to_house.job_board.transport_jobs()
	check(jobs_listed.all(func(j): return j["to"]["type"] != "house") or to_house.housing.supply_count(route_shelter, "food") < 4, "house supply buffers are ordinary requests (an empty one asks, a full one does not)")

	# --- Storage rules.
	var rules := make()
	rules.faction.set_target("wood", 300)
	assign(rules, 0, "wood")
	# M1-01: Unassigned people gather now, so a fixture that counts one good keeps nobody gathering it (target 0).
	assign(rules, 1, "food")
	assign(rules, 2, "food")
	rules.faction.set_target("food", 0)
	check(cmd(rules, {"cmd": "jobs", "action": "worker_rule", "id": 0, "amount": 20})["ok"] and not cmd(rules, {"cmd": "jobs", "action": "worker_rule", "id": 0, "amount": 99999})["ok"], "gather-until accepts a limit inside storage and rejects an absurd one")
	run(rules, 2500)
	var wood_now: int = rules.inventory.stock_snapshot()["wood"]
	check(wood_now >= 20 and wood_now <= 20 + rules.workers[0].cap, "the worker stops gathering once storage has 20 wood (%d)" % wood_now)
	var settled: int = rules.workers[0].produced
	run(rules, 600)
	check(rules.workers[0].produced == settled, "and stays stopped while the rule is met")
	cmd(rules, {"cmd": "jobs", "action": "worker_rule", "id": 0, "amount": 40})
	run(rules, 2500)
	check(rules.inventory.stock_snapshot()["wood"] >= 40 and rules.workers[0].produced > settled, "raising the limit starts gathering again")
	cmd(rules, {"cmd": "jobs", "action": "worker_rule", "id": 0, "amount": -1})
	run(rules, 1500)
	check(rules.inventory.stock_snapshot()["wood"] > 60, "clearing the rule returns to the settlement target (300)")
	var keep := make()
	stock(keep, {"wood": 80, "planks": 40, "scrap": 30})
	var keep_depot := place_near(keep, "depot", Vector3(0, 0, 8), 8.0)
	assign(keep, 0, "transporter")
	check(not cmd(keep, {"cmd": "jobs", "action": "keep", "holder": "nowhere", "good": "wood", "amount": 10})["ok"] and not cmd(keep, {"cmd": "jobs", "action": "keep", "holder": keep_depot, "good": "wood", "amount": 9999})["ok"], "keep rules need a real holder and a sane amount")
	check(cmd(keep, {"cmd": "jobs", "action": "keep", "holder": keep_depot, "good": "wood", "amount": 25})["ok"], "keep 25 wood at the depot")
	run(keep, 1500)
	check(keep.inventory.holder_stock(keep_depot)["wood"] == 25, "a transporter moves wood in until the depot holds exactly 25 (%d)" % keep.inventory.holder_stock(keep_depot)["wood"])
	cmd(keep, {"cmd": "jobs", "action": "keep", "holder": keep_depot, "good": "wood", "amount": 0})
	check(keep.job_board.keep_at.is_empty(), "clearing the last rule removes the holder from the rule table")
	var floor_world := make()
	stock(floor_world, {"wood": 40, "scrap": 20})
	var floor_depot := place_near(floor_world, "depot", Vector3(0, 0, 8), 8.0)
	floor_world.inventory.receive_worker("wood", 10, floor_depot)
	assign(floor_world, 0, "transporter")
	cmd(floor_world, {"cmd": "jobs", "action": "keep", "holder": "hq", "good": "wood", "amount": 30})
	cmd(floor_world, {"cmd": "jobs", "action": "keep", "holder": floor_depot, "good": "wood", "amount": 10})
	run(floor_world, 1500)
	check(floor_world.inventory.holder_stock(floor_depot)["wood"] >= 10, "a holder's own keep level is never stripped to fill another")

	# --- Desire paths.
	var paths := make()
	var p = paths.paths
	var cell := Vector2i(12, 12)
	check(p.tier_at(cell) == 0 and is_equal_approx(p.speed_factor(paths.settlement.cell_center(cell)), 1.0), "an untrodden cell is plain ground")
	for i in range(39):
		p.count_step(i, paths.settlement.cell_center(cell))
		p._last.clear()
	check(p.tier_at(cell) == 0, "39 steps are not yet a path")
	p.count_step(100, paths.settlement.cell_center(cell))
	check(p.tier_at(cell) == 1 and is_equal_approx(p.speed_factor(paths.settlement.cell_center(cell)), 1.1), "40 steps wear a dirt path: +10% speed")
	for i in range(120):
		p.count_step(200 + i, paths.settlement.cell_center(cell))
		p._last.clear()
	check(p.tier_at(cell) == 2 and is_equal_approx(p.speed_factor(paths.settlement.cell_center(cell)), 1.2), "160 steps make a worn road: +20% speed")
	paths.settlement.paved[cell] = true
	check(p.tier_at(cell) == 3 and is_equal_approx(p.speed_factor(paths.settlement.cell_center(cell)), 1.3), "paving gives +30% speed")
	p.count_step(5, paths.settlement.cell_center(cell))
	var steps_before := int(p.walks[cell])
	p.count_step(5, paths.settlement.cell_center(cell))
	check(int(p.walks[cell]) == steps_before, "standing still on a cell does not count as walking")
	p.apply_now()
	check(not paths.settlement.path_scale.is_empty() and is_equal_approx(float(paths.settlement.path_scale.values()[0]), 1.0 / 1.3), "tiers feed the pathfinding cost (weight 1/(1+bonus))")
	var walkers := make()
	walkers.faction.set_target("wood", 400)
	assign(walkers, 0, "wood")
	run(walkers, 14000)
	var worn := 0
	var most_walked := 0
	for c in walkers.paths.walks:
		most_walked = maxi(most_walked, int(walkers.paths.walks[c]))
	for c in walkers.paths.walks:
		if walkers.paths.tier_at(c) > 0:
			worn += 1
	check(worn > 0, "a gatherer's daily commute wears real paths (%d cells)" % worn)
	var plain := make()
	var roaded := make()
	for pair in [plain, roaded]:
		pair.faction.set_target("wood", 300)
		assign(pair, 0, "wood")
	var route_cells: Dictionary = {}
	for point in roaded.settlement.worker_path(roaded.workers[0].home, roaded.settlement.GOALS["wood"]):
		var rc: Vector2i = roaded.settlement.cell_at(point)
		if rc.x >= 0:
			route_cells[rc] = true
	for c in route_cells:
		roaded.settlement.paved[c] = true
	roaded.paths.apply_now()
	run(plain, 3000)
	run(roaded, 3000)
	check(roaded.workers[0].produced > plain.workers[0].produced, "emergent: a paved commute raises throughput (%d vs %d units)" % [roaded.workers[0].produced, plain.workers[0].produced])
	var near := make()
	var far := make()
	for pair in [near, far]:
		pair.faction.set_target("wood", 300)
		assign(pair, 0, "wood")
	stock(near, {"wood": 40, "scrap": 20})
	stock(far, {"wood": 40, "scrap": 20})
	var near_depot := place_near(near, "depot", near.settlement.GOALS["wood"], 8.0, 6.5)
	run(near, 3000)
	run(far, 3000)
	check(near_depot != "" and near.workers[0].produced > far.workers[0].produced, "emergent: a warehouse near the trees raises throughput (%d vs %d units)" % [near.workers[0].produced, far.workers[0].produced])
	# Paving as a construction site.
	var pave := make()
	stock(pave, {"planks": 10, "scrap": 10})
	var pave_cell := Vector2i(12, 13)
	var planks_before: int = pave.inventory.stock_snapshot()["planks"]
	check(cmd(pave, {"cmd": "strategy", "action": "pave", "id": "", "cell": pave_cell})["ok"] and pave.settlement.sites.size() == 1, "paving is a construction site on one cell")
	check(pave.inventory.stock_snapshot()["planks"] == planks_before and pave.inventory.site_reserved_total("planks") == 2 and not pave.settlement.paved.has(pave_cell), "its materials are reserved, nothing is consumed, nothing is paved yet")
	check(not cmd(pave, {"cmd": "strategy", "action": "pave", "id": "", "cell": pave_cell})["ok"], "a cell cannot be paved twice at once")
	run(pave, 500)
	check(pave.sites[pave.site_ids()[0]].work_done == 0, "no builder, no progress (no timer)")
	assign(pave, 0, "transporter")
	assign(pave, 1, "builder")
	run(pave, 3000)
	check(pave.settlement.sites.is_empty() and pave.settlement.paved.has(pave_cell) and pave.paths.tier_at(pave_cell) == 3, "a builder and a transporter pave the cell")
	check(int(pave.construction_consumed.get("planks", 0)) == 2 and int(pave.construction_consumed.get("scrap", 0)) == 1 and pave.inventory.site_reserved_total("planks") == 0, "paving consumed exactly 2 planks and 1 scrap")
	var cancel := make()
	stock(cancel, {"planks": 10, "scrap": 10})
	cmd(cancel, {"cmd": "strategy", "action": "pave", "id": "", "cell": Vector2i(12, 14)})
	check(cmd(cancel, {"cmd": "strategy", "action": "cancel_site", "id": "", "cell": Vector2i(12, 14)})["ok"] and cancel.settlement.sites.is_empty() and cancel.inventory.site_reserved_total("planks") == 0, "a paving site can be cancelled without loss")
	var blocked_check := make()
	stock(blocked_check, {"planks": 10, "scrap": 10})
	cmd(blocked_check, {"cmd": "strategy", "action": "pave", "id": "", "cell": Vector2i(12, 12)})
	check(not blocked_check.settlement.worker_path(Vector3(0, 0, 4), blocked_check.settlement.cell_center(Vector2i(12, 12))).is_empty(), "a paving site never blocks movement")

	# --- Backpacks: crafted at the workshop, assigned per role, conserved.
	var packs := make()
	stock(packs, {"wood": 40, "scrap": 40, "planks": 40, "metal": 10, "tools": 4})
	var workshop := place_near(packs, "workshop", Vector3(0, 0, 8), 8.0)
	var ws = packs.stations[workshop]
	check(ws.recipe_id == "tools" and packs.settlement.spec("workshop")["recipes"].has("backpack_12"), "the workshop makes tools first and offers backpack recipes")
	check(not cmd(packs, {"cmd": "jobs", "action": "recipe", "station": workshop, "recipe": "ammo"})["ok"] and not cmd(packs, {"cmd": "jobs", "action": "recipe", "station": "nowhere", "recipe": "backpack_12"})["ok"], "a station only switches to its own recipes")
	check(cmd(packs, {"cmd": "jobs", "action": "recipe", "station": workshop, "recipe": "backpack_12"})["ok"] and ws.recipe_id == "backpack_12" and ws.recipe_out.has("backpack_12"), "an empty workshop switches to the 12-slot backpack")
	ws.accept_input("planks", 2)
	var planks_stored: int = packs.inventory.stock_of("planks")
	check(cmd(packs, {"cmd": "jobs", "action": "recipe", "station": workshop, "recipe": "tools"})["ok"] and ws.input_total() == 0 and packs.inventory.stock_of("planks") == planks_stored + 2, "a station holding goods puts them back into storage when it switches")
	cmd(packs, {"cmd": "jobs", "action": "recipe", "station": workshop, "recipe": "backpack_12"})
	var planks_total := everywhere(packs, "planks")
	var scrap_total := everywhere(packs, "scrap")
	Build.stand_by(packs, [2])
	assign(packs, 0, "operator")
	assign(packs, 1, "transporter")
	run(packs, 2500)
	check(packs.strategy.gear_count("backpack_12") >= 1, "operator + transporter craft backpacks into the HQ gear store (%d)" % packs.strategy.gear_count("backpack_12"))
	var made: int = ws.cycles
	check(everywhere(packs, "planks") == planks_total and everywhere(packs, "scrap") == scrap_total and int(ws.consumed["planks"]) == 2 * made and int(ws.consumed["scrap"]) == 2 * made and int(ws.produced["backpack_12"]) == made, "a backpack costs exactly 2 planks + 2 scrap and nothing else changes (%d made)" % made)
	var gear_before: int = packs.strategy.gear_count("backpack_12")
	var carrier = packs.workers[2]
	check(carrier.pack == 8 and carrier.cap == 8, "workers start with the 8-slot pack")
	check(not cmd(packs, {"cmd": "jobs", "action": "pack", "id": 2, "size": 24})["ok"] and carrier.pack == 8, "a pack that was never crafted cannot be assigned")
	check(cmd(packs, {"cmd": "jobs", "action": "pack", "id": 2, "size": 12})["ok"] and carrier.pack == 12 and carrier.cap == 12 and packs.strategy.gear_count("backpack_12") == gear_before - 1, "a crafted backpack raises a worker's carrying to 12 and leaves the store")
	check(cmd(packs, {"cmd": "jobs", "action": "pack", "id": 2, "size": 8})["ok"] and carrier.cap == 8 and packs.strategy.gear_count("backpack_12") == gear_before, "going back to the small pack returns the backpack to the store")
	carrier.survivor_trait = "strong"
	cmd(packs, {"cmd": "jobs", "action": "pack", "id": 2, "size": 12})
	check(carrier.cap == 16, "Strong stacks with the backpack (12 + 4)")
	assign(packs, 2, "wood")
	var gatherers_before: int = packs.strategy.gear_count("backpack_12")
	check(cmd(packs, {"cmd": "jobs", "action": "role_pack", "role": "transporter", "size": 12})["ok"] == (gatherers_before > 0), "a pack can be handed to everyone in a role while stock lasts")
	var smelt_recipe := cmd(packs, {"cmd": "jobs", "action": "recipe", "station": workshop, "recipe": "backpack_24"})
	check(smelt_recipe["ok"] == (ws.recipe_id == "backpack_24"), "the 24-slot pack selection matches the Workshop command result")
	var big_recipe: Dictionary = Content.recipe(packs.config["content"], "backpack_24")
	var empty_shop = preload("res://scripts/sim/sim_station.gd").new()
	empty_shop.kind = "workshop"
	check(empty_shop.change_recipe(big_recipe) and empty_shop.min_tier=="engineers" and empty_shop.eligible("survivors"), "Survivors can operate the 24-slot recipe despite historical tier metadata")
	var hero_world := make()
	stock(hero_world, {"wood": 40, "scrap": 40, "planks": 40, "metal": 10, "tools": 4})
	var hero_ws_id := place_near(hero_world, "workshop", Vector3(0, 0, 8), 8.0)
	var hero_ws = hero_world.stations[hero_ws_id]
	cmd(hero_world, {"cmd": "jobs", "action": "recipe", "station": hero_ws_id, "recipe": "hero_pack_1"})
	var base_cap: int = hero_world.inventory.cargo_capacity
	check(not cmd(hero_world, {"cmd": "strategy", "action": "hero_pack", "id": ""})["ok"], "the hero cannot wear a backpack that does not exist")
	hero_world.inventory.transact({"planks": 2, "scrap": 2}, {})
	hero_ws.accept_input("planks", 2)
	hero_ws.accept_input("scrap", 2)
	hero_world.hero.teleport(Vector3(hero_ws.point.x, 0.8, hero_ws.point.z))
	run(hero_world, 200)
	check(hero_world.strategy.gear_count("hero_pack_1") == 1, "the hero operating the workshop crafts a hero backpack")
	check(cmd(hero_world, {"cmd": "strategy", "action": "hero_pack", "id": ""})["ok"] and hero_world.inventory.cargo_capacity == base_cap + 8 and hero_world.strategy.hero_pack == 1 and hero_world.strategy.gear_count("hero_pack_1") == 0, "wearing it raises the hero's backpack by 8 slots (%d -> %d)" % [base_cap, hero_world.inventory.cargo_capacity])
	check(not cmd(hero_world, {"cmd": "strategy", "action": "hero_pack", "id": ""})["ok"], "the next hero backpack needs its own crafted item")

	# --- Save and load: routes, rules, paths, paving, backpacks.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.settlement.tier = "engineers"
	world.sim.daynight.enabled = false
	world.inventory.receive_worker("wood", 20)
	world.inventory.receive_worker("planks", 20)
	world.inventory.receive_worker("scrap", 12)
	var w_depot := place_near(world.sim, "depot", Vector3(0, 0, 8), 8.0)
	world.sim.apply({"cmd": "jobs", "action": "route", "id": 1, "good": "wood", "from": {"type": "holder", "id": "hq"}, "to": {"type": "holder", "id": w_depot}})
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "transporter", "quantity": 1})
	world.sim.apply({"cmd": "jobs", "action": "route", "id": 1, "good": "wood", "from": {"type": "holder", "id": "hq"}, "to": {"type": "holder", "id": w_depot}})
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "wood", "quantity": 1})
	world.sim.apply({"cmd": "jobs", "action": "worker_rule", "id": 0, "amount": 40})
	world.sim.apply({"cmd": "jobs", "action": "keep", "holder": w_depot, "good": "planks", "amount": 6})
	world.sim.apply({"cmd": "strategy", "action": "pave", "id": "", "cell": Vector2i(12, 12)})
	world.sim.strategy.add_gear("backpack_12", 2)
	world.sim.strategy.add_gear("hero_pack_1", 1)
	world.sim.assign_pack(2, 12)
	world.sim.strategy.equip_hero_pack()
	world.sim.settlement.paved[Vector2i(13, 12)] = true
	# The fixture inserts a finished paved cell directly, so apply its navigation effect too.
	world.sim.paths.mark_dirty()
	for i in range(1500):
		world.sim.step()
	var path := "user://m5-regression.dat"
	Save.clear(path)
	check(world.save_checkpoint(path), "checkpoint with a route, rules, walked paths, paving and backpacks")
	var restored := MAIN.instantiate() as World
	root.add_child(restored)
	restored.set_physics_process(false)
	restored.player.set_physics_process(false)
	restored.sim.daynight.enabled = false
	check(restored.load_checkpoint(path), "checkpoint restores")
	var parts_a: Dictionary = world.sim.state_parts()
	var parts_b: Dictionary = restored.sim.state_parts()
	for key in parts_a:
		if var_to_str(parts_a[key]) != var_to_str(parts_b[key]):
			printerr("DIVERGE ", key, ": ", var_to_str(parts_a[key]).left(240), " | ", var_to_str(parts_b[key]).left(240))
	check(restored.sim.state_digest() == world.sim.state_digest(), "restored state digest equals the saved state")
	check(restored.sim.workers[1].route_def == world.sim.workers[1].route_def and restored.sim.workers[0].gather_until == 40 and restored.sim.job_board.keep_at == world.sim.job_board.keep_at and restored.sim.workers[2].pack == 12 and restored.sim.strategy.hero_pack == 1 and restored.settlement.paved.has(Vector2i(13, 12)), "route, gather rule, keep rule, backpacks and paving survive the save")
	for i in range(1200):
		world.sim.step()
		restored.sim.step()
	var after_a: Dictionary = world.sim.state_parts()
	var after_b: Dictionary = restored.sim.state_parts()
	for key in after_a:
		if var_to_str(after_a[key]) != var_to_str(after_b[key]):
			printerr("DIVERGE-AFTER ", key)
			if key == "workers":
				for i in range(after_a[key].size()):
					if var_to_str(after_a[key][i]) != var_to_str(after_b[key][i]):
						printerr("  worker ", i, ": ", var_to_str(after_a[key][i]).replace("\n", " "), " || ", var_to_str(after_b[key][i]).replace("\n", " "))
	check(world.sim.state_digest() == restored.sim.state_digest(), "save -> load -> continue equals an uninterrupted run")
	var data := Save.capture(world)
	var corrupt := data.duplicate(true)
	corrupt["workers"][1]["route_def"] = {"good": "wood", "from": {"type": "holder", "id": "ghost"}, "to": {"type": "holder", "id": "hq"}}
	check(Save.decode(corrupt, cfg).is_empty(), "a route to a holder that does not exist is rejected")
	corrupt = data.duplicate(true)
	corrupt["workers"][2]["pack"] = 99
	check(Save.decode(corrupt, cfg).is_empty(), "an impossible backpack size is rejected")
	corrupt = data.duplicate(true)
	corrupt["gear"]["store"]["backpack_99"] = 1
	check(Save.decode(corrupt, cfg).is_empty(), "an unknown gear item is rejected")
	corrupt = data.duplicate(true)
	corrupt["paths"]["paved"] = [Vector2i(99, 99)]
	check(Save.decode(corrupt, cfg).is_empty(), "paving outside the map is rejected")
	corrupt = data.duplicate(true)
	corrupt["jobs"]["keep_at"] = {"ghost": {"wood": 5}}
	check(Save.decode(corrupt, cfg).is_empty(), "a keep rule for a missing holder is rejected")
	var v11 := data.duplicate(true)
	v11["schema"] = 11
	v11.erase("paths")
	v11["jobs"].erase("keep_at")
	for key in ["store", "hero_pack"]:
		v11["gear"].erase(key)
	for record in v11["workers"]:
		for key in ["route_def", "until", "pack"]:
			record.erase(key)
	v11["gear"]["bag"] = "standard"
	var migrated := Save.decode(v11, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION and migrated["data"]["paths"]["walks"].is_empty(), "a v11 save migrates: no routes, no rules, no paths, plain backpacks")
	for item in [world, restored]:
		item.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("M5 routes, rules, paths, backpacks: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
