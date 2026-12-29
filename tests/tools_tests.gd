extends "res://tests/cities_tests.gd"
## "WHAT IF" (owner, 2026-12-28: "after you finish review for any gaps we missed using test cases like what if you do x or
## y"). The player's tools of that round (a number of your own for a job, which raw good first, chores, many Engineers at one
## kind of machine, crowds in the attacks) used in every odd way I could think of. Rules first, then the real scene;
## desktop / headless.
const Auto = preload("res://scripts/sim/sim_autostaff.gd")
const Chores = preload("res://scripts/sim/sim_chores.gd")
const Engineers = preload("res://scripts/sim/sim_masters.gd")
const ROOM := "user://tools_tests.save"

func _run() -> void:
	_numbers()
	_newcomers_and_the_dead()
	_raw_goods()
	_engineers()
	_engineers_leave()
	_repairs()
	_upgrades()
	_guns()
	_spare()
	_crowds()
	_records_of_tools()
	_anything_goes()
	await _scene_of_tools()
	print("What if: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## A small working town with automatic jobs and no attacks.
func working(people: int, kinds: Array = ["sawmill", "smelter", "workshop", "kiln"]) -> SimWorld:
	var sim := make(5)
	rich(sim, 400)
	sim.raids.enabled = false
	for kind in kinds:
		sim.settlement.grant_blueprint(kind)
		built(sim, kind, Vector3(6, 0, 6))
	while sim.workers.size() < people and sim.debug_admit_survivor() >= 0:
		pass
	jobs(sim, "auto", {"value": true})
	return sim

func jobs(sim, action: String, more: Dictionary = {}) -> Dictionary:
	return sim.apply({"cmd": "jobs", "action": action}.merged(more))

func go(sim, steps: int) -> void:
	for i in steps:
		sim.step()
		sim.drain_events()

func numbers(sim) -> Dictionary:
	return sim.job_counts()

func _numbers() -> void:
	var sim := working(14)
	var before: int = numbers(sim)["maker"]
	check(jobs(sim, "count", {"job": "maker", "delta": 0})["ok"] and sim.autostaff.enabled and sim.autostaff.fixed == {"maker": before}, "Auto pressed: the number stays as it is and is the player's")
	check(jobs(sim, "count", {"job": "maker", "delta": 1})["ok"] and numbers(sim)["maker"] == before + 1, "+ on a fixed job")
	check(sim.autostaff.enabled, "and the rest stays automatic")
	go(sim, 1300)
	check(numbers(sim)["maker"] == before + 1, "after two minutes it still is")
	# What if all three are the player's?
	jobs(sim, "count", {"job": "gatherer", "delta": 0})
	jobs(sim, "count", {"job": "hauler", "delta": 0})
	var all := numbers(sim)
	check(jobs(sim, "count", {"job": "hauler", "delta": 1})["ok"] == false or numbers(sim)["hauler"] == int(all["hauler"]) + 1, "+ with all three fixed: somebody free comes, or it says so")
	jobs(sim, "let_go", {"job": "hauler"})
	jobs(sim, "count", {"job": "hauler", "delta": 0})
	all = numbers(sim)
	var free: int = all["unassigned"]
	sim.debug_admit_survivor()
	go(sim, 700)
	check(numbers(sim)["unassigned"] == free + 1 and numbers(sim)["maker"] == all["maker"], "with all three fixed a newcomer waits for the player")
	jobs(sim, "let_go", {"job": "gatherer"})
	check(numbers(sim)["unassigned"] == 0, "back to Auto takes everybody who was left over (%s)" % str(numbers(sim)))
	# What if - goes on down to nobody?
	for i in 40:
		jobs(sim, "count", {"job": "maker", "delta": -1})
	check(numbers(sim)["maker"] == 0 and sim.autostaff.fixed["maker"] == 0, "- down to nobody")
	check(not jobs(sim, "count", {"job": "maker", "delta": -1})["ok"], "and not below")
	go(sim, 700)
	check(numbers(sim)["maker"] == 0, "nobody is sent back there")
	for i in 60:
		jobs(sim, "count", {"job": "maker", "delta": 1})
	var c := numbers(sim)
	check(c["maker"] <= sim.workers.size() and sim.autostaff.fixed["maker"] == c["maker"], "+ up to everybody: the number is never more than there are (%s)" % str(c))
	# What if automatic jobs are switched off and on?
	jobs(sim, "auto", {"value": false})
	check(sim.autostaff.fixed.is_empty(), "switched off, no number is kept")
	var by_hand := numbers(sim)
	go(sim, 700)
	check(numbers(sim) == by_hand, "and nobody is moved")
	jobs(sim, "auto", {"value": true})
	check(sim.autostaff.fixed.is_empty() and numbers(sim)["unassigned"] == 0, "on again: all by itself")
	check(not jobs(sim, "count", {"job": "king", "delta": 1})["ok"] and not jobs(sim, "count", {"job": "maker", "delta": 7})["ok"], "nonsense is refused")
	jobs(sim, "auto", {"value": false})
	check(not jobs(sim, "count", {"job": "maker", "delta": 0})["ok"], "by hand there is nothing to fix")
	# What if there is nobody at all, or one person?
	var tiny := working(1, ["sawmill"])
	for w in tiny.workers:
		w.casualty("dead")
		tiny.faction.health[w.recruit_id] = "dead"
	check(not jobs(tiny, "count", {"job": "maker", "delta": 1})["ok"], "nobody lives here: + says so")
	go(tiny, 50)
	check(tiny.autostaff.enabled, "and the town goes on")

func _newcomers_and_the_dead() -> void:
	var sim := working(16)
	for i in 3:
		jobs(sim, "count", {"job": "hauler", "delta": 1})
	var want: int = numbers(sim)["hauler"]
	# What if Haulers die?
	var gone := 0
	for w in sim.workers:
		if gone < 2 and w.requested_role == "hauler":
			sim.faction.health[w.recruit_id] = "dead"
			w.casualty("dead")
			gone += 1
	go(sim, 30)
	check(gone == 2 and numbers(sim)["hauler"] == want, "two Haulers died: others take their place (%d, want %d)" % [numbers(sim)["hauler"], want])
	# What if fewer people are left than the number says?
	for w in sim.workers:
		if w.recruit_id > 1:
			sim.faction.health[w.recruit_id] = "dead"
			w.casualty("dead")
	go(sim, 30)
	var c := numbers(sim)
	check(c["hauler"] <= 2 and sim.autostaff.fixed["hauler"] == want, "with two people left the number is kept for later")
	for i in 12:
		sim.debug_admit_survivor()
	go(sim, 700)
	check(numbers(sim)["hauler"] == want, "and holds again once there are enough (%s)" % str(numbers(sim)))
	# What if somebody is pinned to a machine, given a person's job by name, or made a Trader?
	var station: String = sim.machine_ids()[0]
	check(jobs(sim, "workplace", {"id": 0, "target": station})["ok"] and sim.autostaff.enabled, "a pin leaves the automatic jobs on")
	go(sim, 700)
	check(sim.workers[0].workplace == station and sim.workers[0].requested_role == "maker", "and the pinned person stays")
	jobs(sim, "count", {"job": "maker", "delta": 0})
	while jobs(sim, "count", {"job": "maker", "delta": -1})["ok"]:
		pass
	check(numbers(sim)["maker"] == 1, "a number never takes a pinned person away")

func _raw_goods() -> void:
	var sim := working(12, ["sawmill", "smelter"])
	check(jobs(sim, "gather", {"good": "wood", "value": "high"})["ok"] and sim.job_board.raw_marks == {"wood": "high"}, "wood first")
	check(not jobs(sim, "gather", {"good": "metal", "value": "high"})["ok"] and not jobs(sim, "gather", {"good": "wood", "value": "never"})["ok"], "only raw goods, only the three marks")
	for good in ["wood", "scrap", "food"]:
		sim.inventory._take(good, sim.inventory.stock_of(good))
	for i in 12:
		sim.faction.assign(i, "gatherer")
		sim.workers[i].request_role("gatherer")
	jobs(sim, "auto", {"value": false})
	var was: Dictionary = sim.facts.gathered.duplicate()
	go(sim, 900)
	var got := {}
	for good in ["wood", "scrap", "food"]:
		got[good] = int(sim.facts.gathered.get(good, 0)) - int(was.get(good, 0))
	check(got["wood"] > got["scrap"] + got["food"], "First: most of what comes in is wood (%s)" % str(got))
	# What if the first one cannot be had at all?
	for id in sim.fields.nodes:
		if sim.fields.nodes[id]["kind"] == "wood":
			sim.fields.nodes[id]["units"] = 0
	was = sim.facts.gathered.duplicate()
	go(sim, 900)
	check(int(sim.facts.gathered.get("scrap", 0)) + int(sim.facts.gathered.get("food", 0)) > int(was.get("scrap", 0)) + int(was.get("food", 0)), "no tree left: they gather something else")
	# What if every one is First, or every one Last?
	for value in ["high", "low"]:
		for good in ["wood", "scrap", "food"]:
			jobs(sim, "gather", {"good": good, "value": value})
		was = sim.facts.gathered.duplicate()
		go(sim, 600)
		check(sim.facts.gathered != was, "all three %s: they go on as if there were no marks" % value)
	for good in ["wood", "scrap", "food"]:
		jobs(sim, "gather", {"good": good, "value": "normal"})
	check(sim.job_board.raw_marks.is_empty(), "Normal leaves nothing behind")

func engineers(kinds: Array, people: int) -> SimWorld:
	var sim := working(people, kinds)
	sim.inventory.set_holder_capacity("hq", 20000)
	sim.housing.settlement_tier = "engineers"
	for w in sim.workers:
		w.earned_tier = "engineers"
	return sim

func _engineers() -> void:
	var sim := engineers(["sawmill", "kiln"], 20)
	# The owner's case: more Engineers than kinds of machine.
	for i in 2:
		sim.apply({"cmd": "master", "action": "choose", "kind": sim.masters.kinds()[i]})
	check(sim.masters.free_for("").size() == 18, "every kind has its Master, the others are free")
	var before: float = sim.masters.pace("sawmill")
	for i in 18:
		sim.masters.choose("sawmill")
	check(sim.masters.free_for("").is_empty() and sim.masters.team("sawmill").size() == 19, "all of them can be put on one kind")
	check(sim.masters.pace("sawmill") > before and not sim.masters.choose("sawmill")["ok"], "it runs faster for each, and nobody is there twice")
	# Many, few, or no goods to spare.
	sim.inventory.receive_worker("planks", 4000)
	sim.inventory.receive_worker("furniture", 4000)
	for i in 1200:
		sim.step()
		sim.drain_events()
	var done: int = sim.masters.improved("sawmill")
	check(done >= 2, "they go on improving it (%d in two minutes)" % done)
	var cost: Dictionary = sim.masters.next_cost("sawmill")
	for good in cost:
		sim.inventory._take(good, sim.inventory.available(good))
		sim.inventory.receive_worker(good, sim.chores.leave)
	sim.masters.better["sawmill"] = [done, 0.0, false]
	var stock := {}
	sim.autostaff.set_enabled(false)
	var kept := true
	for i in 300:
		stock = {}
		for good in cost:
			stock[good] = sim.inventory.available(good)
		var paid: bool = sim.masters.better["sawmill"][2]
		sim.step()
		sim.drain_events()
		if not paid and sim.masters.better["sawmill"][2]:
			kept = kept and cost.keys().all(func(good): return int(stock[good]) >= int(cost[good]) + sim.chores.leave)
	check(kept, "without goods to spare they wait, and what the player keeps is left alone")
	# What if the machines are torn down?
	for b in sim.settlement.buildings.duplicate():
		if b["kind"] == "sawmill":
			sim.settlement.demolish(b["anchor"])
	for id in sim.stations.keys():
		if sim.stations[id].kind == "sawmill":
			sim.stations.erase(id)
	sim.inventory.receive_worker("planks", 4000)
	sim.inventory.receive_worker("furniture", 4000)
	sim.masters.better["sawmill"] = [done, 0.0, false]
	for i in 60:
		sim.masters._improve()
	check(not sim.masters.better["sawmill"][2] and sim.masters.better["sawmill"][1] == 0.0, "no sawmill stands: nothing is taken for one")
	var row: Array = sim.masters.view().filter(func(r): return r["kind"] == "sawmill")
	check(row.size() == 1 and row[0]["gone"] and row[0]["team"] == 19, "but its Engineers are still shown, so they can be freed")
	check(not sim.masters.choose("sawmill")["ok"], "nobody more can be sent there")
	while sim.masters.release("sawmill")["ok"]:
		pass
	check(sim.masters.free_for("").size() == 19 and sim.masters.view().size() == 1, "all freed, the row is gone")
	check(sim.masters.improved("sawmill") == done, "what was improved is still known for the next sawmill")
	# Every kind of machine can be improved, and the cost never stops the game.
	var bad := ""
	for b in sim.config["content"]["buildings"]["buildings"]:
		if b.has("station"):
			for many in [0, 1, 50, 300]:
				sim.masters.better[b["id"]] = [many, 0.0, false]
				var c: Dictionary = sim.masters.next_cost(b["id"])
				if c.is_empty() or c.values().any(func(v): return v < 1) or not is_finite(sim.masters.next_seconds(b["id"])):
					bad += "%s %d %s " % [b["id"], many, str(c)]
	check(bad == "", "every kind has a next improvement, however many there were " + bad)

func _engineers_leave() -> void:
	var sim := engineers(["sawmill"], 6)
	for i in 4:
		sim.masters.choose("sawmill")
	var team: Array = sim.masters.team("sawmill").duplicate()
	# What if the Master dies?
	sim.faction.health[team[0]] = "dead"
	sim.workers[team[0]].casualty("dead")
	go(sim, 60)
	check(sim.masters.team("sawmill") == team.slice(1) and sim.masters.gives("sawmill"), "the Master dies: the next one takes over")
	sim.faction.health[team[2]] = "dead"
	sim.workers[team[2]].casualty("dead")
	go(sim, 60)
	check(sim.masters.team("sawmill") == [team[1], team[3]], "a further one dies: only they are gone")
	sim.masters.release("sawmill")
	check(sim.masters.team("sawmill") == [team[1]] and sim.masters.gives("sawmill"), "− frees the last who came, the Master last of all")
	sim.masters.choose("sawmill")
	# What if they go to the second city?
	for w in sim.workers:
		if w.health_status == "healthy" and not sim.masters.team("sawmill").has(w.recruit_id):
			w.earned_tier = "settlers"
	var now: Array = sim.masters.team("sawmill").duplicate()
	sim.cities._leaves(sim.workers[now[1]])
	check(sim.masters.team("sawmill") == [now[0]], "a further Engineer who leaves for good is on no list any more")
	sim.cities._leaves(sim.workers[now[0]])
	check(sim.masters.team("sawmill").is_empty() and not sim.masters.gives("sawmill"), "nor is a Master")
	# And a newcomer in the place of somebody who died is no Engineer.
	var other := engineers(["sawmill"], 4)
	other.masters.choose("sawmill")
	var id: int = other.masters.masters["sawmill"]
	other.workers[id].earned_tier = "survivors"
	go(other, 60)
	check(not other.masters.gives("sawmill"), "a newcomer does not inherit the place of the dead")

func _chore(sim, name: String, value: bool = true) -> void:
	sim.apply({"cmd": "chores", "name": name, "on": value})

func _repairs() -> void:
	var sim := working(4, ["sawmill"])
	check(not ["repair", "arm", "upgrade", "engineers", "trips"].any(func(name): return sim.chores.on.has(name)), "nothing that costs something is done by itself until the player says so")
	var id: int = sim.gear.add("rifle")
	sim.gear.worn["weapon"] = id
	var full: int = sim.gear.most_wear(id)
	sim.gear.items[id]["wear"] = int(full * 0.7)
	var worn: float = sim.gear.left(id)
	go(sim, 120)
	check(sim.gear.left(id) == worn and worn < 0.6, "switched off a worn rifle stays worn (%.2f)" % worn)
	_chore(sim, "repair")
	var cost: Dictionary = sim.gear.repair_cost(id)
	# What if there is not enough?
	for good in cost:
		sim.inventory._take(good, sim.inventory.available(good))
		sim.inventory.receive_worker(good, sim.chores.leave + int(cost[good]) - 1)
	var held: Dictionary = {}
	for good in cost:
		held[good] = sim.inventory.available(good)
	for i in 4:
		sim.chores._repair()
	check(sim.gear.left(id) == worn and cost.keys().all(func(good): return sim.inventory.available(good) == held[good]), "one short of what stays: nothing is taken")
	sim.apply({"cmd": "chores", "leave": 0})
	sim.chores._repair()
	check(sim.gear.left(id) > 0.99, "told to leave nothing, it is repaired")
	check(not sim.apply({"cmd": "chores", "leave": 33})["ok"] and not sim.apply({"cmd": "chores", "name": "dance", "on": true})["ok"], "nonsense is refused")
	sim.gear.items[id]["wear"] = int(full * 0.1)
	var scratch: float = sim.gear.left(id)
	sim.chores._repair()
	check(sim.gear.left(id) == scratch, "a scratch is not repaired")

func _upgrades() -> void:
	var sim := working(6, ["sawmill", "kiln"])
	sim.housing.settlement_tier = "pioneers"
	sim.settlement.tier = "pioneers"
	sim.inventory.set_holder_capacity("hq", 40000)
	rich(sim, 3000)
	go(sim, 400)
	check(sim.settlement.sites.is_empty(), "switched off nothing is upgraded")
	_chore(sim, "upgrade")
	var most := 0
	var levels := 0
	var seen_over := false
	for i in 6000:
		sim.step()
		sim.drain_events()
		most = maxi(most, sim.settlement.sites.size())
		if i % 100 == 0:
			rich(sim, 3000)
	for b in sim.settlement.buildings:
		levels = maxi(levels, int(b.get("level", 1)))
		seen_over = seen_over or int(b.get("level", 1)) > sim.settlement.max_level(b["kind"])
	check(levels > 1 and most == 1, "one machine at a time goes up (level %d, %d at once)" % [levels, most])
	check(not seen_over, "never above the highest level")
	# What if everything is at the top?
	for b in sim.settlement.buildings:
		b["level"] = sim.settlement.max_level(b["kind"])
	sim.sync_stations()
	sim.settlement.sites.clear()
	sim.sync_sites()
	go(sim, 300)
	check(sim.settlement.sites.is_empty(), "all at the top: nothing more, and no error")
	# What if the player has something in line?
	for b in sim.settlement.buildings:
		b["level"] = 1
	sim.settlement.raises.append({"id": "raise_x", "kind": "sawmill", "anchor": Vector2i(0, 0)})
	sim.chores._upgrade()
	check(sim.settlement.sites.is_empty(), "the player's own plans go first")
	sim.settlement.raises.clear()
	for good in Ledger.KINDS:
		sim.inventory._take(good, sim.inventory.stock_of(good))
	sim.chores._upgrade()
	check(sim.settlement.sites.is_empty(), "an empty store: nothing is begun")

func _guns() -> void:
	var sim := town_of(["shooter", "tank"])
	_chore(sim, "arm")
	go(sim, 60)
	check(sim.guards.units.size() == 2, "no gun in the store: the Guards stay as they are")
	for i in 2:
		sim.gear.items[sim.gear.add("rifle")]["mark"] = 2
	go(sim, 120)
	check(sim.gear.arm_plan().is_empty(), "better guns in the store go to the Guards")
	var mine: int = sim.gear.worn["weapon"]
	check(sim.gear.items.has(mine) and sim.guards.units.all(func(g): return not ("item" in g) or g.item != mine), "never the one the hero holds")
	# Free Engineers find a place.
	var town := engineers(["sawmill", "kiln", "smelter"], 9)
	_chore(town, "engineers")
	go(town, 700)
	var sizes: Array = town.masters.kinds().map(func(kind): return town.masters.team(kind).size())
	check(town.masters.free_for("").is_empty() and sizes.max() - sizes.min() <= 1, "free Engineers are spread evenly (%s)" % str(sizes))
	town.masters.release("kiln")
	_chore(town, "engineers", false)
	var free: int = town.masters.free_for("").size()
	go(town, 200)
	check(town.masters.free_for("").size() == free, "switched off, whoever is freed stays free")
	var early := working(4, ["sawmill"])
	_chore(early, "engineers")
	go(early, 120)
	check(early.masters.masters.is_empty(), "before there are Engineers nothing happens")

func _spare() -> void:
	var sim := working(4, ["sawmill"])
	sim.apply({"cmd": "chores", "leave": 50})
	for good in ["planks"]:
		sim.inventory._take(good, sim.inventory.available(good))
		sim.inventory.receive_worker(good, 100)
	var need: int = int(sim.job_board.pending_need().get("planks", 0))
	check(sim.chores.spare({"planks": 50 - need}) and not sim.chores.spare({"planks": 51 - need}), "what is left over is counted to the unit")
	check(sim.apply({"cmd": "jobs", "action": "safe", "good": "planks", "amount": 80})["ok"], "80 planks kept safe")
	check(sim.job_board.safe_of("planks") > 50 and not sim.chores.spare({"planks": 100 - sim.job_board.safe_of("planks") + 1}), "a higher number the player keeps safe counts instead (%d)" % sim.job_board.safe_of("planks"))
	check(sim.chores.spare({}), "what costs nothing can always be done")

func _crowds() -> void:
	var sim := town_of([])
	sim.settlement.land.number = 7
	var raids = sim.raids
	raids.clock = 2400.0
	var harder := ""
	for level in range(1, 11):
		raids.danger = float(level) - 0.5
		for count in 8:
			raids.count = count
			var points := 14 + level * 9
			var few: Array = raids.party(points, 40.0)
			var each: int = raids.crowd_of(few, raids.level_in(0.0))
			var many: Array = raids.in_crowd(few, each)
			if level == 1 and each != 1:
				harder += "crowd at level 1 "
			if few.size() <= 40 and many.size() > 40:
				harder += "too many: %d " % many.size()
			var sum := [0.0, 0.0, 0.0, 0.0]
			for k in few:
				var f: Array = raids.figures(k, raids._scale(points), 40.0)
				sum[0] += f[0]
				sum[1] += f[1]
			for k in many:
				var f: Array = raids.figures(k, raids._scale(points), 40.0, each)
				sum[2] += f[0]
				sum[3] += f[1]
			if sum[2] > sum[0] or sum[3] > sum[1]:
				harder += "level %d: %s " % [level, str(sum)]
	check(harder == "", "a crowd has never more health nor hits harder in all than the few did, and never more than 40 come " + harder)
	raids.danger = 5.5
	raids.count = 0
	raids.wait = 60.0
	var told: Dictionary = raids.coming()
	var faces: Dictionary = raids.faces(told)
	raids._arrive()
	var each_now: int = raids.raid["crowd"]
	check(each_now > 1 and raids.queue.size() == raids.raid["pushes"].reduce(func(a, b): return a + b, 0), "a real attack comes as a crowd, in pushes that add up")
	while not raids.queue.is_empty() and raids.units.size() < 12:
		raids._enter(str(raids.queue.pop_front()))
		raids.raid["pushes"] = [raids.queue.size()] if raids.queue.size() > 0 else []
	var walker = raids.units.filter(func(u): return raids.rules()["crowd"]["of"].has(u.kind))[0]
	check(walker.small and faces[walker.kind]["hp"] == walker.max_hp and faces[walker.kind]["damage"] == walker.damage_out, "the page before the attack told their true health and blow")
	# Saved in the middle of it, and a save from before there were crowds.
	var record: Dictionary = raids.snapshot()
	var fight: Dictionary = sim.config["content"]["combat"]
	check(Raids.valid_data(record, fight), "it can be saved in the middle")
	var again := town_of([])
	again.settlement.land.number = 7
	again.raids.restore(record.duplicate(true))
	check(again.raids.snapshot() == record, "and goes on as it was")
	check(again.raids.units[0].radius == raids.units[0].radius, "as small as before")
	var old := record.duplicate(true)
	old["raid"].erase("crowd")
	for u in old["units"]:
		u.erase("small")
	check(Raids.valid_data(old, fight), "an attack saved before still loads")
	again.raids.restore(old)
	go(again, 20)
	check(again.raids.units.all(func(u): return not u.small or u.band), "and nobody in it shrinks")
	for wrong in [0, 11, "many", 2.0]:
		var broken := record.duplicate(true)
		broken["raid"]["crowd"] = wrong
		check(not Raids.valid_data(broken, fight), "a broken one is refused (%s)" % str(wrong))
	# What comes out of a Brood mother is no part of the crowd, before a save as after it.
	raids.hatch(walker, "walker", 2)
	check(not raids.units[-1].small, "a hatched Walker is a whole one")

func _records_of_tools() -> void:
	var sim := engineers(["sawmill", "kiln"], 14)
	check(sim.chores.snapshot().is_empty(), "never used: nothing is saved about chores")
	for i in 5:
		sim.masters.choose("sawmill")
	sim.masters.better["sawmill"] = [3, 12.5, true]
	var content: Dictionary = sim.config["content"]
	var many: int = sim.workers.size()
	var record: Dictionary = sim.masters.snapshot()
	check(Engineers.valid_data(record, content, many), "many Engineers at one kind can be saved")
	var twin := engineers(["sawmill", "kiln"], 14)
	twin.masters.restore(record.duplicate(true))
	check(twin.masters.snapshot() == record and twin.masters.pace("sawmill") == sim.masters.pace("sawmill"), "and come back the same")
	check(Engineers.valid_data({"sawmill": 1}, content, many), "a save from before loads")
	for wrong in [{"+helpers": {"sawmill": [1]}}, {"sawmill": 1, "+helpers": {"sawmill": [1]}}, {"sawmill": 1, "+helpers": {"sawmill": []}}, {"sawmill": 1, "+helpers": {"sawmill": [2, 2]}}, {"sawmill": 1, "+helpers": {"sawmill": [99]}}, {"sawmill": 1, "+helpers": [2]},
			{"+better": {"sawmill": [1, 2.0]}}, {"+better": {"sawmill": [-1, 2.0, false]}}, {"+better": {"sawmill": [1, INF, false]}}, {"+better": {"castle": [1, 2.0, false]}}]:
		check(not Engineers.valid_data(wrong, content, many), "refused: %s" % str(wrong))
	for name in Chores.NAMES:
		_chore(sim, name)
	sim.apply({"cmd": "chores", "leave": 100})
	record = sim.chores.snapshot()
	twin.chores.restore(record)
	check(Chores.valid_data(record) and twin.chores.snapshot() == record and Chores.valid_data({}), "the chores come back")
	for wrong in [{"on": ["dance"], "leave": 20}, {"on": [], "leave": 21}, {"on": "repair", "leave": 20}, {"leave": 20}, [], 7]:
		check(not Chores.valid_data(wrong), "refused: %s" % str(wrong))
	# How long the ways of today were is saved: the jobs go by it (sim_tests found that it was not).
	sim.facts.record_trip("wood", 31.5)
	var facts: Dictionary = sim.facts.snapshot()
	twin.facts.restore(facts.duplicate(true))
	check(facts["today"]["wood"] == [31.5] and sim.facts.valid_data(facts) and twin.facts.snapshot() == facts, "today's trips come back")
	for wrong in [{"gold": [1.0]}, {"wood": [-1.0]}, {"wood": ["x"]}, []]:
		check(not sim.facts.valid_data(facts.merged({"today": wrong}, true)), "refused: %s" % str(wrong))
	jobs(sim, "count", {"job": "hauler", "delta": 0})
	go(sim, 400)
	record = sim.autostaff.snapshot()
	check(Auto.valid_data(record) and record.has("fixed") and record.has("seen"), "numbers of your own and what was learned are saved")
	twin.autostaff.restore(record.duplicate(true))
	check(twin.autostaff.snapshot() == record, "and come back")
	check(Auto.valid_data({"enabled": true, "balances": 3}), "a save from before loads")
	for wrong in [{"fixed": {"king": 1}}, {"fixed": {"maker": -1}}, {"fixed": {"maker": 1.5}}, {"fixed": []}, {"trips": {"wood": 0.0}}, {"trips": {"gold": 3.0}}, {"seen": [1, 2, 3]}, {"seen": [{}, {}, 1]}]:
		check(not Auto.valid_data({"enabled": true, "balances": 0}.merged(wrong)), "refused: %s" % str(wrong))

## Everything at once, in no order: whatever is pressed, the books must be right and the town can be saved.
func _anything_goes() -> void:
	for seed_value in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + seed_value
		var sim := engineers(["sawmill", "kiln", "smelter", "workshop"], 18)
		sim.masters.view()
		var trouble := ""
		var refused := 0
		for i in 500:
			var job: String = ["gatherer", "hauler", "maker", "trader"][rng.randi() % 4]
			var kind: String = ["sawmill", "kiln", "smelter", "workshop"][rng.randi() % 4]
			var good: String = ["wood", "scrap", "food"][rng.randi() % 3]
			var r: Dictionary = {"ok": true}
			match rng.randi() % 14:
				0, 1, 2: r = jobs(sim, "count", {"job": job, "delta": rng.randi() % 3 - 1})
				3: jobs(sim, "let_go", {"job": job})
				4: r = jobs(sim, "gather", {"good": good, "value": ["high", "normal", "low"][rng.randi() % 3]})
				5: r = jobs(sim, "auto", {"value": rng.randf() < 0.8})
				6, 7: r = sim.apply({"cmd": "master", "action": "choose", "kind": kind})
				8: r = sim.apply({"cmd": "master", "action": "free", "kind": kind})
				9: _chore(sim, Chores.NAMES[rng.randi() % 4], rng.randf() < 0.6)
				10: sim.apply({"cmd": "chores", "leave": Chores.LEAVES[rng.randi() % 6]})
				11: jobs(sim, "workplace", {"id": rng.randi() % sim.workers.size(), "target": "" if rng.randf() < 0.6 else sim.machine_ids()[0]})
				12:
					var w = sim.workers[rng.randi() % sim.workers.size()]
					if sim.workers.filter(func(x): return x.health_status == "healthy").size() > 8:
						sim.faction.health[w.recruit_id] = "dead"
						w.casualty("dead")
				13:
					var id: int = sim.debug_admit_survivor()
					if id >= 0 and rng.randf() < 0.5:
						sim.workers[id].earned_tier = "engineers"
			refused += int(not r["ok"])
			go(sim, rng.randi() % 25)
			var c := numbers(sim)
			var healthy: int = sim.workers.filter(func(x): return x.health_status == "healthy").size()
			if c.values().reduce(func(a, b): return a + b, 0) != healthy:
				trouble += "%d: %s of %d; " % [i, str(c), healthy]
			if sim.inventory.stock_snapshot().values().any(func(v): return v < 0):
				trouble += "%d: below nothing; " % i
			if not Engineers.valid_data(sim.masters.snapshot(), sim.config["content"], sim.workers.size()) or not Auto.valid_data(sim.autostaff.snapshot()) or not Chores.valid_data(sim.chores.snapshot()):
				trouble += "%d: cannot be saved; " % i
			var both := {}
			for k in sim.masters.masters:
				for id in sim.masters.team(k):
					if both.has(id):
						trouble += "%d: %d is there twice; " % [i, id]
					both[id] = true
		check(trouble == "" and refused > 0, "500 taps in no order (%d): people, goods and saves are right %s" % [seed_value, trouble.left(300)])

## The real scene: the page shows it, the buttons do it, and a loaded game goes on with it.
func _scene_of_tools() -> void:
	Save.clear(ROOM)
	world = MAIN.instantiate()
	world.save_path = ROOM
	world.autosave_enabled = false
	world.start_land = 7
	root.add_child(world)
	for i in 5:
		await process_frame
	world.set_free_play(true)
	world.close_guide()
	var sim = world.sim
	sim.raids.enabled = false
	for i in 8:
		sim.debug_admit_survivor()
	jobs(sim, "auto", {"value": true})
	world.world_screens.set_management(world, true, "faction")
	for i in 5:
		await process_frame
	var press := func(name: String) -> bool:
		var b: Array = world.find_children(name, "Button", true, false)
		if b.is_empty() or b[0].disabled:
			return false
		b[0].pressed.emit()
		return true
	var before: Dictionary = sim.job_counts()
	check(press.call("Own_hauler") and sim.autostaff.fixed == {"hauler": before["hauler"]}, "Auto beside Haulers: the number is the player's now (%s)" % str(sim.autostaff.fixed))
	for i in 40:
		await process_frame
	check(press.call("Own_hauler") and sim.autostaff.fixed.is_empty(), "pressed again it is the town's")
	check(press.call("Own_maker") and press.call("Raw_wood") and sim.job_board.raw_marks == {"wood": "high"}, "one tap: wood first")
	for i in 40:
		await process_frame
	press.call("Raw_wood")
	check(sim.job_board.raw_marks == {"wood": "low"}, "another: wood last")
	check(press.call("Chore_repair") and sim.chores.on.has("repair"), "a chore is switched on")
	for i in 40:
		await process_frame
	check(press.call("LeaveMore") and sim.chores.leave == 50, "and more stays in the store")
	for i in 40:
		await process_frame
	var small: Array = []
	var seen := 0
	for b in world.faction_panel.panel.find_children("*", "Button", true, false):
		seen += int(b.is_visible_in_tree())
		if b.is_visible_in_tree() and (b.size.y < 47.0 or b.size.x < 47.0):
			small.append("%s %s" % [b.name, str(b.size)])
	check(small.is_empty() and seen > 15, "every button is big enough for a thumb %s" % str(small.slice(0, 4)))
	check(world.save_checkpoint(ROOM), "the town is saved (%s)" % Save.refused)
	var kept := [sim.autostaff.fixed.duplicate(), sim.job_board.raw_marks.duplicate(), sim.chores.snapshot(), sim.job_counts()]
	world.queue_free()
	for i in 3:
		await process_frame
	world = MAIN.instantiate()
	world.save_path = ROOM
	world.autosave_enabled = false
	root.add_child(world)
	for i in 5:
		await process_frame
	check(world.load_checkpoint(ROOM), "and loaded")
	sim = world.sim
	var now := [sim.autostaff.fixed, sim.job_board.raw_marks, sim.chores.snapshot(), sim.job_counts()]
	check(now == kept, "loaded: the same numbers, marks and chores (%s, before %s)" % [str(now), str(kept)])
	go(sim, 700)
	check(sim.job_counts()["maker"] == int(kept[0]["maker"]) and sim.job_board.raw_marks == kept[1], "and a minute later they still hold")
	Save.clear(ROOM)
