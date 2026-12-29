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
## What the hero cut once and that falls with the next swing: node id -> true.
var cut: Dictionary = {}
## Counter for ids of trees that sprouted later.
var planted := 0
## Bumped on every visible change (units hit 0, regrowth, a new pile): views redraw on change.
var revision := 0
## Every cell where something stands, used up or not (settlement.node_cells: only what still holds something).
var grown := {}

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
	for section in sections:
		for kind in KINDS:
			_scatter(rng, [section], kind, int(land.mix(section).get(kind, 0)), "n")
	# A few of each beside HQ, wherever they fell: something is in reach whatever land lies there.
	for kind in KINDS:
		_scatter(rng, land.BESIDE_HQ, kind, land.beside(kind, int(cfg[kind].get("beside", 0))), "n")
	revision += 1
	generate_valley(seed_value)

## Phase A: resource nodes in the outer sections, by section type (Valley.MIX). A separate seeded stream, so the
## home town's nodes are exactly what they were before the valley; and one more for the 28 lands that came later,
## which an older game gets when it is loaded.
func generate_valley(seed_value: int) -> void:
	_fill(seed_value, "valley", Valley.old_sections().filter(func(s): return not Valley.is_home(s)))
	generate_rim(seed_value)

func generate_rim(seed_value: int) -> void:
	_fill(seed_value, "rim", Valley.new_sections())

func _fill(seed_value: int, stream: String, sections: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, stream])
	for section in sections:
		for kind in KINDS:
			_scatter(rng, [section], kind, int(sim.settlement.land.mix(section).get(kind, 0)), "v")
	revision += 1
	_sync_blocking()

# --- how things lie -------------------------------------------------------------------
## Owner, 2026-12-23: "multiple variations, like veins, one-on-ones, like stacks, so that it feels satisfying to get
## that whole vein in at once". `worth` counts plain trees, piles or bushes: they stand alone, in a bending vein, in a
## clump, or as one big one that holds three times as much. What stands in one vein or clump is taken with one swing.
const BIG := 3
const MOST_IN_GROUP := {"wood": 5, "scrap": 6, "food": 5}
const SPACING := 1.35
var _groups := 0

## Returns how much found no place. `tag` marks the ids: n home, v valley, r grown again.
func _scatter(rng: RandomNumberGenerator, sections: Array, kind: String, worth: int, tag: String) -> int:
	if worth <= 0:
		return 0
	if sections.is_empty(): # a city beyond the pass has no such land
		return worth
	var used := _used()
	while worth > 0:
		var luck := rng.randf()
		var many := 0
		if worth >= BIG and luck < 0.55:
			many = _group(rng, sections, kind, mini(worth, rng.randi_range(3, int(MOST_IN_GROUP[kind]))), tag, luck < 0.38, used)
		if many == 0:
			var cell := _free_cell(rng, sections, kind, used)
			if cell == NOWHERE:
				return worth
			var big := worth >= BIG and luck > 0.8
			many = BIG if big else 1
			_grow(kind, _point_in(cell, rng), tag, many, 0)
			used[cell] = true
		worth -= many
	return 0

## A vein (a bending line) or a clump, as many as there is room for, at least three; 0 when none fits.
func _group(rng: RandomNumberGenerator, sections: Array, kind: String, want: int, tag: String, vein: bool, used: Dictionary) -> int:
	var town = sim.settlement
	for attempt in 8:
		var first := _free_cell(rng, sections, kind, used)
		if first == Vector2i(-1, -1):
			return 0
		var section: Vector2i = town.section_of(first)
		var points: Array[Vector3] = [_point_in(first, rng)]
		var way := rng.randf() * TAU
		var bend := rng.randf_range(-0.42, 0.42)
		for i in range(1, want):
			var at: Vector3
			if vein:
				at = points[-1] + Vector3(cos(way), 0, sin(way)) * SPACING
				way += bend
			else:
				at = points[0] + Vector3(cos(way + i * 2.4), 0, sin(way + i * 2.4)) * SPACING * (0.8 + 0.12 * i)
			at = Vector3(snappedf(at.x, 0.01), 0, snappedf(at.z, 0.01))
			var cell: Vector2i = town.cell_at(at)
			if town.section_of(cell) != section or not _open(cell, kind, used):
				if vein:
					break
				continue
			points.append(at)
		if points.size() < 3:
			continue
		_groups += 1
		for at in points:
			_grow(kind, at, tag, 1, _groups)
			used[town.cell_at(at)] = true
		return points.size()
	return 0

