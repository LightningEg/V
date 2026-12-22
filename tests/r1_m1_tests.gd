extends SceneTree
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Build = preload("res://tests/build_helper.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
## R1 milestone M1 (people and gathering): the six jobs of M1-01. Later cards append here.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Roles = preload("res://scripts/core/roles.gd")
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

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func fixture(seed_value: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.storage_capacity = 400
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	for good in {"wood": 80, "scrap": 60, "planks": 30}:
		sim.inventory.receive_worker(good, {"wood": 80, "scrap": 60, "planks": 30}[good])
	return sim

func assign(sim: SimWorld, id: int, role: String) -> void:
	sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": role})

func _run() -> void:
	_data_and_mapping()
	_behaviour()
	_counts()
	_limits()
	_cover()
	_gathering_targets()
	_legacy_bot_staffing()
	_balance()
	_camps()
	_activity()
	_trips()
	await _people_sheet()
	await _old_save()
	print("R1 M1 people and gathering: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

func _data_and_mapping() -> void:
	var cfg := Config.load_data()
	var ids: Array = cfg["content"]["roles"]["roles"].map(func(r): return r["id"])
	check(ids == ["unassigned", "gatherer", "hauler", "maker", "trader", "guard"], "M1-01: data/roles.json holds the six jobs (%s)" % str(ids))
	check(Config.validate(cfg).is_empty(), "balance and content still validate")
	var table := {"idle": "unassigned", "generalist": "unassigned", "transporter": "hauler", "operator": "maker", "builder": "maker", "fighter": "guard", "gatherer": "gatherer", "maker": "maker", "guard": "guard", "wood": "wood"}
	var all_ok := true
	for old in table:
		all_ok = all_ok and Roles.canonical(old) == table[old]
	check(all_ok, "old role ids map to the new jobs (transporter to Hauler, operator and builder to Maker, generalist and idle to Unassigned)")
	var sim := fixture(801)
	assign(sim, 0, "transporter")
	assign(sim, 1, "operator")
	assign(sim, 2, "generalist")
	check(sim.workers[0].requested_role == "hauler" and sim.workers[1].requested_role == "maker" and sim.workers[2].requested_role == "unassigned" and sim.faction.assignments[0] == "hauler", "assigning an old id stores the new job")

func _behaviour() -> void:
	# A Maker with a waiting site builds it.
	var sim := fixture(802)
	for kind in ["wood", "scrap", "food"]:
		sim.faction.set_target(kind, 0)
	check(sim.place_site("depot", Vector2i(8, 10), false), "fixture: a depot site")
	var site = sim.sites[sim.site_ids()[0]]
	for good in site.needs:
		site.accept(good, int(site.needs[good]))
	assign(sim, 0, "maker")
	for i in range(4000):
		sim.step()
		if sim.sites.is_empty():
			break
	check(sim.sites.is_empty() and sim.settlement.building_count("depot") == 1, "a Maker with a waiting site builds it")
	# A Maker with no site operates a station.
	var ops := fixture(803)
	for kind in ["wood", "scrap", "food"]:
		ops.faction.set_target(kind, 0)
	ops.settlement.place("well", spot(ops, "well"), false, [])
	ops.sync_stations()
	var saw: String = ops.station_ids()[0]
	assign(ops, 0, "maker")
	var worked := false
	for i in range(1500):
		ops.step()
		worked = worked or ops.stations[saw].cycles > 0
	check(worked, "a Maker with no site operates a station (%d cycles)" % ops.stations[saw].cycles)
	# Unassigned people gather (and only gather).
	var free := fixture(804)
	var before: int = free.inventory.stock_snapshot()["wood"] + free.inventory.stock_snapshot()["scrap"] + free.inventory.stock_snapshot()["food"]
	free.faction.set_target("wood", 300)
	free.faction.set_target("scrap", 300)
	free.faction.set_target("food", 300)
	for i in range(3000):
		free.step()
	var after: int = free.inventory.stock_snapshot()["wood"] + free.inventory.stock_snapshot()["scrap"] + free.inventory.stock_snapshot()["food"]
	check(free.workers.all(func(w): return w.requested_role == "unassigned") and after > before, "Unassigned people gather (%d -> %d raw goods)" % [before, after])
	var hauled := false
	for w in free.workers:
		hauled = hauled or w.job.get("type", "") == "transport" or w.job.get("type", "") == "build"
	check(not hauled, "and never haul or build")
	# The pin never takes the Maker who is the builder for a waiting site.
	var pin := fixture(805)
	for kind in ["wood", "scrap", "food"]:
		pin.faction.set_target(kind, 0)
	pin.settlement.place("well", spot(pin, "well"), false, [])
	pin.sync_stations()
	var well: String = ""
	for sid in pin.station_ids():
		if sid.begins_with("well"):
			well = sid
	var depot_cell := spot(pin, "depot")
	check(depot_cell.x >= 0 and pin.place_site("depot", depot_cell, false) and well != "", "fixture: a waiting site and a well")
	assign(pin, 0, "maker")
	var staffed: Dictionary = pin.apply({"cmd": "jobs", "action": "staff", "target": well, "delta": 1})
	check(staffed["ok"] and pin.workers[0].workplace == "" and pin.workers[1].workplace == well, "(+) pins an Unassigned person, not the Maker who is the builder for a waiting site")
	# A pinned Unassigned person becomes a Maker and really operates (Unassigned people only gather).
	var op := fixture(806)
	for kind in ["wood", "scrap", "food"]:
		op.faction.set_target(kind, 0)
	op.settlement.place("well", spot(op, "well"), false, [])
	op.sync_stations()
	var op_well: String = ""
	for sid in op.station_ids():
		if sid.begins_with("well"):
			op_well = sid
	check(op.apply({"cmd": "jobs", "action": "workplace", "id": 2, "target": op_well})["ok"] and op.workers[2].requested_role == "maker", "pinning an Unassigned person makes them a Maker")
	for i in range(1000):
		op.step()
	check(op.stations[op_well].cycles > 0, "and they operate the station (%d cycles)" % op.stations[op_well].cycles)

## M1-02: job counts with trait-based picking.
func _counts() -> void:
	var cfg := Config.load_data()
	var trait_ids: Array = cfg["content"]["roles"]["traits"].map(func(t): return t["id"])
	check(trait_ids.has("trader") and trait_ids.has("green_thumb") and Config.validate(cfg).is_empty(), "M1-02: the Trader and Green thumb traits exist")
	var sim := fixture(810)
	for kind in ["wood", "scrap", "food"]:
		sim.faction.set_target(kind, 0)
	sim.debug_admit_survivor()
	sim.debug_admit_survivor()
	sim.workers[1].survivor_trait = "handy"
	sim.workers[2].survivor_trait = "strong"
	sim.workers[3].survivor_trait = ""
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "count", "job": "hauler", "delta": 1})
	check(r["ok"] and sim.workers[2].requested_role == "hauler" and sim.workers[1].requested_role == "unassigned", "+1 Hauler picks the Strong person over a Handy one (%s)" % r["reason"])
	r = sim.apply({"cmd": "jobs", "action": "count", "job": "maker", "delta": 1})
	check(r["ok"] and sim.workers[1].requested_role == "maker", "+1 Maker picks the Handy person")
	var counts: Dictionary = sim.job_counts()
	check(counts["hauler"] == 1 and counts["maker"] == 1 and counts["unassigned"] == 3 and counts["guard"] == 0, "the snapshot counts match (%s)" % str(counts))
	# With nobody Unassigned, + takes from the largest other job.
	for i in range(3):
		sim.apply({"cmd": "jobs", "action": "count", "job": "gatherer", "delta": 1})
	check(sim.job_counts()["unassigned"] == 0 and sim.job_counts()["gatherer"] == 3, "+1 Gatherer takes the Unassigned first")
	r = sim.apply({"cmd": "jobs", "action": "count", "job": "hauler", "delta": 1})
	check(r["ok"] and sim.job_counts()["gatherer"] == 2 and sim.job_counts()["hauler"] == 2, "with nobody Unassigned, + takes someone from the largest other job (%s)" % str(sim.job_counts()))
	# - never takes a pinned person.
	var pin := fixture(811)
	for kind in ["wood", "scrap", "food"]:
		pin.faction.set_target(kind, 0)
	pin.settlement.place("sawmill", spot(pin, "sawmill"), false, [])
	pin.sync_stations()
	assign(pin, 0, "maker")
	assign(pin, 1, "maker")
	pin.apply({"cmd": "jobs", "action": "workplace", "id": 0, "target": pin.station_ids()[0]})
	r = pin.apply({"cmd": "jobs", "action": "count", "job": "maker", "delta": -1})
	check(r["ok"] and pin.workers[0].requested_role == "maker" and pin.workers[1].requested_role == "unassigned", "-1 Maker returns the unpinned one and never the pinned person")
	r = pin.apply({"cmd": "jobs", "action": "count", "job": "maker", "delta": -1})
	check(not r["ok"] and pin.workers[0].requested_role == "maker", "and says so when only the pinned person is left (%s)" % r["reason"])
	var none := fixture(812)
	r = none.apply({"cmd": "jobs", "action": "count", "job": "trader", "delta": -1})
	check(not r["ok"], "-1 with nobody in that job is refused")
	# Deterministic for a seed.
	var picks: Array = []
	for i in range(2):
		var a := fixture(813)
		for kind in ["wood", "scrap", "food"]:
			a.faction.set_target(kind, 0)
		a.debug_admit_survivor()
		a.workers[3].survivor_trait = "quick"
		a.apply({"cmd": "jobs", "action": "count", "job": "hauler", "delta": 1})
		picks.append(a.workers.map(func(w): return w.requested_role))
	check(picks[0] == picks[1] and a_is_quick_hauler(picks[0]), "picking is deterministic for a seed")

func a_is_quick_hauler(roles: Array) -> bool:
	return roles[3] == "hauler"

## M1-03: the stock limit is the only station control.
func _limits() -> void:
	var sim := fixture(820)
	for kind in ["wood", "scrap", "food"]:
		sim.faction.set_target(kind, 0)
	sim.settlement.place("sawmill", spot(sim, "sawmill"), false, [])
	sim.settlement.place("kiln", spot(sim, "kiln"), false, [])
	sim.sync_stations()
	var saw := ""
	var kiln := ""
	for sid in sim.station_ids():
		if sid.begins_with("sawmill"):
			saw = sid
		if sid.begins_with("kiln"):
			kiln = sid
	check(saw != "" and kiln != "", "fixture: a sawmill and a kiln")
	sim.stations[saw].accept_input("wood", 10)
	sim.stations[kiln].accept_input("wood", 10)
	sim.inventory.take_from_holder("hq", "planks", 1)
	sim.inventory.receive_worker("fuel", 2)
	# Stage 1: limits are automatic now; the fixture sets the two limits it tests explicitly (player overrides).
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 30})
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "fuel", "amount": 30})
	var stock: Dictionary = sim.inventory.stock_snapshot()
	check(int(stock["planks"]) == 29 and int(stock["fuel"]) == 2 and sim.job_board.effective_limit("planks") == 30 and sim.job_board.effective_limit("fuel") == 30, "fixture: planks 29/30 and fuel 2/30 (limits set to 30)")
	assign(sim, 0, "maker")
	check(sim.job_board.best_operator_station(sim.workers[0]) == kiln, "with planks 29/30 and fuel 2/30, a free Maker goes to the kiln")
	# At the limit the station rests: stock_reached, and the Maker moves on.
	sim.inventory.receive_worker("planks", 1)
	check(sim.job_board.limit_reached(sim.stations[saw]) and sim.job_board.best_operator_station(sim.workers[0]) == kiln, "at the limit the sawmill is skipped")
	for i in range(30):
		sim.step()
	check(sim.stations[saw].state == "stock_reached" or sim.stations[saw].state == "no_operator", "an unstaffed station at its limit does not make more (%s)" % sim.stations[saw].state)
	sim.apply({"cmd": "jobs", "action": "workplace", "id": 1, "target": saw})
	assign(sim, 1, "maker")
	for i in range(400):
		sim.step()
	check(sim.stations[saw].state == "stock_reached" and int(sim.stations[saw].cycles) == 0, "with a Maker pinned there, the station state is stock_reached and it makes nothing")
	check(not sim.has_method("set_priority_order") and not sim.job_board.has_method("set_priority_order") and not "priority_order" in sim.job_board, "the priority order command and state are gone")
	var refused: Dictionary = sim.apply({"cmd": "jobs", "action": "order", "order": ["food", "scrap", "wood", "supply", "build", "storage"]})
	check(not refused["ok"], "the old priority order command is refused")

