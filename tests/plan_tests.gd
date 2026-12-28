extends SceneTree
## What sets things off, and the parts that make a run go somewhere (owner, 2026-12-27: "fix all"; "how things are
## triggered, so I can plan ahead"): danger levels, steps to the Warden with gifts, his weak spot, village swaps, land
## with jobs and a second square, the Plan page, and what goes in and out a minute ("Anno has input and output").
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const PlanPage = preload("res://scripts/ui/plan_page.gd")
const InOut = preload("res://scripts/ui/in_out.gd")
const SectionCard = preload("res://scripts/ui/section_card.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Land = preload("res://scripts/sim/sim_land.gd")
const MAIN := preload("res://scenes/main.tscn")
const SAVE_PATH := "user://plan_tests.save"
var n := 0
var fail := 0
var cfg: Dictionary

func check(ok: bool, what: String) -> void:
	n += 1
	if not ok:
		fail += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	cfg = Config.load_data()
	_danger()
	_steps()
	_weak()
	_swaps()
	_jobs()
	_plan()
	_flows()
	await _whole()
	print("Plan: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func make(land: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(cfg, land, land)
	sim.raids.enable()
	return sim

func _danger() -> void:
	var old := make(0)
	old.raids._step_danger(100000.0)
	check(old.raids.level_in(0.0) == 1 and old.raids.view()["danger"].is_empty() and old.raids.figures("walker", 1.0, 90.0)[0] == 40, "the land as it always was has no danger levels")
	var sim := make(151)
	var raids = sim.raids
	check(raids.level_in(0.0) == 1 and is_equal_approx(raids.next_level_in(), 480.0), "a run begins at level 1, the next one comes after 8 minutes")
	raids._step_danger(479.0)
	check(raids.level_in(0.0) == 1 and raids.level_in(2.0) == 2, "one second before it is still 1, and 2 is known ahead")
	raids._step_danger(2.0)
	check(raids.level_in(0.0) == 2, "then it is 2")
	var tough := []
	var points := []
	for level in [1, 4, 7, 10]:
		raids.danger = level - 1.0
		tough.append(raids.figures("walker", 1.0, raids.clock / 60.0)[0])
		points.append(raids.drawn_at(raids.clock))
	check(tough[0] < tough[1] and tough[1] < tough[2] and tough[2] < tough[3] and points[0] < points[1] and points[2] < points[3], "every level makes them tougher and more (%s, %s)" % [str(tough), str(points)])
	raids._step_danger(100000.0)
	check(raids.level_in(0.0) == 10 and not is_finite(raids.next_level_in()), "ten is the end of it")
	var kinds_ok := true
	for level in range(1, 11):
		raids.danger = level - 1.0
		for i in 12:
			raids.count = i
			for kind in raids.party(60, raids.clock / 60.0):
				kinds_ok = kinds_ok and (raids.comes_at(kind) <= level or bool(raids.cfg["enemies"][kind].get("boss", false)))
	check(kinds_ok, "nobody comes before the level that brings that kind")
	raids.danger = 8.0
	raids.count = 0
	check(raids.boss_of(0) != "" and raids.party(40, raids.clock / 60.0).filter(func(k): return bool(raids.cfg["enemies"][k].get("boss", false))).size() == 2, "from level 9 every attack has a boss, and two of them come")
	raids.relief()
	check(raids.level_in(0.0) == 6, "the Warden's fall takes three levels off")
	var before: float = raids._climb(60.0)
	sim.warden.beaten = true
	check(is_equal_approx(raids._climb(60.0), before * 0.5), "and it climbs half as fast then")
	for h in sim.hides.all():
		check(sim.hides.of(h["kind"], int(h["from"]) - 1).is_empty() and not sim.hides.of(h["kind"], int(h["from"])).is_empty() and raids.brings(int(h["from"]))["hides"].size() == 1, "%s gets its thick hide with level %d, told one level ahead" % [h["kind"], int(h["from"])])
	var record: Dictionary = raids.snapshot()
	check(raids.valid_data(record, cfg["content"]["combat"]), "the danger can be saved")
	var parts: Dictionary = raids.parts_of_strength()
	check(absf((parts["time"] + parts["land"] + parts["fresh"]) * parts["danger"] - raids.drawn_at(raids.clock)) < 0.01, "the Plan page's parts add up to the strength")

func _steps() -> void:
	var sim := make(151)
	var steps = sim.steps
	check(steps.now()["id"] == "first" and steps.offer().is_empty(), "the first step is a big attack beaten")
	steps.step()
	check(steps.reached.is_empty(), "nothing is reached for nothing")
	sim.gear.add("shotgun")
	steps.step()
	check(steps.reached.is_empty(), "a later step waits for the one before it")
	sim.raids.beaten = 1
	steps.step()
	steps.step()
	check(steps.reached == ["first", "weapon"] and steps.waiting() == "first", "beaten, and the weapon was there already: two steps, two gifts")
	var offer: Array = steps.offer()
	check(offer.size() == 3 and offer == steps.offer() and range(3).all(func(i): return steps.cfg["gifts"][offer[i]]["group"] == steps.GROUPS[i]), "three gifts to choose from, one of each sort, and the same ones on a second look (%s)" % str(offer))
	check(not steps.take("nothing")["ok"] and not steps.take(steps.cfg["gifts"].keys().filter(func(g): return not g in offer)[0])["ok"], "only what is offered can be taken")
	var fight := str(offer[2])
	var skill := str(steps.cfg["gifts"][fight]["gives"].keys()[0])
	var had: float = sim.skills.power(skill)
	check(sim.apply({"cmd": "gift", "id": fight})["ok"] and is_equal_approx(sim.skills.power(skill), had + float(steps.cfg["gifts"][fight]["gives"][skill][0])) and not sim.skills.has(skill), "a gift works at once and is no learned skill")
	check(steps.waiting() == "weapon" and not fight in steps.offer(), "the next one waits, without what was taken")
	var ok := true
	for gift in steps.cfg["gifts"]: # each of them survives a save
		steps.taken = {"first": gift}
		ok = ok and steps.valid_data(steps.snapshot(), cfg["content"])
	steps.taken = {"first": "crew", "weapon": "crew"}
	check(ok and not steps.valid_data(steps.snapshot(), cfg["content"]), "every gift can be saved, the same one twice cannot")
	check(steps.breaks("hammer") and steps.breaks("rifle") and steps.breaks("launcher") and not steps.breaks("machete"), "a Hammer, guns and Grenades break the shell, a Machete does not")
	check(make(0).steps.now().is_empty(), "no steps in the land as it always was")

func _weak() -> void:
	var seen := {}
	for land in range(1, 60):
		var sim := make(land) if land < 9 else null
		if sim == null:
			break
		seen[sim.warden.weak()] = true
	check(seen.size() >= 2 and not seen.has(""), "the weak spot is another one from run to run (%s)" % str(seen.keys()))
	var sim := make(151)
	var guns: Dictionary = cfg["content"]["combat"]["weapons"]["rifle"]
	var blade: Dictionary = cfg["content"]["combat"]["weapons"]["hammer"]
	var hits := {"guns": sim.warden.weakness({}, guns), "blades": sim.warden.weakness({}, blade), "blasts": sim.warden.weakness({}, {}), "guards": sim.warden.weakness({"type": "guard"}, {"ammo": -1})}
	check(float(hits[sim.warden.weak()]) > 1.3, "what he is weak to hurts him more (%s, %s)" % [sim.warden.weak(), str(hits)])
	check(not sim.warden.weak_known(), "nobody knows it at first")
	sim.neighbors.friendship["timberhold"] = 500
	check(sim.warden.weak_known(), "a Trusted village tells it")

func _swaps() -> void:
	check(make(0).neighbors.swaps.is_empty(), "no swaps in the land as it always was")
	var with_metal := 0
	var good := true
	var worst := INF
	for land in range(1, 41):
		var sim := make(land)
		var nb = sim.neighbors
		good = good and nb.swaps.size() >= 1 and nb.valid_data(nb.snapshot(), nb.data, false, nb.trade)
		for id in nb.swaps:
			var deal: Dictionary = nb.swaps[id]
			good = good and nb.def(id)["wants"].has(deal["takes"]) and nb.def(id)["sells"].has(deal["gives"]) and nb.places[id]["stock"].has(deal["gives"])
			if deal["gives"] == "metal":
				with_metal += 1
				worst = minf(worst, float(nb.base("metal")) - float(nb.buy_price(id, "metal")))
	check(good, "every run has a village that swaps, and it can be saved")
	check(with_metal >= 12 and worst >= 3.0, "metal is what they give most, a third cheaper (%d in 40 runs)" % with_metal)
	var sim := make(151)
	var nb = sim.neighbors
	var id: String = nb.swap_to_come()
	nb.add_swap()
	check(id != "" and nb.swap_of(id)["gives"] == "metal" and nb.places[id]["stock"]["metal"] > 0 and nb.valid_data(nb.snapshot(), nb.data, false, nb.trade), "the gift brings a new deal for metal")
	check(not sim.apply({"cmd": "deal", "action": "swap", "id": id})["ok"], "without a Trading post nobody swaps")
	var before: Dictionary = nb.snapshot()
	before.erase("swaps")
	for v in before["places"]: # a save from before knows none of these goods
		var usual: Dictionary = nb.base_def(nb.data, nb.trade, v, {})
		for g in before["places"][v]["stock"].keys():
			if not usual["sells"].has(g) and not usual["wants"].has(g) and nb.eager_for(v) != g:
				before["places"][v]["stock"].erase(g)
			else:
				before["places"][v]["stock"][g] = mini(before["places"][v]["stock"][g], int(usual["sells"].get(g, usual["wants"].get(g, {"target": 9}))["target"]))
	check(nb.restore(before) and not nb.swaps.is_empty() and nb.swaps.keys().all(func(v): return nb.places[v]["stock"].has(nb.swaps[v]["gives"])), "a save from before gets its deals when it is loaded")

func _rich(sim) -> void:
	sim.neighbors.coins = 5000
	for at in [Vector2i(9, 9), Vector2i(14, 9), Vector2i(9, 14), Vector2i(13, 13), Vector2i(11, 8)]:
		if sim.settlement.give_building("warehouse", at):
			break
	var most: Dictionary = {"scrap": 60, "wood": 80, "food": 40}
	for g in most:
		sim.inventory.receive_worker(g, maxi(0, most[g] - sim.inventory.stock_of(g)))

func _jobs() -> void:
	var sim := make(151)
	var town = sim.settlement
	_rich(sim)
	var target := Vector2i(0, 1)
	for s in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		if town.adjacent(s) and town.with_it(s) != town.NO_SQUARE:
			target = s
			break
	if not town.adjacent(target):
		check(false, "a land to claim")
		return
	var second: Vector2i = town.with_it(target)
	var alone: Dictionary = town._claim_cost(target)
	check(second != town.NO_SQUARE and town.claim_cost(target).keys().all(func(g): return int(town.claim_cost(target)[g]) == ceili(float(alone[g]) * 1.25)), "with a second square a land costs a quarter more")
	var points: int = sim.raids.price_of_land(target)
	var had: int = town.buildings.size()
	var done: Dictionary = sim.apply({"cmd": "strategy", "action": "claim", "id": "stores", "cell": target})
	check(done["ok"] and town.owned.has(target) and town.owned.has(second), "one claim, two squares (%s)" % str(done.get("reason", "")))
	_one_land(sim, target, second)
	check(town.land.job_of(target) == "stores" and town.land.job_of(second) == "stores", "both have the job that was chosen")
	check(town.buildings.size() == had + 1 and town.buildings.back()["kind"] in ["warehouse", "depot"], "it brings one building of its job")
	check(points >= 1, "the card says how much stronger attacks get (+%d)" % points)
	var store: Dictionary = town.buildings.back()
	var plain := int(town.level_spec(store["kind"], 1)["capacity"])
	check(town.holder_capacity_of(store) >= roundi(plain * 1.5) and sim.inventory.holder_capacity(town.holder_id(store["kind"], store["anchor"])) == town.holder_capacity_of(store), "its stores hold half as much again (%d, %d)" % [plain, town.holder_capacity_of(store)])
	had = town.buildings.size()
	check(sim.apply({"cmd": "land_job", "cell": target, "job": "homes"})["ok"] and town.buildings.size() == had, "another job later, and no second building")
	check(town.price("house", target * 8 + Vector2i(3, 3))["planks"] < town.cost("house")["planks"], "Houses cost less there")
	sim.apply({"cmd": "land_job", "cell": target, "job": "work"})
	check(sim.run_factor({"kind": "workshop", "anchor": target * 8}) > 0.0 and town.land.work_factor("loom", target * 8) >= 1.3, "work makes machines faster there")
	sim.apply({"cmd": "land_job", "cell": target, "job": "guard"})
	check(town.land.reach_factor(target * 8) >= 1.2 and town.land.work_factor("loom", target * 8) < 1.3, "guard lets towers reach further, and the work bonus is gone")
	check(not sim.apply({"cmd": "land_job", "cell": Vector2i(5, 5), "job": "work"})["ok"], "only land you own has a job")
	check(town.land.valid_data(town.land.snapshot(), cfg["content"]), "the jobs can be saved")
	var old := make(0)
	check(old.settlement.with_it(Vector2i(0, 1)) == old.settlement.NO_SQUARE and not old.settlement.land.has_jobs(), "none of it in the land as it always was")

## Owner, 2026-12-27: "you are giving me two lands, not a lot of one land".
func _one_land(sim, a: Vector2i, b: Vector2i) -> void:
	var land = sim.settlement.land
	check(land.info(a) == land.info(b) and land.type_of(a) == land.type_of(b) and land.trait_of(a) == land.trait_of(b) and land.squares(a) == [a, b], "both squares are one land: one name, one kind, one trait (%s)" % str(land.info(a)))
	var type: String = land.type_of(a)
	check(land.lands_of([type], {Vector2i(1, 1): true, a: true, b: true}) == 1, "and it counts once")
	sim.apply({"cmd": "land_job", "cell": b, "job": "work"})
	check(land.job_of(a) == "work" and land.job_of(b) == "work", "a new job is for all of it")
	sim.apply({"cmd": "land_job", "cell": a, "job": "stores"})
	var pairs := 0
	var wrong := 0
	for number in range(1, 13):
		var other := make(number)
		var ground = other.settlement.land
		var kinds := {}
		for s in Valley.all_sections():
			var all: Array = ground.squares(s)
			pairs += all.size() - 1
			kinds[ground.type_of(s)] = true
			var nests: int = all.filter(func(at): return not other.nests.nest_at(at).is_empty()).size()
			wrong += int(all.size() > 2 or nests > 1 or not ground.same_belt(all[0], all[-1]) or all.size() == 2 and (all.has(ground.HQ) or all.has(ground.pass_at()) or all.any(func(at): return other.settlement.village_sections.has(at))))
		wrong += int(not Land.valid_data(ground.snapshot(), other.config["content"]) or kinds.size() != 4)
		var home := {}
		for s in Valley.all_sections():
			if Valley.is_home(s) and s != ground.HQ:
				home[ground.type_of(s)] = true
		wrong += int(home.size() < 4)
	check(wrong == 0, "in 12 runs a land is two squares at most, in one belt, with one nest at most, and home keeps every kind (%d wrong)" % wrong)
	# Claimed from its far half, one half still in the fog: refused without goods and nothing is seen; then all of it at once.
	var town = make(19).settlement
	var far := Vector2i(99, 99)
	for s in Valley.all_sections():
		var all: Array = town.land.squares(s)
		if all.size() == 2 and not Valley.is_home(s) and Valley.depth(s) == 1 and town.nest_in(s) == "" and not town.touches(s):
			for d in town.land.STEPS:
				if Valley.is_home(all[1] + d):
					far = s
					town.owned[all[1] + d] = true
	check(far.x < 90, "fixture: a land beside home, from its far half")
	var run := make(19)
	run.settlement.owned.merge(town.owned)
	run.settlement.revealed[far] = true
	var near: Vector2i = run.settlement.land.squares(far)[1]
	run.neighbors.coins = 900
	check(not run.apply({"cmd": "strategy", "action": "claim", "cell": far})["ok"] and not run.settlement.is_revealed(near), "without the goods nothing is claimed and nothing seen")
	_rich(run)
	run.neighbors.coins = 900
	var done: Dictionary = run.apply({"cmd": "strategy", "action": "claim", "cell": far})
	check(done["ok"] and run.settlement.owned.has(far) and run.settlement.owned.has(near) and run.settlement.is_revealed(near), "one claim takes both halves, the near one first (%s)" % str(done["reason"]))
	check(pairs / 2 / 12 >= 16, "most lands have the double space (%d a run)" % (pairs / 2 / 12))

func _plan() -> void:
	var sim := make(151)
	var ids := PlanPage.facts(sim).map(func(row): return row["id"])
	check(["steps", "danger", "attacks", "town", "skills", "villages", "land", "winter"].all(func(id): return id in ids), "the Plan page tells of all that sets things off (%s)" % str(ids))
	check(PlanPage.facts(make(0)).size() >= 4, "it works in every land")
	var page := PlanPage.new()
	root.add_child(page)
	page.show_facts(PlanPage.facts(sim))
	sim.raids.beaten = 1
	sim.steps.step()
	page.show_facts(PlanPage.facts(sim))
	var asked := []
	page.command.connect(func(c): asked.append(c))
	var gifts: Array = page.find_children("Gift_*", "Button", true, false)
	if not gifts.is_empty():
		gifts[0].pressed.emit()
	check(gifts.size() == 3 and asked.size() == 1 and sim.apply(asked[0])["ok"], "a gift is taken with one tap there")
	page.free()
	var advice := []
	for row in PlanPage.facts(sim):
		for text in row["rules"] + [row["next"]]:
			for word in ["Build ", "Hire ", "Walk ", "should", "best", "Try ", "Make "]:
				if str(text).contains(word):
					advice.append(text)
	check(advice.is_empty(), "it says how things are, never what to do (%s)" % str(advice))

## In and out: the figures are what really happens.
func _flows() -> void:
	var sim := make(0)
	var there := ["warehouse", "lumber_yard", "sawmill"].filter(func(kind):
		for i in 256:
			if sim.settlement.give_building(kind, Vector2i(4 + i % 16, 4 + i / 16)):
				return true
		return false)
	check(there.size() == 3, "fixture: a Warehouse, a Lumber Yard and a Sawmill (%s)" % str(there))
	sim.sync_stations()
	sim.step()
	for id in sim.station_ids():
		sim.stations[id].apply_level(sim.settlement.level_spec(sim.stations[id].kind, 2), 2)
	var row := func(good: String) -> Dictionary:
		for r in InOut.town(sim, sim.inventory.KINDS):
			if r["good"] == good:
				return r
		return {}
	check(not row.call("wood")["ready"] and row.call("wood")["can_in"] > 0.0 and row.call("wood")["can_out"] > 0.0, "before anything is measured it tells what could be")
	var saw: String = sim.station_ids().filter(func(id): return sim.stations[id].kind == "sawmill")[0]
	sim.inventory.receive_worker("wood", 40)
	for i in 1801:
		if i % 50 == 0: # nobody carries here
			sim.stations[saw].accept_input("wood", 10)
			for id in sim.station_ids():
				for good in sim.stations[id].output:
					sim.stations[id].take_output(good, 99)
		sim.step()
	var planks: Dictionary = row.call("planks")
	var made: Dictionary = planks["from"][0]
	check(planks["ready"] and made["id"] == "sawmill" and made["count"] == 1 and made["now"] > 0.0 and absf(made["now"] - made["can"]) < made["can"] * 0.15, "a Sawmill that never stops makes what it can (%s)" % str(made))
	var wood: Dictionary = row.call("wood")
	var used: Dictionary = wood["to"].filter(func(r): return r["id"] == "sawmill")[0]
	check(absf(used["now"] - used["can"]) < used["can"] * 0.15 and is_equal_approx(wood["out"], wood["to"].reduce(func(s, r): return s + float(r["now"]), 0.0)), "and uses what it can; the parts add up (%s)" % str(used))
	var before: Dictionary = InOut.machine(sim, saw)
	var next: Dictionary = InOut.at_level(sim, saw, 3)
	var line = sim.stations[saw]
	line.apply_level(sim.settlement.level_spec("sawmill", 3), 3)
	var after: Dictionary = InOut.machine(sim, saw)
	check(next["out"]["planks"] > before["out"]["planks"] and is_equal_approx(next["out"]["planks"], after["out"]["planks"]) and is_equal_approx(next["in"]["wood"], after["in"]["wood"]), "the next level brings just what its card said (%.2f, then %.2f)" % [before["out"]["planks"], after["out"]["planks"]])
	line.paused = true
	check(InOut.machine(sim, saw)["out"]["planks"] == 0.0, "switched off it makes nothing")
	sim.neighbors.coins = 500
	sim.emit_event({"type": "neighbor_trade", "id": "greenrow", "good": "metal", "qty": 6, "coins": -9})
	sim.inventory.transact({"wood": 5}, {})
	check(row.call("metal")["from"].any(func(r): return r["id"] == "trade_in" and r["now"] > 0.0) and row.call("wood")["to"].any(func(r): return r["id"] == "spent" and r["now"] > 0.0), "what is bought and what land or skills cost is in it")

func _whole() -> void:
	var world = MAIN.instantiate()
	world.start_land = 151
	world.save_path = SAVE_PATH
	world.autosave_enabled = false
	Save.clear(SAVE_PATH)
	root.add_child(world)
	for i in 6:
		await physics_frame
	var sim = world.sim
	sim.raids.danger = 3.4
	sim.steps.reached = ["first", "weapon"]
	sim.steps.taken = {"first": "swap", "weapon": "land"}
	sim.neighbors.add_swap()
	sim.skills.gifts_changed()
	_rich(sim)
	for s in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		if world.settlement.adjacent(s) and world.strategy_command("claim", "stores", s):
			break
	check(world.settlement.land.jobs.size() >= 1, "a land is claimed with a job in the real game (%s)" % world.settlement.last_result)
	var data: Dictionary = Save.capture(world).duplicate(true)
	check(not Save.decode(data, world.config).is_empty(), "a whole game with all of it can be saved")
	var staged: Dictionary = Save.decode(data, world.config)
	if not staged.is_empty():
		staged["data"] = data if not staged.has("data") else staged["data"]
		sim.raids.danger = 0.0
		sim.steps.taken = {}
		var jobs: Dictionary = world.settlement.land.jobs.duplicate()
		world._restore_session(staged)
		check(is_equal_approx(world.sim.raids.danger, 3.4) and world.sim.steps.taken == {"first": "swap", "weapon": "land"} and world.settlement.land.jobs == jobs and world.settlement.land_share < 0.8, "and it all comes back: danger, gifts, jobs")
	for s in world.settlement.land.jobs.keys(): # stores of a save from before hold what they always held
		world.settlement.give_job(s, "guard")
	var before: Dictionary = Save.capture(world).duplicate(true)
	before.erase("steps")
	before["raids"].erase("danger")
	before["run_land"].erase("jobs")
	var older: Dictionary = Save.decode(before, world.config)
	check(not older.is_empty(), "a save from before all this still loads")
	world.open_plan()
	for i in 4:
		await physics_frame
	check(world.management_open and world.facts_panel.plan_box.is_visible_in_tree() and world.facts_panel.plan_box.get_child_count() >= 6, "Town, Plan opens and is filled")
	var facts = world.facts_panel
	facts.set_mode(1)
	world._update_hud()
	var row = facts.numbers_box.find_child("Good_wood", true, false)
	check(row != null and row.find_child("In", true, false) != null and row.find_child("Out", true, false) != null, "In / Out has a row for wood")
	if row != null:
		row.pressed.emit()
		world._update_hud()
		check(facts.numbers_box.find_child("Open_wood", true, false) != null, "a tap shows who makes it and who uses it")
	world.set_management(false)
	for s in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		var model: Dictionary = SectionCard.model(world, s)
		if world.settlement.owned.has(s) or world.settlement.adjacent(s):
			check(model.get("tiles", []).size() == 4, "the card of a land shows its four jobs")
	Save.clear(SAVE_PATH)
	world.queue_free()
