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
## M4-04: trade routes are objects owned by the Trading post: id -> {id, stops:[{village, load:[{good, up_to}],
## unload:[{good, keep}]}], trader:int (-1 = none), cur:{...}, trips:[{coins, goods, seconds}]}. A Trader walks the
## stops in order: sells what is set to unload, buys what is set to load, and comes home.
var routes: Dictionary = {}
var _next_route := 1
const MAX_SLOTS := 2
const TRIP_KEEP := 3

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

# --- M4-04: trade routes owned by the Trading post ---------------------------------------------
## Route slots open: the sum of `routes` over built trading posts.
func trade_slots() -> int:
	var slots := 0
	for building in sim.settlement.buildings:
		if str(building.get("kind", "")) == "trading_post":
			slots += int(sim.settlement.level_spec("trading_post", int(building.get("level", 1))).get("routes", 0))
	return slots

## The most village stops one route may have: 1 with a level 1 post, 2 with a level 2 post, 0 without a post.
func max_stops() -> int:
	var most := 0
	for building in sim.settlement.buildings:
		if str(building.get("kind", "")) == "trading_post":
			most = maxi(most, int(sim.settlement.level_spec("trading_post", int(building.get("level", 1))).get("stops", 1)))
	return most

func route_ids() -> Array:
	var ids: Array = routes.keys()
	ids.sort()
	return ids

## The route this person runs ({} when none).
func route_of(worker_id: int) -> Dictionary:
	for id in route_ids():
		if int(routes[id]["trader"]) == worker_id:
			return routes[id]
	return {}

func runs_route(worker) -> bool:
	return Roles.job_of(worker.requested_role) == "trader" and not route_of(worker.recruit_id).is_empty()

func stop_for(route: Dictionary, village: String) -> Dictionary:
	for stop in route.get("stops", []):
		if str(stop["village"]) == village:
			return stop
	return {}

func stop_index(route: Dictionary, village: String) -> int:
	for i in range(route.get("stops", []).size()):
		if str(route["stops"][i]["village"]) == village:
			return i
	return -1

## The keep (unload) or up-to (load) amount a person's route sets for a good at a village, -1 when the route
## does not unload / load that good there.
func slot_limit(worker, village: String, side: String, good: String) -> int:
	var route := route_of(worker.recruit_id)
	var stop := stop_for(route, village)
	for slot in stop.get("unload" if side == "sell" else "load", []):
		if str(slot["good"]) == good:
			return int(slot["keep" if side == "sell" else "up_to"])
	return -1

## Why a route cannot be made or changed ("" = it can). `stops` is the list of stop records;
## `except` is the route being edited (it does not count against the slots).
func routes_problem(stops: Variant, except: int = -1) -> String:
	if not stops is Array or stops.is_empty():
		return "Choose a village for the first stop."
	var seen := {}
	for stop in stops:
		if not stop is Dictionary:
			return "Invalid stop."
		var id := str(stop.get("village", ""))
		if not places.has(id) or not found(id):
			return "Find that village first (walk there)."
		if not opened(id):
			return "Visit the stall first."
		if seen.has(id):
			return "A route visits each village once."
		seen[id] = true
		var loads: Variant = stop.get("load", [])
		var unloads: Variant = stop.get("unload", [])
		if not loads is Array or not unloads is Array or loads.size() > MAX_SLOTS or unloads.size() > MAX_SLOTS:
			return "A stop has at most %d things to load and %d to unload." % [MAX_SLOTS, MAX_SLOTS]
		if loads.is_empty() and unloads.is_empty():
			return "Choose something to sell or to buy."
		var names := {}
		for slot in unloads:
			var good: String = str(slot.get("good", "")) if slot is Dictionary else ""
			if good == "" or not def(id)["wants"].has(good):
				return "%s does not buy %s." % [def(id)["name"], good if good != "" else "that"]
			if names.has("u" + good) or not _amount_ok(slot.get("keep", 0)):
				return "Amounts must be 0-9999, one slot per good."
			names["u" + good] = true
		for slot in loads:
			var good: String = str(slot.get("good", "")) if slot is Dictionary else ""
			if good == "" or not def(id)["sells"].has(good) or not sim.inventory.KINDS.has(good):
				return "%s does not sell %s." % [def(id)["name"], good if good != "" else "that"]
			if names.has("l" + good) or not _amount_ok(slot.get("up_to", 0)):
				return "Amounts must be 0-9999, one slot per good."
			names["l" + good] = true
	if max_stops() == 0:
		return "Build a Trading post first."
	if stops.size() > max_stops():
		return "A level %d Trading post runs %d village stop%s per route." % [max_stops(), max_stops(), "" if max_stops() == 1 else "s"]
	var in_use := 0
	for id in routes:
		if int(id) != except:
			in_use += 1
	if in_use >= trade_slots():
		return "All %d trade routes are in use (upgrade or build another Trading post)." % trade_slots()
	return ""

