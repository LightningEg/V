extends RefCounted
## Big orders of the villages (owner, 2026-12-22): every opened village wants some goods, and the last unit
## brings friendship and gifts (acorns, embers, sunflowers) that pay for skills. Coins are paid for each unit
## at once, so a part delivery is never lost. An order never runs out. The town works for it only after the
## player tapped Accept. Orders come from the seed and the town as it is, never from a clock.
## Gifts are no goods: they need no storage and cannot be bought or sold. Data: data/trade.json orders.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Content = preload("res://scripts/core/content.gd")
const Roles = preload("res://scripts/core/roles.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const RAW := ["wood", "scrap", "food"]
const MAX_STEPS := 6
## A good the town cannot make at all now (its recipe is a skill nobody learned).
const FAR := 1000
const GIFT_XP := 20
const MAX_CREDIT := 100000
const MAX_COUNT := 1000000
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Village -> {"lines": [{good, need, done}], "accepted", "gifts", "credit", optional "alt": {"lines", "gifts"}}.
var open: Dictionary = {}
## Village -> orders drawn so far (part of the seed), orders finished, first day another one may be asked for.
var drawn: Dictionary = {}
var finished: Dictionary = {}
var swap_day: Dictionary = {}
## Village -> main good of its last order: the next one asks for something else.
var last: Dictionary = {}
## Gift kind -> how many the town owns.
var gifts: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)

func _cfg() -> Dictionary:
	return sim.config["content"]["trade"]["orders"]

func _type_row(id: String) -> Dictionary:
	return _cfg()["types"].get(str(sim.neighbors.def(id).get("type", "")), {})

func _value(good: String) -> int:
	return maxi(1, int(sim.neighbors.goods_value.get(good, 1)))

func gift_of(id: String) -> String:
	return str(_type_row(id).get("gift", ""))

func gift_def(kind: String) -> Dictionary:
	return _cfg()["gifts_def"].get(kind, {})

# --- a new order ------------------------------------------------------------------------------
func allowed(id: String) -> bool:
	var nb = sim.neighbors
	return nb.places.has(id) and nb.opened(id) and nb.is_valley(id) and not nb.is_holding(id) and not _type_row(id).is_empty()

## Give the village an order when it has none.
func offer(id: String) -> void:
	if not open.has(id) and allowed(id):
		_open_order(id, 0)

func on_day() -> void:
	for id in sim.neighbors.order:
		if open.has(id) or not allowed(id):
			continue
		offer(id)
		sim.emit_event({"type": "order_new", "id": id, "good": open[id]["lines"][0]["good"]})

func _open_order(id: String, credit: int) -> void:
	var n := int(drawn.get(id, 0))
	drawn[id] = n + 1
	var order := _draw(id, n, "", credit, "")
	order["accepted"] = false
	order["credit"] = credit
	if sim.skills.has("t_pick"):
		var other := _draw(id, n, "b", credit, str(order["lines"][0]["good"]))
		if not other.is_empty():
			order["alt"] = other
	open[id] = order

## How many buildings, blueprints and new lands lie between the town and making this good (0 = it is made here,
## 1 = also when a machine only has to change).
func steps(good: String, depth: int = 0) -> int:
	if RAW.has(good):
		return 0
	if depth >= MAX_STEPS:
		return FAR
	var town = sim.settlement
	var content: Dictionary = sim.config["content"]
	var best := FAR
	for r in content["recipes"]["recipes"]:
		if not (r["outputs"] as Dictionary).has(good) or not sim.skills.recipe_open(str(r["id"])):
			continue
		var kind := _maker_of(str(r["station"]))
		if kind == "":
			continue
		if town.has_building(kind):
			if sim.stations.values().any(func(st): return st.recipe_out.has(good)):
				return 0
			best = 1 # the machine stands but makes something else now
			continue
		var count := 1 + (0 if town.has_blueprint(kind) else 1) + (0 if _land_for(kind) else 1)
		for input in r.get("inputs", {}):
			count += steps(str(input), depth + 1)
		best = mini(best, count)
	return mini(best, FAR)

func _maker_of(station: String) -> String:
	for b in sim.config["content"]["buildings"]["buildings"]:
		if str(b.get("station", "")) == station:
			return str(b["id"])
	return ""