## M1-05: gather by days of cover.
func _cover() -> void:
	var sim := fixture(830)
	for kind in ["wood", "scrap", "food"]:
		sim.faction.set_target(kind, 300)
	sim.inventory.receive_worker("food", 5)
	var zeros := {}
	for good in sim.inventory.stock_snapshot():
		zeros[good] = 0
	var used := zeros.duplicate()
	used["wood"] = 16
	used["food"] = 5
	used["scrap"] = 10
	sim.facts.days = [{"made": zeros.duplicate(), "used": used}]
	var wood_cover: float = sim.facts.cover_days("wood")
	var food_cover: float = sim.facts.cover_days("food")
	var stock: Dictionary = sim.inventory.stock_snapshot()
	check(absf(wood_cover - float(stock["wood"]) / 16.0) < 0.001 and absf(food_cover - float(stock["food"]) / 5.0) < 0.001 and wood_cover > food_cover, "cover days = stock over yesterday's use (wood %.1f, food %.1f)" % [wood_cover, food_cover])
	check(sim.facts.good_row("wood")["cover_days"] == wood_cover and sim.facts.daily_use("components") == 1.0, "the facts row carries cover_days and the daily use is at least 1")
	assign(sim, 0, "gatherer")
	check(sim.job_board.gatherer_choice(sim.workers[0]) == "food", "with wood %.1f days and food %.1f days of cover, a free Gatherer picks food" % [wood_cover, food_cover])
	for id in sim.fields.order:
		if sim.fields.nodes[id]["kind"] == "food":
			sim.fields.nodes[id]["units"] = 0
	check(sim.job_board.gatherer_choice(sim.workers[0]) == "wood", "an empty field is skipped: food has no node left, so wood beats scrap")
	# Valley nodes outside owned land are never chosen.
	var far := fixture(831)
	for id in far.fields.order.duplicate():
		if far.fields.nodes[id]["kind"] == "wood":
			far.fields.nodes[id]["units"] = 0
	far.fields.register("wood_vtest", "wood", Vector3(-20.0, 0.0, -20.0))
	check(not far.settlement.owned.has(Vector2i(0, 0)) and not far.fields.has_gatherable("wood") and far.fields.claim("wood", Vector3.ZERO, 0) == "", "a valley node outside owned land is never chosen")
	far.settlement.owned[Vector2i(0, 0)] = true
	check(far.fields.has_gatherable("wood") and far.fields.claim("wood", Vector3.ZERO, 0) == "wood_vtest", "the same node is chosen once its section is owned")

