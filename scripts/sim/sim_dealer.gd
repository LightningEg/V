extends RefCounted
## Trade by itself (owner, 2026-12-23: "semi automated"; 2026-12-28: "I want celing and floor to set up", "Traders bring me
## goods i want auto nd i also can buy  u ahow me quotes from diff villages"). Every good has a floor and a ceiling
## (sim_shelf.gd): below the floor Traders bring it, above the ceiling they sell it, between them nothing happens unless
## the player named a price for it. Who goes and where to is worked out here: whenever a Trader stands idle at home he
## gets the trip that brings most for the walk, to any open village, with what was bought by hand and what an accepted
## order wants going first. The trip itself is an ordinary route (sim_trader.gd): real people carry real goods, coins move
## only at the stall, or at the tap for what is bought by hand. Routes made here carry "auto": true.
## A Trading post brings the news of the nearest village, and of one more with each level.
const Roles = preload("res://scripts/core/roles.gd")
const Trader = preload("res://scripts/sim/sim_trader.gd")
const MOST := 9999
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
## What the player says about a good: at which price Traders buy and sell it (owner, 2026-12-28: "So i can say buy at any
## point this item when it is below this level of number and also matches this price range or better"). A level 1-5 of
## sim_neighbors.deal_level: that price or a better one; 0 = not at all. What is not said is the usual: nothing is bought
## (no coins for what nobody asked for), and what is too much is sold at any price.
var says: Dictionary = {}
const USUAL := {"buy": 0, "sell": 1}
## The level buying begins with, and the number below which, where the player set none.
const BUY_FIRST := 3
const BUY_BELOW := 10
## good -> above this number it is sold. Without one: above its ceiling (sim_shelf.gd). Machines keep to the ceiling.
var tops: Dictionary = {}
## Bought by hand, paid, and still to be fetched: [{"id": village, "good", "left", "coins" paid for those}].
var errands: Array = []
const MOST_ERRANDS := 12
## good -> units that were bought and not used up yet. Nobody sells them on, no Trader and not the hero (owner, 2026-12-28: "Donot do
## arbitrage"): 20 planks bought at 5 and sold at 21 elsewhere made 500 coins into 1980 in six days without any work.
var bought: Dictionary = {}
## good -> units the town had used when `bought` was looked at last. Not saved.
var _used: Dictionary = {}
const MOST_AT_ONCE := 200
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

## Something was asked for, or an order waits.
func chosen() -> bool:
	return not errands.is_empty() or says.values().any(func(row): return int(row.get("buy", 0)) > 0) or not tops.is_empty() or not sim.village_orders.wanted_goods().is_empty()

func said(good: String, side: String) -> int:
	return int(says.get(good, {}).get(side, USUAL[side]))

func buys(good: String) -> bool:
	return said(good, "buy") > 0

## What is above the number goes.
func sells(good: String) -> bool:
	return sim.shelf.sells and said(good, "sell") > 0

func buyable(good: String) -> bool:
	return villages().any(func(id): return sim.neighbors.def(id)["sells"].has(good))

func sellable(good: String) -> bool:
	return villages().any(func(id): return sim.neighbors.def(id)["wants"].has(good))

## Somebody could take this good to a village that still has room for it.
func can_sell(good: String) -> bool:
	return runs() and not traders().is_empty() and villages().any(func(id): return sim.neighbors.def(id)["wants"].has(good) and sim.neighbors.room_for(id, good) > 0)

## Goods above their ceiling that some village buys: they go by themselves.
func over_goods() -> Array:
	if not runs() or not sim.shelf.sells:
		return []
	return sim.inventory.KINDS.filter(func(good): return spare(good) > 0 and sellable(good))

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
	var done := say(deal["takes"], "sell", 2)
	if done["ok"]:
		done = set_mark(deal["takes"], "top", floor_of(deal["takes"]))
	if done["ok"]:
		done = say(deal["gives"], "buy", BUY_FIRST)
	return done

func swapping(id: String) -> bool:
	var deal: Dictionary = sim.neighbors.swap_of(id)
	return not deal.is_empty() and sells(deal["takes"]) and tops.has(deal["takes"]) and buys(deal["gives"])

