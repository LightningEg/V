extends SceneTree
## Roads and walls belong together (owner, 2026-12-30): towers keep raiders off a road (sim_roads.watched), and the town
## tells how many Guards it can spare (sim_home.gd). Desktop / headless.
const Config = preload("res://scripts/core/balance_config.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Walls = preload("res://scripts/sim/sim_walls.gd")
const RoadCard = preload("res://scripts/ui/road_card.gd")
var cfg: Dictionary
var n := 0
var fail := 0

func check(ok: bool, words: String) -> void:
	n += 1
	if not ok:
		fail += 1
	print("PASS: " if ok else "FAIL: ", words)

func make(land: int = 7) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(cfg, 11, land)
	sim.raids.enable()
	sim.raids.band_wait = 99999.0
	sim.gear.picking = false
	sim.inventory.storage_capacity += 60000
	for good in ["wood", "scrap", "planks", "metal", "bricks", "tools", "steel", "stone"]:
		sim.inventory.receive_worker(good, 3000)
	for kind in ["wall", "gate", "guard_tower", "trading_post"]:
		sim.settlement.grant_blueprint(kind)
	return sim

## A road that is used, and the points of it.
func open_road(sim) -> String:
	var nb = sim.neighbors
	var cell: Vector2i = sim.settlement.nearest_valid_cell("trading_post", Vector3(6, 0, 6))
	sim.settlement.place("trading_post", cell, false)
	sim.sync_stations()
	for id in nb.order:
		if nb.places.has(id) and nb.is_valley(id):
			sim.settlement.revealed[Valley.section_at(nb.post(id))] = true
			nb._opened[id] = true
	var best := ""
	for id in sim.roads.villages():
		if sim.roads.points(id).size() > (sim.roads.points(best).size() if best != "" else 12):
			best = id
	return best

## A tower standing at this point of the ground, as if it had been built.
func tower_at(sim, p: Vector3) -> Dictionary:
	var c := Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))
	var b := {"kind": "guard_tower", "anchor": c, "level": 1, "base": 1, "cells": [c], "rect": Rect2(Vector2(p.x - 1, p.z - 1), Vector2(2, 2))}
	sim.settlement.buildings.append(b)
	sim.settlement.revision += 1
	return b

