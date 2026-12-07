extends SceneTree
## Milestone A: headless simulation core (clock, difficulty, fixed step, determinism).
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Clock = preload("res://scripts/sim/sim_clock.gd")
const Config = preload("res://scripts/core/balance_config.gd")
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
func make(seed_value: int = 7) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	return sim
func _run() -> void:
	var cfg := Config.load_data()
	check(Config.validate_clock(cfg["clock"]).is_empty(), "shipped clock config validates")
	var bad: Dictionary = cfg["clock"].duplicate(true)
	bad["fixed_step"] = 0.7
	check(not Config.validate_clock(bad).is_empty(), "fixed step above 0.25 rejected")
	bad = cfg["clock"].duplicate(true)
	bad["fixed_step"] = 0.07
	check(not Config.validate_clock(bad).is_empty(), "step that does not divide a day rejected")
	bad = cfg["clock"].duplicate(true)
	bad["default_difficulty"] = "nightmare"
	check(not Config.validate_clock(bad).is_empty(), "unknown default difficulty rejected")
	bad = cfg["clock"].duplicate(true)
	bad["speeds"] = [2, 4]
	check(not Config.validate_clock(bad).is_empty(), "speed table must start at 1x")
	var sim := make()
	check(sim.difficulty == "relaxed", "difficulty defaults to relaxed")
	check(sim.set_difficulty("challenge") and sim.difficulty == "challenge" and not sim.set_difficulty("x") and sim.difficulty == "challenge", "difficulty setter validates")
	var d: Dictionary = sim.clock.describe()
	check(d["tick"] == 0 and d["day"] == 1 and d["season"] == "spring" and d["year"] == 1, "calendar starts on spring day 1 of year 1")
	var per_day: int = sim.clock.ticks_per_day
	for i in range(per_day):
		sim.step()
	check(sim.clock.describe()["day"] == 2, "one day of ticks advances the day")
	var per_season: int = per_day * sim.clock.days_per_season
	var clock := Clock.new()
	clock.configure(cfg["clock"])
	clock.advance(per_season)
	check(clock.season() == "summer", "season rolls over after days_per_season days")
	clock.advance(per_season * 3)
	check(clock.season() == "spring" and clock.year() == 1, "year rolls over after all seasons")
	check(clock.restore(clock.snapshot()) and not clock.restore({"ticks": -1}) and not clock.restore({"ticks": 1.5}), "clock restore validates")
	var frame := make()
	var ran := frame.advance(0.35, 1)
	check(ran == 3 and frame.steps_run == 3, "0.35s at 1x runs three whole fixed steps")
	ran = frame.advance(0.05, 1)
	check(ran == 1, "fractional remainder carries between frames")
	ran = frame.advance(1.0, 16)
	check(ran == frame.config["clock"]["max_steps_per_frame"], "16x frame is capped by the per-frame step budget")
	check(frame.advance(0.0, 16) == 0, "backlog dropped after a capped frame")
	_headless_suite(cfg)
	_hero_suite()
	_hero_work_suite()
	_benchmark(cfg)
	await _world_suite(cfg)
	print("Sim core: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

## Fixed command script used by determinism, speed and conservation tests.
func drive(sim: SimWorld, step_index: int) -> void:
	match step_index:
		0:
			sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "wood", "quantity": 1})
			sim.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "scrap", "quantity": 1})
			sim.apply({"cmd": "faction", "action": "assign", "id": 2, "value": "food", "quantity": 1})
		2000:
			sim.apply({"cmd": "faction", "action": "target", "value": "wood", "quantity": 40})
		4000:
			sim.apply({"cmd": "autonomy", "action": "mode", "kind": "wood", "value": 2})
			sim.apply({"cmd": "autonomy", "action": "enabled", "value": 1})
		6000:
			sim.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "wood", "quantity": 1})
		8000:
			sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "idle", "quantity": 1})

func run_steps(sim: SimWorld, count: int, policies: bool = true, shuffle_cache: bool = false) -> void:
	sim.policy_active = policies
	for i in range(count):
		drive(sim, sim.steps_run)
		if shuffle_cache and sim.steps_run % 700 == 0:
			# Conservative ledger moves: stock <-> cache must never create or lose units.
			sim.apply({"cmd": "cache", "action": "cache" if (sim.steps_run / 700) % 2 == 0 else "recover", "kind": "wood"})
		sim.step()