func say(good: String, side: String, value: int) -> Dictionary:
	if not sim.inventory.KINDS.has(good) or not USUAL.has(side) or value < 0 or value > 5:
		return _no("Unknown good.")
	var problem := _not_yet()
	if problem != "":
		return _no(problem)
	if side == "buy" and value > 0 and not buyable(good):
		return _no("No village sells that yet.")
	_start()
	if side == "buy" and value > 0 and sim.shelf.is_auto(good, "floor"):
		set_mark(good, "floor", mini(floor_of(good), BUY_BELOW)) # the usual floor of a big store would empty the purse
	if side == "sell" and value > 0 and not sim.shelf.sells: # one good, while nothing is sold: the others stay unsold
		sim.shelf.sells = true
		for other in sim.inventory.KINDS:
			if other != good:
				says[other] = says.get(other, {}).merged({"sell": 0}, true)
	var row: Dictionary = says.get(good, {}).duplicate()
	row[side] = value
	if value == int(USUAL[side]):
		row.erase(side)
	says[good] = row
	if row.is_empty():
		says.erase(good)
	return _staffed()

## In units, for the Trade page: "floor" = bought below it, "top" = sold above it; -1 = the game works it out again.
## They never cross, the other one gives way: nothing is bought to be sold again.
func set_mark(good: String, mark: String, value: int) -> Dictionary:
	if not sim.inventory.KINDS.has(good) or not mark in ["floor", "top"] or value < -1 or value > MOST:
		return _no("Choose 0-%d." % MOST)
	var problem := _not_yet()
	if problem != "":
		return _no(problem)
	_start()
	if mark == "floor":
		sim.shelf.own.get(good, {}).erase("floor")
		if sim.shelf.own.get(good, {}).is_empty():
			sim.shelf.own.erase(good)
		floors.erase(good)
		if value >= 0:
			floors[good] = value
		if sim.job_board.safe.has(good): # still locked, at the new floor
			sim.job_board.safe[good] = {"floor": 1}
		if tops.has(good) and tops[good] < floor_of(good):
			tops[good] = floor_of(good)
	else:
		tops.erase(good)
		if value >= 0:
			tops[good] = value
			if floor_of(good) > value:
				set_mark(good, "floor", value)
	sim.job_board.forget()
	return _staffed()

## The floor: Traders never take a good below it for an accepted order, and buy it until so much is here.
func floor_of(good: String) -> int:
	return sim.shelf.floor_of(good)

## What the town should have in store so that Traders find something above the floor (sim_job_board.gd): the floor
## itself. 0 for goods nobody set a floor for.
func holds(good: String) -> int:
	if not runs() or not floors.has(good) and not buys(good) and not sim.shelf.own.get(good, {}).has("floor") and sim.village_orders.missing(good) <= 0:
		return 0
	return floor_of(good)

## Traders buy it until so much is here: the floor, and what sites and the next plan still want.
func buy_to(good: String) -> int:
	return floor_of(good) + _planned(good) if buys(good) else 0

## It is sold above this number (-1 = never).
func sell_above(good: String) -> int:
	return int(tops[good]) if tops.has(good) else sim.job_board.stop_at(good)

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
			_old_choice(str(e["good"]), "sell", int(e.get("floor", 0)), "any")
		for st in stops:
			for e in st["load"]:
				if not says.has(str(e["good"])):
					_old_choice(str(e["good"]), "buy", int(e.get("until", 10)), "any")

## Sell and Buy from before there were floors and ceilings to trade by: they go on as they were.
const OLD_WISH := {"any": 1, "fair": 3, "good": 4}
func _old_choice(good: String, side: String, at: int, wish: String) -> void:
	if side == "sell":
		says[good] = {"sell": int(OLD_WISH[wish])}
		tops[good] = clampi(at, 0, MOST)
	else:
		says[good] = {"buy": int(OLD_WISH[wish])}
	if at >= 0:
		floors[good] = mini(at, MOST)

# --- people -----------------------------------------------------------------------------------
func traders() -> Array:
	return sim.workers.filter(func(w): return Roles.job_of(w.requested_role) == "trader" and w.health_status != "dead")

func wanted_crew() -> int:
	_give_back()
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
	_give_back()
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
		w.wait_reason = "goods for the order" if says.is_empty() and not sim.village_orders.wanted_goods().is_empty() else "nothing to sell or buy"
		return false
	if route.is_empty():
		route = {"id": nb.next_route_id, "trader_id": w.recruit_id, "auto": true}
		nb.next_route_id += 1
		nb.routes.append(route)
	_go_round(w, best["stops"])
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

