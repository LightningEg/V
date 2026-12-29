extends "res://tests/automation_tests.gd"
## Owner, 2026-12-22: "code optimization, I want the game to be fast", "slow down my character a little ... I want
## the upgrades to matter", "haulers can get material from nearest drop point or warehouse". The shortcuts give
## the same answers as the long way round; a big town keeps up; saving again does not check the same town twice;
## nobody arrives inside a building. Times are desktop headless with wide margins, not phone measurements.
const Strategy = preload("res://scripts/systems/strategy.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")

func _run() -> void:
	root.size = Vector2i(540, 960)
	_hero_upgrades()
	_nearest_pickup()
	_same_answers()
	_few_searches()
	_no_way_there()
	_plans_that_wait()
	_let_go()
	_map_of_the_fight()
	_kept_figures()
	_whole_valley()
	_all_find_cover()
	await _slow_pictures()
	_arrivals()
	_at_the_machine()
	var world := MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = SAVE_PATH
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world.close_guide()
	_at_the_wall(world)
	_saving(world)
	Save.clear(SAVE_PATH)
	world.queue_free()
	await process_frame
	print("Speed: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _hero_upgrades() -> void:
	var sim := town()
	var gear: Strategy = sim.strategy
	var walk := gear.movement_speed()
	var swing := gear.gather_interval()
	# The numbers are the balance table's; what counts is that nothing helps a new hero yet and every upgrade shows.
	check(is_equal_approx(walk, float(sim.config["player"]["move_speed"])) and is_equal_approx(swing, float(sim.config["gather"]["swing_seconds"])), "a new hero walks and swings as the balance table says, with nothing on top (%.2f m/s, %.2f s)" % [walk, swing])
	check(walk > float(sim.config["workers"]["speed"]), "and is still faster than the people")
	gear.unlocked["tool"] = true
	check(gear.gather_interval() < swing * 0.9, "the better tool gathers clearly faster (%.2f s)" % gear.gather_interval())
	for good in ["planks", "food"]:
		sim.inventory.receive_worker(good, 30)
	check(sim.apply({"cmd": "skills", "action": "learn", "id": "g_feet"})["ok"] and gear.movement_speed() > walk * 1.05 and gear.gather_interval() < swing * 0.75, "with Light feet the hero is faster than before (%.2f m/s, %.2f s)" % [gear.movement_speed(), gear.gather_interval()])

## A machine next to a Drop point, HQ further off: Haulers take what lies at the Drop point first.
func _nearest_pickup() -> void:
	var sim := town()
	var saw = sim.stations[sim.station_id("sawmill", put(sim, "sawmill", Vector2i(21, 12)))]
	var drop_at := put(sim, "drop_point", sim.settlement.cell_at(saw.point))
	var drop: String = sim.settlement.holder_id("drop_point", drop_at)
	empty(sim)
	check(Hubs.walk_seconds(sim, saw.point, drop) < Hubs.walk_seconds(sim, saw.point, Ledger.HQ_ID), "fixture: the Drop point is nearer to the Sawmill than HQ")
	check(str(Hubs.drop_order(sim, saw.point)[0]) == drop and Hubs.pickup(sim, saw.point) == drop, "goods are left and fetched at the nearest door, a Drop point too")
	sim.inventory.receive_worker("wood", 30, Ledger.HQ_ID)
	sim.inventory.receive_worker("wood", 6, drop)
	var trips: Array = sim.job_board.transport_jobs().filter(func(j): return j["to"]["id"] == saw.id)
	check(trips.size() == 1 and trips[0]["from"]["id"] == drop, "a Hauler is asked to fetch it all at the Drop point, also what was left at HQ")
	sim.inventory._take("wood", 9999)
	sim.inventory.receive_worker("wood", 6, drop)
	var hauler = sim.workers[0]
	hauler.recover_health()
	hauler.position = sim.inventory.holder_position(Ledger.HQ_ID)
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "hauler", "quantity": 1})
	sim.hero.position = Vector3(-30, 0, -30)
	var took := seconds(sim, 60.0, func(): return int(saw.input.get("wood", 0)) == 6)
	check(int(saw.input.get("wood", 0)) == 6 and sim.inventory.stock_of("wood") == 0, "wood left at the Drop point is in the machine %.1f s later" % took)