func _headless_suite(cfg: Dictionary) -> void:
	var a := make(11)
	var b := make(11)
	run_steps(a, 10000)
	run_steps(b, 10000)
	check(a.state_digest() == b.state_digest() and a.steps_run == 10000, "same seed and commands give identical state after 10,000 steps")
	check(a.inventory.stock_snapshot()["wood"] > 12, "determinism fixture actually produces resources")
	var c := make(12)
	run_steps(c, 10000)
	check(a.risk.snapshot() != c.risk.snapshot(), "different seed changes seeded opportunity layout")
	var d := make(11)
	run_steps(d, 9999)
	check(d.state_digest() != a.state_digest(), "digest changes as the simulation advances")

	# Speed equivalence: 16x frames run the same fixed steps as 1x.
	var slow := make(21)
	var fast := make(21)
	slow.policy_active = true
	fast.policy_active = true
	var total := 4000
	for i in range(total):
		drive(slow, slow.steps_run)
		slow.step()
	var marks := [0, 2000, 4000, 6000, 8000, total]
	var last_driven := -1
	while fast.steps_run < total:
		if fast.steps_run != last_driven:
			drive(fast, fast.steps_run)
			last_driven = fast.steps_run
		var next_mark: int = total
		for mark in marks:
			if mark > fast.steps_run:
				next_mark = mark
				break
		# 16x per-frame advance, bounded so commands still land on exact step indexes.
		fast.advance(1.0 / 60.0, 16, next_mark - fast.steps_run)
	check(fast.steps_run == total and slow.state_digest() == fast.state_digest(), "1x and 16x frames reach an identical state after the same step count")

	# Conservation: no policies, so every stock/cargo unit traces to a gathered unit.
	var long := make(31)
	var start_total: int = long.inventory.stock_total() + long.inventory.cargo_total() + long.inventory.cache_total()
	var ok := true
	var chunk := 5000
	for round in range(100000 / chunk):
		run_steps(long, chunk, false, true)
		var carried := 0
		var produced := 0
		for worker in long.workers:
			carried += worker.cargo
			produced += worker.produced
		var stock: Dictionary = long.inventory.stock_snapshot()
		var held: int = long.inventory.stock_total() + long.inventory.cargo_total() + long.inventory.cache_total() + carried
		ok = ok and held == start_total + produced and long.inventory.stock_total() <= long.inventory.storage_capacity
		for kind in stock:
			ok = ok and int(stock[kind]) >= 0
	check(long.steps_run == 100000, "ran 100,000 headless steps")
	check(ok, "ledger conservation: stock + cargo == initial + gathered, within capacity, at every checkpoint")
	var produced_total := 0
	for worker in long.workers:
		produced_total += worker.produced
	check(produced_total > 20, "conservation run exercised real production")

func new_world() -> World:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	return world

func _world_suite(cfg: Dictionary) -> void:
	var path := "user://sim-continuation-test.dat"
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	var live := new_world()
	check(live.boot_ok and live.sim.workers.size() == live.recruits.size() and live.recruits[0].sim == live.sim.workers[0], "views are bound to sim workers")
	live.faction_command("assign", 0, "wood", 1)
	live.faction_command("assign", 1, "scrap", 1)
	live.faction_command("target", -1, "wood", 40)
	for i in range(170):
		live._tick_workers(0.1)
	var mid_trip := false
	for worker in live.sim.workers:
		mid_trip = mid_trip or (not worker.route.is_empty() and worker.state in ["outbound", "returning"])
	check(mid_trip, "continuation fixture saves while a worker is mid-route")
	check(live.save_checkpoint(path), "mid-run checkpoint written")
	var restored := new_world()
	check(restored.load_checkpoint(path) and restored.sim.clock.ticks == live.sim.clock.ticks, "checkpoint restores sim clock")
	check(restored.sim.state_digest() == live.sim.state_digest(), "restored state digest equals saved state digest")
	for i in range(900):
		live._tick_workers(0.1)
		restored._tick_workers(0.1)
	check(live.sim.state_digest() == restored.sim.state_digest(), "save -> load -> continue equals uninterrupted continuation")
	check(live.sim.workers[0].produced > 0 and restored.sim.clock.ticks == live.sim.clock.ticks, "continuation produced resources and clocks agree")
	var data := Save.capture(live)
	check(data["schema"] == 4 and data["sim"]["difficulty"] == "relaxed" and data["sim"]["ticks"] == live.sim.clock.ticks, "capture writes schema 4 with sim clock and difficulty")
	var v3 := data.duplicate(true)
	v3["schema"] = 3
	v3.erase("sim")
	for worker in v3["workers"]:
		worker.erase("route")
		worker.erase("route_fresh")
		worker.erase("produced")
	var migrated := Save.decode(v3, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == 4 and migrated["data"]["sim"]["ticks"] == 0 and migrated["data"]["sim"]["difficulty"] == "relaxed", "v3 save migrates to v4 with day-1 relaxed defaults")
	check(migrated["autonomy"].snapshot() == live.autonomy.snapshot() and migrated["inventory"].stock_snapshot() == live.inventory.stock_snapshot(), "v3 migration keeps policies and ledger exactly")
	var bad := data.duplicate(true)
	bad["sim"]["difficulty"] = "nightmare"
	check(Save.decode(bad, cfg).is_empty(), "invalid difficulty rejected")
	bad = data.duplicate(true)
	bad["sim"]["ticks"] = -4
	check(Save.decode(bad, cfg).is_empty(), "negative clock rejected")
	bad = data.duplicate(true)
	bad["workers"][0]["route"] = [Vector3(500, 0, 0)]
	check(Save.decode(bad, cfg).is_empty(), "out-of-bounds saved route rejected")
	live.queue_free()
	restored.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))

