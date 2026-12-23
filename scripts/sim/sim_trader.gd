extends RefCounted
## M4-04: a Trader walks a route owned by the Trading post. The route is home -> village (-> village) -> home.
## The pack holds one good at a time, so at each village the Trader first sells what the stop unloads, then
## buys the first good the stop loads. Every unit is carried by this person; coins only move through
## SimNeighbors.worker_sell / worker_buy, so goods and coins are conserved. Progress lives in `w.trade_leg`
## (runtime only): a save taken mid-trip comes back with the Trader at home and the load put away.
##
## V2 on main (owner 2026-12-10): a stop beyond the valley (a frontier village or your own frontier land)
## means walking to the valley gate toward it and going away for a while (phase "away"). On arrival out
## there the route's seeded risk roll decides: a bad roll loses what the Trader carries (with an event) and
## the Trader walks home; escorts halve the risk, two make it safe. At your own land the Trader picks up
## the yield waiting there. Market list price rules and the coin floor apply to every sale and purchase.
##
## Village orders (2026-12-22): when a village on the route has an accepted order and there is a load for it,
## the Trader takes that first. `trade_leg.order` names the village the load is meant for.
const Rules = preload("res://scripts/core/slice_rules.gd")
const ARRIVED := 0.35

## The route this Trader may run right now ({} = none): it must exist and fit inside the open slots.
static func active_route(w, sim) -> Dictionary:
	var route: Dictionary = sim.neighbors.route_of(w.recruit_id)
	if route.is_empty():
		return {}
	var slots: int = sim.neighbors.trade_slots()
	for i in range(mini(slots, sim.neighbors.routes.size())):
		if int(sim.neighbors.routes[i]["id"]) == int(route["id"]):
			return route
	return {}

## Plain words for the People/Trade sheets.
static func status(w, sim) -> String:
	var route: Dictionary = sim.neighbors.route_of(w.recruit_id)
	if route.is_empty():
		return _waits(w, sim) if sim.dealer.runs() else "Nothing chosen to sell or buy"
	if active_route(w, sim).is_empty():
		return "Waiting: the Trading post has no free route slot."
	var leg: Dictionary = w.trade_leg
	if leg.is_empty():
		return _waits(w, sim)
	if _current_trip(w,sim).is_empty():
		return "Route changed · returning cargo after this leg"
	var stops: Array = route["stops"]
	var st: Dictionary = stops[int(leg["stop"])]
	if str(leg["phase"]) == "away":
		return "Away to %s (%d s)" % [sim.neighbors.stop_name(str(st["village"])), ceili(float(leg.get("left", 0.0)))]
	if str(leg.get("order", "")) != "" and str(leg["phase"]) != "deposit":
		return "Order for %s" % sim.neighbors.stop_name(str(leg["order"]))
	if str(leg["phase"]) == "village":
		return "Walking to %s" % sim.neighbors.stop_name(str(st["village"]))
	if str(leg["phase"]) == "load_home":
		return "Fetching %s to trade" % leg.get("good", "goods")
	return "Bringing %d %s home" % [w.cargo, w.cargo_kind]

static func _waits(w, sim) -> String:
	if sim.dealer.takes(w):
		return sim.dealer.waits_for()
	return str({"nothing to sell or buy": "Waiting for enough to trade", "goods for the order": "Waiting for the order's goods", "the next order": "Waiting for the next order"}.get(w.wait_reason, "Waiting at home"))

