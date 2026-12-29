extends RefCounted
## THE WALL MOVES OUT WITH THE LAND (owner, 2026-12-22: "I want every time I buy something, the guards and gates will
## be pushed to the other side", "And then I will have to add more to the sides that does not have it"). When a section
## is claimed, the walls, gates and towers that faced it go to its far side, with their level, damage and rows as they
## were. What stands in the way of one (a rock, a site) lets it stop a little earlier; one that finds no place at all
## stays. Trees, piles and bushes under the new line move aside, nothing is lost. The two new sides stay open.
const Settlement = preload("res://scripts/systems/settlement.gd")
const Valley = preload("res://scripts/core/valley.gd")
const WAYS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
## Cells from the edge of a section that still count as its wall.
const DEPTH := 3
## Gates first: they keep the way open while the walls beside them come back.
const ORDER := {"gate": 0, "wall": 1}

## Moves everything that faced `section` (just claimed). Returns [{kind, from, to}].
static func push(sim, section: Vector2i) -> Array:
	var moved := _push(sim, section)
	moved.append_array(_straighten(sim, section))
	return moved

## The piece of an inner corner (settlement.is_bend) stands in the middle of the land once the square before it is claimed: it
## goes to the nearest place of the new edge that is still open, or is taken down and its goods come back.
static func _straighten(sim, section: Vector2i) -> Array:
	var town = sim.settlement
	var last: Vector2i = Settlement.SECTION - Vector2i.ONE
	var out: Array = []
	for way in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
		var home: Vector2i = section + way
		if not town.owned.has(home):
			continue
		var c: Vector2i = Valley.first_cell(home) + Vector2i(last.x if way.x < 0 else 0, last.y if way.y < 0 else 0)
		if town.is_edge(c):
			continue
		for plan in town.plans.duplicate():
			if plan["anchor"] == c and town.is_defence(plan["kind"]):
				town.cancel_plan(plan["id"])
		var site: int = town.site_at(c)
		if site >= 0 and town.is_defence(town.sites[site]["kind"]):
			sim.cancel_site(town.sites[site]["id"])
		var at: int = town.building_at_anchor(c)
		if at < 0 or not town.is_defence(town.buildings[at]["kind"]) or town.site_at(c) >= 0:
			continue
		var piece: Dictionary = town.buildings[at]
		var open: Array = []
		for to in Valley.cells_of(section):
			if town.is_edge(to) and not town.occupied.has(to) and not town.reserved.has(to):
				open.append(to)
		open.sort_custom(func(a, b): return [(a - c).length_squared(), a] < [(b - c).length_squared(), b])
		var before: Array = town.buildings.duplicate()
		town.lift(piece)
		town.relaid()
		var to := Vector2i(-99, -99)
		for place in open:
			_clear(sim, [place])
			if town.set_down(piece, place):
				to = place
				break
		if to.x < -90:
			town.put_back(before)
			if not town.demolish(c): # no room in the stores for its goods
				continue
			sim.combat.hurt.erase(c)
		else:
			out.append({"kind": piece["kind"], "from": c, "to": to})
			sim.combat.moved({c: to})
			town.move_raises({c: to})
	return out

## How many cells a land is wide in that direction.
static func _across(way: Vector2i) -> int:
	return Settlement.SECTION.x if way.x != 0 else Settlement.SECTION.y

