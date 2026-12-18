extends SceneTree
## Phase D (owner approved 2026-12-08), reshaped by Stage 2 (one combat): infected nests in the
## valley block their land until cleared. Nests are calm; the hero leads a clearing there with
## Guards from the one Guards set (Home: they gather; Follow me: up to 6 walk with the hero).
## Patrols and escorts are later (refused). Nobody who did not choose danger is ever attacked.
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

## Stage 2: a Guard is an ordinary job (no guard posts).
func guards(sim: SimWorld, ids: Array) -> void:
	for id in ids:
		role(sim, id, "guard")

## More people (wanderers arriving), so several can be Guards above the healthy floor.
func grow(sim: SimWorld, total: int) -> void:
	while sim.workers.size() < total:
		sim.add_worker(sim.faction.arrive())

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
	_clearing()
	_bystanders()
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
	grow(sim, 7)
	guards(sim, [0, 1, 2, 3, 4, 5, 6])
	for i in range(5):
		sim.step()
	check(sim.groups.groups() == [1], "one Guards set")
	check(sim.groups.guards_order() == "home" and not sim.groups.drives(sim.workers[0]), "Guards start on Home: they gather like everyone else")
	check(not jobs(sim, {"action": "guards_order", "value": "patrol"})["ok"], "patrol is not an order (later release)")
	check(not sim.groups.set_order(1, "escort", "0")["ok"] and not sim.groups.set_order(1, "patrol", "2,2")["ok"], "patrols and escorts are refused")
	check(jobs(sim, {"action": "guards_order", "value": "follow"})["ok"] and sim.groups.drives(sim.workers[0]), "Follow me: the Guards walk with the hero")
	check(sim.groups.followers().size() == 6 and not sim.groups.drives(sim.workers[6]), "at most 6 follow; the seventh stays home (%d)" % sim.groups.followers().size())
	check(jobs(sim, {"action": "guards_order", "value": "home"})["ok"] and not sim.groups.drives(sim.workers[0]), "Home sends them back to gathering")
	role(sim, 0, "gatherer")
	check(sim.groups.group_size() == 6 and not sim.groups.snapshot()["members"].has(0), "a former Guard is not counted")
	jobs(sim, {"action": "guards_order", "value": "follow"})
	sim.hero.teleport(Vector3(14, 0.8, 14))
	for i in range(400):
		sim.step()
	var d: float = Rules.planar_delta(sim.workers[1].position, sim.hero.position).length()
	check(d < 3.0, "a following Guard walks to the hero (%.1f m)" % d)

func _clearing() -> void:
	var sim := make()
	grow(sim, 6)
	var nest := small_nest(sim)
	guards(sim, [0, 1, 2])
	for i in range(5):
		sim.step()
	sim.hero.teleport(near(nest, 3.0) + Vector3(0, 0.8, 0))
	check(int(sim.context_snapshot()["nest_here"]) == int(nest["id"]), "standing at a nest, the hero can lead a clearing there")
	for id in [0, 1, 2]:
		sim.workers[id].position = near(nest, 5.0) + Vector3(id - 1, 0, 0)
	var plan: Dictionary = sim.clearing.predict(nest["id"], 3, true)
	check(sim.apply({"cmd": "clearing", "action": "lead", "nest": nest["id"], "guards": 3})["ok"], "Lead a clearing with 3 Guards")
	var fought := false
	var cleared := false
	for i in range(1200):
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "clearing_fight":
				fought = true
			if e["type"] == "nest_cleared":
				cleared = true
		if not sim.clearing.active():
			break
	check(fought, "the Guards arrive and the fight starts")
	check(plan["outcome"] != "damage" and int(sim.clearing.last["hurt"]) == int(plan["hurt"]) and cleared and nest["cleared"] and sim.nests.alive(nest) == 0, "the hero and 3 Guards clear it as predicted (%s)" % plan["outcome"])
	check(not sim.settlement.nest_sections.has(nest["section"]) and not sim.settlement.claim_problems(nest["section"], true).any(func(p): return "Clear the" in str(p)), "cleared land is claimable (no nest line)")
	# Dawn changes nothing: damage stays and the dead stay dead.
	var other: Dictionary = sim.nests.nests[(nest["id"] + 1) % sim.nests.nests.size()]
	other["enemies"][0].damage(15)
	other["enemies"][1].damage(999)
	sim.nests.on_day()
	check(other["enemies"][0].hp == other["enemies"][0].max_hp - 15 and not other["enemies"][1].is_alive(), "at dawn nest damage stays for good; the dead stay dead")