## Owner, 2026-12-24: "the game lags on 35 people". What everybody who gathers or carries asks for is kept until something
## it is made of changes: through building, winter, another level, new land and a changing store it stays what working
## it out anew gives.
func _kept_figures() -> void:
	var sim := town()
	sim.inventory.storage_capacity += 3000
	for kind in ["house", "sawmill", "well", "house", "shelter"]:
		for good in sim.settlement.cost(kind):
			sim.inventory.receive_worker(good, int(sim.settlement.cost(kind)[good]))
		machine(sim, kind, 2) if sim.settlement.spec(kind)["role"] == "station" else put(sim, kind)
	while sim.workers.size() < 36 and sim.debug_admit_survivor() >= 0:
		pass
	sim.autostaff.set_enabled(true)
	var board = sim.job_board
	var town = sim.settlement
	var wrong := {"room": 0, "homes": 0, "land": 0, "fields": 0, "who carries and works": 0, "homes that ask together": 0, "nearest store": 0, "capacity": 0, "promised to sites": 0}
	var doors: Array = [Vector3(0, 0, 4), Vector3(14, 0, 3), Vector3(-12, 0, 9), Vector3(6, 0, -16), Vector3(-3, 0, 20)]
	var asked := 0
	var rooms := {}
	var uses := {}
	var lands := {}
	for i in 400:
		match i:
			60:
				for good in ["planks", "metal", "wood"]:
					sim.inventory._take(good, 9999)
				for kind in ["workshop", "house"]: # planned, not paid for: the plans ask for room in the store
					sim.apply({"cmd": "strategy", "action": "place", "id": kind, "cell": town.nearest_valid_cell(kind, Vector3(8, 0, 0))})
			120:
				for section in [Vector2i(1, 2), Vector2i(3, 2), Vector2i(2, 1), Vector2i(2, 3)]:
					town.owned[section] = true
				town.revision += 1
			180:
				town._lift("house", 2)
				town.revision += 1
			240: # the day before winter, with a few steps to go
				while sim.clock.season_at(sim.clock.day_index() + 1) != "winter":
					sim.clock.ticks += sim.clock.ticks_per_day
				sim.clock.ticks += sim.clock.ticks_per_day - sim.clock.tick_of_day() - 20
			320:
				for kind in ["wood", "scrap"]:
					for id in sim.fields.order.duplicate():
						if sim.fields.nodes.has(id) and sim.fields.nodes[id]["kind"] == kind:
							sim.fields.take_node(id, 9999)
		sim.step()
		sim.drain_events()
		wrong["who carries and works"] += int(_bare(board.people_now()) != _bare(board._count_people({})))
		var held: Dictionary = board._held if board._held != null and board._held["of"] == town.revision else {}
		if held.has("table"):
			asked += 1
			wrong["homes that ask together"] += int(held["table"]["room"] != sim.housing.table()["room"] and held["table"]["lived_in"] == sim.housing.table()["lived_in"])
		wrong["capacity"] += int(sim.inventory.storage_capacity != sim.inventory.holder_ids().reduce(func(all, id): return all + sim.inventory.holder_capacity(id), 0))
		wrong["promised to sites"] += int(board.RAW.any(func(good): return sim.inventory.site_reserved_total(good) != sim.inventory._site_reserved.values().reduce(func(all, row): return all + int(row.get(good, 0)), 0)))
		if i % 20 == 0:
			var stores: Array = sim.inventory.holder_ids().filter(func(id): return Hubs.gives_out(id))
			wrong["nearest store"] += doors.filter(func(at): return Hubs.pickup(sim, at) != str(Hubs.ranked(sim, at, stores)[0])).size()
		board.begin_step()
		for amount in [0, 3]: # the store changes in the middle of a step too
			sim.inventory.receive_worker("planks", amount)
			var room: int = board.plan_room()
			rooms[room] = true
			wrong["room"] += int(room != (0 if town.plans.is_empty() else board._plan_room()))
		var homes: Dictionary = board._home_figures().duplicate(true)
		board.begin_step()
		board._homes_of = []
		wrong["homes"] += int(homes != board._home_figures())
		uses[homes["use"].hash()] = true
		board.end_step()
		for good in board.RAW:
			var factor: float = town.regional_factor(good)
			lands[factor] = true
			wrong["land"] += int(factor != 1.0 / town.land.gather_bonus(good, town.owned))
			wrong["fields"] += int(sim.fields.has_any(good) != sim.fields.nodes.values().any(func(node): return node["kind"] == good and int(node["units"]) > 0))
	check(asked > 100, "fixture: the homes' common list was in use (%d)" % asked)
	check(rooms.size() > 1 and uses.size() > 2 and lands.size() > 1, "fixture: plans, homes and land did change (%d, %d, %d)" % [rooms.size(), uses.size(), lands.size()])
	for what in wrong:
		check(wrong[what] == 0, "kept figures of 36 people equal those worked out anew: %s (%d wrong)" % [what, wrong[what]])

## Owner, 2026-12-23: "kinda smooth but a little bit laggy". What made single steps long was everybody looking for work
## at once and every map and distance worked out anew after each building. This counts that work instead of the time.
## A count without what has gone back to nothing.
func _bare(count: Variant) -> Variant:
	if not count is Dictionary:
		return count
	var out := {}
	for key in count:
		var one: Variant = _bare(count[key])
		if key is String and key == "made":
			continue
		if not (one is Dictionary and one.is_empty()) and not (one is int and one == 0):
			out[key] = one
	return out