static func _push(sim, section: Vector2i) -> Array:
	var town = sim.settlement
	var rows: Array = [] # [building, way]
	for way in WAYS:
		var from: Vector2i = section - way
		# With land on the other side too there is no outside left to face.
		if not town.owned.has(from) or town.owned.has(section + way):
			continue
		for b in town.buildings:
			if town.is_defence(b["kind"]) and town.section_of(b["anchor"]) == from and _faces(town, b["cells"], from, way, section):
				rows.append([b, way])
	var upgrades := _open_sites(sim, section)
	if rows.is_empty() and upgrades.is_empty():
		return []
	rows.sort_custom(func(a, b): return int(ORDER.get(a[0]["kind"], 2)) < int(ORDER.get(b[0]["kind"], 2)) if a[0]["kind"] != b[0]["kind"] else (a[0]["anchor"].x < b[0]["anchor"].x if a[0]["anchor"].x != b[0]["anchor"].x else a[0]["anchor"].y < b[0]["anchor"].y))
	var before: Array = town.buildings.duplicate()
	for row in rows:
		town.lift(row[0])
	town.relaid()
	var moved: Array = []
	for row in rows:
		var old: Dictionary = row[0]
		var put := false
		for step in range(_across(row[1]), -1, -1):
			var anchor: Vector2i = old["anchor"] + row[1] * step
			if step > 0 and town.section_of(anchor) != section:
				continue
			_clear(sim, town.footprint(old["kind"], anchor, old["rotated"]))
			if town.set_down(old, anchor):
				put = true
				if step > 0:
					moved.append({"kind": old["kind"], "from": old["anchor"], "to": anchor})
				break
		if not put: # not even where it stood: everything as it was
			town.put_back(before)
			_reopen(sim, upgrades, {})
			return []
	var new_place := {}
	for m in moved:
		new_place[m["from"]] = m["to"]
	sim.combat.moved(new_place)
	town.move_raises(new_place)
	_reopen(sim, upgrades, new_place)
	for plan in town.plans.duplicate():
		for way in WAYS:
			if town.is_defence(plan["kind"]) and town.section_of(plan["anchor"]) == section - way and not town.owned.has(section + way) and _faces(town, plan["cells"], section - way, way, section):
				_clear(sim, town.footprint(plan["kind"], plan["anchor"] + way * _across(way), plan["rotated"]))
				town.move_plan(plan["id"], plan["anchor"] + way * _across(way))
				break
	for w in sim.workers:
		if not w.away and not town.gets_home(w.position):
			w.position = town.open_point_near(w.position)
			w.route.clear()
	for g in sim.guards.units:
		if not g.away and not town.gets_home(g.position):
			g.position = town.open_point_near(g.position)
		g.route.clear()
	return moved

## Does it stand at that edge of its section, and no nearer to another edge that is open too?
static func _faces(town, cells: Array, home: Vector2i, way: Vector2i, claimed: Vector2i) -> bool:
	var mine := _depth(cells, home, way)
	if mine > DEPTH:
		return false
	if cells.size() == 1 and _in_other_row(town, cells[0], home, way, claimed):
		return false
	for other in WAYS:
		if other != way and not (town.owned.has(home + other) and home + other != claimed) and _depth(cells, home, other) < mine:
			return false
	return true

## A corner piece belongs to two rows. When the other one goes on beside it, it stays and keeps that one closed.
static func _in_other_row(town, cell: Vector2i, home: Vector2i, way: Vector2i, claimed: Vector2i) -> bool:
	for other in WAYS:
		if other == way or other == -way or town.owned.has(home + other) or not Valley.valid_section(home + other):
			continue
		if _depth([cell], home, other) == _depth([cell], home, way):
			for b in town.buildings + town.sites + town.plans:
				if town.is_defence(b["kind"]) and b["cells"].has(cell - way):
					return true
	return false

static func _depth(cells: Array, home: Vector2i, way: Vector2i) -> int:
	var best := Settlement.SECTION.y
	for c in cells:
		var at: Vector2i = c - Valley.first_cell(home)
		var d := 0
		if way.x != 0:
			d = at.x if way.x < 0 else Settlement.SECTION.x - 1 - at.x
		else:
			d = at.y if way.y < 0 else Settlement.SECTION.y - 1 - at.y
		best = mini(best, d)
	return best

## Sites on pieces that will move are taken up first (all their goods come back) and opened again at the new place.
static func _open_sites(sim, section: Vector2i) -> Array:
	var out: Array = []
	var town = sim.settlement
	for site in town.sites.duplicate():
		if not town.is_defence(site["kind"]):
			continue
		for way in WAYS:
			if town.section_of(site["anchor"]) == section - way and not town.owned.has(section + way) and _faces(town, site["cells"], section - way, way, section) and sim.cancel_site(site["id"]):
				out.append({"kind": site["kind"], "anchor": site["anchor"], "rotated": site["rotated"], "upgrade": site.get("upgrade", false), "way": way})
				break
	return out

static func _reopen(sim, rows: Array, moved: Dictionary) -> void:
	var town = sim.settlement
	for row in rows:
		var anchor: Vector2i = moved.get(row["anchor"], row["anchor"])
		if row["upgrade"]:
			var at: int = town.building_at_anchor(anchor)
			if at >= 0 and town.buildings[at]["kind"] != row["kind"]:
				town.place_site(row["kind"], anchor, row["rotated"])
			else:
				town.upgrade_or_wait(anchor)
			continue
		var far: Vector2i = row["anchor"] + row["way"] * _across(row["way"])
		_clear(sim, town.footprint(row["kind"], far, row["rotated"]))
		if not town.place_site(row["kind"], far, row["rotated"]):
			town.place_or_plan(row["kind"], row["anchor"], row["rotated"], [])
	sim.sync_sites()

static func _clear(sim, cells: Array) -> void:
	for cell in cells:
		if sim.settlement.node_cells.has(cell) and not sim.settlement.reserved.has(cell):
			sim.fields.step_aside(cell, cells)
