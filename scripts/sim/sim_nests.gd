extends RefCounted
## Phase D (owner approved 2026-12-08): infected nests in the valley. A few nests are placed once
## from the seed in valley sections (never the town, never a settlement's section). Each holds a
## handful of infected with finite hp. Their section cannot be claimed until every infected there
## is dead; then the nest is cleared for good.
##
## Nests never attack the town: their infected wake when the hero or a guard comes close, fight within their leash
## and go back (sim_combat, in real time). Damage stays for good (the per-infected hp array below). Uncleared nests
## block claims, and workers' routes keep out of a ring around them. Nothing happens while the game is closed.
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Unit = preload("res://scripts/sim/sim_unit.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
## Enemy ids start here (kept from when the practice arena used 0..2).
const ID_BASE := 100
const ROUTE_MARGIN := 1.0
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var data: Dictionary = {}
## [{id, name, section: Vector2i, center: Vector3, cleared: bool, enemies: [Enemy], engaged: bool}]
var nests: Array = []
## Goods lost to attackers (facts).
var lost: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	data = world.config["content"]["nests"]

## Sections for the nests from the seed: valley land, far from HQ, not a settlement's section,
## not next to another nest. Pure for a given seed and settlement layout.
static func choose_sections(nest_data: Dictionary, seed_value: int, taken: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "nests"])
	var hq := Valley.section_center(Vector2i(1, 1))
	var pool: Array = []
	for s in Valley.all_sections():
		if Valley.is_home(s) or taken.has(s) or Valley.section_center(s).distance_to(hq) < float(nest_data["min_distance"]):
			continue
		pool.append(s)
	pool.sort()
	var out: Array = []
	for i in range((nest_data["names"] as Array).size()):
		for attempt in range(40):
			if pool.is_empty():
				break
			var s: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
			var near := false
			for o in out:
				if absi(o.x - s.x) <= 1 and absi(o.y - s.y) <= 1:
					near = true
			if not near:
				out.append(s)
				pool.erase(s)
				break
	return out

static func count_for(nest_data: Dictionary, seed_value: int, index: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "nest_size", index])
	return rng.randi_range(int(nest_data["infected_min"]), int(nest_data["infected_max"]))

func place(seed_value: int) -> void:
	var taken: Array = []
	for id in sim.neighbors.order:
		taken.append(sim.neighbors.places[id]["section"])
	# Older saves may already own valley land: a nest never appears on it.
	taken.append_array(sim.settlement.owned.keys())
	var sections := choose_sections(data, seed_value, taken)
	var sizes: Array = []
	for i in range(sections.size()):
		sizes.append(count_for(data, seed_value, i))
	_build(sections, sizes)

## A nest infected is a walker with the health of the nests' own figure.
func _body() -> Dictionary:
	var out: Dictionary = sim.config["content"]["combat"]["enemies"]["walker"].duplicate()
	out["hp"] = int(sim.config["combat"]["walker_hp"])
	return out

func _build(sections: Array, sizes: Array) -> void:
	nests = []
	var next := ID_BASE
	for i in range(sections.size()):
		var s: Vector2i = sections[i]
		var center: Vector3 = Valley.section_center(s)
		var nest := {"id": i, "name": str(data["names"][i]), "section": s, "center": center, "cleared": false, "enemies": [], "engaged": false}
		var area := float(data["area"])
		for k in range(int(sizes[i])):
			var e := Unit.new()
			var angle := TAU * float(k) / float(sizes[i])
			e.configure(next, _body(), center + Vector3(cos(angle), 0.0, sin(angle)) * 1.6)
			e.think = k * 0.1
			e.bounds = Rect2(center.x - float(data["leash"]), center.z - float(data["leash"]), 2.0 * float(data["leash"]), 2.0 * float(data["leash"]))
			nest["enemies"].append(e)
			next += 1
		nests.append(nest)
	_sync_settlement()

## The settlement refuses to claim a section with an uncleared nest.
func _sync_settlement() -> void:
	var blocked := {}
	for nest in nests:
		if not nest["cleared"]:
			blocked[nest["section"]] = nest["name"]
	sim.settlement.nest_sections = blocked
	refresh_worker_rings()

## Every uncleared nest is calm (Stage 2: all difficulties): workers' routes keep out of its ring.
func refresh_worker_rings() -> void:
	var centers: Array[Vector2] = []
	for nest in nests:
		if not nest["cleared"]:
			var center: Vector3 = nest["center"]
			centers.append(Vector2(center.x, center.z))
	sim.settlement.set_calm_nest_rings(centers, float(data["aggro"]) + ROUTE_MARGIN if not centers.is_empty() else 0.0)

func alive(nest: Dictionary) -> int:
	var count := 0
	for e in nest["enemies"]:
		if e.is_alive():
			count += 1
	return count

func nest_at(section: Vector2i) -> Dictionary:
	for nest in nests:
		if nest["section"] == section:
			return nest
	return {}

func all_enemies() -> Array:
	var out: Array = []
	for nest in nests:
		out.append_array(nest["enemies"])
	return out

func cleared_count() -> int:
	var count := 0
	for nest in nests:
		if nest["cleared"]:
			count += 1
	return count

## Is a point within the danger of an uncleared nest? Returns its name ("" = safe).
func danger_at(p: Vector3, margin: float = 0.0) -> String:
	for nest in nests:
		if not nest["cleared"] and Rules.planar_delta(p, nest["center"]).length() <= float(data["aggro"]) + margin:
			return nest["name"]
	return ""

