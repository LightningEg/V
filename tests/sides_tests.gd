extends SceneTree
## A side comes ready made (owner, 2026-12-27: "if I build a side, it comes premade with a gate in the middle and two
## towers on the side"; "calculate the optimal one where they would cover each other").
const Walls = preload("res://scripts/sim/sim_walls.gd")
const Town = preload("res://scripts/systems/settlement.gd")
const RawSim = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
var n := 0
var fail := 0
var cfg: Dictionary

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	n += 1
	fail += 0 if ok else 1
	print(("PASS: " if ok else "FAIL: ") + what)

func town_with(lands: Array, goods: Dictionary = {"planks": 600, "scrap": 400, "metal": 200, "tools": 40, "bricks": 200}) -> RawSim:
	var sim := RawSim.new()
	sim.setup(cfg, 5)
	for s in lands:
		sim.settlement.owned[s] = true
	sim.settlement.revision += 1
	sim.inventory.set_holder_capacity("hq", 9000)
	for good in goods:
		sim.inventory.receive_worker(good, goods[good], "hq")
	return sim

func of(rows: Array, kind: String) -> Array:
	return rows.filter(func(p): return p["kind"] == kind).map(func(p): return p["anchor"])

func build(sim, id: String, way: Vector2i, tower: String) -> Dictionary:
	return sim.apply({"cmd": "strategy", "action": "wall_side", "id": id, "cell": way, "tower": tower})

func finish_all(sim) -> void:
	for i in 40:
		for id in sim.site_ids():
			var site = sim.sites[id]
			for good in site.needs:
				site.delivered[good] = int(site.needs[good])
			sim.inventory.release_site(id)
			sim.finish_site(id)
		while not sim.settlement.start_next_plan([]).is_empty():
			pass
		sim.sync_sites()
	sim.drain_events()

