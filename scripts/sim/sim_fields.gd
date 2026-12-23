extends RefCounted
const Valley = preload("res://scripts/core/valley.gd")
## Resource nodes (Phase 3, replaces the WO-06 cluster pools): every tree, scrap pile and berry
## bush on the map is its own node with a few units. Gatherers (people and the hero) walk to a
## node, take its units and move on to the next one. What is used up is gone (owner, 2026-12-23: "let things grow
## randomly if the block is empty"): some days later a new one grows on a random empty cell of the same land; where
## everything is built over nothing grows. Home scrap turns up each day in the scrap regions (capped). Everything
## changes on the sim tick and the day tick only (no offline growth). A building may stand where something grows:
## it goes, and grows again elsewhere (clear_built).
## The node list is generated from the sim seed (same seed, same map) and saved.
## Data: balance.json `gather.nodes`.
const Rules = preload("res://scripts/core/slice_rules.gd")
## The old practice yard (Stage 2: the arena is gone) stays clear of nodes so the seeded layout is unchanged.
const OLD_YARD_CENTER := Vector3(10, 0, -11)
const OLD_YARD_HALF := Vector2(4, 3)
const KINDS := ["wood", "scrap", "food"]
## Nodes per section and kind come from the land of this run (sim_land.mix). Owner, 2026-12-08: each resource lives
## in its own region so a production chain can be built next to it; open sections stay building land.
## Where new trees sprout and new scrap piles turn up (the forest and the scrap regions).
## Of land 0; other lands: sim_land.home_sections.
const REGIONS_OF := {"wood": [Vector2i(0, 0), Vector2i(0, 1)], "scrap": [Vector2i(2, 1), Vector2i(2, 2)], "food": [Vector2i(0, 2)]}
## The nine starting spots of older runs, which grew back in place: gone (owner, 2026-12-23), also from a loaded game.
const OLD_STARTS := ["wood_0", "wood_1", "wood_2", "scrap_0", "scrap_1", "scrap_2", "food_0", "food_1", "food_2"]
## Phase A: valley nodes have ids "<kind>_v<n>"; scrap grows back there after this many days.
const VALLEY_SCRAP_DAYS := 2
const QUARTERS := 4
## The hero's parking corner in tests and the old town corner: no valley node within this distance.
const PARKING := Vector3(-23.4, 0, -23.4)
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## id -> {kind, point: Vector3, units, max, regrow (days until it grows back, -1 = not waiting)}
var nodes: Dictionary = {}
## Stable iteration order (insertion order).
var order: Array = []
## worker id -> node id it is walking to or gathering at (one gatherer per node where possible).
var claims: Dictionary = {}
## Counter for ids of scrap piles that turned up later.
var spawned := 0
## Trees of an older save waiting to sprout somewhere in the home forests: days left for each.
var replant: Array = []
## What was used up and grows again on an empty cell of its land: [kind, section x, section y, quarters of a day left].
var wild: Array = []
## Counter for ids of trees that sprouted later.
var planted := 0
## Bumped on every visible change (units hit 0, regrowth, a new pile): views redraw on change.
var revision := 0

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["gather"]["nodes"]

func register(id: String, kind: String, point: Vector3) -> void:
	if nodes.has(id) or not kind in KINDS:
		return
	var amount := int(cfg[kind]["units"])
	nodes[id] = {"kind": kind, "point": point, "units": amount, "max": amount, "regrow": -1}
	order.append(id)
	_sync_blocking()

## Scatter the map's nodes from the seed (called once by SimWorld.setup).
func generate(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "nodes"])
	var land = sim.settlement.land
	var sections: Array = Valley.all_sections().filter(func(s): return Valley.is_home(s))
	sections.sort()
	var index := 0
	for section in sections:
		for kind in KINDS:
			for i in range(int(land.mix(section).get(kind, 0))):
				var cell := _free_cell(rng, [section], kind)
				if cell.x < 0:
					continue
				var id := "%s_n%d" % [kind, index]
				index += 1
				var point := _point_in(cell, rng)
				register(id, kind, point)
				sim.add_resource_node(id, kind, point)
	# A few of each beside HQ, wherever they fell: something is in reach whatever land lies there.
	for kind in KINDS:
		for i in range(int(cfg[kind].get("beside", 0))):
			var cell := _free_cell(rng, land.BESIDE_HQ, kind)
			if cell.x >= 0:
				_grow("%s_n%d" % [kind, index], kind, _point_in(cell, rng))
				index += 1
	revision += 1
	generate_valley(seed_value)