## Does the town own land this building may stand on?
func _land_for(kind: String) -> bool:
	var tags: Array = sim.settlement.spec(kind).get("regions", [])
	return tags.is_empty() or tags.any(func(tag): return sim.settlement.region_sections(str(tag)).any(func(s): return sim.settlement.owned.has(s)))

## One order: the main good is one the town makes; a second good may be one step further, so there is always a
## reason to build one more machine. `except` is the main good of the other offer. {} only for a second offer.
func _draw(id: String, n: int, salt: String, credit: int, except: String) -> Dictionary:
	var cfg := _cfg()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, "order", id, n] + ([salt] if salt != "" else []))
	var made: Array = []
	var next: Array = []
	var far := {}
	for entry in _type_row(id)["goods"]:
		var made_only: bool = entry is Dictionary and bool(entry.get("made_only", false))
		var good := str(entry["good"]) if entry is Dictionary else str(entry)
		var count := steps(good)
		if good == except or (made_only and count > 0):
			continue
		if count == 0:
			made.append(good)
		elif count == 1:
			next.append(good)
		else:
			far[good] = count
	var before := str(last.get(id, ""))
	var again: bool = before in made + next
	if (made + next).any(func(good): return good != before):
		made.erase(before)
		next.erase(before)
	elif (made + next).is_empty():
		if far.size() > 1:
			far.erase(before)
		if far.is_empty():
			return {}
		# Nothing is near yet: the good with the shortest way to it.
		var nearest: String = far.keys()[0]
		for good in far:
			if int(far[good]) < int(far[nearest]):
				nearest = good
		next.append(nearest)
	var level: int = sim.neighbors.friend_level(id)
	var goods: Array = [_any(rng, made if not made.is_empty() else next)]
	if level >= 2 or (level == 1 and n % 2 == 1):
		made.erase(goods[0])
		next.erase(goods[0])
		if not made.is_empty() or not next.is_empty():
			goods.append(_any(rng, next if not next.is_empty() else made))
		elif again and goods[0] != before:
			goods.append(before)
	var worth := float(int(cfg["worth"][level]) + mini(int(cfg["worth_step"]) * int(finished.get(id, 0)), int(cfg["worth_step_max"])))
	worth = maxf(worth * float(cfg["credit_floor"]), worth - float(credit))
	var lines: Array = []
	for i in goods.size():
		var share := 1.0 if goods.size() == 1 else (float(cfg["main_share"]) if i == 0 else 1.0 - float(cfg["main_share"]))
		lines.append({"good": goods[i], "need": clampi(roundi(worth * share / float(_value(goods[i]))), int(cfg["min_units"]), int(cfg["max_units"])), "done": 0})
	# Fixed now: a level reached on the way never changes an open order.
	return {"lines": lines, "gifts": int(cfg["gifts"][level]) + (1 if sim.skills.has("t_gift") else 0)}

static func _any(rng: RandomNumberGenerator, goods: Array) -> String:
	return str(goods[rng.randi_range(0, goods.size() - 1)])

# --- what is still wanted ---------------------------------------------------------------------
func accepted(id: String) -> bool:
	return open.has(id) and bool(open[id]["accepted"])

func _line(id: String, good: String) -> Dictionary:
	if open.has(id):
		for row in open[id]["lines"]:
			if row["good"] == good:
				return row
	return {}

func left(id: String, good: String) -> int:
	var row := _line(id, good)
	return int(row["need"]) - int(row["done"]) if not row.is_empty() else 0

## Units Traders carry to this order now.
func in_hand(id: String, good: String, except = null) -> int:
	var total := 0
	for w in sim.workers:
		if w != except and w.cargo > 0 and w.cargo_kind == good and str(w.trade_leg.get("order", "")) == id:
			total += w.cargo
	return total

## The same, with the loads Traders are still fetching from a store.
func on_way(id: String, good: String, except = null) -> int:
	var total := in_hand(id, good, except)
	for w in sim.workers:
		var leg: Dictionary = w.trade_leg
		if w != except and str(leg.get("order", "")) == id and str(leg.get("phase", "")) == "load_home" and str(leg.get("good", "")) == good:
			total += int(leg["qty"])
	return total

