extends RefCounted
## FEAST (owner, 2026-12-22: "start with the production goals"): a table in town, laid with what the town makes.
## The player picks dishes, Haulers bring them, and Feast! makes everybody work and walk faster for some days.
## More kinds of goods, a bigger feast: this is what longer production chains are for. Nothing starts by itself,
## nothing expires, and afterwards everything is as before. Dishes, amounts and bonus: data/tiers.json feast.
## Goods on a table still belong to the town: a removed table gives them back.
const Content = preload("res://scripts/core/content.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const MAX_WAITING := 1000
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Percent of each feast: the first one is on, the others follow it.
var feasts: Array = []
## The last tick of the feast that is on.
var until := 0
## good -> units eaten so far (whole town, for the facts).
var eaten: Dictionary = {}
## table id -> {"dishes": [good], "goods": {good: units}}
var tables: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)

static func rules(content: Dictionary) -> Dictionary:
	return content["tiers"].get("feast", {"days": 1, "dishes": {}})

func dishes() -> Dictionary:
	return rules(sim.config["content"])["dishes"]

func _length() -> int:
	return int(rules(sim.config["content"])["days"]) * int(sim.clock.ticks_per_day)

# --- tables ---------------------------------------------------------------------------------------
static func is_table(building: Dictionary) -> bool:
	return building.get("kind", "") == "feast_table"

static func id_of(building: Dictionary) -> String:
	return "feast_table_%d_%d" % [building["anchor"].x, building["anchor"].y]

## Every table by id, kept until the layout changes.
var _index: Dictionary = {}
var _index_key := Vector2i(-1, -1)
var _index_of: Array = []

func _indexed() -> Dictionary:
	var town = sim.settlement
	var key := Vector2i(town.revision, town.buildings.size())
	if key != _index_key or not is_same(_index_of, town.buildings):
		_index_key = key
		_index_of = town.buildings
		_index = {}
		for building in town.buildings:
			if is_table(building):
				_index[id_of(building)] = building
	return _index

func table_ids() -> Array:
	if _indexed().is_empty():
		return []
	var ids: Array = _index.keys()
	ids.sort()
	return ids

func building_of(id: String) -> Dictionary:
	return _indexed().get(id, {})

func picked(id: String) -> Array:
	return tables[id]["dishes"] if tables.has(id) else []

func held(id: String, good: String) -> int:
	return int(tables[id]["goods"].get(good, 0)) if tables.has(id) else 0

## Enough of a dish for everybody who lives here now.
func need(good: String) -> int:
	if not dishes().has(good):
		return 0
	var people := 0
	for w in sim.workers:
		if w.health_status != "dead":
			people += 1
	return maxi(1, ceili(float(people) / float(dishes()[good]["people"])))

func room_for(id: String, good: String) -> int:
	return maxi(0, need(good) - held(id, good)) if picked(id).has(good) and not building_of(id).is_empty() else 0

## Units of a good all tables together still wait for.
func missing(good: String) -> int:
	var total := 0
	for id in tables:
		total += room_for(id, good)
	return total

func _open(id: String) -> Dictionary:
	if not tables.has(id):
		tables[id] = {"dishes": [], "goods": {}}
	return tables[id]

## Pick a dish or leave it out. What already lies on the table stays there.
func pick(id: String, good: String, on: bool) -> bool:
	if building_of(id).is_empty() or not dishes().has(good):
		return false
	var chosen: Array = picked(id).duplicate()
	if on and not chosen.has(good):
		chosen.append(good)
	elif not on:
		chosen.erase(good)
	_open(id)["dishes"] = dishes().keys().filter(func(g): return chosen.has(g))
	return true

## A Hauler or the hero lays the table; returns how many fit.
func accept(id: String, good: String, amount: int) -> int:
	var moved := mini(maxi(amount, 0), room_for(id, good))
	if moved > 0:
		tables[id]["goods"][good] = held(id, good) + moved
	return moved

## Give everything back to storage before the table goes away (all or nothing).
func release(id: String) -> bool:
	var goods := {}
	for good in (tables[id]["goods"] if tables.has(id) else {}):
		if held(id, good) > 0:
			goods[good] = held(id, good)
	if not goods.is_empty() and not sim.inventory.transact({}, goods):
		return false
	tables.erase(id)
	return true

