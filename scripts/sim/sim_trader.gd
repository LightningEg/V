extends RefCounted
## M4-04: a Trader walks a route owned by the Trading post. The route is home -> village (-> village) -> home.
## The pack holds one good at a time, so at each village the Trader first sells what the stop unloads, then
## buys the first good the stop loads. Every unit is carried by this person; coins only move through
## SimNeighbors.worker_sell / worker_buy, so goods and coins are conserved. Progress lives in `w.trade_leg`
## (runtime only): a save taken mid-trip comes back with the Trader at home and the load put away.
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
		return "No route yet."
	if active_route(w, sim).is_empty():
		return "Waiting: the Trading post has no free route slot."
	var leg: Dictionary = w.trade_leg
	if leg.is_empty():
		return "Waiting: %s" % (w.wait_reason if w.wait_reason != "" else "at home")
	var stops: Array = route["stops"]
	var st: Dictionary = stops[int(leg["stop"])]
	if str(leg["phase"]) == "village":
		return "Walking to %s" % sim.neighbors.def(str(st["village"])).get("name", "?")
	if str(leg["phase"]) == "load_home":
		return "Fetching %s to trade" % leg.get("good", "goods")
	return "Bringing %d %s home" % [w.cargo, w.cargo_kind]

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
			w.wait_reason = "Visit the stall first."
			return
	var leg := {"route": int(route["id"]), "stop": 0, "phase": "load_home", "coins0": int(sim.neighbors.coins), "goods": 0, "t": 0.0}
	var home_stop: Dictionary = route["stops"][0]
	var pick := _home_pick(w, sim, home_stop, _cap(w, sim, route))
	if not pick.is_empty():
		leg["good"] = pick["good"]
		leg["qty"] = pick["qty"]
		leg["holder"] = pick["holder"]
		leg["point"] = sim.inventory.holder_position(pick["holder"])
	elif _can_buy_somewhere(w, sim, route):
		_advance(w, sim, leg, route)
		return
	else:
		w.wait_reason = "nothing to sell or buy"
		return
	w.wait_reason = ""
	_walk(w, sim, leg)

static func _cap(w, sim, route: Dictionary) -> int:
	return sim.neighbors.trader_pack(route, w.cap)

static func _home_pick(w, sim, stop: Dictionary, cap: int) -> Dictionary:
	var ledger = sim.inventory
	var stock: Dictionary = ledger.stock_snapshot()
	for e in stop["load"]:
		var good := str(e["good"])
		var spare := mini(ledger.available(good), int(stock.get(good, 0)) - int(e.get("floor", 0)))
		var qty := mini(mini(cap, int(e["up_to"])), spare)
		if qty <= 0:
			continue
		# M4-12: the nearest hub (by walk from the Trading post) that holds the good; the next one if it is out.
		var origin: Vector3 = sim.job_board.trading_post_point()
		if origin == Vector3.INF:
			origin = w.position
		for holder in sim.job_board.hubs_by_walk(origin, sim.job_board.hub_ids()):
			var have: int = int(ledger.holder_stock(holder).get(good, 0))
			if have > 0:
				return {"good": good, "qty": mini(qty, have), "holder": holder}
	return {}

## Would any village stop buy something right now (need below its line, coins and room)?
static func _can_buy_somewhere(w, sim, route: Dictionary) -> bool:
	for st in route["stops"]:
		var id := str(st["village"])
		if id == "":
			continue
		for e in st["load"]:
			if _buy_qty(w, sim, id, e, _cap(w, sim, route)) > 0:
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
	if w._travel(delta):
		arrive(w, sim)

static func target(w) -> Vector3:
	return w.trade_leg["point"] if not w.trade_leg.is_empty() else Vector3.INF

## The Trader reached the current waypoint.
static func arrive(w, sim) -> void:
	var leg: Dictionary = w.trade_leg
	var route: Dictionary = sim.neighbors.route_by_id(int(leg.get("route", -1)))
	if route.is_empty() or active_route(w, sim).is_empty():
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
			var floor_at := 0
			for e in stops[0]["load"]:
				if str(e["good"]) == str(leg["good"]):
					floor_at = int(e.get("floor", 0))
			var spare: int = mini(sim.inventory.available(str(leg["good"])), int(sim.inventory.stock_snapshot().get(str(leg["good"]), 0)) - floor_at)
			var got: int = sim.inventory.take_from_holder(str(leg["holder"]), str(leg["good"]), mini(int(leg["qty"]), maxi(0, spare)))
			if got > 0:
				w.cargo = got
				w.cargo_kind = str(leg["good"])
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
			for e in st["unload"]:
				if w.cargo > 0 and w.cargo_kind == str(e["good"]):
					var sell: int = w.cargo - int(e.get("keep", 0))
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
			_advance(w, sim, leg, route)
		"deposit":
			_end_trip(w, sim, false)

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
		sim.neighbors.record_trip(int(leg["route"]), int(sim.neighbors.coins) - int(leg["coins0"]), int(leg["goods"]), float(leg["t"]))
	w.trade_leg = {}
	w.job = {}
	if w.cargo > 0:
		w._begin_return()
	else:
		w.cargo_kind = ""
		w.state = "waiting"