## Units of a good all accepted orders together still need from the town. Asked many times a step.
func missing(good: String) -> int:
	if not open.values().any(func(order): return bool(order["accepted"])):
		return 0
	var memo: Variant = sim.job_board._memo
	var key := "order:" + good
	if memo != null and memo.has(key):
		return memo[key]
	var total := 0
	for id in open:
		var wanted := left(id, good) if accepted(id) else 0
		if wanted > 0:
			total += maxi(0, wanted - in_hand(id, good))
	if memo != null:
		memo[key] = total
	return total

## Every good an accepted order still waits for.
func wanted_goods() -> Array:
	var out: Array = []
	for id in open:
		if accepted(id):
			for row in open[id]["lines"]:
				if not out.has(row["good"]) and int(row["done"]) < int(row["need"]):
					out.append(row["good"])
	return out

## What the town can give away now: feasts, houses, plans, claims and reserves come first.
func spare(good: String) -> int:
	return maxi(0, sim.inventory.available(good) - sim.feast.missing(good) - int(sim.job_board.pending_need().get(good, 0)) - sim.job_board.house_wants(good) - sim.job_board.being_fetched(good))

# --- delivering -------------------------------------------------------------------------------
## Coins for one unit: a little above the usual stall price, and it does not fall with their stock.
func unit_pay(id: String, good: String) -> int:
	return ceili(float(_value(good)) * float(_cfg()["pay"]) * sim.neighbors.sell_mult(id) * float(sim.neighbors.def(id).get("pay", 1.0)) - 0.0001)

## The one place an order moves. Returns the units taken; the caller removes exactly those from the carrier.
func deliver(id: String, good: String, amount: int, worker: int = -1) -> int:
	var n := mini(maxi(amount, 0), left(id, good))
	if n <= 0:
		return 0
	var order: Dictionary = open[id]
	order.erase("alt")
	_line(id, good)["done"] += n
	var paid := n * unit_pay(id, good)
	sim.neighbors.coins += paid
	sim.neighbors.trades += 1
	sim.neighbors.add_growth(id, paid)
	sim.skills.add_xp("trade", paid)
	var event := {"type": "neighbor_trade", "id": id, "good": good, "qty": -n, "coins": paid}
	if worker >= 0:
		event["worker"] = worker
	sim.emit_event(event)
	if order["lines"].all(func(row): return int(row["done"]) >= int(row["need"])):
		_finish(id)
	return n

func _worth_done(order: Dictionary) -> int:
	var total := int(order["credit"])
	for row in order["lines"]:
		total += int(row["done"]) * _value(row["good"])
	return total

func _finish(id: String) -> void:
	var order: Dictionary = open[id]
	var kind := gift_of(id)
	var points := roundi(float(_worth_done(order)) * float(_cfg()["friendship"]))
	gifts[kind] = int(gifts.get(kind, 0)) + int(order["gifts"])
	finished[id] = int(finished.get(id, 0)) + 1
	last[id] = order["lines"][0]["good"]
	open.erase(id)
	sim.skills.add_xp("trade", GIFT_XP * int(order["gifts"]))
	sim.emit_event({"type": "order_done", "id": id, "gift": kind, "count": int(order["gifts"]), "friendship": points})
	sim.neighbors.add_friendship(id, points)

## The hero hands over everything he carries that the order still wants.
func give(id: String) -> Dictionary:
	if not open.has(id):
		return {"ok": false, "reason": "No order now."}
	if sim.neighbors.at_post() != id:
		return {"ok": false, "reason": "Walk to %s." % sim.neighbors.def(id)["name"]}
	var given := 0
	for row in open[id]["lines"].duplicate():
		var good := str(row["good"])
		var n: int = sim.inventory.remove_cargo(good, left(id, good))
		given += deliver(id, good, n)
	if given == 0:
		return {"ok": false, "reason": "You carry none of it."}
	HeroWork._trim_fetch(sim)
	return {"ok": true, "reason": "Gave %d to %s." % [given, sim.neighbors.def(id)["name"]]}

# --- the player's choices ---------------------------------------------------------------------
## Accept or pause. Goods brought to a paused order still count.
func accept(id: String, on: bool) -> Dictionary:
	if not open.has(id):
		return {"ok": false, "reason": "No order now."}
	open[id]["accepted"] = on
	if on:
		open[id].erase("alt")
	return {"ok": true, "reason": ""}

