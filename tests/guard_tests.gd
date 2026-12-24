extends "res://tests/rhythm_walls_tests.gd"
## Guards on "Stay home" (owner, 2026-12-23: "I want guards staying at home to run at danger to fight, make sure it
## does"): they run to whoever attacks, near or far, round or behind walls, and leave sleeping nests alone.
## Simulation only; desktop / headless.
const Settlement = preload("res://scripts/systems/settlement.gd")
const FAR := Vector3(30, 0, 20)

func _run() -> void:
	_run_to_it()
	_walls_between()
	_hurt()
	_stuck()
	_nests()
	_order()
	print("Guards run at danger: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func town_with(kinds: Array, ammo: int = 200) -> SimWorld:
	var sim := make(5)
	sim.raids.enable()
	sim.raids.band_wait = 99999.0
	sim.raids.wait = 99999.0
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	sim.strategy.ammo_locker = ammo
	for k in kinds:
		sim.guards.add(k)
	for i in 100:
		sim.step()
	sim.drain_events()
	return sim

func foe(sim, at: Vector3, kind: String = "walker"):
	var u = sim.raids._make(sim.raids.ID_BASE + 100 + sim.raids.units.size(), kind, at)
	u.band = true
	u.left = 60.0
	return u

## Steps until `done` holds. The seconds that took, INF when it never did.
func seconds_until(sim, done: Callable, most: float = 60.0) -> float:
	for i in int(most * 10.0):
		sim.step()
		if done.call():
			return i * 0.1
	return INF

func _run_to_it() -> void:
	for side in {"north": 1, "south": 1, "east": 1, "west": 1}:
		var sim := town_with(["shooter"])
		foe(sim, sim.raids._spawn_point(side))
		var t := seconds_until(sim, func(): return sim.raids.units.is_empty())
		check(t < 12.0 and sim.combat.hq_hurt == 0.0, "an attacker from the %s is beaten before it strikes anything (%.1f s)" % [side, t])
	# One who strikes a person far out.
	var sim := town_with(["tank"])
	var u = foe(sim, FAR)
	var least := INF
	var path := 0.0
	for i in 20:
		var before: Vector3 = sim.guards.units[0].position
		sim.step()
		path += before.distance_to(sim.guards.units[0].position)
	var pace := path / 2.0
	check(pace > float(sim.guards.rule("tank")["speed"]) * 1.05, "they run (%.1f m a second)" % pace)
	for i in 200:
		u.position = FAR # it stays there, busy with somebody
		sim.step()
		least = minf(least, sim.guards.units[0].position.distance_to(u.position))
		if not u.is_alive():
			break
	check(not u.is_alive() and not sim.combat.inside(FAR), "one far outside the land is found and beaten (closest %.1f m)" % least)
	var t := seconds_until(sim, func(): return sim.guards.units[0].position.distance_to(sim.guards.post(sim.guards.units[0])) < 1.0)
	check(t < 40.0, "then they go back to their post (%.1f s)" % t)
	# Of two they take the one that is striking.
	sim = town_with(["tank"])
	var quiet = foe(sim, Vector3(22, 0, -4))
	var striking = foe(sim, Vector3(-19, 0, -4))
	striking.state = "windup"
	sim.combat._collect()
	check(sim.combat._danger(sim.guards.units[0]) == striking, "one who is striking comes first")
	quiet.left = -1.0
	striking.left = -1.0
	striking.state = "chase"
	sim.combat._going.clear() # they look round every third step
	check(sim.combat._danger(sim.guards.units[0]) == null, "whoever has had enough and walks off is let go")

## Walls on every free cell round the first section (the town keeps the ways of its people open).
func _ring(sim) -> int:
	var town = sim.settlement
	var stands := 0
	for i in range(8, 16):
		for c in [Vector2i(i, 8), Vector2i(i, 15), Vector2i(8, i), Vector2i(15, i)]:
			if not town.occupied.has(c) and town.place("wall", c, false, []):
				stands += 1
	while not town.sites.is_empty():
		sim.sync_sites()
		sim.finish_site(sim.site_ids()[0])
	return stands

func _walls_between() -> void:
	for kind in ["shooter", "tank"]:
		var sim := town_with([kind])
		var many := _ring(sim)
		sim.guards.units[0].position = Vector3(1.5, 0, 1.5)
		var u = foe(sim, Vector3(1, 0, 12))
		var t := seconds_until(sim, func(): return not u.is_alive())
		check(many > 10 and t < 20.0 and sim.settlement.buildings.size() == many, "%s behind %d walls: the attacker is beaten in %.1f s and no wall falls" % [kind, many, t])
	# No way out at all: to the wall next to the attacker, not standing about.
	var sim := town_with(["tank"])
	var g = sim.guards.units[0]
	var u = foe(sim, Vector3(20, 0, 0), "brute")
	u.max_hp = 9000
	u.hp = 9000
	for x in range(-12, 13):
		for z in range(-12, 13):
			if maxi(absi(x), absi(z)) >= 9:
				sim.settlement.nav.set_point_solid(sim.settlement.nav_id(Vector3(x, 0, z)), true)
	sim.settlement.nav.remove_meta("routes")
	var goal: Vector3 = sim.combat._edge_near(Vector3(20, 0, 0))
	for i in 80:
		u.position = Vector3(20, 0, 0)
		sim.step()
	check(g.position.distance_to(goal) < 3.0, "with no way out they stand at the edge next to the attacker (%.1f m off it)" % g.position.distance_to(goal))

func _hurt() -> void:
	var sim := town_with(["tank"])
	var g = sim.guards.units[0]
	var u = foe(sim, Vector3(20, 0, -4), "brute")
	u.max_hp = 9000
	u.hp = 9000
	seconds_until(sim, func(): return not sim.combat.inside(g.position))
	check(not sim.combat.inside(g.position), "a healthy one goes out")
	g.hp = int(g.max_hp * 0.2)
	g.state = "idle"
	var t := seconds_until(sim, func(): return sim.combat.inside(g.position), 8.0)
	check(t < 6.0 and g.hp > 0, "one who is badly hurt comes back onto the land (%.1f s)" % t)
	u.position = Vector3(24, 0, -4)
	var most := [g.hp] # a list, for the function below to write in
	t = seconds_until(sim, func():
		u.position = Vector3(24, 0, -4)
		if sim.combat.inside(g.position):
			most[0] = maxi(most[0], g.hp)
		return not sim.combat.inside(g.position), 60.0)
	check(t < 60.0 and most[0] >= int(g.max_hp * 0.68), "and goes out again when healed (%d of %d, after %.1f s)" % [most[0], g.max_hp, t])

	# The same with the edge of the land built up: the nearest free place would be outside.
	sim = town_with(["tank"])
	for y in range(8, 16):
		sim.settlement.place("gate" if y == 9 else "wall", Vector2i(15, y), false, [])
	for y in range(8, 16):
		if y != 9:
			sim.settlement.place("wall", Vector2i(14, y), false, [])
	while not sim.settlement.sites.is_empty():
		sim.sync_sites()
		sim.finish_site(sim.site_ids()[0])
	g = sim.guards.units[0]
	var start := Vector3.INF
	for z in range(-7, 8):
		var p := Vector3(10.5, 0, z)
		if not sim.combat.inside(sim.combat._edge_near(p)) and not sim.settlement.path(p, Settlement.HQ, sim.settlement.nav).is_empty():
			start = p
	check(start.is_finite(), "(there is such an edge)")
	if start.is_finite():
		g.position = start
		g.hp = int(g.max_hp * 0.3)
		var brute = foe(sim, start + Vector3(6, 0, 0), "brute")
		brute.max_hp = 9000
		brute.hp = 9000
		t = seconds_until(sim, func(): return sim.combat.inside(g.position) or sim.guards.units.is_empty(), 20.0)
		check(t < 20.0 and not sim.guards.units.is_empty(), "also when the edge of the land is full of walls (%.1f s)" % t)
	# Out of reach of whoever spits.
	sim = town_with(["tank"])
	g = sim.guards.units[0]
	g.hp = int(g.max_hp * 0.6)
	for k in 2:
		foe(sim, Vector3(13, 0, -4 + k), "spitter")
	seconds_until(sim, func(): return sim.raids.units.is_empty() or g.state == "down", 60.0)
	check(g.state != "down" and sim.raids.units.is_empty(), "a weak one heals out of reach of spit and wins later (%d of %d health)" % [g.hp, g.max_hp])

func _stuck() -> void:
	# One who shoots and steps back next to a building must still be able to walk.
	var sim := town_with(["shooter"])
	_ring(sim)
	var g = sim.guards.units[0]
	var froze := 0
	for b in sim.settlement.buildings:
		var c: Vector2 = b["rect"].get_center()
		for k in 48:
			var out := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0))
			var start: Vector3 = Vector3(c.x, 0, c.y) + out * (1.8 + 0.3 * float(k / 16))
			if sim.settlement.path(start, sim.guards.post(g), sim.settlement.nav).is_empty():
				continue
			g.position = start
			g.state = "recover"
			var u = foe(sim, start + out * 1.0)
			sim.combat._collect()
			for i in 12:
				sim.combat._keep_off(g, 0.1)
			sim.raids.units.erase(u)
			froze += 1 if sim.settlement.path(g.position, sim.guards.post(g), sim.settlement.nav).is_empty() else 0
	check(froze == 0, "stepping back from an attacker never ends where nobody can walk on (%d)" % froze)
	# An attacker who stands in a wall can be hit, and hits push nobody into one.
	sim = town_with(["tank"])
	_ring(sim)
	var wall: Rect2 = sim.settlement.buildings[0]["rect"]
	var at := Vector3(wall.get_center().x, 0, wall.get_center().y)
	var u = foe(sim, at)
	var t := seconds_until(sim, func(): return not u.is_alive(), 30.0)
	check(t < 20.0, "one who stands in a wall is still beaten (%.1f s)" % t)
	u = foe(sim, at + (Vector3(0, 0, -4) - at).normalized() * -2.0)
	u.shove(at - u.position, 6.0, 0.2, true)
	var into := false
	for i in 10:
		sim.combat._collect()
		sim.combat._step_enemy(u, 0.1)
		into = into or wall.has_point(Vector2(u.position.x, u.position.z))
	check(not into, "a hit never pushes one into a wall")

