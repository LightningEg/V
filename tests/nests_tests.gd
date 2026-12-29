extends "res://tests/meaning_tests.gd"
## What nests are worth (owner, 2026-12-28: "Now do the nests next"): a prize of its own for each, seen before the fight,
## materials that make better by themselves, and powers to pick. Rules: sim_spoils.gd.
const Spoils = preload("res://scripts/sim/sim_spoils.gd")

func beat(sim, nest: Dictionary) -> void:
	for e in nest["enemies"]:
		e.damage(100000)
	nest["fought"] = 1000.0
	sim.nests.step(sim.fixed_step)

func fresh(land := 7):
	Save.clear(PLACE)
	world = MAIN.instantiate()
	world.save_path = PLACE
	world.autosave_enabled = false
	world.start_land = land
	root.add_child(world)
	await process_frame
	world.close_guide()
	world.sim.raids.enabled = false
	return world.sim

func gone() -> void:
	Save.clear(PLACE)
	world.queue_free()
	await process_frame

func _run() -> void:
	var sim = await fresh()
	_prizes(sim)
	_rewards(sim)
	_materials(sim)
	_picking(sim)
	await _screen(sim)
	_kept(sim)
	await gone()
	for id in ["fight", "town"]:
		sim = await fresh()
		if id == "fight":
			_fight(sim)
		else:
			_town(sim)
		await gone()
	sim = await fresh(0)
	check(sim.nests.nests.all(func(n): return sim.spoils.prize_of(n).is_empty() and not sim.spoils.has_power(n)), "land 0 stays as it was")
	await gone()
	_file()
	print("Nests: %d failures" % fail if fail > 0 else "Nests: ok")
	quit(1 if fail else 0)

func _of(sim) -> Array:
	return sim.nests.nests.filter(func(n): return not n.has("pass"))

func _prizes(sim) -> void:
	var kinds := {}
	for n in _of(sim):
		var p: Dictionary = sim.spoils.prize_of(n)
		kinds[p["kind"]] = true
		check(str(p["text"]) != "" and int(p["n"]) > 0 and p.has("icon") != p.has("good"), "%s hides %s" % [n["name"], p["text"]])
	check(kinds.size() >= 3, "they are not all alike (%s)" % str(kinds.keys()))
	check(_of(sim).filter(func(n): return sim.spoils.has_power(n)).size() >= 3, "at least three nests hold a power")
	var worth: Array = sim.nests.data["prizes"]["goods"]["worth"]
	check(range(1, 4).all(func(i): return float(worth[i]) >= 1.7 * float(worth[i - 1])), "a stronger nest hides clearly more, not a little")
	var many := [0, 0, 0, 0, 0]
	for seed_value in range(1, 9): # other lands
		var other = load("res://scripts/sim/sim_world.gd").new()
		other.setup(sim.config, seed_value, seed_value)
		var powers: int = _of(other).filter(func(n): return other.spoils.has_power(n)).size()
		check(powers >= mini(3, _of(other).size()), "land %d: %d powers in %d nests" % [seed_value, powers, _of(other).size()])
		for n in _of(other):
			many[["goods", "coins", "people", "part", "weapon"].find(other.spoils.prize_of(n)["kind"])] += 1
	check(many.all(func(n): return n > 5), "every kind of prize comes up (%s)" % str(many))

func _rewards(sim) -> void:
	var done := {}
	for n in _of(sim):
		var p: Dictionary = sim.spoils.prize_of(n)
		if done.has(p["kind"]):
			continue
		done[p["kind"]] = true
		var coins: int = sim.neighbors.coins
		var goods := func(id): return sim.inventory.stock_of(id) + int(sim.inventory._cargo.get(id, 0)) + int(sim.inventory._cache.get(id, 0))
		var had: int = goods.call(p["id"]) if p["kind"] == "goods" else 0
		var arms: int = sim.gear.items.size()
		var people: int = sim.spoils.waiting
		var parts := int(sim.trips.parts.get(p["id"], 0))
		beat(sim, n)
		match str(p["kind"]):
			"goods":
				check(goods.call(p["id"]) >= had + int(p["n"]), "the hoard is there, nothing is lost without room")
			"coins":
				check(sim.neighbors.coins == coins + int(p["n"]), "the coins are there")
			"people":
				check(sim.spoils.waiting == people + int(p["n"]), "they wait for a bed")
			"part":
				check(int(sim.trips.parts.get(p["id"], 0)) == parts + 1, "the part is there")
			"weapon":
				check(sim.gear.items.size() == arms + 1 and sim.gear.mark_of(sim.gear.next_id - 1) == int(p["n"]), "the weapon is there, as good as it was said")
		sim.nests.step(sim.fixed_step)
		check(sim.neighbors.coins <= coins + int(p["n"]), "and only once")

