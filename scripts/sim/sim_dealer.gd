extends RefCounted
## Trade by itself (owner, 2026-12-23: "semi automated, like I just build trading post, set how many traders, and when
## to buy or sell in terms of price fair or not"). The player only says which goods to sell and which to buy, at any
## price, a fair or only a good one. How much stays at home, who goes and where to is worked out here: whenever a Trader stands idle at home he gets the trip that brings most for the walk, to any open village,
## with what an accepted village order wants going first. The trip itself is an ordinary route (sim_trader.gd):
## real people carry real goods, coins move only at the stall. Routes made here carry "auto": true.
## A Trading post brings the news of the nearest village, and of one more with each level.
const Roles = preload("res://scripts/core/roles.gd")
const Trader = preload("res://scripts/sim/sim_trader.gd")
const RAW := ["wood", "scrap", "food"]
## Without a number from the player ("at": AUTO) a good is bought until there are this many (or its floor, sim_shelf.gd)
## and what the next building needs.
const UNTIL := {true: 30, false: 10}
const AUTO := -1
const MOST := 999
const WISHES := ["any", "fair", "good"]
## Buying leaves this many coins, unless the player chose another number before.
const PURSE := 20
## Nobody walks for less than half a pack, unless it is worth this many coins.
const WORTH_A_WALK := 15
const PEOPLE_PER_TRADER := 10
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## The player has used it: from then on Traders without a hand-made route work for it.
var running := false
## good -> {"side": "sell" | "buy", "at": int, "wish": "any" | "fair" | "good"}
var goods: Dictionary = {}
## good -> what always stays in town, whatever is sold or ordered (owner, 2026-12-23: "give me a floor of materials to
## set so they don't drain the city"). In units, from before the floor was a share of storage (sim_shelf.gd).
var floors: Dictionary = {}
## One number for all goods without their own (-1 = none).
var floor_all := -1
## How many Traders the player asked for (-1 = as many as the town can spare for it).
var crew := -1
## What trading brought since dawn: coins, and units per good (+ bought, - sold).
var today := {"day": 0, "coins": 0, "goods": {}}

func configure(world) -> void:
	_world_ref = weakref(world)

func runs() -> bool:
	return running and sim.neighbors.trade_slots() > 0

func active() -> bool:
	return runs() and (sim.shelf.sells or chosen())

## Something was picked by hand, or an order waits.
func chosen() -> bool:
	return not goods.is_empty() or not sim.village_orders.wanted_goods().is_empty()

## Somebody could take this good to a village that still has room for it.
func can_sell(good: String) -> bool:
	return runs() and not traders().is_empty() and villages().any(func(id): return sim.neighbors.def(id)["wants"].has(good) and sim.neighbors.room_for(id, good) > 0)

## Goods above their ceiling that some village buys: they go by themselves.
func over_goods() -> Array:
	if not runs() or not sim.shelf.sells:
		return []
	return sim.inventory.KINDS.filter(func(good): return not goods.has(good) and sim.shelf.spare(good) > 0 and villages().any(func(id): return sim.neighbors.def(id)["wants"].has(good)))

func villages() -> Array:
	return sim.neighbors.order.filter(func(id): return sim.neighbors.is_valley(id) and sim.neighbors.opened(id))

# --- what the player says ---------------------------------------------------------------------
## One tap for a village's swap: sell what it takes, buy what it gives.
func swap(id: String) -> Dictionary:
	var deal: Dictionary = sim.neighbors.swap_of(id)
	if deal.is_empty():
		return _no("No swap here.")
	if not sim.neighbors.opened(id):
		return _no("Walk there or build a Trading post.")
	var done := set_good(deal["takes"], "sell")
	if done["ok"]:
		done = set_good(deal["gives"], "buy")
	return done

func swapping(id: String) -> bool:
	var deal: Dictionary = sim.neighbors.swap_of(id)
	return not deal.is_empty() and goods.get(deal["takes"], {}).get("side", "") == "sell" and goods.get(deal["gives"], {}).get("side", "") == "buy"

