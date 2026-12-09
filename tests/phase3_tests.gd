extends SceneTree
## Phase 3 (owner request 2026-12-08): scattered resource nodes, four jobs instead of eight
## roles, economy fixes (Settlers make metal/tools, idle people take waiting work, the hero
## takes station inputs from storage, more HQ storage per tier) and the build mode.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Content = preload("res://scripts/core/content.gd")
const Housing = preload("res://scripts/sim/sim_housing.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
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

func make(seed_value: int = 41) -> SimWorld:
	# M0-05: fixture keeps the old 1 s gather time; this suite checks mechanics, not pace.
	var fixture_cfg := Config.load_data()
	fixture_cfg["workers"]["work_seconds"] = 1
	var sim := SimWorld.new()
	sim.setup(fixture_cfg, seed_value)
	sim.daynight.enabled = false
	return sim

func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
		sim.drain_events()

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func assign(sim: SimWorld, id: int, role: String) -> void:
	sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": role})

func _run() -> void:
	_nodes()
	_roaming()
	_roles()
	_economy()
	_ui()
	_build_mode()
	_regressions()
	print("Phase 3: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

# --- scattered resource nodes ---------------------------------------------------------------
func _nodes() -> void:
	var a := make(5)
	var b := make(5)
	var c := make(6)
	var f = a.fields
	check(f.snapshot() == b.fields.snapshot() and f.snapshot() != c.fields.snapshot(), "the map's nodes come from the seed: same seed, same map; another seed, another map")
	var start_ids := ["wood_0", "wood_1", "wood_2", "scrap_0", "scrap_1", "scrap_2", "food_0", "food_1", "food_2"]
	var per_kind := {"wood": 0, "scrap": 0, "food": 0}
	var cells := {}
	var clash := false
	var bad_place := false
	var in_hq_section := 0
	var off_region := 0
	for id in f.order:
		var node: Dictionary = f.nodes[id]
		per_kind[node["kind"]] += 1
		if id in start_ids:
			continue
		var cell: Vector2i = a.settlement.cell_at(node["point"])
		if cells.has(cell):
			clash = true
		cells[cell] = true
		if Layout.inside_arena(node["point"]) or a.settlement.occupied.has(cell) or a.settlement.reserved.has(cell):
			bad_place = true
		if a.settlement.section_of(cell) == Vector2i(1, 1):
			in_hq_section += 1
		var home: Array = f.REGIONS_OF[node["kind"]] + ([Vector2i(0, 1)] if node["kind"] == "food" else [])
		# Phase A: the valley's own nodes live outside the town (phase_a_tests checks them).
		if not f.is_valley_node(str(id)) and not a.settlement.section_of(cell) in home:
			off_region += 1
	check(f.order.size() >= 60 and per_kind["wood"] >= 30 and per_kind["scrap"] >= 18 and per_kind["food"] >= 15, "the map holds many trees, scrap piles and bushes (%s)" % str(per_kind))
	var farm_side := 0
	for id in f.order:
		var fc: Vector2i = a.settlement.cell_at(f.nodes[id]["point"])
		if a.settlement.section_of(fc) == Vector2i(0, 2) and fc.x % 8 >= 4:
			farm_side += 1
	check(farm_side == 0, "the town-side half of the Farmland stays free for farms and herb gardens (%d nodes there)" % farm_side)
	check(off_region == 0, "each resource lives in its own region: trees in the Timber reserve and Woodland, scrap in the Scrapyard and Salvage yard, berries on Farmland (%d elsewhere)" % off_region)
	check(not clash and not bad_place, "no two scattered nodes share a cell; none in the nest, on a building or on a protected cell")
	check(in_hq_section == 0, "no scattered node lands in the HQ section (your first building land stays clear)")
	check(a.resource_nodes.size() == f.order.size(), "every node is a gather target for the hero (sim.resource_nodes)")
	# Live nodes block building on their cell until gathered.
	a.inventory.storage_capacity = 400
	a.inventory.receive_worker("wood", 40)
	a.inventory.receive_worker("scrap", 40)
	var free := spot(a, "well")
	f.register("wood_test", "wood", a.settlement.cell_center(free))
	var blocked: Dictionary = a.settlement.preview("well", free, false, [])
	check(not blocked["ok"] and str(blocked["reason"]).contains("tree is in the way"), "a tree blocks building on its cell: " + str(blocked["reason"]))
	f.take_node("wood_test", 999)
	check(not f.nodes.has("wood_test") and not a.resource_nodes.any(func(r): return r["id"] == "wood_test"), "a cut tree is gone (no stump left behind)")
	check(f.replant.size() == 1, "and a new tree is waiting to sprout somewhere in the forest")
	check(a.settlement.preview("well", free, false, [])["ok"], "once cut the cell can be built on")
	check(a.settlement.place("well", free, false, []), "a well is built where the tree stood")
	var regrow_days := int(f.cfg["wood"]["regrow_days"])
	var wood_before: Array = f.order.filter(func(id): return f.nodes[id]["kind"] == "wood")
	for d in range(regrow_days):
		a.clock.ticks = (d + 1) * 1200 - 1
		a.step()
	var sprouted: Array = f.order.filter(func(id): return f.nodes[id]["kind"] == "wood" and not id in wood_before)
	check(sprouted.size() == 1 and f.replant.is_empty(), "after %d days a new tree sprouts (%s)" % [regrow_days, str(sprouted)])
	check(not sprouted.is_empty() and a.settlement.section_of(a.settlement.cell_at(f.nodes[sprouted[0]]["point"])) in f.REGIONS_OF["wood"] and a.settlement.cell_at(f.nodes[sprouted[0]]["point"]) != free, "it sprouts at another spot inside the forest regions, not where the old tree stood")
	var twin1 := make(5)
	var twin2 := make(5)
	for twin in [twin1, twin2]:
		twin.fields.take_node("wood_n0", 999)
		for d in range(regrow_days):
			twin.clock.ticks = (d + 1) * 1200 - 1
			twin.step()
	check(twin1.fields.snapshot() == twin2.fields.snapshot() and twin1.fields.nodes.has("wood_r0"), "new trees sprout at the same spots for the same seed and day")
	# New scrap piles turn up each day at random free spots, capped, deterministic by seed and day.
	var before: int = f.live_count("scrap")
	a.clock.ticks = (regrow_days + 1) * 1200 - 1
	a.step()
	var c1 := make(77)
	var c2 := make(77)
	for twin in [c1, c2]:
		twin.clock.ticks = 1200 - 1
		twin.step()
	check(f.live_count("scrap") > before or f.live_count("scrap", true) >= int(f.cfg["scrap"]["max_live"]), "new scrap piles turn up on the day tick (%d -> %d)" % [before, f.live_count("scrap")])
	var spawned_a: Array = c1.fields.order.filter(func(id): return str(id).begins_with("scrap_s")).map(func(id): return c1.fields.nodes[id]["point"])
	var spawned_b: Array = c2.fields.order.filter(func(id): return str(id).begins_with("scrap_s")).map(func(id): return c2.fields.nodes[id]["point"])
	check(spawned_a == spawned_b and not spawned_a.is_empty(), "new piles land in the same places for the same seed and day")
	for d in range(40):
		a.clock.ticks = (regrow_days + 2 + d) * 1200 - 1
		a.step()
	check(f.live_count("scrap", true) <= int(f.cfg["scrap"]["max_live"]), "live scrap piles in the town never exceed the cap (%d)" % f.live_count("scrap"))
	# Hero: gathers only from live nodes and each unit comes out of a node.
	var h := make(9)
	# M1-01: Unassigned people gather, so keep them off every good: only the hero takes from nodes here.
	for kind in ["wood", "scrap", "food"]:
		h.faction.set_target(kind, 0)
	var node_id := "wood_n0"
	var at: Vector3 = h.fields.nodes[node_id]["point"]
	h.hero.teleport(Vector3(at.x + 0.6, 0.8, at.z))
	var units_before := 0
	for id in h.fields.order:
		units_before += h.fields.units_of(id)
	run(h, 200)
	var units_after := 0
	for id in h.fields.order:
		units_after += h.fields.units_of(id)
	var carried: int = h.inventory.cargo_total()
	check(carried > 0 and units_before - units_after == carried, "every unit the hero picks up comes out of a node (%d carried, %d taken)" % [carried, units_before - units_after])

func _roaming() -> void:
	var sim := make(12)
	var f = sim.fields
	sim.inventory.storage_capacity = 400
	# Use up the starting trees: a wood gatherer must walk out to the scattered ones.
	for id in ["wood_0", "wood_1", "wood_2"]:
		f.take_node(id, 999)
	var units_before := 0
	for id in f.order:
		if f.nodes[id]["kind"] == "wood":
			units_before += f.units_of(id)
	sim.faction.set_target("wood", 200)
	assign(sim, 0, "wood")
	assign(sim, 1, "wood")
	# M1-01: the third person is Unassigned and gathers too; keep them off wood so only 0 and 1 count.
	assign(sim, 2, "food")
	sim.faction.set_target("food", 0)
	run(sim, 30)
	var n0: String = f.claimed_by(0)
	var n1: String = f.claimed_by(1)
	check(n0 != "" and n1 != "" and n0 != n1 and not n0 in ["wood_0", "wood_1", "wood_2"], "two wood gatherers head for two different scattered trees (%s, %s)" % [n0, n1])
	run(sim, 3000)
	var units_after := 0
	for id in f.order:
		if f.nodes[id]["kind"] == "wood":
			units_after += f.units_of(id)
	var produced: int = sim.workers[0].produced + sim.workers[1].produced
	check(produced > 0 and units_before - units_after == produced, "wood is conserved: units out of trees = units gathered (%d)" % produced)
	check(f.replant.size() >= 3, "gatherers cut tree after tree; each cut tree is gone and waits to sprout again (%d)" % f.replant.size())
	check(int(sim.inventory.stock_snapshot()["wood"]) > 12, "the wood reached storage (%d)" % int(sim.inventory.stock_snapshot()["wood"]))

# --- four jobs ---------------------------------------------------------------------------------
func _roles() -> void:
	var sim := make(21)
	sim.inventory.storage_capacity = 400
	sim.inventory.receive_worker("food", 40)
	assign(sim, 0, "gatherer")
	run(sim, 2)
	check(sim.workers[0].role == "gatherer" and sim.workers[0].task in ["wood", "scrap"], "a Gatherer goes for the good that is lowest compared with its need, not food (%s)" % sim.workers[0].task)
	check(sim.faction.first_assigned, "assigning a Gatherer counts for the opening objective")
	# With every target met, a Gatherer carries a waiting delivery instead of standing idle.
	var idle := make(22)
	idle.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks"]:
		idle.inventory.receive_worker(good, 40)
	var cell := spot(idle, "sawmill")
	idle.settlement.place("sawmill", cell, false, [])
	idle.sync_stations()
	for kind in ["wood", "scrap", "food"]:
		idle.faction.set_target(kind, 0)
	assign(idle, 0, "gatherer")
	run(idle, 5)
	check(idle.workers[0].task == "transporter", "with nothing to gather a Gatherer hauls the sawmill's wood (%s)" % idle.workers[0].task)
	# Maker: builds a site first, then runs a station.
	var mk := make(23)
	mk.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks"]:
		mk.inventory.receive_worker(good, 60)
	var saw := spot(mk, "sawmill")
	mk.settlement.place("sawmill", saw, false, [])
	mk.sync_stations()
	var well := spot(mk, "well")
	check(mk.place_site("well", well, false), "fixture: a well site")
	assign(mk, 0, "maker")
	run(mk, 3)
	check(mk.workers[0].task in ["builder", "transporter"], "a Maker works: builds the open site or carries what it waits for (%s)" % mk.workers[0].task)
	run(mk, 9000)
	check(mk.site_ids().is_empty(), "the site was finished")
	var sid: String = mk.station_id("sawmill", saw)
	assign(mk, 1, "transporter")
	# M1-03: the fixture holds 60 planks, above the default limit of 30; raise the limit so the sawmill is wanted.
	mk.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 200})
	run(mk, 600)
	check(mk.workers[0].task in ["operator", "transporter"] and int(mk.stations[sid].cycles) > 0, "with no site left the Maker runs the sawmill (or feeds it): %s, %d cycles" % [mk.workers[0].task, int(mk.stations[sid].cycles)])
	var pinned: Dictionary = mk.apply({"cmd": "jobs", "action": "workplace", "id": 0, "target": sid})
	check(pinned["ok"], "a Maker can be pinned to a station: " + str(pinned["reason"]))
	check(mk.job_board.maker_choice(mk.workers[0]) == "operator", "a pinned Maker always runs its station")

