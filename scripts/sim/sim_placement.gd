extends RefCounted
## Read-only suggestions and facts for the placement view.
const Rules := preload("res://scripts/core/slice_rules.gd")

static func nearby_cells(sim, origin: Vector3, radius: float = INF) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for section in sim.settlement.owned:
		for x in range(8):
			for y in range(8):
				var cell: Vector2i = section * 8 + Vector2i(x, y)
				if Rules.planar_delta(origin, sim.settlement.cell_center(cell)).length_squared() <= radius * radius:
					cells.append(cell)
	cells.sort_custom(func(a: Vector2i, b: Vector2i):
		return Rules.planar_delta(origin, sim.settlement.cell_center(a)).length_squared() < Rules.planar_delta(origin, sim.settlement.cell_center(b)).length_squared())
	return cells

static func starting_spot(sim, kind: String, rotated: bool, actors: Array) -> Dictionary:
	var candidates := nearby_cells(sim, sim.hero.position)
	if kind == "camp":
		return _best_camp(sim, candidates, rotated, actors)
	for cell in candidates:
		var preview: Dictionary = sim.settlement.preview(kind, cell, rotated, actors)
		if preview["ok"]:
			return {"cell": cell, "preview": preview}
	return {}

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
		var preview: Dictionary = sim.settlement.preview("camp", candidate["cell"], rotated, actors)
		if not preview["ok"]:
			continue
		var units := _raw_units(live, preview["access"], radius)
		if units > best_units or (units == best_units and candidate["index"] < best_index):
			best_units = units
			best_index = candidate["index"]
			best = {"cell": candidate["cell"], "preview": preview}
	return best

static func _raw_units(nodes: Array[Dictionary], center: Vector3, radius: float) -> int:
	var total := 0
	for node in nodes:
		if Rules.planar_delta(center, node["point"]).length_squared() <= radius * radius:
			total += int(node["units"])
	return total