static func _amount_ok(v: Variant) -> bool:
	return v is int and int(v) >= 0 and int(v) <= 9999

static func _clean_stops(stops: Array) -> Array:
	var out: Array = []
	for stop in stops:
		var loads: Array = []
		for slot in stop.get("load", []):
			loads.append({"good": str(slot["good"]), "up_to": int(slot["up_to"])})
		var unloads: Array = []
		for slot in stop.get("unload", []):
			unloads.append({"good": str(slot["good"]), "keep": int(slot["keep"])})
		out.append({"village": str(stop["village"]), "load": loads, "unload": unloads})
	return out

## Make a route; returns {ok, reason, id}.
func create_route(stops: Array, trader: int = -1) -> Dictionary:
	var problem := routes_problem(stops)
	if problem != "":
		return {"ok": false, "reason": problem, "id": -1}
	var id := _next_route
	_next_route += 1
	routes[id] = {"id": id, "stops": _clean_stops(stops), "trader": -1, "cur": {}, "trips": []}
	if trader >= 0:
		assign_trader(id, trader)
	return {"ok": true, "reason": "Route made.", "id": id}

func edit_route(id: int, stops: Array) -> Dictionary:
	if not routes.has(id):
		return {"ok": false, "reason": "No such route."}
	var problem := routes_problem(stops, id)
	if problem != "":
		return {"ok": false, "reason": problem}
	routes[id]["stops"] = _clean_stops(stops)
	return {"ok": true, "reason": "Route changed."}

func remove_route(id: int) -> Dictionary:
	if not routes.has(id):
		return {"ok": false, "reason": "No such route."}
	routes.erase(id)
	return {"ok": true, "reason": "Route removed."}

## Put a Trader on a route (a person runs one route). The person becomes a Trader.
func assign_trader(id: int, worker_id: int) -> Dictionary:
	if not routes.has(id):
		return {"ok": false, "reason": "No such route."}
	if worker_id < 0 or worker_id >= sim.workers.size() or sim.workers[worker_id].health_status != "healthy":
		return {"ok": false, "reason": "Pick a healthy person."}
	var w = sim.workers[worker_id]
	if w.requested_role == "guard":
		return {"ok": false, "reason": "Guards keep watch; they do not trade."}
	var other := route_of(worker_id)
	if not other.is_empty() and int(other["id"]) != id:
		other["trader"] = -1
	for rid in routes:
		if int(routes[rid]["trader"]) == worker_id:
			routes[rid]["trader"] = -1
	if Roles.job_of(w.requested_role) != "trader":
		sim.apply({"cmd": "faction", "action": "assign", "id": worker_id, "value": "trader"})
	routes[id]["trader"] = worker_id
	return {"ok": true, "reason": "%s trades on route %d." % [w.person_name if w.person_name != "" else "Trader %d" % (worker_id + 1), id]}

## The Trader stepper's + : the best-fitting free person (a Trader with no route first, then the usual +1 pick for
## the Trader job: Unassigned first, Trader trait first) takes the route.
func add_trader(id: int) -> Dictionary:
	if not routes.has(id):
		return {"ok": false, "reason": "No such route."}
	if int(routes[id]["trader"]) >= 0:
		return {"ok": false, "reason": "This route has a Trader already."}
	var pick = null
	for w in sim.workers:
		if w.health_status == "healthy" and Roles.job_of(w.requested_role) == "trader" and route_of(w.recruit_id).is_empty():
			pick = w
			break
	if pick == null:
		var before := {}
		for w in sim.workers:
			before[w.recruit_id] = Roles.job_of(w.requested_role)
		var moved: Dictionary = sim.apply({"cmd": "jobs", "action": "count", "job": "trader", "delta": 1})
		if not moved["ok"]:
			return {"ok": false, "reason": str(moved["reason"])}
		for w in sim.workers:
			if before[w.recruit_id] != "trader" and Roles.job_of(w.requested_role) == "trader":
				pick = w
				break
	if pick == null:
		return {"ok": false, "reason": "Nobody free."}
	return assign_trader(id, pick.recruit_id)

