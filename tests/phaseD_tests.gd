extends SceneTree
## Phase D (owner approved 2026-12-08): infected nests in the valley block their land until
## cleared; the hero and group Guards fight them; trade Haulers near a nest are at risk unless
## escorted; Guards form groups (not capped) with orders guard / follow / patrol / escort.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Nests = preload("res://scripts/sim/sim_nests.gd")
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

func role(sim: SimWorld, id: int, value: String) -> void:
	var r: Dictionary = sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": value, "quantity": 1})
	if not r["ok"]:
		printerr("assign failed: ", r["reason"])

## Guards each need a guard post (existing finite rule): build posts for the extra ones.
func guards(sim: SimWorld, ids: Array) -> void:
	sim.inventory.storage_capacity = 400
	for k in range(ids.size()):
		if k == 0:
			role(sim, ids[k], "guard")
			continue
		sim.inventory.receive_worker("wood", 10)
		sim.inventory.receive_worker("scrap", 10)
		var placed := false
		for x in range(8, 16):
			for y in range(8, 16):
				if not placed and sim.settlement.preview("guard_post", Vector2i(x, y), false, [])["ok"]:
					placed = sim.settlement.place("guard_post", Vector2i(x, y), false, [])
		var free := ""
		for key in sim.settlement.post_keys():
			if not sim.faction.guard_posts.values().has(key):
				free = key
		var r: Dictionary = sim.apply({"cmd": "faction", "action": "guard", "id": ids[k], "value": free, "quantity": 1})
		if not r["ok"]:
			printerr("guard failed: ", r["reason"])

func jobs(sim: SimWorld, c: Dictionary) -> Dictionary:
	c["cmd"] = "jobs"
	return sim.apply(c)

## The smallest nest (fewest infected), revealed.
func small_nest(sim: SimWorld) -> Dictionary:
	var best: Dictionary = {}
	for nest in sim.nests.nests:
		if best.is_empty() or nest["enemies"].size() < best["enemies"].size():
			best = nest
	sim.settlement.revealed[best["section"]] = true
	return best

func near(nest: Dictionary, d: float) -> Vector3:
	return nest["center"] + Vector3(0, 0, d)

