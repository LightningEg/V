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
const WIDTH := Valley.NAV_SIZE.x
const HEIGHT := Valley.NAV_SIZE.y

## Drop points are not hubs and hold nothing (owner, 2026-12-26: "they are just delivering stuff so that I don't have to
## walk"): what is left there is in storage at once, and the whole stock can be taken there again, by the hero and by
## Haulers ("the drop points should act as hauling points so i can take stuff from there").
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
	return (id.y - Valley.NAV_LOW.y) * WIDTH + (id.x - Valley.NAV_LOW.x)

static func _solid(grid: AStarGrid2D) -> PackedByteArray:
	return grid.get_meta("solid") # made with the grid (settlement._new_nav)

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
				if x < Valley.NAV_LOW.x or y < Valley.NAV_LOW.y or x > Valley.NAV_HIGH.x or y > Valley.NAV_HIGH.y:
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
	if not grid.has_meta("hub_fields"):
		grid.set_meta("hub_fields", {})
	var fields: Dictionary = grid.get_meta("hub_fields")
	if fields.has(id):
		return fields[id]["dist"]
	var mask := _solid(grid)
	var start := _walkable_near(town, grid, point_of(sim, id))
	# A new building changes a few cells of a big map: the field of the map before is put right round them.
	var old: Dictionary = grid.get_meta("hub_old", {}).get(id, {})
	var dist: PackedInt32Array
	if not old.is_empty() and old["start"] == start and start.x > -9999:
		dist = _repaired(old["dist"], old["mask"], mask)
	else:
		dist = _flood(mask, start)
	fields[id] = {"dist": dist, "start": start, "mask": mask}
	return dist

## The fields of a map that is being replaced go along to the new one, to be put right there when they are asked for.
static func carry_over(before: AStarGrid2D, now: AStarGrid2D) -> void:
	if before == null:
		return
	var kept: Dictionary = before.get_meta("hub_old", {}).duplicate()
	kept.merge(before.get_meta("hub_fields", {}), true)
	if kept.size() <= 64:
		now.set_meta("hub_old", kept)
	var orders: Dictionary = before.get_meta("hub_orders", before.get_meta("orders_old", {}))
	if not orders.is_empty():
		orders["before"] = {} # one map back is enough
		now.set_meta("orders_old", orders)

static func _flood(mask: PackedByteArray, start: Vector2i) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(WIDTH * HEIGHT)
	dist.fill(-1)
	if start.x > -9999:
		dist[_index(start)] = 0
		_spread(dist, mask, {0: PackedInt32Array([_index(start)])})
	return dist

## Walks on from cells whose distance is known (`rims`: distance -> cells), nearest first. The edge of the map is always
## solid, so a step never leaves it.
static func _spread(dist: PackedInt32Array, mask: PackedByteArray, rims: Dictionary) -> void:
	if rims.is_empty():
		return
	var at: int = rims.keys().min()
	var last: int = rims.keys().max()
	var rim := PackedInt32Array()
	while at <= last or not rim.is_empty():
		if rims.has(at):
			rim.append_array(rims[at])
		var next := PackedInt32Array()
		var step := at + 1
		for i in rim:
			if dist[i] != at: # a shorter way was found meanwhile
				continue
			# The four neighbours, one after the other: this is the innermost loop of a whole map.
			if mask[i - 1] == 0 and (dist[i - 1] < 0 or dist[i - 1] > step):
				dist[i - 1] = step
				next.append(i - 1)
			if mask[i + 1] == 0 and (dist[i + 1] < 0 or dist[i + 1] > step):
				dist[i + 1] = step
				next.append(i + 1)
			if mask[i - WIDTH] == 0 and (dist[i - WIDTH] < 0 or dist[i - WIDTH] > step):
				dist[i - WIDTH] = step
				next.append(i - WIDTH)
			if mask[i + WIDTH] == 0 and (dist[i + WIDTH] < 0 or dist[i + WIDTH] > step):
				dist[i + WIDTH] = step
				next.append(i + WIDTH)
		rim = next
		at = step