func _grow(kind: String, point: Vector3, tag: String, worth: int, group: int) -> void:
	var id := "%s_%s%d" % [kind, tag, planted]
	planted += 1
	var amount: int = int(cfg[kind]["units"]) * worth * sim.settlement.land.units_factor(Valley.section_at(point), kind)
	nodes[id] = {"kind": kind, "point": point, "units": amount, "max": amount, "regrow": -1, "group": group, "worth": worth}
	order.append(id)
	sim.resource_nodes.append({"id": id, "kind": kind, "position": point})

## How many plain ones this one is worth.
func worth_of(id: String) -> int:
	return int(nodes[id].get("worth", 1))

## A land was claimed: what stands on your land holds what it can hold now (sim_land "units").
func fill_up() -> void:
	for id in order:
		var node: Dictionary = nodes[id]
		var most: int = int(cfg[node["kind"]]["units"]) * worth_of(id) * sim.settlement.land.units_factor(Valley.section_at(node["point"]), str(node["kind"]))
		if most > int(node["max"]) and int(node["units"]) > 0:
			node["units"] = int(node["units"]) + most - int(node["max"])
			node["max"] = most
	revision += 1

## The live ones that stand in one vein or clump with this one, nearest first; only itself when it stands alone.
func vein_of(id: String) -> Array:
	var group := int(nodes[id].get("group", 0))
	if group == 0:
		return [id]
	var at: Vector3 = nodes[id]["point"]
	var out: Array = order.filter(func(x): return int(nodes[x].get("group", 0)) == group and int(nodes[x]["units"]) > 0)
	out.sort_custom(func(a, b): return at.distance_squared_to(nodes[a]["point"]) < at.distance_squared_to(nodes[b]["point"]))
	return out

static func is_valley_node(id: String) -> bool:
	return id.contains("_v")

func _used() -> Dictionary:
	var used := {}
	for id in order:
		used[sim.settlement.cell_at(nodes[id]["point"])] = true
	return used

## A random cell where something can grow in one of the sections (or NOWHERE).
const NOWHERE := Vector2i(-9999, -9999)
## The home lands without the outermost cells.
const HOME_RING := Rect2i(1, 0, 22, 25)
func _free_cell(rng: RandomNumberGenerator, sections: Array, kind: String, used: Dictionary) -> Vector2i:
	var side: Vector2i = sim.settlement.SECTION
	for attempt in range(40):
		var section: Vector2i = sections[rng.randi_range(0, sections.size() - 1)]
		var cell := Valley.first_cell(section) + Vector2i(rng.randi_range(0, side.x - 1), rng.randi_range(0, side.y - 1))
		if _open(cell, kind, used):
			return cell
	return NOWHERE

## Something can grow here: walkable, empty, not at HQ, and off the edge of the map.
func _open(cell: Vector2i, kind: String, used: Dictionary) -> bool:
	var town = sim.settlement
	var section: Vector2i = town.section_of(cell)
	# Berry bushes on farmland keep to the half away from town (sim_land.bush_area).
	if kind == "food" and not town.land.bush_area(section, town.SECTION).has_point(cell - Valley.first_cell(section)):
		return false
	# The old town's outer ring stays clear, and so does the valley's ring along its boundary wall and the area
	# around the parking corner.
	if Valley.is_home(section) and HOME_RING.has_point(cell) == false:
		return false
	if cell.x <= Valley.CELL_LOW.x or cell.y <= Valley.CELL_LOW.y or cell.x >= Valley.CELL_HIGH.x or cell.y >= Valley.CELL_HIGH.y:
		return false
	var center: Vector3 = town.cell_center(cell)
	if not Valley.is_home(section) and Rules.planar_delta(center, PARKING).length() < 6.0:
		return false
	if used.has(cell) or town.reserved.has(cell) or town.occupied.has(cell) or _site_cell(cell) or town.paved.has(cell) or town.land.covers(cell):
		return false
	if (center - town.HQ).length() < 6.0:
		return false
	if absf(center.x - OLD_YARD_CENTER.x) <= OLD_YARD_HALF.x + 2.5 and absf(center.z - OLD_YARD_CENTER.z) <= OLD_YARD_HALF.y + 2.5:
		return false
	if town.opportunity_points.any(func(p): return Rules.planar_delta(center, p).length() < 2.5):
		return false
	return town.nav != null and not town.nav.is_point_solid(town.nav_id(center))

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
	for node in _within(kind):
		if int(node["units"]) > 0 and (radius == INF or Rules.planar_delta(center, node["point"]).length() <= radius):
			return true
	return false