func _gathering_targets() -> void:
	var sim := fixture(832)
	for kind in ["wood", "scrap", "food"]:
		sim.faction.set_target(kind, 0)
	assign(sim, 0, "gatherer")
	assign(sim, 2, "wood")
	for i in range(1000):
		sim.step()
	check(sim.workers[0].produced > 0 and sim.workers[1].produced > 0, "Gatherer and Unassigned carry real loads even when every production target is zero")
	check(sim.workers[2].produced == 0 and sim.workers[2].state == "target met", "a directed wood worker still honors the zero production target")
	sim.inventory.storage_capacity = sim.inventory.stock_total()
	check(sim.job_board.gatherer_choice(sim.workers[0]) not in ["wood", "scrap", "food"] and sim.job_board.unassigned_choice(sim.workers[1]) == "", "undirected gathering stops when settlement storage is full")

func _legacy_bot_staffing() -> void:
	var sim := fixture(833)
	# The legacy audit uses directed gathering, including the builder between sites.
	var bot := Bot.new()
	bot.act(sim)
	var roles: Array = sim.workers.map(func(w): return w.requested_role)
	check(not roles.has("gatherer") and not roles.has("unassigned") and roles.any(func(role): return Roles.DIRECTED.has(role)), "the legacy bot staffs only directed gatherers and active jobs when no sites wait (%s)" % str(roles))

