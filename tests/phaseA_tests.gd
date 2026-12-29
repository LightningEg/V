extends SceneTree
## Phase A of the trading valley (owner approved 2026-12-08): a 6 x 6 valley (96 m, 4x the old
## map) around the unchanged town, fog lifted by walking, valley resources, and claiming land
## with a plain checklist of what is missing.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Save = preload("res://scripts/core/session_save.gd")
const StrategyPanel = preload("res://scripts/ui/strategy_panel.gd")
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
	sim.setup(Config.load_data(), seed_value)
	sim.daynight.enabled = false
	return sim

func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
		sim.drain_events()

## Walk the hero toward a point (straight line, colliders resolve it), up to `steps` ticks.
func walk_to(sim: SimWorld, target: Vector3, steps: int) -> void:
	for i in range(steps):
		var d := Vector3(target.x - sim.hero.position.x, 0, target.z - sim.hero.position.z)
		if d.length() < 0.5:
			break
		sim.hero.direction = d.normalized()
		sim.step()
		sim.drain_events()
	sim.hero.direction = Vector3.ZERO

func _run() -> void:
	_layout()
	_fog()
	_nodes()
	_claim()
	await _save()
	await _lands()
	await _ui()
	print("Phase A: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

## A different land in every run (owner, 2026-12-22, sim_land.gd): fair starts, everything finds its place, nothing twice.
func _lands() -> void:
	var cfg := Config.load_data()
	var first := make()
	check(first.land.number == 0 and first.land.places.is_empty() and first.land.home_sections("forest") == [Vector2i(0, 0), Vector2i(0, 1)] and not first.state_parts().has("run_land"), "without asking, the land is the one it always was")
	var fair := true
	var placed := true
	var same := true
	for number in range(1, 13):
		var sim := SimWorld.new()
		sim.setup(cfg, 500 + number, number)
		var again := SimWorld.new()
		again.setup(cfg, 500 + number, number)
		same = same and sim.land.snapshot() == again.land.snapshot() and sim.state_digest() == again.state_digest()
		var near: Array = sim.land.BESIDE_HQ.map(func(s): return sim.land.type_of(s))
		fair = fair and (near.has("forest") or near.has("scrap")) and ["forest", "scrap", "farm"].all(func(kind): return not sim.land.home_sections(kind).is_empty())
		placed = placed and sim.nests.nests.filter(func(nest): return not nest.has("pass")).size() == 4 and sim.land.places.size() >= 5 and sim.neighbors.order.all(func(id): return sim.land.type_of(sim.neighbors.places[id]["section"]) == str(sim.neighbors.def(id)["region"]))
	check(fair, "beside HQ there is a forest or a scrapyard, and all three kinds of land at home (owner, 2026-12-27: runs differ)")
	check(placed, "every village, nest and special place finds its land")
	check(same, "the same land number gives the same land")
	var world := MAIN.instantiate() as World
	world.start_land = 7
	root.add_child(world)
	world.set_physics_process(false)
	world.sim.step()
	check(world.sim.land.arrived, "a new run starts with a little something")
	for p in world.sim.land.places:
		if p["kind"] in ["purse", "truck", "clinic", "bunker"]:
			world.sim.settlement.revealed[world.sim.land.section_of(p)] = true
			world.sim.hero.teleport(world.sim.land.spot(world.sim.settlement, p) + Vector3(0, 0.8, 1))
			run(world.sim, 7)
			check(p["seen"] and p["done"], "walking to a find opens it (%s)" % p["kind"])
	world.sim.settlement.revealed = world.sim.settlement.revealed.duplicate()
	for s in world.sim.settlement.revealed.keys():
		if Valley.is_home(s):
			world.sim.settlement.revealed.erase(s)
	# The home lands show again on loading, so a place beside the hero may be seen then; nothing else may change.
	var land_now := func() -> String:
		var record: Dictionary = world.sim.land.snapshot().duplicate(true)
		for place in record["places"]:
			place.erase("seen")
		return var_to_str(record)
	var kept: String = land_now.call()
	var seen_before: Array = world.sim.land.places.map(func(p): return p["seen"])
	var coins: int = world.sim.neighbors.coins
	var staged := Save.decode(Save.capture(world), world.config)
	check(not staged.is_empty(), "a run with its own land can be saved")
	if not staged.is_empty():
		world._restore_session(staged)
		run(world.sim, 7)
		var forgot := false
		for i in seen_before.size():
			forgot = forgot or (seen_before[i] and not world.sim.land.places[i]["seen"])
		check(not forgot and land_now.call() == kept and world.sim.neighbors.coins == coins, "loading brings back the same land and gives nothing twice")
	world.queue_free()
	await process_frame

func _layout() -> void:
	check(Valley.all_sections().size() == 36 and Valley.OUTER.size() == 27, "the valley has 36 sections: the 9 of the town and 27 new ones")
	check(Valley.size() == Vector2(8 * 16, 8 * 18), "the valley is 8 x 8 lands of 16 x 18 m")
	var sim := make()
	var town = sim.settlement
	check(town.valid_cell(Vector2i(-8, -8)) and town.valid_cell(Vector2i(39, 39)) and not town.valid_cell(Vector2i(40, 0)), "settlement cells cover the valley (-8..39)")
	check(town.section_of(Vector2i(-1, -2)) == Vector2i(-1, -1) and town.section_of(Vector2i(0, 0)) == Vector2i(0, 0) and town.section_of(Vector2i(39, 0)) == Vector2i(4, 0) and town.section_of(Vector2i(0, -2)) == Vector2i(0, -1), "negative cells map to the west/north ring")
	var route: Array = town.path(Vector3(0, 0, 8), Vector3(45, 0, 45))
	check(not route.is_empty(), "people can path from the town out into the valley (%d waypoints)" % route.size())

	var west := Vector3(-28.5, 0, 6.5)
	check(not town.worker_path(town.HQ, west).is_empty() and not town.worker_path(west, town.HQ).is_empty(), "workers can walk to a negative-x navigation cell and back")

func _fog() -> void:
	var sim := make()
	var town = sim.settlement
	check(town.is_revealed(Vector2i(1, 1)) and town.is_revealed(Vector2i(2, 2)) and not town.is_revealed(Vector2i(3, 3)) and town.revealed.is_empty(), "the town is revealed; the valley starts under fog")
	walk_to(sim, Vector3(40, 0, 40), 900)
	check(sim.hero.position.x > 30.0, "the hero walks out into the valley (%s)" % str(sim.hero.position))
	check(town.is_revealed(Vector2i(3, 3)), "walking there lifts the fog over the Crossing")
	check(not town.is_revealed(Vector2i(-1, 4)), "far land stays fogged")
	var a := make(7)
	var b := make(7)
	walk_to(a, Vector3(-30, 0, 0), 600)
	walk_to(b, Vector3(-30, 0, 0), 600)
	check(a.state_digest() == b.state_digest() and not a.settlement.revealed.is_empty(), "the fog is part of the deterministic state")

func _nodes() -> void:
	var sim := make()
	var f = sim.fields
	var valley := 0
	var wrong := 0
	for id in f.order:
		if f.is_valley_node(str(id)):
			valley += 1
			var s := Valley.section_at(f.nodes[id]["point"])
			if Valley.is_home(s) or not Valley.valid_section(s):
				wrong += 1
	check(valley >= 120, "the valley holds its own trees, scrap and bushes (%d nodes)" % valley)
	check(wrong == 0, "valley nodes are all outside the town")
	var c := make()
	var home_ids: Array = []
	for id in c.fields.order:
		if not c.fields.is_valley_node(str(id)):
			home_ids.append(id)
	var plain := make()
	var town_before: Array = plain.fields.order.filter(func(id): return not plain.fields.is_valley_node(str(id)))
	check(home_ids == town_before, "the town's nodes are the same as before the valley")
	# Fog keeps people home: a gatherer never claims a node in unexplored land.
	var far := ""
	for id in f.order:
		if f.is_valley_node(str(id)) and f.nodes[id]["kind"] == "wood":
			far = id
			break
	var only := {}
	for id in f.order:
		if f.nodes[id]["kind"] == "wood" and id != far:
			only[id] = true
	check(f.claim("wood", f.nodes[far]["point"], 99, INF, only) == "", "people do not gather under the fog")
	sim.settlement.revealed[Valley.section_at(f.nodes[far]["point"])] = true
	# M1-05: explored is not enough any more; a valley node outside owned land is never chosen.
	check(f.claim("wood", f.nodes[far]["point"], 99, INF, only) == "", "explored but not owned land: still not chosen (M1-05)")
	sim.settlement.owned[Valley.section_at(f.nodes[far]["point"])] = true
	check(f.claim("wood", f.nodes[far]["point"], 99, INF, only) == far, "once the section is owned, they do")
	# Valley trees grow back where they stand (they do not move into the town forest).
	f.take_node(far, 999)
	check(f.nodes.has(far) and int(f.nodes[far]["regrow"]) > 0, "a cut valley tree grows back in place")

## Enough of each good for one claim (above the protected reserve), storage permitting.
func _stock(sim: SimWorld) -> void:
	for kind in ["wood", "scrap", "food"]:
		sim.inventory._take(kind, 999)
	sim.inventory.receive_worker("wood", 40)
	sim.inventory.receive_worker("scrap", 30)
	sim.inventory.receive_worker("food", 16)

func _claim() -> void:
	var sim := make()
	var town = sim.settlement
	var problems: Array = town.claim_problems(Vector2i(3, 1), false)
	check(problems.size() >= 3 and str(problems[0]).contains("Explore"), "an unexplored, far section lists every missing step, exploring first (%s)" % str(problems))
	town.revealed[Vector2i(3, 1)] = true
	check(not town.adjacent(Vector2i(3, 1)), "revealed but not touching your land: not claimable yet")
	problems = town.claim_problems(Vector2i(3, 1), false)
	check(problems.any(func(p): return str(p).contains("touch")), "the checklist says it must touch your land")
	# Make the opening done and claim the east section, then the revealed valley section next to it.
	sim.inventory.receive_worker("wood", 40)
	sim.inventory.receive_worker("scrap", 40)
	town.ledger._deposited["wood"] = 99
	town.ledger._deposited["scrap"] = 99
	var cell := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if cell.x < 0 and town.preview("depot", Vector2i(x, y), false, [])["ok"]:
				cell = Vector2i(x, y)
	check(town.place("depot", cell, false, []), "fixture: a warehouse")
	_stock(sim)
	check(town.claim_problems(Vector2i(2, 1), true).is_empty() and town.claim(Vector2i(2, 1), true), "with the checklist done, a town section is claimed (%s)" % str(town.claim_problems(Vector2i(2, 1), true)))
	_stock(sim)
	check(town.claim_problems(Vector2i(3, 1), true).is_empty(), "the explored valley section next to it is now claimable (%s)" % str(town.claim_problems(Vector2i(3, 1), true)))
	check(town.claim(Vector2i(3, 1), true) and town.owned.has(Vector2i(3, 1)), "and claimed: you own land in the valley")
	var far_cell := Vector2i(3 * 8 + 3, 1 * 8 + 3)
	check(town.preview("depot", far_cell, false, [])["ok"] or town.preview("depot", far_cell + Vector2i(1, 1), false, [])["ok"], "you can build in claimed valley land")
	check(not town.claim(Vector2i(4, 4), true) and town.last_result.contains("Explore"), "claiming fogged land says to explore it first")
	var text: String = StrategyPanel.claim_text(town, Vector2i(4, 1), true)
	check(text.contains("Unexplored") and text.contains("✗"), "the claim card explains unexplored land in plain words (%s)" % text.replace("\n", " / "))

func _save() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://phaseA-test.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.settlement.revealed[Vector2i(3, 2)] = true
	world.settlement.revealed[Vector2i(-1, 0)] = true
	world.sim.hero.teleport(Vector3(40, 0.8, 20))
	world.player.position = world.sim.hero.position
	var snap: Dictionary = Save.capture(world)
	check(snap.has("fog") and (snap["fog"] as Array).size() == 2, "the save holds the explored land")
	var staged: Dictionary = Save.decode(snap, world.config)
	check(not staged.is_empty() and staged["settlement"].is_revealed(Vector2i(3, 2)) and staged["settlement"].is_revealed(Vector2i(-1, 0)), "after a load the explored land is still explored")
	var bad := snap.duplicate(true)
	bad["fog"] = [Vector2i(9, 9)]
	check(Save.decode(bad, world.config).is_empty(), "a save with fog outside the valley is rejected")
	var old := snap.duplicate(true)
	old.erase("fog")
	var staged_old: Dictionary = Save.decode(old, world.config)
	check(not staged_old.is_empty() and staged_old["settlement"].revealed.is_empty(), "an older save without fog loads with the valley unexplored")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

func _ui() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://phaseA-ui.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	check(world.fogged_sections().size() == 27 and world.fog_root.get_child_count() == 27, "27 fog covers over the unexplored valley")
	var visible := 0
	for cover in world.fog_root.get_children():
		if cover.visible:
			visible += 1
	check(visible == 27, "all of them are shown at the start")
	# S1 backdrop: sky, valley rim, soft mist covers, grid lines only in build mode (view only).
	check(world.get_node_or_null("Backdrop") != null and world.get_node_or_null("ValleyRim") != null, "a valley rim surrounds the playable land")
	check(world._environment.background_mode == Environment.BG_SKY and world._environment.sky != null, "a sky fills the background instead of a grey void")
	check(world.fog_root.get_child(0).mesh.surface_get_material(0) is ShaderMaterial and not (world.fog_root.get_child(0).mesh is BoxMesh), "fog covers are soft mist cushions, not dark slabs")
	var grid_shown := func() -> int:
		var n := 0
		for root_name in ["Territory", "ClaimedTerritory"]:
			for child in world.get_node(root_name).get_children():
				if String(child.name).begins_with("Grid") and child.visible:
					n += 1
		return n
	check(grid_shown.call() == 0, "no grid lines on the ground outside build mode")
	world.begin_build_mode("well")
	check(grid_shown.call() > 0, "build mode shows the grid lines")
	world.cancel_build_mode()
	check(grid_shown.call() == 0, "leaving build mode hides them again")
	world.sim.hero.teleport(Vector3(44, 0.8, 4))
	world.sim.step()
	world.sim.step()
	world.sim.step()
	world.sim.step()
	world.sim.step()
	world._apply_sim_events()
	check(world.settlement.is_revealed(Vector2i(4, 1)) and not world.fog_root.get_node("Fog_4_1").visible, "walking into the Quarry rim removes its fog cover")
	check(([world.hud.toast.active] + world.hud.toast.queued).any(func(t): return str(t.get("text", "")).begins_with("Discovered")), "and says what you discovered")
	world.set_management(true)
	world.hud.management_tab = "build"
	world._update_hud()
	await process_frame
	# Stage 2: land is picked on the Map; its section card names explored land and hides unexplored land.
	check(world.strategy_panel.section_picker.item_count == 36, "the hand-placed grid's section list covers all 36 sections")
	var far: Dictionary = preload("res://scripts/ui/card_data.gd").section(world, Vector2i(4, 4))
	var rim: Dictionary = preload("res://scripts/ui/card_data.gd").section(world, Vector2i(4, 1))
	check(str(far["title"]).begins_with("UNEXPLORED") and str(rim["title"]).begins_with("QUARRY RIM"), "unexplored land shows no name on its Map card, explored land its name (%s | %s)" % [far["title"], rim["title"]])
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
