extends RefCounted
## Stage 3, M4-12 "Nearest hub" (master 4.6 rule 1 only; the 2-day local need is R2).
## HQ, every Depot and every Warehouse is a hub. Every Camp, station, house and Trading post drops off at,
## and picks up from, its nearest hub by walk time; when that hub is full or lacks the good, the next
## nearest. The storage limit stays one shared number: nothing here changes a capacity or a ledger.
##
## Walk time comes from the workers' own navigation grid (settlement.worker_nav, the grid their routes
## use): one breadth-first distance field per hub, 1 m steps, 4 neighbours like the A* grid (no
## diagonals). A field is built the first time it is needed and kept on the grid as metadata, so it is
## dropped with the grid whenever navigation is rebuilt (a building, a site, a calm nest ring): it is
## never saved, always matches the current layout, and every query after the first is a lookup.
## Deterministic: the same layout gives the same fields, whatever was asked before (save/load safe).
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
## How far (m) around a query point to look for a walkable cell (a section centre under a tree or a wall).
const SEARCH := 6
const WIDTH := Valley.NAV_MAX - Valley.NAV_MIN + 1

## Drop points (owner, 2026-12-22) are not hubs: people may leave goods there when it is the nearest place
## with room, and its cart (sim_carts.gd) takes them on to a hub.
const HUB_PREFIXES := ["depot_", "warehouse_"]
const DROP_PREFIX := "drop_point_"

## Every hub id: HQ first, then the Depots and Warehouses in ledger order.
static func hub_ids(sim) -> Array:
	var out: Array = [Ledger.HQ_ID]
	for id in sim.inventory.holder_ids():
		if id != Ledger.HQ_ID and is_hub(str(id)):
			out.append(id)
	return out

static func is_hub(id: String) -> bool:
	return id == Ledger.HQ_ID or HUB_PREFIXES.any(func(prefix): return id.begins_with(prefix))

## "drop_point_4_7" -> "drop_point": the building kind behind a holder id.
static func kind_of(id: String) -> String:
	return id.rsplit("_", true, 2)[0]

static func is_drop_point(id: String) -> bool:
	return id.begins_with(DROP_PREFIX)

static func is_warehouse(id: String) -> bool:
	return id.begins_with("warehouse_")

## Where people may put goods away: the hubs, then the Drop points, in ledger order.
static func drop_ids(sim) -> Array:
	return hub_ids(sim) + sim.inventory.holder_ids().filter(func(id): return is_drop_point(str(id)))

## Where a holder is met: the HQ pad, or the building's door.
static func point_of(sim, id: String) -> Vector3:
	return Settlement.HQ if id == Ledger.HQ_ID else sim.inventory.holder_position(id)

## The far line (round trip, seconds): land whose round trip to the nearest hub is longer is
## "far from storage" (balance.json expansion.hub_ring_seconds; the map draws this ring).
static func ring_seconds(config: Dictionary) -> float:
	return float(config.get("expansion", {}).get("hub_ring_seconds", 30.0))

# --- distance fields ------------------------------------------------------------------------------
static func _index(id: Vector2i) -> int:
	return (id.y - Valley.NAV_MIN) * WIDTH + (id.x - Valley.NAV_MIN)

static func _solid(grid: AStarGrid2D) -> PackedByteArray:
	if grid.has_meta("hub_solid"):
		return grid.get_meta("hub_solid")
	var mask := PackedByteArray()
	mask.resize(WIDTH * WIDTH)
	for y in range(Valley.NAV_MIN, Valley.NAV_MAX + 1):
		for x in range(Valley.NAV_MIN, Valley.NAV_MAX + 1):
			mask[_index(Vector2i(x, y))] = 1 if grid.is_point_solid(Vector2i(x, y)) else 0
	grid.set_meta("hub_solid", mask)
	return mask

