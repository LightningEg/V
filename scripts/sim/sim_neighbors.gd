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
	return maxi(1, ceili(float(base(good)) * _factor(id, good, stock) * buy_mult(id, good)))

func sell_price_at(id: String, good: String, stock: int) -> int:
	return floori(float(base(good)) * _factor(id, good, stock) * float(data["sell_ratio"]) * sell_mult(id))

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
		sells.append({"good": good, "price": buy_price_at(id, good, have), "band": price_band(_factor(id, good, have) * buy_mult(id, good)),
			"buy_one": buy_problem(id, good, 1), "buy_five": buy_problem(id, good, 5)})
	var buys: Array[Dictionary] = []
	for good in village["wants"]:
		var have: int = stock[good]
		var carried: int = cargo.get(good, 0)
		var row := {"good": good, "price": sell_price_at(id, good, have), "band": price_band(_factor(id, good, have) * sell_mult(id)), "carried": carried}
		if carried > 0:
			row["sell_one"] = sell_problem(id, good, 1)
			row["sell_all"] = sell_problem(id, good, carried)
		buys.append(row)
	var blueprints: Array[Dictionary] = []
	for building in village["blueprints"]:
		blueprints.append({"kind": building, "price": village["blueprints"][building],
			"owned": sim.settlement.blueprints.has(building), "problem": blueprint_problem(id, building)})
	return {"id": id, "name": village["name"], "trait": village["trait"], "sells": sells, "buys": buys,
		"blueprints": blueprints, "coins": coins, "pack": sim.inventory.cargo_total(), "capacity": sim.inventory.cargo_capacity,
		"friend": friend_line(id), "request": _request_row(id)}

func _request_row(id: String) -> Dictionary:
	if not requests.has(id):
		return {}
	return {"text": request_text(id), "problem": request_problem(id)}

## "●●○ Friendly · 210 pts (290 to Trusted)" for headers and rows.
func friend_line(id: String) -> String:
	var level := friend_level(id)
	var line := "%s %s · %d pts" % [friend_pips(id), level_name(level), friend_points(id)]
	if level < 2:
		line += " (%d to %s)" % [friend_next(id), level_name(level + 1)]
	return line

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
	add_friendship(id, cost)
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
	add_friendship(id, paid)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": -qty, "coins": paid})
	return {"ok": true, "reason": "Sold %d %s for %d coins." % [qty, good, paid]}

func blueprint_problem(id: String, building: String) -> String:
	if not places.has(id) or not def(id)["blueprints"].has(building):
		return "They do not sell that blueprint."
	if at_post() != id:
		return "Walk to %s's trading post." % def(id)["name"]
	if sim.settlement.blueprints.has(building):
		return "You already own that blueprint."
	if coins < blueprint_price(id, building):
		return "Needs %d coins (you have %d)." % [blueprint_price(id, building), coins]
	return ""

func buy_blueprint(id: String, building: String) -> Dictionary:
	var problem := blueprint_problem(id, building)
	if problem != "":
		return {"ok": false, "reason": problem}
	coins -= blueprint_price(id, building)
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
		if friend_level(id) >= 1 and not requests.has(id):
			_new_request(id)

## Called with sections the fog just lifted from: emits "neighbor_found" for settlements there.
func on_revealed(sections: Array) -> void:
	for id in order:
		if sections.has(places[id]["section"]):
			sim.emit_event({"type": "neighbor_found", "id": id})

# --- M4-09: requests and the wanderer's direction hint ---------------------------------------
## One open request per Friendly village, no expiry; a new one appears at the dawn after it is done.
var requests: Dictionary = {}
var request_n: Dictionary = {}
var hinted := false
const HQ_POINT := Vector3(0, 0, 4)

func _new_request(id: String) -> void:
	var wants: Array = def(id)["wants"].keys()
	var n: int = int(request_n.get(id, 0))
	var good: String = str(wants[n % wants.size()])
	var worth := int(friend_cfg().get("request_worth", 50))
	requests[id] = {"good": good, "qty": maxi(1, int(round(float(worth) / float(maxi(1, int(goods_value.get(good, 1))))))) }
	request_n[id] = n + 1