## Idle at home: start the next trip when there is a reason to go.
static func start(w, sim) -> void:
	w.trade_leg = {}
	var route := active_route(w, sim)
	if route.is_empty():
		w.wait_reason = "no route"
		return
	if w.cargo > 0:
		w._begin_return()
		return
	for st in route["stops"]:
		var id := str(st["village"])
		if id != "" and not sim.neighbors.opened(id):
			w.wait_reason = "Visit the stall first." if sim.neighbors.is_valley(id) else "Open that place first."
			return
		if id != "" and sim.roads.closed(id):
			w.wait_reason = "raiders on the road"
			return
	var leg := {"route": int(route["id"]), "stops": route.stops, "stop": 0, "phase": "load_home", "net": 0, "goods": 0, "t": 0.0}
	var home_stop: Dictionary = route["stops"][0]
	var pick := _order_pick(w, sim, route, _cap(w, sim, route))
	if pick.is_empty():
		pick = _home_pick(w, sim, home_stop, _cap(w, sim, route), route)
	if not pick.is_empty():
		leg["order"] = str(pick.get("order", ""))
		leg["good"] = pick["good"]
		leg["qty"] = pick["qty"]
		leg["holder"] = pick["holder"]
		leg["point"] = sim.inventory.holder_position(pick["holder"])
	elif _can_buy_somewhere(w, sim, route):
		_advance(w, sim, leg, route)
		return
	else:
		if sim.neighbors.village_stops(route).any(func(st): return sim.village_orders.accepted(str(st["village"]))):
			w.wait_reason = "goods for the order"
		else:
			w.wait_reason = "the next order" if sim.neighbors.is_order_route(route) else "nothing to sell or buy"
		return
	w.wait_reason = ""
	_walk(w, sim, leg)

static func _cap(w, sim, route: Dictionary) -> int:
	return sim.neighbors.trader_pack(route, w.cap)

## A load for the first accepted order on the route. Half a load is the least, so nobody walks for one plank,
## unless there is enough for all he would take and it only lies in more than one store.
static func _order_pick(w, sim, route: Dictionary, cap: int) -> Dictionary:
	var orders = sim.village_orders
	for st in sim.neighbors.village_stops(route):
		var id := str(st["village"])
		if not orders.accepted(id):
			continue
		for row in orders.open[id]["lines"]:
			var good := str(row["good"])
			var want := mini(cap, orders.left(id, good) - orders.on_way(id, good, w))
			var spare: int = orders.for_traders(good) if want > 0 else 0
			if spare <= 0:
				continue
			var from := _fullest_holder(sim, good)
			var qty := mini(mini(want, spare), int(from["have"]))
			if qty > 0 and (qty * 2 >= want or spare >= want):
				return {"good": good, "qty": qty, "holder": from["holder"], "order": id}
	return {}

static func _fullest_holder(sim, good: String) -> Dictionary:
	var best := ""
	var most := 0
	for holder in sim.inventory.holder_ids():
		var have: int = sim.inventory.held(holder, good)
		if have > most:
			best = holder
			most = have
	return {"holder": best, "have": most}

## What may leave the stores for a sale. On trips the town made, what buildings and plans wait for stays too.
static func _spare(sim, route: Dictionary, good: String, floor_at: int) -> int:
	if route.get("auto", false) and sim.dealer.goods.has(good):
		return sim.dealer.spare(good)
	return mini(sim.inventory.available(good), sim.inventory.stock_of(good) - maxi(floor_at, int(sim.dealer.floors.get(good, 0))) - sim.village_orders.missing(good))

static func _home_pick(w, sim, stop: Dictionary, cap: int, route: Dictionary = {}) -> Dictionary:
	for e in stop["load"]:
		var good := str(e["good"])
		var spare := _spare(sim, route, good, int(e.get("floor", 0)))
		var qty := mini(mini(cap, int(e["up_to"])), spare)
		if qty <= 0:
			continue
		var from := _fullest_holder(sim, good)
		if from["holder"] != "":
			return {"good": good, "qty": mini(qty, int(from["have"])), "holder": from["holder"]}
	return {}

## Would any village stop buy something right now (need below its line, coins and room)?
static func _can_buy_somewhere(w, sim, route: Dictionary) -> bool:
	for st in route["stops"]:
		var id := str(st["village"])
		if id == "":
			continue
		for e in st["load"]:
			if sim.neighbors.is_holding(id):
				if int(sim.frontier.holding_stock(id).get(str(e["good"]), 0)) > 0:
					return true
			elif _buy_qty(w, sim, id, e, _cap(w, sim, route)) > 0:
				return true
	return false

