extends RefCounted
## Phase B (owner approved 2026-12-08): three permanent neighbor settlements in the valley and
## the valley coin. Each settlement is placed once from the seed in a section of its region type
## and never moves or leaves. It sells its specialty goods and wants others; prices move with its
## stock (scarce = dear). You trade by walking the hero to its trading post: you sell goods from
## the backpack for coins and buy goods into the backpack (and blueprints) with coins. Coins are
## never made from nothing: they only come from selling goods. Stocks change on the day tick only
## (no offline change). Data: data/neighbors.json.
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var data: Dictionary = {}
var goods_value: Dictionary = {}
## id -> {section: Vector2i, stock: {good: int}}
var places: Dictionary = {}
var order: Array = []
var coins := 0
var trades := 0
## Blueprints already bought, by settlement: "id:building" -> true.
var bought: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	data = world.config["content"]["neighbors"]
	goods_value = {}
	for g in world.config["content"]["goods"]["goods"]:
		goods_value[str(g["id"])] = int(g.get("value", 1))

func def(id: String) -> Dictionary:
	for n in data.get("neighbors", []):
		if str(n["id"]) == id:
			return n
	return {}

## Pick one section per settlement from the seed: its region type, at least min_distance from
## the town and from each other. Pure: the same seed always gives the same valley.
static func choose_sections(neighbor_data: Dictionary, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "neighbors"])
	var out := {}
	var hq := Valley.section_center(Vector2i(1, 1))
	var far := float(neighbor_data.get("min_distance", 30))
	for n in neighbor_data["neighbors"]:
		var pool: Array = []
		for s in Valley.all_sections():
			if Valley.is_home(s) or str(Valley.OUTER[s][1]) != str(n["region"]):
				continue
			if Valley.section_center(s).distance_to(hq) < far:
				continue
			pool.append(s)
		pool.sort()
		var picked := Vector2i(99, 99)
		for attempt in range(40):
			if pool.is_empty():
				break
			var s: Vector2i = pool[rng.randi_range(0, pool.size() - 1)]
			var ok := true
			for other in out.values():
				if Valley.section_center(s).distance_to(Valley.section_center(other)) < far * 0.75:
					ok = false
			if ok:
				picked = s
				break
		if picked.x == 99 and not pool.is_empty():
			picked = pool[0]
		out[str(n["id"])] = picked
	return out

static func footprint(neighbor_data: Dictionary, section: Vector2i) -> Rect2:
	var c := Valley.section_center(section)
	var size: Array = neighbor_data.get("footprint", [6, 6])
	return Rect2(c.x - float(size[0]) * 0.5, c.z - float(size[1]) * 0.5, float(size[0]), float(size[1]))

## The trading post: where the hero stands to trade (south side of the settlement).
func post(id: String) -> Vector3:
	var r := footprint(data, places[id]["section"])
	return Vector3(r.get_center().x, 0, r.end.y + 1.5)

## Place the three settlements (new game) and block their ground for building and walking.
func place(seed_value: int) -> void:
	setup_places(choose_sections(data, seed_value))

func setup_places(sections: Dictionary) -> void:
	places = {}
	order = []
	for n in data["neighbors"]:
		var id := str(n["id"])
		var stock := {}
		for good in n["sells"]:
			stock[good] = int(n["sells"][good]["target"])
		for good in n["wants"]:
			stock[good] = int(n["wants"][good]["target"])
		places[id] = {"section": sections[id], "stock": stock}
		order.append(id)
	block_ground(sim.settlement, data, sections)

static func block_ground(town, neighbor_data: Dictionary, sections: Dictionary) -> void:
	for id in sections:
		town.add_static_block(footprint(neighbor_data, sections[id]))
	town.rebuild_navigation()

func found(id: String) -> bool:
	return places.has(id) and sim.settlement.is_revealed(places[id]["section"])

## The settlement whose post the hero is standing at ("" if none).
func at_post() -> String:
	if sim.combat_active:
		return ""
	for id in order:
		if found(id) and Rules.planar_delta(sim.hero.position, post(id)).length() <= float(data.get("trade_reach", 3.0)):
			return id
	return ""