func request_reward(id: String) -> Dictionary:
	if not requests.has(id):
		return {}
	var req: Dictionary = requests[id]
	var worth := int(req["qty"]) * int(goods_value.get(req["good"], 1))
	return {"coins": int(round(float(worth) * float(friend_cfg().get("request_coins", 0.6)))),
		"friendship": int(round(float(worth) * float(friend_cfg().get("request_friend", 0.8))))}

func request_text(id: String) -> String:
	if not requests.has(id):
		return ""
	var req: Dictionary = requests[id]
	var reward := request_reward(id)
	return "%s would love %d %s: +%d friendship, +%d coins" % [def(id)["name"], req["qty"], req["good"], reward["friendship"], reward["coins"]]

func request_problem(id: String) -> String:
	if not requests.has(id):
		return "No open request."
	if at_post() != id:
		return "Walk to %s's trading post." % def(id)["name"]
	var req: Dictionary = requests[id]
	var have: int = sim.inventory.cargo_snapshot().get(req["good"], 0)
	if have < int(req["qty"]):
		return "Needs %d %s in your pack (you have %d)." % [req["qty"], req["good"], have]
	return ""

## The hero hands the goods over: goods, coins, points and the request change together or not at all.
func fulfil_request(id: String) -> Dictionary:
	var problem := request_problem(id)
	if problem != "":
		return {"ok": false, "reason": problem}
	var req: Dictionary = requests[id]
	sim.inventory.remove_cargo(req["good"], int(req["qty"]))
	visit_stall()
	_complete_request(id)
	return {"ok": true, "reason": "Request done for %s." % def(id)["name"]}

func _complete_request(id: String) -> void:
	var reward := request_reward(id)
	var req: Dictionary = requests[id]
	requests.erase(id)
	coins += int(reward["coins"])
	sim.emit_event({"type": "request_done", "id": id, "good": req["good"], "qty": req["qty"], "coins": reward["coins"], "friendship": reward["friendship"]})
	add_friendship(id, int(reward["friendship"]))

## The village nearest to HQ that nobody has opened yet ("" when all are).
func hint_target() -> String:
	var best := ""
	var best_d := INF
	for id in order:
		if opened(id):
			continue
		var d := Rules.planar_delta(HQ_POINT, post(id)).length()
		if d < best_d:
			best_d = d
			best = id
	return best

func hint_direction(id: String) -> String:
	var delta := Rules.planar_delta(HQ_POINT, post(id))
	if absf(delta.x) >= absf(delta.z):
		return "east" if delta.x > 0.0 else "west"
	return "south" if delta.z > 0.0 else "north"

func hint_text(id: String) -> String:
	return "I came from the %s. %s live there." % [hint_direction(id), str(def(id)["trait"])]

## The arrow shows from the first hint until a village is opened.
func hint_active() -> bool:
	return hinted and hint_target() != "" and _opened.is_empty()

## The first wanderer before any village is opened tells where to go. {} when there is nothing to say.
func wanderer_hint() -> Dictionary:
	if hinted or not _opened.is_empty():
		return {}
	var id := hint_target()
	if id == "":
		return {}
	hinted = true
	return {"id": id, "text": hint_text(id)}

# --- M4-07: friendship (points = coin value traded with that village) --------------------------
var friendship: Dictionary = {}

func friend_cfg() -> Dictionary:
	return data.get("friendship", {})

func friend_points(id: String) -> int:
	return int(friendship.get(id, 0))

## 0 Known, 1 Friendly (150), 2 Trusted (500).
func friend_level(id: String) -> int:
	var pts := friend_points(id)
	if pts >= int(friend_cfg().get("trusted", 500)):
		return 2
	return 1 if pts >= int(friend_cfg().get("friendly", 150)) else 0