# --- economy fixes ------------------------------------------------------------------------------
func _economy() -> void:
	var cfg := Config.load_data()
	check(Content.recipe(cfg["content"], "metal")["min_tier"] == "settlers" and Content.recipe(cfg["content"], "tools")["min_tier"] == "settlers" and Content.recipe(cfg["content"], "components")["min_tier"] == "engineers", "E1: Settlers make metal and tools (components stay Engineers work)")
	check(Housing.hq_capacity(cfg, "survivors") == 80 and Housing.hq_capacity(cfg, "settlers") == 120 and Housing.hq_capacity(cfg, "engineers") == 160, "E6: HQ storage 80 -> 120 at Settlers -> 160 at Engineers")
	var sim := make(31)
	var before: int = sim.inventory.storage_capacity
	sim.housing.settlement_tier = "settlers"
	sim.housing.apply_hq_storage()
	check(sim.inventory.storage_capacity == before + 40, "reaching Settlers adds 40 HQ storage")
	# E4: the hero takes what a station is short of out of storage, carries it and hands it over.
	var hw := make(32)
	hw.inventory.storage_capacity = 400
	hw.inventory.receive_worker("wood", 30)
	hw.inventory.receive_worker("scrap", 20)
	var cell := spot(hw, "sawmill")
	hw.settlement.place("sawmill", cell, false, [])
	hw.sync_stations()
	var sid: String = hw.station_id("sawmill", cell)
	hw.hero.teleport(Vector3(Layout.HQ_PAD.x, 0.8, Layout.HQ_PAD.z))
	var stock_before: int = int(hw.inventory.stock_snapshot()["wood"])
	var res: Dictionary = hw.apply({"cmd": "hero", "action": "fetch"})
	var took: int = int(hw.inventory.cargo_snapshot()["wood"])
	check(res["ok"] and took > 0 and int(hw.inventory.stock_snapshot()["wood"]) == stock_before - took, "at HQ the hero takes the sawmill's missing wood out of storage, exactly (%d)" % took)
	check(int(hw.inventory.stock_snapshot()["wood"]) >= int(hw.inventory.reserves["wood"]), "never below the protected reserve")
	run(hw, 5)
	check(int(hw.inventory.cargo_snapshot()["wood"]) == took, "standing on the HQ pad does not put the fetched wood straight back")
	var station = hw.stations[sid]
	hw.hero.teleport(Vector3(station.point.x, 0.8, station.point.z))
	run(hw, 3)
	check(int(hw.inventory.cargo_snapshot()["wood"]) < took and int(station.input.get("wood", 0)) > 0, "at the sawmill the fetched wood goes into the station")
	var nowhere := make(33)
	nowhere.hero.teleport(Vector3(-15, 0.8, -15))
	check(not nowhere.apply({"cmd": "hero", "action": "fetch"})["ok"], "away from storage the hero cannot take anything")