## Phase A: resource nodes in the 27 outer sections, by section type (Valley.MIX). A separate
## seeded stream, so the home town's nodes are exactly what they were before the valley.
func generate_valley(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "valley"])
	var index := 0
	for section in Valley.all_sections():
		if Valley.is_home(section):
			continue
		var mix: Dictionary = sim.settlement.land.mix(section)
		for kind in KINDS:
			for i in range(int(mix.get(kind, 0))):
				var cell := _free_cell(rng, [section], kind)
				if cell.x < Valley.CELL_MIN:
					continue
				var id := "%s_v%d" % [kind, index]
				index += 1
				var point := _point_in(cell, rng)
				register(id, kind, point)
				sim.add_resource_node(id, kind, point)
	revision += 1

func _grow(id: String, kind: String, point: Vector3) -> void:
	register(id, kind, point)
	sim.add_resource_node(id, kind, point)

static func is_valley_node(id: String) -> bool:
	return id.contains("_v")
## A random buildable-looking, walkable, unused cell in one of the sections (or (-1,-1)).
func _free_cell(rng: RandomNumberGenerator, sections: Array, kind: String = "") -> Vector2i:
	var town = sim.settlement
	var used := {}
	for id in order:
		if int(nodes[id]["units"]) > 0 or int(nodes[id]["regrow"]) >= 0:
			used[town.cell_at(nodes[id]["point"])] = true
	for attempt in range(40):
		var section: Vector2i = sections[rng.randi_range(0, sections.size() - 1)]
		# Berry bushes on farmland keep to the half away from town (sim_land.bush_area).
		var area: Rect2i = town.land.bush_area(section, town.SECTION) if kind == "food" else Rect2i(0, 0, town.SECTION, town.SECTION)
		var cell := Vector2i(section.x * town.SECTION + rng.randi_range(area.position.x, area.end.x - 1), section.y * town.SECTION + rng.randi_range(area.position.y, area.end.y - 1))
		# The old town's outer ring stays clear (the home map is unchanged since Phase 3), and so
		# does the valley's ring along its boundary wall and the area around the parking corner.
		if Valley.is_home(section) and (cell.x == 0 or cell.y == 0 or cell.x == town.GRID - 1 or cell.y == town.GRID - 1):
			continue
		if cell.x <= Valley.CELL_MIN or cell.y <= Valley.CELL_MIN or cell.x >= Valley.CELL_MAX or cell.y >= Valley.CELL_MAX:
			continue
		if not Valley.is_home(section) and Rules.planar_delta(town.cell_center(cell), PARKING).length() < 6.0:
			continue
		if used.has(cell) or town.reserved.has(cell) or town.occupied.has(cell) or _site_cell(cell) or town.paved.has(cell) or town.land.covers(cell):
			continue
		var center: Vector3 = town.cell_center(cell)
		if (center - town.HQ).length() < 6.0:
			continue
		if absf(center.x - OLD_YARD_CENTER.x) <= OLD_YARD_HALF.x + 2.5 and absf(center.z - OLD_YARD_CENTER.z) <= OLD_YARD_HALF.y + 2.5:
			continue
		var near_site := false
		for p in town.opportunity_points:
			if Rules.planar_delta(center, p).length() < 2.5:
				near_site = true
		if near_site or town.nav == null or town.nav.is_point_solid(town.nav_id(center)):
			continue
		return cell
	return Vector2i(-1, -1)

func _site_cell(cell: Vector2i) -> bool:
	for site in sim.settlement.sites:
		if site["cells"].has(cell):
			return true
	return false

func _point_in(cell: Vector2i, rng: RandomNumberGenerator) -> Vector3:
	var center: Vector3 = sim.settlement.cell_center(cell)
	return Vector3(snappedf(center.x + rng.randf_range(-0.35, 0.35), 0.01), 0.0, snappedf(center.z + rng.randf_range(-0.35, 0.35), 0.01))

