extends "res://tests/foes_tests.gd"
## Squads (owner, 2026-12-24: "sending troops out for exploration or clearing"). Simulation only; desktop / headless.
## Written with the code; not run before the owner asks for the tests.
const Squads = preload("res://scripts/sim/sim_squads.gd")
const Valley = preload("res://scripts/core/valley.gd")

func _run() -> void:
	_what_there_is_to_do()
	_scouts()
	_clears()
	_leaves_others_asleep()
	_turns_back()
	_fetches()
	_limits()
	_saves()
	_stripes()
	print("Squads: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func town_of(guards: Array) -> SimWorld:
	var sim := quiet()
	sim.raids.band_wait = 99999.0
	for kind in guards:
		sim.guards.add(kind)
	sim.inventory.set_holder_capacity("hq", 20000)
	sim.inventory.receive_worker("bread", 40)
	sim.strategy.ammo_locker = 60
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	return sim

func send(sim, s: Vector2i, many: int) -> Dictionary:
	return sim.apply({"cmd": "squad", "action": "send", "section": s, "guards": many})

func wait_for(sim, seconds: float, done: Callable) -> float:
	for i in roundi(seconds * 10.0):
		if done.call():
			return i * 0.1
		sim.hero.hp = 100
		sim.step()
	return INF

## The nearest nest of the valley's own four, with its land and the way there seen.
func near_nest(sim) -> Dictionary:
	var best := {}
	for nest in sim.nests.nests:
		if int(nest["level"]) == 0 and (best.is_empty() or nest["center"].length() < best["center"].length()):
			best = nest
	return best

func _what_there_is_to_do() -> void:
	var sim := town_of(["shooter"])
	var nest := near_nest(sim)
	check(sim.squads.task_for(Vector2i(1, 1)) == "", "nothing to do at home")
	check(sim.squads.task_for(nest["section"]) == "scout", "land nobody has seen is looked at")
	sim.settlement.revealed[nest["section"]] = true
	check(sim.squads.task_for(nest["section"]) == "clear", "a nest is cleared")
	check(sim.squads.guess(nest["section"], []) == "strong" and sim.squads.guess(Vector2i(1, 1), []) == "", "nobody at all is too few")

func _scouts() -> void:
	var sim := town_of(["shooter"])
	var target := Vector2i.ZERO
	for s in Valley.old_sections():
		if not sim.settlement.is_revealed(s) and sim.squads.beside_known(s) and sim.nests.nest_at(s).is_empty():
			target = s
			break
	var bread: int = sim.inventory.available("bread")
	check(send(sim, target, 1)["ok"], "one Guard goes to look")
	check(sim.inventory.available("bread") == bread - 2, "with bread for the way")
	check(sim.guards.ready().is_empty() and not send(sim, target, 1)["ok"], "and cannot be sent twice")
	var t := wait_for(sim, 200.0, func(): return sim.settlement.is_revealed(target))
	check(t < 200.0, "the land is seen (%.0f s)" % t)
	t = wait_for(sim, 200.0, func(): return sim.squads.squads.is_empty())
	check(t < 200.0 and sim.guards.units[0].squad == 0 and sim.combat.inside(sim.guards.units[0].position), "they come home (%.0f s)" % t)
	var far := Vector2i.ZERO
	for s in Valley.all_sections():
		if not sim.squads.beside_known(s):
			far = s
	check(not send(sim, far, 1)["ok"], "land behind land nobody knows comes later")

func _clears() -> void:
	var sim := town_of(["shooter", "shooter", "tank", "tank"])
	var nest := near_nest(sim)
	sim.settlement.revealed[nest["section"]] = true
	check(sim.squads.guess(nest["section"], sim.squads.ready()) == "safe", "four against a near nest: safe")
	check(sim.squads.wanted(nest["section"]) <= 4, "the card offers as many as are needed")
	check(send(sim, nest["section"], 4)["ok"], "four are sent")
	var met := wait_for(sim, 200.0, func(): return sim.squads.squads[0]["state"] == "there")
	var spread := 0.0
	for g in sim.guards.units:
		spread = maxf(spread, g.position.distance_to(sim.guards.units[0].position))
	check(met < 200.0 and spread < 8.0 and not nest["engaged"], "they meet first, the nest sleeps (%.0f s, %.1f m apart)" % [met, spread])
	var t := wait_for(sim, 200.0, func(): return nest["cleared"])
	check(t < 200.0, "and clear it while the hero stays at home (%.0f s)" % t)
	t = wait_for(sim, 200.0, func(): return sim.squads.squads.is_empty())
	check(t < 200.0 and sim.guards.units.size() == 4, "all four come home")
	check(sim.guards.units.all(func(g): return g.fights == 1 and sim.guards.stripes(g) == 1), "with a stripe each")

func _leaves_others_asleep() -> void:
	var sim := town_of(["shooter"])
	var nest := near_nest(sim)
	sim.settlement.revealed[nest["section"]] = true
	var g = sim.guards.units[0]
	sim.squads.squads = [{"id": 1, "task": "scout", "section": Vector2i(1, 1), "state": "out", "members": [g.id], "crew": 1, "full": g.max_hp, "goal": nest["center"] + Vector3(20, 0, 0), "time": 0.0, "won": false, "hurt": false}]
	sim.squads.next_id = 2
	g.squad = 1
	g.position = nest["center"] + Vector3(3, 0, 0)
	sim.combat._collect()
	check(not nest["engaged"], "a nest sleeps on while a squad with another errand goes by")

func _turns_back() -> void:
	var sim := town_of(["shooter", "shooter"])
	var nest := near_nest(sim)
	sim.settlement.revealed[nest["section"]] = true
	check(send(sim, nest["section"], 2)["ok"], "two are sent")
	steps(sim, 3.0)
	for g in sim.guards.units:
		g.hp = 10
	steps(sim, 0.2)
	check(sim.squads.squads[0]["state"] == "home" and sim.squads.squads[0]["hurt"], "badly hurt they turn round")
	sim = town_of(["shooter"])
	nest = near_nest(sim)
	sim.settlement.revealed[nest["section"]] = true
	send(sim, nest["section"], 1)
	steps(sim, 3.0)
	check(sim.apply({"cmd": "squad", "action": "back", "id": 1})["ok"], "they can be called back")
	check(wait_for(sim, 100.0, func(): return sim.squads.squads.is_empty()) < 100.0, "and come")
	send(sim, nest["section"], 1)
	steps(sim, 3.0)
	sim.guards.units.clear()
	var seen := steps(sim, 0.2)
	check(sim.squads.squads.is_empty() and seen.any(func(e): return e["type"] == "squad_lost"), "a squad nobody is left of is over, and it is told")

func _fetches() -> void:
	var sim := town_of(["shooter", "shooter"])
	var target := Vector2i(-99, -99)
	for p in sim.land.places:
		if str(sim.land.rule(p)["when"]) == "find":
			target = sim.land.section_of(p)
	if target.x == -99:
		print("SKIP: this land has no find")
		return
	for s in Valley.all_sections():
		sim.settlement.revealed[s] = true
	for nest in sim.nests.nests:
		if nest["section"] == target:
			return
	check(sim.squads.task_for(target) == "fetch" and send(sim, target, 2)["ok"], "two go for a find")
	check(wait_for(sim, 300.0, func(): return sim.land.place_at(target)["done"]) < 300.0, "and open it")

func _limits() -> void:
	var sim := town_of(["shooter", "shooter", "tank"])
	var nest := near_nest(sim)
	sim.settlement.revealed[nest["section"]] = true
	check(send(sim, nest["section"], 2)["ok"], "one squad is out")
	var other := Vector2i(-1, 1)
	for s in Valley.old_sections():
		if sim.squads.task_for(s) == "scout" and sim.squads.beside_known(s):
			other = s
	check(not send(sim, other, 1)["ok"], "the second waits for the Command skills")
	check(sim.guards.set_order("follow")["ok"] and sim.squads.squads[0]["state"] == "out", "the common order does not call them back")
	check(not sim.guards.dismiss(sim.squads.squads[0]["members"][0])["ok"], "nobody is let go while out")

func _saves() -> void:
	var sim := town_of(["shooter", "tank"])
	check(sim.squads.snapshot().is_empty(), "a town that never sent anybody saves nothing about it")
	var nest := near_nest(sim)
	sim.settlement.revealed[nest["section"]] = true
	send(sim, nest["section"], 2)
	steps(sim, 4.0)
	var record: Dictionary = sim.squads.snapshot()
	var ids: Array = sim.guards.units.map(func(g): return g.id)
	var lands: Array = sim.nests.nests.map(func(one): return one["section"])
	check(Squads.valid_data(record, ids, lands), "a squad on its way can be saved")
	for change in [{"state": "x"}, {"members": []}, {"members": [99]}, {"task": "dance"}, {"section": Vector2i(99, 99)}, {"time": -1.0}, {"id": 0}]:
		var wrong: Dictionary = record.duplicate(true)
		wrong["squads"][0].merge(change, true)
		check(not Squads.valid_data(wrong, ids, lands), "a broken record is refused (%s)" % str(change))
	sim.squads.restore(record)
	check(sim.squads.snapshot() == record and sim.guards.units.all(func(g): return g.squad == 1), "and goes on the same")
	check(wait_for(sim, 300.0, func(): return nest["cleared"] or sim.squads.squads.is_empty()) < 300.0, "to its end")

func _stripes() -> void:
	var sim := town_of(["shooter"])
	var g = sim.guards.units[0]
	var health: int = g.max_hp
	var damage: int = sim.combat.gun_of(g)["damage"]
	for i in 6:
		sim.guards.fought(g)
	check(sim.guards.stripes(g) == 3 and g.max_hp == roundi(health * 1.3) and sim.combat.gun_of(g)["damage"] > damage, "three stripes: three tenths tougher and harder (%d, %d)" % [g.max_hp, sim.combat.gun_of(g)["damage"]])