# --- People panel and the two quick buttons -------------------------------------------------------
func _ui() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.set_management(true)
	world.hud.management_tab = "faction"
	world._update_hud()
	var panel = world.faction_panel
	check(panel.ROLE_OPTIONS == ["unassigned", "gatherer", "hauler", "maker"], "a person's job is one of four choices: Unassigned, Gatherer, Hauler, Maker (Guard is separate; M1-01 folds Auto into Unassigned)")
	check(panel.group_of("wood") == "gatherer" and panel.group_of("builder") == "maker" and panel.group_of("operator") == "maker" and panel.job_name("transporter") == "Hauler", "old roles fold into the four jobs")
	check(world.faction_command("all_auto", -1, "", 1), "Unassigned -> Auto runs")
	var idle := 0
	for w in world.sim.workers:
		if w.requested_role == "idle":
			idle += 1
	check(idle == 0, "nobody is left unassigned")
	world.inventory.receive_worker("wood", 30)
	world.inventory.receive_worker("scrap", 30)
	var cell := spot(world.sim, "sawmill")
	world.settlement.place("sawmill", cell, false, [])
	world.sim.sync_stations()
	for i in range(3):
		world.sim.debug_admit_survivor()
	check(world.faction_command("auto_split", -1, "", 1), "Balance for me runs")
	var groups := {}
	for w in world.sim.workers:
		var g: String = panel.group_of(w.requested_role)
		groups[g] = int(groups.get(g, 0)) + 1
	check(int(groups.get("maker", 0)) >= 1 and int(groups.get("hauler", 0)) >= 1 and int(groups.get("gatherer", 0)) >= 1, "the balance gives Makers for the station, Haulers and Gatherers (%s)" % str(groups))
	var plan: Dictionary = world.job_split_plan()
	var same := true
	for w in world.sim.workers:
		if plan.has(w.recruit_id) and plan[w.recruit_id] != w.requested_role:
			same = false
	check(same, "pressing Balance again changes nothing")
	world.queue_free()

