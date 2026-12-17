extends SceneTree
## Milestone A: headless simulation core (clock, difficulty, fixed step, determinism).
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Clock = preload("res://scripts/sim/sim_clock.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const HeroCombat = preload("res://scripts/sim/sim_hero_combat.gd")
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
	# M0-05: fixture keeps the old 1 s gather time; this suite checks mechanics, not pace.
	var fixture_cfg := Config.load_data()
	fixture_cfg["workers"]["work_seconds"] = 1
	var sim := SimWorld.new()
	sim.setup(fixture_cfg, seed_value)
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
	var clock := Clock.new()
	clock.configure(cfg["clock"])
	# PD-18 (owner decision 2026-12-08): a ~46-minute year, winter about 12 minutes.
	check(clock.days_per_year() == 23 and clock.ticks_per_day == 1200 and clock.daylight_ticks == 900, "a year is 23 days; a day is 120 s with 90 s of daylight")
	clock.advance(per_day * 6)
	check(clock.season() == "summer", "spring lasts 6 days, then summer")
	clock.advance(per_day * 6)
	check(clock.season() == "autumn", "summer lasts 6 days, then autumn")
	clock.advance(per_day * 5)
	check(clock.season() == "winter", "autumn lasts 5 days, then winter")
	clock.advance(per_day * 6)
	check(clock.season() == "spring" and clock.year() == 1 and clock.day_of_year() == 0, "winter lasts 6 days (12 min), then the year rolls over")
	clock.restore({"ticks": 0})
	check(not clock.is_night() and clock.night_progress() == 0.0, "the day starts at dawn")
	clock.advance(899)
	check(not clock.is_night(), "the last daylight tick is still day")
	clock.advance(1)
	check(clock.is_night() and clock.night_progress() == 0.0, "night begins after 90 s of daylight")
	clock.advance(150)
	check(is_equal_approx(clock.night_progress(), 0.5), "night progress runs 0..1 across 30 s")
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
	_combat_suite()
	_storage_suite(cfg)
	_station_suite(cfg)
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
	# M0-05: a gather takes 6 s now, so step until a worker is really on the road home (not a fixed 170 ticks).
	var mid_trip := false
	for i in range(3000):
		live._tick_workers(0.1)
		for worker in live.sim.workers:
			mid_trip = mid_trip or (not worker.route.is_empty() and worker.state == "returning")
		if mid_trip:
			break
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
	check(data["schema"] == Save.VERSION and data["sim"]["difficulty"] == "relaxed" and data["sim"]["ticks"] == live.sim.clock.ticks, "capture writes schema 8 with sim clock and difficulty")
	var v3 := data.duplicate(true)
	v3["schema"] = 3
	v3.erase("sim")
	for worker in v3["workers"]:
		worker.erase("route")
		worker.erase("route_fresh")
		worker.erase("produced")
	var migrated := Save.decode(v3, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION and migrated["data"]["sim"]["ticks"] == 0 and migrated["data"]["sim"]["difficulty"] == "relaxed", "v3 save migrates to the current schema with day-1 relaxed defaults")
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
	# Phase A: the bounds are the valley's walls (96 m), not the old 48 m town.
	check(sim.hero.position.x <= sim.hero.hi + 0.0001 and sim.hero.position.z <= sim.hero.hi + 0.0001 and sim.hero.position.x > 40.0, "hero walks out into the valley but cannot leave its bounds (%s)" % str(sim.hero.position))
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

## Hero hand labor on the sim tick: auto-gather when stopped, Deposit on the pad, conserve the ledger.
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
	check(sim.in_safe_zone() and sim.inventory.cargo_total() == gathered, "the hero keeps the cargo on the HQ pad until Deposit (owner, 2026-12-17)")
	check(sim.apply({"cmd": "hero", "action": "deposit"})["ok"] and sim.inventory.cargo_total() == 0, "the Deposit command on the HQ pad empties the backpack")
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

## Engaged nest fight fixture: hero in the arena, every enemy engaged, only `alive` kept.
func arena_sim(seed_value: int, alive: Array) -> SimWorld:
	var sim := make(seed_value)
	sim.hero.teleport(Vector3(10, 0.8, -10))
	sim.combat_active = true
	for enemy in sim.enemies:
		enemy.position = Vector3(10, 0, -12.5) + Vector3(float(enemy.id) * 0.0, 0, 0)
		if not alive.has(enemy.id):
			enemy.damage(999)
		else:
			enemy.set_engaged(true)
	return sim

func event_types(sim: SimWorld, list: Array) -> Array:
	var kinds: Array = []
	for event in list:
		kinds.append(event["type"])
	return kinds

## Combat pipeline: timed wind-up -> impact -> recovery, hit decided at the impact tick.
func _combat_suite() -> void:
	# --- Enemy attack misses when the hero leaves reach during wind-up.
	var stay := arena_sim(71, [0])
	stay.enemies[0].position = Vector3(10, 0, -10.9)
	var start_hp: int = stay.hero.hp
	var winding := false
	for i in range(30):
		stay.step()
		winding = winding or stay.enemies[0].state == "windup"
	check(winding and stay.hero.hp < start_hp, "control: an enemy whose target stays in reach lands its hit (hp %d -> %d)" % [start_hp, stay.hero.hp])
	var dodge := arena_sim(72, [0])
	dodge.enemies[0].position = Vector3(10, 0, -10.9)
	for i in range(30):
		dodge.step()
		if dodge.enemies[0].state == "windup":
			dodge.hero.teleport(Vector3(10, 0.8, -7.0))
			break
	var hurt := false
	for i in range(30):
		dodge.step()
	for event in dodge.drain_events():
		hurt = hurt or event["type"] == "hero_hurt"
	check(dodge.enemies[0].state != "idle" and dodge.hero.hp == dodge.hero.max_hp and not hurt, "an enemy attack misses if the hero leaves its reach during the wind-up")
	# --- Hero hit lands only if the target is in reach at impact.
	var hit := arena_sim(73, [0])
	hit.enemies[0].position = Vector3(10, 0, -12.0)
	hit.enemies[0].set_engaged(false)
	hit.hero.attack_held = true
	hit.step()
	check(hit.hero.attack_phase == "windup" and hit.enemies[0].hp == 40, "hero attack starts as a wind-up; no damage before impact")
	var ticks := 1
	while hit.enemies[0].hp == 40 and ticks < 20:
		hit.step()
		ticks += 1
	check(hit.enemies[0].hp == 20 and ticks >= 2, "hero hit lands at the impact tick when the target is in reach (tick %d)" % ticks)
	var miss := arena_sim(74, [0])
	miss.enemies[0].position = Vector3(10, 0, -12.0)
	miss.enemies[0].set_engaged(false)
	miss.hero.attack_held = true
	miss.step()
	miss.enemies[0].position = Vector3(10, 0, -14.5)
	for i in range(4):
		miss.step()
	var impacts := miss.drain_events().filter(func(e): return e["type"] == "hero_impact")
	check(miss.enemies[0].hp == 40 and impacts.size() >= 1 and impacts[0]["hits"].is_empty(), "hero swing misses if the target left reach before impact")
	# --- Attacks slow walking to 70% instead of rooting the hero.
	var walk := arena_sim(75, [0])
	walk.enemies[0].position = Vector3(10, 0, -14.9)
	walk.enemies[0].set_engaged(false)
	walk.hero.direction = Vector3(1, 0, 0)
	var x0: float = walk.hero.position.x
	walk.step()
	var free_step: float = walk.hero.position.x - x0
	walk.hero.attack_phase = "windup"
	walk.hero.attack_timer = 5.0
	x0 = walk.hero.position.x
	walk.step()
	var attack_step: float = walk.hero.position.x - x0
	check(absf(free_step - 0.5) < 0.001 and absf(attack_step - 0.35) < 0.001, "hero keeps moving at 70%% speed while attacking (%.2f vs %.2f m per step)" % [attack_step, free_step])
	# --- Dash: distance, invulnerability, cooldown.
	var dash := arena_sim(76, [0])
	dash.enemies[0].position = Vector3(10, 0, -14.9)
	dash.enemies[0].set_engaged(false)
	var d0: Vector3 = dash.hero.position
	var first: Dictionary = dash.apply({"cmd": "hero", "action": "dash", "dir": Vector3(1, 0, 0)})
	check(first["ok"] and dash.hero.invulnerable(), "dash command starts an invulnerable dash")
	check(HeroCombat.take_damage(dash, 12) and dash.hero.hp == dash.hero.max_hp, "strikes during the dash deal no damage")
	dash.step()
	dash.step()
	check(absf((dash.hero.position - d0).length() - 3.0) < 0.01 and not dash.hero.invulnerable(), "dash covers 3 m in 0.2 s then invulnerability ends")
	check(not dash.apply({"cmd": "hero", "action": "dash", "dir": Vector3(1, 0, 0)})["ok"], "dash is refused while on cooldown")
	for i in range(17):
		dash.step()
	check(not dash.apply({"cmd": "hero", "action": "dash", "dir": Vector3(-1, 0, 0)})["ok"], "dash still recharging at 1.9 s")
	dash.step()
	check(dash.apply({"cmd": "hero", "action": "dash", "dir": Vector3(-1, 0, 0)})["ok"], "dash available again after the 2 s cooldown")
	check(HeroCombat.take_damage(dash, 12) and dash.hero.hp == dash.hero.max_hp, "second dash is invulnerable too")
	dash.step()
	dash.step()
	check(HeroCombat.take_damage(dash, 12) and dash.hero.hp < dash.hero.max_hp, "damage applies again once the dash ends")
	# --- Sticky target: lock persists while in range even if another enemy is nearer.
	var lock := arena_sim(77, [0, 1])
	lock.enemies[0].position = Vector3(10, 0, -11.0)
	lock.enemies[1].position = Vector3(10, 0, -11.6)
	lock.enemies[0].set_engaged(false)
	lock.enemies[1].set_engaged(false)
	check(HeroCombat.acquire_target(lock) == 0, "auto-targeting picks the nearest enemy in reach")
	lock.enemies[1].position = Vector3(10, 0, -10.3)
	check(HeroCombat.acquire_target(lock) == 0, "target lock is sticky while the locked enemy is in range")
	lock.enemies[0].position = Vector3(10, 0, -16.0)
	check(HeroCombat.acquire_target(lock) == 1, "lock is dropped when the target leaves range")
	# --- Whole fight is deterministic and identical at 1x and 16x.
	var slow := arena_sim(78, [0, 1, 2])
	var fast := arena_sim(78, [0, 1, 2])
	for sim_copy in [slow, fast]:
		sim_copy.hero.auto_attack = true
		sim_copy.hero.direction = Vector3(0, 0, -0.3)
	var total := 600
	for i in range(total):
		slow.step()
	while fast.steps_run < total:
		fast.advance(1.0 / 60.0, 16, total - fast.steps_run)
	check(slow.state_digest() == fast.state_digest() and slow.alive_enemies() < 3, "combat is deterministic and identical at 1x and 16x (%d enemies left)" % slow.alive_enemies())

## C0: physical per-holder storage. Totals are derived views; every invariant still holds.
func _storage_suite(cfg: Dictionary) -> void:
	var sim := make(81)
	var inv = sim.inventory
	check(inv.holder_ids() == ["hq"] and inv.holder_capacity("hq") == inv.storage_capacity and inv.holder_stock("hq") == inv.stock_snapshot(), "a fresh settlement has one holder, the HQ, and totals are derived from it")
	inv.receive_worker("wood", 20)
	inv.receive_worker("scrap", 20)
	check(sim.settlement.place("depot", Vector2i(8, 10), false, []) and inv.holder_ids().size() == 2 and inv.has_holder("depot_8_10"), "a depot adds its own storage holder")
	var base_cap: int = inv.holder_capacity("hq")
	check(inv.storage_capacity == base_cap + inv.holder_capacity("depot_8_10") and inv.free_storage() == inv.holder_free("hq") + inv.holder_free("depot_8_10"), "settlement capacity and free space are derived from holders")
	var sums := {}
	for kind in Inventory.KINDS:
		sums[kind] = 0
	for id in inv.holder_ids():
		for kind in sums:
			sums[kind] += int(inv.holder_stock(id)[kind])
	check(sums == inv.stock_snapshot(), "derived stock totals equal the sum of holder inventories")
	# Hero deposits are physical: the HQ pad only feeds the HQ.
	var fill: int = inv.holder_free("hq")
	inv.receive_worker("food", fill, "hq")
	check(inv.holder_free("hq") == 0 and inv.holder_total("depot_8_10") == 0, "worker drop-off with a holder id fills only that holder")
	inv.accept_cargo({"wood": 6})
	check(inv.deposit("hq") == 0 and inv.cargo_total() == 6, "a full HQ refuses a deposit and the backpack keeps the cargo (no silent deletion)")
	check(inv.deposit("depot_8_10") == 6 and inv.holder_stock("depot_8_10")["wood"] == 6 and inv.cargo_total() == 0, "walking to the depot deposits there (partial deposits are exact)")
	# Hero on the sim tick: pad -> HQ, depot entry -> depot.
	var tick := make(82)
	tick.inventory.receive_worker("wood", 20)
	tick.inventory.receive_worker("scrap", 20)
	tick.settlement.place("depot", Vector2i(8, 10), false, [])
	tick.inventory.accept_cargo({"scrap": 4})
	var access: Vector3 = tick.settlement.buildings[0]["access"]
	tick.hero.teleport(Vector3(access.x, 0.8, access.z))
	tick.step()
	check(tick.inventory.holder_stock("depot_8_10")["scrap"] == 0 and tick.inventory.cargo_total() == 4, "standing at a depot entry deposits nothing on its own (owner, 2026-12-17)")
	check(tick.apply({"cmd": "hero", "action": "deposit"})["ok"] and tick.inventory.holder_stock("depot_8_10")["scrap"] == 4 and tick.inventory.cargo_total() == 0, "the Deposit command at a depot entry stores into that depot")
	# Workers drop where they stand; a full holder sends them to one with room.
	var crew := make(83)
	crew.inventory.receive_worker("wood", 20)
	crew.inventory.receive_worker("scrap", 20)
	crew.settlement.place("depot", Vector2i(8, 10), false, [])
	crew.inventory.receive_worker("food", crew.inventory.holder_free("hq"), "hq")
	var worker = crew.workers[0]
	worker.cargo = 3
	worker.cargo_kind = "wood"
	worker.position = Vector3(0, 0, 4)
	worker.state = "blocked"
	worker.requested_role = "wood"
	worker.role = "wood"
	var wood_before: int = crew.inventory.stock_snapshot()["wood"]
	worker.step(0.1, crew.inventory)
	check(worker.cargo == 3 and worker.state == "returning" and not worker.route.is_empty(), "a worker at a full HQ keeps its cargo and walks to a holder with room")
	for i in range(400):
		worker.step(0.1, crew.inventory)
		if worker.cargo == 0:
			break
	check(worker.cargo == 0 and crew.inventory.holder_stock("depot_8_10")["wood"] == 3 and crew.inventory.stock_snapshot()["wood"] == wood_before + 3, "the worker delivered into the depot holder and the ledger conserved")
	# Spending and conservation across holders.
	var ledger := Inventory.new(20, 80, {"wood": 30, "scrap": 10, "food": 5})
	ledger.reserves = cfg["economy"]["reserve"].duplicate()
	ledger.add_holder("depot_a", 40)
	ledger.receive_worker("wood", 20, "depot_a")
	var before_total: int = ledger.stock_total()
	check(ledger.transact({"wood": 25}, {"scrap": 5}) and ledger.stock_total() == before_total - 20 and ledger.stock_snapshot()["wood"] == 25, "transactions debit and credit across holders atomically")
	check(not ledger.transact({"wood": 999}, {}) and ledger.stock_total() == before_total - 20, "an unaffordable spend changes nothing")
	var spent_free := ledger.free_storage()
	check(ledger.cache_stock("wood", 5) == 5 and ledger.recover_cache("wood", 5) == 5 and ledger.free_storage() == spent_free, "cache round trip conserves stock across holders")
	check(ledger.remove_holder("depot_a") and ledger.stock_total() <= ledger.storage_capacity and not ledger.has_holder("depot_a") and not ledger.remove_holder("hq"), "removing a depot relocates its stock; the HQ cannot be removed")
	var tight := Inventory.new(20, 10, {"wood": 10})
	tight.add_holder("depot_b", 10)
	tight.receive_worker("scrap", 10, "depot_b")
	check(not tight.remove_holder("depot_b") and tight.holder_total("depot_b") == 10, "removal that cannot relocate the stock is refused atomically")
	# Save schema 5 keeps holders exactly; v4 shared stock migrates into the HQ first.
	var owner := new_world()
	owner.inventory.receive_worker("wood", 20)
	owner.inventory.receive_worker("scrap", 20)
	owner.settlement.place("depot", Vector2i(8, 10), false, [])
	owner.inventory.receive_worker("food", owner.inventory.holder_free("hq"), "hq")
	owner.inventory.receive_worker("wood", 7, "depot_8_10")
	var data := Save.capture(owner)
	var round := Save.decode(data, cfg)
	check(not round.is_empty() and round["inventory"].holders_snapshot() == owner.inventory.holders_snapshot(), "schema 6 round trip preserves every holder inventory")
	var v4 := data.duplicate(true)
	v4["schema"] = 4
	v4["ledger"].erase("holders")
	var migrated_v4 := Save.decode(v4, cfg)
	var hq_cap: int = owner.inventory.holder_capacity("hq")
	check(not migrated_v4.is_empty() and migrated_v4["inventory"].stock_snapshot() == owner.inventory.stock_snapshot() and migrated_v4["inventory"].holder_total("hq") == mini(hq_cap, owner.inventory.stock_total()), "v4 shared stock migrates into the HQ and overflows into depots")
	var corrupt := data.duplicate(true)
	corrupt["ledger"]["holders"]["hq"]["stock"]["wood"] = 99999
	check(Save.decode(corrupt, cfg).is_empty(), "a holder holding more than its capacity is rejected")
	corrupt = data.duplicate(true)
	corrupt["ledger"]["holders"].erase("depot_8_10")
	check(Save.decode(corrupt, cfg).is_empty(), "holders that do not match the built depots are rejected")
	owner.queue_free()

func bench_sim(seed_value: int, anchor: Vector2i = Vector2i(8, 14)) -> SimWorld:
	var sim := make(seed_value)
	sim.inventory.receive_worker("wood", 30)
	sim.inventory.receive_worker("scrap", 30)
	var placed: bool = sim.settlement.place("ammo_bench", anchor, false, [])
	sim.sync_stations()
	if not placed:
		printerr("bench fixture: ammo bench placement failed: ", sim.settlement.last_result)
	return sim

## C: stations produce only while operated; facts are tracked; the hero is a full operator.
func _station_suite(cfg: Dictionary) -> void:
	var sim := bench_sim(91)
	var id: String = sim.station_ids()[0] if not sim.station_ids().is_empty() else ""
	check(not id.is_empty() and sim.stations[id].spots == 1, "an ammo bench building creates its station")
	var bench = sim.stations[id]
	bench.accept_input("scrap", 10)
	sim.hero.teleport(Vector3(-15, 0.8, -15))
	for i in range(100):
		sim.step()
	check(bench.cycles == 0 and bench.output_total() == 0 and bench.state == "no_operator" and bench.input_total() == 10, "a station produces nothing without an operator")
	check(bench.fact_shares()["no_operator"] > 0.99, "facts record the time spent with no operator")
	sim.hero.teleport(bench.point)
	for i in range(100):
		sim.step()
	check(bench.cycles >= 1, "the hero standing at the station operates it")
	check(bench.consumed["scrap"] == bench.cycles * int(cfg["combat"]["ammo_recipe"]["scrap"]), "recipe consumption matches completed cycles exactly")
	var ammo_loaded: int = sim.strategy.magazine + sim.strategy.reserve
	var cap: int = int(cfg["combat"]["magazine"]) + sim.strategy.reserve_cap()
	check(ammo_loaded > 0 and ammo_loaded <= cap, "the hero collects finished rounds into the finite magazine and reserve")
	# Waiting for input / output full are distinct facts.
	var dry := bench_sim(92)
	var dry_bench = dry.stations[dry.station_ids()[0]]
	dry.hero.teleport(dry_bench.point)
	for i in range(30):
		dry.step()
	check(dry_bench.state == "waiting_input" and dry_bench.cycles == 0, "an operated station without inputs reports waiting for input")
	var full := bench_sim(93)
	var full_bench = full.stations[full.station_ids()[0]]
	full.strategy.magazine = int(cfg["combat"]["magazine"])
	full.strategy.reserve = full.strategy.reserve_cap()
	full.hero.teleport(full_bench.point)
	for i in range(400):
		if full_bench.input_total() < 4:
			full_bench.accept_input("scrap", 10)
		full.step()
	check(full_bench.state == "output_full" and full_bench.output_total() <= full_bench.output_capacity, "a full output buffer stops the station and says so (carried ammo is full, nothing deleted)")
	# Hero feeds the bench from the backpack: units conserved.
	var feed := bench_sim(94)
	var feed_bench = feed.stations[feed.station_ids()[0]]
	feed.inventory.accept_cargo({"scrap": 6})
	feed.hero.teleport(feed_bench.point)
	feed.step()
	check(feed.inventory.cargo_total() == 0 and feed_bench.input_total() + feed_bench.consumed["scrap"] == 6, "hero delivers scrap from the backpack into the station input (conserved)")
	# Determinism and persistence.
	var a := bench_sim(95)
	var b := bench_sim(95)
	for copy in [a, b]:
		copy.stations[copy.station_ids()[0]].accept_input("scrap", 10)
		copy.hero.teleport(copy.stations[copy.station_ids()[0]].point)
		for i in range(300):
			copy.step()
	check(a.state_digest() == b.state_digest(), "station production is deterministic and part of the state digest")
	var snap: Dictionary = a.stations[a.station_ids()[0]].snapshot()
	var twin = load("res://scripts/sim/sim_station.gd").new()
	twin.configure("x", "ammo_bench", Vector2i.ZERO, Vector3.ZERO, load("res://scripts/core/content.gd").building(cfg["content"], "ammo_bench")["levels"][0], load("res://scripts/core/content.gd").recipe(cfg["content"], "ammo"), cfg["stations"]["reach"])
	check(twin.restore(snap) and twin.snapshot() == snap, "station state round-trips through save data")
	snap["input"]["scrap"] = 999
	check(not twin.restore(snap), "a station holding more than its buffer is rejected")
	# The old instant craft command now points at the bench.
	var cmd := bench_sim(96)
	cmd.strategy.unlocked["ranged"] = true
	var crafted: Dictionary = cmd.apply({"cmd": "strategy", "action": "craft", "id": "ammo"})
	check(not crafted["ok"] and crafted["reason"].contains("ammo bench"), "HQ instant crafting is replaced by operating the bench")