## Take the second offer instead; the first stays beside it until one is accepted.
func pick(id: String) -> Dictionary:
	if not open.has(id) or not open[id].has("alt"):
		return {"ok": false, "reason": "Only one order."}
	var order: Dictionary = open[id]
	var other: Dictionary = order["alt"]
	order["alt"] = {"lines": order["lines"], "gifts": order["gifts"]}
	order["lines"] = other["lines"]
	order["gifts"] = other["gifts"]
	return {"ok": true, "reason": ""}

## Days until another order may be asked for (0 = now). The day is saved for the usual wait, so a shorter
## wait counts at once and ends with the skill.
func swap_in(id: String) -> int:
	var sooner := int(_cfg()["swap_days"]) - 1 if sim.skills.has("t_pick") else 0
	return maxi(0, int(swap_day.get(id, 0)) - sooner - sim.clock.day_index())

func swap(id: String) -> Dictionary:
	if not open.has(id):
		return {"ok": false, "reason": "No order now."}
	var days := swap_in(id)
	if days > 0:
		return {"ok": false, "reason": "Another one in %d day%s." % [days, "" if days == 1 else "s"]}
	var order: Dictionary = open[id]
	last[id] = order["lines"][0]["good"]
	swap_day[id] = sim.clock.day_index() + int(_cfg()["swap_days"])
	# What was delivered makes the next order smaller.
	_open_order(id, mini(_worth_done(order), MAX_CREDIT))
	return {"ok": true, "reason": ""}

# --- bringing it ------------------------------------------------------------------------------
## Is the person of this route still a Trader? With another job the route keeps the name but nobody walks it.
func _has_trader(route_def: Dictionary) -> bool:
	var who := int(route_def["trader_id"])
	return who >= 0 and who < sim.workers.size() and sim.workers[who].health_status != "dead" and Roles.job_of(sim.workers[who].requested_role) == "trader"

## The route that may run now, has a Trader and stops at this village ({} = none).
func _running_route(id: String) -> Dictionary:
	var nb = sim.neighbors
	for i in range(mini(nb.trade_slots(), nb.routes.size())):
		if _has_trader(nb.routes[i]) and nb.village_stops(nb.routes[i]).any(func(st): return str(st["village"]) == id):
			return nb.routes[i]
	return {}

## A route to this village that only lacks a Trader ({} = none): no second slot is needed.
func _idle_route(id: String) -> Dictionary:
	var nb = sim.neighbors
	for i in range(mini(nb.trade_slots(), nb.routes.size())):
		if not _has_trader(nb.routes[i]) and nb.village_stops(nb.routes[i]).any(func(st): return str(st["village"]) == id):
			return nb.routes[i]
	return {}

func _free_trader() -> int:
	for w in sim.workers:
		if Roles.job_of(w.requested_role) == "trader" and w.health_status == "healthy" and sim.neighbors.route_of(w.recruit_id).is_empty():
			return w.recruit_id
	return -1

## Someone healthy to turn into a Trader: a person without a job first, then a Gatherer.
func _next_recruit() -> int:
	for job in ["unassigned", "gatherer"]:
		for w in sim.workers:
			if w.health_status == "healthy" and w.workplace == "" and Roles.job_of(w.requested_role) == job:
				return w.recruit_id
	return -1

## Send a Trader for orders: home, the village, home, with nothing else to sell or buy. The route stays for the
## next orders. Somebody who is no Trader yet becomes one, in the same tap.
func route(id: String, trader: int) -> Dictionary:
	if not open.has(id):
		return {"ok": false, "reason": "No order now."}
	if not _running_route(id).is_empty():
		return {"ok": false, "reason": "A Trader goes there already."}
	if trader < 0 or trader >= sim.workers.size() or sim.workers[trader].health_status == "dead":
		return {"ok": false, "reason": "Pick a Trader."}
	var nb = sim.neighbors
	var idle := _idle_route(id)
	var made := {"trader_id": trader, "orders": true, "stops": [
		{"village": "", "load": [], "unload": []}, {"village": id, "load": [], "unload": []}, {"village": "", "load": [], "unload": []}]}
	var problem: String = nb.route_problem(made) if idle.is_empty() else ""
	if problem == "" and not nb.route_of(trader).is_empty() and nb.route_of(trader).get("id") != idle.get("id"):
		problem = "That Trader already runs another route."
	if problem != "":
		return {"ok": false, "reason": problem}
	var worker = sim.workers[trader]
	if Roles.job_of(worker.requested_role) != "trader":
		sim.autostaff.manual_change()
		if not sim.faction.assign(trader, "trader"):
			return {"ok": false, "reason": sim.faction.last_result}
		worker.request_role("trader")
		sim.clearing.forget(trader)
	if not idle.is_empty():
		problem = nb.set_trader(int(idle["id"]), trader)
	else:
		problem = nb.save_route(made)["reason"]
	return {"ok": problem == "", "reason": problem}