## Big packs 3: on the way he also stops at a second village that buys the same good. The first one gets half of it, so its
## price falls less. Not on a trip that also buys something.
func _go_round(w, stops: Array) -> void:
	if not sim.skills.has("x_round") or stops.size() != 3 or stops[0]["load"].is_empty() or stops[1]["unload"].is_empty() or not stops[1]["load"].is_empty():
		return
	var nb = sim.neighbors
	var first := str(stops[1]["village"])
	var good := str(stops[0]["load"][0]["good"])
	var many := int(stops[0]["load"][0]["up_to"])
	if many < 4:
		return
	var from: Vector3 = nb.post(first)
	var best := ""
	var near := INF
	for id in villages():
		var gap: float = Vector2(nb.post(id).x - from.x, nb.post(id).z - from.z).length()
		if id == first or gap >= near or sim.roads.closed(id) or not nb.def(id)["wants"].has(good) or nb.room_for(id, good) < many / 2 or sim.trade_post.sell_limit(id, good, many / 2) < many / 2:
			continue
		best = id
		near = gap
	# Not further than the whole way home from the first one: else a second trip is quicker.
	if best == "" or near > Vector2(from.x - w.position.x, from.z - w.position.z).length():
		return
	stops[1]["unload"][0]["keep"] = many / 2
	stops.insert(2, {"village": best, "load": [], "unload": [{"good": good, "keep": 0}]})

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
			stops[0]["load"].append({"good": sale["good"], "up_to": int(sale["qty"]), "floor": 0})
			stops[1]["unload"].append({"good": sale["good"], "keep": 0})
	var paid := _to_fetch(id, w)
	if not paid.is_empty(): # bought by hand: that is waited for
		worth += 60.0 + float(mini(cap, int(paid["left"])))
		stops[1]["load"].append({"good": paid["good"], "up_to": cap, "until": 0})
	var empty_handed := worth <= 0.0
	for row in _purchases(w, id, cap) if paid.is_empty() else []:
		stops[1]["load"].append({"good": row["good"], "up_to": cap, "until": int(row["until"])})
		if stops[1]["load"].size() == 1 and (not empty_handed or int(row["qty"]) * 2 >= mini(cap, int(row["until"])) or int(row["cost"]) >= WORTH_A_WALK):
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
	for good in over_goods():
		if not nb.def(id)["wants"].has(good):
			continue
		var first := _bound_for(id, good, w)
		var qty: int = sim.trade_post.sell_limit(id, good, mini(mini(cap, spare(good) - _being_fetched(good, w)), nb.room_for(id, good) - first), first)
		if qty <= 0:
			continue
		var pay: int = nb.sale_proceeds(id, w.recruit_id, good, qty)
		if (qty * 2 >= cap or pay >= WORTH_A_WALK) and pay > int(best.get("coins", 0)):
			best = {"good": good, "qty": qty, "coins": pay}
	return best

## What the village sells that is still wanted, the scarcest first: [{good, qty, cost, until}].
func _purchases(w, id: String, cap: int) -> Array:
	var nb = sim.neighbors
	var out: Array = []
	for good in says:
		if not buys(good) or not nb.def(id)["sells"].has(good):
			continue
		var until := buy_to(good)
		var qty: int = Trader._buy_qty(w, sim, id, {"good": good, "up_to": cap, "until": until}, cap)
		if qty > 0:
			out.append({"good": good, "qty": qty, "cost": nb.buy_total(id, good, qty), "until": until, "left": float(sim.inventory.stock_of(good)) / float(maxi(1, until))})
	out.sort_custom(func(a, b): return a["left"] < b["left"])
	return out

## What may leave for a sale: what is above the number, and never the protected reserve or what orders, sites, the next
## planned building and houses wait for.
func spare(good: String) -> int:
	return mini(_above(good), own(good))

## What lies here or in the hero's backpack and was not bought. What is still on its way does not count as here.
func own(good: String) -> int:
	return maxi(0, sim.inventory.stock_of(good) + int(sim.inventory.cargo_snapshot().get(good, 0)) - maxi(0, int(bought.get(good, 0)) - coming(good)))

## Every ten seconds: what the town uses, it takes from what was bought.
func use_up() -> void:
	if bought.is_empty():
		_used = {}
		return
	var now: Dictionary = sim.facts.totals_used()
	for good in bought.keys():
		var total := int(now.get(good, 0)) + int(sim.inventory.spent.get(good, 0))
		bought[good] = int(bought[good]) - maxi(0, total - int(_used.get(good, total)))
		_used[good] = total
		if int(bought[good]) <= 0:
			bought.erase(good)
			_used.erase(good)

