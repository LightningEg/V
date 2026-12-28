extends "res://tests/foes_tests.gd"
## Whom enemies go for, and fights that walking in circles does not win (owner, 2026-12-24: "enemies should also ignore me
## if they cannot reach me ... they should attack whoever is attack them, so that they arenot on a building and me hitting
## them freely"). Simulation only; desktop / headless.

func _run() -> void:
	_lets_be_test()
	_behind_a_wall()
	_strikes_back()
	_towers_draw()
	_nest_strikes_back()
	_three_at_once()
	_lunges()
	_spits_ahead()
	_new_ones()
	_boss_turns()
	_guards_step_out()
	_packs()
	_after_the_fight()
	_same_again()
	print("Who they go for, new fights: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

const OUT := Vector3(16, 0, 16)

## Nobody of the town about: they would be nearer than what a test is about.
func empty_streets(sim) -> void:
	for w in sim.workers:
		w.sheltered = true
		w.position = Vector3(-20, 0, -20)

func aims_at(u) -> String:
	return str(u.focus.get("type", ""))

## The hero with nothing to strike with, so that nobody is angry at him.
func harmless(sim) -> void:
	sim.combat.cfg = sim.combat.cfg.duplicate(true)
	sim.gear.cfg = sim.gear.cfg.duplicate(true)
	for id in sim.gear.cfg["weapons"]:
		sim.gear.cfg["weapons"][id]["reach"] = 0.01

func _lets_be_test() -> void:
	var sim := quiet()
	harmless(sim)
	var u = dummy(sim, OUT, "walker")
	var began := false
	var let_go := -1
	for i in 120:
		# Always four metres away: it sees him and never gets to him.
		var off: Vector3 = sim.hero.position - u.position
		off = Vector3(off.x, 0, off.z).normalized() if i > 0 else Vector3(1, 0, 0)
		sim.hero.position = u.position + off * 4.0 + Vector3(0, 0.8, 0)
		sim.step()
		began = began or aims_at(u) == "hero"
		if began and let_go < 0 and aims_at(u) != "hero":
			let_go = i
	check(began, "one who sees the hero goes for him")
	check(let_go > 15 and let_go < 60, "whom it cannot get at it lets be after some seconds (%.1f)" % (let_go * 0.1))
	check(aims_at(u) in ["building", "hq", "hero"], "and goes for the town (%s)" % aims_at(u))
	# Next to it he counts again only when it has had enough of being bored; but whoever strikes it counts at once.
	u.bored = 6.0
	u.gave_up = {"type": "hero", "id": -1}
	check(sim.combat._choose(u, false).get("type", "") != "hero", "for a while it does not look at him")
	sim.combat.hit_enemy(u, 5, sim.hero.position, 0.5, false, {"type": "hero"})
	check(sim.combat._choose(u, false).get("type", "") == "hero", "until he strikes it")

func _behind_a_wall() -> void:
	var sim := quiet()
	harmless(sim)
	sim.settlement.lenient = true
	for x in range(10, 21):
		sim.settlement.place("wall", Vector2i(x, 11), false)
	sim.settlement.lenient = false
	var wall: Rect2 = sim.settlement.buildings[-1]["rect"]
	var z := wall.get_center().y
	sim.sync_stations()
	sim.hero.teleport(Vector3(wall.get_center().x - 5.0, 0.8, z - 1.4))
	var u = dummy(sim, Vector3(wall.get_center().x - 5.0, 0, z + 1.4), "walker")
	var seen := {}
	for i in 30:
		sim.step()
		if i > 6:
			seen[aims_at(u)] = true
	check(not seen.has("hero"), "whoever stands behind a wall is not worth the trouble, the town is (%s)" % str(seen.keys()))
	sim.combat.hit_enemy(u, 5, sim.hero.position, 0.5, false, {"type": "hero"})
	var after := {}
	var broke := false
	for i in 40:
		if i % 10 == 0:
			sim.combat.hit_enemy(u, 5, sim.hero.position, 0.0, false, {"type": "hero"})
		sim.step()
		after[aims_at(u)] = true
		broke = broke or sim.combat.hurt.size() > 0
	check(after.has("hero") or broke, "strikes over the wall make it come through (%s)" % str(after.keys()))

## It gnaws at a house and is shot from far away.
func _strikes_back() -> void:
	var sim := quiet()
	var house := built(sim, "shelter", OUT)
	var c: Vector2 = house["rect"].get_center()
	var at := Vector3(c.x, 0, house["rect"].end.y + 0.7)
	sim.hero.teleport(at + Vector3(0, 0.8, 8.0))
	sim.gear.worn["weapon"] = 0
	empty_streets(sim)
	var u = dummy(sim, at, "brute")
	steps(sim, 0.8)
	check(aims_at(u) == "building", "fixture: a Brute is busy with a house (%s)" % aims_at(u))
	sim.combat.hit_enemy(u, 5, sim.hero.position, 0.5, false, {"type": "hero"})
	var turned := -1
	for i in 40:
		sim.step()
		if turned < 0 and aims_at(u) == "hero":
			turned = i
	check(turned >= 0 and turned <= 20, "it turns on whoever shoots it, from beyond its sight (after %.1f s)" % (turned * 0.1))
	# Whoever stops and stays away is forgotten again.
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	steps(sim, 9.0)
	check(aims_at(u) in ["building", "hq"], "and goes back to the town when nobody hits it any more (%s)" % aims_at(u))
	# The same with a Guard.
	sim = quiet()
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	u = dummy(sim, Vector3(22, 0, 16), "walker")
	sim.guards.add("shooter")
	var g = sim.guards.units[0]
	g.position = Vector3(22, 0, 24)
	sim.combat._collect()
	sim.combat.strike_all(g.position, Vector3(0, 0, -1), sim.gear.weapon_of(g.gun), 5, 9.0, u, 1.0, {"type": "guard", "id": g.id})
	check(sim.combat._choose(u, false) == {"type": "guard", "id": g.id}, "a Guard draws whom he shoots")
	sim.guards.units.clear()
	check(sim.combat._choose(u, false).get("type", "") in ["building", "hq"], "and is forgotten when he is gone")
	# A looter with a full sack only wants to get away.
	var l = dummy(sim, Vector3(22, 0, 16), "looter")
	l.loot = {"wood": 3}
	sim.combat.hit_enemy(l, 5, sim.hero.position, 0.5, false, {"type": "hero"})
	check(sim.combat._choose(l, false).get("type", "") == "exit", "a looter with your goods runs")

func _towers_draw() -> void:
	var sim := quiet()
	sim.settlement.grant_blueprint("guard_tower")
	var tower := built(sim, "guard_tower", OUT)
	check(not tower.is_empty(), "fixture: a tower")
	var u = dummy(sim, Vector3(tower["rect"].get_center().x + 6.0, 0, tower["rect"].get_center().y), "walker")
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	sim.strategy.ammo_locker = 30
	steps(sim, 2.5)
	check(aims_at(u) == "building" and u.focus["anchor"] == tower["anchor"], "a tower draws those it shoots")
	sim.hero.teleport(u.position + Vector3(2.0, 0.8, 0))
	check(sim.combat._choose(u, false).get("type", "") == "hero", "but not from somebody at hand")

func _nest_strikes_back() -> void:
	var sim := quiet()
	var nest: Dictionary = sim.nests.nests[0]
	for e in nest["enemies"].slice(1):
		e.damage(9999)
	var u = nest["enemies"][0]
	u.kind = "walker"
	u.configure(u.id, sim.combat.cfg["enemies"]["walker"], nest["center"])
	u.max_hp = 9999
	u.hp = 9999
	var way: Vector3 = Vector3(-nest["center"].x, 0, -nest["center"].z).normalized()
	sim.hero.teleport(nest["center"] + way * 16.0 + Vector3(0, 0.8, 0))
	sim.gear.worn["weapon"] = 0
	var far := 0.0
	var jump := 0.0
	for i in 250:
		var before: Vector3 = u.position
		if i < 100 and i % 10 == 0: # shot at from outside its place
			sim.combat.hit_enemy(u, 3, sim.hero.position, 0.0, false, {"type": "hero"})
			sim.hero.hp = 100
		if i == 100:
			sim.hero.teleport(Vector3(-20, 0.8, -20))
		sim.step()
		far = maxf(far, u.position.distance_to(nest["center"]))
		jump = maxf(jump, before.distance_to(u.position))
	check(far > float(sim.nests.data["leash"]) + 1.0, "one of a nest comes out to whoever shoots it from outside (%.1f m)" % far)
	check(jump < 1.0, "it walks, it does not jump (%.2f m in a step)" % jump)
	check(u.position.distance_to(u.home) < 0.6 and not u.active, "and goes back to its place (%.1f m off)" % u.position.distance_to(u.home))

func _three_at_once() -> void:
	var sim := quiet()
	sim.hero.teleport(OUT + Vector3(0, 0.8, 0))
	sim.gear.worn["weapon"] = 0
	for i in 8:
		var a := TAU * float(i) / 8.0
		dummy(sim, OUT + Vector3(cos(a), 0, sin(a)) * 3.0, "walker")
	var most := 0
	var struck := {}
	for i in 150:
		sim.hero.hp = 100
		sim.step()
		var now: Array = sim.raids.units.filter(func(u): return u.state == "windup" and aims_at(u) == "hero")
		most = maxi(most, now.size())
		for u in now:
			struck[u.id] = true
	check(most == 3, "at most three go for the hero at once (%d)" % most)
	check(struck.size() >= 6, "and they take turns (%d of 8)" % struck.size())

func _lunges() -> void:
	# In circles round a Brute, always moving, never reading it.
	var round := func(reads: bool) -> int:
		var sim := quiet()
		harmless(sim)
		var u = dummy(sim, OUT, "brute")
		sim.hero.teleport(OUT + Vector3(2.2, 0.8, 0))
		var lost := 0
		for i in 200:
			var off := Vector3(sim.hero.position.x - u.position.x, 0, sim.hero.position.z - u.position.z)
			var d := maxf(off.length(), 0.01)
			var out := off / d
			sim.hero.direction = (Vector3(-out.z, 0, out.x) + out * clampf(2.2 - d, -1.0, 1.0)).normalized()
			if reads and u.state == "windup" and u.remaining < 0.6:
				sim.hero.direction = out
			sim.hero.hp = 100
			sim.step()
			lost += 100 - sim.hero.hp
		return lost
	var blind: int = round.call(false)
	var reads: int = round.call(true)
	check(blind >= 100, "walking in circles round a Brute costs health (%d in 20 s)" % blind)
	check(reads == 0, "stepping back in time costs none (%d)" % reads)
	# No lunge goes through a wall.
	var sim := quiet()
	sim.settlement.lenient = true
	sim.settlement.place("wall", Vector2i(15, 11), false)
	sim.settlement.lenient = false
	var c: Vector2 = sim.settlement.buildings[-1]["rect"].get_center()
	sim.combat._refresh_grid()
	var u = dummy(sim, Vector3(c.x, 0, c.y + 1.2), "brute")
	sim.hero.teleport(Vector3(c.x, 0.8, c.y - 1.2))
	u.focus = {"type": "hero"}
	sim.combat._wind_up(u, sim.hero.position, sim.combat._rule(u))
	for i in 3:
		sim.combat._lunge(u, 0.1)
	check(u.position.z > c.y + 0.4, "no lunge goes through a wall")

func _spits_ahead() -> void:
	var walk := func(turns: bool) -> Array:
		var sim := quiet()
		harmless(sim)
		sim.hero.teleport(Vector3(10, 0.8, 16))
		var u = dummy(sim, Vector3(16, 0, 11), "spitter")
		u.speed = 0.0
		var hit := 0
		var burnt := 0
		var ring := Vector3.INF
		for i in 60:
			sim.hero.direction = Vector3(1, 0, 0)
			if turns and u.state == "windup" and u.remaining < 0.75:
				sim.hero.direction = Vector3(-1, 0, 0)
			var was: int = sim.combat.pools.size()
			sim.step()
			if u.state == "windup" and not ring.is_finite():
				ring = u.aims[0]
				check(ring.x > sim.hero.position.x + 1.5, "it spits where he is going (%.1f m ahead)" % (ring.x - sim.hero.position.x))
			for e in sim.drain_events():
				if e["type"] == "hero_hit":
					if int(e["damage"]) > 6:
						hit += 1
					else:
						burnt += 1
			if sim.combat.pools.size() > was:
				break
		return [hit, burnt, sim]
	var on: Array = walk.call(false)
	var back: Array = walk.call(true)
	check(on[0] == 1 and back[0] == 0, "who walks on is hit, who turns round is not (%d, %d)" % [on[0], back[0]])
	var sim = on[2]
	sim.raids.units.clear()
	sim.hero.hp = 100
	sim.hero.direction = Vector3.ZERO
	sim.hero.teleport(sim.combat.pools[0]["at"] + Vector3(0, 0.8, 0))
	sim.drain_events()
	var left := 0
	for i in 60:
		sim.step()
		left += sim.drain_events().filter(func(e): return e["type"] == "hero_hit").size()
	check(left >= 6 and left <= 9 and sim.combat.pools.is_empty(), "what it leaves on the ground burns for four seconds (%d times), then it is gone" % left)

func _new_ones() -> void:
	# The Stomper: a ring round itself.
	var sim := quiet()
	harmless(sim)
	sim.hero.teleport(OUT + Vector3(1.5, 0.8, 0))
	var u = dummy(sim, OUT, "stomper")
	for i in 20:
		sim.step()
		if u.state == "windup":
			break
	check(u.state == "windup" and u.aims == [Vector3(u.position.x, 0, u.position.z)], "a Stomper shows the ring round itself")
	sim.hero.hp = 100
	steps(sim, 1.2)
	check(sim.hero.hp < 100, "who stays in it is hit")
	# The Leaper.
	sim = quiet()
	harmless(sim)
	sim.hero.teleport(OUT + Vector3(5, 0.8, 0))
	u = dummy(sim, OUT, "leaper")
	var ring := Vector3.INF
	var step_most := 0.0
	for i in 40:
		var before: Vector3 = u.position
		sim.step()
		step_most = maxf(step_most, before.distance_to(u.position))
		if u.state == "windup":
			ring = u.aims[0]
			sim.hero.teleport(OUT + Vector3(5, 0.8, 5))
		if ring.is_finite() and u.state == "recover":
			break
	check(ring.is_finite() and u.position.distance_to(ring) < 0.05 and sim.hero.hp == 100, "a Leaper lands where its ring was and hits nobody who has left it")
	check(step_most > 0.6 and step_most < 2.0, "it flies there (%.1f m in a step)" % step_most)
	# The Dragger.
	sim = quiet()
	harmless(sim)
	sim.hero.teleport(OUT + Vector3(5, 0.8, 0))
	u = dummy(sim, OUT, "dragger")
	var seen := steps(sim, 2.2)
	check(seen.any(func(e): return e["type"] == "burst" and e["look"] == "hook") and sim.combat._gap(sim.hero.position, u.position) < 2.0, "a Dragger's hook brings the hero to its feet (%.1f m)" % sim.combat._gap(sim.hero.position, u.position))
	sim = quiet()
	harmless(sim)
	sim.hero.teleport(OUT + Vector3(5, 0.8, 0))
	u = dummy(sim, OUT, "dragger")
	for i in 30:
		sim.step()
		if u.state == "windup":
			sim.hero.teleport(OUT + Vector3(5, 0.8, 2.0))
		elif u.state == "recover":
			break
	check(sim.hero.hp == 100 and not sim.hero.dragged.is_finite(), "a step to the side and it catches nobody")
	sim = quiet()
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	sim.guards.add("tank")
	var g = sim.guards.units[0]
	g.position = OUT + Vector3(5, 0, 0)
	g.speed = 0.0
	u = dummy(sim, OUT, "dragger")
	u.speed = 0.0
	for i in 40:
		sim.step()
		if u.state == "recover":
			break
	steps(sim, 0.4)
	check(g.position.x < OUT.x + 2.6, "Guards are dragged too (%.1f m)" % (OUT.x + 5.0 - g.position.x))
	# No hook goes through a wall.
	sim = quiet()
	harmless(sim)
	sim.settlement.lenient = true
	sim.settlement.place("wall", Vector2i(15, 11), false)
	sim.settlement.lenient = false
	var c: Vector2 = sim.settlement.buildings[-1]["rect"].get_center()
	sim.combat._refresh_grid()
	u = dummy(sim, Vector3(c.x, 0, c.y + 1.6), "dragger")
	sim.hero.teleport(Vector3(c.x, 0.8, c.y - 1.6))
	u.focus = {"type": "hero"}
	sim.combat._wind_up(u, sim.hero.position, sim.combat._rule(u))
	sim.combat._hook(u)
	check(not sim.hero.dragged.is_finite() and sim.hero.hp == 100, "no hook goes through a wall")

func _boss_turns() -> void:
	var sim := quiet()
	harmless(sim)
	sim.hero.teleport(OUT + Vector3(2.4, 0.8, 0))
	var u = dummy(sim, OUT, "crusher")
	var looks: Array = []
	var hit := {}
	for i in 140:
		sim.hero.hp = 100
		sim.hero.position = u.position + Vector3(2.4, 0.8, 0)
		sim.step()
		var last := ""
		for e in sim.drain_events():
			if e["type"] == "burst":
				last = str(e["look"])
				looks.append(last)
			elif e["type"] == "hero_hit":
				hit[last] = int(hit.get(last, 0)) + 1
	check(looks.size() >= 3 and looks[0] == "slam" and looks[1] == "quake" and looks[2] == "slam", "a Crusher's two blows take turns (%s)" % str(looks))
	check(hit.has("slam") and not hit.has("quake"), "close to it the outer ring does not hurt")
	sim = quiet()
	harmless(sim)
	u = dummy(sim, OUT, "crusher")
	var hurt := 0
	for i in 60:
		sim.hero.hp = 100
		sim.hero.position = u.position + Vector3(4.2, 0.8, 0)
		sim.step()
		hurt += sim.drain_events().filter(func(e): return e["type"] == "hero_hit").size()
	check(hurt >= 1, "four metres away it does")

func _guards_step_out() -> void:
	var sim := quiet()
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	sim.guards.add("tank")
	var g = sim.guards.units[0]
	g.position = OUT + Vector3(1.5, 0, 0)
	sim.combat.pools = [{"at": OUT, "left": 30.0, "blast": 2.0, "damage": 1, "beat": 9.0}]
	steps(sim, 1.5)
	check(sim.combat._gap(g.position, OUT) >= 2.0, "a Guard steps out of what burns (%.1f m)" % sim.combat._gap(g.position, OUT))
	sim.combat._rings = [[OUT, 6.0, 3.0, Vector3(1, 0, 0)]]
	g.position = OUT + Vector3(3.4, 0, 0)
	for i in 6:
		sim.combat._leaves_ring(g, 0.1)
	check(sim.combat._gap(g.position, OUT) < 3.0, "into the middle of a ring that is safe there (%.1f m)" % sim.combat._gap(g.position, OUT))

func _packs() -> void:
	var sim := quiet()
	var data: Array = sim.raids.rules()["packs"]
	var kinds := {}
	var good := true
	for c in 40:
		sim.raids.count = c * 2 # no boss
		var party: Array = sim.raids.party(16, 40.0) # fewer than most_units, so no pack is cut short
		good = good and party == sim.raids.party(16, 40.0) and party.reduce(func(sum, k): return sum + int(sim.combat.cfg["enemies"][k]["points"]), 0) == 16
		for k in party:
			kinds[k] = true
		var ends := {0: true} # places where one pack can end and the next begin
		for i in party.size():
			if ends.has(i):
				for pack in data:
					if party.slice(i, i + pack["kinds"].size()) == pack["kinds"]:
						ends[i + pack["kinds"].size()] = true
		good = good and ends.has(party.size())
	check(good, "a wave is made of packs, the same one for the same game")
	check(["stomper", "leaper", "dragger"].all(func(k): return kinds.has(k)), "with the new ones among them (%s)" % str(kinds.keys()))
	for k in sim.combat.cfg["enemies"]:
		check(ResourceLoader.exists("res://assets/ui/icons/enemies/%s.svg" % k), "%s has a face" % k)

## Who hid goes back to work, and nobody makes the whole town look for work in one step.
func _busy(sim) -> int:
	return sim.workers.filter(func(w): return w.task != "" or not w.route.is_empty() or not w.job.is_empty()).size()

func _after_the_fight() -> void:
	var sim := make(5) # a poor town: there is work for everybody
	sim.raids.enable()
	sim.raids.band_wait = 99999.0
	sim.raids.wait = 99999.0
	while sim.workers.size() < 14:
		sim.debug_admit_survivor()
	sim.autostaff.set_enabled(true)
	for i in 300:
		sim.step()
	var at_work := _busy(sim)
	sim.combat.cfg = sim.combat.cfg.duplicate(true)
	sim.combat.cfg["people"]["fear"] = 40.0
	var u = dummy(sim, Vector3(6, 0, 10), "walker")
	u.speed = 0.0
	sim.hero.teleport(Vector3(-20, 0.8, -20))
	var hid := 0
	for i in 80:
		sim.step()
		hid = maxi(hid, sim.combat.hiding.size())
	check(hid >= 5, "fixture: people hide (%d)" % hid)
	sim.raids.units.clear()
	for i in 80:
		sim.step()
	var busy := _busy(sim)
	check(sim.combat.hiding.is_empty() and at_work > 0 and busy >= at_work - 1, "afterwards they work again (%d, before %d)" % [busy, at_work])

func _same_again() -> void:
	var life := func() -> Array:
		var sim := quiet()
		sim.hero.teleport(OUT + Vector3(0, 0.8, 0))
		sim.guards.add("shooter")
		var k := 0
		for kind in ["leaper", "stomper", "dragger", "spitter", "crusher", "runner"]:
			foe(sim, OUT + Vector3(6, 0, float(k) - 3.0), kind)
			k += 1
		for i in 200:
			sim.hero.direction = Vector3(cos(i * 0.1), 0, sin(i * 0.1))
			sim.hero.hp = 100
			sim.step()
		var saved: Dictionary = sim.raids.snapshot()
		return [sim.state_digest(), sim.raids.units.map(func(u): return [u.kind, u.hp, u.position]), sim.raids.valid_data(saved, sim.config["content"]["combat"]), sim]
	var a: Array = life.call()
	var b: Array = life.call()
	check(a[0] == b[0] and a[1] == b[1], "the same fight goes the same way twice")
	check(a[2], "it can be saved in the middle")
	var sim = a[3]
	sim.raids.restore(sim.raids.snapshot())
	sim.combat.restore(sim.combat.snapshot())
	steps(sim, 3.0)
	check(sim.combat.pools.size() <= 12, "and goes on after loading")
