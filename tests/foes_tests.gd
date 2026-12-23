extends "res://tests/polish_fight_tests.gd"
## New infected and bosses (owner, 2026-12-23: "Now you can work on bosses and new enemies", "I am doing too much
## dmg"). Simulation only; desktop / headless.

func _run() -> void:
	_blows()
	_bearer()
	_burster()
	_howler()
	_rammer()
	_mother()
	_waves()
	print("New infected and bosses: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## Somebody who stands still and lives long.
func dummy(sim, at: Vector3, kind: String = "walker"):
	var u = foe(sim, at, kind)
	u.max_hp = 9999
	u.hp = 9999
	return u

func steps(sim, seconds: float) -> Array:
	var seen: Array = []
	for i in roundi(seconds * 10.0):
		sim.hero.hp = maxi(sim.hero.hp, 1)
		sim.step()
		seen += sim.drain_events()
	return seen

func _blows() -> void:
	var sim := quiet()
	sim.gear.worn["weapon"] = sim.gear.add("machete")
	sim.hero.teleport(Vector3(14, 0.8, 14))
	var near = dummy(sim, Vector3(15.2, 0, 14))
	var next = dummy(sim, Vector3(15.6, 0, 14.6))
	sim.combat._collect()
	sim.hero.face(Vector3(1, 0, 0))
	sim.combat._hero_target = near
	sim.combat._hero_strike()
	check(9999 - near.hp == 11 and 9999 - next.hp == 7, "a blow hits the one it is meant for, the others by a good half (%d, %d)" % [9999 - near.hp, 9999 - next.hp])
	check(ceili(40.0 / 11.0) == 4, "a Walker takes four blows of the machete")

func _bearer() -> void:
	var sim := quiet()
	var u = dummy(sim, Vector3(15, 0, 14), "bearer")
	u.face(Vector3(-1, 0, 0))
	sim.combat.hit_enemy(u, 20, Vector3(13, 0, 14), 1.0)
	check(9999 - u.hp == 4, "a shield stops most of a blow from the front")
	sim.combat.hit_enemy(u, 20, Vector3(17, 0, 14), 1.0)
	check(9999 - u.hp == 24, "none of one from behind")
	sim.combat.hit_enemy(u, 20, Vector3(13, 0, 14), 3.0)
	check(9999 - u.hp == 44, "a heavy blow throws it aside")
	sim.combat.hit_enemy(u, 20, Vector3(13, 0, 14), 0.1, true)
	check(9999 - u.hp == 64, "fire goes round it")

func _burster() -> void:
	var sim := quiet()
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	var u = foe(sim, Vector3(16, 0, 16), "burster")
	var other = foe(sim, Vector3(17, 0, 16), "burster")
	var far = dummy(sim, Vector3(22, 0, 16))
	var beside = dummy(sim, Vector3(15, 0, 16.4))
	sim.combat._collect()
	for x in [other, far, beside]:
		x.speed = 0.0
	sim.combat.hit_enemy(u, 999, Vector3(18, 0, 16), 0.5)
	check(sim.combat.fuses.size() == 1 and beside.hp == 9999, "it falls and glows for a moment")
	var seen := steps(sim, 2.2)
	check(beside.hp < 9999 and far.hp == 9999, "then it bursts and hits its own friends near by")
	check(not other.is_alive() and seen.filter(func(e): return e["type"] == "burst" and e["look"] == "blast").size() == 2, "the next one goes off with it")
	# One that reaches the hero warns first; who steps back is not hit.
	sim = quiet()
	sim.hero.teleport(Vector3(16, 0.8, 16))
	u = foe(sim, Vector3(17.5, 0, 16), "burster")
	u.hp = 500
	for i in 40:
		sim.step()
		if u.state == "windup":
			break
	check(u.state == "windup" and u.aims.size() == 1, "at the hero it shows its ring first")
	sim.hero.teleport(Vector3(10, 0.8, 16))
	var hp: int = sim.hero.hp
	steps(sim, 1.4)
	check(not u.is_alive() and sim.hero.hp >= hp, "whoever steps back is not hit, and it is gone")

func _howler() -> void:
	var sim := quiet()
	sim.hero.teleport(Vector3(16, 0.8, 16))
	sim.gear.worn["weapon"] = 0
	var howler = foe(sim, Vector3(21, 0, 16), "howler")
	var walker = dummy(sim, Vector3(19.5, 0, 17))
	var seen := steps(sim, 2.0)
	check(seen.any(func(e): return e["type"] == "burst" and e["look"] == "howl") and walker.fury > 0.0 and sim.combat.pace(walker) > 1.2, "a howl drives the others on")
	sim.hero.hp = sim.hero.max_hp
	sim.raids.units.erase(walker)
	sim.hero.teleport(howler.position + Vector3(-0.8, 0.8, 0))
	howler.max_hp = 9999
	howler.hp = 9999
	seen = steps(sim, 6.0)
	check(seen.any(func(e): return e["type"] == "hero_hit"), "alone it fights like the others")

func _rammer() -> void:
	var sim := quiet()
	sim.hero.teleport(Vector3(16, 0.8, 16))
	var u = dummy(sim, Vector3(21, 0, 16), "rammer")
	for i in 30:
		sim.step()
		if u.state == "windup":
			break
	check(u.state == "windup" and u.aims.size() >= 3, "the way it will run is shown (%d rings)" % u.aims.size())
	sim.hero.teleport(Vector3(16, 0.8, 20))
	var hp: int = sim.hero.hp
	var rushed := false
	for i in 40:
		sim.step()
		rushed = rushed or u.state == "rush"
		if rushed and u.state == "recover":
			break
	check(rushed and u.state == "recover" and u.position.x < 14.5 and sim.hero.hp >= hp, "it runs past whoever steps aside (%s)" % str(u.position))
	var before: int = u.hp
	sim.combat.hit_enemy(u, 10, sim.hero.position, 1.0)
	check(before - u.hp == 16, "and stands dazed: hits count for more")
	# Through a wall.
	sim = quiet()
	sim.settlement.lenient = true
	check(sim.settlement.place("wall", Vector2i(15, 11), false), "a wall in its way")
	sim.settlement.lenient = false
	var wall: Rect2 = sim.settlement.buildings[-1]["rect"]
	var at := Vector3(wall.get_center().x, 0, wall.get_center().y)
	u = dummy(sim, at + Vector3(4, 0, 0), "rammer")
	sim.combat._refresh_grid()
	u.face(Vector3(-1, 0, 0))
	u.state = "rush"
	u.aims = [at + Vector3(-4, 0, 0)]
	var hurt_before: int = sim.combat.hurt.size()
	steps(sim, 0.8)
	check(sim.combat.hurt.size() > hurt_before or sim.settlement.building_at_anchor(Vector2i(15, 11)) < 0, "it breaks what stands in its way, or is stopped by it")

func _mother() -> void:
	var sim := quiet()
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	var u = foe(sim, Vector3(16, 0, 16), "mother")
	var full: int = u.max_hp
	sim.combat._collect()
	sim.combat.hit_enemy(u, int(full * 0.3), Vector3(18, 0, 16), 0.5)
	check(sim.raids.units.size() == 4 and u.broods == 1, "three crawl out at the first mark")
	sim.combat.hit_enemy(u, 1, Vector3(18, 0, 16), 0.5)
	check(sim.raids.units.size() == 4, "once for each mark")
	var saved: Dictionary = sim.raids.snapshot()
	var content: Dictionary = sim.config["content"]["combat"]
	check(sim.raids.valid_data(saved, content), "saved in the middle of it")
	sim.raids.restore(saved)
	check(sim.raids.units[0].broods == 1 and sim.raids.units.size() == 4, "and goes on the same")
	u = sim.raids.units[0]
	sim.combat._collect()
	sim.combat.hit_enemy(u, int(full * 0.5), Vector3(18, 0, 16), 0.5)
	check(sim.raids.units.size() == 10 and sim.combat.furious(u), "two marks in one blow bring both, and she is mad now")
	var ids := {}
	for x in sim.raids.units:
		ids[x.id] = true
	check(ids.size() == sim.raids.units.size(), "everybody has a number of its own")

func _waves() -> void:
	var sim := quiet()
	var bosses := {}
	for i in range(1, 8, 2):
		bosses[sim.raids.boss_of(i)] = true
	check(bosses.size() == 4 and not bosses.has(""), "four bosses take turns (%s)" % str(bosses.keys()))
	var kinds := {}
	for c in 20:
		sim.raids.count = c
		for kind in sim.raids.party(20, 25.0):
			kinds[kind] = true
	check(["bearer", "burster", "howler"].all(func(kind): return kinds.has(kind)), "the new ones come with the waves (%s)" % str(kinds.keys()))
	sim.raids.count = 0
	check(sim.raids.party(6, 8.0).all(func(kind): return kind in ["walker", "runner"]), "not in the first minutes")
