extends RefCounted
## V2 (owner brainstorm 2026-12): the frontier. Beyond the walkable valley lies an endless grid of
## sections in the same section coordinates (the valley is Valley.MIN_SECTION..MAX_SECTION). Every section is generated from
## the seed on demand (type, village, nest, find), so nothing is stored for land nobody touched;
## only changes are saved (scouted, cleared, looted, claimed). The game ships with a ring limit
## (data/frontier.json "limit"); raising it needs no other change.
##
## Villages are sparse: the frontier is cut into village cells of `village_cell` sections and each
## cell holds at most one village, kept off the cell border so two villages are never close.
## Nests heal at dawn like the valley's (a retreat never leaves lasting damage on either side).
##
## On main (owner 2026-12-10): nothing is delivered without a carrier. Finds ride home with the party
## (sim_expeditions delivers them on return). A holding's daily yield waits on the holding, up to
## `holding_days` days of yield, until a Trader whose route stops there carries it home.
const Valley = preload("res://scripts/core/valley.gd")
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var data: Dictionary = {}
var trade: Dictionary = {}
var seed_value := 1
## Changed sections only (Vector2i -> true).
var scouted: Dictionary = {}
var cleared: Dictionary = {}
var looted: Dictionary = {}
## section -> {good: units waiting on that land}
var holdings: Dictionary = {}
## Infected hp after a retreat, until dawn (Vector2i -> Array of int). Not saved: dawn resets it.
var nest_hp: Dictionary = {}
## Holding yield and finds waiting for storage room (good -> units).
var pending: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	data = world.config["content"]["frontier"]
	trade = world.config["content"]["trade"]
	seed_value = int(world.seed_value)

# --- geometry -------------------------------------------------------------------------------
## Rings beyond the valley edge: 0 inside the valley, 1 for the first ring of frontier.
static func ring(s: Vector2i) -> int:
	var dx := maxi(maxi(Valley.MIN_SECTION - s.x, s.x - Valley.MAX_SECTION), 0)
	var dy := maxi(maxi(Valley.MIN_SECTION - s.y, s.y - Valley.MAX_SECTION), 0)
	return maxi(dx, dy)

## How wild it is out there: counted from the edge the valley had before it grew by a ring (2026-12-23), so the same
## land holds the same nest and village as before.
static func wild(s: Vector2i) -> int:
	return ring(s) + 1

func limit() -> int:
	return int(data.get("limit", 10))

func in_frontier(s: Vector2i) -> bool:
	var r := ring(s)
	return r >= 1 and r <= limit()

## Distance in sections from the town (HQ section 1,1): used for travel time and route risk.
static func distance(s: Vector2i) -> float:
	return Vector2(s - Vector2i(1, 1)).length()

func _rng(s: Vector2i, salt: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, s.x, s.y, salt])
	return rng