# --- prices -------------------------------------------------------------------------------
func _row(id: String, good: String) -> Dictionary:
	var n := def(id)
	if n["sells"].has(good):
		return n["sells"][good]
	return n["wants"].get(good, {})

## Price factor at a stock level: 1 - swing at double the target, 1 + swing when empty.
func _factor(id: String, good: String, stock: int) -> float:
	var target := float(_row(id, good)["target"])
	var s := clampf(float(stock), 0.0, 2.0 * target)
	return 1.0 + float(data["price_swing"]) * (1.0 - s / target)

func base(good: String) -> int:
	return 2 * int(goods_value.get(good, 1))

## Coins to buy one unit from them at a stock level / coins they pay for one unit.
func buy_price_at(id: String, good: String, stock: int) -> int:
	return maxi(1, ceili(float(base(good)) * _factor(id, good, stock)))

func sell_price_at(id: String, good: String, stock: int) -> int:
	return floori(float(base(good)) * _factor(id, good, stock) * float(data["sell_ratio"]))

func buy_price(id: String, good: String) -> int:
	return buy_price_at(id, good, int(places[id]["stock"].get(good, 0)))

func sell_price(id: String, good: String) -> int:
	return sell_price_at(id, good, int(places[id]["stock"].get(good, 0)))

## Total coins for qty units, price moving after each unit (buying lowers their stock).
func buy_total(id: String, good: String, qty: int) -> int:
	var stock := int(places[id]["stock"].get(good, 0))
	var total := 0
	for i in range(qty):
		total += buy_price_at(id, good, stock - i)
	return total

func sell_total(id: String, good: String, qty: int) -> int:
	var stock := int(places[id]["stock"].get(good, 0))
	var total := 0
	for i in range(qty):
		total += sell_price_at(id, good, stock + i)
	return total

# --- trading ------------------------------------------------------------------------------
func buy_problem(id: String, good: String, qty: int) -> String:
	if not places.has(id) or not def(id)["sells"].has(good) or qty < 1:
		return "They do not sell that."
	if at_post() != id:
		return "Walk to %s's trading post." % def(id)["name"]
	if int(places[id]["stock"][good]) < qty:
		return "They only have %d." % int(places[id]["stock"][good])
	if coins < buy_total(id, good, qty):
		return "Needs %d coins (you have %d)." % [buy_total(id, good, qty), coins]
	if sim.inventory.cargo_total() + qty > sim.inventory.cargo_capacity:
		return "Your backpack is full."
	return ""

func sell_problem(id: String, good: String, qty: int) -> String:
	if not places.has(id) or not def(id)["wants"].has(good) or qty < 1:
		return "They do not buy that."
	if at_post() != id:
		return "Walk to %s's trading post." % def(id)["name"]
	if int(sim.inventory.cargo_snapshot().get(good, 0)) < qty:
		return "Carry it here in your backpack first."
	if int(places[id]["stock"][good]) + qty > 2 * int(_row(id, good)["target"]):
		return "They have enough %s for now." % good
	if sell_total(id, good, qty) < 1:
		return "They would pay nothing for it now."
	return ""

func buy(id: String, good: String, qty: int) -> Dictionary:
	var problem := buy_problem(id, good, qty)
	if problem != "":
		return {"ok": false, "reason": problem}
	var cost := buy_total(id, good, qty)
	if not sim.inventory.accept_cargo({good: qty}):
		return {"ok": false, "reason": "Your backpack is full."}
	coins -= cost
	places[id]["stock"][good] = int(places[id]["stock"][good]) - qty
	trades += 1
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": qty, "coins": -cost})
	return {"ok": true, "reason": "Bought %d %s for %d coins." % [qty, good, cost]}

func sell(id: String, good: String, qty: int) -> Dictionary:
	var problem := sell_problem(id, good, qty)
	if problem != "":
		return {"ok": false, "reason": problem}
	var paid := sell_total(id, good, qty)
	sim.inventory.remove_cargo(good, qty)
	coins += paid
	places[id]["stock"][good] = int(places[id]["stock"][good]) + qty
	trades += 1
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": -qty, "coins": paid})
	return {"ok": true, "reason": "Sold %d %s for %d coins." % [qty, good, paid]}

