extends "res://tests/tools_tests.gd"
## MORE MEANING (owner, 2026-12-28): weapons that pay, trips and parts without an end, people out on the land. Each block
## asks what happens if you do this or that. Simulation and the real scene; desktop / headless.
const Trips = preload("res://scripts/sim/sim_trips.gd")
const OutThere = preload("res://scripts/sim/sim_out.gd")
const Heat = preload("res://scripts/sim/sim_heat.gd")
const GearSim = preload("res://scripts/sim/sim_gear.gd")
const Valley2 = preload("res://scripts/core/valley.gd")
const PLACE := "user://meaning_tests.save"

## All of them, or only those named: -- fast parts
func _run() -> void:
	var only: Array = Array(OS.get_cmdline_user_args())
	for block in ["marks", "gathering", "fast", "fuel", "switches", "stages", "company", "parts", "settlers", "raising", "pioneers", "neighbours", "all_at_once", "scene"]:
		if only.is_empty() or only.has(block):
			await call("_" + block)
	print("Meaning: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## A town of a real land (not the practice one), people of every kind, plenty of goods.
func place(people: int = 16, engineers_there: int = 4, pioneers_there: int = 2) -> SimWorld:
	var sim := working(people)
	sim.settlement.land.make(5)
	sim.out.configure(sim)
	sim.fields.reset() if sim.fields.has_method("reset") else null
	sim.housing.settlement_tier = "pioneers"
	for i in sim.workers.size():
		sim.workers[i].earned_tier = "engineers" if i < engineers_there else ("pioneers" if i < engineers_there + pioneers_there else "settlers")
	for name in Chores.FROM_START:
		sim.chores.set_on(name, false)
	return sim

func healthy_books(sim) -> bool:
	return not sim.inventory.stock_snapshot().values().any(func(v): return v < 0)

func wait(sim, most: int, done: Callable) -> int:
	for i in most:
		if done.call():
			return i
		sim.step()
		sim.drain_events()
	return most

func own_land(sim, kinds: Array = []) -> Vector2i:
	for s in sim.settlement.owned:
		if s != sim.settlement.land.HQ and (kinds.is_empty() or kinds.has(sim.settlement.land.type_of(s))) and sim.settlement.land.squares(s).all(func(q): return sim.settlement.owned.has(q)):
			return s
	# None yet: the nearest one becomes yours.
	for s in Valley2.all_sections():
		if s == sim.settlement.land.HQ or sim.settlement.owned.has(s) or not Valley2.is_home(s) or (not kinds.is_empty() and not kinds.has(sim.settlement.land.type_of(s))):
			continue
		for q in sim.settlement.land.squares(s):
			sim.settlement.owned[q] = true
		sim.settlement.revision += 1
		return s
	return Vector2i.MAX

# --- part 1 ------------------------------------------------------------------------------------------------------
func _marks() -> void:
	var sim := place()
	for kind in ["workshop"]:
		sim.masters.choose(kind)
	var id: int = sim.gear.add("rifle")
	sim.strategy.ammo_locker = 50
	var hits: Array = []
	for i in 9:
		hits.append(int(sim.gear.weapon_of(id)["damage"]))
		sim.gear.items[id]["mark"] = sim.gear.mark_of(id) + 1
	check(range(1, 9).all(func(i): return hits[i] > hits[i - 1]), "each mark of a Rifle hits harder, past the third too %s" % str(hits))
	check(GearSim.roman(4) == "IV" and GearSim.roman(9) == "IX" and GearSim.roman(14) == "XIV" and GearSim.roman(40) == "XL", "marks are written as numbers are")
	sim.gear.items[id]["mark"] = 4
	var cost: Dictionary = sim.gear.improve_cost(id)
	sim.gear.items[id]["mark"] = 6
	check(cost.keys() == ["gun_parts"] and int(sim.gear.improve_cost(id)["gun_parts"]) > int(cost["gun_parts"]), "it takes gun parts, more each time")
	sim.gear.items[id]["mark"] = GearSim.MOST_MARK
	check(sim.gear.improve_cost(id).is_empty(), "at the very last one nothing is asked for")
	var axe: int = sim.gear.add("machete")
	sim.gear.items[axe]["mark"] = 3
	check(sim.gear.improve_cost(axe).is_empty(), "a Machete still ends at III")

func _gathering() -> void:
	var sim := place()
	sim.gear.items = {} # you start with some
	var plain: float = sim.hero_work.swing_seconds(sim, "wood")
	var id: int = sim.gear.add("machete")
	var one: float = sim.hero_work.swing_seconds(sim, "wood")
	check(is_equal_approx(plain / one, 1.2) and is_equal_approx(sim.hero_work.swing_seconds(sim, "scrap"), plain), "a Machete you own cuts wood a fifth faster (%.2f to %.2f)" % [plain, one])
	sim.gear.items[id]["mark"] = 3
	check(is_equal_approx(plain / sim.hero_work.swing_seconds(sim, "wood"), 1.6), "mark III: 60%")
	sim.gear.items[id]["wear"] = sim.gear.most_wear(id)
	check(is_equal_approx(sim.hero_work.swing_seconds(sim, "wood"), plain), "a broken one does not help")
	sim.gear.items[id]["wear"] = 0
	sim.settlement.land.number = 0
	check(is_equal_approx(sim.hero_work.swing_seconds(sim, "wood"), plain), "in the practice land all stays as it was")

func _fast() -> void:
	var goods: Array = []
	for took in [0.5, 1.5, 9.0]: # as a share of the time that counts as fast
		var sim := place()
		var nest: Dictionary = sim.nests.nests.filter(func(one): return not one.has("pass"))[0]
		var s: Vector2i = nest["section"]
		var plain: Dictionary = sim.nests.reward_of(nest).duplicate()
		var price: Dictionary = sim.settlement.claim_cost(s)
		nest["fought"] = sim.nests.fast_seconds(nest) * took
		for e in nest["enemies"]:
			e.hp = 0
			e.state = "down"
		nest["engaged"] = true
		sim.drain_events()
		sim.nests.step(0.1)
		var said: Array = sim.drain_events().filter(func(e): return e["type"] == "nest_reward")
		check(said.size() == 1 and nest["cleared"], "cleared once (%.1f of the time)" % took)
		var pace: int = said[0]["pace"] if not said.is_empty() else -1
		check(pace == (2 if took < 1.0 else 1 if took < 2.0 else 0), "and it is told how fast (%d)" % pace)
		var got := 0
		for good in said[0]["goods"]:
			var g: Dictionary = said[0]["goods"][good]
			got += int(g["stored"]) + int(g["carried"]) + int(g["cached"])
		goods.append(float(got) / plain.values().reduce(func(a, b): return a + b, 0))
		var now: Dictionary = sim.settlement.claim_cost(s)
		check(price.keys().all(func(k): return now[k] <= price[k]) and (now != price) == (pace == 2), "the land costs less only after a fast one")
	check(goods[0] > 1.8 and goods[1] > 1.3 and goods[1] < 1.7 and is_equal_approx(goods[2], 1.0), "double, half as much again, and never less than before %s" % str(goods))
	# What if nobody has hit yet, or the hero walks off in the middle?
	var sim := place()
	var nest: Dictionary = sim.nests.nests.filter(func(one): return not one.has("pass"))[0]
	nest["engaged"] = true
	sim.nests._count_time(nest, 5.0)
	check(not nest.has("fought"), "before the first wound no time runs")
	nest["enemies"][0].hp -= 1
	sim.nests._count_time(nest, 5.0)
	check(is_equal_approx(nest["fought"], 5.0), "then it does")
	var kept: Dictionary = sim.nests.snapshot() if sim.nests.snapshot() is Dictionary else {}
	check(str(sim.nests.snapshot()).contains("fought"), "and it is saved")
	# What if a land gets cheaper again and again?
	for i in 20:
		sim.settlement.land.cheapen(nest["section"], 0.7)
	check(is_equal_approx(sim.settlement.land.price_share(nest["section"]), 0.4), "it never gets cheaper than 40%")

func _fuel() -> void:
	var sim := place()
	var before: int = sim.inventory.stock_of("fuel")
	sim.chores.set_on("fuel", true)
	wait(sim, 600, func(): return sim.heat.hot("smelter"))
	var smelter = sim.stations.values().filter(func(st): return st.kind == "smelter")[0]
	var mill = sim.stations.values().filter(func(st): return st.kind == "sawmill")[0]
	check(sim.heat.hot("smelter") and is_equal_approx(smelter.heat, 1.5) and is_equal_approx(mill.heat, 1.0), "with fuel to spare the Smelter runs hot, the Sawmill does not")
	check(sim.heat.burned > 0 and sim.facts.totals_used()["fuel"] >= sim.heat.burned, "what it burns is counted as used")
	check(Heat.valid_data(sim.heat.snapshot()) and not sim.heat.snapshot().is_empty(), "and it can be saved")
	sim.chores.set_on("fuel", false)
	go(sim, 20)
	check(is_equal_approx(smelter.heat, 1.0), "switched off it runs as before at once")
	sim.chores.set_on("fuel", true)
	sim.heat.paid = 0.0
	sim.inventory.transact({"fuel": sim.inventory.available("fuel")}, {})
	var none: int = sim.heat.burned
	go(sim, 200)
	check(sim.heat.burned == none or sim.inventory.available("fuel") >= 20, "without fuel to spare nothing is burned")
	check(healthy_books(sim) and before > 0, "and the store is right")

func _switches() -> void:
	var sim := working(6)
	check(Chores.FROM_START.all(func(name): return sim.chores.on.has(name)) and not sim.chores.on.has("trips"), "what costs nothing is on from the start, sending Guards away is not")
	check(not Chores.FROM_START.any(func(name): return sim.chores.does(name)), "and nothing of it happens in the practice land")
	sim.settlement.land.number = 5
	check(Chores.FROM_START.all(func(name): return sim.chores.does(name)), "in a real one it does")
	sim.chores.wish = {}
	check(sim.chores.snapshot().is_empty(), "untouched, nothing is saved")
	sim.chores.set_on("raise", false)
	var kept: Dictionary = sim.chores.snapshot()
	check(Chores.valid_data(kept) and kept["off"] == ["raise"], "switched off is saved")
	sim.chores.restore(kept)
	check(not sim.chores.does("raise") and sim.chores.does("settle"), "and stays off after loading")
	sim.chores.restore({"on": ["repair"], "leave": 50})
	check(sim.chores.does("raise") and sim.chores.on.has("repair"), "an older save gets the new ones switched on")
	for wrong in [{"on": [], "leave": 20, "off": ["repair"]}, {"on": [], "leave": 20, "off": "x"}, {"on": [], "leave": 20, "off": [3]}]:
		check(not Chores.valid_data(wrong), "refused: %s" % str(wrong))

# --- part 2 ------------------------------------------------------------------------------------------------------
func crew(sim, many: int) -> void:
	for i in many:
		sim.guards.add("shooter")

func home(sim) -> bool:
	return wait(sim, 6000, func(): return sim.trips.trip.is_empty()) < 6000

func _stages() -> void:
	var sim := place()
	crew(sim, 4)
	var trips = sim.trips
	check(trips.open_stage("bus_yard") == 0 and not trips.send("bus_yard", 4, 1)["ok"], "a stage that is not open cannot be sent to")
	check(trips.send("bus_yard", 4)["ok"] and home(sim) and trips.open_stage("bus_yard") == 1, "a win opens the next stage")
	var first: Dictionary = trips.predict("bus_yard", 4, 0)
	var second: Dictionary = trips.predict("bus_yard", 4, 1)
	check(second["points"] == first["points"] + 4 and trips.find_of("bus_yard", 1) == {"motor": 2} and trips.coins_of("bus_yard", 1) == 15, "it is stronger and brings more")
	check(trips.pack_of("bus_yard", 1)["food"] == 8, "and takes more food")
	trips.rests = {}
	var parts: int = trips.parts.get("motor", 0)
	check(trips.send("bus_yard", 4, 0)["ok"] and home(sim) and trips.open_stage("bus_yard") == 1 and trips.parts["motor"] == parts + 1, "the first stage stays open and opens nothing more")
	# What if it is too strong? The stage wears down, the others do not.
	trips.deep["bus_yard"] = 9
	trips.rests = {}
	var strong: int = trips.points("bus_yard", 9)
	check(not trips.predict("bus_yard", 4, 9)["won"] and trips.send("bus_yard", 4, 9)["ok"] and home(sim), "sent too deep they come home")
	check(trips.points("bus_yard", 9) < strong and trips.points("bus_yard", 0) == first["points"] and trips.deep["bus_yard"] == 9, "that stage is weaker now, the first is as it was")
	var tries := 0
	while trips.open_stage("bus_yard") == 9 and tries < 12:
		trips.rests = {}
		trips.send("bus_yard", 4, 9)
		home(sim)
		tries += 1
	check(trips.open_stage("bus_yard") == 10, "again and again it falls: nobody gets stuck (%d more trips)" % tries)
	check(trips.best_stage("bus_yard", 4) <= 10 and trips.predict("bus_yard", 4, trips.best_stage("bus_yard", 4))["won"], "the card starts at the deepest one they win")
	# Better guns count.
	var g = sim.guards.units[0]
	var before: int = trips.predict("bus_yard", 4)["group"]
	if g.gun > 0:
		sim.gear.items[g.gun]["mark"] = 5
		check(trips.predict("bus_yard", 4)["group"] == before + 4, "a gun of mark V counts four more")
	var ids: Array = sim.guards.units.map(func(one): return one.id)
	var record: Dictionary = trips.snapshot()
	check(Trips.valid_data(record, ids, sim.config["content"], sim.workers.size()), "it can be saved")
	var old := record.duplicate(true)
	for key in ["deep", "by_self", "empty"]:
		old.erase(key)
	old["worn"] = {}
	check(Trips.valid_data(old, ids, sim.config["content"], sim.workers.size()), "a save from before loads")
	trips.restore(old)
	check(trips.open_stage("bus_yard") == 1, "what was won before is open one deeper")
	for wrong in [{"deep": {"nowhere": 1}}, {"deep": {"bus_yard": -1}}, {"worn": {"bus_yard#x": 1}}, {"parts": {"motor_99": 1}}, {"by_self": [1]}, {"fitted": {"wagon": "wheel"}}]:
		check(not Trips.valid_data(record.merged(wrong, true), ids, sim.config["content"], sim.workers.size()), "refused: %s" % str(wrong))

func _company() -> void:
	var sim := place()
	crew(sim, 4)
	var trips = sim.trips
	var who: Dictionary = trips.company()
	check(who["engineer"] != null and who["pioneer"] != null and who["engineer"] != who["pioneer"], "an Engineer and a Pioneer could go")
	check(trips.send("bus_yard", 4, 0, {"engineer": true, "pioneer": true})["ok"] and trips.trip["people"].size() == 2, "both go along")
	var out: int = wait(sim, 3000, func(): return trips.trip.get("state", "") == "away")
	check(out < 3000 and who["engineer"].away and who["pioneer"].away, "they walk to the edge themselves and are away (%d steps)" % out)
	check(home(sim) and trips.parts.get("motor", 0) == 2, "one part more (%s)" % str(trips.parts))
	check(trips.days_left("bus_yard") == 1, "and with a Pioneer it is worth a visit after one day")
	go(sim, 100)
	check(not who["engineer"].away and not sim.out.is_out(who["engineer"].recruit_id), "they are back at work")
	# What if one falls on the way, or they are called back?
	trips.rests = {}
	who = trips.company()
	trips.send("bus_yard", 4, 0, {"engineer": true, "pioneer": true})
	sim.faction.health[who["engineer"].recruit_id] = "dead"
	who["engineer"].casualty("dead")
	go(sim, 5)
	check(trips.trip["people"].size() == 1, "who falls is off the trip")
	check(trips.call_back()["ok"] and not sim.out.is_out(who["pioneer"].recruit_id), "called back, the others work again")
	# What if all Guards are lost on the way?
	trips.rests = {}
	trips.send("bus_yard", 2, 0, {"pioneer": true})
	wait(sim, 3000, func(): return trips.trip.get("state", "") == "away")
	var along: Array = trips.trip["people"].map(func(one): return one[0])
	for gid in trips.trip["members"]:
		sim.guards.by_id(gid).hp = 0
	go(sim, 5)
	check(trips.trip.is_empty() and along.all(func(id): return not sim.workers[id].away), "the Guards lost: the Pioneer is home all the same")
	# What if nobody can go?
	var few := place(6, 0, 0)
	crew(few, 3)
	check(few.trips.company() == {"engineer": null, "pioneer": null} and few.trips.send("bus_yard", 3, 0, {"engineer": true, "pioneer": true})["ok"] and few.trips.trip["people"].is_empty(), "without Engineers the Guards go alone")

func _parts() -> void:
	var sim := place()
	var trips = sim.trips
	trips.parts = {"motor": 4}
	check(sim.apply({"cmd": "trips", "action": "join", "part": "motor"})["ok"] and trips.parts == {"motor": 2, "motor_2": 1}, "two equal ones make a Motor II")
	check(not sim.apply({"cmd": "trips", "action": "join", "part": "motor_2"})["ok"] and not sim.apply({"cmd": "trips", "action": "join", "part": "wheel"})["ok"], "one alone or nonsense does not join")
	var rules: Dictionary = trips.part_rules()
	check(rules["motor_2"]["name"] == "Motor II" and is_equal_approx(rules["motor_2"]["speed"], 1.8) and rules["solar_2"]["text"] == "+1.8 people", "what it does is written on it")
	var gauges: Array = range(1, 8).map(func(tier): return float(trips._tier_rule(sim.config["content"]["trips"]["parts"]["gauge"], tier).get("many", 1)) / float(trips._tier_rule(sim.config["content"]["trips"]["parts"]["gauge"], tier)["every"]))
	check(range(1, 7).all(func(i): return gauges[i] > gauges[i - 1]), "each Fine gauge gives more than the one before %s" % str(gauges))
	# Where it fits.
	trips.parts = {"motor": 3, "gauge": 1, "solar": 1}
	sim.settlement.grant_blueprint("guard_tower")
	built(sim, "guard_tower", Vector3(-6, 0, 10))
	var tower: Dictionary = sim.settlement.buildings.filter(func(b): return b["kind"] == "guard_tower")[0]
	var spot: String = Trips.tower_spot(tower["anchor"])
	check(trips.fit(spot, "motor")["ok"] and is_equal_approx(trips.tower_speed(tower["anchor"]), 1.5), "a Motor in a tower: half as fast again")
	check(not trips.fit(spot, "gauge")["ok"] and not trips.fit("gun", "motor")["ok"] and not trips.fit("moon", "motor")["ok"], "a Fine gauge does not go in a tower, a Motor not in a gun")
	check(trips.fit("gun", "gauge")["ok"] and is_equal_approx(trips.move_factor(), 1.3) and trips.fit("wagon", "motor")["ok"] and is_equal_approx(trips.wagon_speed(), 1.25), "your weapon and the wagons take one each")
	var total := func() -> int: return trips.parts.values().reduce(func(a, b): return a + b, 0) + trips.fitted.size()
	var had: int = total.call()
	sim.settlement.demolish(tower["anchor"]) if sim.settlement.has_method("demolish") else sim.settlement.buildings.erase(tower)
	sim.settlement.revision += 1
	trips.sync_machines()
	check(not trips.fitted.has(spot) and total.call() == had, "the tower is gone, its Motor is not")
	# By themselves.
	sim = place()
	trips = sim.trips
	go(sim, 300)
	sim.chores.set_on("parts", true)
	trips.parts = {"motor": 1}
	go(sim, 120)
	check(trips.fitted.size() == 1 and trips.parts.is_empty(), "a free part finds a machine by itself")
	var where: String = trips.fitted.keys()[0]
	trips.fit(where, "")
	go(sim, 200)
	check(not trips.fitted.has(where), "taken out by hand, that machine stays empty")
	trips.fit(where, trips.parts.keys()[0]) if not trips.parts.is_empty() else null
	trips.parts = {"motor": 40}
	go(sim, 3000)
	var most: int = trips.fitted.values().map(func(p): return Trips.tier_of(p)).max()
	check(most >= 3 and trips.parts.values().all(func(k): return k < 2), "many Motors join and the better ones move in (%s, left %s)" % [str(trips.fitted.values()), str(trips.parts)])
	check(trips.parts.values().reduce(func(a, b): return a + b, 0) + trips.fitted.size() < 40 and healthy_books(sim), "and nothing is made twice")

# --- part 3 ------------------------------------------------------------------------------------------------------
func _settlers() -> void:
	var sim := place(20)
	var s := own_land(sim, ["forest", "scrap", "farm"])
	var out = sim.out
	sim.fields.grow(sim) if sim.fields.has_method("grow") else null
	var gatherers: int = sim.job_counts()["gatherer"]
	check(gatherers > 0 and out.room(s) >= 1, "somebody gathers and there is room (%d)" % out.room(s))
	check(sim.apply({"cmd": "land", "action": "settle", "section": s, "delta": 1})["ok"] and out.settlers(s).size() == 1, "a tap: a Settler lives there")
	var w = sim.workers[out.settlers(s)[0]]
	check(w.earned_tier == "settlers" and w.cap == sim.housing.load_of(w) and w.cap >= w.pack * 4, "they carry four loads at once (%d)" % w.cap)
	while out.settle_problem(s) == "":
		out.settle(s, 1)
	check(out.settlers(s).size() == out.room(s) and not out.settle(s, 1)["ok"], "no more than there is room")
	var on_it := 0
	var seen := 0
	for i in 3000:
		sim.step()
		sim.drain_events()
		if w.gather_node != "" and w.state == "gathering":
			seen += 1
			on_it += int(sim.fields.nodes.has(w.gather_node) and out.squares_of(w.recruit_id).any(func(q): return Valley2.section_center(q).distance_to(sim.fields.nodes[w.gather_node]["point"]) < 12.0))
	check(seen == 0 or on_it > 0, "they gather there (%d of %d looks)" % [on_it, seen])
	# What if automatic jobs count again, the land is lost, or they die?
	jobs(sim, "balance")
	check(w.requested_role == "gatherer" and out.lives_out(w), "Balance leaves them there")
	check(OutThere.valid_data(out.snapshot(), sim.workers.size()), "it can be saved")
	sim.faction.health[w.recruit_id] = "dead"
	w.casualty("dead")
	go(sim, 80)
	check(not out.lives_out(w), "who dies lives there no more")
	for q in sim.settlement.land.squares(s):
		sim.settlement.owned.erase(q)
	go(sim, 80)
	check(out.homes.is_empty(), "nor anybody on lost land")
	check(sim.workers.filter(func(x): return x.health_status == "healthy" and x.requested_role == "gatherer").all(func(x): return x.cap < x.pack * 4), "back in town they carry what they did")

func _raising() -> void:
	var sim := place()
	var s := own_land(sim)
	var out = sim.out
	var land = sim.settlement.land
	check(not out.raise(s)["ok"], "a land without a job cannot be raised (%s)" % out.raise_problem(s))
	sim.settlement.give_job(s, "work")
	var cost: Dictionary = out.raise_cost(s)
	var had: int = sim.inventory.available(cost.keys()[0])
	var before: float = land.job_figure(s, "faster", 1.0)
	check(sim.apply({"cmd": "land", "action": "raise", "section": s})["ok"] and sim.inventory.available(cost.keys()[0]) == had - int(cost.values()[0]), "a tap sends an Engineer, the goods are taken once")
	check(not out.raise(s)["ok"], "one at a time on a land")
	var id: int = out.works[0]["who"]
	var took := wait(sim, 3000, func(): return out.level(s) == 1)
	check(took < 3000 and is_equal_approx(land.job_figure(s, "faster", 1.0), before + 0.1), "raised: machines there are faster (%d steps)" % took)
	check(not out.is_out(id) and int(out.raise_cost(s).values()[0]) > int(cost.values()[0]) and out.raise_seconds(s) > 60.0, "the Engineer goes back; the next one costs more and takes longer")
	# What if they have to run for cover in the middle of it?
	out.raise(s)
	id = out.works[0]["who"]
	wait(sim, 2000, func(): return out.there(id))
	var spot: Vector3 = sim.workers[id].position
	sim.workers[id].position = sim.settlement.HQ
	sim.workers[id].route.clear()
	go(sim, 2)
	var left: float = out.works[0]["left"]
	check(not out.there(id), "away from the place nothing is done")
	check(wait(sim, 2000, func(): return out.there(id)) < 2000 and spot.distance_to(sim.workers[id].position) < 4.0 and out.works[0]["left"] >= left - 0.5, "they walk back and go on")
	out.works.clear()
	out.let_go(id)
	# What if the Engineer dies while at it?
	out.raise(s)
	id = out.works[0]["who"]
	wait(sim, 2000, func(): return out.there(id))
	sim.faction.health[id] = "dead"
	sim.workers[id].casualty("dead")
	had = sim.inventory.available(cost.keys()[0])
	check(wait(sim, 4000, func(): return out.level(s) == 2) < 4000 and out.works.is_empty(), "another one finishes it, nothing is paid again (%d, %d)" % [had, sim.inventory.available(cost.keys()[0])])
	# What if the job is changed? The level belongs to the land.
	sim.settlement.give_job(s, "homes")
	check(land.more_beds(s) == 2 and land.level_of(s) == 2, "as Homes the same land gives more beds")
	sim.settlement.give_job(s, "stores")
	check(is_equal_approx(land.store_share(s), 2.0), "as Stores more room")
	sim.settlement.give_job(s, "guard")
	check(land.reach_factor(s * 8) >= 1.29 and is_equal_approx(land.hit_factor(s * 8), 1.2), "as Guard its towers reach further and hit harder")
	land.levels[s] = 500
	check(land.job_figure(s, "reach", 1.0) > 1.6 and land.reach_factor(s * 8) <= 1.6 * float(land.trait_of(s).get("reach", 1.0)) + 0.001, "but reach has an end")
	land.levels[s] = 2
	# By itself: only from plenty, only with an Engineer who has nothing to do.
	sim.settlement.give_job(s, "work")
	sim.chores.set_on("raise", true)
	check(wait(sim, 4000, func(): return out.level(s) >= 3) < 4000, "switched on it goes on by itself")
	sim.inventory.transact({"planks": sim.inventory.available("planks")}, {})
	var at: int = out.level(s)
	out.works.clear()
	go(sim, 300)
	check(out.works.is_empty() and out.level(s) == at, "with nothing to spare it waits")

func _pioneers() -> void:
	var sim := place()
	var out = sim.out
	var town = sim.settlement
	var target := Vector2i.MAX
	for s in town.owned:
		for d in town.land.STEPS:
			if target == Vector2i.MAX and out.ahead_problem(s + d) == "":
				target = s + d
	check(target != Vector2i.MAX, "there is land beside yours to look at")
	var price: Dictionary = town.claim_cost(target)
	check(sim.apply({"cmd": "land", "action": "ahead", "section": target})["ok"] and not out.ahead(target)["ok"], "a tap sends a Pioneer, once")
	var id: int = out.scouts[0]["who"]
	check(wait(sim, 3000, func(): return sim.workers[id].away) < 3000, "they walk to the edge and are gone")
	check(wait(sim, 1000, func(): return out.scouts.is_empty()) < 1000 and not sim.workers[id].away, "and come back")
	check(town.land.squares(target).all(func(q): return town.is_revealed(q)) and is_equal_approx(town.land.price_share(target), 0.7) and int(town.claim_cost(target).values()[0]) < int(price.values()[0]), "the land is seen and costs less")
	check(not out.ahead(target)["ok"], "once for each land")
	# A nest there is hurt, and nobody of it dies.
	var nest: Dictionary = sim.nests.nests.filter(func(one): return not one.has("pass"))[0]
	var many: int = sim.nests.alive(nest)
	out._found(nest["section"])
	check(sim.nests.alive(nest) == many and nest["enemies"].all(func(e): return e.hp <= roundi(e.max_hp * 0.75) + 1), "whoever lives there has a quarter less health")
	# What if the land is taken while they are there, or they are hurt?
	sim.chores.set_on("ahead", true)
	out.next_scout = 0
	wait(sim, 400, func(): return not out.scouts.is_empty())
	check(not out.scouts.is_empty(), "switched on they go by themselves")
	if not out.scouts.is_empty():
		var who: int = out.scouts[0]["who"]
		for q in town.land.squares(out.scouts[0]["land"]):
			town.owned[q] = true
		go(sim, 3)
		check(not out.is_out(who) and not sim.workers[who].away, "the land is yours by now: they come back")
	check(OutThere.valid_data(out.snapshot(), sim.workers.size()), "it can be saved")
	for wrong in [{"been": [3]}, {"homes": {Vector2i(0, 0): [900]}}, {"works": [{"land": Vector2i(0, 0), "who": 0, "left": INF}]}, {"scouts": [{"land": Vector2i(0, 0), "who": -1, "left": 3.0, "away": false}]}, {"next": -1}]:
		check(not OutThere.valid_data(out.snapshot().merged(wrong, true), sim.workers.size()), "refused: %s" % str(wrong))

func _neighbours() -> void:
	var sim := place()
	var land = sim.settlement.land
	var best := {}
	for s in Valley2.all_sections():
		for d in [Vector2i.RIGHT, Vector2i.DOWN]:
			if best.is_empty() and Valley2.valid_section(s + d) and s != land.HQ and s + d != land.HQ and land.LAND_GOOD.has(land.type_of(s)) and land.type_of(s) == land.type_of(s + d) and not land.squares(s).has(s + d):
				best = {s: true, s + d: true}
	if best.is_empty():
		print("SKIP: no two lands of a kind touch here")
		return
	var type: String = land.type_of(best.keys()[0])
	check(land.pairs_of([type], best) == 1 and land.pairs_of([type], {best.keys()[0]: true}) == 0, "two of a kind that touch count once, one alone does not")
	land.number = 0
	check(land.pairs_of([type], best) == 0, "not in the practice land")

## Whatever is pressed in whatever order: people, goods, parts and saves stay right.
func _all_at_once() -> void:
	for seed_value in 2:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + seed_value
		var sim := place(20, 5, 3)
		own_land(sim)
		crew(sim, 4)
		for name in Chores.NAMES:
			sim.chores.set_on(name, true)
		var trouble := ""
		for i in 400:
			var lands: Array = Valley2.all_sections()
			var s: Vector2i = lands[rng.randi() % lands.size()] if rng.randf() < 0.4 else sim.settlement.owned.keys()[rng.randi() % sim.settlement.owned.size()]
			var part: String = ["motor", "gauge", "solar", "motor_2"][rng.randi() % 4]
			var spots: Array = sim.machine_ids() + ["gun", "wagon"]
			match rng.randi() % 11:
				0, 1: sim.apply({"cmd": "land", "action": "settle", "section": s, "delta": 1 if rng.randf() < 0.6 else -1})
				2: sim.apply({"cmd": "land", "action": "raise", "section": s})
				3: sim.apply({"cmd": "land", "action": "ahead", "section": s})
				4: sim.apply({"cmd": "land_job", "cell": s, "job": ["work", "homes", "stores", "guard"][rng.randi() % 4]})
				5: sim.apply({"cmd": "trips", "action": "send", "place": "bus_yard", "guards": 1 + rng.randi() % 4, "stage": rng.randi() % 3, "along": {"engineer": rng.randf() < 0.5, "pioneer": true}})
				6: sim.apply({"cmd": "trips", "action": "back"})
				7: sim.apply({"cmd": "trips", "action": "fit", "station": spots[rng.randi() % spots.size()], "part": part if rng.randf() < 0.7 else ""})
				8: sim.apply({"cmd": "trips", "action": "join", "part": part})
				9: _chore(sim, Chores.NAMES[rng.randi() % Chores.NAMES.size()], rng.randf() < 0.6)
				10:
					if rng.randf() < 0.3 and sim.workers.filter(func(x): return x.health_status == "healthy").size() > 10:
						var w = sim.workers[rng.randi() % sim.workers.size()]
						sim.faction.health[w.recruit_id] = "dead"
						w.casualty("dead")
					sim.trips.rests = {}
			go(sim, rng.randi() % 40)
			var ids: Array = sim.guards.units.map(func(one): return one.id)
			if not healthy_books(sim):
				trouble += "%d: below nothing; " % i
			if not OutThere.valid_data(sim.out.snapshot(), sim.workers.size()) or not Trips.valid_data(sim.trips.snapshot(), ids, sim.config["content"], sim.workers.size()) or not Heat.valid_data(sim.heat.snapshot()):
				trouble += "%d: cannot be saved; " % i
			for w in sim.workers:
				if w.away and not sim.out.is_out(w.recruit_id):
					trouble += "%d: %d is away for nothing; " % [i, w.recruit_id]
			for id in sim.out.going:
				var known: bool = sim.out.works.any(func(row): return row["who"] == id) or sim.out.scouts.any(func(row): return row["who"] == id) or sim.trips.trip.get("people", []).any(func(one): return one[0] == id)
				if not known:
					trouble += "%d: %d waits for nobody; " % [i, id]
		check(trouble == "", "400 taps in no order (%d) %s" % [seed_value, trouble.left(400)])

## The real scene: the cards show it, the buttons do it, and a game saved in the middle goes on.
func _scene() -> void:
	Save.clear(PLACE)
	world = MAIN.instantiate()
	world.save_path = PLACE
	world.autosave_enabled = false
	world.start_land = 7
	root.add_child(world)
	for i in 5:
		await process_frame
	world.set_free_play(true)
	world.close_guide()
	var sim = world.sim
	sim.raids.enabled = false
	for i in 14:
		sim.debug_admit_survivor()
	for i in sim.workers.size():
		sim.workers[i].earned_tier = "engineers" if i < 3 else ("pioneers" if i < 6 else "settlers")
	for good in ["planks", "tools", "bricks", "metal", "cloth", "food"]:
		sim.inventory.debug_add(good, 60) if sim.inventory.has_method("debug_add") else sim.inventory.transact({}, {good: 20})
	jobs(sim, "auto", {"value": true})
	for name in Chores.FROM_START:
		sim.chores.set_on(name, false)
	var s := own_land(sim, ["forest", "scrap", "farm"])
	sim.settlement.give_job(s, "work")
	world.selection = {"type": "section", "id": s, "round_trip": -1.0}
	var model: Dictionary = world.world_map.card_model(world) if "world_map" in world else {}
	check(model.get("steppers", []).any(func(one): return one["id"] == "settle") and str(model["lines"]).contains("Next level"), "the card of a land says who can live there and what the next level gives %s" % str(model.get("lines", [])))
	check(world.world_out.card_action("settle_up") and sim.out.settlers(s).size() == 1, "+ sends a Settler to live there")
	sim.inventory.transact({}, sim.out.raise_cost(s))
	check(world.world_out.card_action("raise_land") and sim.out.works.size() == 1, "the button sends an Engineer (%s)" % str(sim.out.raise_cost(s)))
	for i in 4:
		sim.guards.add("shooter")
	sim.trips.parts = {"motor": 2, "gauge": 1}
	sim.trips.deep = {"bus_yard": 1}
	world.world_screens.set_management(world, true, "trips")
	for i in 5:
		await process_frame
	var press := func(name: String) -> bool:
		var b: Array = world.trips_panel.find_children(name, "Button", true, false)
		if b.is_empty() or b[0].disabled:
			return false
		b[0].pressed.emit()
		return true
	var small: Array = []
	var seen := 0
	for b in world.trips_panel.find_children("*", "Button", true, false):
		seen += int(b.is_visible_in_tree())
		if b.is_visible_in_tree() and (b.size.y < 47.0 or b.size.x < 47.0):
			small.append("%s %s" % [b.name, str(b.size)])
	check(small.is_empty() and seen > 8, "every button of the Trips page is big enough for a thumb %s" % str(small.slice(0, 4)))
	check(world.trips_panel.find_children("How", "Label", true, false).size() == 1, "and it says at the top how it works")
	check(press.call("Join_motor") and sim.trips.parts.get("motor_2", 0) == 1, "Join 2 makes a Motor II")
	for i in 5:
		await process_frame
	check(press.call("Along_pioneer") and world.trips_panel.along == {"engineer": true, "pioneer": false}, "who goes along is a switch")
	for i in 5:
		await process_frame
	check(press.call("Send") and sim.trips.trip["people"].size() == 1, "Send sends them with the Engineer")
	go(sim, 30)
	check(world.save_checkpoint(PLACE), "saved in the middle of it all (%s)" % Save.refused)
	var kept := [sim.out.snapshot(), sim.trips.snapshot(), sim.chores.snapshot(), sim.settlement.land.snapshot()]
	world.queue_free()
	for i in 3:
		await process_frame
	world = MAIN.instantiate()
	world.save_path = PLACE
	world.autosave_enabled = false
	root.add_child(world)
	for i in 5:
		await process_frame
	check(world.load_checkpoint(PLACE), "and loaded")
	sim = world.sim
	var now := [sim.out.snapshot(), sim.trips.snapshot(), sim.chores.snapshot(), sim.settlement.land.snapshot()]
	check(str(now) == str(kept), "loaded: the same people are out%s" % ("" if str(now) == str(kept) else "\n%s\n%s" % [str(now).left(900), str(kept).left(900)]))
	check(wait(sim, 4000, func(): return sim.out.level(s) == 1) < 4000, "the Engineer finishes the land after loading")
	check(home(sim) and sim.trips.parts.get("motor", 0) >= 2, "and the trip comes home with the part more (%s)" % str(sim.trips.parts))
	Save.clear(PLACE)
