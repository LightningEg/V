extends "res://tests/moves_tests.gd"
## Two forms of a weapon (owner, 2026-12-28: "Give and take plus I swap weapons depending on situation"): each is better
## at one thing and worse at the other than the plain weapon. Simulation only; desktop / headless.

func _run() -> void:
	_give_and_take()
	_taking()
	_strip()
	_kept()
	print("Forms: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

## Harm a second: against one, or against a crowd that has come close (its nearest at arm's length).
func harm(kind: String, form: String, crowd: bool) -> float:
	var sim = armed(kind, 3)
	sim.strategy.ammo_locker = 100000
	var id: int = sim.gear.worn["weapon"]
	if form != "":
		sim.gear.items[id]["form"] = form
	var all: Array = []
	var at: Array = [Vector3(15.6, 0, 14)]
	if crowd:
		at = []
		for ring in [[6, 1.7], [9, 3.0], [9, 4.4]]:
			for i in ring[0]:
				at.append(Vector3(14, 0, 14) + Vector3(ring[1], 0, 0).rotated(Vector3.UP, TAU * i / ring[0] + ring[1]))
	for p in at:
		var u = dummy(sim, p)
		u.max_hp = 1000000
		u.hp = 1000000
		u.speed = 0.0
		all.append([u, p])
	for i in 200:
		sim.hero.hp = sim.hero.max_hp
		sim.gear.items[id]["wear"] = 0
		sim.strategy.ammo_locker = 100000
		sim.inventory.receive_worker("powder", 5, "hq")
		for row in all: # they come back at once
			row[0].position = row[1]
			row[0].stagger = 0.0
		sim.step()
		sim.drain_events()
	return all.reduce(func(sum, row): return sum + 1000000 - row[0].hp, 0) / (200 * sim.fixed_step)

func _give_and_take() -> void:
	for kind in ["machete", "spear", "hammer", "shotgun", "rifle", "sniper", "launcher"]:
		var one := {}
		var many := {}
		for form in ["", "big", "crowd"]:
			one[form] = harm(kind, form, false)
			many[form] = harm(kind, form, true)
		print("%s: one %d, big %d, crowd %d | many %d, big %d, crowd %d" % [kind, one[""], one["big"], one["crowd"], many[""], many["big"], many["crowd"]])
		check(one["big"] >= one[""] * 1.12 and one["big"] <= one[""] * 1.6, "%s: the form for big ones hits one harder" % kind)
		check(many["crowd"] >= many[""] * 1.12 and many["crowd"] <= many[""] * 2.2, "%s: the form for crowds does more to many" % kind)
		check(many["big"] < many["crowd"] * 0.85 and one["crowd"] < one["big"] * 0.85, "%s: and each is clearly worse at the other" % kind)

func _taking() -> void:
	var sim = armed("rifle", 2)
	var gear = sim.gear
	var id: int = gear.worn["weapon"]
	var take := func(form, coins := false): return sim.apply({"cmd": "gear", "action": "form", "id": id, "form": form, "coins": coins})
	sim.spoils.have = {"plate": 7, "sinew": 2}
	check(not take.call("big")["ok"], "not before mark III")
	gear.items[id]["mark"] = 3
	var level: int = sim.spoils.level("plate")
	check(take.call("big")["ok"] and gear.weapon()["look"] == "pierce" and gear.name_of(id) == "Heavy rifle III" and sim.spoils.unspent("plate") == 1, "a Heavy rifle for 6 plate (%s)" % gear.name_of(id))
	check(sim.spoils.level("plate") == level, "what the plates do by themselves does not fall")
	check(not take.call("big")["ok"] and not take.call("other")["ok"], "not twice, and only one there is")
	check(not take.call("crowd")["ok"], "the other form costs again")
	sim.neighbors.coins = 199
	check(not take.call("crowd", true)["ok"] and gear.form_of(id) == "big", "4 missing are 200 coins")
	sim.neighbors.coins = 230
	check(take.call("crowd", true)["ok"] and gear.form_of(id) == "crowd" and sim.neighbors.coins == 30 and sim.spoils.unspent("sinew") == 0, "changed for what is there and coins")
	check(gear.items[id].get("mark") == 3, "the mark stays")
	var axe: int = gear.items.keys()[0]
	check(not sim.apply({"cmd": "gear", "action": "form", "id": 999, "form": "big"})["ok"] and not sim.apply({"cmd": "gear", "action": "form", "id": axe})["ok"], "nothing that is not there")
	for kind in gear.cfg["weapons"]:
		var one: int = gear.add(kind)
		gear.items[one]["mark"] = 3
		for form in gear.FORMS:
			gear.items[one]["form"] = form
			gear.worn["weapon"] = one
			var target = dummy(sim, Vector3(15.4, 0, 14))
			target.max_hp = 100000
			target.hp = 100000
			check(strong(sim, target).size() == 1, "%s: its strong move still comes" % gear.name_of(one))
			sim.raids.units.erase(target)

func _strip() -> void:
	var sim = armed("rifle", 3)
	var gear = sim.gear
	var second: int = gear.add("rifle")
	gear.items[second]["mark"] = 3
	gear.items[second]["form"] = "crowd"
	gear.items[gear.worn["weapon"]]["form"] = "big"
	var strip = load("res://scripts/ui/quick_strip.gd").new()
	root.add_child(strip)
	strip.refresh(sim, 1.0)
	var ids: Array = strip.weapons.filter(func(b): return b.visible).map(func(b): return b.get_meta("item"))
	check(ids.has(second) and ids.has(gear.worn["weapon"]), "both rifles stand on the strip, one tap to swap (%s)" % str(ids))
	gear.worn["weapon"] = second
	strip.refresh(sim, 1.0)
	check(strip.weapons.filter(func(b): return b.visible).map(func(b): return b.get_meta("item")) == ids, "and nothing jumps")
	strip.free()

func _kept() -> void:
	var sim = armed("rifle", 3)
	var id: int = sim.gear.worn["weapon"]
	sim.gear.items[id]["form"] = "big"
	var content: Dictionary = sim.cfg if "cfg" in sim else sim.config["content"]["combat"]
	content = sim.config["content"]["combat"]
	var kept: Dictionary = sim.gear.snapshot()
	check(Gear.valid_data(kept, content), "saved")
	kept["items"][id]["mark"] = 2
	check(not Gear.valid_data(kept, content), "no form before mark III")
	kept["items"][id].merge({"mark": 3, "form": "x"}, true)
	check(not Gear.valid_data(kept, content), "no form nobody knows")
	kept["items"][id].erase("form")
	check(Gear.valid_data(kept, content), "a weapon from before is fine")
