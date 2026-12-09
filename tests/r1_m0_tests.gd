extends SceneTree
## R1 milestone M0 (foundation): the population cap is gone (M0-03); the fishery (M0-04) and the
## economy retune (M0-05) append here. (M0-02's checks wait in tasks/wip until it is unblocked.)
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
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
