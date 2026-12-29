extends "res://tests/round2_build_tests.gd"
## Owner, 2026-12-23: defences only at the edge of the land and nothing else there; new land pushes the side out; a
## gate or a tower goes on top of a wall; the land you own is what draws attackers.
const Ledg = preload("res://scripts/core/slice_inventory.gd")
const Borders = preload("res://scripts/sim/sim_borders.gd")

func _run() -> void:
	_edge()
	_on_top()
	_pushed()
	_growth()
	_queue_doors()
	_one_square()
	_on_planned_walls()
	print("Edge, towers on walls, growth: %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

func rich(land: Array = []) -> RawSim:
	return town_with({"wood": 200, "scrap": 200, "planks": 200, "bricks": 100, "metal": 60, "tools": 20, "food": 100}, land)

func _edge() -> void:
	var sim := rich()
	var town = sim.settlement
	var edge := 0
	var inside := 0
	for x in range(8, 16):
		for y in range(8, 17): # nine rows (owner, 2026-12-29)
			var c := Vector2i(x, y)
			if town.is_edge(c):
				edge += 1
				check(not town.preview("shelter", c, false)["ok"], "no Shelter at the edge") if x == 8 else null
			else:
				inside += 1
				check(town.preview("wall", c, false)["reason"] in [town.EDGE_ONLY], "no wall inside") if x == 12 and y == 9 else null
	check(edge == 30 and inside == 42, "the outer ring is kept (%d, %d)" % [edge, inside])
	var spots := {}
	for kind in ["shelter", "sawmill", "depot", "house", "well"]:
		spots[kind] = 0
		for x in range(8, 16):
			for y in range(8, 17): # nine rows (owner, 2026-12-29)
				spots[kind] += 1 if town.preview(kind, Vector2i(x, y), false)["ok"] or town.preview(kind, Vector2i(x, y), true)["ok"] else 0
	print("  places on the first land: ", spots)
	var stood: Array = []
	for kind in ["sawmill", "shelter", "kiln", "well", "quarry", "shelter", "depot"]:
		var cell: Vector2i = town.nearest_valid_cell(kind, Vector3(0, 0, 4))
		if cell.x >= 0 and town.place(kind, cell, false):
			stood.append(kind)
	print("  fits on the first land: ", stood)
	check(stood.size() >= 4, "the first buildings fit inside the ring (%d)" % stood.size())

func _on_top() -> void:
	var sim := rich()
	var town = sim.settlement
	side(sim, Vector2i.UP)
	finish_all(sim)
	print("  north: ", town.buildings.map(func(b): return [b["kind"], b["anchor"]]))
	var at := Vector2i(11, 8)
	var wall: Dictionary = town.buildings[town.building_at_anchor(at)]
	check(wall["kind"] == "wall", "fixture: a wall")
	var strong: float = sim.combat.building_most(wall)
	var gates: int = town.building_count("gate")
	check(sim.apply({"cmd": "strategy", "action": "place", "id": "guard_tower", "cell": at, "rotated": false})["ok"], "a tower may go on a wall")
	check(town.building_at_anchor(at) >= 0 and town.occupied[at] == "wall", "the wall stands while it is built")
	var kept = saved(town)
	check(kept != null and kept.sites.size() == town.sites.size(), "saved half way")
	check(not town.preview("fire_tower", at, false)["ok"], "one piece at a time")
	finish_all(sim)
	var both: Dictionary = town.buildings[town.building_at_anchor(at)]
	check(both["kind"] == "guard_tower" and both["base"] == 1 and town.occupied[at] == "guard_tower", "it is a tower on its wall")
	check(sim.combat.building_most(both) > strong + 300.0, "wall and tower hold together (%.0f)" % sim.combat.building_most(both))
	kept = saved(town)
	check(kept != null and kept.buildings[kept.building_at_anchor(at)].get("base", 0) == 1, "and is saved so")
	check(sim.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": at})["ok"], "it is raised as one piece")
	finish_all(sim)
	check(both["level"] == 2 and both["base"] == 2, "wall and tower together")
	town.buildings[town.building_at_anchor(at)]["level"] = 1
	both["base"] = 1
	check(sim.apply({"cmd": "strategy", "action": "place", "id": "gate", "cell": Vector2i(9, 8), "rotated": false})["ok"], "a gate may go on a wall")
	finish_all(sim)
	check(town.building_count("gate") == gates + 1 and not town.path(town.HQ, town.cell_center(Vector2i(9, 8)), town.nav).is_empty(), "people walk through it")
	check(town.demolition_preview(at)["refund"].get("planks", 0) == 4, "taken down it gives half of both back")
	# Without goods it waits as a plan on top of the wall, and the wall is still a wall.
	for good in ["planks"]:
		sim.inventory.transact({good: sim.inventory.available(good)}, {})
	var free := Vector2i(15, 8)
	check(sim.apply({"cmd": "strategy", "action": "place", "id": "guard_tower", "cell": free, "rotated": false})["ok"] and town.plans.size() == 1, "it waits for its goods")
	check(town.cancel_plan(town.plans[0]["id"]) and town.occupied[free] == "wall", "taken back, the wall is as it was")

func saved(town):
	var copy = Town.new(Ledg.new(20, 900, {}), town.cfg, town.land)
	copy.blueprints = town.blueprints.duplicate()
	var rows: Array = town.buildings.map(func(b): return b.duplicate())
	var sites: Array = town.sites.map(func(s): return s.duplicate())
	return copy if copy.restore_layout(town.owned.keys(), rows, sites) else null

func _pushed() -> void:
	var sim := rich()
	var town = sim.settlement
	for way in Walls.SIDES.values():
		side(sim, way)
		finish_all(sim)
	sim.inventory.transact({}, {"planks": 60})
	sim.apply({"cmd": "strategy", "action": "place", "id": "guard_tower", "cell": Vector2i(15, 9), "rotated": false})
	finish_all(sim)
	town.owned[Vector2i(2, 1)] = true
	town.revision += 1
	Borders.push(sim, Vector2i(2, 1))
	var missing := {}
	for name in Walls.SIDES:
		missing[name] = Walls.view(sim, Walls.SIDES[name])["missing"].size()
	check(missing["west"] == 0 and missing["north"] == 8 and missing["south"] == 8 and missing["east"] == 2, "only the two new sides are open, with their corners (%s)" % str(missing))
	var tower: Array = town.buildings.filter(func(b): return b["kind"] == "guard_tower")
	check(tower.size() == 1 and tower[0]["anchor"] == Vector2i(23, 9) and tower[0].get("base", 0) == 1, "the tower went along on its wall")
	check(town.preview("shelter", Vector2i(15, 10), false)["ok"] or town.preview("shelter", Vector2i(15, 10), true)["ok"] or town.preview("well", Vector2i(15, 10), false)["ok"], "where the wall was one can build")
	for name in ["north", "south"]:
		sim.inventory.transact({}, {"planks": 60})
		side(sim, Walls.SIDES[name])
		finish_all(sim)
	check(Walls.SIDES.values().all(func(way): return Walls.view(sim, way)["missing"].is_empty()), "two sides more and it is closed again")

func _growth() -> void:
	var sim := rich()
	sim.raids.enable()
	sim.raids.clock = 1200.0
	var small: float = sim.raids.drawn_at(1500.0)
	for s in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2), Vector2i(0, 0), Vector2i(2, 2)]:
		sim.settlement.owned[s] = true
	var large: float = sim.raids.drawn_at(1500.0)
	for s in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0)]:
		sim.raids.town_grew(s)
	var fast: float = sim.raids.drawn_at(1260.0)
	var slow: float = sim.raids.drawn_at(1700.0)
	print("  drawn at 25 min: one land %.1f, seven %.1f; right after three claims %.1f, later %.1f" % [small, large, fast, slow])
	check(large > small * 1.8 and fast > slow + 3.0, "land draws them, new land most")
	check(sim.raids.band_wait <= 30.0 and sim.raids.band_side == "north" and sim.raids._band_party()[0][0] == "north", "a group comes for the new land")
	check(sim.raids.valid_data(sim.raids.snapshot(), sim.raids.cfg), "saved")

