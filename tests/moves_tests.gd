extends "res://tests/foes_tests.gd"
## Strong moves, forks among the skills, steel rounds, machines that work fast or fine, and the quick look at what can be
## walked to (owner, 2026-12-28). Simulation only; desktop / headless.
const Town = preload("res://scripts/systems/settlement.gd")
const Hides = preload("res://scripts/sim/sim_hides.gd")
const Skills = preload("res://scripts/sim/sim_skills.gd")

func _run() -> void:
	_every_fourth()
	_each_weapon()
	_blood_and_volley()
	_forks()
	_old_skills()
	_steel_rounds()
	_fast_or_fine()
	_old_goods()
	_ways()
	print("Moves, forks and steel rounds: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## The hero with a weapon of a mark, facing east.
func armed(kind: String, mark := 1):
	var sim := quiet()
	sim.inventory.set_holder_capacity("hq", 20000)
	sim.inventory.receive_worker("powder", 30, "hq")
	sim.strategy.ammo_locker = 40
	var id: int = sim.gear.add(kind)
	sim.gear.items[id]["mark"] = mark
	sim.gear.worn["weapon"] = id
	sim.hero.teleport(Vector3(14, 0.8, 14))
	sim.hero.face(Vector3(1, 0, 0))
	return sim

## The next blow is the strong one, at `target`.
func strong(sim, target) -> Array:
	sim.combat._collect()
	sim.combat._hero_target = target
	sim.moves.blows = sim.moves.every() - 1
	sim.drain_events()
	sim.combat._hero_strike()
	return events(sim, "hero_move")

func _every_fourth() -> void:
	var sim = armed("machete")
	var u = dummy(sim, Vector3(15.2, 0, 14))
	u.speed = 0.0
	var order: Array = []
	for i in 80:
		sim.hero.hp = sim.hero.max_hp
		sim.step()
		for e in sim.drain_events():
			if e["type"] in ["hero_impact", "hero_move"]:
				order.append(e["type"])
	check(order.size() >= 8 and order.slice(0, 8) == ["hero_impact", "hero_impact", "hero_impact", "hero_move", "hero_impact", "hero_impact", "hero_impact", "hero_move"], "every fourth blow is the strong one, all by itself")
	sim.skills.perks = {"f_arm": 2}
	sim.skills._apply()
	check(sim.moves.every() == int(sim.skills.power("f_quick")) and sim.moves.every() < 4, "Strong arm brings it sooner")

func _each_weapon() -> void:
	var sim = armed("machete")
	var front = dummy(sim, Vector3(15.2, 0, 14))
	var back = dummy(sim, Vector3(12.4, 0, 14))
	var said := strong(sim, front)
	check(said.size() == 1 and front.hp == 9999 - 18 and back.hp == 9999 - 18, "Whirl cuts behind you too")
	sim = armed("machete", 3)
	front = foe(sim, Vector3(15.2, 0, 14))
	strong(sim, front)
	check(not front.is_alive() and sim.moves.ready(sim.gear.weapon()), "mark III: a kill brings the next one at once")
	sim = armed("spear")
	var line: Array = [15.5, 17.0, 18.8].map(func(x): return dummy(sim, Vector3(x, 0, 14)))
	strong(sim, line[0])
	check(line.all(func(e): return e.hp < 9999), "the long thrust goes through the line")
	sim = armed("hammer")
	front = dummy(sim, Vector3(15.6, 0, 14))
	var big = dummy(sim, Vector3(14, 0, 16), "brute")
	front.state = "windup"
	front.remaining = 0.5
	strong(sim, front)
	check(front.stagger > 1.0 and front.state != "windup" and big.stagger > 0.4 and big.stagger < 0.8, "the slam stuns, and breaks off a blow; a big one half as long")
	var boss = dummy(sim, Vector3(15.5, 0, 14.5), "crusher")
	strong(sim, front)
	check(boss.hp < 9999 and boss.stagger == 0.0, "a boss is hurt but not stunned")
	sim = armed("shotgun")
	front = dummy(sim, Vector3(16, 0, 14))
	var ammo: int = sim.strategy.ammo_total()
	strong(sim, front)
	check(front.push.length() > 0.5 and front.push.length() < 1.5 and sim.strategy.ammo_total() == ammo - 1, "both barrels push back, no longer across the yard (%.2f), for one round" % front.push.length())
	sim = armed("rifle")
	line = [17.0, 18.0, 19.0, 20.0].map(func(x): return dummy(sim, Vector3(x, 0, 14)))
	strong(sim, line[1])
	check(line.map(func(e): return e.hp < 9999) == [true, true, true, false], "rapid fire takes three")
	sim = armed("rifle")
	front = dummy(sim, Vector3(17, 0, 14))
	strong(sim, front)
	check(9999 - front.hp == 72, "or one three times (%d)" % (9999 - front.hp))
	sim = armed("sniper", 2)
	front = foe(sim, Vector3(20, 0, 14))
	front.max_hp = 1000
	front.hp = 420
	sim.combat.habits.still = 2.0 # stood still, as one does with it
	strong(sim, front)
	check(not front.is_alive(), "a dead eye of mark II ends one that is nearly down")
	sim = armed("launcher")
	line = [18.0, 19.0, 20.0].map(func(x): return dummy(sim, Vector3(x, 0, 14)))
	var powder: int = sim.inventory.available("powder")
	strong(sim, line[0])
	check(sim.blasts.shells.size() == 3 and sim.inventory.available("powder") == powder - 1, "a cluster is three grenades for one")
	check(sim.config["content"]["combat"]["weapons"].keys().all(func(k): return [1, 2, 3].all(func(m): return sim.moves.text(k, m) != "")), "every weapon says what its move does")

func _blood_and_volley() -> void:
	var sim = armed("machete")
	sim.skills.perks = {"f_blood": 1}
	sim.skills._apply()
	for i in 7:
		var u = foe(sim, Vector3(15, 0, 14))
		u.hp = 1
		sim.combat.hit_enemy(u, 5, sim.hero.position, 0.0, false, {"type": "hero"})
	check(is_equal_approx(sim.moves.fury(), 1.0 + 5 * sim.skills.power("f_blood")), "each kill makes the blows harder, five at most")
	sim.moves.step(8.1)
	check(sim.moves.fury() == 1.0, "and it cools down")
	sim = armed("machete")
	var target = dummy(sim, Vector3(15.2, 0, 14))
	var g
	if sim.guards.units.is_empty():
		sim.neighbors.coins = 5000
		sim.gear.add("rifle")
		for kind in sim.config["content"]["combat"]["guards"]:
			if sim.apply({"cmd": "guards", "action": "hire", "kind": kind, "coins": true}).get("ok", false):
				break
	if check_guard(sim):
		g = sim.guards.units[0]
		g.position = Vector3(14, 0, 16)
		sim.combat._collect()
		sim.drain_events()
		strong(sim, target)
		var alone: int = target.hp
		sim.skills.perks = {"f_volley": 1}
		sim.skills._apply()
		sim.combat._hero_target = target
		sim.moves.blows = 3
		sim.combat._hero_strike()
		check(not events(sim, "guard_shot").is_empty() and alone - target.hp > 9999 - alone, "with Volley the Guards shoot along")

func check_guard(sim) -> bool:
	check(not sim.guards.units.is_empty(), "fixture: a Guard")
	return not sim.guards.units.is_empty()

func _forks() -> void:
	var sim := make()
	rich(sim, 900)
	for id in ["f_arm", "f_blood"]:
		check(sim.skills.learn(id)["ok"], "learned: " + id)
	var closed: Dictionary = sim.skills.learn("f_volley")
	check(not closed["ok"] and closed["reason"] == "You chose Hot blood.", "the other side is closed now")
	sim.inventory.receive_worker("steel", 200, "hq")
	check(sim.skills.learn("f_tower")["ok"] and sim.skills.learn("f_blood")["ok"], "what stands above is open, and the chosen one goes on")
	var pairs := {}
	for p in sim.config["content"]["skills"]["perks"]:
		if p.has("fork"):
			pairs[p["branch"]] = int(pairs.get(p["branch"], 0)) + 1
	check(pairs.size() == Skills.BRANCHES.size() and pairs.values().all(func(k): return k == 2), "one fork in every branch")

func _old_skills() -> void:
	var sim := make()
	var coins: int = sim.neighbors.coins
	sim.skills.restore({"perks": ["f_drill", "f_fit", "w_land", "w_raise"], "looted": 0, "levels": {"f_drill": 1, "f_fit": 2, "w_land": 1, "w_raise": 1}})
	check(sim.skills.level("f_drill") == 2 and not sim.skills.perks.has("f_fit"), "Fit Guards of an old save goes into Drill, the higher level counts")
	check(sim.neighbors.coins == coins + 138 + 264, "and its goods come back as coins")
	check(sim.skills.has("w_land") and sim.skills.has("w_raise") and sim.skills.problem("w_land") != "fork", "whoever has both sides keeps them")
	check(sim.skills.snapshot()["perks"].all(func(id): return id != "f_fit"), "it is paid once")

func _steel_rounds() -> void:
	var sim = armed("rifle")
	var u = dummy(sim, Vector3(17, 0, 14), "bearer")
	u.face(Vector3(-1, 0, 0))
	sim.combat._collect()
	sim.combat._hero_target = u
	sim.combat._hero_strike()
	var plain: int = 9999 - u.hp
	sim.inventory.receive_worker("slugs", 5, "hq")
	u.face(Vector3(-1, 0, 0))
	sim.combat._hero_strike()
	check(9999 - u.hp - plain == 24 and plain < 12, "a steel round goes through a shell (%d, before %d)" % [9999 - u.hp - plain, plain])
	check(sim.inventory.available("slugs") == 4, "one a shot")
	u.face(Vector3(1, 0, 0))
	sim.combat._hero_strike()
	check(sim.inventory.available("slugs") == 4, "none for a bare back")
	check(sim.combat._load_steel({"ammo": 0}, Vector3.ZERO, u) == {"ammo": 0}, "a blade takes none")
	sim.hides._drawn_for = sim.settlement.land.number
	sim.hides._drawn = [{"kind": "brute", "weapon": "hammer", "also": "fire", "level": 1, "from": 0}]
	var thick = dummy(sim, Vector3(17, 0, 14.5), "brute")
	sim.combat._collect()
	sim.combat._hero_target = thick
	sim.moves.blows = 0
	sim.combat._hero_strike()
	check(9999 - thick.hp == 24 and sim.inventory.available("slugs") == 3, "and through a thick hide (%d, %d left)" % [9999 - thick.hp, sim.inventory.available("slugs")])
	var bench := built(sim, "ammo_bench", Vector3(6, 0, 8))
	bench["level"] = 3
	sim.sync_stations()
	check(sim.stations.values().any(func(st): return st.recipe_id == "slugs"), "an Ammo bench of level 3 makes them")

func _fast_or_fine() -> void:
	var sim := make()
	rich(sim, 300)
	var b := built(sim, "sawmill", Vector3(6, 0, 8))
	var st = sim.stations[sim.station_id("sawmill", b["anchor"])]
	check(not sim.apply({"cmd": "style", "kind": "sawmill", "way": "fast"})["ok"], "not before level 5")
	b["level"] = 5
	sim.sync_stations()
	var before: float = st.speed()
	check(sim.apply({"cmd": "style", "kind": "sawmill", "way": "fast"})["ok"] and is_equal_approx(st.speed(), before * 1.4), "fast: 40% more speed")
	sim.apply({"cmd": "style", "kind": "sawmill", "way": "fine"})
	check(is_equal_approx(st.speed(), before) and st.made_since(0, "planks") == 0, "fine: as before")
	st.input["wood"] = 3 * int(st.recipe_in["wood"])
	st.careful = 0
	for i in 3000:
		st.step(0.1, 1.0)
	check(int(st.output["planks"]) == 4 * int(st.recipe_out["planks"]) and int(st.input["wood"]) == 0, "three batches give four (%d)" % int(st.output["planks"]))
	check(sim.styles.valid_data(sim.styles.snapshot(), sim.config["content"]) and not sim.styles.valid_data({"sawmill": "slow"}, sim.config["content"]) and not sim.styles.valid_data({"hut": "fast"}, sim.config["content"]), "its record is checked")
	var again := built(sim, "sawmill", Vector3(-8, 0, 8))
	again["level"] = 5
	sim.sync_stations()
	check(sim.stations[sim.station_id("sawmill", again["anchor"])].fine_every == 3, "a new one works like the others")

func _old_goods() -> void:
	var data := {"ledger": {"stock": {"wood": 3}, "cargo": {}, "cache": {}, "deposited": {}, "holders": {}}, "cities": {"books": {"stock": {"wood": 1}, "floor": {"wood": 0}}}}
	check(Save._needs_new_goods(data), "a save from before steel rounds is seen")
	Save._pad_new_goods(data)
	check(data["ledger"]["stock"]["slugs"] == 0 and data["cities"]["books"]["stock"]["slugs"] == 0 and data["cities"]["books"]["floor"]["slugs"] == 0, "and holds none of them, in both cities")

## The answer of the quick look (whole stretches of a row at once) and of one that goes from cell to cell are the same.
func _ways() -> void:
	var wide: int = Town.NAV_WIDTH
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var same := 0
	for part in [0.1, 0.3, 0.42, 0.5]:
		for turn in 4:
			var solid := PackedByteArray()
			var free := PackedByteArray()
			solid.resize(wide * wide)
			free.resize(wide * wide)
			for i in wide * wide:
				var edge: bool = i < wide or i >= wide * (wide - 1) or i % wide in [0, wide - 1]
				solid[i] = 1 if edge or rng.randf() < part else 0
				free[i] = 1 - solid[i]
			var start: int = (wide / 2) * wide + wide / 2
			if turn < 3:
				solid[start] = 0
				free[start] = 1
			same += 1 if Town._joined_cells(solid, free, start) == _slow(solid, start, wide) else 0
	check(same == 16, "what can be walked to is the same as cell by cell (%d of 16)" % same)

func _slow(solid: PackedByteArray, start: int, wide: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(solid.size())
	if solid[start] != 0:
		return out
	var open: Array = [start]
	out[start] = 1
	while not open.is_empty():
		var at: int = open.pop_back()
		for next in [at - 1, at + 1, at - wide, at + wide]:
			if solid[next] == 0 and out[next] == 0:
				out[next] = 1
				open.append(next)
	return out
