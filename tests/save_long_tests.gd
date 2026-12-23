extends SceneTree
## A long run can always be saved (2026-12-23): many squares walked on, a building just finished, a nest just beaten.
## Real scene; desktop / headless.
const MAIN = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/core/session_save.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Paths = preload("res://scripts/sim/sim_paths.gd")
var n := 0
var fail := 0

func check(ok: bool, text: String) -> void:
	n += 1
	if not ok:
		fail += 1
		print("FAIL: ", text)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world = MAIN.instantiate()
	world.save_path = "user://save_long_test.save"
	world.start_land = 3
	world.autosave_enabled = false
	Save.clear(world.save_path)
	root.add_child(world)
	for i in 5:
		await process_frame
	world.close_guide()
	world.set_process(false)
	world.set_physics_process(false)
	var sim = world.sim
	_walked(world, sim)
	_finished(world, sim)
	_nest(world, sim)
	_all_down(world, sim)
	Save.clear(world.save_path)
	print("A long run can be saved: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func saves(world) -> bool:
	return not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty()

func _walked(world, sim) -> void:
	check(saves(world), "a fresh run saves")
	for x in range(Valley.CELL_MIN, Valley.CELL_MAX + 1):
		for y in range(Valley.CELL_MIN, Valley.CELL_MAX + 1):
			if sim.settlement.valid_cell(Vector2i(x, y)):
				sim.paths.walks[Vector2i(x, y)] = 3
	check(sim.paths.walks.size() > 2000, "every square of the valley walked on: %d" % sim.paths.walks.size())
	check(world.save_checkpoint(world.save_path), "a run that walked on every square saves")
	var back: Dictionary = Save.read_best(world.save_path, world.config)
	check(not back.is_empty() and back["data"]["paths"]["walks"] == sim.paths.walks, "and comes back with every step")
	var wrong: Dictionary = sim.paths.snapshot()
	wrong["walks"][Vector2i(400, 400)] = 1
	check(not Paths.valid_data(wrong, sim.settlement), "a square outside the valley is still refused")

## The people who built keep no job at a site that is gone, so the save taken at once is good.
func _finished(world, sim) -> void:
	sim.inventory.receive_worker("wood", 25)
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.sites.is_empty():
				sim.place_site("shelter", Vector2i(x, y), false)
	check(sim.sites.size() == 1, "a Shelter is placed: %s" % sim.settlement.last_result)
	var id: String = sim.sites.keys()[0]
	var w = sim.workers[0]
	w.job = {"type": "build", "site": id}
	w.state = "building"
	var other = sim.workers[1]
	other.job = {"type": "transport", "good": "wood", "qty": 1, "from": {"type": "holder", "id": "hq"}, "to": {"type": "site", "id": id}}
	other.state = "to_source"
	sim.finish_site(id)
	check(w.job.is_empty() and other.job.is_empty(), "nobody keeps a job at a finished site")
	check(saves(world), "a save right after a building is finished is good")

## The last infected can fall after the nests had their turn in that step.
func _nest(world, sim) -> void:
	var nest: Dictionary = sim.nests.nests[0]
	for e in nest["enemies"]:
		e.restore_health(0)
	check(not nest["cleared"] and saves(world), "a save between the last blow and 'cleared' is good")
	var lie: Dictionary = sim.nests.snapshot()
	lie["nests"][1]["cleared"] = true
	check(not sim.nests.valid_data(lie, sim.nests.data, int(world.config["combat"]["walker_hp"])), "a 'cleared' nest with living infected is still refused")
	sim.drain_events()
	sim.nests.step(0.1)
	var paid: Array = sim.drain_events().filter(func(e): return e["type"] == "nest_reward")
	check(nest["cleared"] and paid.size() == 1 and saves(world), "the next step clears it, pays once, and saves")
	world.combat.apply_event(paid[0])
	var goods: Dictionary = paid[0]["goods"]
	var texts: Array = world.field_feedback.labels.filter(func(l): return l.visible).map(func(l): return l.text)
	check(not goods.is_empty() and goods.keys().all(func(g): return texts.has("+%d" % int(sim.nests.data["reward"].get(g, -1)))), "the whole reward flies up: %s" % str(texts))

## An attack can strike down all of the first three people at once; they get up again.
func _all_down(world, sim) -> void:
	for w in sim.workers:
		w.position = Vector3(20, 0, 20)
		sim.combat.hurt_person(w, 999)
	check(sim.faction.healthy_count() < 2, "nearly everybody is down: %d well" % sim.faction.healthy_count())
	check(saves(world), "a save with nearly everybody down is good")
