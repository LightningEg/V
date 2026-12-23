extends RefCounted
## V2 Frontier & Trade on main (owner 2026-12-10): the Market side of the Trading post.
## Traders (people, M4-04) run every route; there are no carts.
##
## * Lists: every good has a mode (off / sell / buy) with a price rule. Sell keeps `keep` units and sells
##   the rest when the village price passes the rule (any / fair or better / high only). Buy tops stock up
##   to `upto` once it falls below `below`, when the price passes the rule (any / fair or better / cheap only).
##   Visiting traders trade by the lists; Traders on routes follow their stop cargo and also obey a list's
##   price rule for that good.
## * Coin floor: Traders and visitors never spend the purse below it (no debt, nothing breaks).
## * Route risk (frontier only): Traders walk the valley safely (they path around nests). A stop beyond the
##   valley means a trip away from the gate, with risk from distance and uncleared frontier nests near the
##   line. On a bad roll (seeded per route and trip, so loading never re-rolls) the Trader drops the load
##   and walks home: the goods are lost with an event, the person never is. Each escort fighter halves the
##   risk; two make it safe.
## * Visitors: Friendly villages within range send a trader every few days (Trusted: daily). The visitor
##   walks from their village (or the valley gate) to your storage, trades a small load each way through the
##   lists at a convenience cut, and walks back. Visitors are not saved: one walking in has not traded yet,
##   one walking out has finished. Stage 2: visitors are off in R1 (data/trade.json visitors.enabled).
const Frontier = preload("res://scripts/sim/sim_frontier.gd")
const MODES := ["off", "sell", "buy"]
const SELL_RULES := ["any", "fair", "high"]
const BUY_RULES := ["any", "fair", "cheap"]
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## good -> {mode, keep, below, upto, rule}
var lists: Dictionary = {}
var coin_floor := 0
## route id -> [fighter ids]
var escorts: Dictionary = {}
## route id -> trips that went beyond the valley (seeds the risk roll)
var away_trips: Dictionary = {}
var loads_lost := 0
## village id -> last day a visitor came
var last_visit: Dictionary = {}
## Last few trade notes for the sheet.
var log_lines: Array = []
## Walking visitors (runtime only): [{id, village, position, route: Array[Vector3], state: "in"|"out", load: {good: n}}]
var visitors: Array = []
var _next_visitor := 1

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["trade"]
	coin_floor = int(cfg["coin_floor"])

# --- lists ------------------------------------------------------------------------------------
func rule_of(good: String) -> Dictionary:
	return lists.get(good, {"mode": "off", "keep": 0, "below": 0, "upto": 0, "rule": "any"})

## {mode, keep, below, upto, rule}; problem text or "".
func set_rule(good: String, rule: Dictionary) -> String:
	if not sim.inventory.KINDS.has(good) or good == "ammo":
		return "Unknown good."
	var mode := str(rule.get("mode", "off"))
	if not MODES.has(mode):
		return "Mode is off, sell or buy."
	var row := {"mode": mode, "keep": int(rule.get("keep", 0)), "below": int(rule.get("below", 0)), "upto": int(rule.get("upto", 0)), "rule": str(rule.get("rule", "any"))}
	for key in ["keep", "below", "upto"]:
		if row[key] < 0 or row[key] > 9999:
			return "Amounts must be 0-9999."
	if mode == "sell" and not SELL_RULES.has(row["rule"]):
		return "Sell rule is any, fair or high."
	if mode == "buy" and not BUY_RULES.has(row["rule"]):
		return "Buy rule is any, fair or cheap."
	if mode == "off" and not (SELL_RULES + BUY_RULES).has(row["rule"]):
		return "Price rule is any, fair, high or cheap."
	if mode == "buy" and row["upto"] < row["below"]:
		row["upto"] = row["below"]
	# Stage 2 (one trade surface): a route card can set a good's price rule without a Sell/Buy list.
	# The line stays as mode "off" (no list trading) and only Traders read its rule.
	if mode == "off" and row["rule"] == "any":
		lists.erase(good)
	else:
		lists[good] = row
	return ""

func set_floor(value: int) -> String:
	if value < 0 or value > 100000:
		return "Coin floor must be 0-100000."
	coin_floor = value
	return ""

## Coins the lists, Traders and visitors may spend now.
func budget() -> int:
	return maxi(0, int(sim.neighbors.coins) - coin_floor)

static func sell_ok(rule: String, word: String) -> bool:
	match rule:
		"fair":
			return word != "cheap"
		"high":
			return word == "high"
	return true

static func buy_ok(rule: String, word: String) -> bool:
	match rule:
		"fair":
			return word != "high"
		"cheap":
			return word == "cheap"
	return true

