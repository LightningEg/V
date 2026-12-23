extends SceneTree
## Owner, 2026-12-23: "remove the door idea why have a door". People come to any side of a building, and reach over to
## one that is closed in; people, stores, carts and saves go with what is built round it.
const MAIN := preload("res://scenes/main.tscn")
const World := preload("res://scripts/world/bootstrap_world.gd")
const Save := preload("res://scripts/core/session_save.gd")
const PATH := "user://doors_test.save"
var checks := 0
var fails := 0
var world: World

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL: ", what)

func _initialize() -> void:
	_run.call_deferred()

func fresh(land: int, sections: Array) -> void:
	if world != null:
		world.queue_free()
		await process_frame
	Save.clear(PATH)
	world = MAIN.instantiate() as World
	world.save_path = PATH
	world.start_land = land
	root.add_child(world)
	world.autosave_enabled = false
	await process_frame
	world.set_process(false)
	world.close_guide()
	world.set_free_play(true)
	for s in sections:
		world.settlement.owned[s] = true
	world.settlement.relaid()

## Exactly the goods for one more of this kind, above what is kept back.
func pay(kind: String) -> void:
	var price: Dictionary = world.settlement.price(kind, Vector2i(-99, -99))
	for good in price:
		var short: int = int(price[good]) - world.sim.inventory.available(good)
		if short > 0:
			world.sim.inventory.receive_worker(good, short, "hq")

func seconds(n: float) -> void:
	for i in int(n * 10.0):
		world.sim.step()

func building(kind: String) -> Dictionary:
	for b in world.settlement.buildings:
		if b["kind"] == kind:
			return b
	return {}

## The cell the door of `b` opens onto: the first one outside the walls that way.
func front(b: Dictionary) -> Vector2i:
	var middle: Vector2 = b["rect"].get_center()
	var way := Vector2(b["access"].x, b["access"].z) - middle
	way = Vector2(signf(way.x), 0) if absf(way.x) / b["rect"].size.x > absf(way.y) / b["rect"].size.y else Vector2(0, signf(way.y))
	var at := Vector3(b["access"].x, 0, b["access"].z)
	for i in 4:
		if not b["cells"].has(world.settlement.cell_at(at)):
			break
		at += Vector3(way.x, 0, way.y) * 0.5
	return world.settlement.cell_at(at)

## Where a building of this kind stands on that square and on nothing else; the square itself when there is no such place.
func covering(kind: String, cell: Vector2i) -> Vector2i:
	var size: Vector2i = world.settlement.kind_size(kind)
	for x in size.x:
		for y in size.y:
			if world.settlement._footprint_preview(kind, cell - Vector2i(x, y), false)["ok"]:
				return cell - Vector2i(x, y)
	return cell

func put(kind: String, near: Vector3) -> bool:
	world.settlement.grant_blueprint(kind)
	pay(kind)
	var ok: bool = world.settlement.place(kind, world.settlement.nearest_valid_cell(kind, near), false)
	world.sim.sync_stations()
	return ok

func _run() -> void:
	await _machine()
	await _store()
	await _crowded()
	print("Doors: %d/%d" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)

func _machine() -> void:
	await fresh(5, [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, 2)])
	var town = world.settlement
	var sim = world.sim
	check(put("sawmill", Vector3(14, 0, 14)), "a Sawmill stands (%s)" % town.last_result)
	var mill := building("sawmill")
	var at: Vector2i = mill["anchor"]
	var station = sim.stations[sim.station_id("sawmill", at)]
	var w = sim.workers[0]
	w.position = station.point
	w.job = {"type": "operate", "station": station.id}
	w.state = "operating"
	var moves := 0
	var refused := ""
	for i in 14:
		if town._access(mill["rect"], town.nav, true) == Vector3.INF:
			break
		var before: Vector3 = mill["access"]
		var spot := front(mill)
		pay("shelter")
		var done: Dictionary = sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": covering("shelter", spot), "rotated": false})
		if not done["ok"]:
			refused = done["reason"]
			break
		moves += 1
		check(town.site_at(spot) >= 0, "in front of the door a Shelter starts at once, also with somebody at work there")
		check(mill["access"] != before and town.joined(mill["access"], town.nav), "the door is on another side now")
		check(station.point.is_equal_approx(mill["access"]) and w.state in ["to_station", "operating"], "the Maker goes round to it (%s)" % w.state)
		check(town.gets_home(w.position), "and does not stand in the new wall")
	print("  built round it ", moves, " times, then: ", refused)
	var closed: bool = town._access(mill["rect"], town.nav, true) == Vector3.INF
	check(closed, "a Sawmill can be closed in on every side")
	sim.inventory.receive_worker("wood", 20, "hq")
	station.accept_input("wood", 6)
	w.requested_role = w.role
	w.position = station.point
	w.job = {"type": "operate", "station": station.id}
	w.state = "operating"
	var made: int = station.output_total() + sim.inventory.stock_of("planks")
	seconds(25.0)
	check(station.input["wood"] < 6 or station.progress > 0.0 or station.output_total() + sim.inventory.stock_of("planks") > made, "and is still worked")
	check(world.save_checkpoint(PATH), "the town can be saved")