func _above(good: String) -> int:
	if not sells(good):
		return 0
	if not tops.has(good):
		return maxi(0, mini(sim.shelf.spare(good), sim.inventory.available(good) - sim.job_board.safe_of(good)))
	return maxi(0, mini(sim.inventory.available(good) - maxi(_planned(good) + sim.job_board.house_wants(good), sim.job_board.safe_of(good)), sim.inventory.stock_of(good) - int(tops[good])) - sim.village_orders.missing(good))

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
	for good in says:
		var why := state(good)
		if not why in ["Fine", "Comes next", "Goes next"]:
			return "%s: %s" % [good.replace("_", " ").capitalize(), why.to_lower()]
	return "Waiting for the order's goods" if not sim.village_orders.wanted_goods().is_empty() else "We have enough"

## Units on their way here: in the packs of Traders who come home, and what was paid by hand and is still to be fetched.
func coming(good: String) -> int:
	var total := 0
	for w in sim.workers:
		if not w.trade_leg.is_empty() and w.cargo_kind == good and str(w.trade_leg["phase"]) == "deposit":
			total += w.cargo
	for e in errands:
		total += int(e["left"]) if e["good"] == good else 0
	return total

func going(good: String) -> int:
	var total := 0
	for w in sim.workers:
		if not w.trade_leg.is_empty() and str(w.trade_leg.get("order", "")) == "" and w.cargo_kind == good and str(w.trade_leg["phase"]) in ["village", "away"]:
			total += w.cargo
	return total

## What happens with a good now, in a few words.
func state(good: String) -> String:
	if coming(good) > 0 and not traders().is_empty():
		return "Bringing %d" % coming(good)
	if going(good) > 0:
		return "Selling %d" % going(good)
	if not runs():
		return "Fine"
	var nb = sim.neighbors
	var stock: int = sim.inventory.stock_of(good)
	if stock < buy_to(good):
		var why := _hold_up(good, "sells")
		if why != "":
			return why
		if sim.inventory.free_storage() <= 0:
			return "No room"
		var open := villages().filter(func(id): return nb.def(id)["sells"].has(good) and not sim.roads.closed(id) and sim.trade_post.buy_limit(id, good, 1) > 0)
		if open.is_empty():
			return "Waits for a better price"
		if open.all(func(id): return nb.affordable(id, good, 1) <= 0):
			return "Too few coins"
		return "Comes next"
	if spare(good) > 0:
		var why := _hold_up(good, "wants")
		if why != "":
			return why
		var open := villages().filter(func(id): return nb.def(id)["wants"].has(good) and not sim.roads.closed(id) and nb.room_for(id, good) > 0)
		if open.is_empty():
			return "They have enough"
		if open.all(func(id): return sim.trade_post.sell_limit(id, good, 1) == 0):
			return "Waits for a better price"
		return "Goes next"
	if _above(good) > 0:
		return "Bought, not sold on"
	return "Fine"

func _hold_up(good: String, side: String) -> String:
	var open := villages().filter(func(id): return sim.neighbors.def(id)[side].has(good))
	if open.is_empty():
		return "Nobody sells it" if side == "sells" else "Nobody buys it"
	if traders().is_empty():
		return "No Traders"
	return "Raiders on the road" if open.all(func(id): return sim.roads.closed(id)) else ""

# --- bought by hand ---------------------------------------------------------------------------
## Owner, 2026-12-28: "i also can buy  u ahow me quotes from diff villages". One line for every village that sells it, the
## cheapest first: {id, name, each, sum, level, seconds, problem}. What stands there is what is paid: at once, and a
## Trader fetches the goods.
func quotes(good: String, qty: int) -> Array:
	var nb = sim.neighbors
	var out: Array = []
	for id in villages():
		if not nb.def(id)["sells"].has(good) or qty < 1:
			continue
		var sum: int = nb.buy_total(id, good, qty)
		out.append({"id": id, "name": nb.stop_name(id), "each": ceili(float(sum) / float(qty)), "sum": sum, "level": nb.deal_level(id, good, false, qty / 2), "seconds": _seconds(id, qty), "problem": _hand_problem(id, good, qty, sum)})
	out.sort_custom(func(a, b): return [a["sum"], a["seconds"], a["id"]] < [b["sum"], b["seconds"], b["id"]])
	return out