func _run() -> void:
	_placement()
	_groups()
	_hauler_risk()
	_escort()
	_clearing()
	_bystanders()
	_patrol_follow()
	_save()
	await _ui()
	print("Phase D: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _placement() -> void:
	var sim := make()
	var nb = sim.neighbors
	check(sim.nests.nests.size() == 4, "four nests in the valley")
	var ok := true
	var taken: Array = []
	for id in nb.order:
		taken.append(nb.places[id]["section"])
	for nest in sim.nests.nests:
		var s: Vector2i = nest["section"]
		if Valley.is_home(s) or taken.has(s) or nest["enemies"].size() < 3 or nest["enemies"].size() > 5:
			ok = false
	check(ok, "never in the town or a settlement's land; 3-5 infected each")
	var twin := make()
	check(twin.nests.snapshot() == sim.nests.snapshot(), "same seed, same nests")
	var nest := small_nest(sim)
	var problems: Array = sim.settlement.claim_problems(nest["section"], true)
	check(problems.any(func(p): return "Clear the" in str(p)), "its land cannot be claimed until cleared (%s)" % str(problems))
	check(not sim.settlement.claim(nest["section"], true) and "Clear the" in sim.settlement.last_result, "and claiming it is refused")
	var nodes_near := 0
	for kind in ["wood", "scrap", "food"]:
		for i in range(sim.workers.size()):
			var picked: String = sim.fields.claim(kind, nest["center"], 50 + i, 30.0)
			if picked != "" and sim.nests.danger_at(sim.fields.nodes[picked]["point"], 3.0) != "":
				nodes_near += 1
	check(nodes_near == 0, "gatherers never pick trees or scrap near an uncleared nest")

func _groups() -> void:
	var sim := make()
	role(sim, 0, "guard")
	role(sim, 1, "transporter")
	check(sim.groups.groups() == [1], "one group to start")
	for i in range(5):
		jobs(sim, {"action": "group_add"})
	check(sim.groups.groups().size() == 6, "groups are not capped at three (made 6)")
	check(not jobs(sim, {"action": "group", "id": 1, "group": 2})["ok"], "only Guards join groups")
	check(jobs(sim, {"action": "group", "id": 0, "group": 6})["ok"] and sim.groups.members[0] == 6, "a Guard joins group 6")
	check(not sim.groups.drives(sim.workers[0]), "a group on 'guard town' keeps the usual guard job")
	check(not jobs(sim, {"action": "group_order", "group": 6, "order": "patrol", "target": "4,4"})["ok"], "patrol needs an explored region")
	check(not jobs(sim, {"action": "group_order", "group": 6, "order": "escort", "target": "2"})["ok"], "escort needs a Hauler")
	check(jobs(sim, {"action": "group_order", "group": 6, "order": "follow"})["ok"] and sim.groups.drives(sim.workers[0]), "Follow me: the group walks by its order")
	check(jobs(sim, {"action": "group_remove", "group": 6})["ok"] and not sim.groups.members.has(0) and not sim.groups.drives(sim.workers[0]), "removing a group sends its Guards back to the guard job")

	for g in range(1, 1000):
		sim.groups.orders[g] = {"order": "guard", "target": ""}
	check(sim.groups.add_group() == 1000 and sim.groups.valid_data(sim.groups.snapshot(), sim.workers.size()), "group 1000 can be created and saved")
	sim.groups.members[0] = 1
	sim.workers[0].requested_role = "gatherer"
	check(sim.groups.group_size(1) == 0, "a former Guard cannot count as a staffed escort")

## M4-04: a trade route is an object owned by the Trading post; the fixture gives a Trader a one-stop route directly
## (the tests here are about the road, not about building a post).
func trade_route_for(sim: SimWorld, worker_id: int) -> void:
	sim.neighbors.routes[1] = {"id": 1, "stops": [{"village": "ashforge", "load": [], "unload": [{"good": "scrap", "keep": 0}]}], "trader": worker_id, "cur": {}, "trips": []}

func _hauler_risk() -> void:
	var sim := make()
	var nest := small_nest(sim)
	role(sim, 0, "trader")
	var w = sim.workers[0]
	trade_route_for(sim, 0)
	w.position = near(nest, 2.0)
	w.cargo = 6
	w.cargo_kind = "scrap"
	var lost_event := false
	var injured := false
	for i in range(200):
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "cargo_lost" and e["id"] == 0:
				lost_event = e["qty"] == 6
			if e["type"] == "worker_injured" and e["id"] == 0:
				injured = true
		if injured:
			break
	check(lost_event and w.cargo == 0 and int(sim.nests.lost.get("scrap", 0)) == 6, "an unescorted trade Hauler at a nest loses the one load it carries (6 scrap)")
	check(injured and w.health_status == "injured" and sim.faction.health[0] == "injured", "and is injured (heals in a bed overnight)")

	var floor_worker = sim.workers[1]
	floor_worker.job = {"type": "transport", "from": {"type": "holder", "id": "hq"}, "to": {"type": "village", "id": "ashforge"}, "good": "scrap", "qty": 2}
	floor_worker.state = "to_source"
	check(sim.job_board.in_transit_from("scrap", "holder", "hq") == 2, "the pending pickup reserves two scrap")
	sim.nests._hit(nest, 1)
	check(floor_worker.health_status == "healthy" and sim.job_board.in_transit_from("scrap", "holder", "hq") == 0 and sim.job_board.in_transit_to("scrap", "village", "ashforge") == 0, "healthy floor holds and both job reservations release after the hit")

func _escort() -> void:
	var sim := make()
	var nest := small_nest(sim)
	role(sim, 0, "transporter")
	guards(sim, [1, 2])
	for i in range(5):
		sim.step()
	var g: int = 1
	jobs(sim, {"action": "group", "id": 1, "group": g})
	jobs(sim, {"action": "group", "id": 2, "group": g})
	check(jobs(sim, {"action": "group_order", "group": g, "order": "escort", "target": "0"})["ok"], "a group can escort a Hauler")
	var w = sim.workers[0]
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "trader"})
	trade_route_for(sim, 0)
	var start: Vector3 = near(nest, 7.5)
	w.position = start
	for id in [1, 2]:
		sim.workers[id].position = start + Vector3(0.6 * id, 0, 0.3)
	var strikes := 0
	for i in range(1200):
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "guard_strike":
				strikes += 1
		if i == 5:
			w.position = near(nest, 4.0)
		if nest["cleared"]:
			break
	check(strikes > 0, "escorting Guards fight the infected (%d strikes)" % strikes)
	check(nest["cleared"] or sim.nests.alive(nest) < nest["enemies"].size(), "and wear the nest down (%d of %d left)" % [sim.nests.alive(nest), nest["enemies"].size()])