## M1-04: Unassigned gather where stock is lowest; "Balance for me".
func _balance() -> void:
	# Nobody is idle with Unassigned > 0 while a field is non-empty.
	var sim := fixture(840)
	sim.debug_admit_survivor()
	sim.debug_admit_survivor()
	sim.debug_admit_survivor()
	sim.debug_admit_survivor()
	for i in range(300):
		sim.step()
	var idle := 0
	for w in sim.workers:
		if w.requested_role == "unassigned" and w.state in ["waiting", "idle", "target met"]:
			idle += 1
	check(sim.job_counts()["unassigned"] == 7 and idle == 0, "nobody is idle with Unassigned > 0 while any field is non-empty (%d idle of 7)" % idle)
	# The game never changes the split by itself.
	var before: Array = sim.workers.map(func(w): return w.requested_role)
	for i in range(2000):
		sim.step()
	check(sim.workers.map(func(w): return w.requested_role) == before, "the split never changes without the command")
	# Balance: Makers for free station spots, Haulers about 1 per 3 stations and houses, the rest gather.
	var bal := fixture(841)
	for kind in ["wood", "scrap", "food"]:
		bal.faction.set_target(kind, 300)
	bal.settlement.place("kiln", spot(bal, "kiln"), false, [])
	bal.settlement.place("well", spot(bal, "well"), false, [])
	bal.sync_stations()
	for i in range(4):
		bal.debug_admit_survivor()
	var r: Dictionary = bal.apply({"cmd": "jobs", "action": "balance"})
	var counts: Dictionary = bal.job_counts()
	check(r["ok"] and counts["maker"] == 2 and counts["hauler"] == 1 and counts["gatherer"] == 4 and counts["unassigned"] == 0, "balance: 2 Makers (two stations), 1 Hauler, the rest gather (%s)" % str(counts))
	var first: Array = bal.workers.map(func(w): return w.requested_role)
	bal.apply({"cmd": "jobs", "action": "balance"})
	check(bal.workers.map(func(w): return w.requested_role) == first, "pressing balance twice changes nothing")
	var twin := fixture(841)
	for kind in ["wood", "scrap", "food"]:
		twin.faction.set_target(kind, 300)
	twin.settlement.place("kiln", spot(twin, "kiln"), false, [])
	twin.settlement.place("well", spot(twin, "well"), false, [])
	twin.sync_stations()
	for i in range(4):
		twin.debug_admit_survivor()
	twin.apply({"cmd": "jobs", "action": "balance"})
	check(twin.workers.map(func(w): return w.requested_role) == first, "balance is deterministic for a seed")
	# A station at its limit gets no Maker.
	var full := fixture(842)
	full.settlement.place("sawmill", spot(full, "sawmill"), false, [])
	full.sync_stations()
	for i in range(3):
		full.debug_admit_survivor()
	full.apply({"cmd": "jobs", "action": "balance"})
	check(full.job_counts()["maker"] == 0, "a station at its limit (planks 30/30) gets no Maker")

## M1-07: Camps pull Gatherers.
func camp_fixture(seed_value: int) -> Dictionary:
	var sim := fixture(seed_value)
	for kind in ["wood", "scrap", "food"]:
		sim.faction.set_target(kind, 300)
	sim.inventory.storage_capacity = 600
	sim.inventory.receive_worker("wood", 30)
	var cell := spot(sim, "camp")
	sim.settlement.place("camp", cell, false, [])
	var id: String = sim.settlement.holder_id("camp", cell)
	var door: Vector3 = Vector3(sim.settlement.buildings[sim.settlement.building_at(cell)]["access"])
	# Only a scrap field near the Camp and a wood field far outside its 12 m ring.
	for node_id in sim.fields.order.duplicate():
		sim.fields.nodes[node_id]["units"] = 0
	var scrap_nodes := 0
	for offset in [Vector3(5, 0, 2), Vector3(5, 0, -2), Vector3(6, 0, 0), Vector3(-5, 0, 3)]:
		sim.add_resource_node("scrap_camp%d" % scrap_nodes, "scrap", door + offset)
		scrap_nodes += 1
	sim.add_resource_node("wood_far", "wood", Vector3(-20, 0, 14))
	return {"sim": sim, "id": id, "door": door}

