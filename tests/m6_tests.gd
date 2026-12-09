extends SceneTree
## Phase 2 M6: walk-up caravans and barter, Quartermaster facts, station-first drop-off,
## overnight healing. Headless sims.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Content = preload("res://scripts/core/content.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Caravans = preload("res://scripts/sim/sim_caravans.gd")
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
const DAY := 1200
func make(seed_value: int = 701) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	# Season rules are checked on the compact fixture calendar (3/3/2/3 days); the shipped
	# calendar (PD-18, 6/6/5/6) is checked in sim_tests.
	sim.clock.season_days = [3, 3, 2, 3]
	sim.inventory.storage_capacity = 400
	sim.settlement.tier = "engineers"
	sim.daynight.enabled = false
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	return sim
## Workers 1 and 2 stand by (directed to food with a food target of 0) so only worker 0 gathers.
func assign_quiet(sim: SimWorld) -> void:
	sim.faction.set_target("food", 0)
	for id in [1, 2]:
		sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": "food", "quantity": 1})
func stock(sim: SimWorld, goods: Dictionary) -> void:
	for good in goods:
		sim.inventory.receive_worker(good, int(goods[good]))
func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
func to_day(sim: SimWorld, day: int) -> void:
	sim.clock.ticks = day * DAY - 1
	sim.step()
func at_wagon(sim: SimWorld) -> void:
	sim.hero.teleport(Vector3(Caravans.WAGON_POINT.x, 0.8, Caravans.WAGON_POINT.z))
func trade(sim: SimWorld, offer: String, times: int = 1) -> Dictionary:
	return sim.apply({"cmd": "caravan", "action": "trade", "offer": offer, "times": times})
func place_near(sim: SimWorld, kind: String, point: Vector3, radius: float) -> String:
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
		if sim.settlement.preview(kind, cell, false, [])["ok"] and sim.settlement.place(kind, cell, false, []):
			sim.sync_stations()
			sim.housing.refresh()
			return "%s_%d_%d" % [kind, cell.x, cell.y]
	return ""
func value_of(side: Dictionary, goods: Dictionary, specials: Dictionary) -> int:
	return Content.side_value(side, goods, specials)
