extends RefCounted
## Read-only suggestions and facts for the placement view.
const Rules := preload("res://scripts/core/slice_rules.gd")
const Content := preload("res://scripts/core/content.gd")
const Hubs := preload("res://scripts/sim/sim_hubs.gd")
const COMPARISON_RADIUS := 16.0
const FRAME_BUDGET_US := 2200

var sim
var kind := ""
var rotated := false
var anchor := Vector2i.ZERO
var current: Dictionary = {}
var better: Dictionary = {}
var finished := false
var _cache: Dictionary = {}
var _cells: Array[Vector2i] = []
var _cursor := 0
var _preview: Dictionary = {}
var _best: Dictionary = {}
var _context: Array = []
var _next_context_check := 0
var _inputs: Array[Vector3] = []
var _stores: Array[Vector3] = []
var _posts: Array[Vector3] = []
var _needs_input := false
var _speed := 1.0

static func nearby_cells(sim, origin: Vector3, radius: float = INF) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var rows: Array = []
	for section in sim.settlement.owned:
		for x in range(8):
			for y in range(8):
				var cell: Vector2i = section * 8 + Vector2i(x, y)
				var away: float = Rules.planar_delta(origin, sim.settlement.cell_center(cell)).length_squared()
				if away <= radius * radius:
					rows.append([away, cell])
	rows.sort_custom(func(a: Array, b: Array): return a[0] < b[0])
	for row in rows:
		cells.append(row[1])
	return cells

static func starting_spot(sim, kind: String, rotated: bool, actors: Array) -> Dictionary:
	var candidates := nearby_cells(sim, sim.hero.position)
	if kind == "camp":
		return _best_camp(sim, candidates, rotated, actors)
	if sim.settlement.is_defence(kind):
		var edge := candidates.filter(func(c): return sim.settlement.is_edge(c))
		if kind in sim.settlement.ON_WALL: # on top of a wall that stands or is on its way, else in its place in the row
			var walls := edge.filter(func(c): return sim.settlement.has_wall(c))
			edge = walls + edge.filter(func(c): return not walls.has(c))
		for cell in edge:
			var preview: Dictionary = sim.settlement.preview(kind, cell, rotated, actors, true)
			if preview["ok"]:
				return {"cell": cell, "preview": preview}
		return {}
	# First where nothing grows: on land this machine likes, then anywhere; then over a tree, if need be.
	var clear := candidates.filter(func(c): return not grows_on(sim, kind, c, rotated))
	var liked := clear.filter(func(c): return sim.land.at_home(kind, sim.settlement.section_of(c)) and Rules.planar_delta(sim.hero.position, sim.settlement.cell_center(c)).length() <= LIKED_WITHIN)
	for list in [liked, clear, candidates]:
		for cell in list:
			var preview: Dictionary = sim.settlement.preview(kind, cell, rotated, actors, true)
			if preview["ok"]:
				return {"cell": cell, "preview": preview}
	return {}

## Where a tap puts a wall, gate or tower: the touched cell at the edge, else the nearest one where it fits.
static func edge_near(sim, kind: String, point: Vector3, cell: Vector2i) -> Vector2i:
	if sim.settlement.is_edge(cell) and sim.settlement.owned.has(sim.settlement.section_of(cell)):
		return cell
	for c in nearby_cells(sim, point):
		if sim.settlement.is_edge(c) and sim.settlement._footprint_preview(kind, c, false)["ok"]:
			return c
	return cell

const LIKED_WITHIN := 24.0
static func grows_on(sim, kind: String, cell: Vector2i, rotated: bool) -> bool:
	return sim.settlement.footprint(kind, cell, rotated).any(func(c): return sim.settlement.node_cells.has(c))

static func camp_reach(sim, access: Vector3) -> Dictionary:
	var radius: float = sim.settlement.level_spec("camp", 1).get("reach", 12.0)
	return {"center": access, "radius": radius, "contents": sim.fields.contents_in_reach(access, radius)}