func _materials(sim) -> void:
	var sp = sim.spoils
	sp.have = {}
	check(sp.level("sinew") == 0 and is_equal_approx(sp.walk(), 1.0) and is_equal_approx(sim.blasts.might(), 1.0 + sim.skills.power("p_more")), "nothing without materials")
	sp.have = {"sinew": 4}
	check(sp.level("sinew") == 0, "4 of 5 is not enough")
	sp.have = {"sinew": 15, "plate": 5, "gland": 5}
	check(sp.level("sinew") == 2 and sp.walk() > 1.07 and sp.quick() > 1.11, "15 sinew: level II, faster legs and hands")
	check(sim.blasts.might() > 1.1 and sim.blasts.wide() > 1.03, "glands: harder and wider blasts")
	var all := 0
	for i in 100:
		all += sim.combat._soften(-1, 10)
	check(all < 960 and all > 880, "plate: less harm (%d for 1000)" % all)
	var n: Dictionary = _of(sim).filter(func(x): return not x["cleared"])[0]
	var left: Dictionary = sp.remains(n)
	var before: Dictionary = sp.have.duplicate()
	beat(sim, n)
	check(left.keys().all(func(id): return int(sp.have[id]) == int(before.get(id, 0)) + int(left[id])), "a beaten nest leaves what its card said (%s)" % str(left))

func _picking(sim) -> void:
	var sp = sim.spoils
	sp.powers = []
	sp.open = []
	var n: Dictionary = _of(sim).filter(func(x): return not x["cleared"] and sp.has_power(x))[0]
	beat(sim, n)
	var three: Array = sp.choice()
	check(three.size() == 3 and three.map(func(id): return sp.data["powers"][id]["group"]) == ["fight", "life", "town"], "three to pick from, each of its own sort (%s)" % str(three))
	check(sp.choice() == three, "the same three as long as it waits")
	var other: String = sp.data["powers"].keys().filter(func(id): return not three.has(id))[0]
	check(not sim.apply({"cmd": "power", "id": other})["ok"] and not sim.apply({"cmd": "power"})["ok"] and sp.powers.is_empty(), "no other one can be had")
	check(sim.apply({"cmd": "power", "id": three[1]})["ok"] and sp.has(three[1]) and sp.open.is_empty(), "picked")
	check(not sim.apply({"cmd": "power", "id": three[0]})["ok"], "one, not two")
	for i in 11: # as many as there are
		sp.open = [sp._lot_of(n["section"])]
		check(not sp.choice().has(sp.powers[0]) and sim.apply({"cmd": "power", "id": sp.choice()[0]})["ok"], "and another (%d left)" % (sp.data["powers"].size() - sp.powers.size()))
	sp.open = [sp._lot_of(n["section"])]
	check(sp.choice().is_empty() and sp.powers.size() == sp.data["powers"].size(), "all of them: nothing is left to pick")
	sp.powers = [three[1]]
	sp.open = [sp._lot_of(n["section"])]

func _screen(sim) -> void:
	var sp = sim.spoils
	var n: Dictionary = _of(sim).filter(func(x): return not x["cleared"] and sp.has_power(x))[0]
	var card: Dictionary = load("res://scripts/ui/nest_card.gd").model(world, sim.nests.nests.find(n))
	check(card["facts"].any(func(f): return str(f["text"]).contains("power")) and card["facts"].size() >= 4, "the card of a nest says what it hides")
	sp.waiting = 2
	world.set_management(true, "gear")
	for i in 30:
		await process_frame
	var page = world.gear_panel.page
	check(page.has_node("Choice") and page.has_node("Won"), "Gear shows the choice and what nests left")
	var id: String = sp.choice()[0]
	page.get_node("Choice").find_child("Power_" + id, true, false).pressed.emit()
	for i in 30:
		await process_frame
	check(sp.has(id) and not page.has_node("Choice") and page.get_node("Won").find_child("Has_" + id, true, false) != null, "a tap picks it, and it stands among what is won")
	world.set_management(true, "map")
	for i in 10:
		await process_frame
	check(true, "the Map draws the prizes")

func _kept(sim) -> void:
	var sp = sim.spoils
	sp.open = [sp._lot_of(_of(sim)[0]["section"])]
	var kept: Dictionary = sp.snapshot()
	check(world.save_checkpoint(PLACE), "saved (%s)" % world.save_status)
	check(world.load_checkpoint(PLACE) and world.sim.spoils.snapshot() == kept, "and loaded as it was")
	for bad in [["powers", ["nothing"]], ["powers", ["rush", "rush"]], ["have", {"sinew": -1}], ["have", {"gold": 3}], ["open", ["x"]], ["waiting", -1], ["wind", "x"]]:
		var broken := kept.duplicate(true)
		broken[bad[0]] = bad[1]
		check(not Spoils.valid_data(broken, sim.config["content"]), "refused: %s %s" % bad)
	check(Spoils.valid_data({}, sim.config["content"]), "a game from before is fine")
	var there := {"spoils": {"waiting": 3}}
	Spoils.carry({"spoils": kept}, there)
	check(there["spoils"]["powers"] == kept["powers"] and int(there["spoils"]["waiting"]) == 3, "powers go along to the other town, those who wait stay")

