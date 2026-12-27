extends SceneTree
## Floor and ceiling of every good (owner, 2026-12-27: "50 floor and 200 ceiling … the game calculates this as a %"):
## sim_shelf.gd. Below the floor nothing is sold, above the ceiling it goes by itself, building and machines use all.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Shelf = preload("res://scripts/sim/sim_shelf.gd")
const Save = preload("res://scripts/core/session_save.gd")
const MAIN := preload("res://scenes/main.tscn")
const SAVE_PATH := "user://shelf_tests.save"
var n := 0
var fail := 0

func check(ok: bool, what: String) -> void:
	n += 1
	if not ok:
		fail += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", what])

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	_shares()
	_marks()
	_sold()
	_used_below()
	_old()
	await _saved()
	print("Floor and ceiling: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func make(seed_value: int, people: int, room: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.set_holder_capacity("hq", room)
	for i in people:
		sim.debug_admit_survivor()
	return sim

## Built at once and paid for from nowhere.
func built(sim, kind: String) -> bool:
	sim.settlement.grant_blueprint(kind)
	var room: int = sim.inventory.holder_capacity("hq")
	sim.inventory.set_holder_capacity("hq", 9000)
	for good in sim.settlement.cost(kind):
		sim.inventory.receive_worker(good, int(sim.settlement.cost(kind)[good]) + 20, "hq")
	var ok: bool = sim.settlement.place(kind, sim.settlement.nearest_valid_cell(kind, Vector3(8, 0, 12), []), false, [])
	sim.sync_sites()
	for id in sim.site_ids():
		sim.finish_site(id)
	sim.sync_stations()
	sim.inventory.set_holder_capacity("hq", room)
	check(ok, "fixture: a %s" % kind)
	return ok

func post(sim) -> void:
	built(sim, "trading_post")
	sim.dealer.post_ready()
	for id in ["timberhold", "ashforge", "greenrow"]:
		if not sim.neighbors.opened(id):
			sim.neighbors.open_stall(id)

func jobs(sim, more: Dictionary) -> Dictionary:
	return sim.apply({"cmd": "jobs"}.merged(more))

func _shares() -> void:
	var sim := make(2, 4, 2000)
	for kind in ["sawmill", "smelter", "workshop", "well"]:
		built(sim, kind)
	var used: Dictionary = sim.shelf.used()
	var all := 0.0
	for good in used:
		all += sim.shelf.share(good)
		check(sim.shelf.floor_of(good) <= sim.shelf.ceiling(good) and sim.shelf.floor_of(good) > 0, "%s: %d - %d" % [good, sim.shelf.floor_of(good), sim.shelf.ceiling(good)])
	check(all <= Shelf.ROOM + 0.001, "all ceilings together leave a fifth of the storage free (%.2f)" % all)
	check(absf(float(sim.shelf.ceiling("planks")) / float(sim.shelf.floor_of("planks")) - 4.0) < 0.2, "the ceiling is four floors, as 200 is of 50")
	var tiny := make(8, 3, 130)
	built(tiny, "sawmill")
	check(tiny.shelf.ceiling("planks") >= int(tiny.settlement.spec("lumber_yard")["levels"][0]["cost"]["planks"]), "a small store still makes enough planks for the first yard (%d)" % tiny.shelf.ceiling("planks"))
	var small: int = sim.shelf.ceiling("planks")
	sim.inventory.set_holder_capacity("hq", 4000)
	check(absi(sim.shelf.ceiling("planks") - small * 2) <= 1, "twice the storage, twice the ceiling")

func _marks() -> void:
	var sim := make(2, 4, 1000)
	check(jobs(sim, {"action": "mark", "good": "wood", "mark": "floor", "value": 10})["ok"] and sim.shelf.floor_of("wood") == 100, "a floor of 10 %")
	check(jobs(sim, {"action": "mark", "good": "wood", "mark": "ceiling", "value": 5})["ok"] and sim.shelf.ceiling("wood") == 50 and sim.shelf.floor_of("wood") == 50, "the ceiling never lies below the floor: the other one gives way")
	jobs(sim, {"action": "mark", "good": "wood", "mark": "floor", "value": 30})
	check(sim.shelf.ceiling("wood") == 300, "nor the other way round")
	for bad in [["gold", "floor", 5], ["wood", "roof", 5], ["wood", "floor", 101], ["wood", "floor", -2]]:
		check(not jobs(sim, {"action": "mark", "good": bad[0], "mark": bad[1], "value": bad[2]})["ok"], "refused: %s" % str(bad))
	jobs(sim, {"action": "auto_marks", "good": "wood"})
	check(sim.shelf.own.is_empty() and sim.shelf.is_auto("wood", "floor"), "automatic again")

## 12 minutes with far too many planks: they go down to the ceiling, never deeper; scrap below its own stays.
func _sold() -> void:
	var sim := make(6, 6, 1000)
	post(sim)
	check(sim.dealer.runs() and sim.dealer.traders().size() == 1, "a Trading post, and one Trader looks after it")
	sim.inventory.receive_worker("planks", 400, "hq")
	sim.inventory.receive_worker("metal", 10, "hq")
	var top: int = sim.job_board.stop_at("planks")
	check(sim.dealer.over_goods() == ["planks"] and sim.shelf.spare("planks") == sim.inventory.stock_of("planks") - top, "only what is above the ceiling is for sale (%d of %d)" % [sim.shelf.spare("planks"), sim.inventory.stock_of("planks")])
	var low := 100000
	var sold := 0
	for i in 7200:
		sim.step()
		low = mini(low, sim.inventory.stock_of("planks") - sim.job_board.stop_at("planks"))
		for e in sim.drain_events():
			if e["type"] == "neighbor_trade" and e.get("good", "") == "planks":
				sold += -int(e["qty"])
			elif e["type"] == "neighbor_trade":
				check(sim.shelf.spare(str(e["good"])) >= 0 and int(e["qty"]) < 0, "nothing is bought by itself")
	check(sold >= 40 and low >= 0 and sim.neighbors.coins > 0, "planks went by themselves (%d) and never below the ceiling" % sold)
	jobs(sim, {"action": "sell_over", "on": false})
	check(sim.dealer.over_goods().is_empty(), "turned off, nothing goes")

func _used_below() -> void:
	var sim := make(6, 6, 1000)
	built(sim, "sawmill")
	var mill: String = sim.station_ids().filter(func(id): return id.begins_with("sawmill"))[0]
	sim.inventory._take("wood", 100000)
	sim.inventory.receive_worker("wood", 20, "hq")
	check(sim.shelf.floor_of("wood") > 10 and sim.job_board.for_machines(sim.stations[mill], "wood") == sim.inventory.available("wood") and sim.inventory.available("wood") > 0, "machines use what lies below the floor (%d of %d)" % [sim.job_board.for_machines(sim.stations[mill], "wood"), sim.inventory.available("wood")])
	jobs(sim, {"action": "lock", "good": "wood", "on": true})
	check(sim.job_board.for_machines(sim.stations[mill], "wood") == 0, "locked, they leave it")
	jobs(sim, {"action": "lock", "good": "wood", "on": false})
	post(sim)
	check(sim.job_board.base_limit("planks") == sim.job_board.stop_at("planks") + Shelf.LOADS_OVER * int(sim.config["workers"]["cargo"]), "while a village buys planks the Sawmill goes on a little past the ceiling")

func _old() -> void:
	var sim := make(6, 6, 1000)
	sim.job_board.safe["metal"] = {"n": 200}
	sim.dealer.floors["planks"] = 33
	check(sim.shelf.floor_of("metal") == 200 and sim.job_board.safe_of("metal") == 200 and sim.shelf.floor_of("planks") == 33, "numbers from an older save are floors now")
	jobs(sim, {"action": "mark", "good": "metal", "mark": "floor", "value": 10})
	check(sim.job_board.safe_of("metal") == 100, "changed, it stays locked at the new floor")

func _saved() -> void:
	var w = MAIN.instantiate()
	w.autosave_enabled = false
	w.save_path = SAVE_PATH
	Save.clear(SAVE_PATH)
	root.add_child(w)
	await process_frame
	w.close_guide()
	w._run_command({"cmd": "jobs", "action": "mark", "good": "wood", "mark": "floor", "value": 7})
	w._run_command({"cmd": "jobs", "action": "lock", "good": "wood", "on": true})
	w._run_command({"cmd": "jobs", "action": "sell_over", "on": false})
	var had: Dictionary = w.sim.shelf.snapshot()
	check(w.save_checkpoint(SAVE_PATH) and w.load_checkpoint(SAVE_PATH) and w.sim.shelf.snapshot() == had and w.sim.job_board.safe["wood"] == {"floor": 1} and not w.sim.shelf.sells, "saved and loaded")
	for bad in [[], {"own": {}}, {"own": {"gold": {"floor": 1}}, "sells": true}, {"own": {"wood": {"floor": 101}}, "sells": true}, {"own": {"wood": {"roof": 1}}, "sells": true}]:
		var broken: Dictionary = Save.capture(w).duplicate(true)
		broken["shelf"] = bad
		check(Save.decode(broken, w.config).is_empty(), "a damaged record is refused: %s" % str(bad))
	Save.clear(SAVE_PATH)
	w.queue_free()
	await process_frame