func _camps() -> void:
	var f := camp_fixture(850)
	var sim: SimWorld = f["sim"]
	var camp_id: String = f["id"]
	var ring: Dictionary = sim.job_board.camp_ring(camp_id)
	check(not ring.is_empty() and is_equal_approx(float(ring["radius"]), 12.0) and int(sim.job_board.camps()[camp_id]["slots"]) == 1, "fixture: a level 1 camp (1 slot, 12 m reach)")
	var contents: Dictionary = sim.camp_reach_contents(camp_id)
	check(int(contents["piles"]) == 4 and int(contents["trees"]) == 0 and int(contents["bushes"]) == 0, "camp_reach_contents counts the piles in reach and not the far tree (%s)" % str(contents))
	assign(sim, 0, "gatherer")
	assign(sim, 1, "gatherer")
	var before: Dictionary = sim.inventory.stock_snapshot().duplicate()
	var total_before: int = sim.inventory.stock_total() + sim.inventory.cargo_total() + sim.inventory.cache_total()
	for i in range(2500):
		sim.step()
	var slotted := 0
	for w in sim.workers:
		if w.camp_id == camp_id:
			slotted += 1
	check(slotted == 1, "a Camp with 1 slot takes exactly 1 Gatherer (%d)" % slotted)
	check(int(sim.inventory.stock_snapshot()["scrap"]) > int(before["scrap"]) and int(sim.inventory.holder_stock(camp_id).get("wood", 0)) == 0, "the Camp's Gatherer brings scrap to the Camp, which stores it by itself (%d)" % int(sim.inventory.stock_snapshot()["scrap"]))
	var wood_taken: int = int(sim.facts.gathered["wood"])
	check(wood_taken > 0, "the second Gatherer, with no slot, gathers as in M1-05 (wood %d)" % wood_taken)
	var slotted_worker = null
	for w in sim.workers:
		if w.camp_id == camp_id:
			slotted_worker = w
	var steps_total := 0
	check(slotted_worker != null and slotted_worker.produced > 0, "the slotted Gatherer produced units")
	# With every store full the Camp fills up: its Gatherer waits with the reason "camp full".
	for hub in Hubs.hub_ids(sim):
		sim.inventory.receive_worker("water", sim.inventory.holder_free(hub), hub)
	sim.job_board.max_stock["scrap"] = sim.job_board.NO_LIMIT
	sim.faction.set_target("scrap", 9999)
	for i in range(4000):
		sim.step()
	check(sim.inventory.holder_free(camp_id) == 0 and slotted_worker.wait_reason == "camp full", "when the Camp store is full its Gatherer waits: %s" % slotted_worker.wait_reason)
	# Room in storage again: the Camp empties itself, nobody carries it.
	var full_scrap: int = int(sim.inventory.stock_snapshot()["scrap"])
	sim.inventory._take("water", 9999)
	var emptied := false
	for i in range(3000):
		sim.step()
		if sim.inventory.holder_free(camp_id) > 0 and slotted_worker.wait_reason == "":
			emptied = true
			break
	check(emptied and int(sim.inventory.stock_snapshot()["scrap"]) >= full_scrap, "with room again the Camp empties itself and the Gatherer carries on")
	# Slotted Gatherers never walk outside the ring: wood in the far field stays untouched by them.
	var outside := false
	for w in sim.workers:
		if w.camp_id == camp_id and w.gather_node != "" and Vector3(sim.fields.nodes[w.gather_node]["point"]).distance_to(ring["center"]) > 12.01:
			outside = true
	check(not outside, "a slotted Gatherer never walks to a node outside the ring")
	# M1-08: a Camp can be pinned; the pinned person stays through balance and count changes.
	var pf := camp_fixture(852)
	var ps: SimWorld = pf["sim"]
	var pcamp: String = pf["id"]
	ps.debug_admit_survivor()
	var pr: Dictionary = ps.apply({"cmd": "jobs", "action": "workplace", "id": 2, "target": pcamp})
	check(pr["ok"] and ps.workers[2].requested_role == "gatherer" and ps.workers[2].camp_id == pcamp and ps.workers[2].workplace == pcamp, "a person can be pinned to a Camp and works from it (%s)" % pr["reason"])
	check(ps.job_pins()["gatherer"] == 1 and ps.job_counts()["gatherer"] == 1, "the snapshot shows pinned 1 under Gatherer (%s)" % str(ps.job_pins()))
	ps.apply({"cmd": "jobs", "action": "balance"})
	ps.apply({"cmd": "jobs", "action": "count", "job": "gatherer", "delta": -1})
	ps.apply({"cmd": "jobs", "action": "count", "job": "hauler", "delta": 1})
	check(ps.workers[2].requested_role == "gatherer" and ps.workers[2].workplace == pcamp and ps.workers[2].camp_id == pcamp, "the pinned person stays through balance and count changes")
	var second: Dictionary = ps.apply({"cmd": "jobs", "action": "workplace", "id": 1, "target": pcamp})
	check(not second["ok"], "a Camp's slots are finite: a second pin to a 1-slot Camp is refused (%s)" % second["reason"])
	# M1-10: capacity next to counts ("Makers 6 · 5 spots (1 waiting)" from the snapshot alone).
	var cap := fixture(853)
	for kind in ["wood", "scrap", "food"]:
		cap.faction.set_target(kind, 0)
	cap.settlement.place("kiln", spot(cap, "kiln"), false, [])
	cap.settlement.place("well", spot(cap, "well"), false, [])
	cap.sync_stations()
	var site_cell := spot(cap, "depot")
	check(site_cell.x >= 0 and cap.place_site("depot", site_cell, false), "fixture: two stations and an open site")
	for i in range(3):
		cap.debug_admit_survivor()
	for id in range(4):
		assign(cap, id, "maker")
	var capacity: Dictionary = cap.job_capacity()
	var line := "Makers %d · %d spots (%d waiting)" % [capacity["maker"]["count"], capacity["maker"]["spots"], capacity["maker"]["waiting"]]
	check(line == "Makers 4 · 3 spots (1 waiting)", "the Makers line can be built from the snapshot: %s" % line)
	var camp_cap: Dictionary = camp_fixture(854)
	var cs: SimWorld = camp_cap["sim"]
	assign(cs, 0, "gatherer")
	assign(cs, 1, "gatherer")
	for i in range(400):
		cs.step()
	var gcap: Dictionary = cs.job_capacity()["gatherer"]
	check(gcap["count"] == 2 and gcap["camp_slots"] == 1 and gcap["slotted"] == 1 and gcap["free"] == 1, "Gatherers vs Camp slots, the rest gather freely (%s)" % str(gcap))
	check(cs.job_capacity()["trader"]["slots"] == 0 and cs.job_capacity()["hauler"]["count"] == 0, "Traders have no route slots without a trading post; Haulers carry no limit")
	# Conservation over 10 days.
	var g := camp_fixture(851)
	var gs: SimWorld = g["sim"]
	assign(gs, 0, "gatherer")
	assign(gs, 1, "hauler")
	var start_total: int = gs.inventory.stock_total() + gs.inventory.cargo_total() + gs.inventory.cache_total()
	var carried := func(sim_world: SimWorld) -> int:
		var units := 0
		for w in sim_world.workers:
			units += int(w.cargo)
		return units
	for i in range(10 * 1200):
		gs.step()
	var gathered_total := 0
	for k in gs.facts.gathered:
		gathered_total += int(gs.facts.gathered[k])
	# (worker backpacks are not in the ledger until deposit, so they count here)
	var end_total: int = gs.inventory.stock_total() + gs.inventory.cargo_total() + gs.inventory.cache_total() + int(carried.call(gs))
	check(gathered_total > 0 and end_total == start_total + gathered_total, "conservation over a 10-day fixture: %d + %d gathered = %d" % [start_total, gathered_total, end_total])

