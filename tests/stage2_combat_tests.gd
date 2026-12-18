extends SceneTree
## Stage 2 (one combat, master 4.10, cards M5-03 / M5-04): a nest clearing is decided by
## preparation. The hero leads it at the nest; chosen Guards walk real routes there; the result
## shown before the start is the result that happens (cleared safe / cleared with hurt / the nest
## loses points for good). Nobody dies; the healthy floor holds; the reward is exactly 10 scrap;
## a save taken mid-fight loads as a Retreat; v29 saves migrate (guard posts, groups, raids, patrol,
## Guard Training, walkers, practice).
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
var n := 0
var fail := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func make(seed_value: int = 41) -> SimWorld:
	var sim := SimWorld.new()
	var config := Config.load_data()
	config["clock"]["default_difficulty"] = "standard"
	sim.setup(config, seed_value)
	sim.daynight.enabled = false
	return sim

func grow(sim: SimWorld, total: int) -> void:
	while sim.workers.size() < total:
		sim.add_worker(sim.faction.arrive())

func guards(sim: SimWorld, ids: Array) -> void:
	for id in ids:
		var r: Dictionary = sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": "guard", "quantity": 1})
		if not r["ok"]:
			printerr("assign failed: ", r["reason"])
	for i in range(5):
		sim.step()

## The nest with the most points (revealed), so all three outcomes can be built from it.
func big_nest(sim: SimWorld) -> Dictionary:
	var best: Dictionary = {}
	for nest in sim.nests.nests:
		if best.is_empty() or sim.clearing.nest_points(nest) > sim.clearing.nest_points(best):
			best = nest
	sim.settlement.revealed[best["section"]] = true
	return best

func at_nest(sim: SimWorld, nest: Dictionary) -> void:
	sim.settlement.revealed[nest["section"]] = true
	sim.hero.teleport(nest["center"] + Vector3(0, 0.8, 3.0))

## Put these Guards at the nest (so the fight starts at once).
func gather_at(sim: SimWorld, nest: Dictionary, ids: Array) -> void:
	for k in range(ids.size()):
		var a := TAU * float(k) / float(maxi(1, ids.size()))
		sim.workers[ids[k]].position = nest["center"] + Vector3(cos(a) * 2.0, 0, sin(a) * 2.0)
		sim.workers[ids[k]].route.clear()

## Step until the clearing ends; returns the events it emitted.
func finish(sim: SimWorld, limit: int = 1500) -> Array:
	var events: Array = []
	for i in range(limit):
		sim.step()
		events.append_array(sim.drain_events())
		if not sim.clearing.active():
			break
	return events

func count(events: Array, kind: String) -> int:
	return events.filter(func(e): return e["type"] == kind).size()

func scrap_total(sim: SimWorld) -> int:
	var inv = sim.inventory
	return int(inv.stock_snapshot().get("scrap", 0)) + int(inv.cargo_snapshot().get("scrap", 0)) + int(inv.cache_snapshot().get("scrap", 0))