## What a gatherer may walk to, by kind, in the order of `order`: [{the nodes themselves}]. Most of the map is not
## the town's land, and people ask all the time, so this is only made again when something changed: what grows, the
## land, a nest nearby or the ways. What stands boxed in by buildings is left out: the nearest four bushes behind
## Houses once kept 23 of 26 Gatherers standing still for good. Whoever reads it still has to look whether a node holds something.
var _open_now := {}
var _open_ids := {}
var _open_key := []
func _within(kind: String) -> Array:
	var town = sim.settlement
	var wild_nests := 0
	for nest in sim.nests.nests:
		if not nest["cleared"]:
			wild_nests += 1
	var ways: int = 0 if town.worker_nav == null else town.worker_nav.get_instance_id()
	var key := [revision, order.size(), town.owned.size(), town.revision, wild_nests, ways]
	if key != _open_key:
		_open_key = key
		_open_now = {}
		_open_ids = {}
		for k in KINDS:
			_open_now[k] = []
			_open_ids[k] = []
		for id in order:
			if gatherable(id) and town.people_reach(nodes[id]["point"]):
				_open_now[nodes[id]["kind"]].append(nodes[id])
				_open_ids[nodes[id]["kind"]].append(id)
	return _open_now[kind]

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
	for kind in KINDS:
		var best := INF
		for node in _within(kind):
			var distance := Rules.planar_delta(from, node["point"]).length()
			if distance < best and int(node["units"]) > 0 and (radius == INF or Rules.planar_delta(center, node["point"]).length() <= radius):
				best = distance
		if best < INF:
			distances[kind] = best
	return distances

## Distance to the nearest gatherable node of a kind (INF when there is none).
func nearest_gatherable_distance(kind: String, from: Vector3, center: Vector3 = Vector3.INF, radius: float = INF) -> float:
	return float(nearest_by_kind(from, center, radius).get(kind, INF))

var _alive := {} # kind -> one that had something the last time: looked at first
func has_any(kind: String) -> bool:
	var last: Dictionary = nodes.get(_alive.get(kind, ""), {})
	if not last.is_empty() and last["kind"] == kind and int(last["units"]) > 0:
		return true
	for id in order:
		if nodes[id]["kind"] == kind and int(nodes[id]["units"]) > 0:
			_alive[kind] = id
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
	var live := _within(kind)
	var ids: Array = _open_ids[kind]
	for i in live.size():
		var node: Dictionary = live[i]
		var id: String = ids[i]
		if int(node["units"]) <= 0 or skip.has(id) or not (radius == INF or Rules.planar_delta(center, node["point"]).length() <= radius):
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
	# Counted in quarters of a day. What was one vein comes back at one time, so it can be a vein again.
	var days := VALLEY_SCRAP_DAYS if kind == "scrap" else int(cfg[kind].get("regrow_days", 3))
	var group := int(node.get("group", 0))
	var wait := days * QUARTERS - 2 + absi(hash([sim.seed_value, "group", group] if group > 0 else [sim.seed_value, id])) % 5
	wait = maxi(1, roundi(float(wait) / sim.settlement.land.regrow_factor(section, kind)))
	for i in worth_of(id):
		wild.append([kind, section.x, section.y, wait])

