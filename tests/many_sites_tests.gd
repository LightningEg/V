extends "res://tests/automation_tests.gd"
## A town with many open sites (road tiles, upgrades) must never stop saving.

func _run() -> void:
	await _many_sites()
	await _wall_line()
	print("Many sites: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func open_world() -> World:
	var world := MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = "user://many-sites-test.dat"
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	return world

func _many_sites() -> void:
	var world: World = await open_world()
	var sim = world.sim
	empty(sim)
	print("INFO paving costs ", sim.settlement.cost("paving"), ", storage holds ", sim.inventory.storage_capacity)
	var placed := 0
	for x in range(2, 22):
		for y in range(2, 22):
			for good in sim.settlement.cost("paving"):
				if sim.inventory.available(good) < int(sim.settlement.cost("paving")[good]):
					sim.inventory.receive_worker(good, int(sim.settlement.cost("paving")[good]))
			if placed < 20 and sim.settlement.owned.has(sim.settlement.section_of(Vector2i(x, y))) and sim.place_paving(Vector2i(x, y)):
				placed += 1
	check(placed == 16 and world.save_checkpoint(world.save_path), "%d road tiles planned at once: the game still saves (%s)" % [placed, sim.settlement.last_result])
	check(world.load_checkpoint(world.save_path) and world.sim.settlement.sites.size() == placed, "and loads them all")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

## Walls and a gate side by side, planned one after the other and built by the people: every one can be placed next to
## the last, and the town saves and loads at every stage.
func _wall_line() -> void:
	var world: World = await open_world()
	var sim = world.sim
	sim.raids.enabled = false
	empty(sim)
	for good in {"planks": 24, "scrap": 12, "food": 10}:
		sim.inventory.receive_worker(good, {"planks": 24, "scrap": 12, "food": 10}[good])
	for section in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 2), Vector2i(0, 2), Vector2i(2, 2)]:
		sim.settlement.owned[section] = true
	for i in 3:
		sim.apply({"cmd": "faction", "action": "assign", "id": i, "value": ["hauler", "maker", "maker"][i], "quantity": 1})
	var stood := 0
	var saved := 0
	var told := ""
	var line: Array = []
	for y in range(16, 24):
		var cells: Array = range(6, 18).filter(func(x): return sim.settlement.preview("wall", Vector2i(x, y), false, [])["ok"])
		if cells.size() > line.size():
			line = cells.map(func(x): return Vector2i(x, y))
	line = line.slice(0, 9)
	for i in line.size():
		var done: Dictionary = sim.apply({"cmd": "strategy", "action": "place", "id": "gate" if i == 4 else "wall", "cell": line[i], "rotated": false})
		# Where a builder stands right now it waits a moment as a plan.
		stood += 1 if done["ok"] and (sim.settlement.site_at(line[i]) >= 0 or str(sim.settlement.occupied.get(line[i], "")) == "plan") else 0
		told = str(done["reason"]) if not done["ok"] else told
		var other: bool = world.save_checkpoint(world.save_path)
		saved += 1 if other else 0
		for k in 150:
			sim.step()
	check(line.size() >= 6 and stood == line.size(), "%d of %d walls stand side by side (%s)" % [stood, line.size(), told])
	check(saved == line.size(), "the town saves at every stage (%d)" % saved)
	for k in 9000:
		if sim.settlement.sites.is_empty():
			break
		sim.step()
	check(sim.settlement.sites.is_empty(), "people reach every one of them and build it")
	check(world.save_checkpoint(world.save_path) and world.load_checkpoint(world.save_path) and world.sim.settlement.buildings.size() >= line.size(), "and the finished line saves and loads")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