func _clearing() -> void:
	var sim := make()
	var nest := small_nest(sim)
	guards(sim, [0, 1, 2])
	for i in range(5):
		sim.step()
	for id in [0, 1, 2]:
		jobs(sim, {"action": "group", "id": id, "group": 1})
	jobs(sim, {"action": "group_order", "group": 1, "order": "follow"})
	sim.hero.teleport(near(nest, 4.5) + Vector3(0, 0.8, 0))
	for id in [0, 1, 2]:
		sim.workers[id].position = near(nest, 5.0) + Vector3(id - 1, 0, 0)
	var engaged := false
	var cleared := false
	var hero_hit := false
	for i in range(3000):
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "nest_engaged":
				engaged = true
			if e["type"] == "nest_cleared":
				cleared = true
			if e["type"] == "hero_hurt":
				hero_hit = true
		if cleared:
			break
	check(engaged, "walking up to a nest wakes it")
	check(hero_hit or cleared, "the infected strike at the hero")
	check(cleared and nest["cleared"] and sim.nests.alive(nest) == 0, "the hero and a following group clear it")
	check(not sim.settlement.nest_sections.has(nest["section"]) and not sim.settlement.claim_problems(nest["section"], true).any(func(p): return "Clear the" in str(p)), "cleared land is claimable (no nest line)")
	# Dawn: a damaged nest heals; dead infected stay dead.
	var other: Dictionary = sim.nests.nests[(nest["id"] + 1) % sim.nests.nests.size()]
	other["enemies"][0].damage(15)
	other["enemies"][1].damage(999)
	sim.nests.on_day()
	check(other["enemies"][0].hp == other["enemies"][0].max_hp and not other["enemies"][1].is_alive(), "at dawn the living infected heal; the dead stay dead")

func _bystanders() -> void:
	var sim := make()
	var nest := small_nest(sim)
	var w = sim.workers[0]
	w.position = near(nest, 1.5)
	var hit := false
	for i in range(300):
		sim.step()
		for e in sim.drain_events():
			if e["type"] in ["worker_hit", "nest_engaged"]:
				hit = true
	check(not hit and w.health_status == "healthy", "people who did not choose danger are never attacked")
	sim.hero.teleport(Vector3(0, 0.8, 6))
	check(not sim.nests.hero_engaged(), "the hero at home is never in a nest fight")

func _patrol_follow() -> void:
	var sim := make()
	role(sim, 0, "guard")
	for i in range(5):
		sim.step()
	jobs(sim, {"action": "group", "id": 0, "group": 1})
	jobs(sim, {"action": "group_order", "group": 1, "order": "follow"})
	sim.hero.teleport(Vector3(14, 0.8, 14))
	for tick in range(15):
		sim.step()
	check(float(sim.groups._walk[0]["timer"]) <= 0.0 and not sim.workers[0].route.is_empty(), "Guard retains an unfinished path to a stationary target across the old one-second timeout")
	for i in range(400):
		sim.step()
	var d: float = Rules.planar_delta(sim.workers[0].position, sim.hero.position).length()
	check(d < 3.0, "a following Guard walks to the hero (%.1f m)" % d)
	check(jobs(sim, {"action": "group_order", "group": 1, "order": "patrol", "target": "2,2"})["ok"], "a group can patrol an explored region")
	var r: Rect2 = Valley.section_rect(Vector2i(2, 2)).grow(-3.0)
	var corners := 0
	var seen := {}
	for i in range(2400):
		sim.step()
		for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
			if Vector2(sim.workers[0].position.x, sim.workers[0].position.z).distance_to(c) < 1.2:
				seen[c] = true
	check(seen.size() >= 3, "a patrolling Guard walks the region's corners (%d seen)" % seen.size())