func _nests() -> void:
	var sim := town_with(["shooter", "tank"])
	var asleep: Array = sim.nests.nests.filter(func(x): return not x["cleared"])
	check(not asleep.is_empty(), "there are nests to test with")
	if asleep.is_empty():
		return
	var nest: Dictionary = asleep[0]
	sim.guards.units[0].position = nest["center"] + Vector3(2, 0, 0)
	sim.combat._collect()
	check(not nest["engaged"], "a Guard at home who passes a nest does not wake it")
	sim.apply({"cmd": "guards", "action": "order", "value": "follow"})
	sim.combat._collect()
	check(nest["engaged"], "one who follows you does")
	sim.apply({"cmd": "guards", "action": "order", "value": "home"})
	sim.guards.units[0].position = Vector3(3, 0, -5)
	sim.hero.teleport(nest["center"] + Vector3(0, 0.8, 3))
	sim.combat._collect()
	check(sim.combat._danger(sim.guards.units[0]) == null, "your fight at a nest far away is not theirs (%.0f m off)" % sim.combat._off_land(nest["center"]))
	sim.settlement.owned[sim.settlement.section_of(sim.settlement.cell_at(nest["center"])) + Vector2i(1, 0)] = true
	check(sim.combat._danger(sim.guards.units[0]) != null, "at one next to your land they come and help (%.0f m off)" % sim.combat._off_land(nest["center"]))

func _order() -> void:
	var sim := town_with(["shooter"])
	sim.apply({"cmd": "guards", "action": "order", "value": "follow"})
	foe(sim, Vector3(20, 0, -4))
	for i in 150:
		sim.step()
	check(sim.guards.units[0].position.distance_to(sim.hero.position) < 6.0, "with the order Follow me they stay with the hero")
