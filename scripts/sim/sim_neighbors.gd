extends RefCounted
const Roles = preload("res://scripts/core/roles.gd")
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
var _opened: Dictionary = {}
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
	_opened.clear()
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

## Discovery shows the village on the map. Only the hero can open its stall.
func opened(id: String) -> bool:
	return _opened.has(id)

func visit_stall() -> void:
	if sim.risk.is_active():
		return
	var id := at_post()
	if id.is_empty() or opened(id):
		return
	_opened[id] = true
	sim.emit_event({"type": "neighbor_opened", "id": id})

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

## Both quotes drift around their usual rate. Apply the market band before
## the buy/sell spread and whole-coin rounding so target stock reads "fair".
static func price_band(relative_price: float) -> String:
	if relative_price < 0.85:
		return "cheap"
	if relative_price > 1.15:
		return "high"
	return "fair"

func stall_snapshot() -> Dictionary:
	var id := at_post()
	if id.is_empty():
		return {}
	var village := def(id)
	var cargo: Dictionary = sim.inventory.cargo_snapshot()
	var stock: Dictionary = places[id]["stock"]
	var sells: Array[Dictionary] = []
	for good in village["sells"]:
		var have: int = stock[good]
		sells.append({"good": good, "price": buy_price_at(id, good, have), "band": price_band(_factor(id, good, have)),
			"buy_one": buy_problem(id, good, 1), "buy_five": buy_problem(id, good, 5)})
	var buys: Array[Dictionary] = []
	for good in village["wants"]:
		var have: int = stock[good]
		var carried: int = cargo.get(good, 0)
		var row := {"good": good, "price": sell_price_at(id, good, have), "band": price_band(_factor(id, good, have)), "carried": carried}
		if carried > 0:
			row["sell_one"] = sell_problem(id, good, 1)
			row["sell_all"] = sell_problem(id, good, carried)
		buys.append(row)
	var blueprints: Array[Dictionary] = []
	for building in village["blueprints"]:
		blueprints.append({"kind": building, "price": village["blueprints"][building],
			"owned": sim.settlement.blueprints.has(building), "problem": blueprint_problem(id, building)})
	return {"id": id, "name": village["name"], "trait": village["trait"], "sells": sells, "buys": buys,
		"blueprints": blueprints, "coins": coins, "pack": sim.inventory.cargo_total(), "capacity": sim.inventory.cargo_capacity}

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
	visit_stall()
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
	visit_stall()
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
	visit_stall()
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

# --- Phase C: trade routes run by haulers ---------------------------------------------------
## Route slots open: the sum of `routes` over built trading posts.
func trade_slots() -> int:
	var slots := 0
	for building in sim.settlement.buildings:
		if str(building.get("kind", "")) == "trading_post":
			slots += int(sim.settlement.level_spec("trading_post", int(building.get("level", 1))).get("routes", 0))
	return slots

func trade_routes_used(except_id: int = -1) -> int:
	var used := 0
	for w in sim.workers:
		if w.recruit_id != except_id and w.route_def.has("trade") and Roles.hauls(w.requested_role):
			used += 1
	return used

## Units of a good the village will take now (until double its target).
func room_for(id: String, good: String) -> int:
	if not places.has(id) or not def(id)["wants"].has(good):
		return 0
	return maxi(0, 2 * int(_row(id, good)["target"]) - int(places[id]["stock"][good]))

## How many units coins can buy now (price rises as their stock falls), capped by stock and qty.
func affordable(id: String, good: String, qty: int) -> int:
	if not places.has(id) or not def(id)["sells"].has(good):
		return 0
	var n := mini(qty, int(places[id]["stock"][good]))
	while n > 0 and buy_total(id, good, n) > coins:
		n -= 1
	return n

## Why a route cannot be set ("" = it can). rule: {trade, sell, sell_above, buy, buy_below}.
func route_problem(worker_id: int, rule: Dictionary) -> String:
	if worker_id < 0 or worker_id >= sim.workers.size() or not Roles.hauls(sim.workers[worker_id].requested_role):
		return "Pick a Hauler (People tab: set someone to Hauler)."
	var id := str(rule.get("trade", ""))
	if not places.has(id) or not found(id):
		return "Find that village first (walk there)."
	if not opened(id):
		return "Visit the stall first."
	var sell := str(rule.get("sell", ""))
	var buy := str(rule.get("buy", ""))
	if sell == "" and buy == "":
		return "Choose something to sell or to buy."
	if sell != "" and not def(id)["wants"].has(sell):
		return "%s does not buy %s." % [def(id)["name"], sell]
	if buy != "" and (not def(id)["sells"].has(buy) or not sim.inventory.KINDS.has(buy)):
		return "%s does not sell %s." % [def(id)["name"], buy]
	for key in ["sell_above", "buy_below"]:
		var v: Variant = rule.get(key, 0)
		if not v is int or int(v) < 0 or int(v) > 9999:
			return "Amounts must be 0-9999."
	if not sim.workers[worker_id].route_def.has("trade") and trade_routes_used(worker_id) >= trade_slots():
		return "Build a Trading post first." if trade_slots() == 0 else "All %d trade routes are in use (upgrade or build another Trading post)." % trade_slots()
	return ""

## A hauler standing at the post sells what it carries (what they take). Returns units sold.
func worker_sell(id: String, worker_id: int, good: String, qty: int) -> int:
	if not opened(id):
		return 0
	var n := mini(qty, room_for(id, good))
	while n > 0 and sell_total(id, good, n) < 1:
		n -= 1
	if n <= 0:
		return 0
	var paid := sell_total(id, good, n)
	coins += paid
	places[id]["stock"][good] = int(places[id]["stock"][good]) + n
	trades += 1
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": -n, "coins": paid, "worker": worker_id})
	return n

## A hauler buys into its own pack with the town's coins. Returns units bought.
func worker_buy(id: String, worker_id: int, good: String, qty: int) -> int:
	if not opened(id):
		return 0
	var n := affordable(id, good, qty)
	if n <= 0:
		return 0
	var cost := buy_total(id, good, n)
	coins -= cost
	places[id]["stock"][good] = int(places[id]["stock"][good]) - n
	trades += 1
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": n, "coins": -cost, "worker": worker_id})
	return n

# --- save ---------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var list := {}
	for id in order:
		list[id] = {"section": places[id]["section"], "stock": places[id]["stock"].duplicate()}
	return {"coins": coins, "trades": trades, "places": list, "bought": bought.keys(), "opened": order.filter(opened)}

static func valid_data(record: Variant, neighbor_data: Dictionary, legacy: bool = false) -> bool:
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
	if not legacy:
		var visited: Variant = record.get("opened")
		if not visited is Array or visited.size() > record["places"].size():
			return false
		var seen := {}
		for id in visited:
			if not id is String or not record["places"].has(id) or seen.has(id):
				return false
			seen[id] = true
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
	_opened.clear()
	for id in record["opened"]:
		_opened[id] = true
	bought = {}
	for key in record["bought"]:
		bought[str(key)] = true
	return true