## What each village pays for it now, the best first: {id, name, price, level}.
func offers(good: String) -> Array:
	var nb = sim.neighbors
	var out: Array = villages().filter(func(id): return nb.def(id)["wants"].has(good)).map(func(id): return {"id": id, "name": nb.stop_name(id), "price": nb.sell_price(id, good), "level": nb.deal_level(id, good, true)})
	out.sort_custom(func(a, b): return [-a["price"], a["id"]] < [-b["price"], b["id"]])
	return out

func _hand_problem(id: String, good: String, qty: int, sum: int) -> String:
	if sim.neighbors.trade_slots() == 0:
		return "Build a Trading post first."
	if crew == 0:
		return "No Traders."
	if sim.roads.closed(id):
		return "Raiders on the road."
	if errands.size() >= MOST_ERRANDS or qty > sim.neighbors.to_be_had(id, good) or qty > MOST_AT_ONCE:
		return "Too much at once."
	if sum > int(sim.neighbors.coins):
		return "Not enough coins."
	return "" if sim.inventory.free_storage() >= qty + owed() else "No room."

## Units paid and still to be fetched, of all goods.
func owed() -> int:
	return errands.reduce(func(sum, e): return sum + int(e["left"]), 0)

## About how long until all of it is here: the way there and back for every pack, shared by the Traders.
func _seconds(id: String, qty: int) -> int:
	var speed := maxf(0.5, float(sim.config["workers"]["speed"]))
	var pack := int(sim.config["workers"]["cargo"])
	var many := 1
	if not traders().is_empty():
		many = traders().size()
		speed = maxf(0.5, float(traders()[0].speed))
		pack = maxi(1, int(traders()[0].cap))
	var way: Vector3 = sim.neighbors.post(id) - sim.settlement.HQ
	return ceili(2.3 * Vector2(way.x, way.z).length() / speed * ceilf(ceilf(float(qty) / float(pack)) / float(many)))

func buy_at(id: String, good: String, qty: int) -> Dictionary:
	var nb = sim.neighbors
	if not villages().has(id) or not sim.inventory.KINDS.has(good) or not nb.def(id)["sells"].has(good) or qty < 1:
		return _no("They do not sell that.")
	var sum: int = nb.buy_total(id, good, qty) if qty <= MOST_AT_ONCE else 0
	var problem := _hand_problem(id, good, qty, sum)
	if problem != "":
		return _no(problem)
	if traders().is_empty() and sim.village_orders._next_recruit() < 0:
		return _no("Nobody is free to trade.")
	_start()
	nb.paid_ahead(id, good, qty, sum)
	var same := errands.filter(func(e): return e["id"] == id and e["good"] == good)
	if same.is_empty():
		errands.append({"id": id, "good": good, "left": qty, "coins": sum})
	else:
		same[0]["left"] = int(same[0]["left"]) + qty
		same[0]["coins"] = int(same[0]["coins"]) + sum
	staff()
	return {"ok": true, "reason": ""}

## At once, for coins, the dearest way: no village, no road (the price the coin buttons for skills and gear have).
func now_price(good: String, qty: int) -> int:
	return int(sim.skills.coin_price(good)) * qty

func now_problem(good: String, qty: int) -> String:
	if not sim.inventory.KINDS.has(good) or qty < 1 or qty > MOST_AT_ONCE:
		return "Too much at once."
	if now_price(good, qty) > int(sim.neighbors.coins):
		return "Not enough coins."
	return "" if sim.inventory.free_storage() >= qty + owed() else "No room."

func buy_now(good: String, qty: int) -> Dictionary:
	var problem := now_problem(good, qty)
	if problem == "" and not sim.inventory.transact({}, {good: qty}):
		problem = "No room."
	if problem != "":
		return _no(problem)
	var cost := now_price(good, qty)
	sim.neighbors.coins -= cost
	sim.emit_event({"type": "bought_now", "good": good, "qty": qty, "coins": -cost})
	return {"ok": true, "reason": ""}

