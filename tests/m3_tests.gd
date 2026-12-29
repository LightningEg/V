extends SceneTree
const Build = preload("res://tests/build_helper.gd")
## Phase 2 M3: houses and beds, household supplies (no hunger), tiers, wanderers and identity.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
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
func make(seed_value: int = 401) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.storage_capacity = 400
	# Phase 2.5 WO-12: farm and smelter blueprints come from caravans; the fixture grants them as a purchase would.
	sim.settlement.grant_blueprint("smelter")
	sim.settlement.grant_blueprint("farm")
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	return sim
func stock(sim: SimWorld, goods: Dictionary) -> void:
	for good in goods:
		sim.inventory.receive_worker(good, int(goods[good]))
func spot(sim: SimWorld, kind: String, section: Vector2i = Vector2i(1, 1)) -> Vector2i:
	for x in range(section.x * 8, section.x * 8 + 8):
		for y in range(preload("res://scripts/core/valley.gd").first_cell(section).y, preload("res://scripts/core/valley.gd").first_cell(section).y + 9):
			for rotated in [false, true]:
				if sim.settlement.preview(kind, Vector2i(x, y), rotated, [])["ok"]:
					return Vector2i(x, y)
	return Vector2i(-1, -1)
func build(sim: SimWorld, kind: String) -> String:
	var anchor := spot(sim, kind)
	if anchor.x < 0 or not sim.settlement.place(kind, anchor, false, []):
		printerr("fixture: cannot build ", kind, " ", sim.settlement.last_result)
		return ""
	sim.sync_stations()
	sim.housing.refresh()
	return "%s_%d_%d" % [kind, anchor.x, anchor.y]
func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
func run_days(sim: SimWorld, days: float) -> void:
	run(sim, int(float(sim.clock.ticks_per_day) * days))
func assign(sim: SimWorld, id: int, role: String) -> void:
	sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": role, "quantity": 1})
## Every unit of a good in the settlement, wherever it is (houses count, used supplies too).
func everywhere(sim: SimWorld, good: String) -> int:
	var total: int = sim.inventory.stock_snapshot()[good] + sim.inventory.cargo_snapshot()[good]
	for w in sim.workers:
		total += w.cargo if w.cargo_kind == good else 0
	for id in sim.housing.house_ids():
		total += sim.housing.supply_count(id, good) + int(sim.housing.state_of(id)["consumed"].get(good, 0))
	for id in sim.station_ids():
		total += int(sim.stations[id].input.get(good, 0)) + int(sim.stations[id].output.get(good, 0))
	return total + int(sim.construction_consumed.get(good, 0))
func fill(sim: SimWorld, id: String, goods: Dictionary = {}) -> void:
	var building: Dictionary = sim.housing.building_of(id)
	var need: Dictionary = sim.housing.daily_need(building) if goods.is_empty() else goods
	for good in need:
		sim.housing.accept(id, good, sim.housing.buffer_cap(building, good))