## What is not said (at -1, wish "") stays as it was, or begins by itself: a fair price, the usual amounts.
func set_good(good: String, side: String, at: int = -1, wish_now: String = "") -> Dictionary:
	if not sim.inventory.KINDS.has(good) or side not in ["sell", "buy", ""] or wish_now not in WISHES + [""]:
		return _no("Unknown good.")
	if side == "":
		goods.erase(good)
		return {"ok": true, "reason": ""}
	var problem := _not_yet()
	if problem != "":
		return _no(problem)
	if not villages().any(func(id): return sim.neighbors.def(id)["wants" if side == "sell" else "sells"].has(good)):
		return _no("No village %s that yet." % ("buys" if side == "sell" else "sells"))
	_start()
	sim.trade_post.lists.erase(good) # an old "only at a good price" would hold it back
	var row := {"side": side, "at": AUTO, "wish": "fair"}
	if goods.has(good) and goods[good]["side"] == side:
		row = goods[good].duplicate()
	if at >= 0 and side == "sell":
		sim.shelf.own.get(good, {}).erase("floor")
		floors[good] = mini(at, MOST)
	elif at >= 0:
		row["at"] = mini(at, MOST)
	if wish_now != "":
		row["wish"] = wish_now
	goods[good] = row
	return _staffed()

func wish(good: String, side: String) -> String:
	return str(goods[good].get("wish", "any")) if running and goods.has(good) and goods[good]["side"] == side else "any"

## The floor: Traders never take a good below it, neither for a sale nor for an accepted order.
func floor_of(good: String) -> int:
	return sim.shelf.floor_of(good)

## "" = the same for every good; those set one by one before follow it too.
func set_floor(good: String, value: int) -> Dictionary:
	if good != "" and not sim.inventory.KINDS.has(good):
		return _no("Unknown good.")
	var problem := _not_yet()
	if problem != "":
		return _no(problem)
	_start()
	if good == "":
		floors = {}
		for each in sim.shelf.own:
			sim.shelf.own[each].erase("floor")
		floor_all = clampi(value, 0, MOST)
	else:
		sim.shelf.own.get(good, {}).erase("floor")
		floors[good] = clampi(value, 0, MOST)
	return {"ok": true, "reason": ""}

## What the town should have in store so that Traders find something above the floor (sim_job_board.gd): the floor
## itself, and for a good that is sold one pack more. 0 for goods nobody trades and nobody set a floor for.
func holds(good: String) -> int:
	if not runs():
		return 0
	var selling: bool = goods.has(good) and goods[good]["side"] == "sell"
	if not selling and not floors.has(good) and not sim.shelf.own.get(good, {}).has("floor") and sim.village_orders.missing(good) <= 0:
		return 0
	return floor_of(good) + (int(sim.config["workers"]["cargo"]) if selling else 0)

## The number to keep, or to buy until.
func at_of(good: String) -> int:
	if not goods.has(good): # what is above the ceiling
		return sim.job_board.stop_at(good)
	var row: Dictionary = goods[good]
	if row["side"] == "sell":
		return floor_of(good)
	if int(row["at"]) >= 0:
		return int(row["at"])
	return maxi(int(UNTIL[RAW.has(good)]), floor_of(good)) + _planned(good)

func order(id: String, on: bool) -> Dictionary:
	var done: Dictionary = sim.village_orders.accept(id, on)
	if not done["ok"] or not on or sim.neighbors.trade_slots() == 0:
		return done
	_start()
	return _staffed()

func set_crew(value: int) -> Dictionary:
	var problem := _not_yet()
	if problem != "":
		return _no(problem)
	_start()
	crew = clampi(value, 0, sim.neighbors.trade_slots())
	return _staffed()

## The People page moved somebody: that is the number now.
func keep_crew() -> void:
	if runs():
		crew = mini(traders().size(), sim.neighbors.trade_slots())

## Traders the player asked for stay Traders, also with nothing chosen yet.
func holds_crew() -> bool:
	return runs() and crew > 0

func _not_yet() -> String:
	if sim.neighbors.trade_slots() == 0:
		return "Build a Trading post first."
	return "Find a village first." if villages().is_empty() else ""

static func _no(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}

## Hand-made valley trades from before go on as choices here.
func _start() -> void:
	if not running and int(sim.trade_post.coin_floor) == 0:
		sim.trade_post.set_floor(PURSE)
	running = true
	for r in sim.neighbors.routes:
		var stops: Array = sim.neighbors.village_stops(r)
		if r.get("auto", false) or not stops.all(func(st): return sim.neighbors.is_valley(str(st["village"]))):
			continue
		r["auto"] = true
		for e in r["stops"][0]["load"]:
			goods[str(e["good"])] = {"side": "sell", "at": int(e.get("floor", 0)), "wish": "any"}
		for st in stops:
			for e in st["load"]:
				if not goods.has(str(e["good"])):
					goods[str(e["good"])] = {"side": "buy", "at": int(e.get("until", UNTIL[RAW.has(str(e["good"]))])), "wish": "any"}