## The nearest walkable nav cell to a point (spiral up to SEARCH m), or (-9999, -9999) when none.
static func _walkable_near(town, grid: AStarGrid2D, p: Vector3) -> Vector2i:
	var mask := _solid(grid)
	var centre: Vector2i = town.nav_id(p)
	for r in range(SEARCH + 1):
		var best := Vector2i(-9999, -9999)
		var best_d := INF
		for x in range(centre.x - r, centre.x + r + 1):
			for y in range(centre.y - r, centre.y + r + 1):
				if maxi(absi(x - centre.x), absi(y - centre.y)) != r:
					continue
				if x < Valley.NAV_MIN or y < Valley.NAV_MIN or x > Valley.NAV_MAX or y > Valley.NAV_MAX:
					continue
				var c := Vector2i(x, y)
				if mask[_index(c)] != 0:
					continue
				var d: float = town.nav_point(c).distance_squared_to(Vector3(p.x, 0, p.z))
				if d < best_d:
					best_d = d
					best = c
		if best_d < INF:
			return best
	return Vector2i(-9999, -9999)

## Steps (m) from every nav cell to this hub's door; -1 where it cannot be walked.
static func _field(sim, id: String) -> PackedInt32Array:
	var town = sim.settlement
	var grid: AStarGrid2D = town.worker_nav
	var fields: Dictionary = grid.get_meta("hub_fields", {})
	if fields.has(id):
		return fields[id]
	var mask := _solid(grid)
	var dist := PackedInt32Array()
	dist.resize(WIDTH * WIDTH)
	dist.fill(-1)
	var start := _walkable_near(town, grid, point_of(sim, id))
	if start.x > -9999:
		var queue := PackedInt32Array([_index(start)])
		dist[queue[0]] = 0
		var head := 0
		while head < queue.size():
			var i: int = queue[head]
			head += 1
			var x := i % WIDTH
			var y := i / WIDTH
			var next: int = dist[i] + 1
			if x > 0 and mask[i - 1] == 0 and dist[i - 1] < 0:
				dist[i - 1] = next
				queue.append(i - 1)
			if x < WIDTH - 1 and mask[i + 1] == 0 and dist[i + 1] < 0:
				dist[i + 1] = next
				queue.append(i + 1)
			if y > 0 and mask[i - WIDTH] == 0 and dist[i - WIDTH] < 0:
				dist[i - WIDTH] = next
				queue.append(i - WIDTH)
			if y < WIDTH - 1 and mask[i + WIDTH] == 0 and dist[i + WIDTH] < 0:
				dist[i + WIDTH] = next
				queue.append(i + WIDTH)
	fields[id] = dist
	grid.set_meta("hub_fields", fields)
	return dist

## One-way walk (s) from a point to a holder's door along the workers' grid; INF when it cannot be walked.
static func walk_seconds(sim, from: Vector3, id: String) -> float:
	var town = sim.settlement
	var cell := _walkable_near(town, town.worker_nav, from)
	if cell.x <= -9999:
		return INF
	var steps: int = _field(sim, id)[_index(cell)]
	if steps < 0:
		return INF
	var off: float = Rules.planar_delta(from, town.nav_point(cell)).length()
	return (float(steps) + off) / float(sim.config["workers"]["speed"])

## Holders ordered by walk time from a point (nearest first). Ties, and holders that cannot be walked
## to, fall back on straight-line distance, then on ledger order. `by_walk` false: straight line only
## (Camps, which are not hubs, need no distance field of their own).
static func ranked(sim, from: Vector3, ids: Array, by_walk: bool = true) -> Array:
	var rows: Array = []
	var order: Array = sim.inventory.holder_ids()
	for id in ids:
		var walk: float = walk_seconds(sim, from, str(id)) if by_walk else 0.0
		rows.append([walk, Rules.planar_delta(from, point_of(sim, str(id))).length(), order.find(id), id])
	rows.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] < b[0]
		if a[1] != b[1]:
			return a[1] < b[1]
		return a[2] < b[2])
	var out: Array = []
	for row in rows:
		out.append(row[3])
	return out

## The nearest hub to a point by walk time ("" when there is none).
static func nearest_hub(sim, from: Vector3) -> String:
	var order := ranked(sim, from, hub_ids(sim))
	return str(order[0]) if not order.is_empty() else ""

## Round trip (s) from a point to its nearest hub and back; -1 when no hub can be walked to.
static func round_trip(sim, from: Vector3) -> float:
	var best := INF
	for id in hub_ids(sim):
		best = minf(best, walk_seconds(sim, from, str(id)))
	return best * 2.0 if best < INF else -1.0