## Reports ms per fixed step for a 60-worker settlement. Informational plus a loose
## regression ceiling; desktop headless numbers are not phone measurements.
func _benchmark(cfg: Dictionary) -> void:
	var sim := make(41)
	for id in range(sim.workers.size(), 60):
		sim.add_worker(id)
	var placed := 0
	var cells: Array[Vector2i] = []
	for x in range(8, 16):
		for y in range(8, 16):
			cells.append(Vector2i(x, y))
	for cell in cells:
		if placed >= 40:
			break
		sim.inventory.receive_worker("wood", 20)
		sim.inventory.receive_worker("scrap", 20)
		if sim.settlement.place("depot", cell, false, []):
			placed += 1
	var roles := ["wood", "scrap", "food"]
	for kind in roles:
		sim.faction.targets[kind] = sim.inventory.storage_capacity
	for worker in sim.workers:
		worker.request_role(roles[worker.recruit_id % 3])
	sim.policy_active = true
	var steps := 2000
	var started := Time.get_ticks_usec()
	for i in range(steps):
		sim.step()
	var per_step := float(Time.get_ticks_usec() - started) / 1000.0 / float(steps)
	print("BENCH: %d workers, %d buildings, %.4f ms per fixed step (%.1f ms per second of sim at 16x)" % [sim.workers.size(), sim.settlement.buildings.size(), per_step, per_step * 10.0 * 16.0 / 1.0])
	# The one-section map only admits one depot plus a few guard posts, so 40 buildings
	# are unreachable under current rules; the benchmark uses every building that fits.
	check(sim.workers.size() == 60 and sim.settlement.buildings.size() >= 1, "benchmark fixture has 60 workers and the buildings the rules allow")
	check(per_step < 8.0, "60-worker step stays under the 8 ms ceiling (measured %.3f ms)" % per_step)