func _store() -> void:
	await fresh(5, [Vector2i(1, 2), Vector2i(2, 1), Vector2i(2, 2)])
	var town = world.settlement
	var sim = world.sim
	for kind in ["warehouse", "drop_point"]:
		check(put(kind, Vector3(12, 0, 10 if kind == "warehouse" else 22)), "%s stands (%s)" % [kind, town.last_result])
	seconds(0.5)
	for kind in ["warehouse", "drop_point"]:
		var b := building(kind)
		var before: Vector3 = b["access"]
		pay("shelter")
		var done: Dictionary = sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": covering("shelter", front(b)), "rotated": false})
		var id: String = town.holder_id(kind, b["anchor"])
		check(done["ok"] and b["access"] != before and sim.inventory.holder_position(id) == b["access"], "%s: its goods are met at the new door (%s)" % [kind, done["reason"]])
		seconds(0.5)
		if kind == "drop_point":
			check(sim.carts.carts[id]["position"].distance_to(b["access"]) < 0.4, "the cart waits at the new door")
			sim.inventory.receive_worker("wood", 10, id)
			seconds(40.0)
			check(sim.inventory.held(id, "wood") == 0, "and takes the goods away")

## Buildings put down square beside square, with people at work, saved and loaded again.
func _crowded() -> void:
	await fresh(3, [Vector2i(1, 2), Vector2i(2, 1)])
	var town = world.settlement
	var sim = world.sim
	for i in 6:
		sim.debug_admit_survivor()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var kinds := ["sawmill", "shelter", "depot", "kiln", "well", "house", "shelter", "workshop", "drop_point", "loom", "shelter"]
	var told := {}
	var placed := 0
	var good := true
	var all: Array = []
	for s in town.owned:
		for x in 8:
			for y in 8:
				all.append(s * 8 + Vector2i(x, y))
	for i in 160:
		var kind: String = kinds[i % kinds.size()]
		town.grant_blueprint(kind)
		var cell: Vector2i = all[rng.randi_range(0, all.size() - 1)]
		if i % 2 == 0 and not town.buildings.is_empty(): # right in front of somebody's door
			cell = covering(kind, front(town.buildings[rng.randi_range(0, town.buildings.size() - 1)]))
		pay(kind)
		var done: bool = town.place(kind, cell, false, sim.actor_points())
		sim.sync_stations()
		sim.housing.refresh()
		if done:
			placed += 1
		else:
			var why: String = str(town.last_result).get_slice(":", 0)
			told[why] = int(told.get(why, 0)) + 1
		seconds(3.0)
		if i % 8 == 0:
			var stored: bool = world.save_checkpoint(PATH)
			if not stored and good:
				print("  refused at ", i, " after ", kind, " ", cell)
			good = good and stored
	print("  placed ", placed, " buildings ", town.buildings.size(), " refused ", told)
	check(placed >= 12, "a crowded town can be built (%d)" % placed)
	check(good, "and saved at every step")
	check(town.buildings.all(func(b): return town.joined(b["access"], town.nav)), "every building has a way in")
	check(sim.stations.values().all(func(s): return town.joined(s.point, town.nav)), "every machine is met where people get to")
	var before: Array = town.buildings.map(func(b): return b["access"])
	check(world.save_checkpoint(PATH) and world.load_checkpoint(PATH), "it opens again")
	check(world.settlement.buildings.map(func(b): return b["access"]) == before, "with every door where it was")
