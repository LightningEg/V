extends SceneTree
## Milestone C: job board, mirror roles, stations, facts. Headless sims only.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Save = preload("res://scripts/core/session_save.gd")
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
## A settlement with a built workshop (ammo bench) and stocked HQ.
func make(seed_value: int, anchor: Vector2i = Vector2i(8, 14), scrap: int = 30) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.receive_worker("wood", 30)
	sim.inventory.receive_worker("scrap", scrap)
	var placed: bool = sim.settlement.place("ammo_bench", anchor, false, [])
	sim.sync_stations()
	if not placed:
		printerr("fixture: ammo bench failed at ", anchor, ": ", sim.settlement.last_result)
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4)) # keep the hero away from the bench
	# These fixtures test jobs and stations over long runs, not sleep (m4_tests covers night).
	sim.daynight.enabled = false
	return sim
func assign(sim: SimWorld, id: int, role: String) -> void:
	var result: Dictionary = sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": role, "quantity": 1})
	if not result["ok"]:
		printerr("assign failed: ", result["reason"])
func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
func carried(sim: SimWorld) -> int:
	var total := 0
	for w in sim.workers:
		total += w.cargo if w.cargo_kind in Inventory.KINDS else 0
	return total
## All scrap in the settlement: holders + backpacks + station input + consumed by recipes.
func scrap_everywhere(sim: SimWorld) -> int:
	var total: int = sim.inventory.stock_snapshot()["scrap"] + sim.inventory.cargo_snapshot()["scrap"]
	for w in sim.workers:
		total += w.cargo if w.cargo_kind == "scrap" else 0
	for id in sim.station_ids():
		total += int(sim.stations[id].input["scrap"]) + int(sim.stations[id].consumed["scrap"])
	return total