func _run() -> void:
	var cfg := Config.load_data()
	check(Config.validate(cfg).is_empty() and not cfg["workers"].has("population_max"), "balance validates and has no population cap (M0-03, owner rule change: the cap of 12 is removed)")

	# --- Beds, population cap, shelter and house capacity.
	var sim := make()
	stock(sim, {"wood": 60, "planks": 60, "scrap": 30, "tools": 6, "metal": 6})
	var shelter := build(sim, "shelter")
	var house := build(sim, "house")
	var h = sim.housing
	check(h.total_beds() == 6 and h.population_cap() == 8, "a shelter (2 beds) and a house (4 beds) give 6 beds; the cap is beds + 2 = 8")
	check(h.residents_of(shelter).size() == 2 and h.residents_of(house).size() == 1 and sim.workers[0].house_id == shelter and sim.workers[2].house_id == house, "the three founders take beds in house order, lowest id first")
	var beds_before := {}
	for w in sim.workers:
		beds_before[w.recruit_id] = w.house_id
	h.assign_beds()
	var stable := true
	for w in sim.workers:
		stable = stable and beds_before[w.recruit_id] == w.house_id
	check(stable, "bed assignment is stable: nobody is shuffled around")
	check(sim.debug_admit_survivor() == 3 and sim.workers[3].house_id == house, "a new person takes the first free bed")

	# --- Supplies: daily use conserves goods; no hunger anywhere.
	var day_ticks: int = sim.clock.ticks_per_day
	h.accept(shelter, "food", 4)
	Build.stand_by(sim, [0, 1, 2, 3])
	var food_before := everywhere(sim, "food")
	check(h.supplied(shelter) and not h.supplied(house), "a house is supplied when its buffer holds a full day of every needed good")
	check(h.accept(shelter, "food", 99) == 0 and h.accept(shelter, "scrap", 5) == 0, "the buffer is bounded and takes only goods the house needs")
	run(sim, day_ticks)
	check(h.supply_count(shelter, "food") == 2 and int(h.state_of(shelter)["consumed"]["food"]) == 2, "a day boundary uses exactly one day of supplies (2 food) from a supplied shelter")
	check(everywhere(sim, "food") == food_before, "supply use conserves goods: nothing vanishes (storage + buffers + consumed stay equal)")
	check(int(h.state_of(house)["missed_days"]) == 1 and h.supply_total(house) == 0, "an unsupplied house uses nothing and records the missed day")
	run(sim, day_ticks)
	run(sim, day_ticks)
	check(h.supply_count(shelter, "food") == 0 and int(h.state_of(shelter)["consumed"]["food"]) == 4, "an emptied buffer simply stays empty: no penalty beyond the missing status")
	# No hunger: the same settlement with a supplied house and an unsupplied house produces
	# exactly the same, to the unit (food is a household supply, never a work penalty).
	var supplied_world := make(401)
	var unsupplied_world := make(401)
	for pair in [supplied_world, unsupplied_world]:
		stock(pair, {"wood": 40, "planks": 20, "food": 30})
		build(pair, "shelter")
		for kind in ["wood", "scrap", "food"]:
			pair.faction.set_target(kind, 300)
		for id in [0, 1, 2]:
			assign(pair, id, ["wood", "scrap", "food"][id])
	for day in range(3):
		fill(supplied_world, supplied_world.housing.house_ids()[0])
		run(supplied_world, supplied_world.clock.ticks_per_day)
		run(unsupplied_world, unsupplied_world.clock.ticks_per_day)
	var same := int(supplied_world.housing.state_of(supplied_world.housing.house_ids()[0])["consumed"].get("food", 0)) > 0 and int(unsupplied_world.housing.state_of(unsupplied_world.housing.house_ids()[0])["missed_days"]) == 3
	for i in range(3):
		same = same and supplied_world.workers[i].produced == unsupplied_world.workers[i].produced and supplied_world.workers[i].produced > 0
	check(same, "no hunger: three days with an unsupplied house vs a supplied one change nobody's production (%d / %d / %d units)" % [unsupplied_world.workers[0].produced, unsupplied_world.workers[1].produced, unsupplied_world.workers[2].produced])

	# --- Transporters and the hero fill the buffer through normal requests.
	var carry := make()
	stock(carry, {"wood": 20, "food": 20})
	var carry_house := build(carry, "shelter")
	assign(carry, 0, "transporter")
	run(carry, 1000)
	check(carry.housing.supply_count(carry_house, "food") == carry.housing.buffer_cap(carry.housing.building_of(carry_house), "food"), "a transporter fills the house's supply buffer on its own (%d food)" % carry.housing.supply_count(carry_house, "food"))
	var requests := carry.job_board.transport_jobs()
	check(requests.all(func(j): return j["to"]["type"] != "house"), "a full buffer opens no further requests")
	var hero_sim := make()
	stock(hero_sim, {"wood": 20})
	var hero_house := build(hero_sim, "shelter")
	var door: Vector3 = hero_sim.housing.building_of(hero_house)["access"]
	hero_sim.inventory.accept_cargo({"food": 4})
	hero_sim.hero.teleport(Vector3(door.x, 0.8, door.z))
	run(hero_sim, 5)
	check(hero_sim.housing.supply_count(hero_house, "food") == 4 and hero_sim.inventory.cargo_snapshot()["food"] == 0, "the hero walking in with goods supplies a house by standing at its door")

	# --- Tiers: promotion per house, settlement milestones, pause without supplies.
	var tiers := make(402)
	stock(tiers, {"wood": 80, "planks": 120, "scrap": 60, "tools": 10, "metal": 10, "water": 60, "medicine": 10})
	var houses: Array = []
	for i in range(3):
		houses.append(build(tiers, "house"))
	check(houses.all(func(x): return x != "") and tiers.housing.total_beds() == 12, "three houses give twelve beds")
	for i in range(3):
		tiers.debug_admit_survivor()
	check(tiers.workers.size() == 6 and tiers.housing.settlement_tier == "survivors", "six people, but no supplies yet: still Survivors")
	tiers.housing.refresh()
	check(tiers.workers.all(func(w): return w.tier == "survivors" and w.earned_tier == "survivors"), "an unsupplied house never promotes anyone")
	for id in houses:
		fill(tiers, id)
	tiers.housing.refresh()
	check(tiers.housing.settlement_tier == "settlers" and tiers.workers.all(func(w): return w.tier == "settlers"), "6 people in supplied L1 houses make the settlement Settlers, and its residents are promoted")
	# The kiln is a start building since the economy audit (fuel heats Survivors' shelters in the
	# first winter, GDD 11.2). PD-20 (owner, 2026-12-08): lamp posts are retired, so they are no
	# longer the Settlers unlock this test used to check; the retired kind can never be placed.
	var lamp_at := spot(tiers, "lamp_post")
	check(not tiers.settlement.preview("lamp_post", lamp_at if lamp_at.x >= 0 else Vector2i(9, 9), false, [])["ok"], "PD-20: Settlers can no longer place a lamp post (retired)")
	var locked := make(403)
	var lamp_try: Dictionary = locked.settlement.preview("lamp_post", Vector2i(9, 9), false, [])
	check(not lamp_try["ok"] and str(lamp_try["reason"]).contains("retired"), "PD-20: a lamp post is refused as retired, not as locked")
	check(locked.settlement.preview("kiln", spot(locked, "kiln"), false, [])["ok"], "a Survivors settlement can place a kiln (first-winter fuel)")
	# Pause: take the supplies away, nothing is lost but the status.
	var paused_house: String = houses[0]
	var resident_ids: Array = tiers.housing.residents_of(paused_house)
	tiers.housing.state_of(paused_house)["supplies"] = {}
	tiers.housing.refresh()
	var paused_ok := true
	for id in resident_ids:
		paused_ok = paused_ok and tiers.workers[id].tier == "settlers" and tiers.workers[id].earned_tier == "settlers"
	# PD-19 (owner decision 2026-12-08): a shortage stops growth only; nobody's tier drops.
	check(paused_ok and not tiers.housing.supplied(paused_house), "missing supplies keep the residents' tier (PD-19: growth stops, tier stays)")
	var smelter_spot := spot(tiers, "smelter")
	tiers.settlement.place("smelter", smelter_spot, false, [])
	tiers.sync_stations()
	var smelter = tiers.stations["smelter_%d_%d" % [smelter_spot.x, smelter_spot.y]]
	check(smelter.eligible(tiers.workers[resident_ids[0]].tier), "a Settler in a house short of supplies can still run a Settlers station (fixing shortages stays possible)")
	fill(tiers, paused_house)
	tiers.housing.refresh()
	check(tiers.workers[resident_ids[0]].tier == "settlers", "resupplied: the tier status resumes")
	# Engineers need ten housed people, the workshop blueprint and a supplied L2 house.
	for i in range(4):
		tiers.debug_admit_survivor()
	tiers.housing.refresh()
	check(tiers.housing.settlement_tier == "settlers" and tiers.workers.size() == 10, "ten people but no L2 house: still Settlers")
	var second: Dictionary = tiers.housing.building_of(houses[1])
	second["level"] = 2
	tiers.housing.assign_beds()
	tiers.housing.refresh()
	check(tiers.housing.settlement_tier == "settlers", "an L2 house without its tools and medicine is not supplied: no Engineers")
	fill(tiers, houses[1])
	tiers.housing.refresh()
	check(tiers.housing.settlement_tier == "engineers", "10 housed Settlers + the workshop blueprint + a supplied L2 house reach Engineers")
	check(tiers.workers[tiers.housing.residents_of(houses[1])[0]].tier == "engineers" and tiers.workers[tiers.housing.residents_of(houses[0])[0]].tier == "settlers", "promotion is per house: only the L2 house's residents become Engineers")
	var no_blueprint := make(404)
	no_blueprint.settlement.blueprints.erase("workshop")
	check(not no_blueprint.settlement.blueprints.has("workshop") and no_blueprint.housing.settlement_tier == "survivors", "the Engineers milestone needs the workshop blueprint (fixture sanity)")
	check(tiers.housing.settlement_tier != "pioneers", "no Pioneers without a House of level 3 that enjoys components")

	# --- Wanderers: at most one a day, free bed + supplies + food, cap beds + 2.
	var w1 := make(405)
	stock(w1, {"wood": 60, "planks": 60, "food": 20})
	var home := build(w1, "house")
	var people_before: int = w1.faction.living_count()
	run_days(w1, 2.2)
	check(w1.faction.living_count() == people_before and w1.housing.wanderers_total == 0, "no wanderer comes to an unsupplied house")
	fill(w1, home)
	# With the store full, the wanderer follows the home route while Unassigned.
	w1.inventory.storage_capacity = w1.inventory.stock_total()
	var arrivals_before: int = w1.housing.wanderers_total
	run_days(w1, 1.1)
	check(w1.housing.wanderers_total == arrivals_before + 1 and w1.faction.living_count() == people_before + 1, "a supplied house with a free bed attracts one wanderer on the next day")
	check(w1.housing.free_beds(home) >= 0 and w1.workers[3].house_id == home, "the wanderer is given that bed")
	check(w1.workers[3].survivor_trait != "" and w1.workers[3].person_name != "" and w1.workers[0].survivor_trait == "", "wanderers arrive with a name and one trait; the founders keep the tuned opening (no trait)")
	var entered_at: Vector3 = w1.workers[3].position
	check(entered_at.z > 10.0 or entered_at.distance_to(w1.workers[3].home) < 0.5, "a wanderer appears at the end of the road")
	run(w1, 1500)
	check(w1.workers[3].position.distance_to(w1.workers[3].home) < 1.0, "and walks in to their home")
	var per_day := true
	var seen: Array = []
	var cap_world := make(406)
	stock(cap_world, {"wood": 80, "planks": 120, "food": 60, "water": 60})
	for i in range(3):
		build(cap_world, "house")
	for hid in cap_world.housing.house_ids():
		fill(cap_world, hid)
	var last_count: int = cap_world.faction.living_count()
	for day in range(12):
		run(cap_world, cap_world.clock.ticks_per_day)
		for hid in cap_world.housing.house_ids():
			fill(cap_world, hid)
		var arrived: int = cap_world.faction.living_count() - last_count
		per_day = per_day and arrived <= 1
		last_count = cap_world.faction.living_count()
		seen.append(arrived)
	check(per_day and cap_world.faction.living_count() <= cap_world.housing.population_cap(), "never more than one a day, and the population stops at beds + 2 (%d of %d)" % [cap_world.faction.living_count(), cap_world.housing.population_cap()])
	var free_left := 0
	for hid in cap_world.housing.house_ids():
		free_left += cap_world.housing.free_beds(hid)
	check(free_left == 0 and cap_world.faction.living_count() >= cap_world.housing.total_beds(), "arrivals stop exactly when every bed is taken (M0-03 removed the cap of 12; %d people, %d beds)" % [cap_world.faction.living_count(), cap_world.housing.total_beds()])
	var no_food := make(407)
	stock(no_food, {"wood": 60, "planks": 60})
	var empty_house := build(no_food, "shelter")
	fill(no_food, empty_house)
	no_food.inventory.discard_surplus("food", "stock", 99)
	run_days(no_food, 2.2)
	check(no_food.housing.wanderers_total == 0, "no wanderers without food in storage")

	# --- Identity and traits.
	var ident := make(408)
	var strong = ident.workers[0]
	var cap_before: int = strong.cap
	strong.survivor_trait = "strong"
	ident.housing.apply_traits(strong)
	check(strong.cap == cap_before + 4, "Strong: +4 carrying")
	var quick = ident.workers[1]
	var speed_before: float = quick.speed
	quick.survivor_trait = "quick"
	ident.housing.apply_traits(quick)
	check(is_equal_approx(quick.speed, speed_before * 1.1), "Quick: +10% move speed")
	var handy = ident.workers[2]
	handy.survivor_trait = "handy"
	check(is_equal_approx(ident.housing.work_bonus(handy, "build"), 1.1) and is_equal_approx(ident.housing.work_bonus(handy, "operate"), 1.1) and is_equal_approx(ident.housing.work_bonus(handy, "gather"), 1.0), "Handy: +10% build and operate only")
	handy.survivor_trait = "green_thumb"
	check(is_equal_approx(ident.housing.work_bonus(handy, "operate", "farm"), 1.15) and is_equal_approx(ident.housing.work_bonus(handy, "operate", "herb_garden"), 1.15) and is_equal_approx(ident.housing.work_bonus(handy, "operate", "sawmill"), 1.0), "Green thumb: +15% at farms and herb gardens")
	handy.survivor_trait = ""
	check(not ident.housing.specialist(handy, "build") and ident.housing.work_bonus(handy, "build") == 1.0, "no specialist bonus before 200 actions")
	handy.actions["build"] = 199
	ident.housing.count_action(handy, "build")
	check(ident.housing.specialist(handy, "build") and is_equal_approx(ident.housing.work_bonus(handy, "build"), 1.1) and ident.housing.work_bonus(handy, "gather") == 1.0, "specialist: +10% in the role after 200 actions, and only in that role")
	var bench := make(409)
	bench.faction.set_target("wood", 300)
	var gatherer = bench.workers[0]
	assign(bench, 0, "wood")
	run(bench, 3000)
	check(int(gatherer.actions.get("gather", 0)) == gatherer.produced and gatherer.produced > 0, "gathering counts work actions (%d)" % gatherer.produced)
	var fast := make(410)
	var slow := make(410)
	fast.workers[0].actions["gather"] = 200
	for pair in [fast, slow]:
		# Measure the gather bonus, not walking: deep starting trees and no scattered ones (Phase 3).
		for id in pair.fields.order.duplicate():
			if str(id) in ["wood_0", "wood_1", "wood_2"]:
				pair.fields.nodes[id]["units"] = 900
				pair.fields.nodes[id]["max"] = 900
			elif pair.fields.nodes[id]["kind"] == "wood":
				pair.fields._remove(id)
		pair.fields._sync_blocking()
		pair.faction.set_target("wood", 300)
		assign(pair, 0, "wood")
		run(pair, 3000)
	check(fast.workers[0].produced > slow.workers[0].produced, "a gather specialist really produces more (%d vs %d units)" % [fast.workers[0].produced, slow.workers[0].produced])
	var names := {}
	var variety := make(411)
	for i in range(6):
		variety.debug_admit_survivor()
	for w in variety.workers:
		names[w.person_name] = true
	check(names.size() >= 4, "survivors get varied names (%d distinct of %d)" % [names.size(), variety.workers.size()])
	var again := make(411)
	for i in range(6):
		again.debug_admit_survivor()
	check(variety.state_digest() == again.state_digest(), "identity is deterministic from the seed")

	# --- Demolishing a house gives its supplies back and frees its residents.
	var demo := make()
	stock(demo, {"wood": 30})
	var demo_house := build(demo, "shelter")
	demo.housing.accept(demo_house, "food", 4)
	var food_total := everywhere(demo, "food")
	var anchor: Vector2i = demo.housing.building_of(demo_house)["anchor"]
	check(demo.apply({"cmd": "strategy", "action": "demolish", "id": "", "cell": anchor})["ok"], "a house can be demolished")
	check(demo.housing.house_ids().is_empty() and everywhere(demo, "food") == food_total and demo.workers.all(func(w): return w.house_id == ""), "its supplies return to storage and nobody keeps a bed there")

	# --- Save and load: houses, supplies, tiers, identity, mid-day.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.inventory.receive_worker("wood", 24)
	world.inventory.receive_worker("planks", 10)
	world.inventory.receive_worker("food", 10)
	var w_house := build(world.sim, "shelter")
	world.sim.housing.accept(w_house, "food", 4)
	world._rebuild_buildings()
	world._refresh_house_icons()
	var group: Node = world.building_root.get_node(w_house)
	check(group.get_node("SupplyIcon") != null and not group.get_node("SupplyIcon").visible, "a supplied house shows no missing-supplies icon")
	world.sim.housing.state_of(w_house)["supplies"] = {}
	world._refresh_house_icons()
	check(group.get_node("SupplyIcon").visible and group.get_node("SupplyIcon").texture != null, "an unsupplied house with residents shows the missing-supplies icon")
	world.sim.housing.accept(w_house, "food", 4)
	world.debug_admit_survivor()
	world.sim.workers[3].actions["gather"] = 7
	for i in range(1700):
		world.sim.step()
	var path := "user://m3-regression.dat"
	Save.clear(path)
	check(world.save_checkpoint(path), "checkpoint with a supplied house, a wanderer-style survivor and a day in")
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
	check(restored.sim.state_digest() == world.sim.state_digest(), "restored state digest equals the saved state")
	check(restored.sim.housing.supply_count(w_house, "food") == world.sim.housing.supply_count(w_house, "food") and restored.sim.workers[3].actions == world.sim.workers[3].actions and restored.sim.workers[3].person_name == world.sim.workers[3].person_name, "supplies, actions and names survive the save")
	for i in range(1500):
		world.sim.step()
		restored.sim.step()
	check(world.sim.state_digest() == restored.sim.state_digest(), "save -> load -> continue across a day boundary equals an uninterrupted run")
	var data := Save.capture(world)
	var bad := data.duplicate(true)
	bad["housing"]["tier"] = "emperor"
	check(Save.decode(bad, cfg).is_empty(), "an unknown settlement tier is rejected")
	bad = data.duplicate(true)
	bad["housing"]["houses"]["shelter_99_99"] = {"supplies": {}, "consumed": {}, "missed_days": 0}
	check(Save.decode(bad, cfg).is_empty(), "housing data for a house that does not exist is rejected")
	bad = data.duplicate(true)
	var house_key: String = bad["housing"]["houses"].keys()[0]
	bad["housing"]["houses"][house_key]["supplies"]["food"] = -3
	check(Save.decode(bad, cfg).is_empty(), "negative supplies are rejected")
	bad = data.duplicate(true)
	bad["workers"][3]["trait"] = "telepathy"
	check(Save.decode(bad, cfg).is_empty(), "an unknown trait is rejected")
	var v9 := data.duplicate(true)
	v9["schema"] = 9
	v9.erase("housing")
	for record in v9["workers"]:
		for key in ["earned", "house", "name", "trait", "actions"]:
			record.erase(key)
	var migrated := Save.decode(v9, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION and migrated["data"]["housing"]["tier"] == "survivors", "a v9 save migrates: empty supply buffers, Survivors, anonymous people")
	for item in [world, restored]:
		item.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("M3 houses, tiers, wanderers: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