func blueprint_problem(id: String, building: String) -> String:
	if not places.has(id) or not def(id)["blueprints"].has(building):
		return "They do not sell that blueprint."
	if at_post() != id:
		return "Walk to %s's trading post." % def(id)["name"]
	if sim.settlement.blueprints.has(building):
		return "You already own that blueprint."
	if coins < int(def(id)["blueprints"][building]):
		return "Needs %d coins (you have %d)." % [int(def(id)["blueprints"][building]), coins]
	return ""

func buy_blueprint(id: String, building: String) -> Dictionary:
	var problem := blueprint_problem(id, building)
	if problem != "":
		return {"ok": false, "reason": problem}
	coins -= int(def(id)["blueprints"][building])
	sim.settlement.grant_blueprint(building)
	bought["%s:%s" % [id, building]] = true
	trades += 1
	sim.emit_event({"type": "neighbor_trade", "id": id, "blueprint": building})
	return {"ok": true, "reason": "Bought the %s blueprint." % building.replace("_", " ")}

# --- day tick and fog ----------------------------------------------------------------------
## They make their specialty and use what they want, within finite bounds.
func on_day() -> void:
	for id in order:
		var n := def(id)
		var stock: Dictionary = places[id]["stock"]
		for good in n["sells"]:
			stock[good] = mini(2 * int(n["sells"][good]["target"]), int(stock[good]) + int(n["sells"][good]["per_day"]))
		for good in n["wants"]:
			stock[good] = maxi(0, int(stock[good]) - int(n["wants"][good]["per_day"]))

## Called with sections the fog just lifted from: emits "neighbor_found" for settlements there.
func on_revealed(sections: Array) -> void:
	for id in order:
		if sections.has(places[id]["section"]):
			sim.emit_event({"type": "neighbor_found", "id": id})

# --- save ---------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var list := {}
	for id in order:
		list[id] = {"section": places[id]["section"], "stock": places[id]["stock"].duplicate()}
	return {"coins": coins, "trades": trades, "places": list, "bought": bought.keys()}

static func valid_data(record: Variant, neighbor_data: Dictionary) -> bool:
	if not record is Dictionary or not record.get("coins") is int or int(record["coins"]) < 0 or int(record["coins"]) > 100000000:
		return false
	if not record.get("trades") is int or int(record["trades"]) < 0 or not record.get("places") is Dictionary or not record.get("bought") is Array:
		return false
	if record["places"].size() != neighbor_data["neighbors"].size():
		return false
	var used := {}
	for n in neighbor_data["neighbors"]:
		var row: Variant = record["places"].get(str(n["id"]))
		if not row is Dictionary or not row.get("section") is Vector2i or not row.get("stock") is Dictionary:
			return false
		var s: Vector2i = row["section"]
		if not Valley.valid_section(s) or Valley.is_home(s) or used.has(s):
			return false
		used[s] = true
		var expected: Array = (n["sells"] as Dictionary).keys() + (n["wants"] as Dictionary).keys()
		if row["stock"].size() != expected.size():
			return false
		for good in expected:
			var cap := 2 * int((n["sells"].get(good, n["wants"].get(good, {})))["target"])
			var have: Variant = row["stock"].get(good)
			if not have is int or int(have) < 0 or int(have) > cap:
				return false
	for key in record["bought"]:
		if not key is String or str(key).length() > 48:
			return false
	return true

static func sections_of(record: Dictionary) -> Dictionary:
	var out := {}
	for id in record["places"]:
		out[id] = record["places"][id]["section"]
	return out

func restore(record: Dictionary) -> bool:
	if not valid_data(record, data):
		return false
	places = {}
	order = []
	for n in data["neighbors"]:
		var id := str(n["id"])
		places[id] = {"section": record["places"][id]["section"], "stock": record["places"][id]["stock"].duplicate()}
		order.append(id)
	coins = int(record["coins"])
	trades = int(record["trades"])
	bought = {}
	for key in record["bought"]:
		bought[str(key)] = true
	return true
