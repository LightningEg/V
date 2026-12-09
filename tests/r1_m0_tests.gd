extends SceneTree
## R1 milestone M0 (foundation): the population cap is gone (M0-03); the fishery is gone (M0-04) and the
## economy retune (M0-05) append here. (M0-02's checks wait in tasks/wip until it is unblocked.)
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const DAY := 1200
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

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _run() -> void:
	_m0_03()
	await _m0_04()
	print("R1 M0 foundation: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

## M0-03 (owner, 2026-12-08): the population cap of 12 is gone; beds in supplied houses are the limit.
func _m0_03() -> void:
	var cfg := Config.load_data()
	check(Config.validate(cfg).is_empty() and not cfg["workers"].has("population_max"), "M0-03: data/balance.json has no population_max and validates")
	var stale := cfg.duplicate(true)
	stale["workers"]["population_max"] = 12
	check(not Config.validate(stale).is_empty(), "M0-03: a leftover population_max key is rejected")
	for b in cfg["content"]["buildings"]["buildings"]:
		if b["id"] == "house":
			b["levels"][0]["beds"] = 16
	var sim := SimWorld.new()
	sim.setup(cfg, 431)
	sim.inventory.storage_capacity = 600
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	for good in ["wood", "planks", "food", "water"]:
		sim.inventory.receive_worker(good, 200)
	var houses := 0
	for i in range(2):
		var cell := spot(sim, "house")
		if cell.x >= 0 and sim.settlement.place("house", cell, false, []):
			houses += 1
			sim.sync_stations()
			sim.housing.refresh()
	check(houses == 2 and sim.housing.total_beds() >= 30, "fixture: free beds in supplied houses (%d beds)" % sim.housing.total_beds())
	for day in range(30):
		for id in sim.housing.house_ids():
			var building: Dictionary = sim.housing.building_of(id)
			for good in sim.housing.daily_need(building):
				sim.housing.accept(id, good, sim.housing.buffer_cap(building, good))
		sim.inventory.receive_worker("food", 20)
		for i in range(DAY):
			sim.step()
	check(sim.faction.living_count() > 24, "with 30 free beds in supplied houses the population passes 24 (%d people)" % sim.faction.living_count())
	check(sim.faction.living_count() <= sim.housing.population_cap(), "and never exceeds the beds (+2 at HQ): %d of %d" % [sim.faction.living_count(), sim.housing.population_cap()])
	var bare := SimWorld.new()
	bare.setup(Config.load_data(), 432)
	bare.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	bare.inventory.receive_worker("food", 40)
	for i in range(3 * DAY):
		bare.step()
	check(bare.faction.living_count() == 3 and bare.housing.wanderers_total == 0, "arrivals still need a free bed in a supplied house: none come without one")

func goods_total(inv) -> int:
	var total := 0
	for good in inv.stock_snapshot():
		total += int(inv.stock_snapshot()[good])
	for good in inv.cache_snapshot():
		total += int(inv.cache_snapshot()[good])
	return total

## M0-04: the fishery and the fish recipe are gone; old saves refund fisheries in full.
func _m0_04() -> void:
	var cfg := Config.load_data()
	var ids: Array = cfg["content"]["buildings"]["buildings"].map(func(b): return b["id"])
	var recipe_ids: Array = cfg["content"]["recipes"]["recipes"].map(func(r): return r["id"])
	var stations: Array = cfg["content"]["recipes"]["recipes"].map(func(r): return r["station"])
	var unlocked := false
	for tier in cfg["content"]["tiers"]["tiers"]:
		if (tier.get("unlocks", []) as Array).has("fishery"):
			unlocked = true
	check(not ids.has("fishery") and not recipe_ids.has("fish") and not stations.has("fishery") and not unlocked, "M0-04: no fishery building, fish recipe or tier unlock in the data")
	check(not (load("res://scripts/ui/strategy_panel.gd").TYPES as Array).has("fishery"), "M0-04: the build list has no fishery")
	var probe := SimWorld.new()
	probe.setup(cfg, 9)
	check(not probe.settlement.preview("fishery", Vector2i(9, 9), false, [])["ok"], "M0-04: a fishery cannot be placed")

	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var base := Save.capture(world)
	var before := goods_total(world.sim.inventory)
	check(base["schema"] == Save.VERSION and Save.VERSION == 14 and Save.LEGACY_VERSIONS.has(13), "the save is schema 14 and v13 is a legacy version")
	var cell := Vector2i(9, 9)
	var hq_cell := Vector2i(12, 12)
	var access := Vector3(0.5, 0.0, 4.5)
	var v13 := base.duplicate(true)
	v13["schema"] = 13
	v13["buildings"].append({"kind": "fishery", "anchor": cell, "rotated": false, "access": access, "priority": "normal", "level": 2})
	var sid := "fishery_%d_%d" % [cell.x, cell.y]
	v13["stations"][sid] = {"input": {}, "output": {"food": 3}, "progress": 0.0, "state": "waiting", "facts": {}, "cycles": 0, "consumed": {}, "produced": {}, "recipe": "fish"}
	var site_id := "site_fishery_%d_%d" % [hq_cell.x, hq_cell.y]
	v13["sites"].append({"kind": "fishery", "anchor": hq_cell, "rotated": false, "access": access, "priority": "normal", "upgrade": false, "level_to": 1, "state": {"id": site_id, "delivered": {"wood": 2, "scrap": 1}, "work_done": 0, "progress": 0.0, "state": "waiting_materials", "facts": {}}})
	v13["ledger"]["site_reserved"][site_id] = {}
	# The fishery record is removed before anything validates it, so its footprint does not matter.
	var data := Save.decode(v13.duplicate(true), cfg)
	check(not data.is_empty() and data["data"]["schema"] == Save.VERSION, "a v13 save holding a fishery and a fishery site migrates and decodes")
	if not data.is_empty():
		var inv = data["inventory"]
		var refund := (8 + 4) + (4 + 4) + 3 + 2 + 1
		check(data["settlement"].building_count("fishery") == 0 and data["sites"].is_empty() and not data["stations"].has(sid), "the fishery, its site and its station are gone")
		check(goods_total(inv) == before + refund, "both levels of cost, the held food and the delivered goods come back: +%d goods (%d -> %d)" % [refund, before, goods_total(inv)])
	# Full storage: the refund waits in the cache and is never deleted.
	var full := v13.duplicate(true)
	var hq: Dictionary = full["ledger"]["holders"]["hq"]
	var used := 0
	for good in hq["stock"]:
		used += int(hq["stock"][good])
	var room := int(hq["capacity"]) - used
	hq["stock"]["wood"] = int(hq["stock"]["wood"]) + room
	full["ledger"]["stock"]["wood"] = int(full["ledger"]["stock"]["wood"]) + room
	var other_holders: int = full["ledger"]["holders"].size() - 1
	var full_before := 0
	for good in full["ledger"]["stock"]:
		full_before += int(full["ledger"]["stock"][good])
	for good in full["ledger"]["cache"]:
		full_before += int(full["ledger"]["cache"][good])
	var overflow := Save.decode(full, cfg)
	check(other_holders == 0 and not overflow.is_empty() and goods_total(overflow["inventory"]) == full_before + 26 and overflow["inventory"].cache_total() >= 26, "with storage full the 26 refunded goods wait in the cache: nothing is deleted")
	# A worker that was operating the fishery loses the errand and keeps its cargo.
	var op := v13.duplicate(true)
	op["workers"][0]["job"] = {"type": "operate", "station": sid}
	op["workers"][0]["workplace"] = sid
	op["workers"][0]["state"] = "operating"
	var op_data := Save.decode(op, cfg)
	check(not op_data.is_empty() and op_data["data"]["workers"][0]["job"].is_empty() and str(op_data["data"]["workers"][0]["workplace"]) == "", "a Maker pinned to a removed fishery is released")
	world.queue_free()
	await process_frame