## M1-09: waiting reasons per job over the last day.
func top_reason(sim: SimWorld, job: String) -> String:
	return str(sim.jobs_activity()[job]["top_reason"])

func _activity() -> void:
	# A directed Gatherer can still meet a production target.
	var a := fixture(860)
	Build.stand_by(a, [0, 1, 2])
	for i in range(600):
		a.step()
	check(top_reason(a, "gatherer") == "target met", "a directed Gatherer at its target waits for 'target met' (%s)" % top_reason(a, "gatherer"))
	# storage full
	var b := fixture(861)
	for kind in ["wood", "scrap", "food"]:
		b.faction.set_target(kind, 300)
	b.inventory.storage_capacity = b.inventory.stock_total()
	assign(b, 0, "gatherer")
	for i in range(600):
		b.step()
	check(top_reason(b, "gatherer") == "storage full", "with storage full a Gatherer waits for 'storage full' (%s)" % top_reason(b, "gatherer"))
	# no free spot: two Makers pinned to a one-spot kiln
	var c := fixture(862)
	for kind in ["wood", "scrap", "food"]:
		c.faction.set_target(kind, 0)
	c.settlement.place("kiln", spot(c, "kiln"), false, [])
	c.sync_stations()
	var kiln: String = c.station_ids()[0]
	c.stations[kiln].accept_input("wood", 10)
	c.apply({"cmd": "jobs", "action": "workplace", "id": 0, "target": kiln})
	c.apply({"cmd": "jobs", "action": "workplace", "id": 1, "target": kiln})
	for i in range(900):
		c.step()
	var act: Dictionary = c.jobs_activity()["maker"]
	check(top_reason(c, "maker") == "no free spot" and float(act["working"]) > 0.0, "a Maker pinned to a taken spot waits for 'no free spot' while the other works (%s)" % str(act))
	# no input: Haulers with nothing to carry
	var d := fixture(863)
	for kind in ["wood", "scrap", "food"]:
		d.faction.set_target(kind, 0)
	assign(d, 0, "hauler")
	for i in range(600):
		d.step()
	check(top_reason(d, "hauler") == "no input", "a Hauler with nothing to carry waits for 'no input' (%s)" % top_reason(d, "hauler"))
	# camp full
	var f := camp_fixture(864)
	var fs: SimWorld = f["sim"]
	assign(fs, 0, "gatherer")
	fs.faction.set_target("scrap", 9999)
	for hub in Hubs.hub_ids(fs):
		fs.inventory.receive_worker("water", fs.inventory.holder_free(hub), hub)
	for i in range(7000):
		fs.step()
	check(top_reason(fs, "gatherer") in ["camp full", "storage full"], "a Camp fills up only when storage is full, and its Gatherer says so (%s)" % top_reason(fs, "gatherer"))
	# no route: every field empty
	var g := fixture(865)
	for kind in ["wood", "scrap", "food"]:
		g.faction.set_target(kind, 300)
	for node_id in g.fields.order:
		g.fields.nodes[node_id]["units"] = 0
	assign(g, 0, "gatherer")
	for i in range(600):
		g.step()
	check(top_reason(g, "gatherer") == "no route", "with every field empty a Gatherer waits for 'no route' (%s)" % top_reason(g, "gatherer"))
	# nothing to build
	var h := fixture(866)
	for kind in ["wood", "scrap", "food"]:
		h.faction.set_target(kind, 0)
	assign(h, 0, "maker")
	for i in range(600):
		h.step()
	check(top_reason(h, "maker") == "nothing to build", "a Maker with no station and no site waits for 'nothing to build' (%s)" % top_reason(h, "maker"))
	# The list is fixed, and a closed day is the one reported.
	var reasons_ok := true
	for sim_world in [a, b, c, d, fs, g, h]:
		for job in sim_world.jobs_activity():
			var info: Dictionary = sim_world.jobs_activity()[job]
			reasons_ok = reasons_ok and (info["top_reason"] == "" or SimWorld.WAIT_REASONS.has(info["top_reason"]))
	check(reasons_ok, "every reported reason comes from the fixed list")
	for i in range(1200):
		a.step()
	check(a.jobs_activity()["gatherer"]["top_reason"] == "target met" and a.facts.jobs_activity().has("gatherer"), "the last closed day is reported and the facts carry jobs_activity")