func _run() -> void:
	var cfg := Config.load_data()
	check(Config.validate_stations_and_jobs(cfg).is_empty(), "station and job balance validate")
	var bad: Dictionary = cfg.duplicate(true)
	bad["stations"]["reach"] = 9.0
	check(not Config.validate_stations_and_jobs(bad).is_empty(), "an absurd station reach is rejected (operator spot limits are validated with the content)")
	bad = cfg.duplicate(true)
	bad["jobs"]["priority_default"] = ["supply", "supply", "build", "wood", "scrap", "storage"]
	check(not Config.validate_stations_and_jobs(bad).is_empty(), "duplicate job category rejected")

	# --- Mirror roles end to end: operator + transporter run the bench with no hero input.
	var crew := make(101)
	assign(crew, 0, "operator")
	assign(crew, 1, "transporter")
	# M1-01: Unassigned people gather, so nobody may gather scrap while goods are counted.
	for kind in ["wood", "scrap", "food"]:
		crew.faction.set_target(kind, 0)
	var scrap_before := scrap_everywhere(crew)
	run(crew, 2400)
	var bench = crew.stations[crew.station_ids()[0]]
	check(bench.cycles >= 3 and crew.workers[0].state == "operating", "an NPC operator runs the station (%d cycles in 240 sim-s)" % bench.cycles)
	check(crew.strategy.ammo_locker > 0 or bench.output_total() > 0, "the transporter fed the bench and ammo flows on (locker %d, buffer %d)" % [crew.strategy.ammo_locker, bench.output_total()])
	check(scrap_everywhere(crew) == scrap_before, "scrap is conserved across holders, backpacks, the bench and recipes")
	var facts: Dictionary = crew.role_facts()
	check(facts.has("maker") and facts.has("hauler") and float(facts["maker"]["working"]) > 0.3, "facts report per-role working share (maker %.0f%% working)" % (float(facts["maker"]["working"]) * 100.0))
	check(float(facts["hauler"]["walking_loaded"]) > 0.0 and float(facts["hauler"]["walking_empty"]) > 0.0, "facts split hauler walking into loaded and empty")
	var shares: Dictionary = bench.fact_shares()
	check(absf(float(shares["working"]) + float(shares["waiting_input"]) + float(shares["output_full"]) + float(shares["no_operator"]) - 1.0) < 0.001, "station fact shares add up to 100%")

	# --- No operator, no output (even with a transporter stocking the bench).
	var idle := make(102)
	assign(idle, 1, "transporter")
	run(idle, 2000)
	var idle_bench = idle.stations[idle.station_ids()[0]]
	check(idle_bench.cycles == 0 and idle_bench.input_total() > 0 and idle_bench.state == "no_operator", "a stocked station with no operator produces nothing")

	# --- An operator alone cannot fetch inputs (strictly in role).
	var alone := make(103)
	# M1-01: an operator is a Maker pinned to the station (an unpinned Maker also carries). Pin first,
	# then make them a Maker, so no haul starts before the pin.
	for kind in ["wood", "scrap", "food"]:
		alone.faction.set_target(kind, 0) # Unassigned gatherers would drop scrap into the bench
	check(alone.apply({"cmd": "jobs", "action": "workplace", "id": 0, "target": alone.station_ids()[0]})["ok"], "fixture: the person is pinned to the bench")
	assign(alone, 0, "maker")
	run(alone, 1500)
	var alone_bench = alone.stations[alone.station_ids()[0]]
	check(alone_bench.cycles == 0 and alone_bench.input_total() == 0 and alone_bench.state == "waiting_input", "operators never fetch inputs: the bench reports waiting for input")

	# --- Layout is distance only: the same crew produces less when the bench is farther from the HQ stock.
	var near := make(104, Vector2i(8, 14))
	var far := make(104, Vector2i(9, 8))
	var near_dist: float = near.stations[near.station_ids()[0]].point.distance_to(Vector3(0, 0, 4))
	var far_dist: float = far.stations[far.station_ids()[0]].point.distance_to(Vector3(0, 0, 4))
	if far_dist < near_dist:
		var swap := near
		near = far
		far = swap
	var times := {}
	for sim in [near, far]:
		assign(sim, 0, "operator")
		assign(sim, 1, "transporter")
		sim.workers[1].cap = 2 # small carry: every cycle needs a trip, so walking distance sets the pace
		var bench_ref = sim.stations[sim.station_ids()[0]]
		var ticks := 0
		while bench_ref.cycles < 5 and ticks < 4000:
			sim.step()
			ticks += 1
		times[sim] = ticks
	check(int(times[near]) < int(times[far]) and int(times[far]) < 4000, "throughput falls when the station is farther from its inputs (%.1f s vs %.1f s for 5 cycles; %.1f m vs %.1f m from the HQ)" % [float(times[near]) / 10.0, float(times[far]) / 10.0, near_dist, far_dist])

	# --- Reservations: two transporters never fetch the same units.
	var pair := make(105, Vector2i(8, 14), 40)
	assign(pair, 0, "transporter")
	assign(pair, 1, "transporter")
	assign(pair, 2, "transporter")
	var double_booked := false
	var overfed := false
	var pair_bench = pair.stations[pair.station_ids()[0]]
	for i in range(1500):
		pair.step()
		var carried_to_bench := 0
		var keys := {}
		for w in pair.workers:
			if w.job.get("type") == "transport":
				carried_to_bench += int(w.job["qty"]) if w.job["to"]["id"] == pair_bench.id else 0
		if pair_bench.input_total() + carried_to_bench > pair_bench.input_capacity:
			overfed = true
		var seen := {}
		for w in pair.workers:
			if w.job.get("type") == "operate":
				seen[w.job["station"]] = int(seen.get(w.job["station"], 0)) + 1
		for sid in seen:
			if int(seen[sid]) > pair.stations[sid].spots:
				double_booked = true
	check(not overfed, "in-transit quantities are reserved: buffer plus deliveries never exceed capacity")
	var ops := make(106)
	assign(ops, 0, "operator")
	assign(ops, 1, "operator")
	assign(ops, 2, "operator")
	run(ops, 400)
	var spot_holders := 0
	for w in ops.workers:
		if w.job.get("type") == "operate":
			spot_holders += 1
	check(spot_holders == 1 and ops.job_board.spots_taken(ops.station_ids()[0]) == 1 and not double_booked, "one person per operator spot: three operators, one spot, one reservation")

	# --- Starving category gets workers when its priority is raised (generalists).
	var gen := SimWorld.new()
	gen.setup(cfg, 107)
	gen.apply({"cmd": "jobs", "action": "order", "order": ["food", "scrap", "wood", "supply", "build", "storage"]})
	for kind in ["wood", "scrap", "food"]:
		gen.apply({"cmd": "faction", "action": "target", "value": kind, "quantity": 60})
	for id in range(3):
		assign(gen, id, "generalist")
	run(gen, 20)
	var kinds_first := []
	for w in gen.workers:
		kinds_first.append(w.work_kind())
	check(kinds_first.count("food") == 3, "generalists all take the top-priority category (%s)" % str(kinds_first))
	gen.apply({"cmd": "jobs", "action": "order", "order": ["scrap", "food", "wood", "supply", "build", "storage"]})
	var steps_to_scrap := -1
	for i in range(1500):
		gen.step()
		var scrap_count := 0
		for w in gen.workers:
			if w.work_kind() == "scrap":
				scrap_count += 1
		if scrap_count >= 2:
			steps_to_scrap = i
			break
	check(steps_to_scrap >= 0 and steps_to_scrap < 900, "raising a category's priority sends generalists to it (after %.0f sim-s)" % (float(steps_to_scrap) / 10.0))
	var invalid: Dictionary = gen.apply({"cmd": "jobs", "action": "order", "order": ["wood", "wood", "scrap", "supply", "build", "storage"]})
	check(not invalid["ok"] and gen.job_board.priority_order[0] == "scrap", "an invalid priority list is rejected and changes nothing")
	var listing: Array = gen.job_board.listing()
	var gather_scrap := listing.filter(func(j): return j["id"] == "gather:scrap")
	check(gather_scrap.size() == 1 and gather_scrap[0]["workers"].size() >= 2, "the job listing shows who holds the gather job (reservations are derived from workers)")

	# --- Role change mid-trip keeps the cargo.
	var swap_sim := make(108)
	assign(swap_sim, 0, "transporter")
	var worker = swap_sim.workers[0]
	var guard := 0
	while worker.cargo == 0 and guard < 3000:
		swap_sim.step()
		guard += 1
	var in_hand: int = worker.cargo
	# M1-01: Unassigned people gather, so nobody may gather scrap while goods are counted.
	for kind in ["wood", "scrap", "food"]:
		swap_sim.faction.set_target(kind, 0)
	var total_before: int = scrap_everywhere(swap_sim)
	assign(swap_sim, 0, "wood")
	run(swap_sim, 800)
	check(in_hand > 0 and worker.requested_role == "wood" and worker.role == "wood" and worker.job.is_empty(), "role change mid-trip: the carried cargo (%d) was delivered, then the worker switched role" % in_hand)
	check(scrap_everywhere(swap_sim) == total_before, "a role change mid-trip loses no goods")

	# --- Storage rule: keep wood at the HQ by hauling from a depot.
	var rule := SimWorld.new()
	rule.setup(cfg, 109)
	rule.inventory.receive_worker("wood", 20)
	rule.inventory.receive_worker("scrap", 20)
	rule.settlement.place("depot", Vector2i(8, 10), false, [])
	rule.inventory.take_from_holder("hq", "wood", 20)
	rule.inventory.receive_worker("wood", 20, "depot_8_10")
	var hq_before: int = rule.inventory.holder_stock("hq")["wood"]
	rule.apply({"cmd": "jobs", "action": "keep", "good": "wood", "amount": hq_before + 12})
	assign(rule, 0, "transporter")
	run(rule, 1500)
	check(rule.inventory.holder_stock("hq")["wood"] >= hq_before + 12 - 1 and rule.inventory.holder_stock("hq")["wood"] <= hq_before + 12, "a keep-at-HQ rule makes transporters move surplus from a depot")

	# --- Long run: conservation with several workers and many jobs.
	var soak := make(110, Vector2i(8, 14), 40)
	assign(soak, 0, "operator")
	assign(soak, 1, "transporter")
	assign(soak, 2, "generalist")
	soak.apply({"cmd": "faction", "action": "target", "value": "scrap", "quantity": 40})
	var start_total: int = soak.inventory.stock_total() + soak.inventory.cargo_total() + soak.inventory.cache_total()
	var ok := true
	for round in range(20):
		run(soak, 1000)
		var produced := 0
		var in_backpacks := 0
		for w in soak.workers:
			produced += w.produced
			in_backpacks += w.cargo if w.cargo_kind in Inventory.KINDS else 0
		var bench_scrap := 0
		var burned := 0
		for id in soak.station_ids():
			bench_scrap += int(soak.stations[id].input["scrap"])
			burned += int(soak.stations[id].consumed["scrap"])
		var held: int = soak.inventory.stock_total() + soak.inventory.cargo_total() + soak.inventory.cache_total() + in_backpacks + bench_scrap + burned
		ok = ok and held == start_total + produced and soak.inventory.stock_total() <= soak.inventory.storage_capacity
	check(ok, "ledger conservation over 20,000 steps with an operator, a transporter and a generalist")
	check(soak.stations[soak.station_ids()[0]].cycles > 0, "the soak run produced real station output")

	# --- Determinism of the whole job system.
	var a := make(111)
	var b := make(111)
	for copy in [a, b]:
		assign(copy, 0, "operator")
		assign(copy, 1, "transporter")
		assign(copy, 2, "generalist")
		run(copy, 3000)
	check(a.state_digest() == b.state_digest(), "job system is deterministic (identical digest)")
	await _world_suite(cfg)
	print("Jobs and stations: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

func new_world() -> World:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	return world

func _world_suite(cfg: Dictionary) -> void:
	var path := "user://jobs-test.dat"
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	var world := new_world()
	world.inventory.receive_worker("wood", 30)
	world.inventory.receive_worker("scrap", 30)
	check(world.settlement.place("ammo_bench", Vector2i(8, 14), false, []), "ammo bench fixture placed")
	world.sim.sync_stations()
	world._rebuild_buildings()
	# Roles and priorities through the UI command paths.
	check(world.faction_command("assign", 0, "operator", 1) and world.faction_command("assign", 1, "transporter", 1) and world.faction_command("assign", 2, "generalist", 1), "operator, transporter and generalist roles can be assigned")
	check(world.recruits[1].requested_role == "hauler" and world.faction_panel.ROLE_OPTIONS.has("maker") and world.faction_panel.group_of("operator") == "maker", "the people panel offers the jobs (operators fold into Maker)")
	var first: String = world.sim.job_board.priority_order[0]
	check(world.faction_command("job_move", 1, "up", 1) and world.sim.job_board.priority_order[0] != first, "a priority category moves up with the panel command")
	check(not world.faction_command("job_move", 0, "up", 1), "the top category cannot move further up")
	var index := 0
	for i in range(world.settlement.buildings.size()):
		if world.settlement.buildings[i]["kind"] == "ammo_bench":
			index = i
	world.selection = {"type": "building", "id": index}
	var before_weight: float = world.sim.job_board.station_weight(world.sim.stations[world.sim.station_ids()[0]])
	world._cycle_building_priority()
	check(world.settlement.buildings[index]["priority"] == "high" and world.sim.job_board.station_weight(world.sim.stations[world.sim.station_ids()[0]]) == before_weight * 2.0, "tapping the building priority raises its request weight (x2)")
	check(world._selection_text().contains("Ammo Bench") and world._selection_text().contains("priority high"), "the building card shows station facts and priority")
	world.selection = {"type": "worker", "id": 1}
	for i in range(80):
		world._tick_workers(0.1)
	check(world._selection_text().contains("Time:") and world._selection_text().contains("working"), "the worker card reports facts: time working, walking and waiting")
	# Save while a transporter is carrying; continuation must equal an uninterrupted run.
	var guard := 0
	while world.sim.workers[1].job.get("type") != "transport" or world.sim.workers[1].state != "to_dest":
		world._tick_workers(0.1)
		guard += 1
		if guard > 3000:
			break
	check(world.sim.workers[1].cargo > 0, "fixture saves while a transporter is mid-trip with cargo")
	check(world.save_checkpoint(path), "checkpoint written mid-job")
	var restored := new_world()
	check(restored.load_checkpoint(path), "checkpoint restores")
	check(restored.sim.state_digest() == world.sim.state_digest(), "restored job state digest equals the saved state")
	check(restored.sim.workers[1].job == world.sim.workers[1].job and restored.sim.workers[1].cargo == world.sim.workers[1].cargo and restored.sim.job_board.priority_order == world.sim.job_board.priority_order, "job, cargo and priority order survive the save")
	check(restored.settlement.buildings[index]["priority"] == "high", "building priority survives the save")
	for i in range(600):
		world._tick_workers(0.1)
		restored._tick_workers(0.1)
	check(world.sim.state_digest() == restored.sim.state_digest(), "save -> load -> continue equals uninterrupted continuation mid-job")
	var data := Save.capture(world)
	var bad := data.duplicate(true)
	bad["workers"][1]["job"] = {"type": "transport", "good": "diamonds", "qty": 3, "from": {"type": "holder", "id": "hq"}, "to": {"type": "holder", "id": "hq"}}
	check(Save.decode(bad, cfg).is_empty(), "a saved job with an unknown good is rejected")
	bad = data.duplicate(true)
	bad["jobs"]["order"] = ["wood", "wood", "scrap", "supply", "build", "storage"]
	check(Save.decode(bad, cfg).is_empty(), "a corrupt priority order is rejected")
	bad = data.duplicate(true)
	bad["stations"] = {}
	check(Save.decode(bad, cfg).is_empty(), "stations must match the built station buildings")
	var v5 := data.duplicate(true)
	v5["schema"] = 5
	v5.erase("stations")
	v5.erase("jobs")
	var migrated := Save.decode(v5, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION and migrated["stations"].size() == 1, "a v5 save migrates: stations are created fresh from the ammo bench")
	world.queue_free()
	restored.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