static func level_name(level: int) -> String:
	return ["Known", "Friendly", "Trusted"][clampi(level, 0, 2)]

## Pips for U5: Known ●○○, Friendly ●●○, Trusted ●●●.
func friend_pips(id: String) -> String:
	var level := friend_level(id) + 1
	return "●".repeat(level) + "○".repeat(3 - level)

## Points still needed for the next level (0 at Trusted).
func friend_next(id: String) -> int:
	var level := friend_level(id)
	if level >= 2:
		return 0
	return int(friend_cfg().get("friendly" if level == 0 else "trusted", 150)) - friend_points(id)

## Coins traded count as points; reaching a level runs its unlock once and raises an event.
func add_friendship(id: String, coins_traded: int) -> void:
	if coins_traded <= 0 or not places.has(id):
		return
	var before := friend_level(id)
	friendship[id] = friend_points(id) + coins_traded
	var after := friend_level(id)
	for level in range(before + 1, after + 1):
		_unlock(id, level)
		sim.emit_event({"type": "friendship_level", "id": id, "level": level})

func _unlock(id: String, level: int) -> void:
	# Greenrow's farm blueprint comes with Friendly (granting is idempotent, so a loaded game cannot double it).
	if level == 1 and id == "greenrow":
		sim.settlement.grant_blueprint("farm")

func buy_mult(id: String, good: String) -> float:
	var m := 1.0
	if friend_level(id) >= 1 and id == "ashforge" and good == "tools":
		m *= float(friend_cfg().get("tools_sale", 0.8))
	if friend_level(id) >= 2:
		m *= float(friend_cfg().get("trusted_buy", 0.85))
	return m

func sell_mult(id: String) -> float:
	return float(friend_cfg().get("trusted_sell", 1.15)) if friend_level(id) >= 2 else 1.0

func blueprint_price(id: String, building: String) -> int:
	var price := int(def(id)["blueprints"][building])
	if id == "ashforge" and building == "smelter" and friend_level(id) >= 1:
		price = int(floor(float(price) * float(friend_cfg().get("smelter_discount", 0.5))))
	return price

## Farms work 20% faster once Greenrow is Friendly (seed stock).
func farm_factor(station_kind: String) -> float:
	return float(friend_cfg().get("seed_farms", 1.2)) if station_kind == "farm" and friend_level("greenrow") >= 1 else 1.0

## Trader pack with the lumber cart: +50% on routes that stop at a Friendly Timberhold.
func trader_pack(route: Dictionary, base_cap: int) -> int:
	if friend_level("timberhold") >= 1 and village_stops(route).any(func(st): return str(st["village"]) == "timberhold"):
		var cap := int(floor(float(base_cap) * float(friend_cfg().get("cart_pack", 1.5))))
		return mini(cap, int(sim.config["workers"]["cargo"]) + 8)
	return base_cap

## Days between migrant arrivals from friendly villages (wired in M5-02): 0 = none yet.
func migrant_days() -> int:
	var best := 0
	for id in order:
		var level := friend_level(id)
		if level >= 2:
			return int(friend_cfg().get("migrants_trusted_days", 2))
		if level >= 1:
			best = int(friend_cfg().get("migrants_friendly_days", 4))
	return best

# --- M4-04: routes are owned by the Trading post and run by Traders -----------------------------
## A route: {id, trader_id (-1 = none), stops: [{village ("" = home), load: [{good, up_to}], unload: [{good, keep}]}]}.
## The first and last stops are home; the stops between are villages. Optional load fields:
## at home `floor` (leave at least this much in storage), at a village `until` (stop buying when home stock reaches it).
var routes: Array = []
var next_route_id := 1

## Route slots open: the sum of `routes` over built trading posts.
func trade_slots() -> int:
	var slots := 0
	for building in sim.settlement.buildings:
		if str(building.get("kind", "")) == "trading_post":
			slots += int(sim.settlement.level_spec("trading_post", int(building.get("level", 1))).get("routes", 0))
	return slots