## M1-11: trip time per good and the wood split.
func _trips() -> void:
	var sim := fixture(870)
	sim.inventory.storage_capacity = 600
	sim.fields.cfg["scrap"]["spawn_per_day"] = 0
	for kind in ["scrap", "food"]:
		sim.faction.set_target(kind, 0)
	assign(sim, 1, "scrap")
	assign(sim, 2, "food")
	for id in sim.fields.order.duplicate():
		if str(id) in ["wood_0", "wood_1", "wood_2"]:
			sim.fields.nodes[id]["units"] = 9000
			sim.fields.nodes[id]["max"] = 9000
		else:
			sim.fields._remove(id)
	assign(sim, 0, "gatherer")
	for i in range(2 * 1200):
		sim.step()
	var near: float = sim.facts.trip_seconds("wood")
	check(near > 0.0 and sim.facts.trip_seconds("scrap") == -1.0, "a day of trips gives a wood round-trip time (%.1f s) and none for goods nobody fetched" % near)
	# Empty the near field: only a far node is left, so the trip gets longer.
	for id in ["wood_0", "wood_1", "wood_2"]:
		sim.fields.nodes[id]["units"] = 0
	sim.add_resource_node("wood_far_trip", "wood", Vector3(18.0, 0.0, -18.0))
	sim.fields.nodes["wood_far_trip"]["units"] = 9000
	sim.fields.nodes["wood_far_trip"]["max"] = 9000
	for i in range(2 * 1200):
		sim.step()
	var far: float = sim.facts.trip_seconds("wood")
	check(far > near, "when the near field is emptied the wood trip time rises and is reported (%.1f s -> %.1f s)" % [near, far])
	check(sim.facts.trip_seconds_earlier("wood") > 0.0 and sim.facts.trip_seconds_earlier("wood") < far, "the value from 3 days earlier is kept for comparison (%.1f s)" % sim.facts.trip_seconds_earlier("wood"))
	check(sim.facts.good_row("wood")["trip_seconds"] == far and sim.facts.good_row("wood")["trip_seconds_3d_ago"] == sim.facts.trip_seconds_earlier("wood"), "both values are in the facts row for wood")
	# The wood split: planks, fuel and construction shares of the last day sum to 100%.
	var w := fixture(871)
	for kind in ["wood", "scrap", "food"]:
		w.faction.set_target(kind, 0)
	w.settlement.place("sawmill", spot(w, "sawmill"), false, [])
	w.settlement.place("kiln", spot(w, "kiln"), false, [])
	w.sync_stations()
	var site_at := spot(w, "depot")
	check(site_at.x >= 0 and w.place_site("depot", site_at, false), "fixture: a sawmill, a kiln and a depot site")
	var site = w.sites[w.site_ids()[0]]
	for good in site.needs:
		site.accept(good, int(site.needs[good]))
	w.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 200}) # the fixture holds 30 planks, above the auto limit
	for sid in w.station_ids():
		w.stations[sid].accept_input("wood", 10)
	w.apply({"cmd": "jobs", "action": "workplace", "id": 0, "target": w.station_ids()[0]})
	w.apply({"cmd": "jobs", "action": "workplace", "id": 1, "target": w.station_ids()[1]})
	assign(w, 2, "maker")
	for i in range(1300):
		w.step()
	var split: Dictionary = w.facts.wood_split()
	var sum := float(split["planks"]) + float(split["fuel"]) + float(split["construction"])
	check(int(split["total"]) > 0 and absf(sum - 1.0) < 0.000001 and float(split["planks"]) > 0.0 and float(split["fuel"]) > 0.0 and float(split["construction"]) > 0.0, "the wood split sums to 100%% (%s)" % str(split))

## M1-12: the People sheet drives the job commands.
func _people_sheet() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.set_management(true)
	world.hud.management_tab = "faction"
	world._update_hud()
	var panel = world.faction_panel
	check(panel.JOB_ROWS == ["unassigned", "gatherer", "hauler", "maker", "trader"] and panel.role_counts.size() == 6, "the sheet has the five rows: Unassigned, Gatherer, Hauler, Maker, Trader")
	check(panel.job_rows["guard"]["root"].visible, "the Guards row is visible before scouting")
	var unassigned_before: int = world.sim.job_counts()["unassigned"]
	panel.job_rows["hauler"]["plus"].pressed.emit()
	world._update_hud()
	check(world.sim.job_counts()["hauler"] == 1 and world.sim.job_counts()["unassigned"] == unassigned_before - 1 and panel.role_counts["hauler"].text == "1", "+ sends the count command and the count updates (%s)" % panel.role_counts["hauler"].text)
	panel.job_rows["hauler"]["minus"].pressed.emit()
	world._update_hud()
	check(world.sim.job_counts()["hauler"] == 0 and panel.role_counts["hauler"].text == "0", "- sends the count command and the count updates")
	var small := 0
	for role in panel.job_rows:
		for key in ["minus", "plus"]:
			var button: Button = panel.job_rows[role][key]
			if button.custom_minimum_size.x < 48.0 or button.custom_minimum_size.y < 48.0:
				small += 1
	check(small == 0 and panel.balance_button.custom_minimum_size.y >= 44.0, "touch sizes: every - and + is at least 48 px")
	for pid in panel.pin_buttons:
		if panel.pin_buttons[pid].custom_minimum_size.y < 48.0:
			small += 1
	check(small == 0, "and so is every Pin button")
	panel.balance_button.pressed.emit()
	world._update_hud()
	check(world.sim.job_counts()["unassigned"] == 0, "[Balance for me] runs jobs balance: nobody is left Unassigned")
	# Pinning through the person row: Pin steps through the buildings and back to automatic.
	world.inventory.receive_worker("wood", 40)
	world.inventory.receive_worker("scrap", 30)
	check(world.settlement.place("well", spot(world.sim, "well"), false, []), "fixture: a well to pin to")
	world.sim.sync_stations()
	world._update_hud()
	check(panel.pin_targets.size() == 1, "the Pin button knows the building to pin to (%s)" % str(panel.pin_targets))
	panel.pin_buttons[1].pressed.emit()
	check(world.sim.workers[1].workplace == panel.pin_targets[0] and world.sim.workers[1].requested_role == "maker", "[Pin to building] pins the person through their row")
	world._update_hud()
	check(world.sim.job_pins()["maker"] == 1 and panel.job_rows["maker"]["pinned"].text == "1 pinned", "the Maker row shows '1 pinned'")
	panel.pin_buttons[1].pressed.emit()
	check(world.sim.workers[1].workplace == "", "pressing Pin again returns them to automatic")
	# The Guards row appears once a nest is revealed.
	for nest in world.sim.nests.nests:
		var section: Variant = nest.get("section", null)
		if section is Vector2i:
			world.sim.settlement.revealed[section] = true
	world._update_hud()
	check((not world.sim.nests.nests.is_empty()) == panel.job_rows["guard"]["root"].visible, "the Guards row shows once a nest is revealed")
	world.queue_free()
	await process_frame