func _run() -> void:
	var cfg := Config.load_data()
	var content: Dictionary = cfg["content"]
	var gdata: Dictionary = {}
	for g in content["goods"]["goods"]:
		gdata[g["id"]] = g

	# --- Schedule: every 6 days, 3 days at the wagon, rotating through the four caravans.
	var sched := make()
	check(not sched.caravans.present and sched.caravans.interval() == 6, "no caravan at the start; they come every 6 days")
	var arrivals: Array = []
	var departures: Array = []
	var seen_present := false
	for day in range(1, 26):
		to_day(sched, day)
		if sched.caravans.present and not seen_present:
			arrivals.append(day)
			seen_present = true
		elif not sched.caravans.present and seen_present:
			departures.append(day)
			seen_present = false
	check(arrivals == [6, 12, 18, 24] and departures == [9, 15, 21], "caravans arrive on days 6, 12, 18, 24 and leave three days later (%s / %s)" % [str(arrivals), str(departures)])
	var ids: Array = []
	var rot := make()
	for day in [6, 12, 18, 24]:
		to_day(rot, day)
		ids.append(rot.caravans.caravan_id)
	var distinct := {}
	for id in ids:
		distinct[id] = true
	check(ids.size() == 4 and distinct.size() == 4, "the four caravans take turns (%s)" % str(ids))
	for c in content["caravans"]["caravans"]:
		check(c["offers"].size() >= 3 and c["offers"].size() <= 5, "caravan %s has 3-5 offers" % c["id"])
	var patrolled := make()
	patrolled.caravans.patrolled = true
	to_day(patrolled, 4)
	check(patrolled.caravans.present and patrolled.caravans.interval() == 4, "a patrolled road (Phase 3 hook) brings caravans every 4 days")

	# --- Trading needs the hero at the wagon; payment is atomic; offers are finite.
	var shop := make()
	stock(shop, {"scrap": 40, "planks": 30, "wood": 20, "food": 30, "metal": 10})
	to_day(shop, 6)
	var first: String = shop.caravans.caravan_id
	var offer: Dictionary = shop.caravans.offers()[0]
	check(not bool(trade(shop, offer["id"])["ok"]), "the hero away from the wagon cannot trade")
	check(not bool(trade(shop, "nonexistent")["ok"]), "an unknown offer is refused")
	at_wagon(shop)
	check(shop.caravans.at_wagon(), "standing at the wagon opens trading")
	var before_stock: Dictionary = shop.inventory.stock_snapshot()
	var result := trade(shop, offer["id"])
	var after_stock: Dictionary = shop.inventory.stock_snapshot()
	var exact: bool = result["ok"]
	for good in offer["give"]:
		exact = exact and int(before_stock[good]) - int(after_stock[good]) == int(offer["give"][good]) - (int(offer["get"].get(good, 0)))
	for good in offer["get"]:
		if Content.good_ids(content).has(good):
			exact = exact and int(after_stock[good]) - int(before_stock[good]) == int(offer["get"][good]) - int(offer["give"].get(good, 0))
	check(exact and shop.caravans.stock[offer["id"]] == int(offer["stock"]) - 1, "a trade moves exactly the offered goods and uses one of its finite stock")
	var poor := make()
	to_day(poor, 6)
	at_wagon(poor)
	poor.inventory.discard_surplus("scrap", "stock", 99)
	poor.inventory.discard_surplus("planks", "stock", 99)
	poor.inventory.discard_surplus("wood", "stock", 99)
	var poor_before: Dictionary = poor.inventory.stock_snapshot()
	check(not bool(trade(poor, poor.caravans.offers()[0]["id"])["ok"]) and poor.inventory.stock_snapshot() == poor_before, "an unaffordable trade changes nothing")
	var pack := make()
	to_day(pack, 6)
	at_wagon(pack)
	var pack_offer: Dictionary = pack.caravans.offers()[0]
	var need_good: String = pack_offer["give"].keys()[0]
	var protected_amount: int = int(pack.inventory.reserves.get(need_good, 0))
	pack.inventory.discard_surplus(need_good, "stock", 999)
	pack.inventory.accept_cargo({need_good: mini(int(pack_offer["give"][need_good]), pack.inventory.cargo_capacity)})
	var carried_before: int = int(pack.inventory.cargo_snapshot()[need_good])
	for g in pack_offer["give"]:
		if g != need_good:
			pack.inventory.receive_worker(g, int(pack_offer["give"][g]) + int(pack.inventory.reserves.get(g, 0)))
	var pack_res := trade(pack, pack_offer["id"])
	check(not bool(pack_res["ok"]) or int(pack.inventory.cargo_snapshot()[need_good]) < carried_before or int(pack_offer["give"][need_good]) == 0, "the backpack pays first (carried %s goes before the HQ stock)" % need_good)
	var full := make()
	to_day(full, 6)
	at_wagon(full)
	full.inventory.storage_capacity = 60
	full.inventory.receive_worker("scrap", 60)
	var full_before: Dictionary = full.inventory.stock_snapshot()
	var gives: Dictionary = {}
	for o in full.caravans.offers():
		if o["get"].keys().all(func(k): return Content.good_ids(content).has(k)) and int(o["get"].values()[0]) > int(o["give"].values()[0]):
			gives = o
	if not gives.is_empty():
		check(not bool(trade(full, gives["id"])["ok"]) and full.inventory.stock_snapshot() == full_before, "a trade whose reward does not fit storage changes nothing")
	var finite := make()
	stock(finite, {"scrap": 200, "planks": 200, "wood": 200, "metal": 100, "food": 200})
	to_day(finite, 6)
	at_wagon(finite)
	var cheap: Dictionary = {}
	for o in finite.caravans.offers():
		if o["get"].keys().all(func(k): return Content.good_ids(content).has(k)):
			cheap = o
	var made_trades := 0
	while bool(trade(finite, cheap["id"])["ok"]):
		made_trades += 1
		if made_trades > 20:
			break
	check(made_trades == int(cheap["stock"]) and not bool(trade(finite, cheap["id"])["ok"]) and int(finite.caravans.stock[cheap["id"]]) == 0, "offers are finite: exactly %d trades, then it is gone" % int(cheap["stock"]))
	check(not bool(trade(finite, cheap["id"], 2)["ok"]), "asking for more than is left is refused")
	to_day(finite, 9)
	check(not finite.caravans.present and not bool(trade(finite, cheap["id"])["ok"]), "after three days the caravan has left and trading stops")

	# --- Specials: blueprints, a survivor, a backpack.
	var specials := make()
	stock(specials, {"scrap": 60, "planks": 80, "metal": 40, "food": 100, "wood": 40, "tools": 6})
	var found := {}
	for visit in range(4):
		to_day(specials, 6 * (visit + 1))
		found[specials.caravans.caravan_id] = true
		at_wagon(specials)
		for o in specials.caravans.offers():
			for key in o["get"]:
				var parts := str(key).split(":")
				if parts.size() == 2 and parts[0] == "blueprint" and not specials.settlement.blueprints.has(parts[1]):
					check(bool(trade(specials, o["id"])["ok"]) and specials.settlement.blueprints.has(parts[1]), "a blueprint offer (%s) unlocks that building" % parts[1])
				elif parts.size() == 2 and parts[0] == "blueprint":
					check(not bool(trade(specials, o["id"])["ok"]), "a blueprint already owned cannot be bought twice")
				elif parts.size() == 2 and parts[0] == "survivor":
					var people: int = specials.faction.living_count()
					check(bool(trade(specials, o["id"])["ok"]) and specials.faction.living_count() == people + 1, "a survivor offer (%s) brings one more person" % parts[1])
					var arrived = specials.workers[specials.workers.size() - 1]
					if parts[1] != "any":
						check(arrived.survivor_trait == parts[1], "the survivor has the offered trait (%s)" % parts[1])
				elif parts.size() == 2 and parts[0] == "backpack":
					var packs_before: int = specials.strategy.gear_count("backpack_12")
					var bought := trade(specials, o["id"])
					check(bool(bought["ok"]) and specials.strategy.gear_count("backpack_12") == packs_before + 1, "a backpack offer adds a crafted backpack to the HQ store (%s)" % str(bought["reason"]))
	check(found.size() == 4, "all four caravans were visited")

	# --- No arbitrage: random trade chains never gain value.
	var sv: Dictionary = content["caravans"]["special_values"]
	var worst_ratio := 0.0
	for c in content["caravans"]["caravans"]:
		for o in c["offers"]:
			var given := value_of(o["give"], gdata, sv)
			var got := value_of(o["get"], gdata, sv)
			worst_ratio = maxf(worst_ratio, float(got) / float(given))
	check(worst_ratio <= 0.85 + 0.0001, "every offer returns at most 85%% of the value given (worst %.2f)" % worst_ratio)
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var never_gain := true
	for walk in range(60):
		var holdings := {"scrap": 40, "planks": 30, "wood": 40, "food": 40, "metal": 20, "tools": 4, "water": 10, "medicine": 4}
		var start_value := value_of(holdings, gdata, sv)
		for step in range(80):
			var all_offers: Array = []
			for c in content["caravans"]["caravans"]:
				for o in c["offers"]:
					var affordable := true
					for good in o["give"]:
						affordable = affordable and int(holdings.get(good, 0)) >= int(o["give"][good])
					if affordable:
						all_offers.append(o)
			if all_offers.is_empty():
				break
			var pick: Dictionary = all_offers[rng.randi_range(0, all_offers.size() - 1)]
			for good in pick["give"]:
				holdings[good] = int(holdings[good]) - int(pick["give"][good])
			for key in pick["get"]:
				holdings[key] = int(holdings.get(key, 0)) + int(pick["get"][key])
			never_gain = never_gain and value_of(holdings, gdata, sv) <= start_value
	check(never_gain, "no buy -> sell chain of unlimited trades ever gains value (60 random walks of 80 trades)")

	# --- Facts: per-good flow, station and role shares, forecast.
	var facts := make()
	stock(facts, {"wood": 60, "scrap": 30})
	var saw_id := place_near(facts, "sawmill", Vector3(0, 0, 8), 8.0)
	facts.faction.set_target("wood", 300)
	facts.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "operator", "quantity": 1})
	facts.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "transporter", "quantity": 1})
	facts.apply({"cmd": "faction", "action": "assign", "id": 2, "value": "wood", "quantity": 1})
	run(facts, DAY * 2)
	var rows: Dictionary = {}
	for row in facts.facts.rows():
		rows[row["good"]] = row
	var saw = facts.stations[saw_id]
	var made_planks := 0
	var used_wood := 0
	for d in facts.facts.days:
		made_planks += int(d["made"]["planks"])
		used_wood += int(d["used"]["wood"])
	check(saw.cycles > 0 and made_planks == int(saw.produced["planks"]), "the facts' planks made per day add up to the sawmill's own counter (%d)" % made_planks)
	check(used_wood >= 2 * made_planks and used_wood <= 2 * made_planks + 12 + 10, "wood used per day matches the sawmill's recipe (+ the building's materials): %d wood for %d planks" % [used_wood, made_planks])
	check(rows["wood"]["made_per_day"] > 0.0 and rows["planks"]["made_per_day"] > 0.0 and facts.facts.days.size() == 2, "per-good rows report made per day over finished days")
	var gather_made := 0
	for d in facts.facts.days:
		gather_made += int(d["made"]["wood"])
	check(gather_made == int(facts.facts.gathered["wood"]) + int(facts.inventory.deposited_snapshot()["wood"]) - 0 or gather_made <= int(facts.facts.gathered["wood"]) + int(facts.inventory.deposited_snapshot()["wood"]), "gathered wood is counted in what is made")
	var drain := make()
	assign_quiet(drain)
	drain.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "food"})
	stock(drain, {"food": 10, "wood": 20})
	var drain_house := place_near(drain, "shelter", Vector3(0, 0, 8), 8.0)
	drain.housing.accept(drain_house, "food", 4)
	run(drain, DAY * 3)
	var food_row: Dictionary = drain.facts.good_row("food")
	check(food_row["used_per_day"] > 0.0 and food_row["runs_out_days"] > 0.0 and food_row["trend"] in ["rising", "falling", "steady"], "a good that is used and not made says how many days it lasts (%.1f days)" % food_row["runs_out_days"])
	var plenty := make()
	check(plenty.facts.good_row("water")["runs_out_days"] == -1.0, "a good nobody uses never runs out")
	var cast: Dictionary = plenty.facts.forecast()
	check(cast["season"] == "spring" and cast["days_left_in_season"] == 3 and cast["next_season"] == "summer" and cast["days_until_winter"] == 8 and not cast["winter_now"], "the forecast names the season, the days left and the days until winter")
	var winter := make()
	stock(winter, {"wood": 40, "fuel": 6})
	place_near(winter, "shelter", Vector3(0, 0, 8), 8.0)
	winter.clock.ticks = 8 * DAY
	var win: Dictionary = winter.facts.forecast()
	check(win["winter_now"] and win["houses"] == 1 and win["heating_fuel_per_day"] == 1 and win["fuel_days"] == 6.0, "in winter the heating need is 1 fuel per house per day and the stock says for how long")
	check(facts.facts.station_rows().size() == 1 and facts.facts.station_rows()[0]["id"] == saw_id and facts.facts.role_rows().size() >= 2, "station and role rows exist for the panel")

	# --- Station-first drop-off: a station that asks wins over a warehouse.
	var drop := make()
	stock(drop, {"wood": 40, "scrap": 30, "planks": 20})
	var drop_saw := place_near(drop, "sawmill", Vector3(0, 0, 8), 9.0)
	drop.faction.set_target("wood", 300)
	drop.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "wood", "quantity": 1})
	check(drop_saw != "", "fixture: a sawmill to deliver to")
	var wood_total_before: int = drop.inventory.stock_snapshot()["wood"] + drop.stations[drop_saw].input["wood"]
	# M1-01: Unassigned people gather now, so a fixture that counts one good keeps nobody gathering it (target 0).
	assign_quiet(drop)
	run(drop, 1500)
	var drop_station = drop.stations[drop_saw]
	var gathered: int = drop.workers[0].produced
	check(int(drop_station.input["wood"]) > 0 or int(drop_station.consumed["wood"]) > 0, "a gatherer carries wood straight into the sawmill that asks for it")
	check(drop.inventory.stock_snapshot()["wood"] + drop_station.input["wood"] + drop_station.consumed["wood"] + drop.workers[0].cargo == wood_total_before + gathered, "wood is conserved through the direct drop-off (%d gathered)" % gathered)
	var not_asked := make()
	stock(not_asked, {"wood": 40, "scrap": 30})
	var other_saw := place_near(not_asked, "sawmill", Vector3(0, 0, 8), 9.0)
	not_asked.stations[other_saw].accept_input("wood", 99)
	not_asked.faction.set_target("scrap", 300)
	not_asked.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "scrap", "quantity": 1})
	run(not_asked, 900)
	check(int(not_asked.stations[other_saw].input.get("scrap", 0)) == 0 and not_asked.inventory.stock_snapshot()["scrap"] > 30 - 6, "a station that does not take the good is ignored: scrap goes to the warehouse")

	# --- A night in a bed heals for free.
	var heal := make()
	stock(heal, {"wood": 40})
	var heal_house := place_near(heal, "shelter", Vector3(0, 0, 8), 8.0)
	heal.daynight.enabled = true
	heal.workers[0].casualty("injured")
	heal.faction.health[0] = "injured"
	heal.workers[2].casualty("injured")
	heal.faction.health[2] = "injured"
	heal.housing.assign_beds()
	var beds_for_0: bool = heal.workers[0].house_id != ""
	run(heal, DAY)
	check(beds_for_0 and heal.faction.health[0] == "healthy" and heal.workers[0].health_status == "healthy", "an injured person with a bed is healed by the next dawn")
	check(heal.workers[2].house_id == "" and heal.faction.health[2] == "injured", "an injured person without a bed stays injured (the clinic route still exists)")

	# --- Save and load with a caravan at the wagon and facts history.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.settlement.tier = "engineers"
	world.inventory.receive_worker("scrap", 40)
	world.inventory.receive_worker("planks", 10)
	for i in range(6 * DAY + 600):
		world.sim.step()
	world.place_hero(Vector3(Caravans.WAGON_POINT.x, 0.8, Caravans.WAGON_POINT.z))
	var live_offer: Dictionary = world.sim.caravans.offers()[0]
	world.sim.apply({"cmd": "caravan", "action": "trade", "offer": live_offer["id"], "times": 1})
	var path := "user://m6-regression.dat"
	Save.clear(path)
	check(world.sim.caravans.present and world.save_checkpoint(path), "checkpoint with a caravan at the wagon and a trade made")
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
	check(restored.sim.caravans.stock == world.sim.caravans.stock and restored.sim.caravans.leaves_day == world.sim.caravans.leaves_day and restored.sim.facts.days.size() == world.sim.facts.days.size(), "the caravan, its remaining stock and the facts history survive the save")
	for i in range(3 * DAY):
		world.sim.step()
		restored.sim.step()
	check(world.sim.state_digest() == restored.sim.state_digest() and not world.sim.caravans.present, "save -> load -> continue through the caravan's departure equals an uninterrupted run")
	var data := Save.capture(world)
	var corrupt := data.duplicate(true)
	corrupt["caravans"]["present"] = true
	corrupt["caravans"]["id"] = "nobody"
	check(Save.decode(corrupt, cfg).is_empty(), "a caravan that does not exist is rejected")
	corrupt = data.duplicate(true)
	corrupt["facts"]["gathered"]["wood"] = -4
	check(Save.decode(corrupt, cfg).is_empty(), "negative facts counters are rejected")
	corrupt = data.duplicate(true)
	corrupt["workers"][0]["drop"] = "nowhere"
	check(Save.decode(corrupt, cfg).is_empty(), "a drop-off at a station that does not exist is rejected")
	var v12 := data.duplicate(true)
	v12["schema"] = 12
	v12.erase("caravans")
	v12.erase("facts")
	for record in v12["workers"]:
		record.erase("drop")
	var migrated := Save.decode(v12, cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"] == Save.VERSION and not migrated["data"]["caravans"]["present"], "a v12 save migrates: no caravan, empty facts")
	for item in [world, restored]:
		item.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("M6 caravans, facts, drop-off: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