func _save() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://phaseD-test.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.nests.nests[0]["enemies"][0].damage(15)
	world.sim.groups.add_group()
	var snap: Dictionary = Save.capture(world)
	var staged: Dictionary = Save.decode(snap, world.config)
	check(not staged.is_empty() and staged["data"]["nests"]["nests"][0]["hp"][0] == world.sim.nests.nests[0]["enemies"][0].max_hp - 15, "nests save with each infected's health")
	check(staged["data"]["groups"]["orders"].size() == 2, "groups save")
	var bad := snap.duplicate(true)
	bad["nests"]["nests"][0]["hp"][0] = 9999
	check(Save.decode(bad, world.config).is_empty(), "impossible health is rejected")
	bad = snap.duplicate(true)
	bad["nests"]["nests"][0]["cleared"] = true
	check(Save.decode(bad, world.config).is_empty(), "a 'cleared' nest with living infected is rejected")
	bad = snap.duplicate(true)
	bad["groups"]["members"][7] = 1
	check(Save.decode(bad, world.config).is_empty(), "a group member who does not exist is rejected")
	bad = snap.duplicate(true)
	bad["groups"]["orders"][1] = {"order": "escort", "target": "abc"}
	check(Save.decode(bad, world.config).is_empty(), "malformed escort target is rejected")
	bad = snap.duplicate(true)
	var cleared: Dictionary = bad["nests"]["nests"][0]
	cleared["hp"].fill(0)
	cleared["cleared"] = true
	cleared["section"] = bad["neighbors"]["places"]["ashforge"]["section"]
	check(Save.decode(bad, world.config).is_empty(), "even a cleared nest cannot occupy a village")
	var digest: int = world.sim.state_digest()
	world.sim.nests.wounds[0] = 1
	check(world.sim.state_digest() != digest, "digest distinguishes wounded Guards at identical positions")
	var old := snap.duplicate(true)
	old.erase("nests")
	old.erase("groups")
	check(not Save.decode(old, world.config).is_empty(), "an older save without nests or groups still loads")
	var older := snap.duplicate(true)
	older.erase("neighbors")
	var staged_older: Dictionary = Save.decode(older, world.config)
	check(not staged_older.is_empty() and not staged_older["data"].has("nests"), "a save without settlements gets fresh nests too (regression: it was rejected)")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

func _ui() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://phaseD-ui.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	await process_frame
	check(world.has_node("ValleyNests") and world.get_node("ValleyNests").get_child_count() == 4, "each nest has a view in the valley")
	var nest: Dictionary = world.sim.nests.nests[0]
	check(not world.get_node("ValleyNests").get_child(0).visible, "nests are hidden under the fog")
	world.sim.settlement.revealed[nest["section"]] = true
	world._refresh_nest_views()
	check(world.get_node("ValleyNests").get_child(0).visible, "and show once explored")
	# M2-01 moved Guards from a top tab into the menu's More list; the old tab-button rule is replaced.
	check(world.hud.more_buttons.has("groups") and world.hud.more_buttons["groups"].visible, "Guards sits in the menu's More list")
	world.management_open = true
	world.hud.management_tab = "groups"
	world._update_hud()
	check(world.groups_panel.panel.visible, "the Guards tab shows the groups panel")
	var before: int = world.sim.groups.groups().size()
	world._groups_command({"cmd": "jobs", "action": "group_add"})
	check(world.sim.groups.groups().size() == before + 1 and "made" in world.groups_panel.message.text, "+ New group makes a group and says so")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