## May a Trader sell this good at this village now (the good's price rule, if any)?
## The rule binds sales unless the good is on a Buy list (whose rule is about buying); a rule set from a
## route card ("off" line) binds both ways (a sell word never blocks a buy and the other way round).
func trader_may_sell(village: String, good: String) -> bool:
	var r := rule_of(good)
	return r["mode"] == "buy" or sell_ok(str(r["rule"]), sim.neighbors.sell_word(village, good))

func trader_may_buy(village: String, good: String) -> bool:
	var r := rule_of(good)
	return r["mode"] == "sell" or buy_ok(str(r["rule"]), sim.neighbors.buy_word(village, good))

## How many of these units may go over the counter now: the good's rule, and the price wish of the Trade page
## (sim_dealer.gd), which holds for every single unit, as the price moves with each. `before`: units that others
## bring there first.
func sell_limit(village: String, good: String, qty: int, before: int = 0) -> int:
	return _limit(village, good, qty, "sell", before) if trader_may_sell(village, good) else 0

func buy_limit(village: String, good: String, qty: int) -> int:
	return _limit(village, good, qty, "buy") if trader_may_buy(village, good) else 0

func _limit(village: String, good: String, qty: int, side: String, before: int = 0) -> int:
	var wish: String = sim.dealer.wish(good, side)
	if wish == "any":
		return maxi(0, qty)
	var n := 0
	while n < qty and (sell_ok("high" if wish == "good" else "fair", sim.neighbors.sell_word(village, good, before + n)) if side == "sell" else buy_ok("cheap" if wish == "good" else "fair", sim.neighbors.buy_word(village, good, n))):
		n += 1
	return n

## True when visiting traders walk in (data/trade.json visitors.enabled; off in R1, the code stays).
func visitors_enabled() -> bool:
	return bool(cfg.get("visitors", {}).get("enabled", true))

## Units the Sell list releases for a good now (stock above keep).
func sell_room(good: String) -> int:
	var r := rule_of(good)
	if r["mode"] != "sell":
		return 0
	return maxi(0, sim.inventory.available(good) - int(r["keep"]))

## Units the Buy list still wants (below `below` -> up to `upto`).
func buy_need(good: String) -> int:
	var r := rule_of(good)
	if r["mode"] != "buy":
		return 0
	var have: int = sim.inventory.available(good)
	if have >= int(r["below"]) and have > 0:
		return 0
	return maxi(0, int(r["upto"]) - have)

# --- route risk and escorts ---------------------------------------------------------------------
## Rings beyond the valley for a stop (0 inside the valley).
func rings(stop_id: String) -> int:
	var s: Variant = _section(stop_id)
	return Frontier.ring(s) if s is Vector2i else 0

func _section(stop_id: String) -> Variant:
	if sim.neighbors.places.has(stop_id):
		return sim.neighbors.places[stop_id]["section"]
	return sim.frontier.holding_section(stop_id) if sim.frontier.is_holding_id(stop_id) else null

## Risk of one away trip before escorts: distance beyond the free sections plus uncleared frontier nests
## near the line from the town to the stop, capped (data/trade.json "risk"). Valley stops are safe.
func base_risk(stop_id: String) -> float:
	var s: Variant = _section(stop_id)
	if not s is Vector2i or Frontier.ring(s) == 0:
		return 0.0
	var r: Dictionary = cfg["risk"]
	var value := maxf(0.0, Frontier.distance(s) - float(r["free_sections"])) * float(r["per_section"])
	value += float(sim.frontier.nests_near(Vector2(1, 1), Vector2(s), float(r["nest_reach"]))) * float(r["per_nest"])
	return clampf(value, 0.0, float(r["cap"]))

func risk(stop_id: String, escort_count: int) -> float:
	if escort_count >= int(cfg["risk"]["safe_escorts"]):
		return 0.0
	return base_risk(stop_id) * pow(float(cfg["risk"]["escort_factor"]), escort_count)

## The worst stop of a route (what the route card shows).
func route_risk(route: Dictionary) -> float:
	var worst := 0.0
	for st in route.get("stops", []):
		var id := str(st.get("village", ""))
		if id != "":
			worst = maxf(worst, risk(id, escorts_of(int(route["id"])).size()))
	return worst

## Seconds a Trader is away beyond the gate for a stop (both ways plus trading).
func away_seconds(stop_id: String) -> float:
	var r := rings(stop_id)
	if r <= 0:
		return 0.0
	return 2.0 * float(r) * float(cfg["away"]["seconds_per_section"]) + float(cfg["away"]["trade_seconds"])

## The seeded roll for one away trip. True = the load is lost on the way.
func roll_loss(route_id: int, stop_id: String) -> bool:
	var n := int(away_trips.get(route_id, 0))
	away_trips[route_id] = n + 1
	var chance := risk(stop_id, escorts_of(route_id).size())
	if escorts_of(route_id).size() > 0 and base_risk(stop_id) > 0.0:
		sim.army.escort_wear(escorts_of(route_id))
	if chance <= 0.0:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(sim.seed_value), "route", route_id, n])
	return rng.randf() < chance