# --- people -----------------------------------------------------------------------------------
func traders() -> Array:
	return sim.workers.filter(func(w): return Roles.job_of(w.requested_role) == "trader" and w.health_status != "dead")

func wanted_crew() -> int:
	if crew >= 0:
		return mini(crew, sim.neighbors.trade_slots())
	if not active():
		return 0
	if not chosen() and over_goods().size() < 2: # a single one looks after what is too much
		return 1
	return clampi(1 + sim.workers.size() / PEOPLE_PER_TRADER, 1, sim.neighbors.trade_slots())

## Bring the number of Traders to what is wanted. Without a number from the player nobody is taken off again.
func staff() -> bool:
	if not runs():
		return true
	var have := traders()
	var want := wanted_crew()
	while have.size() < want:
		var id: int = sim.village_orders._next_recruit()
		if id < 0 or not _give_job(id, "trader"):
			return not have.is_empty()
		have = traders()
	while crew >= 0 and have.size() > want:
		var rest: Array = have.filter(func(w): return w.trade_leg.is_empty())
		if not _give_job((rest if not rest.is_empty() else have)[-1].recruit_id, "gatherer"):
			break
		have = traders()
	return true

func _give_job(id: int, job: String) -> bool:
	if not sim.faction.assign(id, job):
		return false
	sim.workers[id].request_role(job)
	sim.emit_event({"type": "worker_changed", "id": id})
	return true

func _staffed() -> Dictionary:
	return {"ok": true, "reason": "" if staff() or crew == 0 else "Nobody is free to trade."}

# --- the next trip ----------------------------------------------------------------------------
func takes(w) -> bool:
	if not runs():
		return false
	var route: Dictionary = sim.neighbors.route_of(w.recruit_id)
	return route.is_empty() or bool(route.get("auto", false))

## Give the idle Trader the best trip there is now. False: nothing worth a walk (the reason is on the person).
func plan(w) -> bool:
	if (sim.clock.ticks + w.recruit_id) % 10 != 0: # looks once a second
		return false
	_tidy()
	var nb = sim.neighbors
	var route: Dictionary = nb.route_of(w.recruit_id)
	if route.is_empty() and nb.routes.size() >= nb.trade_slots():
		w.wait_reason = "no free place at the Trading post"
		return false
	var best := {}
	for id in villages():
		var trip := _trip(w, id)
		if not trip.is_empty() and (best.is_empty() or float(trip["score"]) > float(best["score"])):
			best = trip
	if best.is_empty() and villages().all(func(id): return sim.roads.closed(id)):
		w.wait_reason = "raiders on the road"
		return false
	if best.is_empty():
		w.wait_reason = "goods for the order" if goods.is_empty() and chosen() else "nothing to sell or buy"
		return false
	if route.is_empty():
		route = {"id": nb.next_route_id, "trader_id": w.recruit_id, "auto": true}
		nb.next_route_id += 1
		nb.routes.append(route)
	route["stops"] = best["stops"]
	return true

## Routes made here whose person does something else now make room for others.
func _tidy() -> void:
	for r in sim.neighbors.routes.duplicate():
		if not r.get("auto", false):
			continue
		var id := int(r["trader_id"])
		if id < 0 or id >= sim.workers.size() or sim.workers[id].health_status == "dead" or Roles.job_of(sim.workers[id].requested_role) != "trader":
			sim.neighbors.remove_route(int(r["id"]))

func _trip(w, id: String) -> Dictionary:
	if sim.roads.closed(id):
		return {}
	var nb = sim.neighbors
	var stops := [{"village": "", "load": [], "unload": []}, {"village": id, "load": [], "unload": []}, {"village": "", "load": [], "unload": []}]
	var route := {"id": -1, "trader_id": w.recruit_id, "stops": stops}
	var cap: int = nb.trader_pack(route, w.cap)
	var worth := 0.0
	var ordered := Trader._order_pick(w, sim, route, cap)
	if not ordered.is_empty():
		worth = 1.3 * float(int(ordered["qty"]) * sim.village_orders.unit_pay(id, str(ordered["good"])))
	else:
		var sale := _best_sale(w, id, cap)
		if not sale.is_empty():
			worth = float(sale["coins"])
			stops[0]["load"].append({"good": sale["good"], "up_to": int(sale["qty"]), "floor": at_of(sale["good"])})
			stops[1]["unload"].append({"good": sale["good"], "keep": 0})
	var empty_handed := worth <= 0.0
	for row in _purchases(w, id, cap):
		stops[1]["load"].append({"good": row["good"], "up_to": cap, "until": at_of(row["good"])})
		if stops[1]["load"].size() == 1 and (not empty_handed or int(row["qty"]) * 2 >= mini(cap, at_of(row["good"])) or int(row["cost"]) >= WORTH_A_WALK):
			worth += float(row["cost"]) * 0.8
		if stops[1]["load"].size() == 3:
			break
	if worth <= 0.0:
		return {}
	var there: Vector3 = nb.post(id) - w.position
	return {"stops": stops, "score": worth / (15.0 + 2.0 * Vector2(there.x, there.z).length() / maxf(0.5, w.speed))}