# --- gifts ------------------------------------------------------------------------------------
func _gift_total() -> int:
	var total := 0
	for kind in gifts:
		total += int(gifts[kind])
	return total

## {"ember": 2}, {"any": 5} or both; {} costs nothing.
func can_pay(cost: Dictionary) -> bool:
	var total := 0
	for kind in cost:
		var n := int(cost[kind])
		if n < 0 or (kind != "any" and n > int(gifts.get(kind, 0))):
			return false
		total += n
	return total <= _gift_total()

## All or nothing. "any" takes the kind there is most of, so the rare ones stay.
func pay(cost: Dictionary) -> bool:
	if not can_pay(cost):
		return false
	for kind in cost:
		if kind != "any":
			gifts[kind] = int(gifts.get(kind, 0)) - int(cost[kind])
	for i in int(cost.get("any", 0)):
		var kinds: Array = gifts.keys()
		kinds.sort()
		var most: String = kinds[0]
		for kind in kinds:
			if int(gifts[kind]) > int(gifts[most]):
				most = kind
		gifts[most] -= 1
	return true

# --- for the screens --------------------------------------------------------------------------
func view(id: String) -> Dictionary:
	if not open.has(id):
		return {}
	var order: Dictionary = open[id]
	var shown := _shown(id, order)
	var there: bool = sim.neighbors.at_post() == id
	return {"id": id, "name": str(sim.neighbors.def(id)["name"]), "friend": sim.neighbors.friend_level(id), "gift": gift_of(id),
		"gifts": shown["gifts"], "coins": shown["coins"], "accepted": bool(order["accepted"]), "swap_in": swap_in(id), "lines": shown["lines"],
		"can_give": there and shown["lines"].any(func(row): return int(row["carried"]) > 0 and int(row["done"]) < int(row["need"])),
		"alt": _shown(id, order["alt"]) if order.has("alt") else {}, "status": _status(id)}

func _shown(id: String, offered: Dictionary) -> Dictionary:
	var bag: Dictionary = sim.inventory.cargo_snapshot()
	var lines: Array = []
	var coins := 0
	for row in offered["lines"]:
		var one: Dictionary = row.duplicate()
		one["carried"] = int(bag.get(row["good"], 0))
		lines.append(one)
		coins += (int(row["need"]) - int(row["done"])) * unit_pay(id, row["good"])
	return {"lines": lines, "gifts": int(offered["gifts"]), "coins": coins}

## What happens for this order now: the first thing that is true.
func _status(id: String) -> Dictionary:
	var out := {"kind": "making", "n": 0, "good": "", "building": "", "trader": -1}
	var lines: Array = open[id]["lines"].filter(func(row): return int(row["done"]) < int(row["need"]))
	for row in lines:
		var coming := on_way(id, row["good"])
		if coming > 0:
			out["n"] += coming
			out["good"] = row["good"] if out["good"] == "" else out["good"]
	if int(out["n"]) > 0:
		out["kind"] = "on_way"
		return out
	# With none of it here to carry, first what stops the town from making it.
	var bag: Dictionary = sim.inventory.cargo_snapshot()
	var held_up := _held_up(id, lines)
	if not held_up.is_empty() and not lines.any(func(row): return spare(row["good"]) > 0 or int(bag.get(row["good"], 0)) > 0):
		out.merge(held_up, true)
		return out
	if _running_route(id).is_empty():
		var nb = sim.neighbors
		out["kind"] = "bring"
		if nb.trade_routes_used() < nb.trade_slots() or not _idle_route(id).is_empty():
			var free := _free_trader()
			var pick_one := free if free >= 0 else _next_recruit()
			if pick_one >= 0:
				out["kind"] = "send" if free >= 0 else "make_trader"
				out["trader"] = pick_one
		return out
	out["good"] = str(lines[0]["good"]) if not lines.is_empty() else ""
	out.merge(held_up, true)
	return out