## Village stops one route may chain: 1 at level 1, 2 at level 2 (best post wins).
func max_village_stops() -> int:
	var best := 0
	for building in sim.settlement.buildings:
		if str(building.get("kind", "")) == "trading_post":
			best = maxi(best, int(sim.settlement.level_spec("trading_post", int(building.get("level", 1))).get("stops", 1)))
	return best

func trade_routes_used() -> int:
	return routes.size()

func route_by_id(route_id: int) -> Dictionary:
	for r in routes:
		if int(r["id"]) == route_id:
			return r
	return {}

## The route this person runs ({} when none).
func route_of(worker_id: int) -> Dictionary:
	for r in routes:
		if int(r["trader_id"]) == worker_id:
			return r
	return {}

func village_stops(route: Dictionary) -> Array:
	return (route["stops"] as Array).filter(func(st): return str(st["village"]) != "")

## Why a route cannot be saved ("" = it can). `except_id` is the route being edited (its slot is free).
func route_problem(route: Dictionary, except_id: int = -1) -> String:
	var stops: Variant = route.get("stops")
	if not stops is Array or stops.size() < 3 or stops.size() > 4:
		return "A route is home, one or two villages, and home."
	var ends_ok: bool = str(stops[0].get("village", "x")) == "" and str(stops[stops.size() - 1].get("village", "x")) == ""
	if not ends_ok:
		return "A route starts and ends at home."
	var villages: int = stops.size() - 2
	for st in stops:
		var vid := str(st.get("village", "")) if st is Dictionary else ""
		if vid != "":
			if not places.has(vid) or not found(vid):
				return "Find that village first (walk there)."
			if not opened(vid):
				return "Visit the stall first."
	if trade_slots() == 0:
		return "Build a Trading post first."
	if villages > max_village_stops():
		return "Upgrade the Trading post to chain two villages."
	var used := 0
	for r in routes:
		if int(r["id"]) != except_id:
			used += 1
	if used >= trade_slots():
		return "All %d trade routes are in use (upgrade or build another Trading post)." % trade_slots()
	var any := false
	for i in range(stops.size()):
		var st: Variant = stops[i]
		if not st is Dictionary or not st.get("load") is Array or not st.get("unload") is Array:
			return "Every stop needs load and unload lists."
		var id := str(st.get("village", ""))
		if (i > 0 and i < stops.size() - 1) != (id != ""):
			return "Only the middle stops are villages."
		if id != "":
			if not places.has(id) or not found(id):
				return "Find that village first (walk there)."
			if not opened(id):
				return "Visit the stall first."
		for entry in st["load"]:
			if not entry is Dictionary or not sim.inventory.KINDS.has(str(entry.get("good", ""))):
				return "Pick a known good to load."
			if id != "" and not def(id)["sells"].has(str(entry["good"])):
				return "%s does not sell %s." % [def(id)["name"], entry["good"]]
			var cap: Variant = entry.get("up_to", 0)
			if not cap is int or int(cap) < 1 or int(cap) > 9999:
				return "Amounts must be 1-9999."
			for extra in ["floor", "until"]:
				if entry.has(extra) and (not entry[extra] is int or int(entry[extra]) < 0 or int(entry[extra]) > 9999):
					return "Amounts must be 0-9999."
			any = true
		for entry in st["unload"]:
			if not entry is Dictionary or not sim.inventory.KINDS.has(str(entry.get("good", ""))):
				return "Pick a known good to unload."
			if id != "" and not def(id)["wants"].has(str(entry["good"])):
				return "%s does not buy %s." % [def(id)["name"], entry["good"]]
			var keep: Variant = entry.get("keep", 0)
			if not keep is int or int(keep) < 0 or int(keep) > 9999:
				return "Amounts must be 0-9999."
	if not any:
		return "Choose something to load."
	return ""