static func _buy_qty(w, sim, village: String, e: Dictionary, cap: int) -> int:
	var good := str(e["good"])
	var held: int = w.cargo if w.cargo_kind == good else 0
	if w.cargo > 0 and w.cargo_kind != good:
		return 0
	var want := mini(int(e["up_to"]) - held, cap - w.cargo)
	if e.has("until"):
		var bringing := 0
		for other in sim.workers:
			if other != w and other.cargo_kind == good and not other.trade_leg.is_empty():
				bringing += other.cargo
		want = mini(want, int(e["until"]) - int(sim.inventory.stock_snapshot().get(good, 0)) - bringing - held)
	want = sim.trade_post.buy_limit(village, good, want) if want > 0 else 0
	if want <= 0:
		return 0
	var qty: int = sim.neighbors.affordable(village, good, want)
	if qty <= 0:
		return 0
	# Never buy what no store can hold.
	return mini(qty, _room_home(sim, good))

static func _room_home(sim, good: String) -> int:
	var total := 0
	var ledger = sim.inventory
	for holder in ledger.holder_ids():
		if ledger.accepts(holder, good):
			total += ledger.holder_free(holder)
	return total

## Estimate one valley trip at today's quotes. No reservations or speculative trades.
## A pack carries one good. A partial sale can block a different import.
static func preview(sim, route: Dictionary, tid: int) -> String:
	return str(estimate(sim, route, tid)["text"])

## The same estimate in parts for the Trade sheet: {net, sold, bought, problem, text}. `problem` is the first
## thing that holds the trip back, in a few words ("" when nothing does).
static func estimate(sim, route: Dictionary, tid: int) -> Dictionary:
	var nb = sim.neighbors
	var worker = sim.workers[tid] if tid >= 0 and tid < sim.workers.size() else null
	var cap: int = nb.trader_pack(route,worker.cap if worker!=null else sim.config.workers.cargo)
	var home: Dictionary = route.stops[0]
	# An order goes first, so it is what the next trip brings.
	var ordered := _order_pick(worker,sim,route,cap)
	if not ordered.is_empty():
		var pay: int = int(ordered.qty) * sim.village_orders.unit_pay(ordered.order, ordered.good)
		return {"net": pay, "sold": int(ordered.qty), "bought": 0, "problem": "", "text": "Order for %s: %d %s +%d" % [nb.stop_name(ordered.order), ordered.qty, ordered.good, pay]}
	if nb.is_order_route(route) and int(route.get("id",-1)) >= 0:
		return {"net": 0, "sold": 0, "bought": 0, "problem": "", "text": "Waits for the next order"}
	var pick := _home_pick(worker,sim,home,cap,route)
	var cargo := str(pick.get("good",""))
	var held := int(pick.get("qty",0))
	var net := 0
	var notes: PackedStringArray = []
	var sold_units := 0
	var bought := 0
	var problem := ""
	if pick.is_empty() and not home.load.is_empty():
		notes.append("No surplus above the home floor")
		problem = "Not enough %s at home yet" % str(home.load[0].good).replace("_", " ") if problem == "" else problem
	for stop in nb.village_stops(route):
		var id := str(stop.village)
		if not nb.is_valley(id):
			return {"net": 0, "sold": 0, "bought": 0, "problem": "", "text": "Estimates cover valley routes only."}
		for sale in stop.unload:
			if cargo!=sale.good or held<=0:
				continue
			if not sim.trade_post.trader_may_sell(id,cargo):
				notes.append("Waiting for sell price")
				problem = "Waits for a better price" if problem == "" else problem
				continue
			var sold := mini(held-int(sale.get("keep",0)),nb.room_for(id,cargo))
			if sold<=0:
				notes.append("No demand or cargo kept")
				problem = "%s has enough %s" % [nb.def(id)["name"], cargo.replace("_", " ")] if problem == "" else problem
				continue
			var earned: int = nb.sale_proceeds(id,tid,cargo,sold)
			notes.append("Sell %d %s +%d" % [sold,cargo,earned])
			held -= sold
			sold_units += sold
			net += earned
		for buy in stop.load:
			var good := str(buy.good)
			if held>0 and cargo!=good:
				notes.append("Pack still holds "+cargo)
				continue
			if not sim.trade_post.trader_may_buy(id,good):
				notes.append("Waiting for buy price")
				problem = "Waits for a cheaper price" if problem == "" else problem
				continue
			var want := mini(int(buy.up_to),cap) - held
			if buy.has("until"):
				var home_stock: int = sim.inventory.stock_of(good)
				if pick.get("good","")==good:
					home_stock -= int(pick.qty)
				for other in sim.workers:
					if other != worker and other.cargo_kind==good and not other.trade_leg.is_empty():
						home_stock += other.cargo
				want = mini(want,int(buy.until)-home_stock-held)
			if want<=0:
				notes.append("Stock target met or pack full")
				problem = "You have enough %s at home" % good.replace("_", " ") if problem == "" and sold_units == 0 else problem
				continue
			var room := _room_home(sim,good)
			if not pick.is_empty() and sim.inventory.accepts(pick.holder,good):
				room += int(pick.qty)
			var budget := maxi(0,nb.coins+net-sim.trade_post.coin_floor)
			var qty: int = nb.affordable_with_budget(id,good,mini(room,want),budget)
			if qty<=0:
				if room<=0:
					notes.append("No room for "+good)
					problem = "Your storage is full" if problem == "" else problem
				elif int(nb.places[id].stock.get(good,0))==0:
					notes.append("Village out of "+good)
					problem = "%s has no %s left" % [nb.def(id)["name"], good.replace("_", " ")] if problem == "" else problem
				else:
					notes.append("%s needs %d coins above floor" % [good.capitalize(),nb.buy_total(id,good,1)])
					problem = "Not enough coins for %s" % good.replace("_", " ") if problem == "" else problem
				continue
			var cost: int = nb.purchase_cost(id,tid,good,qty)
			notes.append("Buy %d %s −%d" % [qty,good,cost])
			net -= cost
			held += qty
			bought += qty
			cargo = good
			break
	if notes.is_empty():
		return {"net": 0, "sold": 0, "bought": 0, "problem": "Pick something to sell or buy", "text": "Choose matching load and sale goods or an import."}
	if worker==null:
		notes.append("Assign a Trader")
	return {"net": net, "sold": sold_units, "bought": bought, "problem": problem, "text": "Estimated net %+d coins · %s" % [net," · ".join(notes)]}