static func _best_camp(sim, candidates: Array[Vector2i], rotated: bool, actors: Array) -> Dictionary:
	var live: Array[Dictionary] = []
	for id in sim.fields.order:
		if sim.fields.gatherable(id):
			live.append(sim.fields.nodes[id])
	var radius: float = sim.settlement.level_spec("camp", 1).get("reach", 12.0)
	var ranked: Array[Dictionary] = []
	for index in range(candidates.size()):
		var cell := candidates[index]
		var rect: Rect2 = sim.settlement.building_rect(sim.settlement.footprint("camp", cell, rotated))
		var center := rect.get_center()
		# Every candidate door lies at most a half-width plus 2.25 m of
		# clearance and one navigation snap from the footprint center.
		var door_limit := maxf(rect.size.x, rect.size.y) * 0.5 + 3.0
		var upper := _raw_units(live, Vector3(center.x, 0, center.y), radius + door_limit)
		ranked.append({"cell": cell, "upper": upper, "index": index})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary):
		return a["index"] < b["index"] if a["upper"] == b["upper"] else a["upper"] > b["upper"])
	var best: Dictionary = {}
	var best_units := -1
	var best_index := candidates.size()
	for candidate in ranked:
		if candidate["upper"] < best_units or (candidate["upper"] == best_units and candidate["index"] >= best_index):
			continue
		var preview: Dictionary = sim.settlement.preview("camp", candidate["cell"], rotated, actors, true)
		if not preview["ok"]:
			continue
		var units := _raw_units(live, preview["access"], radius)
		if units > best_units or (units == best_units and candidate["index"] < best_index):
			best_units = units
			best_index = candidate["index"]
			best = {"cell": candidate["cell"], "preview": preview}
	return best

## Where the next one of a kind goes after `last`: on in the same line, else the nearest place beside it.
## {cell, preview, rotated} or {}.
static func next_spot(sim, kind: String, rotated: bool, last: Vector2i, step: Vector2i, actors: Array) -> Dictionary:
	var cells: Array = nearby_cells(sim, sim.settlement.cell_center(last))
	if step != Vector2i.ZERO:
		cells.push_front(last + step)
	elif not kind in sim.settlement.LINE_KINDS: # first where nothing grows
		var bare := func(cell): return not sim.settlement.footprint(kind, cell, rotated).any(func(c): return sim.settlement.node_cells.has(c))
		cells = cells.filter(bare) + cells.filter(func(cell): return not bare.call(cell))
	for who in [actors, []]:
		for cell in cells:
			var preview: Dictionary = sim.settlement.preview(kind, cell, rotated, who, true)
			if preview["ok"]:
				return {"cell": cell, "preview": preview, "rotated": rotated}
	return {}

static func _raw_units(nodes: Array[Dictionary], center: Vector3, radius: float) -> int:
	var total := 0
	for node in nodes:
		if Rules.planar_delta(center, node["point"]).length_squared() <= radius * radius:
			total += int(node["units"])
	return total

## Cache as long as the layout, live sources and road weights match the session.
func begin(world, building: String, turn: bool) -> void:
	sim = world
	kind = building
	rotated = turn
	_speed = float(sim.config["workers"]["speed"])
	_context = []
	current = {}
	better = {}
	_next_context_check = 0
	_cache.clear()

func target(cell: Vector2i, preview: Dictionary) -> void:
	anchor = cell
	_preview = preview
	_cells = nearby_cells(sim, sim.settlement.cell_center(cell), COMPARISON_RADIUS)
	_cursor = 0
	current = {}
	better = {}
	_best = {}
	finished = false

## One current cell plus as many comparisons as the frame budget permits.
func advance(actors: Array) -> void:
	var now := Time.get_ticks_msec()
	if now >= _next_context_check:
		_next_context_check = now + 150
		var context := _route_context()
		if context != _context:
			_cache.clear()
			target(anchor, _preview if _context.is_empty() else {})
			_context = context
	if finished:
		if _cache.has(anchor):
			current = _with_clearance(_cache[anchor], actors)
		if not _best.is_empty() and _best["cell"] != anchor:
			var live_best := _with_clearance(_best, actors)
			better = live_best if is_finite(live_best["total"]) else {}
		return
	var deadline := Time.get_ticks_usec() + FRAME_BUDGET_US
	if current.is_empty():
		current = _measure(anchor, actors, _preview)
		_preview = {}
		_best = current if is_finite(current["total"]) else {}
	while _cursor < _cells.size() and Time.get_ticks_usec() < deadline:
		var cell := _cells[_cursor]
		_cursor += 1
		if cell == anchor:
			continue
		var candidate := _measure(cell, actors)
		if is_finite(candidate["total"]) and (_best.is_empty() or candidate["total"] < _best["total"]):
			_best = candidate
	finished = _cursor >= _cells.size()
	better = _best if not _best.is_empty() and _best["cell"] != anchor else {}