## The same field on a map where some cells were closed or opened: exactly what _flood gives there.
static func _repaired(known: PackedInt32Array, was: PackedByteArray, mask: PackedByteArray) -> PackedInt32Array:
	if was == mask:
		return known
	var dist := known.duplicate()
	var opened := PackedInt32Array()
	var lost := {} # distance -> cells that may have lost their way
	var far := 0
	for y in HEIGHT:
		var row := y * WIDTH
		if was.slice(row, row + WIDTH) == mask.slice(row, row + WIDTH):
			continue
		for i in range(row, row + WIDTH):
			if was[i] == mask[i]:
				continue
			if mask[i] == 0:
				opened.append(i)
			elif dist[i] >= 0:
				if not lost.has(dist[i]):
					lost[dist[i]] = {}
				lost[dist[i]][i] = true
				far = maxi(far, dist[i])
	# Nearest first: a cell none of whose neighbours is one step nearer any more has lost its way too.
	var gone := PackedInt32Array()
	var at := 0
	while at <= far:
		for i in lost.get(at, {}):
			if mask[i] == 0 and (dist[i - 1] == at - 1 or dist[i + 1] == at - 1 or dist[i - WIDTH] == at - 1 or dist[i + WIDTH] == at - 1):
				continue
			dist[i] = -1
			gone.append(i)
			for j in [i - 1, i + 1, i - WIDTH, i + WIDTH]:
				if dist[j] == at + 1:
					if not lost.has(at + 1):
						lost[at + 1] = {}
					lost[at + 1][j] = true
					far = maxi(far, at + 1)
		at += 1
	# What lost its way, and what is open now, is reached from the cells round it that still know theirs.
	var rims := {}
	gone.append_array(opened)
	for i in gone:
		if mask[i] != 0:
			continue
		for j in [i - 1, i + 1, i - WIDTH, i + WIDTH]:
			var d := dist[j]
			if d >= 0:
				if not rims.has(d):
					rims[d] = PackedInt32Array()
				rims[d].append(j)
	_spread(dist, mask, rims)
	return dist

## One-way walk (s) from a point to a holder's door along the workers' grid; INF when it cannot be walked.
static func walk_seconds(sim, from: Vector3, id: String) -> float:
	var town = sim.settlement
	return _walk_from(sim, from, _walkable_near(town, town.worker_nav, from), id)

## The same from a point whose walkable cell is known already (asked once for a whole list of holders).
static func _walk_from(sim, from: Vector3, cell: Vector2i, id: String) -> float:
	if cell.x <= -9999:
		return INF
	var steps: int = _field(sim, id)[_index(cell)]
	if steps < 0:
		return INF
	var off: float = Rules.planar_delta(from, sim.settlement.nav_point(cell)).length()
	return (float(steps) + off) / float(sim.config["workers"]["speed"])

## Holders ordered by walk time from a point (nearest first). Ties, and holders that cannot be walked
## to, fall back on straight-line distance, then on ledger order. `by_walk` false: straight line only
## (Camps, which are not hubs, need no distance field of their own).
static func ranked(sim, from: Vector3, ids: Array, by_walk: bool = true) -> Array:
	var rows: Array = []
	var order: Array = sim.inventory.holder_ids()
	var cell := _walkable_near(sim.settlement, sim.settlement.worker_nav, from) if by_walk else Vector2i.ZERO
	for id in ids:
		var walk: float = _walk_from(sim, from, cell, str(id)) if by_walk else 0.0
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
	return _first(sim, from, true)

## Round trip (s) from a point to its nearest hub and back; -1 when no hub can be walked to.
static func round_trip(sim, from: Vector3) -> float:
	var town = sim.settlement
	var cell := _walkable_near(town, town.worker_nav, from)
	if cell.x <= -9999:
		return -1.0
	var steps := _near(sim, true).steps_to(_solid(town.worker_nav), _index(cell))
	if steps < 0:
		return -1.0
	return (float(steps) + Rules.planar_delta(from, town.nav_point(cell)).length()) / float(sim.config["workers"]["speed"]) * 2.0