func _run() -> void:
	_rule()
	_outcomes()
	_auto_off()
	_retreat()
	_knocked_out()
	_floor()
	_no_deaths()
	_reward()
	_guards_set()
	_routes()
	_migration()
	await _mid_fight_save()
	print("Stage 2 combat: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

## The master rule, exactly: points per infected, words, hero/Guard strength, the three outcomes.
func _rule() -> void:
	var sim := make()
	var c = sim.clearing
	var walker_hp := int(sim.config["combat"]["walker_hp"])
	check(c.infected_points(walker_hp) == 2 and c.infected_points(1) == 1 and c.infected_points(0) == 0, "an infected is worth ceil(2 x hp / full hp) points")
	check(c.word(5) == "SMALL" and c.word(6) == "MEDIUM" and c.word(10) == "MEDIUM" and c.word(11) == "LARGE", "words: SMALL <= 5, MEDIUM <= 10, LARGE above")
	check(c.hero_strength() == 2 and c.guard_strength() == 3 and c.hero_weapon_name() == "crowbar", "the hero with a crowbar is 2, a Guard 3")
	var nest := big_nest(sim)
	var p: int = c.nest_points(nest)
	check(p >= 6 and p <= 10, "a valley nest is 3-5 infected = 6-10 points (%d)" % p)
	# The same rule the fight uses, for every group up to 6 Guards plus the hero.
	var ok := true
	for g in range(0, 7):
		for joins in [true, false]:
			var r: Dictionary = c.predict(nest["id"], g, joins)
			var group: int = g * 3 + (2 if joins else 0)
			var members: int = g + (1 if joins else 0)
			var outcome := "clear_safe" if float(group) >= 1.25 * float(p) else ("clear_hurt" if group >= p else "damage")
			var hurt := 0 if outcome == "clear_safe" else (ceili(float(members) / 2.0) if group > 0 else 0)
			if r["group"] != group or r["outcome"] != outcome or r["hurt"] != hurt:
				ok = false
	check(ok, "predict follows the master rule for 0-6 Guards with and without the hero")

## predict == result for each of the three outcomes.
func _outcomes() -> void:
	for outcome in ["clear_safe", "clear_hurt", "damage"]:
		var sim := make()
		grow(sim, 10)
		guards(sim, [0, 1, 2, 3, 4, 5, 6])
		var nest := big_nest(sim)
		var p: int = sim.clearing.nest_points(nest)
		var pick := {}
		for g in range(0, 7):
			for joins in [true, false]:
				if pick.is_empty() and (g > 0 or joins) and sim.clearing.predict(nest["id"], g, joins)["outcome"] == outcome:
					pick = {"g": g, "joins": joins}
		check(not pick.is_empty(), "%s: a group exists for it (nest %d points)" % [outcome, p])
		if pick.is_empty():
			continue
		var plan: Dictionary = sim.clearing.predict(nest["id"], pick["g"], pick["joins"])
		at_nest(sim, nest)
		var ids: Array = sim.clearing.pick_guards(nest["id"], pick["g"])
		gather_at(sim, nest, ids)
		var hp_before: int = sim.hero.hp
		check(sim.apply({"cmd": "clearing", "action": "lead", "nest": nest["id"], "guards": pick["g"]})["ok"], "%s: Lead a clearing (%d Guards, hero %s)" % [outcome, pick["g"], "joins" if pick["joins"] else "stands back"])
		if not pick["joins"]:
			sim.apply({"cmd": "clearing", "action": "auto"})
		var events := finish(sim)
		var last: Dictionary = sim.clearing.last
		check(last.get("outcome", "") == outcome and last["plan"]["group"] == plan["group"] and int(last["hurt"]) == int(plan["hurt"]), "%s: the result is the prediction (%s, hurt %d of %d)" % [outcome, str(last.get("outcome", "")), int(last.get("hurt", -1)), int(plan["hurt"])])
		if outcome == "damage":
			check(not nest["cleared"] and sim.clearing.nest_points(nest) == p - int(plan["group"]) and int(last["lost"]) == int(plan["group"]), "damage: the nest loses exactly the group's %d points" % int(plan["group"]))
			check(count(events, "nest_damaged") == 1, "damage: the nest's loss is reported")
		else:
			check(nest["cleared"] and sim.nests.alive(nest) == 0 and count(events, "nest_cleared") == 1, "%s: the nest is cleared" % outcome)
		if outcome == "clear_safe":
			check(count(events, "worker_injured") == 0 and sim.hero.hp == hp_before, "clear_safe: nobody is hurt")
		for gid in ids:
			if sim.workers[gid].health_status == "healthy":
				check(not sim.groups.drives(sim.workers[gid]), "%s: Guard %d goes back to what it did" % [outcome, gid])
				break

func _auto_off() -> void:
	var sim := make()
	grow(sim, 6)
	guards(sim, [0, 1])
	var nest := big_nest(sim)
	at_nest(sim, nest)
	sim.workers[0].position = Vector3(0, 0, 4)
	sim.workers[1].position = Vector3(1, 0, 4)
	check(sim.apply({"cmd": "clearing", "action": "lead", "nest": nest["id"], "guards": 2})["ok"] and sim.clearing.state == "gathering", "with Guards away, the clearing waits for them")
	check(sim.apply({"cmd": "clearing", "action": "auto"})["ok"] and not sim.clearing.hero_joins, "Auto OFF: the hero stands back")
	var hp: int = sim.hero.hp
	finish(sim)
	var plan: Dictionary = sim.clearing.last.get("plan", {})
	check(int(plan.get("members", -1)) == 2 and int(plan.get("group", -1)) == 6, "Auto OFF: the hero's strength is not counted (%s)" % str(plan))
	check(sim.hero.hp == hp and Rules.planar_delta(sim.hero.position, nest["center"]).length() < 4.0, "Auto OFF: the hero is never hurt")

func _retreat() -> void:
	var sim := make()
	var nest := big_nest(sim)
	at_nest(sim, nest)
	var p: int = sim.clearing.nest_points(nest)
	sim.apply({"cmd": "clearing", "action": "lead", "nest": nest["id"], "guards": 0})
	check(sim.clearing.fighting(), "the hero alone fights at once")
	for i in range(50):  # 5 s of an 8 s fight: the hero alone (2 points) has dealt 1
		sim.step()
	var dealt: int = sim.clearing.dealt_int
	var hp: int = sim.hero.hp
	check(sim.apply({"cmd": "clearing", "action": "retreat"})["ok"] and not sim.clearing.active(), "Retreat ends the fight now")
	check(dealt > 0 and sim.clearing.nest_points(nest) == p - dealt and sim.clearing.last["retreat"], "damage done before the Retreat stays (%d points)" % dealt)
	check(sim.hero.hp == hp and int(sim.clearing.last["hurt"]) == 0, "nobody is hurt by a Retreat")
	for i in range(50):
		sim.step()
	check(sim.clearing.nest_points(nest) == p - dealt, "the nest never grows back")
	sim.nests.on_day()
	check(sim.clearing.nest_points(nest) == p - dealt, "not even at dawn")
	check(not sim.apply({"cmd": "clearing", "action": "retreat"})["ok"], "Retreat needs a running clearing")

func _knocked_out() -> void:
	var sim := make()
	var nest := big_nest(sim)
	at_nest(sim, nest)
	var plan: Dictionary = sim.clearing.predict(nest["id"], 0, true)
	check(plan["outcome"] == "damage" and plan["hurt"] == 1, "the hero alone against a nest: damage, one hurt (%s)" % plan["text"])
	sim.apply({"cmd": "clearing", "action": "lead", "nest": nest["id"], "guards": 0})
	var events := finish(sim)
	var spawn: Vector3 = sim.hero.spawn
	check(count(events, "hero_retreat") == 1 and Rules.planar_delta(sim.hero.position, spawn).length() < 0.1, "with no Guard to take it, the hero is knocked out and wakes at HQ")
	check(sim.hero.hp >= int(sim.config["player"]["retreat_hp"]) and sim.hero.hp > 0, "the hero wakes with at least %d HP (%d)" % [int(sim.config["player"]["retreat_hp"]), sim.hero.hp])
	check(int(sim.clearing.last["hurt"]) == 1, "the knock-out is the planned hurt")

func _floor() -> void:
	var sim := make()
	grow(sim, 6)
	guards(sim, [0, 1, 2, 3])
	var nest := big_nest(sim)
	at_nest(sim, nest)
	gather_at(sim, nest, [0, 1, 2, 3])
	sim.faction.config["recovery"]["healthy_floor"] = 99
	var plan: Dictionary = sim.clearing.predict(nest["id"], 1, false)
	sim.apply({"cmd": "clearing", "action": "lead", "nest": nest["id"], "guards": 1})
	sim.apply({"cmd": "clearing", "action": "auto"})
	finish(sim)
	var injured := sim.workers.filter(func(w): return w.health_status != "healthy").size()
	check(int(plan["hurt"]) >= 1 and injured == 0 and int(sim.clearing.last["hurt"]) == 0, "the healthy floor refuses a planned hurt: nobody is hurt for that slot")
	sim.faction.config["recovery"]["healthy_floor"] = 2

func _no_deaths() -> void:
	var dead := 0
	var below_floor := 0
	var ran := 0
	for i in range(30):
		var sim := make(100 + i)
		grow(sim, 8)
		var ids: Array = [0, 1, 2, 3, 4]
		guards(sim, ids)
		var nest := big_nest(sim)
		at_nest(sim, nest)
		var g := i % 6
		gather_at(sim, nest, ids.slice(0, g))
		if sim.apply({"cmd": "clearing", "action": "lead", "nest": nest["id"], "guards": g})["ok"]:
			if i % 2 == 1:
				sim.apply({"cmd": "clearing", "action": "auto"})
			finish(sim)
			ran += 1
		dead += sim.faction.health.values().count("dead") + sim.workers.filter(func(w): return w.health_status == "dead").size()
		if sim.faction.healthy_count() < int(sim.config["recovery"]["healthy_floor"]):
			below_floor += 1
	check(ran == 30 and dead == 0, "30 clearings, zero dead (%d run)" % ran)
	check(below_floor == 0, "and nobody is ever hurt below the healthy floor")

func _reward() -> void:
	var sim := make()
	var nest := big_nest(sim)
	var before := scrap_total(sim)
	var village: String = sim.clearing._nearest_village(nest["center"])
	var friends: int = sim.neighbors.friend_points(village) if village != "" else 0
	var found := int(sim.facts.found.get("scrap", 0))
	for e in nest["enemies"]:
		e.damage(e.hp)
	sim.clearing._reward(nest)
	check(scrap_total(sim) - before == 10, "the reward is exactly 10 scrap (%d)" % (scrap_total(sim) - before))
	check(int(sim.facts.found.get("scrap", 0)) - found == 10, "and counts as found")
	check(village == "" or sim.neighbors.friend_points(village) - friends == 50, "+50 friendship with the nearest valley village (%s)" % village)
	# Full storage and backpack: the rest goes to the cache, its limit grows; nothing is dropped.
	var full := make()
	var inv = full.inventory
	inv.receive_worker("wood", inv.free_storage())
	inv.accept_cargo({"wood": inv.cargo_capacity - inv.cargo_total()})
	var cache_cap: int = inv.cache_capacity
	inv._cache["wood"] = int(inv._cache.get("wood", 0)) + maxi(0, cache_cap - inv.cache_total())
	var held := scrap_total(full)
	var other := big_nest(full)
	for e in other["enemies"]:
		e.damage(e.hp)
	full.clearing._reward(other)
	check(scrap_total(full) - held == 10 and inv.cache_total() <= inv.cache_capacity, "with every store full the reward still arrives whole (cache limit %d -> %d)" % [cache_cap, inv.cache_capacity])
	# A real clearing pays it once.
	var real := make()
	grow(real, 8)
	guards(real, [0, 1, 2, 3, 4])
	var target := big_nest(real)
	at_nest(real, target)
	gather_at(real, target, [0, 1, 2, 3, 4])
	real.apply({"cmd": "clearing", "action": "lead", "nest": target["id"], "guards": 5})
	var events := finish(real)
	var paid := 0
	for e in events:
		if e["type"] == "clearing_reward":
			for good in e["goods"]:
				var g: Dictionary = e["goods"][good]
				paid += int(g["stored"]) + int(g["carried"]) + int(g["cached"])
	check(count(events, "clearing_reward") == 1 and paid == 10, "a real clearing pays 10 scrap once (%d)" % paid)

func _guards_set() -> void:
	var sim := make()
	grow(sim, 8)
	guards(sim, [0, 1, 2, 3, 4, 5, 6, 7])
	check(sim.apply({"cmd": "jobs", "action": "guards_order", "value": "follow"})["ok"] and sim.groups.followers().size() == 6, "Follow me takes at most 6 Guards (%d)" % sim.groups.followers().size())
	check(int(sim.guards_snapshot()["with_you"]) == 6 and int(sim.guards_snapshot()["home"]) == 2, "the People sheet line: 2 at home, 6 with you (%s)" % str(sim.guards_snapshot()))
	check(sim.apply({"cmd": "jobs", "action": "guards_order", "value": "home"})["ok"] and sim.groups.followers().is_empty(), "Home: nobody follows")
	# Guards on Home gather.
	var home := make()
	home.inventory.storage_capacity = 400
	guards(home, [0])
	var w = home.workers[0]
	var produced: int = w.produced
	var gathered := false
	for i in range(1500):
		home.step()
		if w.state in ["gathering", "outbound"] or w.produced > produced:
			gathered = true
			break
	check(gathered and w.requested_role == "guard", "a Guard on Home gathers (%s)" % w.state)

## Chosen Guards walk real routes from town to the nest and arrive before the 60 s wait ends.
func _routes() -> void:
	var sim := make()
	grow(sim, 6)
	guards(sim, [0, 1])
	var nest: Dictionary = {}
	for each in sim.nests.nests:
		if nest.is_empty() or each["center"].length() < nest["center"].length():
			nest = each
	at_nest(sim, nest)
	var start: Array = [sim.workers[0].position, sim.workers[1].position]
	sim.apply({"cmd": "clearing", "action": "lead", "nest": nest["id"], "guards": 2})
	var jumps := 0
	var speed := float(sim.config["workers"]["speed"]) * 2.0
	var fought := false
	for i in range(700):
		var at: Array = [sim.workers[0].position, sim.workers[1].position]
		sim.step()
		for k in range(2):
			if Rules.planar_delta(at[k], sim.workers[k].position).length() > speed * sim.fixed_step + 0.01:
				jumps += 1
		for e in sim.drain_events():
			if e["type"] == "clearing_fight":
				fought = true
		if fought:
			break
	check(fought and sim.clearing.present.size() == 2, "both Guards walk to the nest and join the fight (%d there)" % sim.clearing.present.size())
	check(jumps == 0 and Rules.planar_delta(start[0], nest["center"]).length() > 10.0, "they walk the whole way (no jumps; %.0f m)" % Rules.planar_delta(start[0], nest["center"]).length())

## A v29 save with the retired systems migrates: refunds paid, groups merged, the rest dropped.
func _migration() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://stage2-combat-migrate.dat"
	world.autosave_enabled = false
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var snap: Dictionary = Save.capture(world)
	check(int(snap["schema"]) == Save.VERSION and not snap.has("walkers") and not snap.has("practice") and not snap["faction"].has("posts"), "a v30 save has no walkers, practice or guard posts")
	var old := snap.duplicate(true)
	old["schema"] = 29
	old["buildings"].append({"kind": "guard_post", "anchor": Vector2i(13, 13), "rotated": false, "access": 0, "priority": "normal", "level": 1})
	old["walkers"] = [{"hp": 40}, {"hp": 40}, {"hp": 40}]
	old["practice"] = {"earned": true}
	old["nest_cleared"] = true
	old["faction"]["posts"] = {"0": "hq_watch"}
	old["gear"]["unlocked"]["guard_training"] = true
	old["threats"]["site_state"][3] = "earned"
	old["threats"]["raids"] = ["won", "open", "open"]
	old["threats"]["paid"] = [false, false, false]
	old["threats"]["gate"] = 80
	old["workers"][0]["requested"] = "guard"
	old["workers"][0]["role"] = "guard"
	old["workers"][0]["state"] = "guarding"
	old["workers"][0]["post"] = "hq_watch"
	old["faction"]["assignments"][0] = "guard"
	old["groups"] = {"members": {0: 2}, "orders": {1: {"order": "guard", "target": ""}, 2: {"order": "follow", "target": ""}}}
	var goods := func(d: Dictionary, good: String) -> int:
		return int(d["ledger"]["stock"].get(good, 0)) + int(d["ledger"].get("cache", {}).get(good, 0))
	var staged: Dictionary = Save.decode(old, world.config)
	check(not staged.is_empty(), "a v29 save with guard posts, groups, raids and walkers loads")
	if not staged.is_empty():
		var data: Dictionary = staged["data"]
		# guard post 10 wood + 10 scrap, Guard Training 8 + 8, patrol 5 scrap, the won raid 6 scrap + 4 wood.
		check(goods.call(data, "wood") - goods.call(snap, "wood") == 22, "refund: wood %d (guard post 10, training 8, raid 4)" % (goods.call(data, "wood") - goods.call(snap, "wood")))
		check(goods.call(data, "scrap") - goods.call(snap, "scrap") == 29, "refund: scrap %d (guard post 10, training 8, patrol 5, raid 6)" % (goods.call(data, "scrap") - goods.call(snap, "scrap")))
		check(not data["buildings"].any(func(b): return b["kind"] == "guard_post"), "the guard post is removed")
		check(not data.has("walkers") and not data.has("practice") and not data.has("nest_cleared") and not data["faction"].has("posts"), "walkers, practice and posts are dropped")
		check(not data["gear"]["unlocked"].has("guard_training") and data["threats"]["site_state"][3] == "done" and not data["threats"].has("raids"), "Guard Training, raids and the patrol site are retired")
		check(data["groups"]["orders"].size() == 1 and data["groups"]["orders"][1]["order"] == "follow" and data["groups"]["members"] == {0: 1}, "groups merge into one Guards set (Follow kept)")
		check(data["workers"][0]["state"] == "waiting" and not data["workers"][0].has("post"), "a posted Guard waits at home")
	world.queue_free()
	await process_frame

## A save taken mid-fight loads as if Retreat had been tapped; the nest's damage persists.
func _mid_fight_save() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://stage2-combat-save.dat"
	Save.clear(world.save_path)
	world.autosave_enabled = false
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await process_frame
	var nest: Dictionary = world.sim.nests.nests[0]
	world.sim.settlement.revealed[nest["section"]] = true
	world.place_hero(nest["center"] + Vector3(0, 0.8, 3))
	check(world.combat.lead(int(nest["id"]), 0) and world.encounter_active, "the hero leads a clearing from the view")
	for i in range(50):
		world.sim.step()
	var hp: Array = nest["enemies"].map(func(e): return e.hp)
	var dealt: int = world.sim.clearing.dealt_int
	var snap: Dictionary = Save.capture(world)
	var staged: Dictionary = Save.decode(snap, world.config)
	check(not staged.is_empty() and dealt > 0, "a save mid-fight is valid (%d points dealt)" % dealt)
	if not staged.is_empty():
		world._restore_session(staged)
		var loaded: Dictionary = world.sim.nests.nests[0]
		check(not world.sim.clearing.active() and not world.encounter_active, "it loads as a Retreat (no clearing running)")
		check(loaded["enemies"].map(func(e): return e.hp) == hp, "the nest's damage persists through save and load")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