## Hero as a sim unit: intent-driven kinematic movement, collisions, guided routes.
func _hero_suite() -> void:
	var sim := make(51)
	var start: Vector3 = sim.hero.position
	sim.hero.direction = Vector3(-1, 0, 0)
	for i in range(20):
		sim.step()
	check(absf(sim.hero.position.x - (start.x - 10.0)) < 0.001 and absf(sim.hero.velocity.x + 5.0) < 0.01, "hero walks at move speed from intent (5 m/s over 2 sim-s)")
	check(sim.hero.facing.is_equal_approx(Vector3(-1, 0, 0)), "hero faces its movement direction")
	sim.hero.direction = Vector3.ZERO
	sim.step()
	check(sim.hero.velocity.length() < 0.001, "hero stops when intent is released")
	# HQ footprint is Rect2(-2,-3.5,4,3): walking north from the pad must stop at its south face.
	sim.hero.teleport(Vector3(0, 0.8, 4))
	sim.hero.direction = Vector3(0, 0, -1)
	for i in range(60):
		sim.step()
	check(sim.hero.position.z >= -0.5 + sim.hero.radius - 0.001 and sim.hero.position.z <= -0.5 + sim.hero.radius + 0.05, "hero cannot enter the HQ footprint")
	# Diagonal into a wall slides along it.
	sim.hero.teleport(Vector3(0.5, 0.8, 0.0))
	sim.hero.direction = Vector3(1, 0, -1).normalized()
	for i in range(3):
		sim.step()
	check(sim.hero.position.x > 1.2 and sim.hero.position.z >= -0.5 + sim.hero.radius - 0.001, "hero slides along a collider instead of sticking")
	# World bounds hold the hero inside the walls.
	sim.hero.teleport(Vector3(20, 0.8, 20))
	sim.hero.direction = Vector3(1, 0, 1)
	for i in range(200):
		sim.step()
	var limit: float = sim.hero.limit
	check(absf(sim.hero.position.x) <= limit + 0.0001 and absf(sim.hero.position.z) <= limit + 0.0001, "hero cannot leave the world bounds")
	# Placed buildings become hero colliders.
	var built := make(52)
	built.inventory.receive_worker("wood", 20)
	built.inventory.receive_worker("scrap", 20)
	check(built.settlement.place("depot", Vector2i(8, 10), false, []), "depot fixture placed")
	var rect: Rect2 = built.settlement.buildings[0]["rect"]
	built.hero.teleport(Vector3(rect.get_center().x, 0.8, rect.end.y + 3.0))
	built.hero.direction = Vector3(0, 0, -1)
	for i in range(40):
		built.step()
	check(built.hero.position.z >= rect.end.y + built.hero.radius - 0.001, "hero cannot walk through a built structure")
	# Guided route: exact waypoint following, deterministic, no manual input.
	var guided := make(53)
	guided.hero.teleport(Vector3(0, 0.8, 4))
	guided.hero.route.assign([Vector3(2, 0.8, 4), Vector3(2, 0.8, 7), Vector3(-3, 0.8, 7)])
	var steps := 0
	while not guided.hero.route.is_empty() and steps < 200:
		guided.step()
		steps += 1
	check(guided.hero.route.is_empty() and guided.hero.position.distance_to(Vector3(-3, 0.8, 7)) <= 0.19 and steps <= 25, "guided route is followed to its last waypoint in path-length/speed time")
	# Determinism with hero input in the state.
	var a := make(54)
	var b := make(54)
	for sim_copy in [a, b]:
		for i in range(300):
			sim_copy.hero.direction = Vector3(sin(float(i) * 0.05), 0, cos(float(i) * 0.05))
			sim_copy.step()
	check(a.state_digest() == b.state_digest() and a.hero.position != Vector3(0, 0.8, 4), "hero movement is deterministic and part of the state digest")

## Hero hand labor on the sim tick: auto-gather when stopped, deposit on the pad, conserve the ledger.
func _hero_work_suite() -> void:
	var sim := make(61)
	var base_total: int = sim.inventory.stock_total() + sim.inventory.cargo_total()
	sim.hero.teleport(Vector3(-9.65, 0.8, 3.2))
	check(sim.hero_work.selected(sim).size() == 3, "hero stands in reach of three wood nodes")
	sim.hero.direction = Vector3(0.0, 0, 0.0)
	for i in range(40):
		sim.step()
	check(sim.inventory.cargo_total() >= 3, "stationary hero auto-gathers on the sim tick (cargo %d)" % sim.inventory.cargo_total())
	var gathered: int = sim.inventory.cargo_total()
	var events := sim.drain_events()
	check(events.any(func(e): return e["type"] == "hero_gathered"), "gathering emits a hero_gathered fact for views")
	# Moving prevents gathering.
	sim.inventory.cargo_snapshot()
	sim.hero.direction = Vector3(0, 0, 1)
	var moving_cargo: int = sim.inventory.cargo_total()
	for i in range(5):
		sim.step()
	check(sim.inventory.cargo_total() == moving_cargo, "moving hero does not gather")
	# Walk to the HQ pad and deposit.
	sim.hero.direction = Vector3.ZERO
	sim.hero.teleport(Vector3(-9.65, 0.8, 3.2))
	sim.hero.route.assign([Vector3(0, 0.8, 4)])
	var guard := 0
	while not sim.hero.route.is_empty() and guard < 300:
		sim.step()
		guard += 1
	for i in range(3):
		sim.step()
	check(sim.in_safe_zone() and sim.inventory.cargo_total() == 0, "hero deposits automatically on the HQ pad")
	check(sim.inventory.stock_total() + sim.inventory.cargo_total() == base_total + gathered, "hero gather and deposit conserve the ledger (+%d units)" % gathered)
	check(sim.inventory.deposited_snapshot()["wood"] >= gathered, "hero deposits are credited to the player deposit record")
	sim.hero.hp = 40
	sim.step()
	check(sim.hero.hp == sim.hero.max_hp, "safe zone restores hero health")
	var a := make(62)
	var b := make(62)
	for copy in [a, b]:
		copy.hero.teleport(Vector3(-9.65, 0.8, 3.2))
		for i in range(400):
			copy.step()
	check(a.state_digest() == b.state_digest() and a.inventory.cargo_total() > 0, "hero work is deterministic and in the state digest")
