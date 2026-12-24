extends "res://tests/audit/kite_probe.gd"
## Is "Safe" safe, and how hard is the Warden? A measurement, not a gate suite (logs/18 §4 and §6).
## godot --headless --path . --script res://tests/audit/road_probe.gd -- squads
## godot --headless --path . --script res://tests/audit/road_probe.gd -- warden machete|hammer|... [guards=0] [mark=1] [skills=0]
func _run() -> void:
	var part := Array(OS.get_cmdline_user_args())
	if part[0] == "squads":
		for level in 4:
			for many in [2, 4, 6]:
				_squad(level, many)
	else:
		var asked := {"guards": 0, "mark": 1, "skills": 0}
		for a in part.slice(2):
			asked[a.get_slice("=", 0)] = int(a.get_slice("=", 1))
		_warden(part[1], asked)
	quit(0)

func crew(sim, many: int) -> void:
	sim.raids.band_wait = 99999.0
	for i in many:
		sim.guards.add("tank" if i % 2 == 0 else "shooter")
	sim.inventory.set_holder_capacity("hq", 20000)
	sim.inventory.receive_worker("bread", 100)
	sim.strategy.ammo_locker = 60

func _squad(level: int, many: int) -> void:
	for nest_no in 1:
		var sim := quiet()
		crew(sim, many)
		sim.hero.teleport(Vector3(-20, 0.8, -20))
		var best := {}
		for nest in sim.nests.nests:
			if int(nest["level"]) == level and not nest.has("pass") and (best.is_empty() or nest["center"].length() < best["center"].length()):
				best = nest
		if best.is_empty():
			return
		for s in sim.settlement.land.Valley.all_sections() if "Valley" in sim.settlement.land else []:
			sim.settlement.revealed[s] = true
		sim.settlement.revealed[best["section"]] = true
		var says: String = sim.squads.guess(best["section"], sim.squads.ready())
		var went: Dictionary = sim.apply({"cmd": "squad", "action": "send", "section": best["section"], "guards": many})
		var t := 0
		while t < 5000 and not sim.squads.squads.is_empty():
			sim.hero.hp = 100
			sim.step()
			t += 1
		print("SQUAD level %d, %d infected, %d guards: %s -> %s, %d of %d back, %.0f s %s" % [level, best["enemies"].size(), many, says, "cleared" if best["cleared"] else "not cleared", sim.guards.units.size(), many, t * 0.1, "" if went["ok"] else went["reason"]])

func _warden(weapon: String, asked: Dictionary) -> void:
	var won := 0
	var words: Array = []
	for r in 4:
		var sim := quiet()
		crew(sim, asked["guards"])
		sim.strategy.ammo_locker = 400
		sim.inventory.receive_worker("powder", 200)
		var id: int = sim.gear.add(weapon)
		sim.gear.items[id]["mark"] = asked["mark"] if asked["mark"] > 1 else 1
		if asked["mark"] < 2:
			sim.gear.items[id].erase("mark")
		sim.gear.worn["weapon"] = id
		if asked["skills"] > 0:
			for p in sim.skills._defs:
				if str(sim.skills._defs[p]["branch"]) == "fight" and not sim.skills._defs[p].has("endless"):
					sim.skills.perks[p] = mini(asked["skills"], sim.skills._defs[p].get("levels", [0]).size())
			sim.skills._apply()
			sim.gear.worn["armour"] = sim.gear.add("plates")
		var at: Vector3 = sim.nests.nest_at(sim.land.pass_at())["center"]
		sim.settlement.revealed[sim.land.pass_at()] = true
		if asked["guards"] > 0:
			sim.apply({"cmd": "squad", "action": "send", "section": sim.land.pass_at(), "guards": asked["guards"]})
			for i in 900:
				if sim.squads.squads.is_empty() or sim.squads.squads[0]["state"] == "there":
					break
				sim.step()
		sim.hero.teleport(at + Vector3(0, 0.8, -8.0 + 0.3 * r))
		sim.hero.hp = sim.hero.max_hp
		var t := 0
		var lost := 0
		while t < 3000 and not sim.warden.is_open() and sim.hero.hp > 1:
			var live: Array = sim.combat._enemies.filter(func(e): return e.is_alive() and e.position.distance_to(sim.hero.position) < 9.0)
			var boss_at: Vector3 = (sim.warden.boss.position - sim.hero.position) * Vector3(1, 0, 1)
			if live.is_empty():
				sim.hero.direction = (at - sim.hero.position).normalized() * Vector3(1, 0, 1)
			else:
				var reach := minf(float(sim.gear.weapon()["reach"]), 5.5)
				steer(sim, live, reach, "circle")
				var round_it: Vector3 = sim.hero.direction
				steer(sim, live, reach, "read")
				# Whoever shoots goes near enough to hit him as long as nothing is about to land here.
				if reach > 4.0 and sim.hero.direction == round_it and boss_at.length() > reach + 0.5:
					sim.hero.direction = boss_at.normalized()
			var before: int = sim.hero.hp
			sim.step()
			sim.drain_events()
			lost += maxi(0, before - sim.hero.hp)
			if not sim.combat.hero_awake() or sim.hero.hp <= 0:
				break
			t += 1
		won += 1 if sim.warden.is_open() else 0
		words.append("%.0f s, boss %d%%, lost %d" % [t * 0.1, 100 * sim.warden.boss.hp / sim.warden.boss.max_hp if not sim.warden.is_open() else 0, lost])
	print("WARDEN %s %s: won %d/4 (%s)" % [weapon, asked, won, "; ".join(words)])
