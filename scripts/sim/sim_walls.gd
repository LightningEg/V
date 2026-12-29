extends RefCounted
## A WHOLE SIDE OF WALLS IN ONE GO (owner, 2026-12-23: "I want to pick a side and then just auto build it"). A side is
## every outer edge of the owned land that looks that way, however uneven the land is. Its line stands on the outermost
## cells, or where the pieces already standing there are, with one gate at the shortest way to the HQ. What stands is
## kept, what cannot take a wall is left out, and what the goods or the free building places do not reach waits in
## the plans. When land is claimed later, sim_borders moves all of it out as it moves everything else.
## A side comes ready made (owner, 2026-12-27: "if I build a side, it comes premade with a gate in the middle and two
## towers on the side", "put them like 6 cells away from each other", "calculate the optimal one where they would cover
## each other"): see `ready_made`. Without a kind of tower it is walls and one gate, as before.
const Settlement = preload("res://scripts/systems/settlement.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Borders = preload("res://scripts/sim/sim_borders.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const SIDES := {"north": Vector2i.UP, "east": Vector2i.RIGHT, "south": Vector2i.DOWN, "west": Vector2i.LEFT}
## The gate is looked for among this many places nearest to the HQ.
const GATE_TRIES := 10
## Two towers of a side stand at most this many cells apart, and at least so many that the gate fits between.
const TOWERS_APART := 6
const TOWERS_CLOSE := 2
## An attacker who strikes a tower stands this far outside the middle of the wall (metres).
const AT_THE_WALL := 1.5
const NONE := Vector2i(-99, -99)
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

## What every look at one and the same town shares: its pieces, its gates and towers, and for each way it looks the
## places along that side. Made once for all the sides that are looked at together.
static func book(town) -> Dictionary:
	return {"pieces": _pieces(town), "tops": _tops(town), "sides": {}}

static func _side_in(town, known: Dictionary, way: Vector2i) -> Dictionary:
	if not known["sides"].has(way):
		var lanes := whole(town, way)
		var squares := {}
		for lane in lanes:
			if not squares.has(lane["section"]):
				squares[lane["section"]] = []
			squares[lane["section"]].append(lane)
		var depth := _depths(town, known["pieces"], _straight(lanes), way)
		known["sides"][way] = {"lanes": lanes, "squares": squares, "depth": depth, "gate": _row(town, known["pieces"], lanes, depth, way)["gate"]}
	return known["sides"][way]

## From now on this piece counts as standing in line already.
static func _note(known: Dictionary, piece: Dictionary) -> void:
	var c: Vector2i = piece["anchor"]
	known["pieces"][c] = {"item": {"kind": piece["kind"], "anchor": c, "cells": [c]}, "state": "waits"}
	if piece["kind"] in Settlement.ON_WALL:
		known["tops"][c] = piece["kind"]

## id -> "" (something is missing), "waits" or "stands". Cheap: no way is searched.
static func states(town, known: Dictionary = {}) -> Dictionary:
	if known.is_empty():
		known = book(town)
	var busy := {}
	for item in town.sites + town.raises:
		busy[item["anchor"]] = true
	var out := {}
	for one in list(town):
		var line := _side_in(town, known, one["way"])
		var row := _row(town, known["pieces"], line["squares"].get(one["section"], []), line["depth"], one["way"])
		var rising: bool = row["stands"].any(func(b): return busy.has(b["anchor"]))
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
		var corner: Vector2i = Valley.first_cell(s) + Vector2i(Settlement.SECTION.x - 1 if way.x > 0 else 0, Settlement.SECTION.y - 1 if way.y > 0 else 0)
		for i in Settlement.SECTION.y if way.x != 0 else Settlement.SECTION.x:
			out.append({"cell": corner + along * i, "run": run, "section": s})
	return out

## The same with the inner corners the side ends in (settlement.is_bend): {.., "bend": true}. Both sides that meet there
## count it; whichever is built first closes it.
static func whole(town, way: Vector2i) -> Array:
	var lanes := edge(town, way)
	var along := Vector2i(absi(way.y), absi(way.x))
	var out := lanes.duplicate()
	for i in lanes.size():
		for step in [-along, along]:
			var c: Vector2i = lanes[i]["cell"] + step
			if town.section_of(c) != lanes[i]["section"] and town.is_bend(c):
				out.append({"cell": c, "run": lanes[i]["run"], "section": lanes[i]["section"], "bend": true})
	return out

static func _straight(lanes: Array) -> Array:
	return lanes.filter(func(lane): return not lane.has("bend"))

static func _dot(a: Vector2i, b: Vector2i) -> int:
	return a.x * b.x + a.y * b.y

## What that side needs and what stands there. Read only.
## missing: [{kind, anchor}] the gate first, then outward from it; stands: finished pieces; waits: sites and plans.
static func view(sim, way: Vector2i, section: Vector2i = ALL, tower: String = "", known: Dictionary = {}) -> Dictionary:
	var town = sim.settlement
	if known.is_empty():
		known = book(town)
	var pieces: Dictionary = known["pieces"]
	var side := _side_in(town, known, way)
	var lanes: Array = side["lanes"]
	var depth: Dictionary = side["depth"]
	var row := _row(town, pieces, lanes if section == ALL else side["squares"].get(section, []), depth, way)
	var free: Array = row["free"]
	var stands: Array = row["stands"]
	var waits: Array = row["waits"]
	var line: Array = row["line"]
	# One gate is enough for all squares that look the same way; more are the player's choice.
	var tops: Dictionary = known["tops"].duplicate()
	var gate: bool = row["gate"] or side["gate"] or _straight(lanes).any(func(lane): return tops.get(lane["cell"] - way * int(depth[lane["run"]]), "") == "gate")
	var extra := {}
	if tower != "":
		for s in _unique(lanes.map(func(lane): return lane["section"])):
			if section == ALL or s == section:
				ready_made(sim, _row(town, pieces, _straight(lanes).filter(func(lane): return lane["section"] == s), depth, way)["places"], way, tower, tops, extra)
	var entry := NONE if gate or tower != "" else _gate_place(town, free.filter(func(c): return not town.is_bend(c)), pieces, way)
	for c in extra:
		if extra[c] == "gate" and entry == NONE:
			entry = c
	var from: Vector2i = entry if entry.x > -99 else (free[0] if not free.is_empty() else Vector2i.ZERO)
	free.sort_custom(func(a, b): return (a - from).length_squared() < (b - from).length_squared())
	var missing: Array = free.map(func(c): return {"kind": extra.get(c, "gate" if c == entry else "wall"), "anchor": c})
	missing.append_array(extra.keys().filter(func(c): return not free.has(c)).map(func(c): return {"kind": extra[c], "anchor": c}))
	missing.sort_custom(func(a, b): return a["kind"] == "gate" and b["kind"] != "gate") # nobody is shut in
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
	var places: Array = [] # one for each lane, NONE where nothing can stand
	var gate := false
	for lane in lanes:
		var at: int = depth[lane["run"]]
		var cell: Vector2i = lane["cell"]
		var found := {}
		for d in [at, at - 1, at + 1, 0] if not lane.has("bend") else [0]:
			# A piece further in counts unless it stands in the row of another side.
			if d >= 0 and found.is_empty() and (d == 0 or not town.is_edge(cell - way * d)):
				found = pieces.get(cell - way * d, {})
		if not found.is_empty():
			line.append(found["item"]["anchor"])
			places.append(found["item"]["anchor"])
			gate = gate or found["item"]["kind"] == "gate"
			var list: Array = stands if found["state"] == "stands" else waits
			if not list.has(found["item"]):
				list.append(found["item"])
		elif not town.reserved.has(cell) and not town.occupied.has(cell):
			line.append(cell)
			free.append(cell)
			places.append(cell)
		else:
			places.append(NONE)
	return {"free": free, "stands": stands, "waits": waits, "line": line, "gate": gate, "places": places}

static func _unique(list: Array) -> Array:
	var out: Array = []
	for one in list:
		if not out.has(one):
			out.append(one)
	return out

## Every gate and tower, standing or to come: cell -> kind.
static func _tops(town) -> Dictionary:
	var out := {}
	for item in town.buildings + town.sites + town.plans:
		if item["kind"] in Settlement.ON_WALL:
			for c in item["cells"]:
				out[c] = item["kind"]
	return out

## The towers that can be built now.
static func towers(sim) -> Array:
	return Settlement.ON_WALL.filter(func(kind): return kind != "gate" and sim.settlement.has_blueprint(kind) and ReleaseGate.building_shown(sim, kind))

## How many cells two new towers of this kind may stand apart so that each still hits who strikes the other one.
static func apart(sim, tower: String) -> int:
	var reach: float = float(sim.settlement.level_spec(tower, 1)["range"]) * (1.0 + sim.skills.power("e_range"))
	var along := sqrt(maxf(0.0, reach * reach - AT_THE_WALL * AT_THE_WALL))
	return clampi(floori(along / Settlement.STEP), TOWERS_CLOSE, TOWERS_APART)

## The gate and the two towers of one side of one square. The gate goes in the middle, or stays where one is; a tower to
## each side of it, as far apart as they can be and still cover each other. What stands or is to come is kept, a tower
## near enough (of the next square, round the corner) serves for this side too. Adds cell -> kind to `extra` and `tops`.
static func ready_made(sim, places: Array, way: Vector2i, tower: String, tops: Dictionary, extra: Dictionary) -> void:
	var town = sim.settlement
	var middle := (places.size() - 1) * 0.5
	var order := range(places.size())
	order.sort_custom(func(a, b): return absf(a - middle) < absf(b - middle) or absf(a - middle) == absf(b - middle) and a < b)
	var takes := func(i: int) -> bool:
		return i >= 0 and i < places.size() and places[i] != NONE and not tops.has(places[i]) and not (town.building_at(places[i]) >= 0 and _rises(town, places[i]))
	var gate := -1
	for i in order:
		if gate < 0 and tops.get(places[i], "") == "gate":
			gate = i
	if gate < 0:
		for i in order:
			if gate < 0 and i > 0 and i < places.size() - 1 and takes.call(i) and town.owned.has(town.section_of(places[i] - way)) \
					and not town.path(town.HQ, town.cell_center(places[i] - way), town.nav).is_empty():
				gate = i
		if gate < 0:
			return
		tops[places[gate]] = "gate"
		extra[places[gate]] = "gate"
	var gap := apart(sim, tower)
	var near := mini(2, gap - 1)
	for dir in [-1, 1]:
		# An uneven gap has its longer half where the longer half of the wall is.
		var far := ceili(gap * 0.5) if (dir > 0) == (gate < middle) else floori(gap * 0.5)
		var goal := clampi(gate + dir * maxi(1, far), 0, places.size() - 1)
		if goal == gate:
			continue
		var there := false
		for i in places.size():
			var on_this_side: bool = signi(i - gate) == dir and absi(i - gate) <= far + 1
			there = there or on_this_side and not tops.get(places[i], "gate") == "gate"
		if places[goal] != NONE:
			for c in tops:
				there = there or tops[c] != "gate" and c != places[gate] and (c - places[goal]).length_squared() <= near * near and signi((c - places[gate]).x * absi(way.y) + (c - places[gate]).y * absi(way.x)) == dir
		if there:
			continue
		for i in [goal, goal - dir, goal + dir]:
			if i != gate and takes.call(i):
				tops[places[i]] = tower
				extra[places[i]] = tower
				break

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
	if free.is_empty():
		return NONE
	# On uneven land the part that lies furthest out: that is where people go.
	var front: int = free.reduce(func(far, c): return maxi(far, _dot(town.section_of(c), way)), -99)
	var extra := func(c: Vector2i) -> float: return 100.0 * float(beside.call(c)) + 2.0 * Valley.SECTION_SIZE.y * float(front - _dot(town.section_of(c), way))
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

## The same for every open side at once (owner, 2026-12-29: "give me a button that says build all"), or only for those of
## these squares: {missing, price, sides}. Each side knows what the ones before it bring, so a corner gets one tower.
static func all(sim, tower: String = "", squares: Array = []) -> Dictionary:
	var town = sim.settlement
	var known := book(town)
	var open := states(town, known)
	var missing: Array = []
	var price := {}
	var sides := 0
	for one in list(town):
		if open[one["id"]] != "" or not squares.is_empty() and not squares.has(one["section"]):
			continue
		var v := view(sim, one["way"], one["section"], tower, known)
		if v["missing"].is_empty():
			continue
		sides += 1
		for piece in v["missing"]:
			_note(known, piece)
			missing.append(piece)
		_add(price, v["price"])
	return {"missing": missing.filter(func(p): return p["kind"] == "gate") + missing.filter(func(p): return p["kind"] != "gate"), "price": price, "sides": sides}

static func build_all(sim, tower: String = "", squares: Array = []) -> Array:
	return _put(sim, all(sim, tower, squares)["missing"])

## Builds what is missing. Every piece is paid for by itself (its goods are set aside, never the protected reserve);
## the rest are plans. Returns the places it started or planned.
static func build(sim, way: Vector2i, section: Vector2i = ALL, tower: String = "") -> Array:
	return _put(sim, view(sim, way, section, tower)["missing"])

static func _put(sim, missing: Array) -> Array:
	var town = sim.settlement
	var cells: Array = missing.map(func(p): return p["anchor"])
	for c in cells:
		if town.node_cells.has(c):
			sim.fields.step_aside(c, cells)
	var actors: Array = sim.actor_points()
	var done: Array = town.place_line(missing, actors)
	if done.is_empty():
		done = _one_by_one(town, missing, actors)
	sim.sync_sites()
	town.last_result = "" if not done.is_empty() else "No room here"
	return done

## Something would close a way: each piece is looked at by itself, and the ones that do are left out.
static func _one_by_one(town, missing: Array, actors: Array) -> Array:
	var open: int = town.line_sites()
	var done: Array = []
	for p in missing:
		var check: Dictionary = town.preview(p["kind"], p["anchor"], false, actors)
		var someone: bool = str(check.get("reason", "")) == Settlement.SOMEBODY
		if someone: # they walk on: this piece waits a moment
			check = town.preview(p["kind"], p["anchor"], false)
		if not check["ok"]:
			continue
		var below: bool = p["kind"] in Settlement.ON_WALL and town.wall_coming(p["anchor"]) # it comes on top once that stands
		if not someone and not below and open < Settlement.LINE_SITES and town.sites.size() < Settlement.MAX_SAVED_SITES and town.can_fund(p["kind"], p["anchor"]):
			if not town._start_site(p["kind"], p["anchor"], false, check):
				continue
			open += 1
		else:
			town._add_plan(p["kind"], p["anchor"], false, check)
		done.append(p["anchor"])
	return done

## As long as nothing was brought to any of these places, all of them can be taken back at once.
static func can_undo(sim, anchors: Array) -> bool:
	var town = sim.settlement
	var found := false
	for a in anchors:
		var at: int = town.site_at(a)
		if at >= 0:
			var on_top: bool = town.sites[at]["kind"] in Settlement.ON_WALL and int(town.sites[at].get("level_to", 0)) == 1
			if town.sites[at].get("upgrade", false) and not on_top or not sim.site_removal_preview(town.sites[at]["id"])["undo"]:
				return false
			found = true
		elif str(town.occupied.get(a, "")) == "plan":
			found = true
		elif town.building_at(a) >= 0:
			return false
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
	return _raise_these(sim, view(sim, way, section)["raise"]["anchors"])

## The lowest pieces of all sides together: {level, anchors, price}.
static func all_raise(town) -> Dictionary:
	var known := book(town)
	var stands := {}
	for one in list(town):
		var line := _side_in(town, known, one["way"])
		for item in _row(town, known["pieces"], line["squares"].get(one["section"], []), line["depth"], one["way"])["stands"]:
			stands[item["anchor"]] = item
	return _raise(town, stands.values())

static func raise_all(sim) -> int:
	return _raise_these(sim, all_raise(sim.settlement)["anchors"])

static func _raise_these(sim, anchors: Array) -> int:
	var town = sim.settlement
	var started := 0
	for anchor in anchors:
		if town.sites.size() < Settlement.MAX_SAVED_SITES - KEEP_FREE and town.place_upgrade_site(anchor) or town.wait_raise(anchor):
			started += 1
	if started > 0:
		sim.sync_sites()
		town.last_result = ""
	return started
