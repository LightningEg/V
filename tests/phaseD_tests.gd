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

## Stage 2: a Guard is an ordinary job (no guard posts).
## More people (wanderers arriving), so several can be Guards above the healthy floor.
## The smallest nest (fewest infected), revealed.
func small_nest(sim: SimWorld) -> Dictionary:
	var best: Dictionary = {}
	for nest in sim.nests.nests:
		if best.is_empty() or nest["enemies"].size() < best["enemies"].size():
			best = nest
	sim.settlement.revealed[best["section"]] = true
	return best

func _run() -> void:
	_placement()
	_save()
	await _ui()
	print("Phase D: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _placement() -> void:
	var sim := make()
	var nb = sim.neighbors
	check(sim.nests.nests.filter(func(nest): return not nest.has("pass")).size() == 4, "four nests in the valley")
	var ok := true
	var taken: Array = []
	for id in nb.order:
		taken.append(nb.places[id]["section"])
	for nest in sim.nests.nests.filter(func(one): return not one.has("pass")):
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

func _save() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://phaseD-test.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.nests.nests[0]["enemies"][0].damage(15)
	world.sim.guards.set_order("follow")
	var snap: Dictionary = Save.capture(world)
	var staged: Dictionary = Save.decode(snap, world.config)
	check(not staged.is_empty() and staged["data"]["nests"]["nests"][0]["hp"][0] == world.sim.nests.nests[0]["enemies"][0].max_hp - 15, "nests save with each infected's health")
	check(staged["data"]["guards"]["order"] == "follow", "the Guards order saves")
	var bad := snap.duplicate(true)
	bad["nests"]["nests"][0]["hp"][0] = 9999
	check(Save.decode(bad, world.config).is_empty(), "impossible health is rejected")
	bad = snap.duplicate(true)
	bad["nests"]["nests"][0]["cleared"] = true
	check(Save.decode(bad, world.config).is_empty(), "a 'cleared' nest with living infected is rejected")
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
	check(not Save.decode(old, world.config).is_empty(), "an older save without nests still loads")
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
	check(not world.combat.card_model(int(nest["id"])).is_empty(), "and it has a card")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
