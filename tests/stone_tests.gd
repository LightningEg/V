extends "res://tests/polish_fight_tests.gd"
## The Stoneback (owner, 2026-12-29: "you cannot touch them unless you go melee"): shots bounce off, close blows break
## its stone, then it stands open. Desktop / headless.
const Crust := preload("res://scripts/sim/sim_crust.gd")
const Nests := preload("res://scripts/sim/sim_nests.gd")

func _run() -> void:
	_shots()
	_blows()
	_butt()
	_arms()
	_guards_and_stone()
	_towers_and_stone()
	_saved()
	_comes()
	print("Stoneback: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func stone(sim, at: Vector3, hp: int = 90):
	var u = foe(sim, at, "stoneback")
	u.max_hp = hp
	u.hp = hp
	u.speed = 0.0
	u.damage_out = 0
	return u

func armed(kind: String) -> SimWorld:
	var sim := quiet()
	sim.inventory.receive_worker("powder", 200, "hq")
	sim.strategy.add_ammo(200) if sim.strategy.has_method("add_ammo") else sim.strategy.ammo.merge({"rounds": 200}, true)
	if kind != "machete":
		var id: int = sim.gear.add(kind)
		sim.gear.worn["weapon"] = id
	sim.hero.teleport(Vector3(4, 0.8, 9))
	return sim

func run(sim, seconds: float) -> Array:
	var out: Array = []
	for i in roundi(seconds * 10.0):
		sim.hero.hp = sim.hero.max_hp
		sim.step()
		out += sim.drain_events()
	return out

func _shots() -> void:
	var sim := armed("rifle")
	check(sim.gear.weapon()["kind"] == "rifle" and Crust.fires(sim.gear.weapon()), "a rifle with rounds fires")
	var u = stone(sim, Vector3(4, 0, 14))
	check(u.crust == 6, "it comes with six layers of stone")
	var ammo: int = sim.strategy.ammo_total()
	run(sim, 4.0)
	check(u.hp == 90 and u.crust == 6 and sim.strategy.ammo_total() == ammo, "from afar nobody wastes a round on it")
	var w = foe(sim, Vector3(4, 0, 15.5))
	w.speed = 0.0
	run(sim, 6.0)
	check(not w.is_alive() and u.hp == 90, "one beside it is shot all the same")
	sim.combat._collect()
	sim.combat.hit_enemy(u, 50, sim.hero.position, 1.0, true, {"type": "hero"}, sim.gear.weapon())
	var hits: Array = sim.drain_events().filter(func(e): return e["type"] == "infected_hit")
	check(u.hp == 90 and u.crust == 6 and hits.size() == 1 and hits[0]["stopped"] and hits[0]["damage"] == 0, "a shot that meets it bounces off, and that is seen")

func _blows() -> void:
	var sim := armed("machete")
	var u = stone(sim, Vector3(4, 0, 10.6), 5000)
	var seen: Array = []
	var steps := 0
	while u.crust > 0 and steps < 60:
		seen += run(sim, 0.1)
		steps += 1
	check(u.crust == 0 and steps <= 25, "a machete breaks it in a few blows (%.1f s)" % (steps * 0.1))
	check(u.hp < 5000, "and hurts it on the way")
	check(seen.filter(func(e): return e["type"] == "crust_broken").size() == 1, "it breaks once")
	check(u.open > 2.0 and u.stagger > 1.0, "then it stands open and does nothing")
	var left: int = u.hp
	sim.combat.hit_enemy(u, 100, sim.hero.position, 0.0, false, {"type": "hero"}, {"kind": "rifle", "ammo": 1, "item": 1, "look": "shot"})
	check(left - u.hp == 150, "a shot hits it half as hard again now")
	u.open = 0.0
	left = u.hp
	sim.combat.hit_enemy(u, 100, sim.hero.position, 0.0, false, {"type": "hero"}, {"kind": "rifle", "ammo": 1, "item": 1, "look": "shot"})
	check(left - u.hp == 100 and u.crust == 0, "later as hard as anybody, and the stone does not grow back")

func _butt() -> void:
	var sim := armed("rifle")
	var u = stone(sim, Vector3(4, 0, 10.4), 5000)
	var ammo: int = sim.strategy.ammo_total()
	var seen: Array = []
	var steps := 0
	while u.crust > 0 and steps < 100:
		seen += run(sim, 0.1)
		steps += 1
	check(u.crust == 0 and steps > 25 and steps < 70, "the butt of a gun takes longer (%.1f s)" % (steps * 0.1))
	check(sim.strategy.ammo_total() >= ammo - 1, "and needs no rounds")
	check(seen.filter(func(e): return e["type"] == "hero_swing").all(func(e): return e["look"] == "slash"), "he strikes, he does not shoot")
	var after := run(sim, 2.0).filter(func(e): return e["type"] == "hero_swing")
	check(not after.is_empty() and after[-1]["look"] == "shot", "once it is open he shoots again by himself")

func _arms() -> void:
	for row in [["fists", 0, false, 1], ["club", 0, false, 1], ["machete", 3, false, 2], ["hammer", 3, true, 4]]:
		var sim := quiet()
		var u = stone(sim, Vector3(4, 0, 10.4))
		Crust.hit(u, 5, {"kind": row[0], "item": row[1], "strong": row[2], "ammo": 0, "look": "slash"})
		check(u.crust == 6 - int(row[3]), "%s%s takes %d off" % [row[0], ", strong" if row[2] else "", row[3]])
	var sim := quiet()
	var u = stone(sim, Vector3(4, 0, 10.4))
	check(Crust.hit(u, 60, {"kind": "launcher", "look": "blast", "ammo": 0, "item": 2}) == 0 and u.crust == 6, "a grenade in the hand is no close blow")

func _guards_and_stone() -> void:
	var sim := quiet()
	sim.strategy.add_ammo(200) if sim.strategy.has_method("add_ammo") else sim.strategy.ammo.merge({"rounds": 200}, true)
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	var g = sim.guards.add("shooter")
	g.position = Vector3(4, 0, 6)
	var u = stone(sim, Vector3(4, 0, 12), 9000)
	var w = foe(sim, Vector3(9, 0, 9))
	w.speed = 0.0
	w.damage_out = 0
	sim.combat._collect()
	check(sim.combat._look_out(g) == w, "a Guard with a gun goes for the one he can hurt")
	var alive := until(sim, func(): return not w.is_alive(), 200)
	check(alive and u.crust == 6, "and shoots that one first")
	check(until(sim, func(): return u.crust == 0, 400), "then he goes in and breaks the stone with the butt")
	var hp: int = u.hp
	until(sim, func(): return u.hp < hp - 20, 60)
	check(u.hp < hp - 20, "and shoots it after that")

func _towers_and_stone() -> void:
	var sim := quiet()
	var u = stone(sim, Vector3(4, 0, 12), 100)
	var w = foe(sim, Vector3(8, 0, 12))
	sim.combat._collect()
	sim.combat._stone = true
	check(sim.combat._tower_mark(Vector3(4, 0, 8), 12.0) == w, "a tower shoots the one it can hurt")
	w.hp = 0
	check(sim.combat._tower_mark(Vector3(4, 0, 8), 12.0) == u, "and else the one of stone")
	sim.combat.hit_enemy(u, 20, Vector3.ZERO, 0.0, true, {}, {})
	check(u.hp == 96 and u.crust == 5, "a fifth goes through, the rest wears the stone down (%d, %d)" % [u.hp, u.crust])
	var shots := 1
	while u.is_alive() and shots < 40:
		sim.combat.hit_enemy(u, 20, Vector3.ZERO, 0.0, true, {}, {})
		shots += 1
	check(shots <= 9, "a town with nothing but towers beats it (%d shots of a fifth of its health)" % shots)

func _saved() -> void:
	var sim := quiet()
	var u = stone(sim, Vector3(4, 0, 12))
	u.crust = 3
	var record: Dictionary = sim.raids.snapshot()
	var content: Dictionary = sim.config["content"]["combat"]
	check(Raids.valid_data(record, content), "it can be saved")
	var other := quiet()
	other.raids.restore(record.duplicate(true))
	check(other.raids.units[-1].kind == "stoneback" and other.raids.units[-1].crust == 3, "and comes back with the stone it had")
	var old := record.duplicate(true)
	old["units"][-1].erase("crust")
	check(Raids.valid_data(old, content), "a save from before is fine")
	record["units"][-1]["crust"] = 99
	check(not Raids.valid_data(record, content), "nonsense is not")
	# In a nest.
	var rows := [{"section": sim.nests.nests[0]["section"], "level": 2, "kinds": ["stoneback", "walker"]}]
	sim.nests._build(rows)
	sim.nests.nests[0]["enemies"][0].crust = 2
	var kept: Dictionary = sim.nests.snapshot()
	check(kept["nests"][0]["stone"] == [2, 0], "a nest writes it down")
	var again := quiet()
	kept["rim"] = true
	kept["nests"] = kept["nests"].slice(0, 1)
	var section: Vector2i = kept["nests"][0]["section"]
	if preload("res://scripts/core/valley.gd").depth(section) <= 2:
		check(again.nests.restore(kept.duplicate(true)) and again.nests.nests[0]["enemies"][0].crust == 2, "and reads it")
	kept["nests"][0]["stone"] = [1]
	check(not Nests.valid_data(kept, sim.nests.data, int(sim.config["combat"]["walker_hp"]), content["enemies"]), "a list too short is refused")

func _comes() -> void:
	var sim := quiet()
	var cfg: Dictionary = sim.combat.cfg
	var e: Dictionary = cfg["enemies"]["stoneback"]
	check(int(e["points"]) >= int(cfg["enemies"]["stomper"]["points"]) and int(e["hp"]) <= 100, "it takes the place of somebody as strong")
	check(int(cfg["raids"]["danger"]["kinds"]["stoneback"]) == 4 and not cfg["hides"]["kinds"].has("stoneback"), "from danger level 4, and never with a thick hide on top")
	var early := 0
	var late := 0
	for i in 60:
		sim.raids.count = i
		early += sim.raids.party(30, 5.0).count("stoneback")
	sim.raids.danger = 6.0
	for i in 60:
		sim.raids.count = i
		late += sim.raids.party(30, 60.0).count("stoneback")
	check(early == 0 and late > 5, "none at the start, some later (%d in 60 attacks)" % late)