func _best_sale(w, id: String, cap: int) -> Dictionary:
	var nb = sim.neighbors
	var best := {}
	for good in goods.keys() + over_goods():
		if goods.has(good) and goods[good]["side"] != "sell" or not nb.def(id)["wants"].has(good):
			continue
		var first := _bound_for(id, good, w)
		var qty: int = sim.trade_post.sell_limit(id, good, mini(mini(cap, spare(good) - _being_fetched(good, w)), nb.room_for(id, good) - first), first)
		if qty <= 0:
			continue
		var pay: int = nb.sale_proceeds(id, w.recruit_id, good, qty)
		if (qty * 2 >= cap or pay >= WORTH_A_WALK) and pay > int(best.get("coins", 0)):
			best = {"good": good, "qty": qty, "coins": pay}
	return best

## What the village sells that is still wanted, the scarcest first: [{good, qty, cost}].
func _purchases(w, id: String, cap: int) -> Array:
	var nb = sim.neighbors
	var out: Array = []
	for good in goods:
		if goods[good]["side"] != "buy" or not nb.def(id)["sells"].has(good):
			continue
		var at := at_of(good)
		var qty: int = Trader._buy_qty(w, sim, id, {"good": good, "up_to": cap, "until": at}, cap)
		if qty > 0:
			out.append({"good": good, "qty": qty, "cost": nb.buy_total(id, good, qty), "left": float(sim.inventory.stock_of(good)) / float(maxi(1, at))})
	out.sort_custom(func(a, b): return a["left"] < b["left"])
	return out

## What may be sold now: not the amount to keep, the protected reserve, or what orders, sites, the next planned
## building and houses wait for.
func spare(good: String) -> int:
	if not goods.has(good):
		return sim.shelf.spare(good)
	return maxi(0, mini(sim.inventory.available(good) - maxi(_planned(good) + sim.job_board.house_wants(good), sim.job_board.safe_of(good)), sim.inventory.stock_of(good) - at_of(good)) - sim.village_orders.missing(good))

func _planned(good: String) -> int:
	var total := 0
	var plans: Array = sim.settlement.plans
	if not plans.is_empty():
		total += int(sim.settlement.price(str(plans[0]["kind"]), plans[0]["anchor"]).get(good, 0))
	for id in sim.site_ids():
		if sim.sites[id].needs.has(good):
			total += maxi(0, sim.site_gap(id, good))
	return total

## Units other Traders bring there for sale now: they are sold first and the price falls with them.
func _bound_for(id: String, good: String, except) -> int:
	var total := 0
	for w in sim.workers:
		var leg: Dictionary = w.trade_leg
		if w == except or leg.is_empty() or not str(leg["phase"]) in ["load_home", "village"] or str(leg.get("order", "")) != "":
			continue
		if leg.get("stops", []).any(func(st): return str(st["village"]) == id):
			if w.cargo > 0:
				total += w.cargo if w.cargo_kind == good else 0
			elif str(leg.get("good", "")) == good and str(leg["phase"]) == "load_home":
				total += int(leg["qty"])
	return total

func _being_fetched(good: String, except) -> int:
	var total := 0
	for w in sim.workers:
		if w != except and str(w.trade_leg.get("phase", "")) == "load_home" and str(w.trade_leg.get("good", "")) == good:
			total += int(w.trade_leg["qty"])
	return total

