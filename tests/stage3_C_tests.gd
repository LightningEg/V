extends SceneTree
## Stage 3 package C "Land and growth" (logs/14_AUDIT_AND_GAMEPLAN.md §5, Stage 3):
##  - M4-11 section card and growing claim cost (formula at 1, 4, 8 and 13 sections owned; the checklist
##    order with the first blocker on top; the far flag from path time; the derived pending claim still
##    saves the grown cost);
##  - M4-12 nearest hub (a Camp next to a far Warehouse delivers there; the fallback when it is full;
##    conservation while Haulers carry);
##  - M5-02 growth from three sources (daily limit 1, 2 at Engineers; migrants only at Friendly or above,
##    every 4 / 2 days; no arrival without a bed except a rescue waiting at HQ; the goal card lines);
##  - save v33 (growth counters) with its migration.
const Autostore = preload("res://scripts/sim/sim_autostore.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Placement = preload("res://scripts/sim/sim_placement.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Growth = preload("res://scripts/sim/sim_growth.gd")
const SectionCard = preload("res://scripts/ui/section_card.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const Commands = preload("res://scripts/sim/sim_commands.gd")
var n := 0
var fail := 0

## What the section card reads from the game world (bootstrap_world), for sim-only fixtures.
class Shim:
	var sim
	var settlement
	var faction
	var config: Dictionary
	var risk
	func _init(s) -> void:
		sim = s
		settlement = s.settlement
		faction = s.faction
		config = s.config
		risk = s.risk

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
	_claim_cost_formula()
	_claim_cost_paid_and_saved()
	_section_checklist()
	_far_flag()
	_nearest_hub()
	_paid_hire()
	_growth_daily_limit()
	_growth_migrants()
	_growth_beds_and_rescue()
	_growth_goal_lines()
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	_save_v33(world)
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
	print("Stage 3 C land and growth: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

# --- fixtures ---------------------------------------------------------------------------------------
func lock_town(seed_value: int = 1) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	sim.inventory.storage_capacity = 400
	# Room at HQ for the fixtures' goods (the shared limit above is what counts for the town).
	sim.inventory.set_holder_capacity(Ledger.HQ_ID, 400)
	return sim

func clear_stock(sim: SimWorld) -> void:
	for kind in Ledger.KINDS:
		sim.inventory._take(kind, 9999)

func open_town(sim: SimWorld) -> void:
	sim.faction.first_assigned = true
	sim.inventory._deposited["wood"] = 99
	sim.inventory._deposited["scrap"] = 99
	sim.inventory.receive_worker("wood", 40)
	sim.inventory.receive_worker("scrap", 40)
	var cell: Vector2i = Placement.starting_spot(sim, "depot", false, []).get("cell", Vector2i(-1, -1))
	check(cell.x >= 0 and sim.settlement.place("depot", cell, false, []), "fixture: a Warehouse (%s)" % sim.settlement.last_result)

## Place a building in a box of cells (first spot that previews ok). Returns its anchor or (-1, -1).
func place_in(sim: SimWorld, kind: String, xs: Array, ys: Array) -> Vector2i:
	for x in xs:
		for y in ys:
			var c := Vector2i(x, y)
			if sim.settlement.preview(kind, c, false, [])["ok"] and sim.settlement.place(kind, c, false, []):
				sim.sync_stations()
				sim.housing.refresh()
				return c
	return Vector2i(-1, -1)

func build_kind(sim: SimWorld, kind: String) -> String:
	var at := place_in(sim, kind, range(8, 16), range(8, 16))
	check(at.x >= 0, "fixture: room for a %s (%s)" % [kind, sim.settlement.last_result])
	return "%s_%d_%d" % [kind, at.x, at.y] if at.x >= 0 else ""

func fill_house(sim: SimWorld, id: String) -> void:
	var building: Dictionary = sim.housing.building_of(id)
	for good in sim.housing.daily_need(building):
		sim.housing.accept(id, good, sim.housing.buffer_cap(building, good))

func goods_total(sim: SimWorld) -> int:
	var total: int = sim.inventory.stock_total()
	var cargo: Dictionary = sim.inventory.cargo_snapshot()
	for kind in cargo:
		total += int(cargo[kind])
	for w in sim.workers:
		total += int(w.cargo)
	return total

## A section next to owned land with every claim step but the goods done ((-99, -99) when none).
func gates_clear_section(sim: SimWorld) -> Vector2i:
	var town = sim.settlement
	for owned in town.owned:
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if town.claim_gates_clear(owned + d, true):
				return owned + d
	return Vector2i(-99, -99)

# --- M4-11 ----------------------------------------------------------------------------------------
func _claim_cost_formula() -> void:
	var sim := lock_town()
	var town = sim.settlement
	var cfg: Dictionary = sim.config["expansion"]
	check(int(cfg["step_sections"]) == 4 and int(cfg["step"]["wood"]) == 5 and int(cfg["step"]["scrap"]) == 3 and not cfg["step"].has("food"), "data: +5 wood and +3 scrap for every 4 sections owned (%s)" % str(cfg))
	check(town.claim_cost_for(1) == {"wood": 24, "scrap": 14, "food": 6}, "owning 1 section, a claim costs 24 wood, 14 scrap, 6 food (%s)" % str(town.claim_cost_for(1)))
	check(town.claim_cost_for(4) == {"wood": 29, "scrap": 17, "food": 6}, "owning 4: 29 wood, 17 scrap, 6 food (%s)" % str(town.claim_cost_for(4)))
	check(town.claim_cost_for(8) == {"wood": 34, "scrap": 20, "food": 6}, "owning 8: 34 wood, 20 scrap, 6 food (%s)" % str(town.claim_cost_for(8)))
	check(town.claim_cost_for(12) == {"wood": 39, "scrap": 23, "food": 6}, "the 13th claim (owning 12) costs 39 wood, 23 scrap, 6 food (%s)" % str(town.claim_cost_for(12)))
	check(town.claim_cost_for(13) == {"wood": 39, "scrap": 23, "food": 6}, "owning 13: still 39 wood, 23 scrap, 6 food (%s)" % str(town.claim_cost_for(13)))
	check(town.cost("claim") == town.claim_cost_for(town.owned.size()) and town.owned.size() == 1, "cost(\"claim\") follows the land owned")
	for s in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(2, 1)]:
		town.owned[s] = true
	check(town.cost("claim") == {"wood": 29, "scrap": 17, "food": 6}, "with 4 sections owned the next claim costs more (%s)" % str(town.cost("claim")))

func _claim_cost_paid_and_saved() -> void:
	var sim := lock_town()
	var town = sim.settlement
	var board = sim.job_board
	open_town(sim)
	for s in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		town.owned[s] = true
	var payment: Dictionary = town.cost("claim")
	check(payment == {"wood": 29, "scrap": 17, "food": 6}, "fixture: 4 sections owned (%s)" % str(payment))
	# The derived pending claim saves the grown cost ("houses first": no house, so nothing waits).
	check(board.claim_pending() and int(board.pending_need().get("wood", 0)) == 29 and int(board.pending_need().get("scrap", 0)) == 17, "the pending claim saves the grown cost (%s)" % str(board.pending_need()))
	check(ProductionMap.claim_saving_line(sim).begins_with("Saving for the land claim"), "the saving line still names the claim (%s)" % ProductionMap.claim_saving_line(sim))
	var section := gates_clear_section(sim)
	check(Valley.is_home(section), "fixture: a home section waits only for goods (%s)" % str(section))
	sim.inventory.receive_worker("wood", 60)
	sim.inventory.receive_worker("scrap", 60)
	sim.inventory.receive_worker("food", 30)
	var before: Dictionary = sim.inventory.stock_snapshot()
	var result: Dictionary = sim.apply({"cmd": "strategy", "action": "claim", "cell": section})
	var after: Dictionary = sim.inventory.stock_snapshot()
	check(bool(result["ok"]) and town.owned.has(section), "the claim goes through (%s)" % str(result["reason"]))
	check(int(before["wood"]) - int(after["wood"]) == 29 and int(before["scrap"]) - int(after["scrap"]) == 17 and int(before["food"]) - int(after["food"]) == 6, "it spends exactly the grown cost, nothing else (%s -> %s)" % [str(before), str(after)])

## The checklist: steps in a fixed order, the first blocker on top, one ✓ line for the rest.
func _section_checklist() -> void:
	var sim := lock_town()
	var town = sim.settlement
	var shim := Shim.new(sim)
	var ids: Array = SectionCard.checklist(shim, Vector2i(1, 0)).map(func(r): return r["id"])
	check(ids == ["explored", "no_nest", "touches", "goods"], "a home section's checklist runs in order, no coins row (%s)" % str(ids))
	check(SectionCard.first_blocker(shim, Vector2i(1, 0)) == "goods", "before the opening goal, only goods block a home claim (%s)" % SectionCard.first_blocker(shim, Vector2i(1, 0)))
	var lines: Array = SectionCard.checklist_lines(shim, Vector2i(1, 0))
	check(lines.size() == 2 and str(lines[0]).begins_with("✗ ") and str(lines.back()).begins_with("✓ Explored"), "the card lists the blockers in order, then one ✓ line (%s)" % str(lines))
	check(SectionCard.first_blocker(shim, Vector2i(3, 3)) == "explored", "fogged land far away: explore first (%s)" % SectionCard.first_blocker(shim, Vector2i(3, 3)))
	open_town(sim)
	clear_stock(sim)
	check(SectionCard.first_blocker(shim, Vector2i(1, 0)) == "goods", "with the opening and a Warehouse done, goods are the blocker")
	# Outer land: the coins row sits before the goods (the claim command checks the coins first).
	town.owned[Vector2i(2, 1)] = true
	town.revealed[Vector2i(3, 1)] = true
	town.nest_sections.erase(Vector2i(3, 1))
	sim.neighbors.coins = 0
	var outer: Array = SectionCard.checklist(shim, Vector2i(3, 1)).map(func(r): return r["id"])
	check(outer == ["explored", "no_nest", "touches", "coins", "goods"] and SectionCard.first_blocker(shim, Vector2i(3, 1)) == "coins", "outer land adds the coins row, before the goods (%s)" % str(outer))
	var model: Dictionary = SectionCard.model(shim, Vector2i(3, 1), 10.0)
	var text := str(model["lines"] + model["more_lines"])
	check(text.contains("Claim cost: 24 wood 14 scrap 6 food %d coins" % Commands.claim_coins(sim, Vector2i(3, 1))), "the card shows the claim cost with the coins (%s)" % text)
	check(not model["buttons"].is_empty() and bool(model["buttons"][0]["disabled"]), "the claim button waits for the blockers")
	check(str(model["more_lines"][0]) != "" and not text.contains("Far from storage"), "rounded contents first; land inside a ring is not far")
	# Contents are counted from the field nodes and rounded.
	check(SectionCard.rounded(124) == "~120" and SectionCard.rounded(12) == "12", "contents are rounded (~120 wood, 12 exact)")
	var home_line: String = SectionCard.contents_line(sim, Vector2i(0, 1))
	check(home_line.contains("wood") and home_line.contains("regrows"), "a forest section reads like \"~N wood · regrows\" (%s)" % home_line)

## The far flag comes from the workers' walk times, not the straight line.
func _far_flag() -> void:
	var sim := lock_town()
	var ring: float = Hubs.ring_seconds(sim.config)
	check(ring == 30.0, "data: the far line is a 30 s round trip (%s)" % ring)
	var home_trip: float = Hubs.round_trip(sim, Valley.section_center(Vector2i(1, 1)))
	check(home_trip >= 0.0 and home_trip <= ring and not Hubs.section_far(sim, Vector2i(1, 1)), "the HQ section is inside the ring (%.1f s)" % home_trip)
	var corner := Vector2i(4, 4)
	var centre := Valley.section_center(corner)
	var walk: float = Hubs.walk_seconds(sim, centre, Ledger.HQ_ID)
	var straight: float = (centre - Vector3(0, 0, 4)).length() / float(sim.config["workers"]["speed"])
	check(walk == INF or walk >= straight - 0.5, "a walk is never shorter than the straight line (%.1f vs %.1f s)" % [walk, straight])
	check(Hubs.section_far(sim, corner) == (Hubs.round_trip(sim, centre) > ring), "the far flag is the round trip past the ring")
	if walk < INF:
		check(Hubs.section_far(sim, corner), "the far corner of the valley is far from storage (%.1f s round trip)" % (walk * 2.0))
	var shim := Shim.new(sim)
	check(str(SectionCard.model(shim, Vector2i(3, 2), 41.0)["lines"]).contains("Far from storage (41 s): goods will be slow"), "the card says so with the time")

# --- M4-12 ----------------------------------------------------------------------------------------
func _nearest_hub() -> void:
	var sim := lock_town()
	var town = sim.settlement
	var board = sim.job_board
	var ledger = sim.inventory
	town.owned[Vector2i(2, 0)] = true
	for good in ["wood", "scrap", "planks"]:
		ledger.receive_worker(good, 120)
	# A Warehouse in the far corner of the Old yard, and a Camp next to it.
	var depot := place_in(sim, "depot", range(22, 15, -1), range(0, 7))
	check(depot.x >= 0, "fixture: a far Warehouse (%s)" % town.last_result)
	if depot.x < 0:
		return
	var camp := place_in(sim, "camp", range(maxi(16, depot.x - 5), mini(23, depot.x + 5) + 1), range(0, 8))
	check(camp.x >= 0, "fixture: a Camp next to it (%s)" % town.last_result)
	if camp.x < 0:
		return
	var depot_id: String = town.depot_id(depot)
	var camp_id: String = town.holder_id("camp", camp)
	var door: Vector3 = board.holder_point(camp_id)
	check(Hubs.hub_ids(sim) == [Ledger.HQ_ID, depot_id], "HQ and the Warehouse are the hubs; the Camp is not (%s)" % str(Hubs.hub_ids(sim)))
	check(Hubs.walk_seconds(sim, door, depot_id) < Hubs.walk_seconds(sim, door, Ledger.HQ_ID) and Hubs.nearest_hub(sim, door) == depot_id, "the Warehouse is the Camp's nearest hub by walk time (%.1f s vs %.1f s)" % [Hubs.walk_seconds(sim, door, depot_id), Hubs.walk_seconds(sim, door, Ledger.HQ_ID)])
	clear_stock(sim)
	check(ledger.receive_worker("scrap", 6, camp_id) == 6, "fixture: 6 scrap wait in the Camp")
	check(board.transport_jobs().all(func(job): return str(job["from"].get("id", "")) != camp_id), "nobody is sent to empty the Camp")
	check(Hubs.users_of(sim, depot_id)["camps"] == 1 and Hubs.users_line(sim, depot_id).contains("1 Camp"), "the hub card names the buildings that use it (%s)" % Hubs.users_line(sim, depot_id))
	# The Camp stores it by itself, in its nearest hub; nothing is created or lost on the way.
	for i in range(sim.workers.size()):
		sim.apply({"cmd": "faction", "action": "assign", "id": i, "value": "hauler"})
	sim.hero.position = Vector3(-23.4, 0, -23.4)
	var total := goods_total(sim)
	var steps := 0
	while steps < sim.clock.ticks_per_day * 2 and int(ledger.holder_stock(camp_id).get("scrap", 0)) > 0:
		sim.step()
		steps += 1
	for i in range(600):
		sim.step()
	check(int(ledger.holder_stock(depot_id).get("scrap", 0)) == 6 and int(ledger.holder_stock(Ledger.HQ_ID).get("scrap", 0)) == 0, "the scrap arrived at the Warehouse (%d there, %d at HQ)" % [int(ledger.holder_stock(depot_id).get("scrap", 0)), int(ledger.holder_stock(Ledger.HQ_ID).get("scrap", 0))])
	check(goods_total(sim) == total, "conservation: %d goods before, %d after" % [total, goods_total(sim)])
	# The Warehouse full: the next nearest hub takes it.
	ledger.receive_worker("wood", ledger.holder_free(depot_id), depot_id)
	check(ledger.holder_free(depot_id) == 0, "fixture: the Warehouse is full")
	ledger.receive_worker("scrap", 6, camp_id)
	var at_hq: int = int(ledger.holder_stock(Ledger.HQ_ID).get("scrap", 0))
	check(Autostore.bank_camp(sim, camp_id) == 6 and int(ledger.holder_stock(Ledger.HQ_ID).get("scrap", 0)) == at_hq + 6, "with the Warehouse full the Camp's load goes to HQ")
	check(Hubs.drop_target(sim, "planks", door, 1) == Ledger.HQ_ID and board.holder_with_room("planks", door, 1) == Ledger.HQ_ID, "drop-offs fall back the same way")
	ledger._take("wood", 9999)
	check(board.holder_with_room("planks", door, 1) == depot_id, "and return to the nearest hub once it has room")
	# Pick-ups: the nearest hub first.
	check(Hubs.pickup_order(sim, door)[0] == depot_id and Hubs.pickup_order(sim, Vector3(0, 0, 6))[0] == Ledger.HQ_ID, "pick-ups start at the nearest hub")

# --- M5-02 ----------------------------------------------------------------------------------------
## A town with two supplied houses (8 beds, 3 founders) and food above the reserve.
func growth_town() -> SimWorld:
	var sim := lock_town()
	for good in ["wood", "planks", "scrap", "food", "water"]:
		sim.inventory.receive_worker(good, 60)
	var shelter := build_kind(sim, "shelter")
	var a := build_kind(sim, "house")
	var b := build_kind(sim, "house")
	fill_house(sim, shelter)
	fill_house(sim, a)
	fill_house(sim, b)
	sim.housing.refresh()
	return sim

func _growth_daily_limit() -> void:
	var sim := growth_town()
	var h = sim.housing
	var cfg: Dictionary = sim.config["growth"]
	check(int(cfg["per_day"]) == 1 and int(cfg["per_day_engineers"]) == 2, "data: 1 newcomer a day, 2 at Engineers")
	check(Growth.daily_limit(sim) == 1, "Survivors: 1 a day")
	var people: int = sim.faction.living_count()
	var day: int = sim.clock.day_index() + 1
	check(Growth.on_dawn(sim, day) == 1 and sim.faction.living_count() == people + 1, "one newcomer walks in at dawn")
	check(Growth.on_dawn(sim, day) == 0 and not h.try_wanderer(day), "nobody more that day")
	var newest = sim.workers[sim.workers.size() - 1]
	var by_road: bool = newest.position.distance_to(Growth.ROAD_ENTRY) < 0.01 or sim.settlement.worker_path(Growth.ROAD_ENTRY, sim.settlement.HQ).is_empty()
	check(newest.house_id != "" and by_road, "they walk in from the south road into a bed (%s)" % str(newest.position))
	check(Growth.on_dawn(sim, day + 1) == 1, "the next day, one more")
	h.settlement_tier = "engineers"
	check(Growth.daily_limit(sim) == 2 and Growth.on_dawn(sim, day + 2) == 2 and Growth.on_dawn(sim, day + 2) == 0, "Engineers: two a day, no more")
	check(h.arrivals_on_day == 2 and h.last_arrival_day == day + 2, "the day's count is kept (%d on day %d)" % [h.arrivals_on_day, h.last_arrival_day])

func _growth_migrants() -> void:
	var sim := growth_town()
	var h = sim.housing
	var nb = sim.neighbors
	check(int(sim.config["growth"]["migrant_every_days"]["friendly"]) == 4 and int(sim.config["growth"]["migrant_every_days"]["trusted"]) == 2, "data: a migrant every 4 days at Friendly, every 2 at Trusted")
	var village := ""
	for id in nb.order:
		if nb.places.has(id) and not nb.frontier.has(id) and not nb.is_holding(id):
			village = str(id)
			break
	check(village != "", "fixture: a valley village")
	if village == "":
		return
	sim.settlement.revealed[nb.places[village]["section"]] = true
	check(nb.found(village) and Growth.villages(sim).has(village), "fixture: the village is found")
	nb.friendship[village] = 0
	var day: int = sim.clock.day_index() + 1
	check(Growth.migrant_in(sim, village, day) == -1 and Growth.migrant_due(sim, day) == "", "Known: no migrants")
	sim.events.clear()
	Growth.on_dawn(sim, day)
	check(sim.events.filter(func(e): return str(e.get("source", "")) == "migrant").is_empty(), "below Friendly nobody comes from the village")
	nb.friendship[village] = int(nb.friend_cfg().get("friendly", 150))
	check(nb.friend_level(village) == 1 and Growth.migrant_due(sim, day + 1) == village, "Friendly: a migrant is due")
	sim.events.clear()
	check(Growth.on_dawn(sim, day + 1) == 1, "one newcomer that day")
	var came: Array = sim.events.filter(func(e): return str(e.get("type", "")) == "wanderer_arrived")
	check(came.size() == 1 and str(came[0].get("source", "")) == "migrant" and str(came[0].get("village", "")) == village and str(came[0].get("village_name", "")) == str(nb.def(village)["name"]), "it is a migrant, and the event names the village for the toast (%s)" % str(came))
	var newest = sim.workers[sim.workers.size() - 1]
	var post: Vector3 = nb.post(village)
	var from_village: bool = newest.position.distance_to(post) < 0.01 or sim.settlement.worker_path(post, sim.settlement.HQ).is_empty()
	check(from_village and newest.house_id != "", "they walk in from the village's side into a bed")
	check(Growth.migrant_in(sim, village, day + 2) == 3 and Growth.migrant_in(sim, village, day + 5) == 0, "the next one from there is 4 days later")
	nb.friendship[village] = int(nb.friend_cfg().get("trusted", 500))
	check(Growth.migrant_in(sim, village, day + 2) == 1 and Growth.migrant_in(sim, village, day + 3) == 0, "Trusted: every 2 days")

func _growth_beds_and_rescue() -> void:
	var sim := growth_town()
	var h = sim.housing
	# Fill every bed.
	var guard := 0
	while Growth.free_home(h) != "" and guard < 20:
		sim.debug_admit_survivor()
		guard += 1
	var people: int = sim.faction.living_count()
	var day: int = sim.clock.day_index() + 1
	check(Growth.on_dawn(sim, day) == 0 and sim.faction.living_count() == people, "no free bed in a supplied house: nobody arrives")
	# A rescue still joins and waits at HQ (no bed); it counts toward today's limit.
	var risk = sim.risk
	check(risk.sites.size() > 1, "fixture: the stranded survivor's site exists")
	if risk.sites.size() <= 1:
		return
	risk.site_state[1] = "earned"
	var today: int = sim.clock.day_index()
	check(Growth.rescue_allowed(sim), "fixture: nobody arrived today")
	var result: Dictionary = sim.apply({"cmd": "risk", "action": "site_reward", "index": 1})
	var rescued = sim.workers[sim.workers.size() - 1]
	check(bool(result["ok"]) and sim.faction.living_count() == people + 1 and rescued.house_id == "", "a rescue joins without a bed and sleeps at HQ (%s)" % str(result["reason"]))
	check(rescued.position.distance_to(risk.sites[1]) < 0.01 or sim.settlement.worker_path(risk.sites[1], sim.settlement.HQ).is_empty(), "they start where the hero found them and walk home")
	check(h.arrivals_on_day == 1 and h.last_arrival_day == today and not Growth.rescue_allowed(sim), "the rescue used today's newcomer")
	risk.site_state[1] = "earned"
	var refused: Dictionary = sim.apply({"cmd": "risk", "action": "site_reward", "index": 1})
	check(not bool(refused["ok"]) and str(refused["reason"]).contains("tomorrow") and risk.site_state[1] == "earned", "a second rescue the same day waits for tomorrow (%s)" % str(refused["reason"]))

func _growth_goal_lines() -> void:
	var sim := lock_town()
	check(Growth.next_line(sim) == "Next newcomer: needs a free bed in a stocked house", "no house: the goal card names the bed (%s)" % Growth.next_line(sim))
	var town := growth_town()
	check(Growth.next_line(town) == "Next newcomer at dawn: a wanderer", "a supplied free bed and food: a wanderer at dawn (%s)" % Growth.next_line(town))
	var line: String = Growth.sources_line(town)
	check(line.begins_with("Newcomers 1 a day") and line.contains("wanderers") and line.contains("migrant") and (line.contains("rescue") or line.contains("survivor")), "the three sources are named (%s)" % line)
	clear_stock(town)
	check(Growth.next_line(town) == "Next newcomer: needs 1 food above the reserve", "no food above the reserve: says so (%s)" % Growth.next_line(town))

# --- save v33 -------------------------------------------------------------------------------------
func _save_v33(world: World) -> void:
	var cfg := Config.load_data()
	world.sim.housing.migrant_days = {"fixture_village": 3}
	world.sim.housing.arrivals_on_day = 1
	world.sim.housing.last_arrival_day = 2
	var base := Save.capture(world)
	check(base["schema"] == Save.VERSION and Save.VERSION == 36 and Save.LEGACY_VERSIONS.has(35) and Save.LEGACY_VERSIONS.has(34) and Save.LEGACY_VERSIONS.has(33) and Save.LEGACY_VERSIONS.has(30), "schema 36 retains previous save readers")
	check(base["housing"]["arrivals"] == 1 and base["housing"]["migrants"] == {"fixture_village": 3}, "the growth counters are saved (%s)" % str(base["housing"]))
	var back := Save.decode(base.duplicate(true), cfg)
	check(not back.is_empty() and back["data"]["housing"]["migrants"] == {"fixture_village": 3} and back["data"]["housing"]["arrivals"] == 1, "and load back")
	var old := base.duplicate(true)
	old["schema"] = 30
	old["housing"].erase("arrivals")
	old["housing"].erase("migrants")
	var goods_before: Dictionary = old["ledger"].duplicate(true)
	var migrated := Save.decode(old, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION, "a v30 save migrates")
	if not migrated.is_empty():
		check(migrated["data"]["housing"]["arrivals"] == 1 and migrated["data"]["housing"]["migrants"].is_empty(), "its last arrival day counts one arrival; no migrants yet (%s)" % str(migrated["data"]["housing"]))
		check(migrated["data"]["ledger"] == goods_before, "no goods change in the migration")
	var none := base.duplicate(true)
	none["schema"] = 30
	none["housing"]["last_arrival"] = -1
	var m2 := Save.decode(none, cfg)
	check(not m2.is_empty() and m2["data"]["housing"]["arrivals"] == 0, "a v30 save with nobody arrived yet counts none")
	var bad := base.duplicate(true)
	bad["housing"].erase("arrivals")
	check(Save.decode(bad, cfg).is_empty(), "a v33 save without the growth counters is refused")
	var bad2 := base.duplicate(true)
	bad2["housing"]["migrants"] = {"fixture_village": "x"}
	check(Save.decode(bad2, cfg).is_empty(), "a bad migrant day is refused")

func _paid_hire() -> void:
	var sim := growth_town()
	var day := sim.clock.day_index()
	check(Growth.on_dawn(sim, day) == 1, "fixture uses today's natural arrival")
	var before := sim.inventory.available("food")
	var people := sim.workers.size()
	var hired: Dictionary = sim.apply({"cmd":"faction","action":"recruit"})
	check(hired.ok and sim.inventory.available("food") == before-4, "hire costs four surplus food even after dawn")
	check(sim.workers.size() == people+1 and sim.workers.back().house_id != "" and sim.housing.arrivals_on_day == 1, "a hire has a supplied bed outside the daily limit")
	sim.inventory._take("food",sim.inventory.available("food"))
	var stock := sim.inventory.stock_total()
	check(not sim.apply({"cmd":"faction","action":"recruit"}).ok and sim.workers.size() == people+1 and sim.inventory.stock_total()==stock, "a hire cannot spend the reserve or create a worker on failure")