# --- queries ------------------------------------------------------------------------
func units_of(id: String) -> int:
	return int(nodes[id]["units"]) if nodes.has(id) else 0

## A node a gatherer may walk to (M1-05): it holds something and, in the valley, lies in owned land
## with no uncleared nest nearby. Valley nodes outside owned land are never chosen.
func gatherable(id: String) -> bool:
	if not nodes.has(id) or int(nodes[id]["units"]) <= 0:
		return false
	var node: Dictionary = nodes[id]
	if is_valley_node(id):
		if not sim.settlement.owned.has(Valley.section_at(node["point"])):
			return false
		if sim.nests.danger_at(node["point"], 3.0) != "":
			return false
	return true

func has_gatherable(kind: String, center: Vector3 = Vector3.INF, radius: float = INF) -> bool:
	for id in order:
		if nodes[id]["kind"] == kind and gatherable(id) and _in_reach(id, center, radius):
			return true
	return false

## Inside a Camp's ring (center, radius); everything is inside when no ring is given.
func _in_reach(id: String, center: Vector3, radius: float) -> bool:
	return radius == INF or Rules.planar_delta(center, nodes[id]["point"]).length() <= radius

## Live nodes inside a ring, by what they look like: trees (wood), bushes (food), piles (scrap).
func contents_in_reach(center: Vector3, radius: float) -> Dictionary:
	var counts := {"trees": 0, "bushes": 0, "piles": 0}
	for id in order:
		if not gatherable(id) or not _in_reach(id, center, radius):
			continue
		var key: String = {"wood": "trees", "food": "bushes", "scrap": "piles"}.get(str(nodes[id]["kind"]), "")
		if key != "":
			counts[key] = int(counts[key]) + 1
	return counts

## Compare all raw goods in one pass. A farther node cannot improve its
## kind's distance, so skip ownership and danger checks for that node.
func nearest_by_kind(from: Vector3, center: Vector3 = Vector3.INF, radius: float = INF) -> Dictionary:
	var distances := {}
	for id in order:
		var node: Dictionary = nodes[id]
		if int(node.units) <= 0:
			continue
		var distance := Rules.planar_delta(from, node.point).length()
		if distance >= float(distances.get(node.kind, INF)):
			continue
		if _in_reach(id, center, radius) and gatherable(id):
			distances[node.kind] = distance
	return distances

## Distance to the nearest gatherable node of a kind (INF when there is none).
func nearest_gatherable_distance(kind: String, from: Vector3, center: Vector3 = Vector3.INF, radius: float = INF) -> float:
	var best := INF
	for id in order:
		if nodes[id]["kind"] == kind and gatherable(id) and _in_reach(id, center, radius):
			best = minf(best, Rules.planar_delta(from, nodes[id]["point"]).length())
	return best

func has_any(kind: String) -> bool:
	for id in order:
		if nodes[id]["kind"] == kind and int(nodes[id]["units"]) > 0:
			return true
	return false

## Live nodes of a kind (home_only: the town's nodes, without the valley's; the scrap cap counts those).
func live_count(kind: String, home_only: bool = false) -> int:
	var count := 0
	for id in order:
		if home_only and is_valley_node(str(id)):
			continue
		if nodes[id]["kind"] == kind and int(nodes[id]["units"]) > 0:
			count += 1
	return count

## Where a gatherer stands to work a node.
func stand_point(id: String) -> Vector3:
	return nodes[id]["point"]

## Pick (and claim) the best node of a kind for a worker: nearest live node nobody else has
## claimed, within `max_distance` if given; a node someone else claims is used only when it is
## the last one. Returns "" when there is none.
func claim(kind: String, from: Vector3, worker_id: int, max_distance: float = INF, skip: Dictionary = {}, center: Vector3 = Vector3.INF, radius: float = INF) -> String:
	release(worker_id)
	var taken := {}
	for wid in claims:
		taken[claims[wid]] = true
	var best := ""
	var best_d := INF
	var fallback := ""
	var fallback_d := INF
	for id in order:
		var node: Dictionary = nodes[id]
		if node["kind"] != kind or skip.has(id) or not gatherable(id) or not _in_reach(id, center, radius):
			continue
		var d: float = Rules.planar_delta(from, node["point"]).length()
		if d > max_distance:
			continue
		if taken.has(id):
			if d < fallback_d:
				fallback = id
				fallback_d = d
		elif d < best_d - 0.000001:
			best = id
			best_d = d
	var chosen := best if best != "" else fallback
	if chosen != "":
		claims[worker_id] = chosen
	return chosen