## The first uncleared nest a walking route passes ("" = safe route).
## Pass the current position to check segments of a loaded route as well.
func route_danger(route: Array, origin: Vector3 = Vector3.INF) -> String:
	var previous := Vector2(origin.x, origin.z)
	var radius := float(data["aggro"]) + ROUTE_MARGIN
	for p: Vector3 in route:
		var to := Vector2(p.x, p.z)
		for nest in nests:
			if nest["cleared"]:
				continue
			var center := Vector2(nest["center"].x, nest["center"].z)
			var closest := to if origin == Vector3.INF else Geometry2D.get_closest_point_to_segment(center, previous, to)
			if closest.distance_squared_to(center) <= radius * radius:
				return nest["name"]
		previous = to
	return ""

## A nest is cleared once no infected is left; it pays its reward once.
func step(_delta: float) -> void:
	for nest in nests:
		if not nest["cleared"] and alive(nest) == 0:
			_clear(nest)
			_reward(nest)

func _clear(nest: Dictionary) -> void:
	nest["cleared"] = true
	nest["engaged"] = false
	_sync_settlement()
	sim.emit_event({"type": "nest_cleared", "id": nest["id"], "name": nest["name"]})

## The cleared nest's finite reward: HQ storage first, then the backpack, then the cache (its limit
## grows if it must: nothing is ever dropped). Counted in facts as found. Plus friendship with the
## nearest valley village.
func _reward(nest: Dictionary) -> void:
	var given := give(data["reward"])
	given.merge(sim.skills.pay_loot())
	var village := _nearest_village(nest["center"])
	if village != "":
		sim.neighbors.add_friendship(village, int(data["friendship"]))
	sim.emit_event({"type": "nest_reward", "nest": int(nest["id"]), "goods": given, "village": village, "friendship": int(data["friendship"]) if village != "" else 0})

## Found goods: {good: {stored, carried, cached}}.
func give(goods: Dictionary) -> Dictionary:
	var inv = sim.inventory
	var given := {}
	for good in goods:
		var left := int(goods[good])
		var stored: int = inv.receive_worker(str(good), left, Ledger.HQ_ID)
		left -= stored
		var carried := 0
		if left > 0:
			carried = mini(left, inv.cargo_capacity - inv.cargo_total())
			if carried > 0 and inv.accept_cargo({str(good): carried}):
				left -= carried
			else:
				carried = 0
		var cached := 0
		if left > 0:
			var cache: Dictionary = inv._cache
			cache[str(good)] = int(cache.get(str(good), 0)) + left
			inv.cache_capacity = maxi(inv.cache_capacity, inv.cache_total())
			cached = left
			left = 0
		sim.facts.count_found(str(good), int(goods[good]))
		given[str(good)] = {"stored": stored, "carried": carried, "cached": cached}
	return given

func _nearest_village(center: Vector3) -> String:
	var best := ""
	var best_d := INF
	for vid in sim.neighbors.order:
		if not sim.neighbors.is_valley(vid) or not sim.neighbors.places.has(vid):
			continue
		var d: float = Rules.planar_delta(sim.neighbors.post(vid), center).length()
		if d < best_d:
			best = str(vid)
			best_d = d
	return best

## Dawn changes nothing in a nest: damage a clearing did stays for good, and the dead never respawn.
## With the skill Old nests every cleared one brings some metal at dawn, as far as storage has room.
const DAILY_METAL := 2

func on_day() -> void:
	if sim.skills.has("f_spoils"):
		sim.facts.count_found("metal", sim.inventory.receive_worker("metal", DAILY_METAL * sim.skills.cleared_nests()))

# --- save ---------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var list: Array = []
	for nest in nests:
		var hp: Array = []
		for e in nest["enemies"]:
			hp.append(e.hp)
		list.append({"section": nest["section"], "cleared": nest["cleared"], "hp": hp})
	return {"nests": list, "lost": lost.duplicate()}

static func valid_data(record: Variant, nest_data: Dictionary, max_hp: int) -> bool:
	if not record is Dictionary or not record.get("nests") is Array or not record.get("lost") is Dictionary:
		return false
	if record["nests"].size() > (nest_data["names"] as Array).size():
		return false
	var used := {}
	for row in record["nests"]:
		if not row is Dictionary or not row.get("section") is Vector2i or not row.get("cleared") is bool or not row.get("hp") is Array:
			return false
		var s: Vector2i = row["section"]
		if not Valley.valid_section(s) or Valley.is_home(s) or used.has(s):
			return false
		used[s] = true
		if row["hp"].size() < int(nest_data["infected_min"]) or row["hp"].size() > int(nest_data["infected_max"]):
			return false
		var living := 0
		for hp in row["hp"]:
			if not hp is int or int(hp) < 0 or int(hp) > max_hp:
				return false
			if int(hp) > 0:
				living += 1
		# All dead and not cleared yet is right for one step: the last one fell after the nests had their turn. The
		# next step clears the nest and pays its reward, so it is saved as it is.
		if row["cleared"] and living > 0:
			return false
	for good in record["lost"]:
		if not good is String or not record["lost"][good] is int or int(record["lost"][good]) < 0:
			return false
	return true

func restore(record: Dictionary) -> bool:
	if not valid_data(record, data, int(sim.config["combat"]["walker_hp"])):
		return false
	var sections: Array = []
	var sizes: Array = []
	for row in record["nests"]:
		sections.append(row["section"])
		sizes.append(row["hp"].size())
	_build(sections, sizes)
	for i in range(nests.size()):
		for k in range(nests[i]["enemies"].size()):
			nests[i]["enemies"][k].restore_health(int(record["nests"][i]["hp"][k]))
		nests[i]["cleared"] = record["nests"][i]["cleared"]
	lost = record["lost"].duplicate()
	_sync_settlement()
	return true