## What a building site, or a building or level that waits for its goods, still lacks and the town does not have:
## {goods, coins}.
func site_lacks(id: String) -> Dictionary:
	var gaps := {}
	if sim.sites.has(id):
		for good in sim.sites[id].needs:
			gaps[good] = sim.site_gap(id, good)
	else:
		for plan in sim.settlement.waiting():
			if plan["id"] == id:
				gaps = sim.settlement.waiting_price(plan)
	var out := {}
	var coins := 0
	for good in gaps:
		var gap: int = int(gaps[good]) - maxi(0, sim.inventory.available(good))
		if gap > 0:
			out[good] = gap
			coins += now_price(good, gap)
	return {"goods": out, "coins": coins}

## Coins for all of that, or nothing. It lies in the store then, and is carried from there like everything else.
func buy_for_site(id: String) -> Dictionary:
	var lacks := site_lacks(id)
	var goods: Dictionary = lacks["goods"]
	if goods.is_empty():
		return _no("Nothing is missing.")
	if int(lacks["coins"]) > int(sim.neighbors.coins):
		return _no("Not enough coins.")
	if not sim.inventory.transact({}, goods):
		return _no("No room.")
	sim.neighbors.coins -= int(lacks["coins"])
	for good in goods:
		sim.emit_event({"type": "bought_now", "good": good, "qty": int(goods[good]), "coins": -now_price(good, int(goods[good]))})
	return {"ok": true, "reason": ""}

## What was paid there and nobody is on the way for yet ({} = nothing).
func _to_fetch(id: String, except) -> Dictionary:
	for e in errands:
		if e["id"] != id:
			continue
		var left := int(e["left"])
		for w in sim.workers:
			if w != except and not w.trade_leg.is_empty() and str(w.trade_leg["phase"]) in ["load_home", "village"] and w.trade_leg.get("stops", []).any(func(st): return str(st["village"]) == id and st["load"].any(func(row): return row["good"] == e["good"])):
				left -= w.cap
		if left > 0:
			return {"good": e["good"], "left": left}
	return {}

## A Trader at the stall takes along what was paid by hand, as much as fits.
func fetch(w, id: String, cap: int) -> int:
	for e in errands:
		if e["id"] != id or w.cargo > 0 and w.cargo_kind != e["good"]:
			continue
		var n := mini(int(e["left"]), cap - w.cargo)
		if n <= 0:
			continue
		w.cargo += n
		w.cargo_kind = e["good"]
		e["coins"] = int(e["coins"]) - int(e["coins"]) * n / int(e["left"])
		e["left"] = int(e["left"]) - n
		if int(e["left"]) == 0:
			errands.erase(e)
		return n
	return 0

func owes(id: String) -> bool:
	return errands.any(func(e): return e["id"] == id)

## Without a Trading post nobody goes for it: the coins come back.
func _give_back() -> void:
	if errands.is_empty() or sim.neighbors.trade_slots() > 0:
		return
	for e in errands:
		sim.neighbors.coins += int(e["coins"])
		sim.emit_event({"type": "bought_now", "good": e["good"], "qty": -int(e["left"]), "coins": int(e["coins"])})
	errands = []

# --- today ------------------------------------------------------------------------------------
func on_event(event: Dictionary) -> void:
	if not event.get("type", "") in ["neighbor_trade", "order_done", "bought_now"] or not event.has("coins"):
		return
	var now := day_so_far()
	now["coins"] += int(event["coins"])
	if event.has("good"):
		now["goods"][event["good"]] = int(now["goods"].get(event["good"], 0)) + int(event["qty"])
		if event["type"] == "bought_now" or int(event["qty"]) > 0:
			bought[event["good"]] = clampi(int(bought.get(event["good"], 0)) + int(event["qty"]), 0, MOST)

func day_so_far() -> Dictionary:
	if int(today["day"]) != sim.clock.day_index():
		today = {"day": sim.clock.day_index(), "coins": 0, "goods": {}}
	return today