# --- finding villages -------------------------------------------------------------------------
## The nearest village nobody trades with yet becomes known and open, first of all one that buys something the
## town has. "" when there is none left.
func find_village() -> String:
	var nb = sim.neighbors
	var best := ""
	var nearest := INF
	for id in nb.order:
		if not nb.is_valley(id) or nb.opened(id):
			continue
		var far: float = nb.post(id).distance_to(sim.settlement.HQ)
		if not nb.def(id)["wants"].keys().any(func(good): return sim.inventory.available(good) >= 5):
			far += 100.0
		far += 1000.0 * float(nb.danger(id)) # the safer ones first
		if far < nearest:
			nearest = far
			best = id
	if best == "":
		return ""
	var section: Vector2i = nb.places[best]["section"]
	if not sim.settlement.is_revealed(section):
		sim.settlement.revealed[section] = true
		sim.settlement.revision += 1
		sim.emit_event({"type": "revealed", "section": section})
		nb.on_revealed([section])
	nb.open_stall(best)
	return best

## A Trading post was built or got a level: with every level one more village is known.
func post_ready() -> void:
	var known := 0
	for b in sim.settlement.buildings:
		if b["kind"] == "trading_post":
			known = maxi(known, int(b.get("level", 1)))
	while villages().size() < known and find_village() != "":
		pass
	if sim.shelf.sells and not running and sim.neighbors.routes.is_empty() and not villages().is_empty():
		_start() # what is above the ceiling is sold from now on
	staff()

## Why nobody walks now, the first thing that is true.
func waits_for() -> String:
	if not active():
		return "Nothing chosen to sell or buy"
	if not chosen():
		return "Nothing above the ceiling to sell"
	var nb = sim.neighbors
	var open := villages()
	for side in ["buy", "sell"]:
		for good in goods:
			if goods[good]["side"] == side:
				var why := state(good)
				if side == "sell" or why not in ["Enough here", "Goes next"]:
					return "%s: %s" % [good.replace("_", " ").capitalize(), why.to_lower()]
	return "Waiting for the order's goods" if not sim.village_orders.wanted_goods().is_empty() else "We have enough"

## What happens with a chosen good now, in a few words.
func state(good: String) -> String:
	var nb = sim.neighbors
	var selling: bool = goods[good]["side"] == "sell"
	for w in sim.workers:
		if not w.trade_leg.is_empty() and str(w.trade_leg.get("order", "")) == "":
			if w.cargo > 0 and w.cargo_kind == good:
				return "On the way" if selling == (str(w.trade_leg["phase"]) == "village") else "Comes home"
			if selling and str(w.trade_leg["phase"]) == "load_home" and str(w.trade_leg.get("good", "")) == good:
				return "On the way"
	if traders().is_empty():
		return "No Traders"
	var open := villages().filter(func(id): return nb.def(id)["wants" if selling else "sells"].has(good))
	if not open.is_empty() and open.all(func(id): return sim.roads.closed(id)):
		return "Raiders on the road"
	open = open.filter(func(id): return not sim.roads.closed(id))
	if selling:
		var left := spare(good)
		if left <= 0:
			if sim.inventory.stock_of(good) > at_of(good):
				return "Kept for an order" if sim.village_orders.missing(good) > 0 else "Needed here"
			return "Keeps %d here" % at_of(good)
		open = open.filter(func(id): return nb.room_for(id, good) > 0)
		if open.is_empty():
			return "They have enough"
		var pack: int = sim.config["workers"]["cargo"]
		var loads := open.map(func(id): return sim.trade_post.sell_limit(id, good, mini(pack, nb.room_for(id, good))))
		if loads.max() == 0:
			return "Waits for a better price"
		if mini(loads.max(), left) * 2 < pack and mini(loads.max(), left) * nb.usual_price(good, true) < WORTH_A_WALK:
			return "Waits for a full load" if left < loads.max() else "Waits for a better price"
	else:
		if sim.inventory.stock_of(good) >= at_of(good):
			return "Enough here"
		if sim.inventory.free_storage() <= 0:
			return "No room"
		open = open.filter(func(id): return int(nb.places[id]["stock"].get(good, 0)) > 0)
		if open.is_empty():
			return "They have none"
		open = open.filter(func(id): return sim.trade_post.buy_limit(id, good, 1) > 0)
		if open.is_empty():
			return "Waits for a better price"
		if open.all(func(id): return nb.affordable(id, good, 1) <= 0):
			return "Too few coins"
	return "Goes next"

# --- today ------------------------------------------------------------------------------------
func on_event(event: Dictionary) -> void:
	if not event.get("type", "") in ["neighbor_trade", "order_done"] or not event.has("coins"):
		return
	var now := day_so_far()
	now["coins"] += int(event["coins"])
	if event.has("good"):
		now["goods"][event["good"]] = int(now["goods"].get(event["good"], 0)) + int(event["qty"])