static func _walk(w, sim, leg: Dictionary) -> void:
	w.trade_leg = leg
	var point: Vector3 = leg["point"]
	w.route.assign(w.settlement.worker_path(w.position, point) if w.settlement != null else [])
	w.route_revision = w.settlement.revision if w.settlement != null else -1
	w.state = "to_stop"
	if w.route.is_empty() and Vector2(w.position.x - point.x, w.position.z - point.z).length() <= ARRIVED:
		arrive(w, sim)

## Per tick while walking: true when arrived (the runner then calls arrive).
static func step(w, sim, delta: float) -> void:
	if w.trade_leg.is_empty():
		w.state = "waiting"
		return
	w.trade_leg["t"] = float(w.trade_leg["t"]) + delta
	if str(w.trade_leg.get("phase", "")) == "away":
		w.trade_leg["left"] = float(w.trade_leg["left"]) - delta
		if float(w.trade_leg["left"]) <= 0.0:
			_back_from_away(w, sim)
		return
	if w._travel(delta):
		arrive(w, sim)

static func target(w) -> Vector3:
	return w.trade_leg["point"] if not w.trade_leg.is_empty() else Vector3.INF

## Route edits replace the stops array. Never trade at a new stop using an old waypoint.
static func _current_trip(w, sim) -> Dictionary:
	var leg: Dictionary = w.trade_leg
	var route := active_route(w,sim)
	if route.is_empty() or route.id != leg.route or route.stops != leg.get("stops",route.stops):
		return {}
	return route

