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
	_further_stop(world, sim)
	_nest(world, sim)
	_planned_anew(world, sim)
	sim.settlement.lenient = true # a town of an older version: its walls stand further in
	_door_in_a_gate(world, sim)
	_gate_gone(world, sim)
	sim.settlement.lenient = false
	_all_down(world, sim)
	Save.clear(world.save_path)
	print("A long run can be saved: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func saves(world) -> bool:
	return not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty()

func _walked(world, sim) -> void:
	check(saves(world), "a fresh run saves")
	for x in range(Valley.CELL_LOW.x, Valley.CELL_HIGH.x + 1):
		for y in range(Valley.CELL_LOW.y, Valley.CELL_HIGH.y + 1):
			if sim.settlement.valid_cell(Vector2i(x, y)):
				sim.paths.walks[Vector2i(x, y)] = 3
	check(sim.paths.walks.size() > 2000, "every square of the valley walked on: %d" % sim.paths.walks.size())
	check(world.save_checkpoint(world.save_path), "a run that walked on every square saves")
	var back: Dictionary = Save.read_best(world.save_path, world.config)
	check(not back.is_empty() and back["data"]["paths"]["walks"] == sim.paths.walks, "and comes back with every step")
	var wrong: Dictionary = sim.paths.snapshot()
	wrong["walks"][Vector2i(400, 400)] = 1
	check(not Paths.valid_data(wrong, sim.settlement), "a square outside the valley is still refused")

## A machine falls that somebody was to bring the rest of a load to (2026-12-24: the game could not be saved meanwhile).
func _further_stop(world, sim) -> void:
	var w = sim.workers[0]
	var kept: Dictionary = w.job
	w.job = {"type": "transport", "id": "test", "good": "wood", "qty": 1, "from": {"type": "holder", "id": "hq"}, "to": {"type": "holder", "id": "hq"}, "more": [{"to": {"type": "station", "id": "sawmill_99_99"}, "qty": 2}]}
	check(not saves(world), "fixture: a stop at a machine that is gone cannot be saved")
	sim._let_go()
	check(not w.job.has("more") and not w.job.is_empty() and saves(world), "the stop is dropped, the rest of the load goes on, and it saves")
	w.job = kept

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
	# Down in one blow: a fast clear pays double (2026-12-28).
	check(not goods.is_empty() and goods.keys().all(func(g): return texts.has("+%d" % (int(sim.nests.reward_of(nest).get(g, -1)) * 2))), "the whole reward flies up: %s" % str(texts))

## The hero has a site's goods in his bag, the site is taken away and planned again in the same place: what he brings
## takes the place of what was set aside for the new one.
func _planned_anew(world, sim) -> void:
	sim.inventory.receive_worker("wood", 20)
	sim.inventory.receive_worker("planks", 12)
	var town = sim.settlement
	var at := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.sites.is_empty() and sim.place_site("depot", Vector2i(x, y), false):
				at = Vector2i(x, y)
	check(sim.sites.size() == 1, "a Depot is planned: %s" % town.last_result)
	var id: String = sim.sites.keys()[0]
	sim.hero.position = Vector3(world._deposit_center.x, 0.8, world._deposit_center.z)
	check(sim.apply({"cmd": "hero", "action": "fetch"})["ok"] and sim.hero_site.has(id), "the hero takes its goods")
	check(sim.demolish_site(id) and sim.place_site("depot", at, false), "taken away and planned again: %s" % town.last_result)
	check(saves(world), "saves on the way there")
	sim.hero.position = Vector3(sim.sites[id].point.x, 0.8, sim.sites[id].point.z)
	sim.hero_work.serve_buildings(sim)
	var site = sim.sites[id]
	check(site.delivered.values().any(func(many): return many > 0), "he hands them over: %s" % str(site.delivered))
	check(site.needs.keys().all(func(good): return int(sim.inventory.site_reservation(id).get(good, 0)) <= site.missing(good)), "no more is set aside than it still misses")
	check(saves(world), "a save after that is good")
	sim.demolish_site(id)

func _own(town, cells: Array) -> void:
	for s in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2), Vector2i(0, 0), Vector2i(0, 2), Vector2i(2, 0), Vector2i(2, 2)]:
		town.owned[s] = true
	for c in cells:
		town.node_cells.erase(c)

## The only free side of a wall is the gate beside it, and the gate was built after the wall.
func _door_in_a_gate(world, sim) -> void:
	var town = sim.settlement
	var wall := Vector2i(7, 20)
	_own(town, [wall, Vector2i(6, 20), Vector2i(5, 20)])
	check(town.give_building("wall", wall) and town.give_building("wall", Vector2i(5, 20)) and town.give_building("gate", Vector2i(6, 20)), "wall, wall and the gate between them")
	var item: Dictionary = town.buildings[town.building_at_anchor(wall)]
	item["access"] = town.nav_point(town.nav_id(town.cell_center(Vector2i(6, 20)) + Vector3(0.5, 0, 0.5)))
	check(town.joined(item["access"], town.nav), "people reach the wall from the gate: %s" % item["access"])
	check(saves(world), "a wall whose door lies in the gate saves")

## A ring of walls with one gate: when the gate falls or is taken down people still pass, it can be built again, and
## every save on the way is good.
func _gate_gone(world, sim) -> void:
	var town = sim.settlement
	var ring: Array = []
	for i in 24:
		for c in [Vector2i(i, 0), Vector2i(i, 23), Vector2i(0, i), Vector2i(23, i)]:
			if not ring.has(c):
				ring.append(c)
	_own(town, ring)
	var gate := Vector2i(11, 23)
	var outside := Vector3(town.cell_center(gate).x, 0, 27.5)
	check(town.give_building("gate", gate), "the gate stands")
	var missing: Array = ring.filter(func(c): return c != gate and not town.give_building("wall", c))
	check(missing.is_empty() and saves(world), "the wall round the land is closed and saves: %s" % str(missing))
	check(not town.worker_path(town.HQ, outside).is_empty(), "the way out leads through the gate")
	sim.combat.hurt_building(gate, 1.0e6)
	check(town.building_at_anchor(gate) < 0 and not town.worker_path(town.HQ, outside).is_empty(), "the gate fell: its place is open")
	check(town.plans.any(func(p): return p["kind"] == "gate" and p["anchor"] == gate), "it is planned again")
	check(saves(world), "a save without the gate is good")
	town._rebuild_nav()
	check(not town.worker_path(town.HQ, outside).is_empty(), "the plan does not close it")
	town.cancel_plan(town.plans.filter(func(p): return p["anchor"] == gate)[0]["id"])
	check(town.give_building("gate", gate), "the gate can be built again")
	check(saves(world), "and the save with the new gate, now the last building, is good")
	# The double goods filled the store: the gate's goods need room.
	sim.inventory.transact({"wood": mini(sim.inventory.available("wood"), 20)}, {})
	check(town.demolish(gate) and not town.worker_path(town.HQ, outside).is_empty() and saves(world), "taken down by hand it is the same")
	check(town.give_building("wall", gate) == false, "a wall in the last hole would lock everybody in: refused")

## An attack can strike down all of the first three people at once; they get up again.
func _all_down(world, sim) -> void:
	for w in sim.workers:
		w.position = Vector3(20, 0, 20)
		sim.combat.hurt_person(w, 999)
	check(sim.faction.healthy_count() < 2, "nearly everybody is down: %d well" % sim.faction.healthy_count())
	check(saves(world), "a save with nearly everybody down is good")