func _few_searches() -> void:
	var sim := town()
	sim.inventory.storage_capacity += 3000
	for kind in ["house", "sawmill", "kiln", "well", "smelter", "workshop", "well", "camp", "drop_point", "warehouse", "sawmill", "house", "kiln", "well", "house", "sawmill"]:
		for good in sim.settlement.cost(kind):
			sim.inventory.receive_worker(good, int(sim.settlement.cost(kind)[good]))
		machine(sim, kind, 2) if sim.settlement.spec(kind)["role"] == "station" else put(sim, kind)
	while sim.workers.size() < 36:
		sim.debug_admit_survivor()
	for w in sim.workers:
		w.recover_health()
	for good in ["wood", "scrap", "food", "planks", "metal", "fuel", "water", "tools"]:
		sim.inventory.receive_worker(good, 150)
	sim.autostaff.set_enabled(true)
	sim.autostaff.looks = -100000 # nobody is moved for what it learns: the limits below were set with that split, and more
	# Haulers and Makers who stand idle ask for lists more often (the time of a step stays the same, logs/02)
	var town = sim.settlement
	var most := {"loads": 0, "machines": 0, "picks": 0}
	var all := most.duplicate()
	var wrong := 0
	var fields := 0
	var begun := 0
	var kept := 0
	var steps := 1200
	for i in steps:
		if i % 150 == 75:
			for good in ["wood", "scrap", "planks", "metal"]:
				sim.inventory.receive_worker(good, 40)
			var kind: String = ["shelter", "drop_point", "well"][begun % 3]
			var spot: Vector2i = town.nearest_valid_cell(kind, Vector3(-6, 0, 0), sim.actor_points())
			if spot.x >= 0 and town.place_site(kind, spot, false, sim.actor_points()):
				begun += 1
				sim.sync_sites()
		elif i % 150 == 140 and not town.sites.is_empty():
			var maps := [town.nav, town.worker_nav]
			sim.finish_site(town.sites[-1]["id"])
			kept += 1 if maps == [town.nav, town.worker_nav] else 0
		sim.step()
		sim.drain_events()
		for what in most:
			most[what] = maxi(most[what], int(sim.job_board.made.get(what, 0)))
			all[what] += int(sim.job_board.made.get(what, 0))
		if i % 15 == 0:
			for id in Hubs.drop_ids(sim):
				fields += 1
				var start: Vector2i = Hubs._walkable_near(town, town.worker_nav, Hubs.point_of(sim, id))
				wrong += 1 if Hubs._field(sim, id) != Hubs._flood(Hubs._solid(town.worker_nav), start) else 0
			for sid in sim.station_ids():
				var to: Vector3 = sim.stations[sid].point
				var all_stores: Dictionary = Hubs._new_orders(sim, sim.inventory.holder_ids(), town.worker_nav)
				wrong += 1 if Hubs.drop_order(sim, to) != Hubs.ranked(sim, to, all_stores["hubs"]) + Hubs.ranked(sim, to, all_stores["others"], false) else 0
	check(begun >= 6 and kept >= 6, "a finished building keeps the maps it was planned on (%d begun, %d kept)" % [begun, kept])
	check(fields > 200 and wrong == 0, "distances put right after a building are the ones measured anew (%d fields, %d wrong)" % [fields, wrong])
	check(all["loads"] > 0 and all["machines"] > 0, "fixture: people look for loads and machines")
	check(most["loads"] <= 2, "the list of loads is made at most twice in a step (%d)" % most["loads"])
	check(most["machines"] <= 3, "the machines are looked through at most three times in a step (%d)" % most["machines"])
	check(most["picks"] <= 9, "and few people think about what to gather in the same step (%d)" % most["picks"])
	check(range(1, SimWorld.Worker.LOOK_EVERY + 1).all(func(every): return sim.job_board.SURE_EVERY % every == 0) and sim.job_board.SURE_EVERY * sim.fixed_step <= 6.0, "whoever is sent to a later step has a sure turn within six seconds, and it falls on a step in which they look")
	check(all["loads"] < steps / 2 and all["loads"] + all["machines"] < steps, "most steps need no list at all (%d and %d in %d steps)" % [all["loads"], all["machines"], steps])

