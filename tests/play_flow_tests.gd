extends SceneTree
## Defects found by playing the first minutes like a person (tests/audit/human_play.gd, 2026-12-18):
## - full storage froze the town: every person held a load at the full HQ ("blocked"), so the new Maker
##   never reached the Shelter site and nobody carried its reserved wood (a deadlock);
## - the build sheet stayed on screen, empty ("Nothing here yet"), after a building was placed;
## - a site placed with nobody set to Maker gave no hint.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Roles = preload("res://scripts/core/roles.gd")
const SAVE_PATH := "user://play-flow-tests.dat"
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

func make(seed_value: int = 1) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.daynight.enabled = false
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	return sim

## The hero's opening deliveries, as a player makes them.
func open(sim: SimWorld) -> void:
	var goal: Dictionary = sim.config["objectives"]["first_deposit"]
	for good in ["wood", "scrap"]:
		var left: int = int(goal[good])
		while left > 0:
			var load: int = mini(left, sim.inventory.cargo_capacity - sim.inventory.cargo_total())
			sim.inventory.accept_cargo({good: load})
			left -= sim.inventory.deposit(sim.inventory.HQ_ID)

func goods_total(sim: SimWorld, good: String) -> int:
	var total: int = int(sim.inventory.stock_snapshot().get(good, 0))
	for w in sim.workers:
		if w.cargo_kind == good:
			total += w.cargo
	for sid in sim.site_ids():
		total += int(sim.sites[sid].delivered.get(good, 0))
	return total

func everyone_stuck(sim: SimWorld) -> bool:
	for w in sim.workers:
		if w.health_status == "healthy" and (w.cargo <= 0 or w.state != "blocked"):
			return false
	return true

func _run() -> void:
	_full_storage_builds()
	await _sheet_closes_after_place()
	print("Play flow (human playtest defects): %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

func _full_storage_builds() -> void:
	var sim := make(1)
	open(sim)
	sim.apply({"cmd": "jobs", "action": "balance"})
	var steps := 0
	while steps < 60 * 600 and sim.inventory.free_storage() > 0:
		sim.step()
		steps += 1
	# As in the playtest: everyone came home with a load of wood that no longer fits.
	var door := Vector3.INF
	for w in sim.workers:
		if w.state == "blocked" and w.cargo > 0:
			door = w.position
	for w in sim.workers:
		if w.cargo <= 0 or w.cargo_kind != "wood":
			w.cargo_kind = "wood"
			w.cargo = 6
		w.position = door
		w.route.clear()
		w.job = {}
		w.state = "blocked"
	for i in range(30):
		sim.step()
	check(sim.inventory.free_storage() <= 0 and door != Vector3.INF and everyone_stuck(sim), "fixture: storage full and every person holds wood at the HQ (%d steps)" % steps)
	var spot := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if spot.x < 0 and sim.settlement.preview("shelter", Vector2i(x, y), false, [])["ok"]:
				spot = Vector2i(x, y)
	var placed: Dictionary = sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": spot, "rotated": false})
	check(bool(placed["ok"]), "fixture: a Shelter site placed on a full town (%s)" % placed["reason"])
	var balanced: Dictionary = sim.apply({"cmd": "jobs", "action": "balance"})
	var makers := 0
	for w in sim.workers:
		if Roles.job_of(w.requested_role) == "maker":
			makers += 1
	check(makers >= 1, "Balance for me names a Maker for the site: %s" % balanced["reason"])
	var wood_before := goods_total(sim, "wood")
	var built := false
	for i in range(60 * 240):
		sim.step()
		for b in sim.settlement.buildings:
			if b["kind"] == "shelter":
				built = true
		if built:
			break
	check(built, "the Shelter gets built although storage was full (no deadlock)")
	check(sim.inventory.site_reserved_total("wood") == 0, "no wood stays promised to a finished site")
	var wood_after := goods_total(sim, "wood")
	var used: int = int(sim.settlement.cost("shelter").get("wood", 0)) if built else 0
	check(wood_after + used >= wood_before and sim.inventory.free_storage() >= 0, "wood is not created or lost on the way (%d before, %d after + %d built)" % [wood_before, wood_after, used])

func _sheet_closes_after_place() -> void:
	Save.clear(SAVE_PATH)
	var world := MAIN.instantiate() as World
	world.save_path = SAVE_PATH
	root.add_child(world)
	world.autosave_enabled = false
	world.close_guide()
	for i in range(5):
		await process_frame
	open(world.sim)
	world.sim.apply({"cmd": "jobs", "action": "balance"})
	world.faction.first_assigned = true
	world.set_management(true, "build")
	world._update_hud()
	for i in range(5):
		await process_frame
	check(world.begin_build_mode("shelter"), "fixture: build mode for a Shelter")
	world._update_hud()
	for i in range(3):
		await process_frame
	var placed: bool = world.confirm_build_mode()
	check(placed, "fixture: the Shelter is placed")
	check(world.notice.contains("Nobody is a Maker yet"), "a site with nobody to build it says how to start it: %s" % world.notice)
	for i in range(60):
		world._update_hud()
		await process_frame
	check(not world.management_sheet.frame.visible, "the build sheet is gone after placing (no empty 'Nothing here yet' sheet)")
	# The last first step: no Trade button exists until a village is found, so the step says where to look.
	var trade_step: Dictionary = {}
	for step in world.ui_teaching.STEPS:
		if step["id"] == "trade":
			trade_step = step
	var neighbors = world.sim.neighbors
	var any_found: bool = neighbors.order.any(func(id): return neighbors.found(id))
	check(not any_found and world.ui_teaching.text_of(trade_step, world).begins_with("Find a village"), "before a village is found the trade step says to find one: %s" % world.ui_teaching.text_of(trade_step, world))
	var first: String = str(neighbors.order[0])
	world.settlement.revealed[neighbors.places[first]["section"]] = true
	check(neighbors.found(first) and world.ui_teaching.text_of(trade_step, world) == "Trade with a village", "once a village is found the step is the trade itself")
	world.queue_free()
	Save.clear(SAVE_PATH)
