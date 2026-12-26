extends RefCounted
## A WHOLE SIDE OF WALLS IN ONE GO (owner, 2026-12-23: "I want to pick a side and then just auto build it"). A side is
## every outer edge of the owned land that looks that way, however uneven the land is. Its line stands on the outermost
## cells, or where the pieces already standing there are, with one gate at the shortest way to the HQ. What stands is
## kept, what cannot take a wall is left out, and what the goods or the free building places do not reach waits in
## the plans. When land is claimed later, sim_borders moves all of it out as it moves everything else.
const Settlement = preload("res://scripts/systems/settlement.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Borders = preload("res://scripts/sim/sim_borders.gd")
const SIDES := {"north": Vector2i.UP, "east": Vector2i.RIGHT, "south": Vector2i.DOWN, "west": Vector2i.LEFT}
## The gate is looked for among this many places nearest to the HQ.
const GATE_TRIES := 10
## Raising a side leaves this many building places for everything else.
const KEEP_FREE := 4

## One side of one square of land is what the player picks (owner, 2026-12-23: "i would rather pick a specific side of
## the square not the entire north"). ALL as the square means the whole side of the land.
const ALL := Vector2i(-99, -99)

## Every open side of every owned square, from the HQ outward: [{id, section, way}].
static func list(town) -> Array:
	var out: Array = []
	for s in town.owned:
		for name in SIDES:
			if Valley.valid_section(s + SIDES[name]) and not town.owned.has(s + SIDES[name]):
				out.append({"id": "%d_%d_%s" % [s.x, s.y, name], "section": s, "way": SIDES[name], "name": name})
	out.sort_custom(func(a, b): return [(a["section"] - Vector2i(1, 1)).length_squared(), a["id"]] < [(b["section"] - Vector2i(1, 1)).length_squared(), b["id"]])
	return out

## The square in such an id, ALL for anything else.
static func square_of(id: String) -> Vector2i:
	var parts := id.split("_")
	return Vector2i(int(parts[0]), int(parts[1])) if parts.size() == 3 else ALL

## id -> "" (something is missing), "waits" or "stands". Cheap: no way is searched.
static func states(town) -> Dictionary:
	var pieces := _pieces(town)
	var rows := {}
	for name in SIDES:
		rows[name] = edge(town, SIDES[name])
	var out := {}
	for one in list(town):
		var lanes: Array = rows[one["name"]]
		var row := _row(town, pieces, lanes.filter(func(lane): return lane["section"] == one["section"]), _depths(town, pieces, lanes, one["way"]), one["way"])
		var rising: bool = row["stands"].any(func(b): return _rises(town, b["anchor"]))
		out[one["id"]] = "" if not row["free"].is_empty() else ("waits" if not row["waits"].is_empty() or rising else "stands")
	return out

## The outermost cell of every place along that side: [{cell, run, section}]. Land that already touches the end of the valley
## has nothing to keep out there.
static func edge(town, way: Vector2i) -> Array:
	var sections: Array = town.owned.keys().filter(func(s): return Valley.valid_section(s + way) and not town.owned.has(s + way))
	var along := Vector2i(absi(way.y), absi(way.x))
	sections.sort_custom(func(a, b): return _dot(a, way) > _dot(b, way) or _dot(a, way) == _dot(b, way) and _dot(a, along) < _dot(b, along))
	var out: Array = []
	var run := -1
	var last := Vector2i(-99, -99)
	for s in sections:
		if s != last + along:
			run += 1
		last = s
		var corner: Vector2i = s * Settlement.SECTION + Vector2i(Settlement.SECTION - 1 if way.x > 0 else 0, Settlement.SECTION - 1 if way.y > 0 else 0)
		for i in Settlement.SECTION:
			out.append({"cell": corner + along * i, "run": run, "section": s})
	return out

static func _dot(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.x + a.y * b.y

## What that side needs and what stands there. Read only.
## missing: [{kind, anchor}] the gate first, then outward from it; stands: finished pieces; waits: sites and plans.
static func view(sim, way: Vector2i, section: Vector2i = ALL) -> Dictionary:
	var town = sim.settlement
	var pieces := _pieces(town)
	var lanes := edge(town, way)
	var depth := _depths(town, pieces, lanes, way)
	var row := _row(town, pieces, lanes if section == ALL else lanes.filter(func(lane): return lane["section"] == section), depth, way)
	var free: Array = row["free"]
	var stands: Array = row["stands"]
	var waits: Array = row["waits"]
	var line: Array = row["line"]
	# One gate is enough for all squares that look the same way; more are the player's choice.
	var gate: bool = row["gate"] or section != ALL and _row(town, pieces, lanes, depth, way)["gate"]
	var entry := Vector2i(-99, -99) if gate else _gate_place(town, free, pieces, way)
	var from: Vector2i = entry if entry.x > -99 else (free[0] if not free.is_empty() else Vector2i.ZERO)
	free.sort_custom(func(a, b): return (a - from).length_squared() < (b - from).length_squared())
	var missing: Array = free.map(func(c): return {"kind": "gate" if c == entry else "wall", "anchor": c})
	var price := {}
	for p in missing:
		_add(price, town.price(p["kind"], p["anchor"]))
	return {"way": way, "missing": missing, "stands": stands, "waits": waits, "line": line, "price": price, "raise": _raise(town, stands),
		"rising": stands.filter(func(b): return b["kind"] in Settlement.LINE_KINDS and _rises(town, b["anchor"])).size()}

static func _row(town, pieces: Dictionary, lanes: Array, depth: Dictionary, way: Vector2i) -> Dictionary:
	var free: Array = []
	var stands: Array = []
	var waits: Array = []
	var line: Array = []
	var gate := false
	for lane in lanes:
		var at: int = depth[lane["run"]]
		var cell: Vector2i = lane["cell"]
		var found := {}
		for d in [at, at - 1, at + 1, 0]:
			# A piece further in counts unless it stands in the row of another side.
			if d >= 0 and found.is_empty() and (d == 0 or not town.is_edge(cell - way * d)):
				found = pieces.get(cell - way * d, {})
		if not found.is_empty():
			line.append(found["item"]["anchor"])
			gate = gate or found["item"]["kind"] == "gate"
			var list: Array = stands if found["state"] == "stands" else waits
			if not list.has(found["item"]):
				list.append(found["item"])
		elif not town.reserved.has(cell) and not town.occupied.has(cell):
			line.append(cell)
			free.append(cell)
	return {"free": free, "stands": stands, "waits": waits, "line": line, "gate": gate}

static func _add(sum: Dictionary, more: Dictionary) -> void:
	for good in more:
		sum[good] = int(sum.get(good, 0)) + int(more[good])

## Every piece of defence by the cells it stands on.
static func _pieces(town) -> Dictionary:
	var out := {}
	for list in [["stands", town.buildings], ["waits", town.sites], ["waits", town.plans]]:
		for item in list[1]:
			if town.is_defence(item["kind"]) and not item.get("upgrade", false):
				for c in item["cells"]:
					out[c] = {"item": item, "state": list[0]}
	return out

## How deep in the land the line of each run stands: where most of its walls are now, else at the very edge.
static func _depths(town, pieces: Dictionary, lanes: Array, way: Vector2i) -> Dictionary:
	var count := {}
	for lane in lanes:
		if not count.has(lane["run"]):
			count[lane["run"]] = []
			count[lane["run"]].resize(Borders.DEPTH + 1)
			count[lane["run"]].fill(0)
		for d in Borders.DEPTH + 1:
			var c: Vector2i = lane["cell"] - way * d
			var piece: Dictionary = pieces.get(c, {})
			if not piece.is_empty() and (d == 0 or not town.is_edge(c)) and piece["item"]["kind"] in Settlement.LINE_KINDS:
				count[lane["run"]][d] += 1
	var out := {}
	for run in count:
		var best := 0
		for d in Borders.DEPTH + 1:
			if count[run][d] > count[run][best]:
				best = d
		out[run] = best
	return out

## The place with the shortest walk to the HQ, not at a corner and not beside a building (its elbow room would close it).
static func _gate_place(town, free: Array, pieces: Dictionary, way: Vector2i) -> Vector2i:
	var along := Vector2i(absi(way.y), absi(way.x))
	var beside := func(c: Vector2i) -> int:
		var worst := 0
		for d in [-1, 1]:
			var next: Vector2i = c + along * d
			if not town.owned.has(town.section_of(next)):
				worst = 2
			elif town.occupied.has(next) and pieces.get(next, {}).is_empty():
				worst = 2
		return worst
	# On uneven land the part that lies furthest out: that is where people go.
	var front: int = free.reduce(func(far, c): return maxi(far, _dot(town.section_of(c), way)), -99)
	var extra := func(c: Vector2i) -> float: return 100.0 * float(beside.call(c)) + 2.0 * Valley.SECTION_SIZE * float(front - _dot(town.section_of(c), way))
	var near := free.duplicate()
	var away := func(c: Vector2i) -> float: return (town.cell_center(c) - town.HQ).length() + extra.call(c)
	near.sort_custom(func(a, b): return away.call(a) < away.call(b))
	var best := Vector2i(-99, -99)
	var shortest := INF
	for c in near.slice(0, GATE_TRIES):
		var inside: Vector3 = town.cell_center(c - way)
		var route: Array = town.path(town.HQ, inside, town.nav)
		var length: float = (town.route_length(town.HQ, route) if not route.is_empty() else 1000.0) + extra.call(c)
		if length < shortest - 0.01:
			shortest = length
			best = c
	return best

## Being built on, or in line for its next level.
static func _rises(town, anchor: Vector2i) -> bool:
	return town.site_at(anchor) >= 0 or town.raises.any(func(row): return row["anchor"] == anchor)

## The lowest pieces of the side and what one level more costs for all of them.
static func _raise(town, stands: Array) -> Dictionary:
	var lowest := 99
	var rows: Array = []
	var busy := {}
	for site in town.sites:
		busy[site["anchor"]] = true
	for row in town.raises:
		busy[row["anchor"]] = true
	for item in stands:
		var level := int(item.get("level", 1))
		if not item["kind"] in Settlement.LINE_KINDS or level >= town.max_level(item["kind"]) or busy.has(item["anchor"]):
			continue
		if level < lowest:
			lowest = level
			rows.clear()
		if level == lowest:
			rows.append(item)
	var price := {}
	for item in rows:
		_add(price, town.price(item["kind"], item["anchor"], lowest + 1))
	return {"level": lowest + 1, "anchors": rows.map(func(b): return b["anchor"]), "price": price}

## Builds what is missing. Every piece is paid for by itself (its goods are set aside, never the protected reserve);
## the rest are plans. Returns the places it started or planned.
static func build(sim, way: Vector2i, section: Vector2i = ALL) -> Array:
	var town = sim.settlement
	var missing: Array = view(sim, way, section)["missing"]
	var cells: Array = missing.map(func(p): return p["anchor"])
	for c in cells:
		if town.node_cells.has(c):
			sim.fields.step_aside(c, cells)
	var actors: Array = sim.actor_points()
	var open: int = town.line_sites()
	var done: Array = []
	for p in missing:
		var check: Dictionary = town.preview(p["kind"], p["anchor"], false, actors)
		var someone: bool = str(check.get("reason", "")) == Settlement.SOMEBODY
		if someone: # they walk on: this piece waits a moment
			check = town.preview(p["kind"], p["anchor"], false)
		if not check["ok"]:
			continue
		if not someone and open < Settlement.LINE_SITES and town.sites.size() < Settlement.MAX_SAVED_SITES and town.can_fund(p["kind"], p["anchor"]):
			if not town._start_site(p["kind"], p["anchor"], false, check):
				continue
			open += 1
		else:
			town._add_plan(p["kind"], p["anchor"], false, check)
		done.append(p["anchor"])
	sim.sync_sites()
	town.last_result = "" if not done.is_empty() else "No room here"
	return done

## As long as nothing was brought to any of these places, all of them can be taken back at once.
static func can_undo(sim, anchors: Array) -> bool:
	var town = sim.settlement
	var found := false
	for a in anchors:
		var at: int = town.site_at(a)
		if at >= 0:
			if town.sites[at].get("upgrade", false) or not sim.site_removal_preview(town.sites[at]["id"])["undo"]:
				return false
			found = true
		elif town.building_at(a) >= 0:
			return false
		elif str(town.occupied.get(a, "")) == "plan":
			found = true
	return found

static func undo(sim, anchors: Array) -> bool:
	if not can_undo(sim, anchors):
		sim.settlement.last_result = "Building has begun"
		return false
	var town = sim.settlement
	for a in anchors:
		for plan in town.plans.duplicate():
			if plan["anchor"] == a:
				town.cancel_plan(plan["id"])
		var at: int = town.site_at(a)
		if at >= 0:
			sim.cancel_site(town.sites[at]["id"])
	town.last_result = ""
	return true

## One level more for the lowest pieces: at once what goods and free building places allow, the rest stands in line.
## Returns how many.
static func raise(sim, way: Vector2i, section: Vector2i = ALL) -> int:
	var town = sim.settlement
	var started := 0
	for anchor in view(sim, way, section)["raise"]["anchors"]:
		if town.sites.size() < Settlement.MAX_SAVED_SITES - KEEP_FREE and town.place_upgrade_site(anchor) or town.wait_raise(anchor):
			started += 1
	if started > 0:
		sim.sync_sites()
		town.last_result = ""
	return started