func _measure(cell: Vector2i, actors: Array, preview: Dictionary = {}) -> Dictionary:
	if cell != anchor and grows_on(sim, kind, cell, rotated):
		return {"cell": cell, "total": INF}
	if not _cache.has(cell):
		var base := preview
		if base.is_empty():
			base = sim.settlement.preview(kind, cell, rotated, actors, true)
		var result := {"cell": cell, "total": INF}
		if base.get("ok", false):
			var door: Vector3 = base["access"]
			var grid: AStarGrid2D = base["routes"]
			var inputs := _inputs
			if kind == "camp":
				inputs = _camp_inputs(door)
			var input := _shortest(door, inputs, grid) if _needs_input else 0.0
			var storage := _shortest(door, _stores, grid)
			var post := _shortest(door, _posts, grid)
			result.merge({"total": input + storage, "input": input, "needs_input": _needs_input, "storage": storage,
				"post": post, "uses_post": not _posts.is_empty(), "rect": base["rect"]}, true)
		# A preview can fail temporarily because a worker is beside the ghost.
		if base.get("reason") in ["Somebody is in the way", "Somebody would be shut in"]:
			return result
		_cache[cell] = result
	return _with_clearance(_cache[cell], actors)

func _with_clearance(row: Dictionary, actors: Array) -> Dictionary:
	if row.has("rect"):
		var clearance: Rect2 = row["rect"].grow(0.8)
		for actor in actors:
			if clearance.has_point(Vector2(actor.x, actor.z)):
				return {"cell": row["cell"], "total": INF}
	return row

func _route_context() -> Array:
	var spec: Dictionary = sim.settlement.spec(kind)
	# What it will make when built: not a recipe a skill has replaced.
	var recipes: Array = spec.get("recipes", []).filter(func(id): return sim.skills.recipe_open(id) and not sim.skills.recipe_replaced(id))
	var recipe := Content.recipe(sim.config["content"], recipes[0]) if not recipes.is_empty() else {}
	var inputs: Dictionary = recipe.get("inputs", {})
	var traded: Array = recipe.get("outputs", {}).keys() + inputs.keys()
	if kind == "camp":
		traded = ["wood", "scrap", "food"]
	_needs_input = kind == "camp" or not inputs.is_empty()
	var supplies: Dictionary = {}
	var stores: Dictionary = {}
	var posts: Dictionary = {}
	for id in sim.inventory.holder_ids():
		var point: Vector3 = sim.job_board.holder_point(id)
		if Hubs.is_hub(str(id)):
			stores[point] = true
		var stock: Dictionary = sim.inventory.holder_stock(id)
		for good in inputs:
			if int(stock.get(good, 0)) > 0:
				supplies[point] = true
	for station in sim.stations.values():
		for good in station.recipe_out:
			if inputs.has(good):
				supplies[station.point] = true
	if not inputs.is_empty():
		for id in sim.fields.order:
			if inputs.has(sim.fields.nodes[id]["kind"]) and sim.fields.gatherable(id):
				supplies[sim.fields.stand_point(id)] = true
	var active_route := false
	for route in sim.neighbors.routes:
		for st in route["stops"]:
			for e in st["load"] + st["unload"]:
				if str(e["good"]) in traded:
					active_route = true
	if active_route:
		for building in sim.settlement.buildings:
			if building["kind"] == "trading_post":
				posts[building["access"]] = true
	_inputs.assign(supplies.keys())
	_stores.assign(stores.keys())
	_posts.assign(posts.keys())
	return [sim.settlement.revision, sim.fields.revision, sim.settlement.path_scale, _inputs.duplicate(), _stores.duplicate(), _posts.duplicate()]

func _camp_inputs(door: Vector3) -> Array[Vector3]:
	var radius: float = sim.settlement.level_spec("camp", 1).get("reach", 12.0)
	var points: Dictionary = {}
	for id in sim.fields.order:
		if sim.fields.gatherable(id) and sim.fields._in_reach(id, door, radius):
			points[sim.fields.stand_point(id)] = true
	var result: Array[Vector3] = []
	result.assign(points.keys())
	return result

func _shortest(origin: Vector3, points: Array[Vector3], grid: AStarGrid2D) -> float:
	var best := INF
	for point in points:
		if Rules.planar_delta(origin, point).length_squared() >= best * best:
			continue # A lower bound for pruning. Only measured worker paths can supply the result.
		var route: Array = sim.settlement.path(origin, point, grid)
		if not route.is_empty():
			best = minf(best, sim.settlement.route_length(origin, route))
	return best / _speed
