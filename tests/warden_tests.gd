extends "res://tests/squads_tests.gd"
## The Warden at the pass (owner, 2026-12-24: "a boss that is very hard to defeat early without good weapons and a team
## that unlocks a new city"). Simulation only; desktop / headless.
## Desktop / headless.
const SaveLand = preload("res://scripts/core/session_save.gd")

func _run() -> void:
	_stands_there()
	_shell()
	_guns()
	_whole_again()
	_lets_go()
	_holds_on()
	_holes()
	_squads_there()
	_goes_down()
	_saved()
	print("The Warden: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func aims_at(u) -> String:
	return str(u.focus.get("type", ""))

func pass_nest(sim) -> Dictionary:
	return sim.nests.nest_at(sim.land.pass_at())

## The hero beside the Warden, out of reach of its blows but near enough to keep it awake.
func at_the_pass(sim) -> void:
	sim.settlement.revealed[sim.land.pass_at()] = true
	sim.hero.teleport(pass_nest(sim)["center"] + Vector3(0, 0.8, -5.5))

func _stands_there() -> void:
	var sim := town_of([])
	var nest := pass_nest(sim)
	check(not nest.is_empty() and nest["enemies"] == [sim.warden.boss] and not sim.warden.is_open(), "the Warden stands in the pass from the first minute")
	sim.settlement.revealed[sim.land.pass_at()] = true
	check(not sim.settlement.adjacent(sim.land.pass_at()) and not sim.settlement.claim_problems(sim.land.pass_at(), true).is_empty(), "nobody can own the pass")
	check(sim.neighbors.places.values().all(func(p): return p["section"] != sim.land.pass_at()), "and nobody lives there")
	check(sim.raids.boss_of(1) != "warden" and sim.raids.boss_of(12) != "warden", "it never comes to the town")
	var others: Array = sim.nests.nests.filter(func(one): return not one.has("pass"))
	check(sim.nests.reward_of(nest).is_empty() and not others.is_empty(), "nothing lies about to be picked up")

func _shell() -> void:
	var sim := town_of([])
	at_the_pass(sim)
	var boss = sim.warden.boss
	var full: int = boss.hp
	sim.combat.hit_enemy(boss, 100, sim.hero.position, 0.5, false, {"type": "hero"})
	check(full - boss.hp == 20 and sim.warden.cracks == 0, "a light blow of 100 takes %d" % (full - boss.hp))
	for i in 3:
		steps(sim, 0.6)
		sim.warden.open = 0.0 if i < 2 else sim.warden.open
		sim.combat.hit_enemy(boss, 100, sim.hero.position, 2.5, false, {"type": "hero"})
	check(not sim.warden.whole(), "three heavy blows break the shell")
	var before: int = boss.hp
	sim.combat.hit_enemy(boss, 100, sim.hero.position, 0.5, false, {"type": "hero"})
	check(before - boss.hp >= 100, "then every blow counts in full")
	var t := wait_for(sim, 30.0, func(): return sim.warden.whole())
	check(t > 10.0 and t < 14.0, "for %.0f seconds" % t)

## "make guns work on the warden" (owner, 2026-12-24).
func _guns() -> void:
	var sim := town_of([])
	at_the_pass(sim)
	var boss = sim.warden.boss
	var gun := func(kind: String, by: String) -> int:
		steps(sim, 0.6)
		var rule: Dictionary = sim.combat.cfg["weapons"][kind].duplicate()
		rule["kind"] = kind
		sim.hero.teleport(boss.position + Vector3(0, 0.8, -3.0))
		var before: int = boss.hp
		sim.combat.strike_all(sim.hero.position, Vector3(0, 0, 1), rule, 20, 6.0, boss, 1.0, {"type": by})
		return before - boss.hp
	for i in 5:
		gun.call("rifle", "hero")
	check(sim.warden.whole() and sim.warden.cracks == 2, "every second shot of a rifle cracks the shell (%d)" % sim.warden.cracks)
	gun.call("rifle", "hero")
	check(not sim.warden.whole(), "six break it")
	var deep: int = gun.call("rifle", "hero")
	var guard: int = gun.call("rifle", "guard")
	check(deep == 32 and guard == 20, "then the hero's shots go deeper (%d), those of a Guard do not (%d)" % [deep, guard])
	sim.warden._whole()
	for i in 3:
		gun.call("shotgun", "hero")
	check(not sim.warden.whole() and gun.call("shotgun", "hero") > 40, "three of a shotgun break it, and it hits hard close by")

func _whole_again() -> void:
	var sim := town_of([])
	at_the_pass(sim)
	steps(sim, 0.5)
	sim.warden.boss.hp = 100
	sim.warden.cracks = 2
	sim.hero.teleport(Vector3(0, 0.8, 0))
	steps(sim, 9.0)
	check(sim.warden.boss.hp == sim.warden.boss.max_hp and sim.warden.cracks == 0 and sim.warden.brood().is_empty(), "whoever leaves finds it whole again")

## "The warden gets aggroed then drops awkwardly" (owner, 2026-12-24): who leaves sees it walk back, not freeze.
func _lets_go() -> void:
	var sim := town_of([])
	at_the_pass(sim)
	sim.gear.worn["weapon"] = 0
	var nest := pass_nest(sim)
	var boss = sim.warden.boss
	var c: Vector3 = nest["center"]
	steps(sim, 6.0)
	boss.position = c + Vector3(0, 0, -9.0) # as after a charge
	boss.state = "recover"
	boss.remaining = 2.6
	sim.warden.cracks = 2
	boss.hp = 3000
	sim.hero.teleport(c + Vector3(0, 0.8, -20.0))
	var stood := 0
	var most := 0
	var jump := 0.0
	var vanished := 0
	for i in 200:
		var was: Vector3 = boss.position
		var brood: Array = sim.warden.brood()
		steps(sim, 0.1)
		jump = maxf(jump, was.distance_to(boss.position))
		stood = stood + 1 if was.distance_to(boss.position) < 0.01 and boss.position.distance_to(boss.home) > 0.4 and not boss.busy() else 0
		most = maxi(most, stood)
		for e in brood:
			if not sim.warden.brood().has(e) and e.is_alive() and e.position.distance_to(e.home) > 0.5:
				vanished += 1
	check(boss.position.distance_to(boss.home) < 0.4 and not boss.active and boss.state == "idle", "whoever leaves sees it go home and rest (%.1f m off)" % boss.position.distance_to(boss.home))
	check(most <= 5 and jump < 1.2, "it walks all the way: no standing still (%.1f s), no jump (%.2f m)" % [most * 0.1, jump])
	check(vanished == 0 and sim.warden.brood().is_empty(), "the others go back into their holes, nobody vanishes on the way (%d)" % vanished)
	check(boss.hp == boss.max_hp and sim.warden.cracks == 0, "and it is whole again")

func _holds_on() -> void:
	# Always out of reach of its blows, but in the pass: it does not lose interest.
	var sim := town_of([])
	at_the_pass(sim)
	sim.gear.worn["weapon"] = 0
	var nest := pass_nest(sim)
	var boss = sim.warden.boss
	var c: Vector3 = nest["center"]
	steps(sim, 0.5)
	var lost := 0
	for i in 200:
		var off: Vector3 = sim.hero.position - boss.position
		var p: Vector3 = boss.position + Vector3(off.x, 0, off.z).normalized().rotated(Vector3.UP, 0.06) * 9.5
		var out := Vector3(p.x - c.x, 0, p.z - c.z).limit_length(14.0)
		sim.hero.teleport(c + out + Vector3(0, 0.8, 0))
		sim.hero.hp = 100
		steps(sim, 0.1)
		if not nest["engaged"] or aims_at(boss) != "hero":
			lost += 1
	check(lost == 0, "it never drops who keeps his distance in the pass (%d of 200 steps)" % lost)
	# At its border it still fights whoever stands right before it.
	sim = town_of([])
	at_the_pass(sim)
	sim.gear.worn["weapon"] = 0
	nest = pass_nest(sim)
	boss = sim.warden.boss
	steps(sim, 0.5)
	boss.hp = 3000
	lost = 0
	for i in 100:
		sim.hero.teleport(nest["center"] + Vector3(0, 0.8, -14.0))
		sim.hero.hp = 100
		steps(sim, 0.1)
		lost += 0 if nest["engaged"] else 1
	check(lost == 0 and boss.hp < boss.max_hp, "nor one a few steps outside it (%d of 100 steps, %d health)" % [lost, boss.hp])
	# Shot at from far away, it does not get whole behind the shooter's back.
	boss.hp = 3000
	for i in 100:
		sim.hero.teleport(nest["center"] + Vector3(0, 0.8, -20.0))
		if i % 10 == 0:
			sim.combat.hit_enemy(boss, 100, sim.hero.position, 0.5, false, {"type": "hero"})
		steps(sim, 0.1)
	check(nest["engaged"] and boss.hp < boss.max_hp and aims_at(boss) == "hero", "nor who shoots it from far away (%d health)" % boss.hp)
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	steps(sim, 25.0)
	check(not nest["engaged"] and not boss.active and boss.hp == boss.max_hp, "but it forgets them when they are gone")

func _holes() -> void:
	var sim := town_of([])
	at_the_pass(sim)
	steps(sim, 12.0)
	check(sim.warden.brood().size() >= 2, "more come out of the holes (%d)" % sim.warden.brood().size())
	steps(sim, 60.0)
	check(sim.warden.brood().size() <= int(sim.warden.cfg["holes"]["most"]), "but never more than %d" % int(sim.warden.cfg["holes"]["most"]))
	var at: Array = sim.warden.holes(pass_nest(sim)["center"])
	sim.hero.position = at[0] + Vector3(0, 0.8, 0)
	check(sim.warden.stood_on(at[0]) and not sim.warden.stood_on(at[1]), "who stands on a hole keeps it shut")

func _squads_there() -> void:
	var sim := town_of(["tank", "tank", "shooter", "shooter"])
	sim.skills.perks["c_squads"] = 1
	sim.skills._apply()
	var s: Vector2i = sim.land.pass_at()
	sim.settlement.revealed[s] = true
	if sim.squads.slots() < 2:
		print("SKIP: this skill gives no second squad")
		return
	check(send(sim, s, 2)["ok"] and send(sim, s, 2)["ok"], "two squads can go to the pass")
	for q in sim.squads.squads:
		q["state"] = "there"
	var posts: Array = sim.squads.squads.map(func(q): return sim.warden.post(q["id"]))
	check(posts[0] != posts[1] and posts.all(func(p): return p.is_finite()), "each keeps a hole of its own")

func _goes_down() -> void:
	var sim := town_of([])
	at_the_pass(sim)
	steps(sim, 6.0)
	sim.warden.boss.hp = 1
	sim.warden.open = 5.0
	sim.combat.hit_enemy(sim.warden.boss, 100, sim.hero.position, 0.5, false, {"type": "hero"})
	var seen := steps(sim, 0.3)
	check(sim.warden.is_open() and seen.any(func(e): return e["type"] == "pass_open"), "it falls and the pass is open")
	check(pass_nest(sim)["enemies"].all(func(e): return not e.is_alive()), "what came out of the holes falls with it")

func _saved() -> void:
	var sim := town_of([])
	check(sim.warden.snapshot().is_empty(), "a fight is not saved")
	sim.warden.restore({"beaten": true})
	check(sim.warden.is_open() and sim.warden.snapshot() == {"beaten": true}, "that it fell is")
	check(sim.warden.valid_data({}) and not sim.warden.valid_data({"beaten": 1}) and not sim.warden.valid_data([]), "nonsense is refused")
	sim.nests.restore(sim.nests.snapshot())
	check(not sim.warden.is_open(), "an older save without a word of it has it standing there")