func _old_save() -> void:
	var cfg := Config.load_data()
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var base := Save.capture(world)
	check(base["schema"] == Save.VERSION and Save.VERSION == 35 and Save.LEGACY_VERSIONS.has(34) and Save.LEGACY_VERSIONS.has(33) and Save.LEGACY_VERSIONS.has(30) and Save.LEGACY_VERSIONS.has(29) and Save.LEGACY_VERSIONS.has(28) and Save.LEGACY_VERSIONS.has(27) and Save.LEGACY_VERSIONS.has(26) and Save.LEGACY_VERSIONS.has(25) and Save.LEGACY_VERSIONS.has(24) and Save.LEGACY_VERSIONS.has(23) and Save.LEGACY_VERSIONS.has(22) and Save.LEGACY_VERSIONS.has(21) and Save.LEGACY_VERSIONS.has(20) and Save.LEGACY_VERSIONS.has(19) and Save.LEGACY_VERSIONS.has(15) and Save.LEGACY_VERSIONS.has(17) and Save.LEGACY_VERSIONS.has(18), "schema 35 retains previous save readers")
	var old := base.duplicate(true)
	old["schema"] = 15
	var olds := ["transporter", "operator", "builder", "generalist", "idle", "wood", "guard"]
	for i in range(mini(3, base["workers"].size())):
		pass
	# Three founders: a transporter, an operator, a transporter that runs a trade route.
	var picks := {0: "transporter", 1: "operator", 2: "transporter"}
	for id in picks:
		old["workers"][id]["role"] = picks[id]
		old["workers"][id]["requested"] = picks[id]
		old["faction"]["assignments"][id] = picks[id]
	old["workers"][2]["route_def"] = {"trade": "ashforge", "sell": "scrap", "sell_above": 10, "buy": "", "buy_below": 0}
	var migrated := Save.decode(old.duplicate(true), cfg)
	var roles: Array = []
	if not migrated.is_empty():
		for id in [0, 1, 2]:
			roles.append(migrated["data"]["workers"][id]["requested"])
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION, "a v15 save with old role ids migrates and decodes")
	check(roles == ["hauler", "maker", "trader"], "each old-role worker loads into the mapped job (%s)" % str(roles))
	check(not migrated.is_empty() and migrated["data"]["faction"]["assignments"][2] == "trader" and migrated["data"]["faction"]["assignments"][0] == "hauler", "the faction assignments are migrated too")
	# M1-06: a v17 save with a scavenger hut L2 holding 7 scrap loads as a Camp L2 with the same stock.
	var town = world.sim.settlement
	world.sim.inventory.receive_worker("wood", 30)
	var camp_cell := spot(world.sim, "camp")
	check(camp_cell.x >= 0 and town.place("camp", camp_cell, false, []), "fixture: a camp")
	var camp_index: int = town.building_at(camp_cell)
	town.buildings[camp_index]["level"] = 2
	town._register_holder(town.buildings[camp_index])
	var camp_id: String = town.holder_id("camp", camp_cell)
	check(world.sim.inventory.receive_worker("scrap", 7, camp_id) == 7 and world.sim.inventory.holder_capacity(camp_id) == 30, "fixture: the level 2 camp holds 7 scrap (capacity 30)")
	var base17 := Save.capture(world)
	var v17 := base17.duplicate(true)
	v17["schema"] = 17
	var hut_id := "scavenger_hut_%d_%d" % [camp_cell.x, camp_cell.y]
	for record in v17["buildings"]:
		if record["kind"] == "camp":
			record["kind"] = "scavenger_hut"
	v17["ledger"]["holders"][hut_id] = v17["ledger"]["holders"][camp_id]
	v17["ledger"]["holders"].erase(camp_id)
	v17["ledger"]["holders"][hut_id]["filter"] = ["scrap"]
	var m17 := Save.decode(v17.duplicate(true), cfg)
	var camp_ok := false
	var camp_level := 0
	if not m17.is_empty():
		var at: int = m17["settlement"].building_at(camp_cell)
		camp_ok = at >= 0 and m17["settlement"].buildings[at]["kind"] == "camp"
		camp_level = m17["settlement"].building_level(at) if at >= 0 else 0
	check(not m17.is_empty() and camp_ok and camp_level == 2 and m17["inventory"].has_holder(camp_id) and not m17["inventory"].has_holder(hut_id), "an old save with a scavenger hut L2 loads as a Camp L2")
	check(not m17.is_empty() and m17["inventory"].holder_stock(camp_id).get("scrap", 0) == 7 and m17["inventory"].holder_filter(camp_id) == ["wood", "scrap", "food"], "with the same stock, and the Camp takes all three raw goods")
	var types: Array = load("res://scripts/ui/strategy_panel.gd").TYPES
	check(types.has("camp") and not types.has("woodcutter_lodge") and not types.has("scavenger_hut") and not types.has("forager_hut"), "the build list shows Camp and not the huts")
	# A v16 save carries jobs.order and stations without the stock_reached fact (M1-03 drops the former).
	var v16 := base.duplicate(true)
	v16["schema"] = 16
	v16["jobs"]["order"] = ["supply", "build", "food", "wood", "scrap", "storage"]
	for id in v16["stations"]:
		v16["stations"][id]["facts"].erase("stock_reached")
	var m16 := Save.decode(v16, cfg)
	check(not m16.is_empty() and not m16["data"]["jobs"].has("order") and m16["data"]["schema"] == Save.VERSION, "a v16 save with a priority order and old station facts loads and drops the order")
	world.queue_free()
	await process_frame