## A Trader dropped the load beyond the valley: the goods are gone (with an event), the person comes home.
func record_loss(route_id: int, stop_id: String, good: String, qty: int) -> void:
	loads_lost += 1
	var name: String = sim.neighbors.stop_name(stop_id)
	_note("Lost %d %s on the way to %s. The Trader is walking home." % [qty, good, name] if qty > 0 else "Trouble on the way to %s. The Trader is walking home." % name)
	sim.emit_event({"type": "load_lost", "route": route_id, "stop": stop_id, "good": good, "qty": qty})

func escorts_of(route_id: int) -> Array:
	return escorts.get(route_id, [])

func set_escorts(route_id: int, fighters: Array) -> Dictionary:
	if sim.neighbors.route_by_id(route_id).is_empty():
		return {"ok": false, "reason": "No such route."}
	var problem: String = sim.army.escort_problem(fighters, route_id)
	if problem != "":
		return {"ok": false, "reason": problem}
	if fighters.is_empty():
		escorts.erase(route_id)
		sim.army.release_escorts(route_id)
		return {"ok": true, "reason": "No escorts on this route."}
	escorts[route_id] = fighters.duplicate()
	sim.army.assign_escort(fighters, route_id)
	return {"ok": true, "reason": "%d escort%s on this route." % [fighters.size(), "" if fighters.size() == 1 else "s"]}

## Routes that no longer exist free their escorts.
func prune() -> void:
	for rid in escorts.keys():
		if sim.neighbors.route_by_id(int(rid)).is_empty():
			sim.army.release_escorts(int(rid))
			escorts.erase(rid)

# --- visitors -----------------------------------------------------------------------------------
## Dawn: Friendly villages within range send a trader (every few days; Trusted daily).
func on_day() -> void:
	prune()
	if not visitors_enabled() or sim.neighbors.trade_slots() == 0:
		return
	var v: Dictionary = cfg["visitors"]
	var day: int = sim.clock.day_index()
	for id in sim.neighbors.order:
		if not sim.neighbors.opened(id):
			continue
		var level: int = sim.neighbors.friend_level(id)
		if level < 1 or sim.neighbors.distance(id) > float(v["range_sections"]):
			continue
		var every := int(v["every_days_trusted"]) if level >= 2 else int(v["every_days_friendly"])
		if day - int(last_visit.get(id, -999)) < every:
			continue
		if visitors.any(func(x): return str(x["village"]) == id):
			continue
		last_visit[id] = day
		_spawn(id)

## The storage the visitor walks to (the first holder: HQ).
func _market_point() -> Vector3:
	var holders: Array = sim.inventory.holder_ids()
	return sim.inventory.holder_position(holders[0]) if not holders.is_empty() else Vector3(0, 0, 4)

func _spawn(id: String) -> void:
	if not visitors_enabled():
		return
	var start: Vector3 = sim.neighbors.post(id)
	var path: Array = sim.settlement.worker_path(start, _market_point())
	if path.is_empty():
		return
	visitors.append({"id": _next_visitor, "village": id, "position": start, "route": path, "state": "in", "load": {}})
	_next_visitor += 1
	sim.emit_event({"type": "visitor_coming", "id": id})

func step(delta: float) -> void:
	var speed := float(sim.config["workers"]["speed"])
	for v in visitors.duplicate():
		var remaining := speed * delta
		var route: Array = v["route"]
		while not route.is_empty() and remaining > 0.00001:
			var d: float = (v["position"] as Vector3).distance_to(route[0])
			if d <= remaining:
				v["position"] = route.pop_front()
				remaining -= d
			else:
				v["position"] = (v["position"] as Vector3).move_toward(route[0], remaining)
				remaining = 0.0
		if not route.is_empty():
			continue
		if v["state"] == "in":
			var done := visit(str(v["village"]))
			v["load"] = done["load"]
			v["state"] = "out"
			v["route"] = sim.settlement.worker_path(v["position"], sim.neighbors.post(str(v["village"])))
			if (v["route"] as Array).is_empty():
				visitors.erase(v)
		else:
			visitors.erase(v)