func _queue_doors() -> void:
	# What waits for its goods keeps its place: a neighbour's door never opens onto it.
	var sim := town_with({"wood": 0})
	var town = sim.settlement
	var cell: Vector2i = town.nearest_valid_cell("depot", town.HQ)
	sim.apply({"cmd": "strategy", "action": "place", "id": "depot", "cell": cell, "rotated": false})
	check(town.plans.size() == 1, "fixture: the Depot waits")
	sim.inventory.receive_worker("wood", 60, "hq")
	for i in 3:
		var beside: Vector2i = town.nearest_valid_cell("shelter", town.cell_center(cell))
		town.place("shelter", beside, false)
	sim.inventory.receive_worker("wood", 60, "hq")
	sim.inventory.receive_worker("scrap", 60, "hq")
	check(town.start_next_plan([]) != "", "it is built when they are there (%s)" % town.last_result)

func _one_square() -> void:
	# Owner, 2026-12-23: "i would rather pick a specific side of the square not the entire north".
	var sim := rich([Vector2i(2, 1), Vector2i(0, 1)])
	var town = sim.settlement
	var ids: Array = Walls.list(town).map(func(one): return one["id"])
	check(ids.size() == 8 and ids.has("2_1_north") and not ids.has("1_1_east"), "three squares in a row have eight open sides (%s)" % str(ids))
	check(Walls.states(town).values().all(func(state): return state == ""), "all of them are open")
	var done: Dictionary = sim.apply({"cmd": "strategy", "action": "wall_side", "id": "2_1_north", "cell": Vector2i.UP})
	var at: Array = (town.sites + town.plans).map(func(p): return p["anchor"])
	check(done["ok"] and at.size() == 8 and at.all(func(c): return c.y == 8 and c.x >= 16 and c.x < 24), "only that side of that square is built")
	check((town.sites + town.plans).filter(func(p): return p["kind"] == "gate").size() == 1 and Walls.states(town)["2_1_north"] == "waits" and Walls.states(town)["1_1_north"] == "", "with a gate, and the next square is still open")
	sim.apply({"cmd": "strategy", "action": "wall_side", "id": "1_1_north", "cell": Vector2i.UP})
	check((town.sites + town.plans).filter(func(p): return p["kind"] == "gate").size() == 1, "the next one along the same way needs no second gate")
	for i in 6:
		finish_all(sim)
		while not town.start_next_plan([]).is_empty():
			pass
		sim.sync_sites()
	check(Walls.states(town)["2_1_north"] == "stands" and Walls.states(town)["0_1_north"] == "", "it stands")
	sim.apply({"cmd": "strategy", "action": "raise_side", "id": "2_1_north", "cell": Vector2i.UP})
	check(town.sites.size() == 8 and town.sites.all(func(site): return site["anchor"].x >= 16), "and is raised by itself")