## The quick looks at what grows hold in the west of the valley too: the hero gathers there, and nothing goes on
## growing inside a building.
## Whoever wants to where nobody can walk goes as near as he gets, without a search over the whole map.
func _no_way_there() -> void:
	var sim := town()
	for at in [Vector2i(17, 12), Vector2i(12, 17), Vector2i(20, 18)]:
		put(sim, "house", at)
	var g: AStarGrid2D = sim.settlement.nav
	var asked := 0
	var wrong := 0
	for b in sim.settlement.buildings + [{"rect": Rect2(-2, -3.5, 4, 3)}]:
		var middle := Vector3(b["rect"].get_center().x, 0, b["rect"].get_center().y)
		for from in [Vector3(0, 0, 5), Vector3(-14, 0, 12), Vector3(18, 0, -9)]:
			var way: Array = sim.settlement.path_toward(from, middle, g)
			var long: Array = g.get_id_path(sim.settlement._nearest(from, g), sim.settlement.nav_id(middle), true)
			if way.is_empty() or long.is_empty():
				continue
			asked += 1
			var goal: Vector2i = sim.settlement.nav_id(middle)
			wrong += int((sim.settlement.nav_id(way[-1]) - goal).length_squared() > (long[-1] - goal).length_squared())
	check(asked >= 9 and wrong == 0, "the way to where nobody can stand ends as near as the long search does (%d asked, %d wrong)" % [asked, wrong])

## A plan somebody stands on is tried again a moment later, not in every step: each try measures the ways of the whole town.
func _plans_that_wait() -> void:
	var sim := town()
	var ground = sim.settlement
	for good in ["wood", "scrap", "planks", "bricks", "tools"]:
		sim.inventory.receive_worker(good, 60)
	var cell: Vector2i = ground.nearest_valid_cell("shelter", Vector3(4, 0, 6))
	ground._add_plan("shelter", cell, false, ground.preview("shelter", cell, false))
	var rect: Rect2 = ground.plans[0]["rect"]
	var on_it := [Vector3(rect.get_center().x, 0, rect.get_center().y)]
	check(ground.start_next_plan(on_it, true) == "" and ground.plans.size() == 1, "somebody stands there: the plan stays in line")
	var tries := 0
	while ground.start_next_plan([], true) == "" and tries < 50:
		tries += 1
	check(tries >= 5 and tries <= ground.WAIT_AGAIN and ground.plans.is_empty(), "it starts within a second once the place is free (after %d steps)" % tries)

## The map the infected walk by is put right building by building: the same as one made anew.
func _map_of_the_fight() -> void:
	var sim := town()
	var ground = sim.settlement
	var wrong := 0
	var weights := {}
	for turn in 12:
		if turn % 3 == 2:
			ground.lift(ground.buildings[ground.buildings.size() / 2])
			ground.relaid()
		else:
			put(sim, ["house", "sawmill", "shelter", "well"][turn % 4], Vector2i(10 + turn, 12))
		sim.combat._refresh_grid()
		var kept: AStarGrid2D = sim.combat._grid
		var solids: Dictionary = sim.combat._solid_at.duplicate(true)
		sim.combat._grid = null
		sim.combat._refresh_grid()
		var fresh: AStarGrid2D = sim.combat._grid
		for x in range(kept.region.position.x, kept.region.end.x):
			for y in range(kept.region.position.y, kept.region.end.y):
				var c := Vector2i(x, y)
				wrong += int(kept.is_point_solid(c) != fresh.is_point_solid(c) or kept.get_point_weight_scale(c) != fresh.get_point_weight_scale(c))
				weights[fresh.get_point_weight_scale(c)] = true
		wrong += int(solids != sim.combat._solid_at)
		sim.combat._grid = kept
	check(wrong == 0 and weights.size() == 2, "the map of the fight put right for one building equals one made anew (%d wrong)" % wrong)

## What is kept from step to step never holds an old town in memory after another game was loaded or begun.
func _let_go() -> void:
	var sim := town()
	for i in 60:
		sim.step()
	var left: Array = [weakref(sim), weakref(sim.job_board), weakref(sim.settlement), weakref(sim.workers[0])]
	sim = null
	check(left.all(func(ref): return ref.get_ref() == null), "a game that is over leaves nothing behind")

func _whole_valley() -> void:
	var sim := town()
	sim.setup(Config.load_data(), 3)
	var town = sim.settlement
	var missed := 0
	for node in sim.resource_nodes:
		sim.hero.teleport(Vector3(node["position"].x + 0.5, 0.8, node["position"].z))
		missed += 1 if not sim.hero_work.selected(sim).any(func(found): return found["id"] == node["id"]) else 0
	check(sim.resource_nodes.size() > 100 and missed == 0, "whatever he stands at he can gather (%d things grow, %d missed)" % [sim.resource_nodes.size(), missed])
	var built := 0
	var inside := 0
	for id in sim.fields.order.duplicate():
		var cell: Vector2i = town.cell_at(sim.fields.nodes[id]["point"]) if sim.fields.nodes.has(id) else Vector2i(-1, -1)
		if cell.x >= -1 or built == 3 or sim.settlement.nest_sections.has(town.section_of(cell)):
			continue
		town.owned[town.section_of(cell)] = true
		if town.give_building("well", cell):
			built += 1
			sim.sync_sites()
			inside += 1 if sim.fields.nodes.has(id) else 0
	check(built == 3 and inside == 0, "what grew where a building stands now is gone, in the west as well (%d built, %d still there)" % [built, inside])