## The Trader stepper's - : the route has no Trader and that person is Unassigned again.
func remove_trader(id: int) -> Dictionary:
	if not routes.has(id) or int(routes[id]["trader"]) < 0:
		return {"ok": false, "reason": "This route has no Trader."}
	var tid := int(routes[id]["trader"])
	routes[id]["trader"] = -1
	routes[id]["cur"] = {}
	sim.apply({"cmd": "faction", "action": "assign", "id": tid, "value": "unassigned"})
	return {"ok": true, "reason": "The route has no Trader."}

func clear_trader(id: int) -> Dictionary:
	if not routes.has(id):
		return {"ok": false, "reason": "No such route."}
	routes[id]["trader"] = -1
	return {"ok": true, "reason": "The route has no Trader."}

func trade_routes_used(except_id: int = -1) -> int:
	return routes.size()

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

## A Trader standing at the post sells what it carries (what they take). Returns units sold. A Trader with the
## Trader trait gets 5% more for a sale (and pays 5% less when buying).
func worker_sell(id: String, worker_id: int, good: String, qty: int) -> int:
	if not opened(id):
		return 0
	var n := mini(qty, room_for(id, good))
	while n > 0 and sell_total(id, good, n) < 1:
		n -= 1
	if n <= 0:
		return 0
	var paid := sell_total(id, good, n)
	paid = roundi(float(paid) * (1.0 + _price_bonus(worker_id)))
	coins += paid
	places[id]["stock"][good] = int(places[id]["stock"][good]) + n
	trades += 1
	_log_trade(worker_id, paid, n)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": -n, "coins": paid, "worker": worker_id})
	return n

## A Trader buys into its own pack with the town's coins. Returns units bought.
func worker_buy(id: String, worker_id: int, good: String, qty: int) -> int:
	if not opened(id):
		return 0
	var n := affordable(id, good, qty)
	if n <= 0:
		return 0
	var cost := roundi(float(buy_total(id, good, n)) * (1.0 - _price_bonus(worker_id)))
	cost = mini(cost, coins)
	coins -= cost
	places[id]["stock"][good] = int(places[id]["stock"][good]) - n
	trades += 1
	_log_trade(worker_id, -cost, n)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": n, "coins": -cost, "worker": worker_id})
	return n

func _price_bonus(worker_id: int) -> float:
	if worker_id < 0 or worker_id >= sim.workers.size():
		return 0.0
	return sim.housing.trait_effect(sim.workers[worker_id], "price")

func _log_trade(worker_id: int, coin_change: int, units: int) -> void:
	var route := route_of(worker_id)
	if route.is_empty():
		return
	if route["cur"].is_empty():
		route["cur"] = {"start": sim.clock.ticks, "coins": 0, "goods": 0}
	route["cur"]["coins"] = int(route["cur"]["coins"]) + coin_change
	route["cur"]["goods"] = int(route["cur"]["goods"]) + units

## Every step: a trip starts when its Trader leaves with a trade job and ends when they are home and empty.
## The last TRIP_KEEP trips give the read-out (coins and goods per trip, round-trip seconds).
func tick_routes() -> void:
	for id in route_ids():
		var route: Dictionary = routes[id]
		var tid := int(route["trader"])
		if tid < 0 or tid >= sim.workers.size():
			continue
		var w = sim.workers[tid]
		if Roles.job_of(w.requested_role) != "trader":
			# Moved to another job: the route has no Trader until someone is put on it.
			route["trader"] = -1
			route["cur"] = {}
			continue
		if Roles.job_of(w.requested_role) != "trader":
			# Moved to another job: the route has no Trader until someone is put on it.
			route["trader"] = -1
			route["cur"] = {}
			continue
		if route["cur"].is_empty():
			if w.job.get("type") == "transport" and (str(w.job["to"]["type"]) == "village" or str(w.job["from"]["type"]) == "village"):
				route["cur"] = {"start": sim.clock.ticks, "coins": 0, "goods": 0}
		elif w.job.is_empty() and w.cargo == 0 and w.position.distance_to(w.home) <= 1.5 and w.state in ["waiting", "idle"]:
			var seconds: float = float(sim.clock.ticks - int(route["cur"]["start"])) * float(sim.fixed_step)
			route["trips"].append({"coins": int(route["cur"]["coins"]), "goods": int(route["cur"]["goods"]), "seconds": snappedf(seconds, 0.1)})
			while route["trips"].size() > TRIP_KEEP:
				route["trips"].pop_front()
			route["cur"] = {}