func _initialize() -> void:
	cfg = Config.load_data()
	_watch()
	_chased()
	_home()
	_side()
	print("Roads: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func _watch() -> void:
	var sim := make()
	var id := open_road(sim)
	check(id != "", "there is a road to trade on")
	if id == "":
		return
	var way: Array = sim.roads.points(id)
	check(sim.roads.watched(id) == 0.0 and RoadCard.watch(sim.roads.row(id))["text"] == "Watch none of this road", "without towers nobody watches it")
	var before: float = 0.0
	sim.roads._used[id] = sim.roads._now()
	sim.roads.waits[id] = 100.0
	sim.roads._step_wait(id, 10.0)
	check(is_equal_approx(sim.roads.waits[id], 90.0), "raiders come as they always did")
	tower_at(sim, way[way.size() / 2])
	before = sim.roads.watched(id)
	check(before > 0.0 and before < 1.0, "one tower watches a part of it (%.2f)" % before)
	sim.roads.waits[id] = 100.0
	sim.roads._step_wait(id, 10.0)
	check(is_equal_approx(sim.roads.waits[id], 90.0 + 10.0 * before), "raiders come that much less often")
	check(sim.roads.watched(id, [[way[5], 9.0]]) > before and sim.roads.watched(id) == before, "what a tower would add is told without building it")
	var under: Array = sim.roads.watched_points(id)
	var clean := true
	for k in 40:
		sim.roads.came[id] = k
		sim.roads.camps.clear()
		if sim.roads._settle(id):
			var at: Vector3 = sim.roads.camps[id]["center"]
			for i in way.size():
				if under[i] and way[i].distance_to(at) < 0.01:
					clean = false
	check(clean, "no camp where a tower reaches, in 40 tries")
	sim.roads.camps.clear()
	for i in range(0, way.size(), 3):
		tower_at(sim, way[i])
	check(sim.roads.watched(id) == 1.0 and not sim.roads._settle(id), "watched all along: nobody settles there")
	sim.roads.waits[id] = 5.0
	sim.roads._used[id] = sim.roads._now()
	sim.roads._step_wait(id, 1000.0)
	check(sim.roads.waits[id] == 5.0 and sim.roads.camps.is_empty(), "and nobody comes")
	check(sim.roads.kept(id) == 2 and sim.roads.on_road(id).is_empty(), "it counts as kept without a Guard")
	sim.settlement.buildings = sim.settlement.buildings.filter(func(b): return b["kind"] != "guard_tower")
	sim.settlement.revision += 1
	check(sim.roads.watched(id) == 0.0 and sim.roads.kept(id) == 0, "when the towers fall the road is open again")

func _chased() -> void:
	var sim := make()
	var id := open_road(sim)
	sim.hero.teleport(Vector3(0, 0.8, 5))
	if not sim.roads._settle(id):
		check(false, "a camp for the test")
		return
	var camp: Dictionary = sim.roads.camps[id]
	camp["loot"] = {"wood": 7}
	camp["robbed"] = true
	sim.roads._find(id)
	check(sim.roads.closed(id), "raiders close the road")
	var wood: int = sim.inventory.stock_of("wood")
	var coins: int = sim.neighbors.coins
	tower_at(sim, camp["center"] + Vector3(8, 0, 0))
	sim.drain_events()
	for i in 12:
		sim.roads.step(0.1)
		sim.clock.ticks += 1
	var told: Array = sim.drain_events().filter(func(e): return e["type"] == "road_open")
	check(not sim.roads.camps.has(id) and told.size() == 1 and told[0]["tower"], "a tower that reaches them drives them off")
	check(int(told[0]["back"].get("wood", 0)) == 7 and sim.neighbors.coins == coins and sim.inventory.stock_of("wood") >= wood, "what they took comes back, without a bounty")

func _home() -> void:
	var sim := make()
	sim.raids.clock = 2700.0
	sim.raids.danger = 5.0
	sim.raids.count = 3
	sim.raids.side = sim.raids._pick_side()
	var bare: int = sim.home.needs()
	check(bare > 0, "a town without walls needs Guards at home (%d)" % bare)
	for i in bare + 2:
		sim.guards.add("tank" if i % 2 == 0 else "shooter")
	var v: Dictionary = sim.home.view()
	check(v["here"] == bare + 2 and v["spare"] == v["here"] - v["needs"], "those above that are to spare (%s)" % str(v))
	var known := Walls.book(sim.settlement)
	for one in Walls.list(sim.settlement):
		for m in Walls.view(sim, one["way"], one["section"], "guard_tower", known)["missing"]:
			Walls._note(known, m)
			if not m["kind"] in sim.settlement.ON_WALL:
				sim.settlement.place(m["kind"], m["anchor"], false)
	for one in Walls.list(sim.settlement):
		for m in Walls.view(sim, one["way"], one["section"], "guard_tower")["missing"]:
			sim.settlement.place(m["kind"], m["anchor"], false)
	var ring: int = sim.home.needs()
	for b in sim.settlement.buildings:
		if b["kind"] in ["wall", "gate", "guard_tower"]:
			b["level"] = 3
			b["base"] = 3
	sim.settlement.revision += 1
	var strong: int = sim.home.needs()
	check(sim.settlement.buildings.any(func(b): return b["kind"] == "guard_tower") and ring < bare and strong < ring + 1 and strong < bare, "walls with towers set Guards free: %d, %d, %d" % [bare, ring, strong])
	check(RoadCard.home(sim)["text"] != "", "the card tells it: " + str(RoadCard.home(sim)["text"]))
	sim.raids.enabled = false
	check(sim.home.needs() == 0, "without attacks nobody is needed")

func _side() -> void:
	var sim := make()
	var id := open_road(sim)
	var row: Dictionary = sim.roads.row(id)
	check(row["watched"] == 0.0 and not row["short"], "the road knows how much is watched")
	var saved: Dictionary = sim.roads.snapshot()
	check(sim.roads.valid_data(saved, sim.neighbors.places, cfg["content"]["combat"]["enemies"]), "nothing new in the save")