# --- the feast ------------------------------------------------------------------------------------
func ready_dishes(id: String) -> Array:
	return picked(id).filter(func(good): return held(id, good) >= need(good))

func ready_percent(id: String) -> int:
	var total := 0
	for good in ready_dishes(id):
		total += int(dishes()[good]["percent"])
	return total

## Eat every full dish. A feast during a feast comes after it, whole, with its own bonus. 0 = nothing was ready.
func start(id: String) -> int:
	var percent_now := ready_percent(id)
	if percent_now <= 0 or feasts.size() >= MAX_WAITING:
		return 0
	var goods := {}
	for good in ready_dishes(id):
		var amount := need(good)
		tables[id]["goods"][good] = held(id, good) - amount
		eaten[good] = int(eaten.get(good, 0)) + amount
		goods[good] = amount
	feasts.append(percent_now)
	if feasts.size() == 1:
		until = sim.clock.ticks + _length()
	sim.emit_event({"type": "feast_started", "id": id, "percent": percent_now, "goods": goods})
	return percent_now

func tick() -> void:
	while not feasts.is_empty() and sim.clock.ticks > until:
		feasts.pop_front()
		if feasts.is_empty():
			until = 0
			sim.emit_event({"type": "feast_over"})
		else:
			until += _length()

## How much faster everybody works and walks now, in percent.
func percent() -> int:
	return int(feasts[0]) if not feasts.is_empty() else 0

## Days left of the feast that is on, a begun day counted. The next one starts after it.
func days_left() -> int:
	if feasts.is_empty():
		return 0
	return ceili(float(until - sim.clock.ticks) / float(sim.clock.ticks_per_day))

# --- save (optional, so older saves stay as they are) ---------------------------------------------
func snapshot() -> Dictionary:
	if feasts.is_empty() and eaten.is_empty() and tables.is_empty():
		return {}
	return {"feasts": feasts.duplicate(), "until": until, "eaten": eaten.duplicate(), "tables": tables.duplicate(true)}

static func _count(v: Variant, most: int) -> bool:
	return v is int and int(v) >= 0 and int(v) <= most

static func _goods_ok(goods: Variant, most: int) -> bool:
	if not goods is Dictionary:
		return false
	for good in goods:
		if not good is String or not Ledger.KINDS.has(good) or not _count(goods[good], most):
			return false
	return true

static func valid_data(data: Variant, town) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("feasts") is Array or data["feasts"].size() > MAX_WAITING or not _count(data.get("until"), 2000100000) or not _goods_ok(data.get("eaten"), 1000000000) or not data.get("tables") is Dictionary:
		return false
	for one in data["feasts"]:
		if not _count(one, 100) or int(one) < 1:
			return false
	var built := {}
	for building in town.buildings:
		if is_table(building):
			built[id_of(building)] = true
	for id in data["tables"]:
		var record: Variant = data["tables"][id]
		if not built.has(id) or not record is Dictionary or not record.get("dishes") is Array or not _goods_ok(record.get("goods"), 1000):
			return false
		for good in record["dishes"]:
			if not good is String:
				return false
	return true

func restore(data: Dictionary) -> void:
	feasts = data.get("feasts", []).duplicate()
	eaten = data.get("eaten", {}).duplicate()
	tables = data.get("tables", {}).duplicate(true)
	until = mini(int(data.get("until", 0)), sim.clock.ticks + _length()) if not feasts.is_empty() else 0
	for id in tables:
		tables[id]["dishes"] = dishes().keys().filter(func(g): return tables[id]["dishes"].has(g))

static func problem(content: Dictionary, goods: Dictionary) -> String:
	var data: Variant = content["tiers"].get("feast")
	if data == null:
		return ""
	if not data is Dictionary or not data.get("dishes") is Dictionary or data["dishes"].is_empty() or int(data.get("days", 0)) < 1 or int(data["days"]) > 10:
		return "tiers.feast: needs dishes and 1-10 days"
	var total := 0
	for good in data["dishes"]:
		var row: Variant = data["dishes"][good]
		if not goods.has(good) or not goods[good]["ledger"] or not row is Dictionary or int(row.get("people", 0)) < 1 or int(row["people"]) > 20 or int(row.get("percent", 0)) < 1 or int(row["percent"]) > 20:
			return "tiers.feast: bad dish %s" % good
		total += int(row["percent"])
	return "tiers.feast: at most 50 percent together" if total > 50 else ""