func release(worker_id: int) -> void:
	claims.erase(worker_id)

func claimed_by(worker_id: int) -> String:
	return str(claims.get(worker_id, ""))

## Take up to `want` units from one node. Returns the units granted.
func take_node(id: String, want: int) -> int:
	if not nodes.has(id) or want <= 0:
		return 0
	var node: Dictionary = nodes[id]
	var granted := mini(want, int(node["units"]))
	if granted <= 0:
		return 0
	node["units"] = int(node["units"]) - granted
	if int(node["units"]) == 0:
		_emptied(id)
	return granted

## Compatibility: take from the nearest live node of a kind within reach of a point.
func take(kind: String, point: Vector3, want: int) -> int:
	var reach := float(cfg.get("reach", 2.6))
	var best := ""
	var best_d := INF
	for id in order:
		var node: Dictionary = nodes[id]
		if node["kind"] != kind or int(node["units"]) <= 0:
			continue
		var d: float = Rules.planar_delta(point, node["point"]).length()
		if d <= reach and d < best_d:
			best = id
			best_d = d
	return take_node(best, want) if best != "" else 0

func _emptied(id: String) -> void:
	_grow_again(id)
	_remove(id)
	revision += 1
	_sync_blocking()

## It comes back on an empty cell of its land in a few days. Home scrap does not: new piles turn up by themselves.
func _grow_again(id: String) -> void:
	var node: Dictionary = nodes[id]
	var kind: String = node["kind"]
	var away := is_valley_node(id)
	if kind == "scrap" and not away:
		return
	var section := Valley.section_at(node["point"])
	# Counted in quarters of a day; no two that went together come back together.
	planted += 1
	var days := VALLEY_SCRAP_DAYS if kind == "scrap" else int(cfg[kind].get("regrow_days", 3))
	wild.append([kind, section.x, section.y, days * QUARTERS - 2 + absi(hash([sim.seed_value, planted])) % 5])

## A site or a building now stands where these grew: they are gone from there and grow again elsewhere. Nothing is
## gained by it, so placing and cancelling is no way to gather.
func clear_built() -> void:
	if sim.settlement.node_cells.is_empty():
		return
	var built := {}
	for b in sim.settlement.buildings + sim.settlement.sites:
		for cell in b["cells"]:
			built[cell] = true
	var gone: Array = order.filter(func(id): return built.has(sim.settlement.cell_at(nodes[id]["point"])))
	if gone.is_empty():
		return
	for id in gone:
		_grow_again(id)
		_remove(id)
	revision += 1
	_sync_blocking()

# --- day tick -------------------------------------------------------------------------
## What was used up grows again on random empty cells (seeded by day); new scrap piles turn up.
func on_day() -> void:
	var town = sim.settlement
	for id in order.duplicate():
		if int(nodes[id]["units"]) <= 0: # an empty spot of an older save
			_grow_again(id)
			_remove(id)
	_sprout_trees(town)
	revision += 1
	_sync_blocking()

## Things turn up all through the day, a few at a time (called every tick).
func step() -> void:
	var part := maxi(1, sim.clock.ticks_per_day / QUARTERS)
	if sim.clock.ticks % part != 0:
		return
	var town = sim.settlement
	var before := order.size()
	_grow_wild(town)
	_new_scrap(town)
	if order.size() != before:
		revision += 1
		_sync_blocking()