# --- build mode -------------------------------------------------------------------------------------
func _build_mode() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.inventory.receive_worker("wood", 40)
	world.inventory.receive_worker("scrap", 40)
	if not world.has_method("begin_build_mode"):
		check(false, "build mode exists")
		return
	world.begin_build_mode("well")
	check(not world.build_mode.valid and world.build_mode.reason.contains("deliver wood and scrap"), "before the opening goal the outline says what to do first")
	world.cancel_build_mode()
	world.inventory._deposited["wood"] = 40
	world.inventory._deposited["scrap"] = 40
	world.faction.first_assigned = true
	var stock_before: Dictionary = world.inventory.stock_snapshot()
	check(world.begin_build_mode("well"), "tapping a build card opens build mode with a ghost")
	check(world.build_mode.active and world.build_mode.kind == "well" and world.build_ghost.visible and world.build_grid.visible, "the ghost and the grid show")
	check(world.build_mode.valid, "the ghost starts on a valid free cell")
	check(world.inventory.stock_snapshot() == stock_before and world.sim.site_ids().is_empty(), "nothing is placed or paid while the ghost moves")
	# Every cell: the ghost's verdict equals the real placement check.
	var agree := true
	for x in range(6, 18):
		for y in range(6, 18):
			world.move_build_ghost(Vector2i(x, y))
			var real: bool = world.settlement.preview("well", Vector2i(x, y), false, world._actor_points())["ok"] and world._affordable_now(world.settlement.cost("well"))
			if real != world.build_mode.valid:
				agree = false
	check(agree, "the ghost is green exactly where placement is valid")
	world.move_build_ghost(Vector2i(0, 0))
	check(not world.build_mode.valid and world.build_mode.reason != "", "outside your land the ghost is red with a reason: " + world.build_mode.reason)
	check(not world.confirm_build_mode() and world.sim.site_ids().is_empty(), "an invalid spot cannot be confirmed")
	world.cancel_build_mode()
	check(not world.build_mode.active and not world.build_ghost.visible and world.inventory.stock_snapshot() == stock_before, "cancel closes build mode and changes nothing")
	world.begin_build_mode("sawmill")
	var target := spot(world.sim, "sawmill")
	world.move_build_ghost(target)
	world.rotate_build_ghost()
	check(world.build_mode.rotated, "rotate flips the footprint")
	world.rotate_build_ghost()
	check(world.confirm_build_mode(), "confirm places the site (%s / %s)" % [world.build_mode.reason, world.notice])
	var placed := false
	for site in world.settlement.sites:
		if site["kind"] == "sawmill" and site["anchor"] == target:
			placed = true
	check(placed and not world.build_mode.active, "the sawmill site sits exactly where the ghost was")
	# A tap on the ground moves the ghost to that cell.
	world.begin_build_mode("well")
	var aim := spot(world.sim, "well")
	world.build_tap_world(world.settlement.cell_center(aim))
	check(world.build_mode.anchor == aim, "tapping the ground moves the ghost to the tapped cell")
	world.cancel_build_mode()
	world.queue_free()