func _bystanders() -> void:
	var sim := make()
	var nest := small_nest(sim)
	var w = sim.workers[0]
	w.position = near(nest, 1.5)
	sim.hero.teleport(near(nest, 1.0) + Vector3(0, 0.8, 0))
	var hit := false
	for i in range(300):
		sim.step()
		for e in sim.drain_events():
			if e["type"] in ["worker_hit", "worker_injured", "hero_hurt", "nest_engaged"]:
				hit = true
	check(not hit and w.health_status == "healthy" and sim.hero.hp == sim.hero.max_hp, "nests are calm: people who did not choose danger are never attacked")
	sim.hero.teleport(Vector3(0, 0.8, 6))
	check(int(sim.context_snapshot()["nest_here"]) == -1 and not sim.clearing.active(), "the hero at home is never in a nest fight")

func _save() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://phaseD-test.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.nests.nests[0]["enemies"][0].damage(15)
	world.sim.groups.set_guards_order("follow")
	var snap: Dictionary = Save.capture(world)
	var staged: Dictionary = Save.decode(snap, world.config)
	check(not staged.is_empty() and staged["data"]["nests"]["nests"][0]["hp"][0] == world.sim.nests.nests[0]["enemies"][0].max_hp - 15, "nests save with each infected's health")
	check(staged["data"]["groups"]["orders"].size() == 1 and staged["data"]["groups"]["orders"][1]["order"] == "follow", "the Guards order saves")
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
	check(Save.decode(bad, world.config).is_empty(), "an escort order is rejected (not an order since Stage 2)")
	bad = snap.duplicate(true)
	bad["groups"]["orders"][2] = {"order": "guard", "target": ""}
	check(Save.decode(bad, world.config).is_empty(), "a second group is rejected (one Guards set)")
	bad = snap.duplicate(true)
	var cleared: Dictionary = bad["nests"]["nests"][0]
	cleared["hp"].fill(0)
	cleared["cleared"] = true
	cleared["section"] = bad["neighbors"]["places"]["ashforge"]["section"]
	check(Save.decode(bad, world.config).is_empty(), "even a cleared nest cannot occupy a village")
	var digest: int = world.sim.state_digest()
	world.sim.nests.nests[0]["enemies"][1].damage(5)
	check(world.sim.state_digest() != digest, "digest follows nest damage")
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
	var views: Node3D = world.combat.nest_root
	check(views != null and views.get_child_count() == 4, "each nest has a view in the valley")
	var nest: Dictionary = world.sim.nests.nests[0]
	check(not views.get_child(0).visible, "nests are hidden under the fog")
	world.sim.settlement.revealed[nest["section"]] = true
	world.combat.refresh_nest_views()
	check(views.get_child(0).visible, "and show once explored")
	# Stage 2 (M5-04): the Guards tab and the Risk tab are gone; Guards are a line on the People sheet.
	check(not world.hud.more_buttons.has("groups") and not world.hud.more_buttons.has("risk"), "no Guards or Risk tab in the More list")
	check(world.combat.select_at(nest["center"]) == {"type": "nest", "id": int(nest["id"])}, "tapping an explored nest selects it")
	var model: Dictionary = world.combat.card_model(int(nest["id"]))
	var lead: Array = model["buttons"].filter(func(b): return b["id"] == "nest_lead")
	check(not lead.is_empty() and lead[0].get("disabled", false) and lead[0]["caption"] == "Walk to the nest to lead", "away from the nest, the card says to walk there")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