## The Trader reached the current waypoint.
static func arrive(w, sim) -> void:
	var leg: Dictionary = w.trade_leg
	var route := _current_trip(w,sim)
	if route.is_empty():
		_abort(w)
		return
	var stops: Array = route["stops"]
	var there: Vector3 = leg["point"]
	if Vector2(w.position.x - there.x, w.position.z - there.z).length() > 1.0:
		_abort(w)  # never trade or deposit away from the stop
		return
	match str(leg["phase"]):
		"load_home":
			# Recheck the line: other spending may have used the surplus on the way.
			var good := str(leg["good"])
			var order := str(leg.get("order", ""))
			var spare := 0
			if order != "":
				# Paused or already filled on the way: nothing is taken.
				if sim.village_orders.accepted(order):
					spare = mini(sim.village_orders.for_traders(good), sim.village_orders.left(order, good) - sim.village_orders.on_way(order, good, w))
			else:
				var floor_at := 0
				for e in stops[0]["load"]:
					if str(e["good"]) == good:
						floor_at = int(e.get("floor", 0))
				spare = _spare(sim, route, good, floor_at)
			var got: int = sim.inventory.take_from_holder(str(leg["holder"]), good, mini(int(leg["qty"]), maxi(0, spare)))
			if got > 0:
				w.cargo = got
				w.cargo_kind = good
			else:
				leg["order"] = ""
			if got <= 0 and not _can_buy_somewhere(w, sim, route):
				_abort(w)
				return
			_advance(w, sim, leg, route)
		"village":
			var st: Dictionary = stops[int(leg["stop"])]
			var id := str(st["village"])
			if not sim.neighbors.opened(id):
				_end_trip(w, sim, true)
				return
			var away: float = sim.trade_post.away_seconds(id)
			if away > 0.0:
				# At the valley gate: the rest of the trip is beyond the valley.
				leg["phase"] = "away"
				leg["left"] = away
				w.state = "to_stop"
				return
			_trade_at(w, sim, leg, route, st)
			_advance(w, sim, leg, route)
		"deposit":
			_end_trip(w, sim, false)

## Back at the gate from beyond the valley: the seeded roll, then trading out there, then on to the next stop.
static func _back_from_away(w, sim) -> void:
	var leg: Dictionary = w.trade_leg
	var route := _current_trip(w,sim)
	# An edit cannot move an expedition already beyond the gate or bypass its risk.
	var stops: Array = leg.get("stops",route.get("stops",[]))
	if int(leg.stop) >= stops.size():
		_abort(w)
		return
	var st: Dictionary = stops[int(leg.stop)]
	var id := str(st.village)
	leg.phase = "village"
	var lost: bool = sim.trade_post.roll_loss(int(leg.route), id)
	if lost:
		sim.trade_post.record_loss(int(leg.route), id, w.cargo_kind, w.cargo)
		w.cargo = 0
		w.cargo_kind = ""
	if route.is_empty():
		_abort(w)
		return
	if lost:
		leg["stop"] = stops.size() - 2  # skip any later stop and walk straight home
	elif sim.neighbors.opened(id):
		_trade_at(w, sim, leg, route, st)
	_advance(w, sim, leg, route)