# --- regressions found while running the gate -----------------------------------------------
func _regressions() -> void:
	# A carrier reassigned mid-delivery finishes the trip: goods taken against a site's reservation
	# must reach the site (before: they went back to storage and the reservation was lost for good,
	# so the site waited for materials forever).
	var sim := make(44)
	sim.inventory.receive_worker("wood", 40)
	sim.inventory.receive_worker("planks", 20)
	var cell := spot(sim, "house")
	check(cell.x >= 0 and sim.place_site("house", cell, false), "fixture: a house site")
	var site_id: String = sim.site_ids()[0]
	var site = sim.sites[site_id]
	assign(sim, 0, "transporter")
	var w = sim.workers[0]
	var ticks := 0
	while not (w.state == "to_dest" and w.cargo > 0 and str(w.job.get("to", {}).get("type", "")) == "site") and ticks < 2000:
		sim.step()
		ticks += 1
	check(w.state == "to_dest" and w.cargo > 0, "fixture: the carrier is on its way to the site with goods")
	var good: String = w.cargo_kind
	var carried: int = w.cargo
	var before: int = int(site.delivered.get(good, 0))
	assign(sim, 0, "wood")
	ticks = 0
	while w.cargo > 0 and ticks < 600:
		sim.step()
		ticks += 1
	var reserved: int = int(sim.inventory.site_reservation(site_id).get(good, 0))
	check(int(site.delivered.get(good, 0)) == before + carried, "a carrier reassigned mid-delivery still delivers its load to the site (%d %s)" % [carried, good])
	check(int(site.delivered.get(good, 0)) + reserved == int(site.needs[good]), "the site's reservation is intact: delivered + still reserved = needed")
	run(sim, 20)
	check(w.role == "wood", "after the delivery the new role starts")

	# A gatherer skips a node it cannot walk to instead of looping on "path blocked".
	var boxed := make(45)
	boxed.faction.set_target("wood", 80)
	var f = boxed.fields
	var nearest: String = f.claim("wood", boxed.workers[1].position, 99)
	f.release(99)
	var town = boxed.settlement
	town.worker_nav.set_point_solid(town.nav_id(f.stand_point(nearest)), true)
	assign(boxed, 1, "wood")
	var g = boxed.workers[1]
	check(g.state == "outbound" and g.gather_node != "" and g.gather_node != nearest, "a gatherer skips an unreachable tree and walks to the next one (%s, not %s)" % [g.gather_node, nearest])
	check(f.claim("wood", g.position, 98, INF, {nearest: true}) != nearest, "claim can skip given nodes")