func _new_scrap(town) -> void:
	var quarter: int = sim.clock.ticks / maxi(1, sim.clock.ticks_per_day / QUARTERS) % QUARTERS
	# The day's piles, spread over its quarters.
	var per_day := int(cfg["scrap"].get("spawn_per_day", 0))
	var spawn := per_day * (quarter + 1) / QUARTERS - per_day * quarter / QUARTERS
	var cap := int(cfg["scrap"].get("max_live", 0))
	if spawn > 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([sim.seed_value, "scrap", sim.clock.ticks])
		for i in range(spawn):
			if live_count("scrap", true) >= cap:
				break
			var cell := _free_cell(rng, town.land.home_sections("scrap"))
			if cell.x < 0:
				continue
			_grow("scrap_s%d" % spawned, "scrap", _point_in(cell, rng))
			spawned += 1

## Count down the pending sprouts; each one that is due becomes a full tree at a random free cell
## in the forest regions (seeded by day). With no free cell it waits for the next day.
func _sprout_trees(town) -> void:
	if replant.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, "trees", sim.clock.day_index()])
	var waiting: Array = []
	for days in replant:
		var left := int(days) - 1
		if left > 0:
			waiting.append(left)
			continue
		var cell := _free_cell(rng, town.land.home_sections("forest"))
		if cell.x < 0:
			waiting.append(1)
			continue
		_grow("wood_r%d" % planted, "wood", _point_in(cell, rng))
		planted += 1
	replant = waiting

func _grow_wild(town) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, "wild", sim.clock.ticks])
	var waiting: Array = []
	for row in wild:
		var left := int(row[3]) - 1
		var section := Vector2i(int(row[1]), int(row[2]))
		var cell := _free_cell(rng, [section], str(row[0])) if left <= 0 else Vector2i(-99, -99)
		if cell.x < Valley.CELL_MIN or cell == Vector2i(-1, -1):
			waiting.append([row[0], row[1], row[2], maxi(1, left)])
			continue
		_grow("%s_%s%d" % [row[0], "r" if Valley.is_home(section) else "vr", planted], str(row[0]), _point_in(cell, rng))
		planted += 1
	wild = waiting

## Something moves onto this cell: the tree, pile or bush there goes to the nearest free cell of its section, with all
## it holds. Without one it is left where it is.
func step_aside(cell: Vector2i, wanted: Array = []) -> void:
	var town = sim.settlement
	var used := {}
	for id in order:
		used[town.cell_at(nodes[id]["point"])] = true
	for id in order:
		if town.cell_at(nodes[id]["point"]) != cell:
			continue
		var section: Vector2i = town.section_of(cell)
		var best := cell
		var best_d := 1.0e9
		# Two cells from the edge: the next piece of the wall needs its place too.
		for x in range(2, town.SECTION - 2):
			for y in range(2, town.SECTION - 2):
				var c := Vector2i(section.x * town.SECTION + x, section.y * town.SECTION + y)
				var d := Vector2(c - cell).length()
				if d < best_d and not used.has(c) and not wanted.has(c) and not town.reserved.has(c) and not town.occupied.has(c) and not _site_cell(c) and not town.nav.is_point_solid(town.nav_id(town.cell_center(c))):
					best = c
					best_d = d
		if best == cell:
			continue
		used[best] = true
		var point: Vector3 = town.cell_center(best)
		nodes[id]["point"] = point
		for row in sim.resource_nodes:
			if row["id"] == id:
				row["position"] = point
	revision += 1
	_sync_blocking()

func _remove(id: String) -> void:
	nodes.erase(id)
	order.erase(id)
	for wid in claims.keys():
		if claims[wid] == id:
			claims.erase(wid)
	var list: Array = sim.resource_nodes
	for i in range(list.size() - 1, -1, -1):
		if list[i]["id"] == id:
			list.remove_at(i)

## Live nodes block building on their cell (owner decision: gather a tree before building there).
func _sync_blocking() -> void:
	if sim == null or sim.settlement == null:
		return
	var cells := {}
	for id in order:
		if int(nodes[id]["units"]) > 0:
			var cell: Vector2i = sim.settlement.cell_at(nodes[id]["point"])
			if cell.x >= 0:
				cells[cell] = str(nodes[id]["kind"])
	sim.settlement.node_cells = cells