## One sentence about a route ("Home → Greenrow: sell planks above 10, buy food up to 40").
func route_sentence(route: Dictionary) -> String:
	var parts: Array = ["Home"]
	var legs: Array = []
	for stop in route["stops"]:
		var name := str(def(str(stop["village"])).get("name", stop["village"]))
		parts.append(name)
		var acts: Array = []
		for slot in stop["unload"]:
			acts.append("sell %s above %d" % [slot["good"], int(slot["keep"])])
		for slot in stop["load"]:
			acts.append("buy %s up to %d" % [slot["good"], int(slot["up_to"])])
		legs.append("%s: %s" % [name, ", ".join(acts)])
	parts.append("Home")
	if route["stops"].size() == 1:
		return "Home → %s" % legs[0]
	return "%s (%s)" % [" → ".join(parts), "; ".join(legs)]

## Read-out: the sentence, the Trader, and the last trips' coins, goods and round-trip seconds.
func route_readout(route: Dictionary) -> Dictionary:
	var trips: Array = route["trips"]
	var coins_sum := 0
	var goods_sum := 0
	var seconds_sum := 0.0
	for t in trips:
		coins_sum += int(t["coins"])
		goods_sum += int(t["goods"])
		seconds_sum += float(t["seconds"])
	var n := trips.size()
	var trader := int(route["trader"])
	return {"sentence": route_sentence(route), "trader": trader, "trader_line": ("no Trader" if trader < 0 else str(sim.workers[trader].person_name if sim.workers[trader].person_name != "" else "Trader %d" % (trader + 1))), "trips": n, "coins_per_trip": float(coins_sum) / float(n) if n > 0 else 0.0, "goods_per_trip": float(goods_sum) / float(n) if n > 0 else 0.0, "round_trip_seconds": seconds_sum / float(n) if n > 0 else -1.0}

# --- save ---------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var list := {}
	for id in order:
		list[id] = {"section": places[id]["section"], "stock": places[id]["stock"].duplicate()}
	var route_list: Array = []
	for id in route_ids():
		var r: Dictionary = routes[id]
		route_list.append({"id": int(id), "stops": r["stops"].duplicate(true), "trader": int(r["trader"]), "cur": r["cur"].duplicate(), "trips": r["trips"].duplicate(true)})
	return {"coins": coins, "trades": trades, "places": list, "bought": bought.keys(), "opened": order.filter(opened), "routes": route_list, "next_route": _next_route}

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
	if record.has("routes") and not valid_routes(record["routes"], record.get("next_route", 1), neighbor_data):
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

## Saved routes: shape and content (villages, goods the village really wants or sells, bounded amounts).
static func valid_routes(list: Variant, next_id: Variant, neighbor_data: Dictionary) -> bool:
	if not list is Array or list.size() > 16 or not next_id is int or int(next_id) < 1:
		return false
	var by_id := {}
	for n in neighbor_data["neighbors"]:
		by_id[str(n["id"])] = n
	var seen := {}
	for r in list:
		if not r is Dictionary or not r.get("id") is int or int(r["id"]) < 1 or int(r["id"]) >= int(next_id) or seen.has(int(r["id"])):
			return false
		seen[int(r["id"])] = true
		if not r.get("trader") is int or int(r["trader"]) < -1 or int(r["trader"]) > 999 or not r.get("stops") is Array or r["stops"].is_empty() or r["stops"].size() > 2:
			return false
		if not r.get("cur", {}) is Dictionary or not r.get("trips", []) is Array or r["trips"].size() > TRIP_KEEP:
			return false
		for t in r["trips"]:
			if not t is Dictionary or not t.get("coins") is int or not t.get("goods") is int or not (t.get("seconds") is float or t.get("seconds") is int):
				return false
		for stop in r["stops"]:
			if not stop is Dictionary or not by_id.has(str(stop.get("village", ""))):
				return false
			var n: Dictionary = by_id[str(stop["village"])]
			for pair in [["load", "sells", "up_to"], ["unload", "wants", "keep"]]:
				var slots: Variant = stop.get(pair[0])
				if not slots is Array or slots.size() > MAX_SLOTS:
					return false
				for slot in slots:
					if not slot is Dictionary or not n[pair[1]].has(str(slot.get("good", ""))) or not _amount_ok(slot.get(pair[2])):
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
	_opened.clear()
	for id in record["opened"]:
		_opened[id] = true
	bought = {}
	for key in record["bought"]:
		bought[str(key)] = true
	routes = {}
	_next_route = int(record.get("next_route", 1))
	for r in record.get("routes", []):
		routes[int(r["id"])] = {"id": int(r["id"]), "stops": r["stops"].duplicate(true), "trader": int(r["trader"]), "cur": r["cur"].duplicate(), "trips": r["trips"].duplicate(true)}
	return true