func day_so_far() -> Dictionary:
	if int(today["day"]) != sim.clock.day_index():
		today = {"day": sim.clock.day_index(), "coins": 0, "goods": {}}
	return today

# --- for the screen ---------------------------------------------------------------------------
func view() -> Dictionary:
	var nb = sim.neighbors
	var open := villages()
	var rows := {"sell": [], "buy": []}
	for side in rows:
		var found := {}
		for id in open:
			for good in nb.def(id)["wants" if side == "sell" else "sells"]:
				if not sim.inventory.KINDS.has(good):
					continue
				var price: int = nb.sell_price(id, good) if side == "sell" else nb.buy_price(id, good)
				var word: String = nb.sell_word(id, good) if side == "sell" else nb.buy_word(id, good)
				if not found.has(good) or (price > found[good]["price"] if side == "sell" else price < found[good]["price"]):
					found[good] = {"good": good, "price": price, "deal": word}
		for good in found:
			var row: Dictionary = found[good]
			row["have"] = sim.inventory.stock_of(good)
			row["on"] = goods.has(good) and goods[good]["side"] == side
			row["at"] = at_of(good) if row["on"] else -1
			row["wish"] = wish(good, side) if row["on"] else ""
			row["state"] = state(good) if row["on"] else ""
			rows[side].append(row)
	# The most valuable first; the order never jumps with the prices.
	rows["sell"].sort_custom(func(a, b): return nb.base(a["good"]) > nb.base(b["good"]) or (nb.base(a["good"]) == nb.base(b["good"]) and str(a["good"]) < str(b["good"])))
	return {"coins": int(nb.coins), "slots": nb.trade_slots(), "villages": open, "all": open.size() >= nb.order.filter(func(id): return nb.is_valley(id)).size(),
		"traders": traders().size(), "crew": crew, "over": over_goods().map(func(good): return {"good": good, "n": sim.shelf.spare(good)}), "sells_over": sim.shelf.sells, "more": traders().size() < nb.trade_slots() and sim.village_orders._next_recruit() >= 0, "today": day_so_far().duplicate(true), "sell": rows["sell"], "buy": rows["buy"], "active": active()}

# --- save (optional field) --------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"goods": goods.duplicate(true), "floors": floors.duplicate(), "floor_all": floor_all, "crew": crew, "today": day_so_far().duplicate(true)} if running else {}

static func valid_data(data: Variant, kinds: Array) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("goods") is Dictionary or not data.get("crew") is int or int(data["crew"]) < -1 or int(data["crew"]) > 8:
		return false
	for good in data["goods"]:
		var row: Variant = data["goods"][good]
		if not kinds.has(good) or not row is Dictionary or not row.get("side") in ["sell", "buy"] or not row.get("at") is int or int(row["at"]) < AUTO or int(row["at"]) > MOST * 10:
			return false
		if row.size() != (3 if row.has("wish") else 2) or not row.get("wish", "any") in WISHES:
			return false
	var kept: Variant = data.get("floors", {})
	if not kept is Dictionary or not kept.keys().all(func(good): return kinds.has(good) and kept[good] is int and kept[good] >= 0 and kept[good] <= MOST):
		return false
	if not data.get("floor_all", -1) is int or int(data.get("floor_all", -1)) < -1 or int(data.get("floor_all", -1)) > MOST:
		return false
	var day: Variant = data.get("today", {"day": 0, "coins": 0, "goods": {}})
	if not day is Dictionary or not day.get("day") is int or not day.get("coins") is int or not day.get("goods") is Dictionary:
		return false
	return day["goods"].keys().all(func(good): return kinds.has(good) and day["goods"][good] is int)

func restore(data: Dictionary) -> void:
	running = not data.is_empty()
	goods = (data.get("goods", {}) as Dictionary).duplicate(true)
	for good in goods:
		if not goods[good].has("wish"): # from before there were price wishes
			goods[good]["wish"] = "any"
	floors = (data.get("floors", {}) as Dictionary).duplicate()
	floor_all = int(data.get("floor_all", -1))
	if not data.has("floors"): # the amount to keep used to belong to the sale alone
		for good in goods:
			if goods[good]["side"] == "sell" and int(goods[good]["at"]) >= 0:
				floors[good] = mini(int(goods[good]["at"]), MOST)
	today = (data.get("today", {"day": 0, "coins": 0, "goods": {}}) as Dictionary).duplicate(true)
	crew = int(data.get("crew", -1))