## Adds a route (id < 0) or replaces route `route_id`. Returns {ok, reason, id}. The trader is kept unless given.
func save_route(route: Dictionary, route_id: int = -1) -> Dictionary:
	var problem := route_problem(route, route_id)
	if problem != "":
		return {"ok": false, "reason": problem, "id": route_id}
	var trader := int(route.get("trader_id", -1))
	if route_id >= 0:
		var old := route_by_id(route_id)
		if old.is_empty():
			return {"ok": false, "reason": "No such route.", "id": route_id}
		if not route.has("trader_id"):
			trader = int(old["trader_id"])
	if trader >= 0 and (trader >= sim.workers.size() or Roles.job_of(sim.workers[trader].requested_role) != "trader"):
		return {"ok": false, "reason": "Pick a Trader (People tab: set someone to Trader).", "id": route_id}
	var other := route_of(trader) if trader >= 0 else {}
	if not other.is_empty() and int(other["id"]) != route_id:
		return {"ok": false, "reason": "That Trader already runs another route.", "id": route_id}
	var clean := {"id": route_id if route_id >= 0 else next_route_id, "trader_id": trader, "stops": (route["stops"] as Array).duplicate(true)}
	if route_id >= 0:
		for i in range(routes.size()):
			if int(routes[i]["id"]) == route_id:
				routes[i] = clean
	else:
		next_route_id += 1
		routes.append(clean)
	return {"ok": true, "reason": "", "id": int(clean["id"])}

func remove_route(route_id: int) -> bool:
	for i in range(routes.size()):
		if int(routes[i]["id"]) == route_id:
			routes.remove_at(i)
			return true
	return false

func set_trader(route_id: int, worker_id: int) -> String:
	var r := route_by_id(route_id)
	if r.is_empty():
		return "No such route."
	if worker_id >= 0:
		if worker_id >= sim.workers.size() or Roles.job_of(sim.workers[worker_id].requested_role) != "trader":
			return "Pick a Trader (People tab: set someone to Trader)."
		var other := route_of(worker_id)
		if not other.is_empty() and int(other["id"]) != route_id:
			return "That Trader already runs another route."
	r["trader_id"] = worker_id
	return ""

## One-stop route from the old rule shape {trade, sell, sell_above, buy, buy_below} (M4-04 migration and the legacy command).
static func route_from_rule(rule: Dictionary, trader_id: int, cap: int = 8) -> Dictionary:
	var home_load: Array = []
	var village_unload: Array = []
	var village_load: Array = []
	if str(rule.get("sell", "")) != "":
		home_load.append({"good": str(rule["sell"]), "up_to": maxi(1, cap), "floor": int(rule.get("sell_above", 0))})
		village_unload.append({"good": str(rule["sell"]), "keep": 0})
	if str(rule.get("buy", "")) != "":
		village_load.append({"good": str(rule["buy"]), "up_to": maxi(1, cap), "until": int(rule.get("buy_below", 0))})
	return {"id": -1, "trader_id": trader_id, "stops": [
		{"village": "", "load": home_load, "unload": []},
		{"village": str(rule.get("trade", "")), "load": village_load, "unload": village_unload},
		{"village": "", "load": [], "unload": []}]}

func _good_name(good: String) -> String:
	return good.replace("_", " ")

## One line for a route: "Home → Greenrow: sell planks above 10, buy food up to 40".
func route_sentence(route: Dictionary) -> String:
	var parts: Array = ["Home"]
	var acts: Array = []
	for st in route["stops"]:
		var id := str(st["village"])
		if id == "":
			for e in st["load"]:
				var line := "take %s" % _good_name(str(e["good"]))
				if int(e.get("floor", 0)) > 0:
					line = "sell %s above %d" % [_good_name(str(e["good"])), int(e["floor"])]
				acts.append(line)
			continue
		parts.append(str(def(id).get("name", id)))
		for e in st["unload"]:
			if not acts.any(func(a): return str(a).begins_with("sell %s" % _good_name(str(e["good"])))):
				acts.append("sell %s" % _good_name(str(e["good"])))
		for e in st["load"]:
			acts.append("buy %s up to %d" % [_good_name(str(e["good"])), int(e.get("until", e["up_to"]))])
	parts.append("Home")
	var head := " → ".join(parts) if parts.size() > 3 else "Home → %s" % parts[1]
	var text := head + (": " + ", ".join(acts) if not acts.is_empty() else "")
	if int(route["trader_id"]) < 0:
		text += " (no Trader)"
	return text