## Is a section far from storage (its round trip to the nearest hub is past the ring)? Land no worker
## can walk to yet (-1) is not flagged: the card has no time to show for it.
static func section_far(sim, section: Vector2i) -> bool:
	return round_trip(sim, Valley.section_center(section)) > ring_seconds(sim.config)

## Pick-up order for a destination: hubs nearest first, then any other holder (Camps) nearest first.
## The order only depends on the layout and the holders, so it is kept with the distance fields (dropped
## when navigation is rebuilt) per destination point and holder list: the job board asks every pass.
static func pickup_order(sim, to: Vector3) -> Array:
	return _order(sim, to, false)

## Put-away order near a point: like pickup_order, but Drop points stand in line with the hubs by walk time.
static func drop_order(sim, near: Vector3) -> Array:
	return _order(sim, near, true)

static func _order(sim, to: Vector3, with_drops: bool) -> Array:
	var holders: Array = sim.inventory.holder_ids()
	var grid: AStarGrid2D = sim.settlement.worker_nav
	var cache: Dictionary = grid.get_meta("hub_orders", {})
	var key := "%.2f,%.2f|%s|%s" % [to.x, to.z, with_drops, ",".join(PackedStringArray(holders))]
	if cache.has(key):
		return cache[key]
	var hubs: Array = []
	var others: Array = []
	for id in holders:
		if is_hub(str(id)) or (with_drops and is_drop_point(str(id))):
			hubs.append(id)
		else:
			others.append(id)
	var order: Array = ranked(sim, to, hubs) + ranked(sim, to, others, false)
	if cache.size() >= 512:
		cache.clear()
	cache[key] = order
	grid.set_meta("hub_orders", cache)
	return order

## A person leaves goods at a Drop point only when a whole load fits (small stores must not bounce people on).
const DROP_LOAD := 8

## Room a put-away trip can count on at a store; a Drop point without room for a whole load counts as full.
static func drop_room(sim, id: String, good: String) -> int:
	var room: int = sim.inventory.holder_free(id) - sim.job_board.in_transit_to(good, "holder", id)
	return 0 if is_drop_point(id) and room < DROP_LOAD else room

## Drop-off for a load of `good` near a point: the nearest hub or Drop point that accepts it and has room for at least
## `qty` (after goods on the way), then the next nearest; only when no hub can take it, another holder
## (a Camp, for raw goods). "" when nothing has room.
static func drop_target(sim, good: String, near: Vector3, qty: int = 1, skip: String = "") -> String:
	var ledger = sim.inventory
	for id in drop_order(sim, near):
		if str(id) == skip or not ledger.accepts(id, good):
			continue
		if drop_room(sim, str(id), good) >= maxi(1, qty):
			return str(id)
	return ""

## Hub card: the buildings that use this hub (it is their nearest hub). {"stations": n, "houses": n, "camps": n}
static func users_of(sim, hub: String) -> Dictionary:
	var out := {"stations": 0, "houses": 0, "camps": 0}
	for sid in sim.station_ids():
		if nearest_hub(sim, sim.stations[sid].point) == hub:
			out["stations"] += 1
	for hid in sim.housing.house_ids():
		var b: Dictionary = sim.housing.building_of(hid)
		if not b.is_empty() and nearest_hub(sim, Vector3(b["access"].x, 0, b["access"].z)) == hub:
			out["houses"] += 1
	for camp in sim.job_board.camps():
		if nearest_hub(sim, point_of(sim, str(camp))) == hub:
			out["camps"] += 1
	return out

## "Hub for 3 stations · 2 houses · 1 Camp" ("" when nothing uses it).
static func users_line(sim, hub: String) -> String:
	var u := users_of(sim, hub)
	var parts: PackedStringArray = []
	if int(u["stations"]) > 0:
		parts.append("%d station%s" % [int(u["stations"]), "" if int(u["stations"]) == 1 else "s"])
	if int(u["houses"]) > 0:
		parts.append("%d house%s" % [int(u["houses"]), "" if int(u["houses"]) == 1 else "s"])
	if int(u["camps"]) > 0:
		parts.append("%d Camp%s" % [int(u["camps"]), "" if int(u["camps"]) == 1 else "s"])
	return ("Nearest store for " + " · ".join(parts)) if not parts.is_empty() else "No building is nearest to it yet"