## Is a section far from storage (its round trip to the nearest hub is past the ring)? Land no worker
## can walk to yet (-1) is not flagged: the card has no time to show for it.
static func section_far(sim, section: Vector2i) -> bool:
	return round_trip(sim, Valley.section_center(section)) > ring_seconds(sim.config)

## Goods can be fetched here: at a hub or a Drop point (a Camp only takes them in).
static func gives_out(id: String) -> bool:
	return is_hub(id) or is_drop_point(id)

## Where goods for this destination are fetched: the hub or Drop point nearest to it ("" when there is none).
static func pickup(sim, to: Vector3) -> String:
	return _first(sim, to, false)

## WHO IS NEAREST (owner, 2026-12-27: "I still see some fps drop at end game"). One walk over the map that starts at
## every store at once and stops as soon as it has come to the place that is asked for. A distance field for each store
## says the same, but in a town with 14 of them that was 40 to 70 ms in the step after every building and every wall
## that fell. The full order of all doors (drop_order) still uses the fields.
class Near extends RefCounted:
	var made_of := []
	var ids: Array = []
	var points: Array = []
	## Steps from each cell to the nearest store (-1: not walked to yet), and which stores are that near, one bit each.
	var dist := PackedInt32Array()
	var who := PackedInt64Array()
	var rim := PackedInt32Array()
	var at := 0
	var found := {}

	## The edge of the map is always solid, so a step never leaves it. A cell is asked for when all of its distance is done.
	func steps_to(mask: PackedByteArray, cell: int) -> int:
		while dist[cell] < 0 and not rim.is_empty():
			var next := PackedInt32Array()
			var step := at + 1
			for i in rim:
				var from := who[i]
				for j in [i - 1, i + 1, i - WIDTH, i + WIDTH]:
					if mask[j] != 0:
						continue
					if dist[j] < 0:
						dist[j] = step
						who[j] = from
						next.append(j)
					elif dist[j] == step:
						who[j] |= from
			rim = next
			at = step
		return dist[cell]

## More stores than bits: then the long way (_order).
const MOST_NEAR := 62

static func _near(sim, hubs_only: bool) -> Near:
	var town = sim.settlement
	var grid: AStarGrid2D = town.worker_nav
	var key := "near_hubs" if hubs_only else "near"
	var made_of := [sim.inventory.get_instance_id(), sim.inventory.doors]
	var near: Near = grid.get_meta(key) if grid.has_meta(key) else null
	if near != null and near.made_of == made_of:
		return near
	near = Near.new()
	near.made_of = made_of
	near.ids = sim.inventory.holder_ids().filter(func(id): return is_hub(str(id)) or (not hubs_only and is_drop_point(str(id))))
	near.points = near.ids.map(func(id): return point_of(sim, str(id)))
	near.dist.resize(WIDTH * HEIGHT)
	near.dist.fill(-1)
	near.who.resize(WIDTH * HEIGHT)
	for i in mini(near.ids.size(), MOST_NEAR):
		var start := _walkable_near(town, grid, near.points[i])
		if start.x > -9999:
			var cell := _index(start)
			if near.dist[cell] < 0:
				near.dist[cell] = 0
				near.rim.append(cell)
			near.who[cell] |= 1 << i
	grid.set_meta(key, near)
	return near