## Why the town does not make the rest by itself ({} = nothing in the way): "limit" (the player's own), "recipe"
## (the machine stands but makes something else), "build", or "skill" (no open recipe makes it).
func _held_up(id: String, lines: Array) -> Dictionary:
	var board = sim.job_board
	for row in lines:
		var good := str(row["good"])
		var limit: int = board.effective_limit(good)
		if not board.is_auto(good) and limit >= 0 and limit < left(id, good):
			return {"kind": "limit", "n": limit, "good": good}
	for row in lines:
		var good := str(row["good"])
		if RAW.has(good) or spare(good) >= left(id, good) or sim.stations.values().any(func(st): return st.recipe_out.has(good)):
			continue
		var locked := {}
		var missing_one := {}
		for r in sim.config["content"]["recipes"]["recipes"]:
			var kind := _maker_of(str(r["station"]))
			if not (r["outputs"] as Dictionary).has(good) or kind == "":
				continue
			var found := {"good": good, "building": kind}
			if not sim.skills.recipe_open(str(r["id"])):
				if locked.is_empty() and not sim.skills.recipe_perks(str(r["id"])).is_empty():
					locked = found.merged({"kind": "skill", "skill": str(sim.skills.recipe_perks(str(r["id"]))[0])})
			elif sim.settlement.has_building(kind):
				return found.merged({"kind": "recipe"})
			elif missing_one.is_empty():
				missing_one = found.merged({"kind": "build"})
		if not missing_one.is_empty() or not locked.is_empty():
			return missing_one if not missing_one.is_empty() else locked
	return {}

# --- save (optional field, so older saves stay as they are) -----------------------------------
const FIELDS := ["open", "drawn", "finished", "swap_day", "last", "gifts"]

func snapshot() -> Dictionary:
	var out := {}
	for field in FIELDS:
		var data: Dictionary = get(field).duplicate(true)
		for key in data.keys():
			if data[key] is int and int(data[key]) == 0:
				data.erase(key)
		if not data.is_empty():
			out[field] = data
	return out

static func _count(v: Variant, least: int, most: int) -> bool:
	return v is int and int(v) >= least and int(v) <= most

## `untouched`: a second offer nobody has brought anything to.
static func _lines_ok(lines: Variant, untouched: bool) -> bool:
	if not lines is Array or lines.is_empty() or lines.size() > 2:
		return false
	var seen := {}
	var full := true
	for row in lines:
		if not row is Dictionary or row.size() != 3 or not row.get("good") is String or not Ledger.KINDS.has(row["good"]) or seen.has(row["good"]):
			return false
		seen[row["good"]] = true
		if not _count(row.get("need"), 1, 999) or not _count(row.get("done"), 0, 0 if untouched else int(row["need"])):
			return false
		full = full and int(row["done"]) == int(row["need"])
	return not full

## Goods are not checked against today's lists: the data may change in a later version.
static func valid_data(data: Variant, neighbors_record: Variant, content: Dictionary) -> bool:
	if not data is Dictionary:
		return false
	var places: Dictionary = neighbors_record.get("places", {}) if neighbors_record is Dictionary else {}
	for field in data:
		if not FIELDS.has(field) or not data[field] is Dictionary:
			return false
		for key in data[field]:
			if not key is String or not (content["trade"]["orders"]["gifts_def"] if field == "gifts" else places).has(key):
				return false
			var v: Variant = data[field][key]
			match field:
				"open":
					if not v is Dictionary or v.size() != (5 if v.has("alt") else 4) or not v.get("accepted") is bool or not _count(v.get("gifts"), 1, 9) or not _count(v.get("credit"), 0, MAX_CREDIT) or not _lines_ok(v.get("lines"), v.has("alt")):
						return false
					if v.has("alt") and (bool(v["accepted"]) or not v["alt"] is Dictionary or v["alt"].size() != 2 or not _count(v["alt"].get("gifts"), 1, 9) or not _lines_ok(v["alt"].get("lines"), true)):
						return false
				"last":
					if not v is String or not Ledger.KINDS.has(v):
						return false
				_:
					if not _count(v, 0, MAX_COUNT):
						return false
	return true

func restore(data: Dictionary) -> void:
	for field in FIELDS:
		set(field, (data.get(field, {}) as Dictionary).duplicate(true))