## Few look for a way to cover in one step, but everybody gets a turn, also when some are shut in and never find one.
func _all_find_cover() -> void:
	var sim := town()
	put(sim, "warehouse")
	while sim.workers.size() < 16:
		sim.debug_admit_survivor()
	sim.raids.enable()
	sim.raids.wait = 99999.0
	sim.raids.band_wait = 99999.0
	sim.combat.cfg = sim.combat.cfg.duplicate(true)
	sim.combat.cfg["people"]["fear"] = 200.0
	sim.combat.cfg["people"]["calm"] = 200.0
	var shut: Vector2 = sim.settlement.buildings[0]["rect"].get_center()
	for i in sim.workers.size():
		sim.workers[i].position = Vector3(shut.x, 0, shut.y) if i < 6 else Vector3(-6 + i, 0, 12)
	var foe = sim.raids._make(sim.raids.ID_BASE + 100, "walker", Vector3(30, 0, 30))
	foe.left = 9999.0
	for i in 40:
		sim.step()
	var running: int = sim.workers.slice(6).filter(func(w): return w.sheltered or not w.route.is_empty() or w.position.distance_to(sim.combat.hiding.get(w.recruit_id, Vector3.INF)) <= 0.6).size() # the last: just at the door
	check(not sim.settlement.gets_home(sim.workers[0].position), "fixture: six people are shut in")
	check(running == sim.workers.size() - 6, "all others run for cover within seconds (%d of %d)" % [running, sim.workers.size() - 6])

## After a slow picture the engine catches up before the next one: the town takes one step in it, not all of them.
func _slow_pictures() -> void:
	var sim := town()
	var turn := 1.0 / Engine.physics_ticks_per_second
	await physics_frame
	sim._accumulator_us = 390000
	check(sim.advance(turn) == 1, "a picture gets one step, however much time has piled up")
	check(sim._accumulator_us <= 100000 and sim.step_progress_seconds() <= sim.fixed_step, "and at most one more waits for the next picture")
	check(sim._room_at(sim._frame, 1) == 0 and sim._room_at(sim._frame, 4) == 3 and sim._room_at(sim._frame + 1, 1) == 1, "more turns before the same picture give no second step; the next picture has room again")
	var ran := 0
	for i in 90:
		await physics_frame
		ran += sim.advance(turn)
	check(ran >= 14 and ran <= 17, "in a quiet game a second and a half is fifteen steps (%d)" % ran)

## A busy town: every figure a step keeps for itself equals the one worked out from scratch.
func _same_answers() -> void:
	var sim := town()
	sim.inventory.storage_capacity += 3000
	for good in ["wood", "scrap", "food", "planks", "metal", "fuel", "water", "tools"]:
		sim.inventory.receive_worker(good, 300)
	for kind in ["house", "sawmill", "kiln", "well", "smelter", "workshop", "well", "camp", "drop_point", "warehouse", "sawmill", "house", "kiln", "well", "house", "sawmill"]:
		machine(sim, kind, 2) if sim.settlement.spec(kind)["role"] == "station" else put(sim, kind)
	while sim.workers.size() < 24:
		sim.debug_admit_survivor()
	for w in sim.workers:
		w.recover_health()
	sim.inventory._take("wood", 280)
	sim.inventory._take("metal", 290)
	sim.apply({"cmd": "jobs", "action": "balance"})
	var board = sim.job_board
	var wrong := 0
	var asked := 0
	for i in 400:
		sim.step()
		if i % 20 != 0:
			continue
		var counts: Dictionary = board.town_counts()
		var live := {}
		for sid in sim.station_ids():
			live[sid] = [board.limit_reached(sim.stations[sid]), board.station_need(sim.stations[sid], board.pending_need())]
		var list: Array = board.transport_jobs().duplicate(true)
		board.begin_step()
		board.share_list(sim.workers[0])
		for turn in 2:
			for sid in sim.station_ids():
				asked += 1
				if live[sid] != [board.limit_reached(sim.stations[sid], counts), board.station_need(sim.stations[sid], board.pending_need(), null, counts)]:
					wrong += 1
			if board.transport_jobs() != list:
				wrong += 1
		board.share_list(null)
		board.end_step()
	check(asked > 200 and wrong == 0, "the figures kept for a step are the ones worked out from scratch (%d asked, %d wrong)" % [asked, wrong])
	check(board._memo == null, "nothing is kept between steps")
	for w in sim.workers: # this town was put up around them: whoever is shut in would make every spot a bad one
		if not sim.settlement.gets_home(w.position):
			w.position = sim.workers.filter(func(x): return sim.settlement.gets_home(x.position))[0].position
	_same_spots(sim)
	var started := Time.get_ticks_usec()
	for i in 300:
		sim.step()
		sim.drain_events()
	var each := float(Time.get_ticks_usec() - started) / 300000.0
	print("BENCH: %d people, %d buildings, %d machines: %.2f ms a step" % [sim.workers.size(), sim.settlement.buildings.size(), sim.stations.size(), each])
	check(each < 15.0, "a step of a busy town takes under 15 ms of its 100 (%.2f)" % each)