# --- for the screen ---------------------------------------------------------------------------
## One row for every good the town has, uses or was asked about, or a known village trades in.
func rows() -> Array:
	var nb = sim.neighbors
	var open := villages()
	var used: Dictionary = sim.shelf.used()
	var out: Array = []
	for good in sim.inventory.KINDS:
		var stock: int = sim.inventory.stock_of(good)
		var sale := {}
		var buy := {}
		for id in open:
			if nb.def(id)["wants"].has(good) and nb.sell_price(id, good) > int(sale.get("price", -1)):
				sale = {"price": nb.sell_price(id, good), "level": nb.deal_level(id, good, true), "name": nb.stop_name(id)}
			if nb.def(id)["sells"].has(good) and (buy.is_empty() or nb.buy_price(id, good) < int(buy["price"])):
				buy = {"price": nb.buy_price(id, good), "level": nb.deal_level(id, good, false), "name": nb.stop_name(id)}
		if stock == 0 and not used.has(good) and not says.has(good) and sale.is_empty() and buy.is_empty():
			continue
		out.append({"good": good, "have": stock, "fine": sim.fine.there(good), "fine_kept": sim.fine.kept(good), "floor": floor_of(good), "top": sell_above(good), "own_floor": floors.has(good) or sim.shelf.own.get(good, {}).has("floor"), "own_top": tops.has(good),
			"buy_at": said(good, "buy"), "sell_at": said(good, "sell") if sim.shelf.sells else 0, "state": state(good), "sale": sale, "buy": buy})
	return out

func view() -> Dictionary:
	var nb = sim.neighbors
	var open := villages()
	return {"coins": int(nb.coins), "slots": nb.trade_slots(), "villages": open, "all": open.size() >= nb.order.filter(func(id): return nb.is_valley(id)).size(),
		"traders": traders().size(), "crew": crew, "over": over_goods().map(func(good): return {"good": good, "n": spare(good)}), "sells_over": sim.shelf.sells, "more": traders().size() < nb.trade_slots() and sim.village_orders._next_recruit() >= 0, "today": day_so_far().duplicate(true), "active": active()}

# --- save (optional field) --------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"says": says.duplicate(true), "errands": errands.duplicate(true), "bought": bought.duplicate(), "tops": tops.duplicate(), "floors": floors.duplicate(), "floor_all": floor_all, "crew": crew, "today": day_so_far().duplicate(true)} if running else {}

static func valid_data(data: Variant, kinds: Array) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	var told: Variant = data.get("says", {})
	var paid: Variant = data.get("errands", [])
	# "goods" is from before there were floors and ceilings to trade by.
	if not data.get("goods", {}) is Dictionary or not told is Dictionary or not paid is Array or paid.size() > MOST_ERRANDS or not data.get("crew") is int or int(data["crew"]) < -1 or int(data["crew"]) > 8:
		return false
	for good in told:
		if not kinds.has(good) or not told[good] is Dictionary or told[good].is_empty():
			return false
		for what in told[good]:
			if not USUAL.has(what) or not told[good][what] is int or told[good][what] < 0 or told[good][what] > 5:
				return false
	for e in paid:
		if not e is Dictionary or not e.get("id") is String or not kinds.has(e.get("good")) or not e.get("left") is int or e["left"] < 1 or e["left"] > MOST_AT_ONCE * MOST_ERRANDS or not e.get("coins") is int or e["coins"] < 0:
			return false
	for good in data.get("goods", {}):
		var row: Variant = data["goods"][good]
		if not kinds.has(good) or not row is Dictionary or not row.get("side") in ["sell", "buy"] or not row.get("at") is int or int(row["at"]) < -1 or int(row["at"]) > MOST:
			return false
		if row.size() != (3 if row.has("wish") else 2) or not OLD_WISH.has(row.get("wish", "any")):
			return false
	var above: Variant = data.get("tops", {})
	if not above is Dictionary or not above.keys().all(func(good): return kinds.has(good) and above[good] is int and above[good] >= 0 and above[good] <= MOST):
		return false
	var got: Variant = data.get("bought", {})
	if not got is Dictionary or not got.keys().all(func(good): return kinds.has(good) and got[good] is int and got[good] >= 0 and got[good] <= MOST):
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
	says = (data.get("says", {}) as Dictionary).duplicate(true)
	errands = (data.get("errands", []) as Array).duplicate(true).filter(func(e): return sim.neighbors.places.has(e["id"]))
	bought = (data.get("bought", {}) as Dictionary).duplicate()
	_used = {}
	tops = (data.get("tops", {}) as Dictionary).duplicate()
	floors = (data.get("floors", {}) as Dictionary).duplicate()
	floor_all = int(data.get("floor_all", -1))
	for good in data.get("goods", {}):
		var row: Dictionary = data["goods"][good]
		_old_choice(good, row["side"], int(floors.get(good, 15)) if row["side"] == "sell" and data.has("floors") else int(row["at"]), str(row.get("wish", "any")))
	today = (data.get("today", {"day": 0, "coins": 0, "goods": {}}) as Dictionary).duplicate(true)
	crew = int(data.get("crew", -1))
