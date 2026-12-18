extends SceneTree
## Milestone D: construction is work. Sites reserve materials, people deliver them, builders
## (or the hero) perform work units; cancel is lossless; nothing is ever time-gated.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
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
func make(seed_value: int, wood: int = 40, scrap: int = 40) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.receive_worker("wood", wood)
	sim.inventory.receive_worker("scrap", scrap)
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	return sim
func assign(sim: SimWorld, id: int, role: String) -> void:
	var result: Dictionary = sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": role, "quantity": 1})
	if not result["ok"]:
		printerr("assign failed: ", result["reason"])
func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
## Every unit of wood/scrap anywhere: holders, backpacks, site buffers, bench input, consumed.
func everywhere(sim: SimWorld, kind: String) -> int:
	var total: int = sim.inventory.stock_snapshot()[kind] + sim.inventory.cargo_snapshot()[kind]
	for w in sim.workers:
		total += w.cargo if w.cargo_kind == kind else 0
	for id in sim.site_ids():
		total += int(sim.sites[id].delivered.get(kind, 0))
	for id in sim.station_ids():
		total += int(sim.stations[id].input.get(kind, 0)) + int(sim.stations[id].consumed.get(kind, 0))
	return total + int(sim.construction_consumed.get(kind, 0))
func _run() -> void:
	var cfg := Config.load_data()
	check(Config.validate_construction(cfg).is_empty(), "construction balance validates")
	var bad: Dictionary = cfg.duplicate(true)
	bad["construction"]["work_unit_seconds"] = 30.0
	check(not Config.validate_construction(bad).is_empty(), "long work units (a timer in disguise) are rejected")
	bad = cfg.duplicate(true)
	bad["buildings"]["depot"].erase("build_work")
	check(not Config.validate_construction(bad).is_empty(), "every building needs build_work")

	# --- Placing a site reserves materials and consumes nothing.
	var sim := make(201)
	var wood_before: int = sim.inventory.stock_snapshot()["wood"]
	var scrap_before: int = sim.inventory.stock_snapshot()["scrap"]
	var avail_before: int = sim.inventory.available("wood")
	var cost: Dictionary = sim.settlement.cost("depot")
	check(sim.place_site("depot", Vector2i(8, 10), false) and sim.settlement.sites.size() == 1 and sim.settlement.buildings.is_empty(), "placing creates a construction site, not a building")
	check(sim.inventory.stock_snapshot()["wood"] == wood_before and sim.inventory.stock_snapshot()["scrap"] == scrap_before, "no materials are consumed when the site is placed")
	check(sim.inventory.available("wood") == avail_before - int(cost["wood"]) and sim.inventory.site_reserved_total("scrap") == int(cost["scrap"]), "the cost is reserved: nobody else can spend it")
	check(not sim.place_site("depot", Vector2i(8, 10), false) and not sim.settlement.preview("depot", Vector2i(8, 10), false)["ok"], "a site occupies its cells")
	var poor := make(202, 0, 0)
	check(not poor.place_site("depot", Vector2i(8, 10), false) and poor.settlement.sites.is_empty(), "a site cannot be placed without surplus materials (atomic)")
	var inv_hold := sim.inventory
	check(not inv_hold.transact({"wood": inv_hold.available("wood") + 1}, {}), "reserved goods cannot be spent by anything else")

	# --- A site never completes without delivered materials.
	run(sim, 60 * 10)
	# M1-01: Makers and Unassigned people also carry, so "nobody carries" means everyone gathers.
	assign(sim, 0, "wood")
	assign(sim, 1, "scrap")
	assign(sim, 2, "food")
	run(sim, 6000)
	var site = sim.sites[sim.site_ids()[0]]
	check(site.work_done == 0 and site.delivered_total() == 0 and not sim.settlement.sites.is_empty(), "nobody carrying (everyone gathers): no materials, no progress")
	sim.hero.teleport(site.point)
	run(sim, 3000)
	check(site.work_done == 0 and site.state == "waiting_materials", "the hero standing at a site without materials builds nothing (waiting for materials)")
	check(float(site.facts["waiting_materials"]) >= 299.0 and float(site.facts["no_builder"]) > 0.0, "the site reports waiting for materials and no builder as facts")

	# --- Crew completes it: reservation, delivery, work; costs consumed exactly.
	var crew := make(203)
	var stock_wood: int = crew.inventory.stock_snapshot()["wood"]
	var stock_scrap: int = crew.inventory.stock_snapshot()["scrap"]
	crew.place_site("depot", Vector2i(8, 10), false)
	assign(crew, 0, "transporter")
	assign(crew, 1, "builder")
	var ticks := 0
	while not crew.settlement.sites.is_empty() and ticks < 8000:
		crew.step()
		ticks += 1
	check(crew.settlement.sites.is_empty() and crew.settlement.buildings.size() == 1 and crew.settlement.buildings[0]["kind"] == "depot", "a transporter and a builder finish the depot (%.0f sim-s)" % (float(ticks) / 10.0))
	check(crew.inventory.has_holder("depot_8_10") and crew.inventory.site_reserved_total("wood") == 0 and crew.inventory.site_reserved_total("scrap") == 0, "the finished depot becomes a storage holder and the reservation is gone")
	check(crew.inventory.stock_snapshot()["wood"] == stock_wood - int(cost["wood"]) and crew.inventory.stock_snapshot()["scrap"] == stock_scrap - int(cost["scrap"]), "materials were consumed exactly once, by delivery")
	check(everywhere(crew, "wood") == stock_wood and everywhere(crew, "scrap") == stock_scrap, "goods are conserved through construction (stock + backpacks + sites + consumed)")
	var shares: Dictionary = crew.role_facts()
	check(shares.has("maker") and float(shares["maker"]["working"]) > 0.0, "Makers (the old builders) report time working as a fact")

	# --- Hero builds, and faster than one worker (hero.site_work_factor).
	var hero_sim := make(204)
	hero_sim.place_site("depot", Vector2i(8, 10), false)
	assign(hero_sim, 0, "transporter")
	var worker_sim := make(204)
	worker_sim.place_site("depot", Vector2i(8, 10), false)
	assign(worker_sim, 0, "transporter")
	assign(worker_sim, 1, "builder")
	var hero_ticks := 0
	var worker_ticks := 0
	var hs = hero_sim.sites[hero_sim.site_ids()[0]]
	hero_sim.hero.teleport(hs.point)
	while not hero_sim.settlement.sites.is_empty() and hero_ticks < 8000:
		hero_sim.step()
		hero_ticks += 1
	while not worker_sim.settlement.sites.is_empty() and worker_ticks < 8000:
		worker_sim.step()
		worker_ticks += 1
	check(hero_sim.settlement.buildings.size() == 1, "the hero standing at a site builds it with delivered materials")
	check(hero_ticks <= worker_ticks, "hero construction help is at least as fast as one worker (%.1f s vs %.1f s)" % [float(hero_ticks) / 10.0, float(worker_ticks) / 10.0])
	# Hero delivers from the backpack.
	var carry := make(205, 0, 0)
	carry.inventory.reserves = {"wood": 0, "scrap": 0, "food": 0}
	carry.inventory.receive_worker("wood", 12)
	carry.inventory.receive_worker("scrap", 6)
	carry.place_site("depot", Vector2i(8, 10), false)
	var csite = carry.sites[carry.site_ids()[0]]
	carry.inventory.accept_cargo({"wood": 4})
	carry.hero.teleport(csite.point)
	carry.step()
	check(csite.delivered["wood"] == 4 and carry.inventory.cargo_total() == 0 and carry.inventory.site_reservation(csite.id)["wood"] == int(cost["wood"]) - 4, "the hero delivers carried goods into the site and its reservation shrinks by that amount")

	# --- Max three builders per site.
	var many := make(206)
	many.place_site("depot", Vector2i(8, 10), false)
	assign(many, 0, "transporter")
	for id in [1, 2]:
		assign(many, id, "builder")
	var extra_builder: int = many.debug_admit_survivor()
	assign(many, extra_builder, "builder")
	var most := 0
	for i in range(3000):
		many.step()
		for sid in many.site_ids():
			most = maxi(most, many.job_board.builders_taken(sid))
	check(most <= int(cfg["construction"]["max_builders"]), "never more than max_builders reserved on one site (saw %d)" % most)

	# --- A started site is demolished at the normal cost (M3-04); materials are still accounted for.
	var cancel := make(207)
	# Count only the building materials: the storage freed by the demolition cost is
	# legitimately filled by food that unassigned foragers gather in the world.
	var c_wood: int = cancel.inventory.stock_snapshot()["wood"] + cancel.inventory.stock_snapshot()["scrap"]
	cancel.place_site("depot", Vector2i(8, 10), false)
	assign(cancel, 0, "transporter")
	var cs = cancel.sites[cancel.site_ids()[0]]
	var guard := 0
	while cs.delivered_total() == 0 and guard < 4000:
		cancel.step()
		guard += 1
	check(cs.delivered_total() > 0, "fixture: part of the materials was delivered")
	var all_before := everywhere(cancel, "wood") + everywhere(cancel, "scrap")
	var spent := 0
	for good in cs.delivered:
		spent += int(cs.delivered[good]) - floori(float(cs.delivered[good]) * float(cfg["strategy"]["demolition_refund"]))
	check(not cancel.cancel_site(cs.id) and cancel.sites.has(cs.id), "the first delivery ends free Undo")
	check(cancel.demolish_site(cs.id) and cancel.settlement.sites.is_empty() and cancel.sites.is_empty(), "demolition removes the started site")
	check(cancel.inventory.site_reserved_total("wood") == 0 and cancel.inventory.site_reserved_total("scrap") == 0, "demolition releases unused reservations")
	check(everywhere(cancel, "wood") + everywhere(cancel, "scrap") == all_before, "salvage, consumed materials and cargo account for every delivered unit")
	run(cancel, 2000)
	var c_stock: Dictionary = cancel.inventory.stock_snapshot()
	var c_cargo: Dictionary = cancel.inventory.cargo_snapshot()
	check(c_stock["wood"] + c_stock["scrap"] + c_cargo["wood"] + c_cargo["scrap"] == c_wood - spent and cancel.settlement.preview("depot", Vector2i(8, 10), false)["ok"], "the carrier returns its cargo, the normal demolition cost is charged and the cells are free")
	# Demolition is refused atomically when the refund cannot fit.
	var tight := make(208, 0, 0)
	tight.inventory.reserves = {"wood": 0, "scrap": 0, "food": 0}
	tight.inventory.receive_worker("wood", 12)
	tight.inventory.receive_worker("scrap", 6)
	tight.place_site("depot", Vector2i(8, 10), false)
	var ts = tight.sites[tight.site_ids()[0]]
	tight.inventory.accept_cargo({"wood": 6})
	tight.hero.teleport(ts.point)
	tight.step()
	tight.inventory.receive_worker("food", tight.inventory.free_storage())
	var before_refuse := everywhere(tight, "wood")
	check(not tight.demolish_site(ts.id) and tight.sites.has(ts.id) and everywhere(tight, "wood") == before_refuse, "a demolition that cannot fit the refund is refused and changes nothing")

	# --- Fast-forward: 16x equals 1x step for step.
	var slow := make(209)
	var fast := make(209)
	for copy in [slow, fast]:
		copy.place_site("depot", Vector2i(8, 10), false)
		assign(copy, 0, "transporter")
		assign(copy, 1, "builder")
	run(slow, 2400)
	while fast.steps_run < 2400:
		fast.advance(1.0 / 60.0, 16, 2400 - fast.steps_run)
	check(slow.state_digest() == fast.state_digest() and slow.settlement.buildings.size() == 1 and fast.settlement.buildings.size() == 1, "construction completes identically under 16x fast-forward")

	# --- Long soak with several sites worth of work: conservation holds.
	var soak := make(210, 30, 30)
	soak.place_site("depot", Vector2i(8, 10), false)
	soak.place_site("ammo_bench", Vector2i(8, 14), false)
	assign(soak, 0, "transporter")
	assign(soak, 1, "builder")
	assign(soak, 2, "generalist")
	var all_total := everywhere(soak, "wood") + everywhere(soak, "scrap") + everywhere(soak, "food")
	var ok := true
	for round in range(10):
		run(soak, 1000)
		var produced := 0
		for w in soak.workers:
			produced += w.produced
		ok = ok and everywhere(soak, "wood") + everywhere(soak, "scrap") + everywhere(soak, "food") == all_total + produced
	check(ok, "conservation holds every 1,000 steps while two sites are built")
	check(soak.settlement.buildings.size() == 2, "both sites finished (buildings %d, sites %d, t=%.0fs)" % [soak.settlement.buildings.size(), soak.settlement.sites.size(), soak.clock.seconds()])
	check(soak.stations.size() == 1, "a finished ammo bench immediately gets its station")

	await _world_suite(cfg)
	print("Construction: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

func new_world() -> World:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	return world

func _world_suite(cfg: Dictionary) -> void:
	var path := "user://construction-test.dat"
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	var world := new_world()
	world.inventory.receive_worker("wood", 30)
	world.inventory.receive_worker("scrap", 30)
	world.inventory.reserves = {"wood": 0, "scrap": 0, "food": 0}
	# The player command path still enforces the opening, then places a site and shows a ghost.
	var blocked: bool = world.strategy_command("place", "depot", Vector2i(8, 10), false)
	check(not blocked, "the opening gate still applies to placing a site")
	world.sim.inventory._deposited["wood"] = 12
	world.sim.inventory._deposited["scrap"] = 8
	world.sim.faction.first_assigned = true
	check(world.strategy_command("place", "depot", Vector2i(8, 10), false) and world.site_root.get_child_count() == 1 and world.building_root.get_child_count() == 0, "a placed site shows as a ghost, not a building")
	world.selection = {"type": "site", "id": world.settlement.sites[0]["id"]}
	check(world._selection_text().contains("construction") and world._selection_text().contains("wood 0/"), "the site card shows progress and delivered materials")
	world.faction_command("assign", 0, "transporter", 1)
	world.faction_command("assign", 1, "builder", 1)
	var guard := 0
	var site_id: String = world.settlement.sites[0]["id"]
	while world.sim.sites[site_id].work_done < 2 and guard < 4000:
		world._tick_workers(0.1)
		guard += 1
	check(world.sim.sites[site_id].work_done >= 2 and world.sim.sites[site_id].delivered_total() > 0, "fixture: construction is under way")
	check(world.save_checkpoint(path), "checkpoint written mid-construction")
	var restored := new_world()
	check(restored.load_checkpoint(path), "checkpoint restores mid-construction")
	# The protected reserve is balance data, not saved state: give the restored world the fixture's reserve too.
	restored.inventory.reserves = world.inventory.reserves.duplicate()
	check(restored.settlement.sites.size() == 1 and restored.sim.sites[site_id].work_done == world.sim.sites[site_id].work_done and restored.site_root.get_child_count() == 1, "the site, its progress and its ghost survive the save")
	check(restored.inventory.site_reservation(site_id) == world.inventory.site_reservation(site_id), "the material reservation survives the save")
	check(restored.sim.state_digest() == world.sim.state_digest(), "restored construction state digest equals the saved state")
	for i in range(1500):
		world._tick_workers(0.1)
		restored._tick_workers(0.1)
	check(world.sim.state_digest() == restored.sim.state_digest() and world.settlement.buildings.size() == 1 and restored.settlement.buildings.size() == 1, "save -> load -> continue builds the same depot as the uninterrupted run")
	check(restored.building_root.get_child_count() == 1 and restored.site_root.get_child_count() == 0, "the finished depot replaces its ghost after loading")
	# Corrupt saves are rejected.
	var mid := new_world()
	mid.sim.inventory._deposited["wood"] = 12
	mid.sim.inventory._deposited["scrap"] = 8
	mid.sim.faction.first_assigned = true
	mid.inventory.receive_worker("wood", 30)
	mid.inventory.receive_worker("scrap", 30)
	mid.strategy_command("place", "depot", Vector2i(8, 10), false)
	var data := Save.capture(mid)
	var corrupt := data.duplicate(true)
	corrupt["ledger"]["site_reserved"][mid.settlement.sites[0]["id"]]["wood"] = 999
	check(Save.decode(corrupt, cfg).is_empty(), "a reservation larger than the site's need is rejected")
	corrupt = data.duplicate(true)
	corrupt["sites"][0]["state"]["work_done"] = 99
	check(Save.decode(corrupt, cfg).is_empty(), "a site with more work done than needed is rejected")
	corrupt = data.duplicate(true)
	corrupt["ledger"]["site_reserved"] = {}
	check(Save.decode(corrupt, cfg).is_empty(), "reservations must match the saved sites")
	var v6 := data.duplicate(true)
	v6["schema"] = 6
	v6.erase("sites")
	v6["ledger"].erase("site_reserved")
	var migrated := Save.decode(v6, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION and migrated["sites"].is_empty(), "a v6 save migrates: no sites, no reservations")
	# Cancel from the card.
	mid.selection = {"type": "site", "id": mid.settlement.sites[0]["id"]}
	var stock_total: int = mid.inventory.stock_total()
	mid._cancel_selected_site()
	check(mid.settlement.sites.is_empty() and mid.inventory.stock_total() == stock_total and mid.site_root.get_child_count() == 0 and mid.inventory.site_reserved_total("wood") == 0, "cancelling from the card removes the ghost and frees the reservation")
	for item in [world, restored, mid]:
		item.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