static func _weighted(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var keys: Array = weights.keys()
	keys.sort()
	var total := 0.0
	for k in keys:
		total += float(weights[k])
	var roll := rng.randf() * total
	for k in keys:
		roll -= float(weights[k])
		if roll < 0.0:
			return str(k)
	return str(keys.back())

# --- generation (pure for a seed) --------------------------------------------------------------
func section_type(s: Vector2i) -> String:
	if Valley.valid_section(s):
		return "home" if Valley.is_home(s) else sim.settlement.land.type_of(s)
	return _weighted(_rng(s, "type"), data["types"])

func section_name(s: Vector2i) -> String:
	if Valley.OUTER.has(s):
		return str(sim.settlement.land.info(s)[0])
	if Valley.is_home(s):
		return "Home"
	return str(data["names"].get(section_type(s), "Land"))

## The one village candidate of a village cell, or Vector2i.MAX when the cell has none.
func _cell_village(cell: Vector2i) -> Vector2i:
	var size := int(data["village_cell"])
	var rng := _rng(cell, "village_cell")
	if rng.randf() >= float(data["village_chance"]):
		return Vector2i.MAX
	var pos := cell * size + Vector2i(1 + rng.randi_range(0, size - 3), 1 + rng.randi_range(0, size - 3))
	if not in_frontier(pos) or ring(pos) < int(data.get("village_edge_gap", 2)):
		return Vector2i.MAX
	return pos

## {} or {id, name, type, section} for a frontier village on this section.
func village_at(s: Vector2i) -> Dictionary:
	if not in_frontier(s):
		return {}
	var size := int(data["village_cell"])
	var cell := Vector2i(floori(float(s.x) / size), floori(float(s.y) / size))
	if _cell_village(cell) != s:
		return {}
	var rng := _rng(s, "village")
	var weights: Dictionary = data["village_types"].duplicate()
	if weights.has("fort"):
		weights["fort"] = float(weights["fort"]) + float(data.get("fort_extra_per_ring", 0.0)) * wild(s)
	var type := _weighted(rng, weights)
	var parts: Array = data["village_syllables"]
	var name := str(parts[0][rng.randi_range(0, parts[0].size() - 1)]) + str(parts[1][rng.randi_range(0, parts[1].size() - 1)])
	return {"id": "f_%d_%d" % [s.x, s.y], "name": name, "type": type, "section": s}

## Section of a frontier village id ("f_x_y"); Vector2i.MAX if the id is not one.
static func village_section(id: String) -> Vector2i:
	var parts := id.split("_")
	if parts.size() != 3 or parts[0] != "f" or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return Vector2i.MAX
	return Vector2i(int(parts[1]), int(parts[2]))

## Infected of a frontier nest: {count, hp} ({} when the section has none). Grows with the ring.
func nest_spec(s: Vector2i) -> Dictionary:
	if not in_frontier(s) or not village_at(s).is_empty():
		return {}
	var r := wild(s)
	var chance := minf(float(data["nest_chance"]) + float(data["nest_chance_per_ring"]) * r, float(data["nest_chance_cap"]))
	var rng := _rng(s, "nest")
	if rng.randf() >= chance:
		return {}
	var count := mini(int(data["nest_base"]) + int(data["nest_per_two_rings"]) * (r / 2), int(data["nest_max"]))
	var hp := int(round(float(sim.config["content"]["army"]["enemy"]["hp"]) * (1.0 + float(data["nest_hp_per_ring"]) * r)))
	return {"count": count, "hp": hp}

func has_live_nest(s: Vector2i) -> bool:
	return not nest_spec(s).is_empty() and not cleared.has(s)

## Current infected hp list of a frontier nest (full unless fought since dawn).
func nest_enemies(s: Vector2i) -> Array:
	if not has_live_nest(s):
		return []
	if nest_hp.has(s):
		return nest_hp[s].duplicate()
	var spec := nest_spec(s)
	var out: Array = []
	for i in range(int(spec["count"])):
		out.append(int(spec["hp"]))
	return out

func apply_fight(s: Vector2i, hp_after: Array) -> void:
	var alive := 0
	for hp in hp_after:
		if int(hp) > 0:
			alive += 1
	if alive == 0:
		cleared[s] = true
		nest_hp.erase(s)
		sim.emit_event({"type": "frontier_nest_cleared", "section": s})
	else:
		nest_hp[s] = hp_after.duplicate()

## What a scouting party can pick up here once: {coins, goods, blueprint}.
func find_spec(s: Vector2i) -> Dictionary:
	if not in_frontier(s):
		return {}
	var type := section_type(s)
	var table: Dictionary = data["finds"].get(type, {})
	if table.is_empty():
		return {}
	var rng := _rng(s, "find")
	if type != "ruins" and rng.randf() >= float(data["find_chance"]):
		return {}
	var coins := rng.randi_range(int(table["coins"][0]), int(table["coins"][1]))
	var goods := {}
	var keys: Array = table.get("goods", {}).keys()
	keys.sort()
	for good in keys:
		var n := rng.randi_range(int(table["goods"][good][0]), int(table["goods"][good][1]))
		if n > 0:
			goods[good] = n
	var blueprint := ""
	if rng.randf() < float(table.get("blueprint_chance", 0.0)):
		var list: Array = data["find_blueprints"]
		blueprint = str(list[rng.randi_range(0, list.size() - 1)])
	if coins <= 0 and goods.is_empty() and blueprint == "":
		return {}
	return {"coins": coins, "goods": goods, "blueprint": blueprint}

# --- knowledge ----------------------------------------------------------------------------------
func known(s: Vector2i) -> bool:
	return Valley.valid_section(s) or scouted.has(s)

## A section an expedition can be sent to: frontier land touching known land.
func reachable(s: Vector2i) -> bool:
	if not in_frontier(s):
		return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if known(s + Vector2i(dx, dy)):
				return true
	return false

## Reveal a section and its neighbours. Returns the villages seen for the first time.
func scout(s: Vector2i) -> Array:
	var seen: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var t := s + Vector2i(dx, dy)
			if not in_frontier(t) or scouted.has(t):
				continue
			scouted[t] = true
			var v := village_at(t)
			if not v.is_empty():
				seen.append(v)
	return seen

## Every known frontier section (sorted) for the map sheet.
func known_sections() -> Array:
	var out: Array = scouted.keys()
	out.sort()
	return out

## Everything the Explore sheet shows about one section (only what is known).
func info(s: Vector2i) -> Dictionary:
	var out := {"section": s, "ring": ring(s), "known": known(s), "reachable": reachable(s), "distance": distance(s)}
	if not known(s):
		return out
	out["type"] = section_type(s)
	out["name"] = section_name(s)
	if not in_frontier(s):
		return out
	out["village"] = village_at(s)
	var spec := nest_spec(s)
	out["nest"] = {} if spec.is_empty() else {"count": int(spec["count"]), "hp": int(spec["hp"]), "cleared": cleared.has(s)}
	out["find"] = not find_spec(s).is_empty() and not looted.has(s)
	out["holding"] = holdings.has(s)
	out["yield"] = data["holding_yield"].get(section_type(s), {})
	return out

# --- finds and holdings ------------------------------------------------------------------------
## Take the find once. Coins go to the town purse, goods to storage (or wait for room), a blueprint
## is granted at once. Returns what was found ({} when nothing).
func collect(s: Vector2i) -> Dictionary:
	if looted.has(s):
		return {}
	var find := find_spec(s)
	if find.is_empty():
		return {}
	looted[s] = true
	sim.neighbors.coins += int(find["coins"])
	var bp := str(find["blueprint"])
	if bp != "" and not sim.settlement.blueprints.has(bp):
		sim.settlement.grant_blueprint(bp)
	elif bp != "":
		# Already owned: worth its coins instead.
		find["blueprint"] = ""
		find["coins"] = int(find["coins"]) + 40
		sim.neighbors.coins += 40
	sim.emit_event({"type": "find_collected", "section": s, "coins": int(find["coins"]), "goods": find["goods"], "blueprint": str(find["blueprint"])})
	return find

## The party is home: what it carried goes into storage, the rest waits by the gate store for room.
func deliver(goods: Dictionary) -> void:
	var keys: Array = goods.keys()
	keys.sort()
	for good in keys:
		_store(good, int(goods[good]))

func _store(good: String, units: int) -> void:
	var room := mini(units, sim.inventory.free_storage())
	if room > 0 and sim.inventory.transact({}, {good: room}):
		units -= room
	if units > 0:
		pending[good] = int(pending.get(good, 0)) + units

func holding_cost() -> int:
	return int(trade["claims"]["holding_coins"]) + int(trade["claims"]["holding_step"]) * holdings.size()

func holding_problem(s: Vector2i) -> String:
	if holdings.has(s):
		return "You already hold this land."
	if not in_frontier(s) or not scouted.has(s):
		return "Scout it first (send an expedition)."
	if not village_at(s).is_empty():
		return "A village lives here."
	if has_live_nest(s):
		return "Clear the nest here first."
	if data["holding_yield"].get(section_type(s), {}).is_empty():
		return "Nothing to gather on this land."
	if sim.neighbors.coins < holding_cost():
		return "Needs %d coins (you have %d)." % [holding_cost(), sim.neighbors.coins]
	return ""

func claim_holding(s: Vector2i) -> Dictionary:
	var problem := holding_problem(s)
	if problem != "":
		return {"ok": false, "reason": problem}
	var cost := holding_cost()
	sim.neighbors.coins -= cost
	holdings[s] = {}
	sim.emit_event({"type": "holding_claimed", "section": s, "coins": cost})
	return {"ok": true, "reason": "%s is yours: %s a day wait there for a Trader route to carry home." % [section_name(s), _yield_text(s)]}

# --- holdings as route stops --------------------------------------------------------------------
static func holding_id(s: Vector2i) -> String:
	return "h_%d_%d" % [s.x, s.y]

func is_holding_id(id: String) -> bool:
	return id.begins_with("h_") and holdings.has(holding_section(id))

static func holding_section(id: String) -> Vector2i:
	var parts := id.split("_")
	if parts.size() != 3 or parts[0] != "h" or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return Vector2i.MAX
	return Vector2i(int(parts[1]), int(parts[2]))

func holding_stock(id: String) -> Dictionary:
	return holdings.get(holding_section(id), {})

## A Trader picks up waiting yield. Returns units taken.
func holding_take(id: String, good: String, qty: int) -> int:
	var stock: Dictionary = holdings.get(holding_section(id), {})
	var n := mini(qty, int(stock.get(good, 0)))
	if n <= 0:
		return 0
	stock[good] = int(stock[good]) - n
	if int(stock[good]) <= 0:
		stock.erase(good)
	return n

## Route-stop view of a holding (what a Trader can load there).
func holding_def(id: String) -> Dictionary:
	var s := holding_section(id)
	var sells := {}
	for good in data["holding_yield"].get(section_type(s), {}):
		sells[good] = {"target": int(data["holding_yield"][section_type(s)][good]), "per_day": 0}
	return {"id": id, "name": "%s (your land)" % section_name(s), "type": "holding", "trait": "Your land", "sells": sells, "wants": {}, "blueprints": {}, "type_blueprints": {}, "valley": false, "holding": true, "level": 1}

func _yield_text(s: Vector2i) -> String:
	var parts: Array = []
	var y: Dictionary = data["holding_yield"].get(section_type(s), {})
	for good in y:
		parts.append("%d %s" % [int(y[good]), str(good).replace("_", " ")])
	return ", ".join(parts)

## Units each holding sends per dawn, summed (facts).
func daily_yield() -> Dictionary:
	var out := {}
	for s in holdings:
		var y: Dictionary = data["holding_yield"].get(section_type(s), {})
		for good in y:
			out[good] = int(out.get(good, 0)) + int(y[good])
	return out

## Dawn: holdings gather their yield on the land (up to `holding_days` days of it); finds that waited
## by the store for room move in as room allows; nests heal.
func on_day() -> void:
	nest_hp.clear()
	var due := pending.duplicate()
	pending.clear()
	var goods: Array = due.keys()
	goods.sort()
	for good in goods:
		_store(good, int(due[good]))
	var days := int(data.get("holding_days", 3))
	for s in holdings:
		var y: Dictionary = data["holding_yield"].get(section_type(s), {})
		for good in y:
			holdings[s][good] = mini(int(holdings[s].get(good, 0)) + int(y[good]), int(y[good]) * days)

# --- route risk helpers ------------------------------------------------------------------------
## Uncleared frontier nests within `reach` sections of the straight line a -> b (section units).
func nests_near(a: Vector2, b: Vector2, reach: float) -> int:
	var count := 0
	var lo := Vector2i(floori(minf(a.x, b.x) - reach), floori(minf(a.y, b.y) - reach))
	var hi := Vector2i(ceili(maxf(a.x, b.x) + reach), ceili(maxf(a.y, b.y) + reach))
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var s := Vector2i(x, y)
			if has_live_nest(s) and Geometry2D.get_closest_point_to_segment(Vector2(s), a, b).distance_to(Vector2(s)) <= reach:
				count += 1
	return count

# --- save ---------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var held := {}
	for s in holdings:
		held[holding_id(s)] = holdings[s].duplicate()
	return {"scouted": known_sections(), "cleared": _sorted(cleared), "looted": _sorted(looted), "holdings": _sorted(holdings), "held": held, "pending": pending.duplicate()}

static func _sorted(d: Dictionary) -> Array:
	var out: Array = d.keys()
	out.sort()
	return out

static func default_data() -> Dictionary:
	return {"scouted": [], "cleared": [], "looted": [], "holdings": [], "pending": {}}

static func valid_data(record: Variant, limit_rings: int) -> bool:
	if not record is Dictionary:
		return false
	for key in ["scouted", "cleared", "looted", "holdings"]:
		if not record.get(key) is Array or record[key].size() > 20000:
			return false
		for s in record[key]:
			if not s is Vector2i or ring(s) < 1 or ring(s) > limit_rings:
				return false
	if not record.get("pending") is Dictionary or not record.get("held", {}) is Dictionary:
		return false
	for id in record.get("held", {}):
		var stock: Variant = record["held"][id]
		if not id is String or not record["holdings"].has(holding_section(id)) or not stock is Dictionary:
			return false
		for good in stock:
			if not good is String or not stock[good] is int or int(stock[good]) < 0 or int(stock[good]) > 10000:
				return false
	for good in record["pending"]:
		if not good is String or not record["pending"][good] is int or int(record["pending"][good]) < 0 or int(record["pending"][good]) > 100000:
			return false
	return true

func restore(record: Dictionary) -> bool:
	if not valid_data(record, limit()):
		return false
	scouted = {}
	cleared = {}
	looted = {}
	holdings = {}
	for s in record["scouted"]:
		scouted[s] = true
	for s in record["cleared"]:
		cleared[s] = true
	for s in record["looted"]:
		looted[s] = true
	for s in record["holdings"]:
		holdings[s] = (record.get("held", {}).get(holding_id(s), {}) as Dictionary).duplicate()
	pending = record["pending"].duplicate()
	nest_hp.clear()
	return true