func _on_planned_walls() -> void:
	# "gates and other items can stand alone or merge with the wall if a wall exist or would exist".
	var sim := rich()
	var town = sim.settlement
	for row in [["gate", Vector2i(9, 8)], ["guard_tower", Vector2i(8, 11)], ["fire_tower", Vector2i(12, 16)], ["cannon_tower", Vector2i(15, 10)]]:
		check(sim.apply({"cmd": "strategy", "action": "place", "id": row[0], "cell": row[1], "rotated": false})["ok"], "%s stands alone at the edge" % row[0])
	finish_all(sim)
	check(town.buildings.size() == 4, "all four are built (%s)" % str(town.buildings.map(func(b): return b["kind"])))
	sim = town_with({"wood": 100, "scrap": 60, "planks": 14})
	town = sim.settlement
	side(sim, Vector2i.UP)
	var building: Vector2i = town.sites.filter(func(s): return s["kind"] == "wall")[0]["anchor"]
	var planned: Vector2i = town.plans.filter(func(p): return p["kind"] == "wall")[0]["anchor"]
	check(sim.apply({"cmd": "strategy", "action": "place", "id": "guard_tower", "cell": building, "rotated": false})["ok"], "a tower on a wall that is being built")
	check(sim.apply({"cmd": "strategy", "action": "place", "id": "gate", "cell": planned, "rotated": false})["ok"], "a gate on a wall that is only planned")
	check(not sim.apply({"cmd": "strategy", "action": "place", "id": "gate", "cell": building, "rotated": false})["ok"], "one piece on each")
	var copy = Town.new(Ledg.new(20, 900, {}), town.cfg, town.land)
	copy.blueprints = town.blueprints.duplicate()
	check(copy.restore_layout(town.owned.keys(), town.buildings.duplicate(true), town.sites.duplicate(true)) and copy.restore_plans(town.plans_snapshot()) and copy.plans.size() == town.plans.size(), "saved while both wait")
	sim.inventory.receive_worker("planks", 200, "hq")
	sim.inventory.receive_worker("scrap", 100, "hq")
	for i in 8:
		while not town.start_next_plan([]).is_empty():
			pass
		sim.sync_sites()
		finish_all(sim)
	var tower: Dictionary = town.buildings[town.building_at_anchor(building)]
	var gate: Dictionary = town.buildings[town.building_at_anchor(planned)]
	check(tower["kind"] == "guard_tower" and tower.get("base", 0) == 1 and gate["kind"] == "gate" and gate.get("base", 0) == 1, "each came on top of its wall (%s %s)" % [str(tower["kind"]), str(gate["kind"])])
	check(town.plans.is_empty() and town.sites.is_empty() and town.buildings.size() == 8 and town.occupied[building] == "guard_tower", "one piece per place, nothing is left waiting")
	# Taken back: the wall first, then what waited stands alone; the place is free in the end.
	sim = town_with({"wood": 100, "scrap": 60, "planks": 14})
	town = sim.settlement
	side(sim, Vector2i.UP)
	planned = town.plans.filter(func(p): return p["kind"] == "wall")[0]["anchor"]
	sim.apply({"cmd": "strategy", "action": "place", "id": "gate", "cell": planned, "rotated": false})
	for kind in ["wall", "gate"]:
		check(town.occupied.get(planned, "") == "plan", "the place is still taken")
		town.cancel_plan(town.plans.filter(func(p): return p["kind"] == kind and p["anchor"] == planned)[0]["id"])
	check(not town.occupied.has(planned), "then it is free")
	# The land grows while a tower waits on a wall: both go along.
	sim.apply({"cmd": "strategy", "action": "place", "id": "wall", "cell": planned, "rotated": false})
	sim.inventory.transact({"planks": sim.inventory.available("planks")}, {})
	sim.apply({"cmd": "strategy", "action": "place", "id": "guard_tower", "cell": planned, "rotated": false})
	town.owned[Vector2i(1, 0)] = true
	town.revision += 1
	Borders.push(sim, Vector2i(1, 0))
	var there: Array = (town.plans + town.sites).filter(func(p): return p["anchor"] == planned + Vector2i.UP * 9).map(func(p): return p["kind"])
	there.sort()
	check(there == ["guard_tower", "wall"], "both moved out with the land (%s)" % str(there))