## Build mode judges a spot without searching every way in town; without the kept flood it searches them all.
func _same_spots(sim) -> void:
	var town = sim.settlement
	var people: Array = sim.actor_points()
	var spots := 0
	var good := 0
	var wrong := 0
	for more in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(0, 2), Vector2i(2, 2)]:
		town.owned[more] = true
	for section in town.owned:
		for i in 64:
			var cell: Vector2i = preload("res://scripts/core/valley.gd").first_cell(section) + Vector2i(i % 8, i / 8)
			if not town._footprint_preview("house", cell, false)["ok"]:
				continue
			for grid in [town.nav, town.worker_nav]:
				grid.remove_meta("reach")
			var quick: Dictionary = town.preview("house", cell, false, people)
			for grid in [town.nav, town.worker_nav]:
				grid.set_meta("reach", {})
			spots += 1
			good += 1 if quick["ok"] else 0
			wrong += 1 if quick != town.preview("house", cell, false, people) else 0
	for grid in [town.nav, town.worker_nav]:
		grid.remove_meta("reach")
	check(good > 40 and good < spots and wrong == 0, "a spot gets the same answer the short and the long way (%d spots, %d good, %d wrong)" % [spots, good, wrong])

## Owner, 2026-12-22: "a worker would stand very far away from the station", "if I stand in between two machines
## ... I should work the closest one ... speeding things up if a worker is already working on it".
func _at_the_machine() -> void:
	var sim := town()
	var saw = sim.stations[sim.station_id("sawmill", put(sim, "sawmill", Vector2i(21, 12)))]
	empty(sim)
	saw.accept_input("wood", 4)
	var maker = sim.workers[0]
	maker.recover_health()
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "maker", "quantity": 1})
	sim.hero.position = Vector3(-30, 0, -30)
	seconds(sim, 40.0, func(): return maker.state == "operating")
	check(maker.state == "operating" and saw.within_reach(maker.position), "a Maker works at the machine")
	saw.progress = 0.0
	sim.tick_stations(1.0)
	var alone: float = saw.progress
	sim.hero.teleport(Vector3(saw.point.x, 0.8, saw.point.z))
	saw.progress = 0.0
	sim.tick_stations(1.0)
	check(is_equal_approx(saw.progress, alone + 1.0), "the hero's work comes on top of the Maker's (%.2f, alone %.2f)" % [saw.progress, alone])
	sim.hero.teleport(Vector3(-30, 0.8, -30))
	saw.progress = 5.0
	sim.tick_stations(1.0)
	check(is_equal_approx(saw.progress, 5.0 + alone), "when the hero leaves, the Maker goes on alone")
	maker.position = Vector3(-10, 0, -10)
	sim.tick_stations(1.0)
	check(is_equal_approx(saw.progress, 5.0 + alone + saw.own_rate()) and saw.own_rate() < alone, "with nobody there it goes on by itself, slower")
	sim.step()
	check(maker.state != "operating", "nobody works a machine from across the town")
	# The way is closed while the Maker walks: they give the job back instead of working from where they stand.
	seconds(sim, 5.0, func(): return maker.state == "to_station")
	check(maker.state == "to_station", "fixture: the Maker is on the way again")
	sim.settlement._add_static(Rect2(saw.point.x - 1.0, saw.point.z - 1.0, 2.0, 2.0))
	sim.settlement.rebuild_navigation()
	sim.settlement.revision += 1
	sim.step()
	check(not maker.state in ["operating", "to_station"] and maker.job.is_empty(), "a closed way ends the job (%s)" % maker.state)
	# Between two machines.
	var two := town()
	var a = machine(two, "sawmill", 1)
	var b = two.stations[two.station_id("well", put(two, "well", two.settlement.cell_at(a.point)))]
	var right := 0
	var tried := 0
	var overlap := 0
	for x in range(-60, 61):
		for z in range(-60, 61):
			var p: Vector3 = (a.point + b.point) / 2.0 + Vector3(x, 0, z) * 0.1
			two.hero.position = p
			var near := [a, b].filter(func(s): return Layout.footprint_distance(p, s.footprint, s.point, s.reach) < INF)
			if near.is_empty():
				continue
			tried += 1
			overlap += 1 if near.size() == 2 else 0
			near.sort_custom(func(s, t): return Layout.wall_distance(p, s.footprint, s.point) < Layout.wall_distance(p, t.footprint, t.point))
			var got = HeroWork.work_target(two)
			right += 1 if got == near[0] or is_equal_approx(Layout.wall_distance(p, got.footprint, got.point), Layout.wall_distance(p, near[0].footprint, near[0].point)) else 0
	check(tried > 100 and right == tried, "the hero works the machine whose wall is closest (%d spots, %d between two)" % [tried, overlap])

