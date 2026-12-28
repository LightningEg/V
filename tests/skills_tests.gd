extends "res://tests/moves_tests.gd"
## Fewer, bigger skills (owner, 2026-12-28): three levels, the third does something new; two skills together; the list the
## town buys from; and saves from before keep all they had. Simulation only; desktop / headless.

func _run() -> void:
	_every_third()
	_third_levels()
	_pairs()
	_the_list()
	_the_list_waits()
	_old_ones()
	_round_trip()
	print("Skills, bigger: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## A real land: in the practice one nothing happens by itself.
func town() -> SimWorld:
	var sim := make()
	sim.settlement.land.make(5)
	rich(sim, 400)
	return sim

func know(sim, levels: Dictionary) -> void:
	sim.skills.perks = levels
	sim.skills._apply()

## What each third level brings is there from level 3, not before, and goes no further than one skill.
func _every_third() -> void:
	var sim := make()
	for p in sim.config["content"]["skills"]["perks"]:
		var fresh: Array = p["levels"][2]["gives"].keys().filter(func(e): return not p["levels"][1]["gives"].has(e))
		know(sim, {p["id"]: 2})
		var early: bool = fresh.any(func(e): return sim.skills.has(e))
		know(sim, {p["id"]: 3})
		check(not early and fresh.all(func(e): return sim.skills.has(e)), "%s: %s" % [p["id"], p["new"]])
		check(sim.skills.finished(p["id"]) != p.has("endless"), "%s ends at 3 unless it is the top one" % p["id"])
	know(sim, {"g_more": 3})
	var plain: float = sim.skills.power("g_more")
	know(sim, {"g_more": 9})
	check(sim.skills.power("g_more") > plain and sim.skills.has("g_finds") and not sim.skills.cost_of("g_more").is_empty(), "the top one goes on, dearer each time")

func _third_levels() -> void:
	# Strong arm 3: the neighbour of the one struck is hurt too, a far one is not.
	var hurt: Array = []
	for level in [2, 3]:
		var sim = armed("rifle")
		know(sim, {"f_arm": level})
		var one = dummy(sim, Vector3(17, 0, 14))
		var near = dummy(sim, Vector3(17, 0, 15.2))
		var far = dummy(sim, Vector3(17, 0, 19))
		sim.combat._collect()
		sim.combat._hero_target = one
		sim.moves.blows = 0
		sim.combat._hero_strike()
		hurt.append([one.hp < 9999, near.hp < 9999, far.hp < 9999])
	check(hurt == [[true, false, false], [true, true, false]], "Strong arm 3 hits those beside it (%s)" % str(hurt))
	# Thick skin 3: below a quarter only half gets through.
	var sim := make()
	know(sim, {"f_more": 3})
	sim.hero.hp = sim.hero.max_hp
	sim.combat.hurt_hero(20, Vector3.ZERO)
	var whole: int = sim.hero.max_hp - sim.hero.hp
	sim.hero.hp = sim.hero.max_hp / 4
	var low: int = sim.hero.hp
	sim.combat.hurt_hero(20, Vector3.ZERO)
	check(whole > 0 and absi((low - sim.hero.hp) * 2 - whole) <= 2, "badly hurt, half as much (%d, %d)" % [whole, low - sim.hero.hp])
	# Tough gear 3: it wears, but it never breaks.
	sim = armed("rifle")
	know(sim, {"e_wear": 3})
	var gun := int(sim.gear.weapon()["item"])
	sim.gear.use(gun, 100000)
	check(sim.gear.items.has(gun) and int(sim.gear.items[gun]["wear"]) < sim.gear.most_wear(gun), "gear no longer breaks")
	# Cheap land 3: some of its own good with every square.
	know(sim, {"w_land": 3})
	var before: int = sim.inventory.stock_total() + sim.inventory.cache_total()
	sim.skills.land_claimed(sim.settlement.owned.keys()[0])
	check(sim.inventory.stock_total() + sim.inventory.cache_total() == before + 40, "a claimed square brings 40")
	# Loud thunder 3: every third blast goes off again, and that one does not count.
	know(sim, {"p_more": 3})
	sim.blasts.forget()
	sim.blasts.shells = []
	for i in 6:
		sim.blasts._go_off(Vector3(60, 0, 60), 1.0, 5, 0.0, {}, Vector3.ZERO, "shell")
	check(sim.blasts.shells.size() == 2, "two of six (%d)" % sim.blasts.shells.size())
	for i in 10:
		sim.blasts.step(0.1)
	check(sim.blasts.shells.is_empty(), "and no blast without an end")

func _pairs() -> void:
	var sim := make()
	for pair in sim.config["content"]["skills"]["pairs"]:
		var of: Array = sim.config["content"]["skills"]["pairs"][pair]["of"]
		know(sim, {of[0]: 3})
		var alone: bool = sim.skills.has(pair)
		know(sim, {of[1]: 3})
		alone = alone or sim.skills.has(pair)
		know(sim, {of[0]: 1, of[1]: 1})
		check(not alone and sim.skills.has(pair), "%s: only with both, one level each is enough" % pair)
	# Every tenth kill explodes, and those the blast kills start no chain within the same moment.
	sim = armed("rifle")
	know(sim, {"f_blood": 1, "p_blast": 1})
	sim.moves._tenth = 0
	for i in 10:
		var u = foe(sim, Vector3(15, 0, 14))
		u.hp = 1
		sim.combat.hit_enemy(u, 5, sim.hero.position, 0.0, false, {"type": "hero"})
	check(sim.blasts.shells.size() == 1, "one blast for ten kills (%d)" % sim.blasts.shells.size())

func _the_list() -> void:
	var sim := town()
	sim.neighbors.coins = 900
	var s = sim.skills
	check(not s.list_add("g_camp")["ok"], "what hangs in the air cannot go on the list")
	check(s.list_add("g_bag")["ok"] and s.list_add("g_camp")["ok"] and s.list_add("g_bag")["ok"], "but after the one below it")
	check(not s.list_add("g_quick")["ok"], "the other side of a fork cannot follow")
	check(s.list_add("g_bag")["ok"] and not s.list_add("g_bag")["ok"], "three levels and no more")
	check(s.list_drop("g_bag")["ok"] and s.queue == ["g_bag", "g_camp", "g_bag"], "the last one comes off first (%s)" % str(s.queue))
	s.queue = ["g_bag", "g_camp"]
	s.list_drop("g_bag")
	check(s.queue.is_empty(), "what hung on it goes with it")
	s.list_add("g_bag")
	s.list_add("g_camp")
	var food: int = sim.inventory.available("food")
	var price: int = int(s.cost_of("g_bag")["food"])
	s.buy_next()
	check(s.level("g_bag") == 1 and s.queue == ["g_camp"] and sim.inventory.available("food") == food - price and sim.neighbors.coins == 900, "the first one is bought, for goods and never for coins")
	s.queue = ["g_feet", "g_camp"]
	sim.apply({"cmd": "skills", "action": "learn", "id": "g_feet"})
	check(s.queue == ["g_camp"], "what is learned by hand leaves the list")
	sim.inventory.transact({"wood": 300, "scrap": 300}, {}) # room for it
	for good in sim.skills.cost_of("g_quick"):
		sim.inventory.receive_worker(good, 400, "hq")
	check(s.learn("g_quick")["ok"], "the other side of the fork is taken by hand")
	check(s.queue.is_empty(), "and so does what can no longer be had")

func _the_list_waits() -> void:
	var sim := town()
	var s = sim.skills
	s.list_add("m_pace")
	var need: int = int(s.cost_of("m_pace")["planks"])
	sim.inventory.transact({"planks": sim.inventory.available("planks") - need + 1}, {})
	s.buy_next()
	check(s.level("m_pace") == 0 and s.list_view()["waits"] == {"planks": 1}, "one plank short: it waits and says so (%s)" % str(s.list_view()["waits"]))
	check(not sim.chores.spare({"planks": 1}), "and nothing else that happens by itself takes the planks")
	sim.inventory.receive_worker("planks", 1)
	s.buy_next()
	check(s.level("m_pace") == 1 and s.saves_for().is_empty(), "then it is bought")

## Nobody loses anything: whatever an old skill gave is still there, or better.
func _old_ones() -> void:
	var content: Dictionary = make().config["content"]
	var before: Dictionary = content["skills"]["before"]
	for id in before:
		var row: Dictionary = before[id]
		var most: int = 3 if row.has("step") else row.get("gives", [0]).size()
		for level in range(1, most + 1):
			var old := {"perks": [id], "levels": {id: level}, "looted": 0}
			var sim := make()
			sim.skills.restore(old)
			var good := true
			for recipe in row.get("opens", []):
				good = good and sim.skills.recipe_open(recipe)
			var gave: Array = [float(row["step"]) * level] if row.has("step") else row["gives"][level - 1] if row.has("gives") else []
			for i in gave.size():
				var now: float = sim.skills.power(id, i)
				good = good and (now <= float(gave[i]) + 0.0001 and now > 0.0 if id in ["m_care", "m_fine", "g_finds", "f_quick"] else now >= float(gave[i]) - 0.0001)
			check(good and Skills.valid_data(old, content), "%s %d keeps what it gave" % [id, level])
	var both := {"perks": ["g_bag"], "levels": {"g_bag": 5}, "looted": 0}
	var sim := make()
	sim.skills.restore(both)
	check(Skills.saved_slots(both, content) == sim.inventory.cargo_capacity - make().inventory.cargo_capacity, "the bag of a save is counted the same way before and after loading")

func _round_trip() -> void:
	var sim := town()
	sim.skills.restore({"perks": ["m_slow", "w_beds"], "looted": 0})
	sim.skills.list_add("g_bag")
	var record: Dictionary = sim.skills.snapshot()
	var other := town()
	check(Skills.valid_data(record, sim.config["content"]), "the record is a valid one")
	other.skills.restore(record)
	check(var_to_str(other.skills.snapshot()) == var_to_str(record) and other.skills.recipe_open("fuel_slow") and other.skills.queue == ["g_bag"], "list and all that was kept come back the same")
