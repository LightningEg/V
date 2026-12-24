extends "res://tests/squads_tests.gd"
## Better people (owner, 2026-12-24: "what does each tier do for me?"): work, the Command and Engineer skills, Masters,
## marks and the way to Pioneers. Simulation only; desktop / headless.
## Written with the code; not run before the owner asks for the tests.
const Masters = preload("res://scripts/sim/sim_masters.gd")

func _run() -> void:
	_work()
	_branches()
	_masters()
	_marks()
	_effects()
	_kits()
	_next()
	_saves()
	print("Better people: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func better(tier: String) -> SimWorld:
	var sim := town_of(["shooter", "shooter"])
	sim.housing.settlement_tier = tier
	for w in sim.workers:
		w.earned_tier = tier
		w.tier = tier
	return sim

func _work() -> void:
	var last := 0.0
	for tier in ["survivors", "settlers", "engineers", "pioneers"]:
		var sim := better(tier)
		var now: float = sim.housing.work_bonus(sim.workers[0], "gather")
		check(now > last, "%s do more than the ones before (%.2f)" % [tier.capitalize(), now])
		last = now

func _branches() -> void:
	var sim := better("survivors")
	for good in ["bread", "cloth", "metal", "tools"]:
		sim.inventory.receive_worker(good, 40)
	check(not sim.skills.branch_open("command") and sim.skills.learn("c_march")["reason"] == "First: Settlers.", "Command waits for Settlers")
	sim.housing.settlement_tier = "settlers"
	check(sim.skills.branch_open("command") and sim.skills.learn("c_march")["ok"], "and opens with them")
	check(not sim.skills.branch_open("engineer") and not sim.skills.can_learn_any("engineer"), "Engineer waits for Engineers")
	sim.housing.settlement_tier = "engineers"
	check(sim.skills.branch_open("engineer"), "and opens with them")
	check(sim.skills.branch_open("fight"), "the five old ones are open from the start")

func with_machine(sim, kind: String) -> void:
	var station = load("res://scripts/sim/sim_station.gd").new()
	station.kind = kind
	station.id = kind + "_test"
	sim.stations[station.id] = station

func _masters() -> void:
	var sim := better("engineers")
	check(not sim.masters.choose("workshop")["ok"], "no Master without the building")
	with_machine(sim, "workshop")
	with_machine(sim, "farm")
	sim.workers[1].earned_tier = "pioneers"
	check(sim.masters.choose("workshop")["ok"] and sim.masters.who("workshop") == sim.workers[1], "a Pioneer first for the Workshop")
	check(sim.masters.choose("farm")["ok"] and sim.masters.who("farm") != sim.workers[1], "nobody is Master twice")
	check(sim.masters.pace("workshop") > 1.0 and sim.masters.pace("sawmill") == 1.0, "their machines run faster, others do not")
	check(sim.masters.release("farm")["ok"] and not sim.masters.gives("farm"), "a Master can be freed")
	for w in sim.workers:
		w.earned_tier = "settlers"
	check(not sim.masters.choose("farm")["ok"], "Settlers cannot be Masters")

func _marks() -> void:
	var sim := better("engineers")
	for good in ["steel", "tools", "components"]:
		sim.inventory.receive_worker(good, 40)
	var id: int = sim.gear.worn["weapon"]
	var plain: int = sim.gear.weapon()["damage"]
	check(not sim.gear.improve(id)["ok"], "no mark II without a Master")
	with_machine(sim, "workshop")
	sim.masters.choose("workshop")
	check(sim.gear.improve(id)["ok"] and sim.gear.mark_of(id) == 2 and sim.gear.weapon()["damage"] > plain, "mark II hits harder (%d, %d)" % [plain, sim.gear.weapon()["damage"]])
	check(sim.gear.name_of(id) == "Machete II", "and says so")
	check(not sim.gear.improve(id)["ok"], "mark III waits for a Pioneer")
	sim.masters.who("workshop").earned_tier = "pioneers"
	check(sim.gear.improve(id)["ok"] and not sim.gear.improve(id)["ok"], "then it is made, and there is no fourth")
	check(not sim.gear.buy("hard")["ok"], "hard plates wait for a Master of the Smelter")

func _effects() -> void:
	var sim := better("engineers")
	var u = dummy(sim, Vector3(15, 0, 14), "bearer")
	u.face(Vector3(-1, 0, 0))
	sim.combat.hit_enemy(u, 20, Vector3(13, 0, 14), 1.0)
	var before: int = 9999 - u.hp
	sim.skills.perks["e_crack"] = 3
	sim.skills._apply()
	sim.combat.hit_enemy(u, 20, Vector3(13, 0, 14), 1.0)
	check(9999 - u.hp - before > before, "Shell breaker: a shield stops less")
	with_machine(sim, "ammo_bench")
	sim.masters.choose("ammo_bench")
	sim.combat._collect()
	var hp: int = u.hp
	sim.combat._strike(Vector3(13, 0, 14), Vector3(1, 0, 0), sim.gear.rule("rifle"), 20, 8.0, u, 1.0, {"type": "hero"})
	check(hp - u.hp == 20, "the Master of the Ammo bench: shots go through")
	sim.skills.perks["c_squads"] = 2
	sim.skills.perks["c_size"] = 3
	sim.skills.perks["c_food"] = 2
	sim.skills._apply()
	check(sim.squads.slots() == 3 and sim.squads.price(4) == {"bread": 4}, "Command: three squads, half the bread")

func _kits() -> void:
	var sim := better("engineers")
	with_machine(sim, "herb_garden")
	sim.masters.choose("herb_garden")
	var nest := near_nest(sim)
	sim.settlement.revealed[nest["section"]] = true
	send(sim, nest["section"], 2)
	var crew: Array = sim.guards.units.duplicate()
	for g in crew:
		g.position = nest["center"]
	sim.combat.hurt_guard(crew[0], 9999)
	check(sim.guards.units.has(crew[0]) and crew[0].squad == 0, "the first who falls is carried home")
	sim.combat.hurt_guard(crew[1], 9999)
	check(not sim.guards.units.has(crew[1]), "the second is not")
	var seen := steps(sim, 0.2)
	check(sim.squads.squads.is_empty() and seen.any(func(e): return e["type"] == "squad_home" and e["back"] == 1), "one of two came back")

func _next() -> void:
	var sim := better("survivors")
	check(sim.housing.next_tier()["next"] == "settlers" and sim.housing.next_tier()["needs"].size() == 1, "one thing is needed for Settlers")
	sim.housing.settlement_tier = "engineers"
	var next: Dictionary = sim.housing.next_tier()
	check(next["next"] == "pioneers" and next["needs"].size() == 3 and not next["gives"].is_empty(), "three for Pioneers, and it says what for")
	sim.housing.settlement_tier = "pioneers"
	check(sim.housing.next_tier()["next"] == "", "after Pioneers there is no next")

func _saves() -> void:
	var sim := better("engineers")
	check(sim.masters.snapshot().is_empty(), "without Masters nothing is saved about them")
	with_machine(sim, "workshop")
	sim.masters.choose("workshop")
	var record: Dictionary = sim.masters.snapshot()
	var content: Dictionary = sim.config["content"]
	check(Masters.valid_data(record, content, sim.workers.size()), "a Master can be saved")
	for wrong in [{"workshop": 99}, {"castle": 0}, {"workshop": 0, "farm": 0}, {"workshop": "Ada"}, []]:
		check(not Masters.valid_data(wrong, content, sim.workers.size()), "a broken record is refused (%s)" % str(wrong))
	var items: Dictionary = sim.gear.snapshot()
	items["items"][sim.gear.worn["weapon"]]["mark"] = 3
	check(Gear.valid_data(items, content["combat"]), "a mark is saved with its weapon")
	items["items"][sim.gear.worn["weapon"]]["mark"] = 4
	check(not Gear.valid_data(items, content["combat"]), "there is no mark IV")