# --- facts --------------------------------------------------------------------------
## Facts rows, one per kind: [{id, kind, left, max, regrow, point, live, total}].
func rows() -> Array:
	var out: Array = []
	for kind in KINDS:
		var left := 0
		var most := 0
		var live := 0
		var total := 0
		var point := Vector3.INF
		var best := INF
		for id in order:
			var node: Dictionary = nodes[id]
			if node["kind"] != kind:
				continue
			total += 1
			most += int(node["max"])
			left += int(node["units"])
			if int(node["units"]) > 0:
				live += 1
				var d: float = Rules.planar_delta(sim.settlement.HQ, node["point"]).length()
				if d < best:
					best = d
					point = node["point"]
		out.append({"id": kind, "kind": kind, "left": left, "max": most, "regrow": int(cfg[kind].get("regrow_days", 0)), "point": point if point != Vector3.INF else sim.settlement.HQ, "live": live, "total": total})
	return out

# --- save --------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var list: Array = []
	for id in order:
		var node: Dictionary = nodes[id]
		list.append([id, node["kind"], snappedf(node["point"].x, 0.01), snappedf(node["point"].z, 0.01), int(node["units"]), int(node["max"]), int(node["regrow"])])
	return {"nodes": list, "spawned": spawned, "replant": replant.duplicate(), "planted": planted, "wild": wild.duplicate(true)}

## Saves before Phase 3 hold the WO-06 field amounts (a dictionary of ints): accepted, and the
## map is generated fresh for them.
func valid_data(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	if not data.has("nodes"):
		if data.size() > 16:
			return false
		for id in data:
			if not id is String or not data[id] is int or int(data[id]) < 0:
				return false
		return true
	if not data["nodes"] is Array or data["nodes"].size() > 700 or not data.get("spawned", 0) is int or int(data.get("spawned", 0)) < 0:
		return false
	# Optional (trees move): pending sprouts and the sprout id counter; older saves have neither.
	var sprouts: Variant = data.get("replant", [])
	if not sprouts is Array or sprouts.size() > 200 or not sprouts.all(func(d): return d is int and int(d) >= 0 and int(d) <= 30):
		return false
	if not data.get("planted", 0) is int or int(data.get("planted", 0)) < 0:
		return false
	var again: Variant = data.get("wild", [])
	if not again is Array or again.size() > 700 or not again.all(func(r): return r is Array and r.size() == 4 and r[0] in KINDS and r[1] is int and r[2] is int and r[3] is int and r[3] >= 0 and r[3] <= 200 and Valley.all_sections().has(Vector2i(r[1], r[2]))):
		return false
	var seen := {}
	for row in data["nodes"]:
		if not row is Array or row.size() != 7 or not row[0] is String or seen.has(row[0]) or not row[1] in KINDS:
			return false
		seen[row[0]] = true
		for i in [2, 3]:
			if not (row[i] is float or row[i] is int) or float(row[i]) < Valley.WORLD_MIN or float(row[i]) > Valley.WORLD_MAX:
				return false
		var most: Variant = row[5]
		if not most is int or int(most) <= 0 or int(most) > 200 or not row[4] is int or int(row[4]) < 0 or int(row[4]) > int(most) or not row[6] is int or int(row[6]) < -1 or int(row[6]) > 30:
			return false
	return true

func restore(data: Dictionary) -> bool:
	if not valid_data(data):
		return false
	claims = {}
	if not data.has("nodes"):
		return true
	nodes = {}
	order = []
	var list: Array = []
	for row in data["nodes"]:
		if row[0] in OLD_STARTS:
			continue
		var point := Vector3(float(row[2]), 0.0, float(row[3]))
		nodes[row[0]] = {"kind": row[1], "point": point, "units": int(row[4]), "max": int(row[5]), "regrow": int(row[6])}
		order.append(row[0])
		list.append({"id": row[0], "kind": row[1], "position": point})
	sim.resource_nodes = list
	spawned = int(data.get("spawned", 0))
	replant = (data.get("replant", []) as Array).map(func(d): return int(d))
	planted = int(data.get("planted", 0))
	wild = data.get("wild", []).duplicate(true)
	revision += 1
	_sync_blocking()
	# A save from before the valley has no valley nodes: grow them now (seeded, so the same each load).
	if not order.any(func(id): return is_valley_node(str(id))):
		generate_valley(sim.seed_value)
	return true