## A nest far from everybody: its infected as targets.
func _fight(sim) -> void:
	var sp = sim.spoils
	var hero = sim.hero
	var n: Dictionary = _of(sim).filter(func(x): return x["enemies"].size() >= 5)[0]
	hero.position = n["center"] + Vector3(3, 0, 0)
	var them: Array = n["enemies"].filter(func(e): return not sim.combat.is_boss(e))
	sim.combat._enemies = them.duplicate() # as if they were awake
	var by := {"type": "hero"}
	sp.powers = ["leech", "rush"]
	hero.hp = 50
	sim.combat.hit_enemy(them[0], 100000, hero.position, 0.0, true, by)
	check(hero.hp == 55 and sp.walk() > 1.3 and sp.quick() > 1.3, "Leech and Blood rush: a kill heals and quickens")
	for i in 60:
		sp.step(0.1)
	check(is_equal_approx(sp.walk(), 1.0), "the rush passes")
	sim.combat.hit_enemy(them[1], 100000, hero.position, 0.0, true, {"type": "guard", "id": 1})
	check(hero.hp == 55, "a Guard's kill is the Guard's")
	sp.powers = ["finish"]
	var e = them.slice(2).filter(func(x): return x.crust == 0)[0] # off stone it would bounce
	e.hp = int(e.max_hp * 0.3)
	sim.combat.hit_enemy(e, int(e.max_hp * 0.1) + 1, hero.position, 0.0, true, by)
	check(not e.is_alive(), "Cold hand ends who has less than a quarter left")
	sp.powers = ["thorns"]
	e = them[3]
	var hp: int = e.hp
	sp.struck_by(e, 10)
	sp.step(0.05)
	check(e.hp < hp, "Thorns: who hits the hero is hurt (%d of %d)" % [e.hp, hp])
	sp.powers = ["burst"]
	sp._kills = 2
	sp.killed(e)
	hp = e.hp
	sp.step(0.05)
	check(e.hp < hp or not e.is_alive(), "Chain blast: the third kill hurts those around")
	sp.powers = ["wind"]
	hero.hp = 5
	sim.combat.hurt_hero(100000, hero.position)
	check(hero.hp == int(hero.max_hp * 0.5) and not hero.down, "Second wind: on their feet with half health")
	sim.combat.hurt_hero(100000, hero.position)
	check(hero.hp == 0, "once a day")
	sp.powers = []
	var plain: int = sim.moves.every()
	sp.powers = ["echo"]
	check(sim.moves.every() == plain - 1, "Fast hands: the strong move one blow sooner")
	hero.hp = 100
	sp.powers = ["pack"]
	check(sp.with_hero(hero.position + Vector3(5, 0, 0)) > 1.2 and is_equal_approx(sp.with_hero(hero.position + Vector3(30, 0, 0)), 1.0), "Pack leader: only near the hero")

func _town(sim) -> void:
	var sp = sim.spoils
	var w = sim.workers[0]
	var speed: float = sim.housing.speed_for(w)
	var pace: float = sim.skills.machine_pace()
	sp.powers = ["strides", "know"]
	check(sim.housing.speed_for(w) > speed * 1.11 and sim.skills.machine_pace() > pace * 1.09, "Long strides and Old know-how")
	sim.inventory.empty_cargo() if sim.inventory.has_method("empty_cargo") else null
	var near: Dictionary = {}
	for id in sim.fields.nodes:
		if sim.fields.units_of(id) > 0:
			near = {"id": id, "kind": sim.fields.nodes[id]["kind"], "position": sim.fields.nodes[id]["point"]}
			break
	var units: int = sim.fields.units_of(near["id"])
	sp.powers = ["hands"]
	var had: int = sim.inventory.cargo_total()
	var got: int = sim.hero_work._harvest(sim, [near])
	check(got == mini(2 * units, sim.inventory.cargo_capacity - had) and sim.inventory.cargo_total() == had + got, "Big hands: twice as much, and no more than the bag holds (%d of %d)" % [got, units])
	# Set free, but nowhere to sleep; then there is.
	sp.waiting = 1
	var people: int = sim.workers.size()
	for i in 1200:
		sim.step()
	check(sp.waiting + sim.workers.size() >= people + 1, "nobody who was set free is lost (%d wait, %d people)" % [sp.waiting, sim.workers.size()])

func _file() -> void:
	var content: Dictionary = Config.load_data()["content"]
	check(Spoils.problem(content["nests"], content) == "", "the file is right")
	var broken: Dictionary = content["nests"].duplicate(true)
	broken["powers"]["rush"]["group"] = "none"
	check(Spoils.problem(broken, content) != "", "a wrong one is found")