## A site or a building now stands where these grew: they are gone from there and grow again elsewhere. Nothing is
## gained by it, so placing and cancelling is no way to gather.
func clear_built() -> void:
	if sim.settlement.node_cells.is_empty():
		return
	var town = sim.settlement
	var built := {}
	for b in town.buildings + town.sites:
		for cell in b["cells"]:
			if grown.has(cell):
				built[cell] = true
	if built.is_empty():
		return # as good as always, and a look at everything that grows is long
	var gone: Array = order.filter(func(id): return built.has(town.cell_at(nodes[id]["point"])))
	if gone.is_empty():
		return
	for id in gone:
		_grow_again(id)
	_remove_all(gone)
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
	# More people use more: past a small town everybody brings some more piles a day (owner, 2026-12-26: "scrap gets very
	# hard to get" at 32 people).
	var more := maxi(0, sim.workers.filter(func(w): return w.health_status != "dead").size() - int(cfg["scrap"].get("more_people", 0)))
	var per_day := int(cfg["scrap"].get("spawn_per_day", 0))
	if per_day > 0:
		per_day += int(float(more) * float(cfg["scrap"].get("spawn_each", 0.0)))
	# The day's piles come twice a day, so that they can lie in a vein.
	var spawn := per_day / 2 if quarter % 2 == 0 else 0
	var room := int(cfg["scrap"].get("max_live", 0)) + int(float(more) * float(cfg["scrap"].get("live_each", 0.0))) - live_count("scrap", true)
	if mini(spawn, room) > 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([sim.seed_value, "scrap", sim.clock.ticks])
		_scatter(rng, town.land.home_sections("scrap"), "scrap", mini(spawn, room), "s")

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
		if _scatter(rng, town.land.home_sections("forest"), "wood", 1, "r") > 0:
			waiting.append(1)
	replant = waiting

func _grow_wild(town) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, "wild", sim.clock.ticks])
	var waiting: Array = []
	var due := {}
	for row in wild:
		if int(row[3]) > 1:
			waiting.append([row[0], row[1], row[2], int(row[3]) - 1])
		else:
			var key := [row[0], row[1], row[2]]
			due[key] = int(due.get(key, 0)) + 1
	for key in due:
		var section := Vector2i(int(key[1]), int(key[2]))
		for i in _scatter(rng, [section], str(key[0]), due[key], "r" if Valley.is_home(section) else "vr"):
			waiting.append(key + [1])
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
		for x in range(2, town.SECTION.x - 2):
			for y in range(2, town.SECTION.y - 2):
				var c: Vector2i = Valley.first_cell(section) + Vector2i(x, y)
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
	cut.erase(id)
	order.erase(id)
	for wid in claims.keys():
		if claims[wid] == id:
			claims.erase(wid)
	var list: Array = sim.resource_nodes
	for i in range(list.size() - 1, -1, -1):
		if list[i]["id"] == id:
			list.remove_at(i)

## Many at once: every list is gone through once, not once for each of them.
func _remove_all(ids: Array) -> void:
	var gone := {}
	for id in ids:
		gone[id] = true
		nodes.erase(id)
		cut.erase(id)
	var is_left := func(id): return not gone.has(id)
	order.assign(order.filter(is_left))
	for wid in claims.keys():
		if gone.has(claims[wid]):
			claims.erase(wid)
	sim.resource_nodes.assign(sim.resource_nodes.filter(func(row): return not gone.has(row["id"])))

## Live nodes block building on their cell (owner decision: gather a tree before building there).
func _sync_blocking() -> void:
	_open_key = []
	grown = {}
	if sim == null or sim.settlement == null:
		return
	var cells := {}
	for id in order:
		var cell: Vector2i = sim.settlement.cell_at(nodes[id]["point"])
		grown[cell] = true
		if int(nodes[id]["units"]) > 0:
			cells[cell] = str(nodes[id]["kind"])
	sim.settlement.node_cells = cells

# --- facts --------------------------------------------------------------------------
## Facts rows, one per kind: [{id, kind, left, max, regrow, point, live, total}].
func rows() -> Array:
	var by_kind := {}
	for kind in KINDS:
		by_kind[kind] = {"id": kind, "kind": kind, "left": 0, "max": 0, "regrow": int(cfg[kind].get("regrow_days", 0)), "point": sim.settlement.HQ, "live": 0, "total": 0}
	var best := {}
	var hq: Vector3 = sim.settlement.HQ
	for id in order:
		var node: Dictionary = nodes[id]
		var kind: String = node["kind"]
		if not by_kind.has(kind):
			continue
		var row: Dictionary = by_kind[kind]
		var units: int = node["units"]
		row["total"] += 1
		row["max"] += int(node["max"])
		row["left"] += units
		if units > 0:
			row["live"] += 1
			var d: float = Rules.planar_delta(hq, node["point"]).length()
			if d < best.get(kind, INF):
				best[kind] = d
				row["point"] = node["point"]
	return by_kind.values()

# --- save --------------------------------------------------------------------------
## "rim": the lands around the old valley have their trees and piles; a save without it gets them when it is loaded.
const MOST := 1600