## The store nearest to a point: by steps, then in a straight line, then the older one. The same as the first of ranked().
static func _first(sim, to: Vector3, hubs_only: bool) -> String:
	var near := _near(sim, hubs_only)
	var key := Vector2i(roundi(to.x * 100.0), roundi(to.z * 100.0))
	if near.found.has(key):
		return near.found[key]
	var best := ""
	if near.ids.size() > MOST_NEAR:
		best = str(ranked(sim, to, near.ids)[0])
	else:
		var grid: AStarGrid2D = sim.settlement.worker_nav
		var cell := _walkable_near(sim.settlement, grid, to)
		var those := -1 # nobody walks there: all of them, in a straight line
		if cell.x > -9999 and near.steps_to(_solid(grid), _index(cell)) >= 0:
			those = near.who[_index(cell)]
		var best_line := INF
		for i in near.ids.size():
			if those & (1 << i) == 0:
				continue
			var line: float = Rules.planar_delta(to, near.points[i]).length()
			if line < best_line:
				best_line = line
				best = str(near.ids[i])
	if near.found.size() >= 1024:
		near.found.clear()
	near.found[key] = best
	return best

## Every door near a point: hubs and Drop points nearest first, then any other holder (Camps) nearest first.
## The order only depends on the layout and the holders, so it is kept with the distance fields (dropped
## when navigation is rebuilt) per destination point and holder list: the job board asks every pass.
static func drop_order(sim, near: Vector3) -> Array:
	return _order(sim, near)

static func _order(sim, to: Vector3) -> Array:
	var holders: Array = sim.inventory.holder_ids()
	var grid: AStarGrid2D = sim.settlement.worker_nav
	if not grid.has_meta("hub_orders") or grid.get_meta("hub_orders")["of"] != holders:
		grid.set_meta("hub_orders", _new_orders(sim, holders, grid))
	var orders: Dictionary = grid.get_meta("hub_orders")
	var key := Vector2i(roundi(to.x * 100.0), roundi(to.z * 100.0))
	if orders["to"].has(key):
		return orders["to"][key]
	# From here every store is as far as it was on the map before: then the order is the same too.
	var cell := _walkable_near(sim.settlement, grid, to)
	var steps := PackedInt32Array()
	if cell.x > -9999:
		var at := _index(cell)
		for id in orders["hubs"]:
			steps.append(_field(sim, id)[at])
	var was: Array = orders["before"].get(key, [])
	var order: Array = was[0] if not was.is_empty() and was[1] == cell and was[2] == steps else ranked(sim, to, orders["hubs"]) + ranked(sim, to, orders["others"], false)
	if orders["to"].size() >= 512:
		orders["to"].clear()
		orders["found"].clear()
	orders["to"][key] = order
	orders["found"][key] = [order, cell, steps]
	return order

static func _new_orders(sim, holders: Array, grid: AStarGrid2D) -> Dictionary:
	var hubs: Array = []
	var others: Array = []
	for id in holders:
		if is_hub(str(id)) or is_drop_point(str(id)):
			hubs.append(id)
		else:
			others.append(id)
	var doors: Array = holders.map(func(id): return point_of(sim, str(id)))
	var old: Dictionary = grid.get_meta("orders_old", {})
	var same: bool = old.get("of") == holders and old.get("doors") == doors
	return {"of": holders, "doors": doors, "hubs": hubs, "others": others, "to": {}, "found": {}, "before": old["found"] if same else {}}

## The nearest door to put a load away at; "" when storage has no room for at least `qty`.
static func drop_target(sim, near: Vector3, qty: int = 1) -> String:
	if sim.inventory.free_storage() < maxi(1, qty):
		return ""
	return _first(sim, near, false)

## Hub card: the buildings that use this hub (it is their nearest hub). {"stations": n, "houses": n, "camps": n}
static func users_of(sim, hub: String) -> Dictionary:
	var out := {"stations": 0, "houses": 0, "camps": 0}
	for sid in sim.machine_ids():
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
		parts.append("%d workplace%s" % [int(u["stations"]), "" if int(u["stations"]) == 1 else "s"])
	if int(u["houses"]) > 0:
		parts.append("%d house%s" % [int(u["houses"]), "" if int(u["houses"]) == 1 else "s"])
	if int(u["camps"]) > 0:
		parts.append("%d Camp%s" % [int(u["camps"]), "" if int(u["camps"]) == 1 else "s"])
	return ("Nearest store for " + " · ".join(parts)) if not parts.is_empty() else "No building is nearest to it yet"