## The visitor at your storage: buys Sell-list goods it wants, then sells you Buy-list goods, small loads.
## Every exchange is atomic: goods leave or enter storage only together with the coins.
func visit(id: String) -> Dictionary:
	var v: Dictionary = cfg["visitors"]
	var cap := int(v["load"])
	var cut := float(v["convenience"])
	var sold := 0
	var bought := 0
	var carried := {}
	var lines: Array = []
	var wants: Array = (sim.neighbors.def(id)["wants"] as Dictionary).keys()
	wants.sort()
	for good in wants:
		if sold >= cap:
			break
		if rule_of(good)["mode"] != "sell" or not sell_ok(str(rule_of(good)["rule"]), sim.neighbors.sell_word(id, good)):
			continue
		var n := mini(cap - sold, sell_room(good))
		if n <= 0 or not sim.inventory.transact({good: n}, {}):
			continue
		var done: Dictionary = sim.neighbors.visitor_buy_from_town(id, good, n, 1.0 - cut)
		var back := n - int(done["units"])
		if back > 0:
			sim.inventory.transact({}, {good: back})
		sold += int(done["units"])
		if int(done["units"]) > 0:
			carried[good] = int(done["units"])
			lines.append("bought %d %s from us" % [int(done["units"]), good])
	var sells: Array = (sim.neighbors.def(id)["sells"] as Dictionary).keys()
	sells.sort()
	for good in sells:
		if bought >= cap:
			break
		var need := mini(mini(buy_need(good), cap - bought), sim.inventory.free_storage())
		if need <= 0 or not buy_ok(str(rule_of(good)["rule"]), sim.neighbors.buy_word(id, good)):
			continue
		var done: Dictionary = sim.neighbors.visitor_sell_to_town(id, good, need, 1.0 + cut)
		if int(done["units"]) > 0:
			if not sim.inventory.transact({}, {good: int(done["units"])}):
				push_error("visitor delivery failed after the room check")
			bought += int(done["units"])
			lines.append("sold us %d %s" % [int(done["units"]), good])
	_note("Visitor from %s: %s." % [sim.neighbors.def(id)["name"], ", ".join(lines) if not lines.is_empty() else "nothing to trade today"])
	sim.emit_event({"type": "visitor", "id": id, "sold": sold, "bought": bought})
	return {"sold": sold, "bought": bought, "load": carried}

func visitor_rows() -> Array:
	var out: Array = []
	for v in visitors:
		out.append({"id": int(v["id"]), "village": str(v["village"]), "name": str(sim.neighbors.def(str(v["village"]))["name"]), "position": v["position"], "state": str(v["state"])})
	return out

func _note(line: String) -> void:
	log_lines.append(line)
	while log_lines.size() > 8:
		log_lines.pop_front()

# --- save ---------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var esc := {}
	for rid in escorts:
		esc[int(rid)] = (escorts[rid] as Array).duplicate()
	return {"lists": lists.duplicate(true), "floor": coin_floor, "escorts": esc, "away": away_trips.duplicate(), "lost": loads_lost, "visits": last_visit.duplicate(), "log": log_lines.duplicate()}

static func default_data(trade_data: Dictionary) -> Dictionary:
	return {"lists": {}, "floor": int(trade_data["coin_floor"]), "escorts": {}, "away": {}, "lost": 0, "visits": {}, "log": []}

static func valid_data(record: Variant, kinds: Array) -> bool:
	if not record is Dictionary or not record.get("lists") is Dictionary or not record.get("escorts") is Dictionary or not record.get("away") is Dictionary or not record.get("visits") is Dictionary or not record.get("log") is Array:
		return false
	for key in ["floor", "lost"]:
		if not record.get(key) is int or int(record[key]) < 0 or int(record[key]) > 100000000:
			return false
	for good in record["lists"]:
		var r: Variant = record["lists"][good]
		if not kinds.has(good) or not r is Dictionary or not MODES.has(r.get("mode")) or not (SELL_RULES + BUY_RULES).has(r.get("rule")):
			return false
		for key in ["keep", "below", "upto"]:
			if not r.get(key) is int or int(r[key]) < 0 or int(r[key]) > 9999:
				return false
	if record["escorts"].size() > 8:
		return false
	var used := {}
	for rid in record["escorts"]:
		var list: Variant = record["escorts"][rid]
		if not rid is int or not list is Array or list.size() > 8:
			return false
		for f in list:
			if not f is int or used.has(f):
				return false
			used[f] = true
	for rid in record["away"]:
		if not rid is int or not record["away"][rid] is int or int(record["away"][rid]) < 0:
			return false
	for id in record["visits"]:
		if not id is String or not record["visits"][id] is int:
			return false
	for line in record["log"]:
		if not line is String or str(line).length() > 200:
			return false
	return true

func restore(record: Dictionary) -> bool:
	if not valid_data(record, sim.inventory.KINDS):
		return false
	lists = record["lists"].duplicate(true)
	coin_floor = int(record["floor"])
	escorts = {}
	for rid in record["escorts"]:
		escorts[int(rid)] = (record["escorts"][rid] as Array).duplicate()
	away_trips = record["away"].duplicate()
	loads_lost = int(record["lost"])
	last_visit = record["visits"].duplicate()
	log_lines = record["log"].duplicate()
	visitors = []
	return true