## M4-04b: trips finished on this route, newest last (runtime only, last 3 kept): {coins, goods, seconds}.
var trip_log: Dictionary = {}

func record_trip(route_id: int, coins_delta: int, goods: int, seconds: float) -> void:
	var log: Array = trip_log.get(route_id, [])
	log.append({"coins": coins_delta, "goods": goods, "seconds": seconds})
	while log.size() > 3:
		log.pop_front()
	trip_log[route_id] = log

## Averages over the last 3 trips: {trips, coins, goods, seconds} (zeros before the first trip).
func route_report(route_id: int) -> Dictionary:
	var log: Array = trip_log.get(route_id, [])
	if log.is_empty():
		return {"trips": 0, "coins": 0, "goods": 0, "seconds": 0.0}
	var c := 0
	var g := 0
	var t := 0.0
	for e in log:
		c += int(e["coins"])
		g += int(e["goods"])
		t += float(e["seconds"])
	return {"trips": log.size(), "coins": int(round(float(c) / log.size())), "goods": int(round(float(g) / log.size())), "seconds": t / log.size()}

## Trader trait: +5% on that person's sales, -5% on their buys (M4-04).
func _trader_trait(worker_id: int) -> bool:
	return worker_id >= 0 and worker_id < sim.workers.size() and sim.workers[worker_id].survivor_trait == "trader"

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
	if _trader_trait(worker_id):
		paid = int(round(float(paid) * 1.05))
	coins += paid
	places[id]["stock"][good] = int(places[id]["stock"][good]) + n
	trades += 1
	add_friendship(id, paid)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": -n, "coins": paid, "worker": worker_id})
	if requests.has(id) and requests[id]["good"] == good and n >= int(requests[id]["qty"]):
		_complete_request(id)
	return n

## A hauler buys into its own pack with the town's coins. Returns units bought.
func worker_buy(id: String, worker_id: int, good: String, qty: int) -> int:
	if not opened(id):
		return 0
	var n := affordable(id, good, qty)
	if n <= 0:
		return 0
	var cost := buy_total(id, good, n)
	if _trader_trait(worker_id):
		cost = int(round(float(cost) * 0.95))
	coins -= cost
	places[id]["stock"][good] = int(places[id]["stock"][good]) - n
	trades += 1
	add_friendship(id, cost)
	sim.emit_event({"type": "neighbor_trade", "id": id, "good": good, "qty": n, "coins": -cost, "worker": worker_id})
	return n

# --- save ---------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var list := {}
	for id in order:
		list[id] = {"section": places[id]["section"], "stock": places[id]["stock"].duplicate()}
	return {"coins": coins, "trades": trades, "places": list, "bought": bought.keys(), "opened": order.filter(opened), "routes": routes.duplicate(true), "next_route": next_route_id, "friendship": friendship.duplicate(), "requests": requests.duplicate(true), "request_n": request_n.duplicate(), "hinted": hinted}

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
		# A save from before a village started wanting a good has no stock row for it yet (filled on restore).
		if row["stock"].size() > expected.size():
			return false
		for good in row["stock"]:
			if not expected.has(good):
				return false
		for good in row["stock"]:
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
		var points: Variant = record.get("friendship", {})
		if not points is Dictionary:
			return false
		for fid in points:
			if not record["places"].has(fid) or not points[fid] is int or int(points[fid]) < 0 or int(points[fid]) > 100000000:
				return false
		var asks: Variant = record.get("requests", {})
		var counts: Variant = record.get("request_n", {})
		if not asks is Dictionary or not counts is Dictionary or not record.get("hinted", false) is bool:
			return false
		for rid in asks:
			var village := _village_row(neighbor_data, str(rid))
			var ask: Variant = asks[rid]
			if village.is_empty() or not ask is Dictionary or not ask.get("good") is String or not village["wants"].has(ask["good"]) or not ask.get("qty") is int or int(ask["qty"]) < 1 or int(ask["qty"]) > 999:
				return false
		for rid in counts:
			if _village_row(neighbor_data, str(rid)).is_empty() or not counts[rid] is int or int(counts[rid]) < 0 or int(counts[rid]) > 1000000:
				return false
		if not valid_routes(record.get("routes", []), record.get("next_route", 1), neighbor_data):
			return false
	return true