func _arrivals() -> void:
	var sim := town()
	var usual := Vector3(0.0, 0.0, 8.1) # where person 22 used to appear
	var at: Vector2i = sim.settlement.cell_at(usual)
	for good in ["wood", "scrap", "planks"]:
		sim.inventory.receive_worker(good, 60)
	sim.settlement.owned[Vector2i(1, 2)] = true
	for good in ["well", "shelter"]:
		if sim.settlement.place(good, at + Vector2i(0, 0 if good == "well" else 1), false, []):
			break
	var inside := func(p: Vector3) -> bool:
		return sim.settlement.worker_nav.is_point_solid(sim.settlement.nav_id(p))
	while sim.workers.size() < 30:
		sim.debug_admit_survivor()
	check(not sim.workers.any(func(w): return inside.call(w.home)), "nobody's waiting spot is inside a building")
	check(sim.workers.all(func(w): return not sim.settlement.worker_path(w.position, sim.settlement.HQ).is_empty() and not inside.call(w.position)), "everybody arrives where they can walk, never inside a building")
	# Hurt Guards are carried home; the home spot may be built over by now.
	var covered: Array = sim.workers.slice(0, 1)
	covered[0].home = usual
	check(inside.call(usual), "fixture: a building stands on somebody's usual spot")
	covered[0].casualty("injured")
	check(not inside.call(covered[0].position) and not sim.settlement.worker_path(covered[0].position, sim.settlement.HQ).is_empty(), "a hurt person is never put down inside a building")
	# A newcomer when the road is closed as well: they used to stand inside the house for good, and no save was accepted.
	var closed := town()
	closed.settlement.owned[Vector2i(1, 2)] = true
	for good in ["wood", "scrap", "planks", "food"]:
		closed.inventory.receive_worker(good, 60)
	for good in ["well", "shelter"]:
		if closed.settlement.place(good, at + Vector2i(0, 0 if good == "well" else 1), false, []):
			break
	while closed.workers.size() < 20:
		closed.debug_admit_survivor()
	for i in 14:
		put_clear(closed, "shelter")
	closed.housing.refresh()
	for id in closed.housing.house_ids():
		for good in closed.housing.daily_need(closed.housing.building_of(id)):
			closed.housing.accept(id, good, closed.housing.room_for(id, good))
	closed.housing.refresh()
	closed.settlement._add_static(Rect2(Growth.ROAD_ENTRY.x - 2.0, Growth.ROAD_ENTRY.z - 2.0, 4.0, 4.0))
	closed.settlement.rebuild_navigation()
	check(closed.settlement.worker_path(Growth.ROAD_ENTRY, closed.settlement.HQ).is_empty(), "fixture: the road is closed")
	var before: int = closed.workers.size()
	closed.inventory._take("wood", 9999)
	closed.inventory.receive_worker("food", 40)
	for day in range(1, 9):
		Growth.arrive(closed, day, "wanderer")
	check(closed.workers.size() > before, "fixture: newcomers join (%d)" % (closed.workers.size() - before))
	check(closed.workers.all(func(w): return not closed.settlement.worker_path(w.position, closed.settlement.HQ).is_empty()), "with the road closed a newcomer still arrives where they can walk")
	# People keep out of nests, so a building may not close the last way between a nest and a wall.
	var ring := town()
	for good in ["wood", "scrap", "planks"]:
		ring.inventory.receive_worker(good, 60)
	ring.settlement.set_calm_nest_rings([Vector2(10, 7)] as Array[Vector2], 3.0)
	var person := Vector3(7.5, 0, 3.5)
	var spot: Vector2i = ring.settlement.cell_at(Vector3(5.5, 0, -0.5))
	var refused := 0
	for x in range(-3, 4):
		for z in range(-3, 4):
			var c := spot + Vector2i(x, z)
			if not ring.settlement.preview("sawmill", c, false, [])["ok"]:
				continue
			if not ring.settlement.preview("sawmill", c, false, [person])["ok"]:
				refused += 1
				continue
			var trial := town()
			for good in ["wood", "scrap", "planks"]:
				trial.inventory.receive_worker(good, 60)
			trial.settlement.set_calm_nest_rings([Vector2(10, 7)] as Array[Vector2], 3.0)
			trial.settlement.place("sawmill", c, false, [person])
			check(not trial.settlement.worker_path(person, trial.settlement.HQ).is_empty(), "a Sawmill at %s leaves the person a way home" % c)
	check(refused > 0, "a Sawmill that would shut a person in behind a nest is refused (%d spots)" % refused)