## Sell what the stop unloads, then load the first good the stop offers (a village sells it; your land hands it over).
static func _trade_at(w, sim, leg: Dictionary, route: Dictionary, st: Dictionary) -> void:
	var id := str(st["village"])
	if sim.neighbors.is_holding(id):
		for e in st["load"]:
			var good := str(e["good"])
			if w.cargo > 0 and w.cargo_kind != good:
				continue
			var want := mini(int(e["up_to"]) - w.cargo, _cap(w, sim, route) - w.cargo)
			want = mini(want, _room_home(sim, good))
			var got: int = sim.frontier.holding_take(id, good, maxi(0, want))
			if got > 0:
				w.cargo += got
				w.cargo_kind = good
				leg["goods"] = int(leg["goods"]) + got
				break
		return
	var orders = sim.village_orders
	var meant := str(leg.get("order", ""))
	if meant not in ["", id] and w.cargo > 0 and orders.accepted(meant) and orders.left(meant, w.cargo_kind) > 0:
		return  # the load is for the other village on this route: carry it past this stall
	leg["order"] = ""
	# Only this stop's transactions belong to the trip. Another trader or the hero
	# may have changed the town coin balance while this worker was walking.
	var before: int = sim.neighbors.coins
	# Whatever he carries, the village's order takes first (also one nobody accepted, unless only a good price will do:
	# an order pays a fair one).
	if w.cargo > 0 and (orders.accepted(id) or sim.dealer.wish(w.cargo_kind, "sell") != "good"):
		var given: int = orders.deliver(id, w.cargo_kind, w.cargo, w.recruit_id)
		w.cargo -= given
		leg["goods"] = int(leg["goods"]) + given
	for e in st["unload"]:
		if w.cargo > 0 and w.cargo_kind == str(e["good"]):
			# A worse price than wished: the goods go home again.
			var sell: int = sim.trade_post.sell_limit(id, w.cargo_kind, w.cargo - int(e.get("keep", 0)))
			if sell > 0:
				var sold: int = sim.neighbors.worker_sell(id, w.recruit_id, w.cargo_kind, sell)
				w.cargo -= sold
				leg["goods"] = int(leg["goods"]) + sold
	if w.cargo == 0:
		w.cargo_kind = ""
	for e in st["load"]:
		var qty := _buy_qty(w, sim, id, e, _cap(w, sim, route))
		if qty > 0:
			var got: int = sim.neighbors.worker_buy(id, w.recruit_id, str(e["good"]), qty)
			if got > 0:
				w.cargo += got
				w.cargo_kind = str(e["good"])
				leg["goods"] = int(leg["goods"]) + got
				break

	leg.net = int(leg.get("net",0)) + int(sim.neighbors.coins) - before

## Move on to the next stop (or home).
static func _advance(w, sim, leg: Dictionary, route: Dictionary) -> void:
	var stops: Array = route["stops"]
	var next := int(leg["stop"]) + 1
	leg["stop"] = next
	if next >= stops.size() - 1:
		# Back home: put the load in the nearest store with room.
		leg["stop"] = stops.size() - 1
		leg["phase"] = "deposit"
		if w.cargo > 0:
			var holder: String = sim.job_board.holder_with_room(w.cargo_kind, w.position, w.cargo)
			if holder == "":
				_end_trip(w, sim, true)
				return
			leg["point"] = sim.inventory.holder_position(holder)
			leg["holder"] = holder
		else:
			leg["point"] = _home_point(w, sim)
		_walk(w, sim, leg)
		return
	leg["phase"] = "village"
	leg["point"] = sim.neighbors.post(str(stops[next]["village"]))
	_walk(w, sim, leg)

## Raiders on the road (sim_roads.gd): back home with whatever is left.
static func turn_home(w, sim) -> void:
	var leg: Dictionary = w.trade_leg
	var stops: Array = leg.get("stops", [])
	if str(leg.get("phase", "")) != "village" or stops.size() < 2:
		_abort(w)
		return
	leg["stop"] = stops.size() - 2
	_advance(w, sim, leg, {"stops": stops})

static func _home_point(w, sim) -> Vector3:
	var holders: Array = sim.inventory.holder_ids()
	if holders.is_empty():
		return w.home
	return sim.inventory.holder_position(holders[0])

static func _abort(w) -> void:
	w.trade_leg = {}
	w.job = {}
	if w.cargo > 0:
		w._begin_return()
	else:
		w.state = "waiting"

## Finish the trip: deposit what is carried (the rest goes through the normal return), log the trip.
static func _end_trip(w, sim, forced: bool) -> void:
	var leg: Dictionary = w.trade_leg
	if w.cargo > 0 and not forced and str(leg.get("holder", "")) != "":
		w.cargo -= sim.inventory.receive_worker(w.cargo_kind, w.cargo, str(leg["holder"]))
		if w.cargo == 0:
			w.cargo_kind = ""
	if not leg.is_empty():
		sim.neighbors.record_trip(int(leg["route"]), int(leg.get("net",0)), int(leg["goods"]), float(leg["t"]))
	w.trade_leg = {}
	w.job = {}
	if w.cargo > 0:
		w._begin_return()
	else:
		w.cargo_kind = ""
		w.state = "waiting"