static func _village_row(neighbor_data: Dictionary, id: String) -> Dictionary:
	for n in neighbor_data["neighbors"]:
		if str(n["id"]) == id:
			return n
	return {}

## Shape check for saved route objects (limits and content only; the Trading post's slots are checked when routes run).
static func valid_routes(list: Variant, next_id: Variant, neighbor_data: Dictionary) -> bool:
	if not list is Array or not next_id is int or int(next_id) < 1 or list.size() > 8:
		return false
	var ids := {}
	var traders := {}
	var villages := {}
	for n in neighbor_data["neighbors"]:
		villages[str(n["id"])] = n
	for r in list:
		if not r is Dictionary or not r.get("id") is int or not r.get("trader_id") is int or not r.get("stops") is Array:
			return false
		var rid: int = r["id"]
		var trader: int = r["trader_id"]
		if rid < 1 or rid >= int(next_id) or ids.has(rid) or trader < -1 or trader > 1000 or (trader >= 0 and traders.has(trader)):
			return false
		ids[rid] = true
		if trader >= 0:
			traders[trader] = true
		var stops: Array = r["stops"]
		if stops.size() < 3 or stops.size() > 4:
			return false
		for i in range(stops.size()):
			var st: Variant = stops[i]
			if not st is Dictionary or not st.get("village") is String or not st.get("load") is Array or not st.get("unload") is Array:
				return false
			var vid: String = st["village"]
			if (i > 0 and i < stops.size() - 1) != (vid != "") or (vid != "" and not villages.has(vid)):
				return false
			if st["load"].size() > 3 or st["unload"].size() > 3:
				return false
			for e in st["load"]:
				if not e is Dictionary or not e.get("good") is String or not e.get("up_to") is int or int(e["up_to"]) < 1 or int(e["up_to"]) > 9999:
					return false
				if vid != "" and not villages[vid]["sells"].has(e["good"]):
					return false
				for extra in ["floor", "until"]:
					if e.has(extra) and (not e[extra] is int or int(e[extra]) < 0 or int(e[extra]) > 9999):
						return false
			for e in st["unload"]:
				if not e is Dictionary or not e.get("good") is String or not e.get("keep") is int or int(e["keep"]) < 0 or int(e["keep"]) > 9999:
					return false
				if vid != "" and not villages[vid]["wants"].has(e["good"]):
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
		for good in n["wants"]:
			if not places[id]["stock"].has(good):
				places[id]["stock"][good] = int(n["wants"][good]["target"])
		order.append(id)
	coins = int(record["coins"])
	trades = int(record["trades"])
	_opened.clear()
	for id in record["opened"]:
		_opened[id] = true
	bought = {}
	for key in record["bought"]:
		bought[str(key)] = true
	routes = (record["routes"] as Array).duplicate(true) if record.has("routes") else []
	next_route_id = int(record.get("next_route", 1))
	trip_log = {}
	friendship = (record.get("friendship", {}) as Dictionary).duplicate()
	requests = (record.get("requests", {}) as Dictionary).duplicate(true)
	request_n = (record.get("request_n", {}) as Dictionary).duplicate()
	hinted = bool(record.get("hinted", false))
	return true