## Like put, but clear of the people, as the game builds.
func put_clear(sim, kind: String) -> void:
	for good in sim.settlement.cost(kind):
		sim.inventory.receive_worker(good, int(sim.settlement.cost(kind)[good]), Ledger.HQ_ID)
	var spot: Vector2i = sim.settlement.nearest_valid_cell(kind, Vector3(12, 0, 0), sim.actor_points())
	check(spot.x >= 0 and sim.settlement.place(kind, spot, false, sim.actor_points()), "fixture: a %s (%s)" % [kind, sim.settlement.last_result])
	sim.sync_stations()
	sim.housing.refresh()

## The plot is wider than the machine on it: people are drawn at the machine the player sees.
func _at_the_wall(world: World) -> void:
	var sim = world.sim
	empty(sim)
	put_clear(sim, "sawmill")
	world._rebuild_buildings()
	var saw = sim.stations.values().filter(func(s): return s.kind == "sawmill")[0]
	var view = world.recruits[0]
	var worker = sim.workers[0]
	worker.position = saw.point
	worker.job = {"type": "operate", "station": saw.id}
	worker.state = "operating"
	var seen: Rect2 = view.seen_rects.get(saw.anchor, Rect2())
	var spot: Vector3 = view._work_spot()
	var flat := Vector2(spot.x, spot.z)
	var gap := flat.distance_to(flat.clamp(seen.position, seen.end))
	check(seen.has_area() and saw.footprint.grow(0.01).encloses(seen) and gap < 0.5, "a Maker is drawn next to the Sawmill itself (%.2f m)" % gap)
	check(worker.position == saw.point, "and the real spot stays the entrance")
	worker.job = {}
	worker.state = "waiting"
	check(view._work_spot() == worker.position, "off work they are drawn where they are")

func _saving(world: World) -> void:
	var sim = world.sim
	empty(sim)
	for kind in ["sawmill", "well", "depot", "kiln", "shelter", "drop_point"]:
		put_clear(sim, kind)
	empty(sim)
	check(world.save_checkpoint(SAVE_PATH), "the town saves")
	var data := Save.capture(world)
	var full: Settlement = Save.decode(data, world.config)["settlement"]
	var quick: Settlement = Save.decode(data, world.config, true)["settlement"]
	var same: bool = full.buildings == quick.buildings and full.occupied == quick.occupied and full.owned == quick.owned and full.ledger.storage_capacity == quick.ledger.storage_capacity
	for x in range(-20, 21):
		for z in range(-20, 21):
			var id := full.nav_id(Vector3(x, 0, z))
			same = same and full.nav.is_point_solid(id) == quick.nav.is_point_solid(id) and full.worker_nav.is_point_solid(id) == quick.worker_nav.is_point_solid(id)
	check(same, "a repeated check gives the same town as a full one: buildings, ground and ways")
	# Whatever differs from the proven town is still checked in full.
	var count: int = data["buildings"].size()
	var moved := data.duplicate(true)
	moved["buildings"][count - 1]["anchor"] = moved["buildings"][0]["anchor"]
	check(Save.decode(moved, world.config, true).is_empty(), "a building moved onto another is refused")
	Save.decode(data, world.config, true)
	var door := data.duplicate(true)
	door["buildings"][0]["access"] = Vector3(99, 0, 99)
	check(Save.decode(door, world.config, true).is_empty(), "a door in the wilderness is refused")
	Save.decode(data, world.config, true)
	var level := data.duplicate(true)
	level["buildings"][0]["level"] = 99
	check(Save.decode(level, world.config, true).is_empty(), "an impossible level is refused")
	check(world.save_checkpoint(SAVE_PATH) and FileAccess.file_exists(SAVE_PATH + ".bak"), "it saves again and keeps the last save as a backup")
	put_clear(sim, "well")
	empty(sim)
	check(world.save_checkpoint(SAVE_PATH) and Save.read_best(SAVE_PATH, world.config)["settlement"].buildings.size() == sim.settlement.buildings.size(), "a new building is saved too")
	# A damaged file is never taken for the good one this session wrote.
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ_WRITE)
	f.seek(60)
	f.store_8(255)
	f.close()
	check(world.save_checkpoint(SAVE_PATH) and not Save.read_raw(SAVE_PATH + ".bak").is_empty() and not Save.read_raw(SAVE_PATH).is_empty(), "a damaged save is replaced and the good backup stays")
	check(world.load_checkpoint(SAVE_PATH), "and it loads")