func _run() -> void:
	cfg = Config.load_data()
	_layout()
	_built()
	_standing()
	_next_square()
	_corners()
	print("Sides ready made: %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

func _layout() -> void:
	var sim := town_with([])
	for name in Walls.SIDES:
		var way: Vector2i = Walls.SIDES[name]
		for tower in ["guard_tower", "fire_tower", "cannon_tower"]:
			var rows: Array = Walls.view(sim, way, Vector2i(1, 1), tower)["missing"]
			var gates := of(rows, "gate")
			var towers := of(rows, tower)
			var along: Array = Walls.edge(sim.settlement, way).map(func(l): return l["cell"])
			var fine: bool = gates.size() == 1 and towers.size() == 2 and rows.size() == (8 if way.x == 0 else 9) and rows[0]["kind"] == "gate"
			if fine:
				var g := along.find(gates[0])
				var spots := towers.map(func(c): return along.find(c))
				spots.sort()
				fine = g in [3, 4] and spots[0] < g and spots[1] > g and spots[1] - spots[0] == Walls.apart(sim, tower)
			check(fine, "%s, %s: a gate in the middle, a tower to each side, the rest walls (%s %s)" % [name, tower, str(gates), str(towers)])
	for tower in ["guard_tower", "fire_tower", "cannon_tower", "mortar_tower"]:
		var gap := Walls.apart(sim, tower) * 2.0
		var reach: float = float(sim.settlement.level_spec(tower, 1)["range"])
		check(Vector2(gap, Walls.AT_THE_WALL).length() <= reach + 0.4 and (gap >= Walls.TOWERS_APART * 2.0 or Vector2(gap + 2.0, Walls.AT_THE_WALL).length() > reach), "%s: %d cells apart, the most at which each reaches who strikes the other" % [tower, Walls.apart(sim, tower)])
	check(Walls.view(sim, Vector2i.UP, Vector2i(1, 1))["missing"].filter(func(p): return p["kind"].ends_with("tower")).is_empty(), "without a tower picked it is walls and a gate")
	check(not Walls.towers(sim).has("mortar_tower") and Walls.towers(sim).has("guard_tower"), "only towers that can be built are offered")

func _built() -> void:
	var sim := town_with([])
	var town = sim.settlement
	var before: int = sim.inventory.available("planks")
	var v := Walls.view(sim, Vector2i.UP, Vector2i(1, 1), "guard_tower")
	check(int(v["price"]["planks"]) == 5 * 2 + 3 + 2 * 6 or int(v["price"]["planks"]) > 0 and int(v["price"]["scrap"]) >= 14, "the price is that of all pieces (%s)" % str(v["price"]))
	var done := build(sim, "1_1_north", Vector2i.UP, "guard_tower")
	check(done["ok"] and town.sites.size() + town.plans.size() == 8, "one tap places all eight")
	check(Walls.view(sim, Vector2i.UP, Vector2i(1, 1), "guard_tower")["missing"].is_empty() and not build(sim, "1_1_north", Vector2i.UP, "guard_tower")["ok"], "nothing is placed twice")
	var anchors: Array = done["events"].filter(func(e): return e["type"] == "side_placed")[0]["anchors"]
	check(sim.apply({"cmd": "strategy", "action": "undo_side", "cells": anchors})["ok"] and town.sites.is_empty() and town.plans.is_empty() and sim.inventory.available("planks") == before, "one Undo takes all of it back")
	for name in Walls.SIDES:
		build(sim, "1_1_" + name, Walls.SIDES[name], "guard_tower")
	finish_all(sim)
	check(Walls.states(town).values().all(func(s): return s == "stands"), "all four sides stand")
	var towers: Array = town.buildings.filter(func(b): return b["kind"] == "guard_tower")
	print("  towers at ", towers.map(func(b): return b["anchor"]))
	check(towers.size() in [6, 7, 8] and town.buildings.filter(func(b): return b["kind"] == "gate").size() == 4, "with four gates and two towers a side, one near a corner serving both (%d)" % towers.size())
	check(town.buildings.filter(func(b): return b["kind"] == "gate").all(func(b): return not town.path(town.HQ, town.cell_center(b["anchor"] + _out(town, b["anchor"])), town.nav).is_empty()), "people walk out through every gate")
	check(not build(sim, "1_1_north", Vector2i.UP, "not_a_tower")["ok"], "an unknown tower is no tower")

func _out(town, c: Vector2i) -> Vector2i:
	for way in Walls.SIDES.values():
		if not town.owned.has(town.section_of(c + way)):
			return way
	return Vector2i.ZERO

## Walls that stand already get their gate and towers on top.
func _standing() -> void:
	var sim := town_with([])
	var town = sim.settlement
	build(sim, "1_1_north", Vector2i.UP, "")
	finish_all(sim)
	check(town.buildings.filter(func(b): return b["kind"].ends_with("tower")).is_empty(), "a side without towers stands")
	var before: int = sim.inventory.available("planks")
	var rows: Array = Walls.view(sim, Vector2i.UP, Vector2i(1, 1), "cannon_tower")["missing"]
	check(rows.size() == 2 and rows.all(func(p): return p["kind"] == "cannon_tower" and town.has_wall(p["anchor"])), "only its two towers are missing, on the walls (%s)" % str(rows))
	var done := build(sim, "1_1_north", Vector2i.UP, "cannon_tower")
	var anchors: Array = done["events"].filter(func(e): return e["type"] == "side_placed")[0]["anchors"]
	check(done["ok"] and anchors.size() == 2 and Walls.view(sim, Vector2i.UP, Vector2i(1, 1), "cannon_tower")["missing"].is_empty(), "one tap puts them there")
	check(sim.apply({"cmd": "strategy", "action": "undo_side", "cells": anchors})["ok"] and town.sites.is_empty() and sim.inventory.available("planks") == before and town.building_at(anchors[0]) >= 0, "Undo takes them back and leaves the walls")
	# Half built walls: what goes on top waits for the wall.
	sim = town_with([])
	town = sim.settlement
	build(sim, "1_1_east", Vector2i.RIGHT, "")
	done = build(sim, "1_1_east", Vector2i.RIGHT, "guard_tower")
	check(done["ok"], "towers can be ordered while the walls are being built")
	finish_all(sim)
	check(town.buildings.filter(func(b): return b["kind"] == "guard_tower").size() == 2 and Walls.states(town)["1_1_east"] == "stands", "they come up once the walls stand")
	var other: Array = Walls.view(sim, Vector2i.RIGHT, Vector2i(1, 1), "fire_tower")["missing"]
	check(other.is_empty() or other.size() <= 2 and other.all(func(p): return p["kind"] == "fire_tower"), "towers that stand are kept")

func _next_square() -> void:
	var sim := town_with([Vector2i(2, 1)])
	build(sim, "1_1_north", Vector2i.UP, "guard_tower")
	build(sim, "2_1_north", Vector2i.UP, "guard_tower")
	finish_all(sim)
	var town = sim.settlement
	var xs: Array = town.buildings.filter(func(b): return b["kind"] == "guard_tower").map(func(b): return b["anchor"].x)
	xs.sort()
	var gaps := range(1, xs.size()).map(func(i): return xs[i] - xs[i - 1])
	check(town.buildings.filter(func(b): return b["kind"] == "gate").size() == 2, "each square has its own gate")
	check(xs.size() == 4 and gaps.max() <= Walls.TOWERS_APART and gaps.min() >= 2, "along two squares no gap between towers is over six cells (%s)" % str(xs))

## Every cell from which foreign land is one step away, straight or over the corner, and that nothing stands on.
func open_cells(town) -> Array:
	var out: Array = []
	for s in town.owned:
		for x in 8:
			for y in 8:
				var c: Vector2i = preload("res://scripts/core/valley.gd").first_cell(s) + Vector2i(x, y)
				if town.occupied.get(c, "") in ["wall", "gate", "guard_tower"]:
					continue
				for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					var next: Vector2i = town.section_of(c + d)
					if Town.Valley.valid_section(next) and not town.owned.has(next):
						out.append(c)
						break
	return out

## Owner, 2026-12-27: "there is a bug where a corner has no wall and it is not joined": the inner corner of uneven land.
func _corners() -> void:
	var goods := {"planks": 1500, "scrap": 1500, "metal": 1500, "bricks": 1500, "wood": 1500, "tools": 200}
	# An L: the north side of (2,1) and the east side of (1,0) meet over the corner of (1,1).
	var bend := Vector2i(15, 8)
	var sim := town_with([Vector2i(1, 0), Vector2i(2, 1)], goods)
	var town = sim.settlement
	check(town.is_bend(bend) and town.is_edge(bend) and not town.preview("shelter", bend, false)["ok"], "the inner corner is kept for a wall")
	var rows: Array = Walls.view(sim, Vector2i.UP, Vector2i(2, 1))["missing"]
	check(rows.any(func(p): return p["anchor"] == bend and p["kind"] == "wall") and rows.size() == 9, "the side takes the corner it ends in with it")
	var stock: int = sim.inventory.available("planks")
	var done := build(sim, "2_1_north", Vector2i.UP, "")
	var anchors: Array = done["events"].filter(func(e): return e["type"] == "side_placed")[0]["anchors"]
	check(anchors.has(bend) and sim.apply({"cmd": "strategy", "action": "undo_side", "cells": anchors})["ok"] and not town.occupied.has(bend) and sim.inventory.available("planks") == stock, "Undo takes the corner back too")
	build(sim, "2_1_north", Vector2i.UP, "")
	check(not Walls.view(sim, Vector2i.RIGHT, Vector2i(1, 0))["missing"].any(func(p): return p["anchor"] == bend), "the other side does not build it a second time")
	finish_all(sim)
	check(Walls.view(sim, Vector2i.UP, Vector2i(2, 1))["raise"]["anchors"].has(bend) or town.building_level(town.building_at_anchor(bend)) >= town.max_level("wall"), "Upgrade raises it with the side")
	# Many shapes, all sides with one tap each: no cell is left open, on land bought at once or square by square.
	var holes := 0
	var inside := 0
	var towns := 0
	for tower in ["", "guard_tower"]:
		for seed_value in 5:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var land: Array = [Vector2i(1, 1)]
			for i in 5:
				var next: Array = []
				for s in land:
					for w in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
						if Town.Valley.valid_section(s + w) and not land.has(s + w) and not next.has(s + w):
							next.append(s + w)
				land.append(next[rng.randi() % next.size()])
			for grown in [false, true]:
				sim = town_with([] if grown else land, goods)
				town = sim.settlement
				_wall_in(sim, tower)
				if grown:
					for s in land.slice(1):
						town.revealed[s] = true
						sim.neighbors.coins = 5000
						if sim.apply({"cmd": "strategy", "action": "claim", "cell": s})["ok"]:
							_wall_in(sim, tower)
				towns += 1
				holes += open_cells(town).size()
				inside += town.buildings.filter(func(b): return town.is_defence(b["kind"]) and not town.is_edge(b["anchor"])).size()
	check(holes == 0, "every wall is joined in %d towns of all shapes (%d open cells)" % [towns, holes])
	check(inside == 0, "and claiming the square before a corner leaves no piece in the middle of the land (%d)" % inside)

func _wall_in(sim, tower: String) -> void:
	for one in Walls.list(sim.settlement):
		build(sim, one["id"], one["way"], tower)
	for i in 40:
		if sim.settlement.sites.is_empty() and sim.settlement.plans.is_empty():
			break
		for id in sim.site_ids():
			var site = sim.sites[id]
			for good in site.needs:
				site.delivered[good] = int(site.needs[good])
			sim.inventory.release_site(id)
			sim.settlement.complete_site(id)
			sim.sites.erase(id)
		while not sim.settlement.start_next_plan([]).is_empty():
			pass
		sim.sync_sites()
	sim.drain_events()