func snapshot() -> Dictionary:
	var list: Array = []
	var groups := {}
	for id in order:
		var node: Dictionary = nodes[id]
		var group: int = node.get("group", 0)
		if group > 0:
			groups[id] = group
		list.append([id, node["kind"], snappedf(node["point"].x, 0.01), snappedf(node["point"].z, 0.01), int(node["units"]), int(node["max"]), int(node["regrow"])])
	return {"cut": cut.keys().filter(func(id): return nodes.has(id) and int(nodes[id]["units"]) > 0), "nodes": list, "spawned": spawned, "replant": replant.duplicate(), "planted": planted, "wild": wild.duplicate(true), "groups": groups, "rim": true}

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
	if not data["nodes"] is Array or data["nodes"].size() > MOST or not data.get("spawned", 0) is int or int(data.get("spawned", 0)) < 0:
		return false
	# Optional (trees move): pending sprouts and the sprout id counter; older saves have neither.
	if not data.get("rim", true) is bool:
		return false
	var sprouts: Variant = data.get("replant", [])
	if not sprouts is Array or sprouts.size() > 200 or not sprouts.all(func(d): return d is int and int(d) >= 0 and int(d) <= 30):
		return false
	if not data.get("planted", 0) is int or int(data.get("planted", 0)) < 0:
		return false
	var again: Variant = data.get("wild", [])
	if not again is Array or again.size() > MOST or not again.all(func(r): return r is Array and r.size() == 4 and r[0] in KINDS and r[1] is int and r[2] is int and r[3] is int and r[3] >= 0 and r[3] <= 200 and Valley.all_sections().has(Vector2i(r[1], r[2]))):
		return false
	var together: Variant = data.get("groups", {})
	if not together is Dictionary or together.size() > MOST or not together.keys().all(func(id): return id is String and together[id] is int and together[id] > 0):
		return false
	var cuts: Variant = data.get("cut", [])
	if not cuts is Array or cuts.size() > MOST or not cuts.all(func(id): return id is String):
		return false
	var seen := {}
	for row in data["nodes"]:
		if not row is Array or row.size() != 7 or not row[0] is String or seen.has(row[0]) or not row[1] in KINDS:
			return false
		seen[row[0]] = true
		for i in [2, 3]:
			if not (row[i] is float or row[i] is int) or float(row[i]) < Valley.LOW[i - 2] or float(row[i]) > Valley.HIGH[i - 2]:
				return false
		var most: Variant = row[5]
		if not most is int or int(most) <= 0 or int(most) > 500 or not row[4] is int or int(row[4]) < 0 or int(row[4]) > int(most) or not row[6] is int or int(row[6]) < -1 or int(row[6]) > 30:
			return false
	return true

func restore(data: Dictionary) -> bool:
	_open_key = []
	if not valid_data(data):
		return false
	claims = {}
	if not data.has("nodes"):
		return true
	nodes = {}
	order = []
	_groups = 0 # or the same save would number new groves on from the town before
	var list: Array = []
	for row in data["nodes"]:
		if row[0] in OLD_STARTS:
			continue
		var point := Vector3(float(row[2]), 0.0, float(row[3]))
		nodes[row[0]] = {"kind": row[1], "point": point, "units": int(row[4]), "max": int(row[5]), "regrow": int(row[6]), "group": int(data.get("groups", {}).get(row[0], 0))}
		_groups = maxi(_groups, int(nodes[row[0]]["group"]))
		nodes[row[0]]["worth"] = maxi(1, roundi(float(row[5]) / float(int(cfg[row[1]]["units"]) * sim.settlement.land.units_factor(Valley.section_at(point), str(row[1])))))
		order.append(row[0])
		list.append({"id": row[0], "kind": row[1], "position": point})
	sim.resource_nodes = list
	cut = {}
	for id in data.get("cut", []):
		if nodes.has(id):
			cut[id] = true
	spawned = int(data.get("spawned", 0))
	replant = (data.get("replant", []) as Array).map(func(d): return int(d))
	planted = int(data.get("planted", 0))
	wild = data.get("wild", []).duplicate(true)
	revision += 1
	_sync_blocking()
	# A save from before the valley has no valley nodes: grow them now (seeded, so the same each load).
	if not order.any(func(id): return is_valley_node(str(id))):
		generate_valley(sim.seed_value)
	elif not data.get("rim", false):
		generate_rim(sim.seed_value)
	return true
