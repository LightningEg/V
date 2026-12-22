extends SceneTree
const Build = preload("res://tests/build_helper.gd")
## R1 milestone M4 (valley and trade). M4-04: routes are objects owned by the Trading post and run by Traders.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Neighbors = preload("res://scripts/sim/sim_neighbors.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Draft = preload("res://scripts/ui/route_draft.gd")
const RouteLine = preload("res://scripts/world/route_line.gd")
var n := 0
var fail := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func make() -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 41)
	sim.daynight.enabled = false
	sim.inventory.storage_capacity = 400
	return sim

func build_post(sim: SimWorld) -> bool:
	sim.inventory.receive_worker("wood", 20)
	sim.inventory.receive_worker("scrap", 10)
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview("trading_post", Vector2i(x, y), false, [])["ok"]:
				return sim.settlement.place("trading_post", Vector2i(x, y), false, [])
	return false

func visit(sim: SimWorld, id: String) -> void:
	var start := sim.hero.position
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	sim.hero.teleport(sim.neighbors.post(id) + Vector3.UP * start.y)
	sim.neighbors.visit_stall()
	sim.hero.teleport(start)

func trader(sim: SimWorld, id: int) -> void:
	sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": "trader", "quantity": 1})

func goods_total(sim: SimWorld) -> Dictionary:
	var out := sim.inventory.stock_snapshot().duplicate()
	for w in sim.workers:
		if w.cargo > 0:
			out[w.cargo_kind] = int(out.get(w.cargo_kind, 0)) + w.cargo
	return out

func two_stop(sim: SimWorld, tid: int) -> Dictionary:
	return {"stops": [
		{"village": "", "load": [{"good": "scrap", "up_to": 8, "floor": 10}], "unload": []},
		{"village": "ashforge", "load": [], "unload": [{"good": "scrap", "keep": 0}]},
		{"village": "greenrow", "load": [{"good": "food", "up_to": 8, "until": 60}], "unload": []},
		{"village": "", "load": [], "unload": []}], "trader": tid}

func _run() -> void:
	_slots()
	_one_stop()
	_two_stop()
	_trait()
	_haulers()
	_old_save()
	_draft()
	_friendship()
	_orders()
	_order_pay()
	_order_trip()
	_order_made()
	_order_hero()
	_order_stuck()
	_order_save()
	_hint()
	_value_tune()
	await _cards_and_line()
	print("R1 M4 valley and trade: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

func _slots() -> void:
	var sim := make()
	for v in ["ashforge", "greenrow"]:
		visit(sim, v)
	trader(sim, 0)
	trader(sim, 1)
	trader(sim, 2)
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "stops": two_stop(sim, 0)["stops"], "trader": 0})
	check(not r["ok"] and "Trading post" in r["reason"], "no route without a Trading post (%s)" % r["reason"])
	check(build_post(sim), "fixture: a Trading post")
	r = sim.apply({"cmd": "jobs", "action": "route_save", "stops": two_stop(sim, 0)["stops"], "trader": 0})
	check(not r["ok"] and "Upgrade" in r["reason"], "level 1 holds routes with one village stop only (%s)" % r["reason"])
	var one := {"cmd": "jobs", "action": "route_save", "stops": [
		{"village": "", "load": [{"good": "scrap", "up_to": 8}], "unload": []},
		{"village": "ashforge", "load": [], "unload": [{"good": "scrap", "keep": 0}]},
		{"village": "", "load": [], "unload": []}]}
	one["trader"] = 0
	check(sim.apply(one)["ok"], "a one-stop route fits level 1")
	one["trader"] = 1
	check(sim.apply(one)["ok"], "and a second")
	one["trader"] = 2
	r = sim.apply(one)
	check(not r["ok"] and "in use" in r["reason"], "level 1 opens 2 routes only (%s)" % r["reason"])
	one["trader"] = 0
	r = sim.apply({"cmd": "jobs", "action": "route_save", "route": 1, "stops": one["stops"], "trader": 1})
	check(not r["ok"] and "already" in r["reason"], "one Trader runs one route (%s)" % r["reason"])
	for b in sim.settlement.buildings:
		if b["kind"] == "trading_post":
			b["level"] = 2
	check(sim.neighbors.trade_slots() == 4 and sim.neighbors.max_village_stops() == 2, "level 2 opens 4 routes with up to 2 village stops")
	r = sim.apply({"cmd": "jobs", "action": "route_save", "stops": two_stop(sim, 2)["stops"], "trader": 2})
	check(r["ok"], "a chained two-village route fits level 2 (%s)" % r["reason"])
	var no_trader := sim.neighbors.save_route({"stops": one["stops"], "trader_id": -1})
	check(no_trader["ok"] and "no Trader" in sim.neighbors.route_sentence(sim.neighbors.route_by_id(no_trader["id"])), "a route without a Trader says so")

func _one_stop() -> void:
	var sim := make()
	visit(sim, "ashforge")
	build_post(sim)
	sim.inventory.receive_worker("scrap", 60)
	trader(sim, 0)
	Build.stand_by(sim, [1, 2])
	var before := goods_total(sim)
	var coins_before: int = sim.neighbors.coins
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "trade_route", "id": 0, "village": "ashforge", "sell": "scrap", "sell_above": 20, "buy": "metal", "buy_below": 30})
	check(r["ok"], "the legacy command makes a one-stop route (%s)" % r["reason"])
	check("Home → Ashforge" in sim.neighbors.route_sentence(sim.neighbors.routes[0]) and "sell scrap above 20" in sim.neighbors.route_sentence(sim.neighbors.routes[0]), "the route reads as one sentence (%s)" % sim.neighbors.route_sentence(sim.neighbors.routes[0]))
	var w = sim.workers[0]
	var post: Vector3 = sim.neighbors.post("ashforge")
	var closest := INF
	for i in range(12000):
		sim.step()
		closest = minf(closest, Vector2(w.position.x - post.x, w.position.z - post.z).length())
		if sim.neighbors.route_report(1)["trips"] >= 1 and w.state == "waiting" and w.cargo == 0:
			break
	var rep: Dictionary = sim.neighbors.route_report(1)
	check(rep["trips"] >= 1, "a trip completed and was logged (%s)" % str(rep))
	check(closest <= 1.0, "the Trader really walked to the stall (%.1f m)" % closest)
	var after := goods_total(sim)
	var sold: int = int(before["scrap"]) - int(after["scrap"])
	var bought: int = int(after.get("metal", 0)) - int(before.get("metal", 0))
	check(sold > 0 and int(sim.neighbors.coins) > coins_before - 1, "it sold scrap for coins (%d scrap, %d coins)" % [sold, sim.neighbors.coins])
	check(int(sim.inventory.stock_snapshot()["scrap"]) >= 20, "and never below the line (20)")
	check(bought >= 0 and int(sim.neighbors.coins) >= 0, "coins stay non-negative (%d)" % sim.neighbors.coins)

func _two_stop() -> void:
	var sim := make()
	for v in ["ashforge", "greenrow"]:
		visit(sim, v)
	build_post(sim)
	for b in sim.settlement.buildings:
		if b["kind"] == "trading_post":
			b["level"] = 2
	sim.inventory.receive_worker("scrap", 80)
	trader(sim, 0)
	Build.stand_by(sim, [1, 2])
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "stops": two_stop(sim, 0)["stops"], "trader": 0})
	check(r["ok"], "the two-stop route saves (%s)" % r["reason"])
	var w = sim.workers[0]
	var seen_order: Array = []
	var coins_at_trip := 0
	var scrap_start: int = sim.inventory.stock_snapshot()["scrap"] + 0
	var food_start: int = sim.inventory.stock_snapshot()["food"]
	var places_scrap: int = sim.neighbors.places["ashforge"]["stock"]["scrap"]
	var places_food: int = sim.neighbors.places["greenrow"]["stock"]["food"]
	sim.neighbors.coins = 40
	var coins0: int = sim.neighbors.coins
	for i in range(16000):
		sim.step()
		if not w.trade_leg.is_empty() and str(w.trade_leg["phase"]) == "village":
			var stop_id: String = sim.neighbors.route_by_id(1)["stops"][int(w.trade_leg["stop"])]["village"]
			if seen_order.is_empty() or seen_order[seen_order.size() - 1] != stop_id:
				seen_order.append(stop_id)
		if sim.neighbors.route_report(1)["trips"] >= 1 and w.state == "waiting" and w.cargo == 0:
			break
	check(seen_order.slice(0, 2) == ["ashforge", "greenrow"], "the Trader walks the stops in order (%s)" % str(seen_order))
	var scrap_moved: int = places_scrap - 0
	var village_scrap: int = sim.neighbors.places["ashforge"]["stock"]["scrap"] - places_scrap
	var village_food: int = places_food - sim.neighbors.places["greenrow"]["stock"]["food"]
	var town_scrap: int = scrap_start - sim.inventory.stock_snapshot()["scrap"] - w.cargo * (1 if w.cargo_kind == "scrap" else 0)
	check(village_scrap == town_scrap and village_scrap > 0, "scrap is conserved (town -%d, Ashforge +%d)" % [town_scrap, village_scrap])
	var town_food: int = sim.inventory.stock_snapshot()["food"] - food_start + (w.cargo if w.cargo_kind == "food" else 0)
	check(village_food == town_food and village_food > 0, "food is conserved (Greenrow -%d, town +%d)" % [village_food, town_food])
	check(sim.neighbors.coins >= 0 and sim.neighbors.coins != coins0, "coins moved only through trades (%d -> %d)" % [coins0, sim.neighbors.coins])
	var rep: Dictionary = sim.neighbors.route_report(1)
	check(rep["trips"] >= 1 and rep["seconds"] > 0.0 and rep["goods"] > 0, "the route reports coins, goods and round trip (%s)" % str(rep))

func _trait() -> void:
	var sim := make()
	visit(sim, "ashforge")
	var nb = sim.neighbors
	trader(sim, 0)
	trader(sim, 1)
	sim.workers[0].survivor_trait = "trader"
	sim.workers[1].survivor_trait = ""
	var base_sell: int = nb.sell_total("ashforge", "scrap", 10)
	var c0: int = nb.coins
	nb.worker_sell("ashforge", 1, "scrap", 10)
	var plain: int = nb.coins - c0
	nb.places["ashforge"]["stock"]["scrap"] = int(nb.places["ashforge"]["stock"]["scrap"]) - 10
	c0 = nb.coins
	nb.worker_sell("ashforge", 0, "scrap", 10)
	var gifted: int = nb.coins - c0
	check(plain == base_sell and gifted == int(round(float(base_sell) * 1.05)) and gifted > plain, "the Trader trait pays +5%% on sales (%d vs %d)" % [gifted, plain])
	nb.coins = 1000
	nb.places["ashforge"]["stock"]["metal"] = 40
	var b0: int = nb.coins
	nb.worker_buy("ashforge", 1, "metal", 10)
	var cost_plain: int = b0 - nb.coins
	nb.places["ashforge"]["stock"]["metal"] = 40
	b0 = nb.coins
	nb.worker_buy("ashforge", 0, "metal", 10)
	var cost_gift: int = b0 - nb.coins
	check(cost_gift == int(round(float(cost_plain) * 0.95)) and cost_gift < cost_plain, "and -5%% on buys (%d vs %d)" % [cost_gift, cost_plain])

func _haulers() -> void:
	var sim := make()
	visit(sim, "ashforge")
	build_post(sim)
	sim.inventory.receive_worker("scrap", 60)
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "hauler", "quantity": 1})
	var leaves := false
	for job in sim.job_board.transport_jobs():
		if job["from"]["type"] == "village" or job["to"]["type"] == "village":
			leaves = true
	check(not leaves, "no Hauler job ever names a village")
	var w = sim.workers[0]
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "trade_route", "id": 0, "village": "ashforge", "sell": "scrap", "sell_above": 0, "buy": "", "buy_below": 0})
	check(not r["ok"] and "Trader" in r["reason"], "a Hauler cannot be given a trade route (%s)" % r["reason"])
	var out := 0.0
	for i in range(1800):
		sim.step()
		out = maxf(out, (w.position - sim.settlement.HQ).length())
	check(out < 30.0, "a Hauler stays near town (%.1f m)" % out)

func find_button(root: Node, prefix: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(prefix):
			return b
	return null

func _friendship() -> void:
	var sim := make()
	for v in ["ashforge", "greenrow", "timberhold"]:
		visit(sim, v)
	var nb = sim.neighbors
	trader(sim, 0)
	nb.coins = 0
	# Points equal the coin value traded: a Trader sale and a hero sale both count.
	var c0: int = nb.coins
	nb.worker_sell("ashforge", 0, "scrap", 10)
	var earned: int = nb.coins - c0
	check(earned > 0 and nb.friend_points("ashforge") == earned, "a Trader's sale adds its coin value as points (%d)" % earned)
	sim.hero.teleport(nb.post("ashforge") + Vector3.UP * sim.hero.position.y)
	sim.inventory.accept_cargo({"scrap": 5})
	var r: Dictionary = nb.sell("ashforge", "scrap", 5)
	check(r["ok"] and nb.friend_points("ashforge") > earned, "and the hero's sale counts too")
	var pts: int = nb.friend_points("ashforge")
	nb.coins = 1000
	sim.inventory.cargo_capacity = 40
	var b: Dictionary = nb.buy("ashforge", "metal", 2)
	check(b["ok"] and nb.friend_points("ashforge") > pts, "buying counts by coins paid")
	# Levels and one-time unlocks.
	var events: Array = []
	check(nb.friend_level("greenrow") == 0 and not sim.settlement.blueprints.has("farm"), "Greenrow starts Known without the farm blueprint")
	nb.add_friendship("greenrow", 149)
	check(nb.friend_level("greenrow") == 0 and nb.friend_pips("greenrow") == "●○○", "149 points is still Known")
	nb.add_friendship("greenrow", 1)
	check(nb.friend_level("greenrow") == 1 and sim.settlement.blueprints.has("farm") and nb.friend_pips("greenrow") == "●●○", "150 points makes Greenrow Friendly and gives the farm blueprint")
	for e in sim.drain_events():
		if e.get("type") == "friendship_level" and e["id"] == "greenrow":
			events.append(int(e["level"]))
	nb.add_friendship("greenrow", 100)
	for e in sim.drain_events():
		if e.get("type") == "friendship_level" and e["id"] == "greenrow":
			events.append(int(e["level"]))
	check(events == [1], "the level-up event fires once (%s)" % str(events))
	check(nb.farm_factor("farm") == 1.2 and nb.farm_factor("workshop") == 1.0 and nb.farm_factor("farm") * 0 == 0, "seed stock makes farms 20% faster once")
	sim.settlement.blueprints.erase("farm")
	nb.add_friendship("greenrow", 10)
	check(not sim.settlement.blueprints.has("farm"), "later trades do not grant the blueprint again")
	# Ashforge: half-price smelter and tools on sale.
	var full: int = nb.blueprint_price("ashforge", "smelter")
	var tools_before: int = nb.buy_price_at("ashforge", "tools", 6)
	nb.friendship["ashforge"] = 149
	check(full == 60, "the smelter costs 60 while Ashforge is only Known")
	nb.add_friendship("ashforge", 1)
	check(nb.blueprint_price("ashforge", "smelter") == 30 and nb.buy_price_at("ashforge", "tools", 6) < tools_before, "Friendly Ashforge sells the smelter blueprint at half price and tools on sale (%d -> %d)" % [tools_before, nb.buy_price_at("ashforge", "tools", 6)])
	# Timberhold: lumber cart on its routes only.
	var route_t := {"stops": [{"village": "", "load": [], "unload": []}, {"village": "timberhold", "load": [], "unload": []}, {"village": "", "load": [], "unload": []}]}
	var route_a := {"stops": [{"village": "", "load": [], "unload": []}, {"village": "ashforge", "load": [], "unload": []}, {"village": "", "load": [], "unload": []}]}
	check(nb.trader_pack(route_t, 8) == 8, "no lumber cart while Timberhold is Known")
	nb.add_friendship("timberhold", 150)
	check(nb.trader_pack(route_t, 8) == 12 and nb.trader_pack(route_a, 8) == 8, "Friendly Timberhold adds 50% to the pack on its routes only")
	# Migrants and Trusted prices.
	nb.friendship["greenrow"] = 0
	nb.friendship["timberhold"] = 0
	nb.friendship["ashforge"] = 0
	check(nb.migrant_days() == 0, "no migrants from Known villages")
	nb.friendship["greenrow"] = 150
	check(nb.migrant_days() == 4, "a Friendly village sends migrants every 4 days")
	var plain_buy: int = nb.buy_price_at("greenrow", "medicine", 8)
	var plain_sell: int = nb.sell_price_at("greenrow", "planks", 20)
	nb.add_friendship("greenrow", 350)
	check(nb.friend_level("greenrow") == 2 and nb.migrant_days() == 2, "Trusted at 500 points: migrants every 2 days")
	check(nb.buy_price_at("greenrow", "medicine", 8) < plain_buy and nb.sell_price_at("greenrow", "planks", 20) > plain_sell, "Trusted prices are better both ways (%d<%d, %d>%d)" % [nb.buy_price_at("greenrow", "medicine", 8), plain_buy, nb.sell_price_at("greenrow", "planks", 20), plain_sell])
	check(nb.sell_price_at("greenrow", "planks", 20) < nb.buy_price_at("greenrow", "planks", 20), "they still pay less than they charge (no free coins)")
	var line: String = nb.friend_line("greenrow")
	check("●●●" in line and "Trusted" in line and "500 pts" in line, "the row line shows pips, level and points (%s)" % line)

## An accepted order for one good, whatever the seed drew.
func give_order(sim: SimWorld, id: String, good: String, need: int) -> void:
	sim.village_orders.open[id] = {"lines": [{"good": good, "need": need, "done": 0}], "accepted": true, "gifts": 1, "credit": 0}

func _orders() -> void:
	var sim := make()
	var orders = sim.village_orders
	var nb = sim.neighbors
	sim.village_orders.on_day()
	check(orders.open.is_empty(), "a village nobody visited orders nothing")
	for v in ["ashforge", "greenrow", "timberhold"]:
		visit(sim, v)
	check(orders.open.size() == 3, "each opened village has an order at once")
	for id in orders.open:
		var order: Dictionary = orders.open[id]
		check(order["lines"].size() == 1 and order["gifts"] == 1 and not order["accepted"] and not nb.def(id)["sells"].has(order["lines"][0]["good"]), "%s: one good it does not sell, one gift, not accepted (%s)" % [id, str(order)])
	check(orders.steps(orders.open["timberhold"]["lines"][0]["good"]) <= orders.steps("medicine"), "the first order is one of the nearest goods to make")
	var before: Dictionary = orders.open.duplicate(true)
	sim.village_orders.on_day()
	check(orders.open == before, "a new day changes no open order")
	var twin := make()
	for v in ["ashforge", "greenrow", "timberhold"]:
		visit(twin, v)
	check(twin.village_orders.open == before, "the same seed and town give the same orders")
	# Accept, pause, swap.
	check(orders.missing(before["greenrow"]["lines"][0]["good"]) == 0, "an order nobody accepted asks nothing of the town")
	check(sim.apply({"cmd": "order", "action": "accept", "id": "greenrow", "on": true})["ok"] and orders.missing(before["greenrow"]["lines"][0]["good"]) > 0, "Accept makes the town work for it")
	check(sim.apply({"cmd": "order", "action": "accept", "id": "greenrow", "on": false})["ok"] and not orders.accepted("greenrow"), "and it can be paused")
	var good: String = before["greenrow"]["lines"][0]["good"]
	orders.deliver("greenrow", good, 2)
	var worth: int = 2 * int(nb.goods_value[good])
	check(sim.apply({"cmd": "order", "action": "swap", "id": "greenrow"})["ok"] and orders.open["greenrow"]["credit"] == worth and orders.open["greenrow"]["lines"][0]["good"] != good, "another order asks for something else and keeps what was brought (%s)" % str(orders.open["greenrow"]))
	var r: Dictionary = sim.apply({"cmd": "order", "action": "swap", "id": "greenrow"})
	check(not r["ok"] and r["reason"] == "Another one in 3 days.", "then it takes a few days (%s)" % r["reason"])
	check(not sim.apply({"cmd": "order", "action": "pick", "id": "greenrow"})["ok"], "without the skill there is one order only")
	# Skills: two offers to choose from, another order any day, one more gift.
	sim.skills._owned = {"t_pick": true, "t_gift": true}
	check(orders.swap_in("greenrow") == 1, "Two offers: another one tomorrow already")
	orders.swap_day.erase("greenrow")
	check(orders.swap("greenrow")["ok"] and orders.open["greenrow"]["gifts"] == 2, "Good friends: one more gift")
	var first: Dictionary = orders.open["greenrow"].duplicate(true)
	check(first.has("alt") and first["alt"]["lines"][0]["good"] != first["lines"][0]["good"], "the second offer wants another good (%s)" % str(first))
	check(sim.apply({"cmd": "order", "action": "pick", "id": "greenrow"})["ok"] and orders.open["greenrow"]["lines"] == first["alt"]["lines"] and orders.open["greenrow"]["alt"]["lines"] == first["lines"], "a tap takes the other one")
	orders.accept("greenrow", true)
	check(not orders.view("greenrow").is_empty() and orders.view("greenrow")["alt"].is_empty(), "Accept keeps the chosen one only")
	sim.skills._owned = {}
	# Friendship makes orders bigger, with a second good.
	orders.open.clear()
	nb.friendship["greenrow"] = 500
	orders.offer("greenrow")
	check(orders.open["greenrow"]["gifts"] == 3 and orders.open["greenrow"]["lines"].size() == 2, "a Trusted village wants two goods and gives three gifts (%s)" % str(orders.open["greenrow"]))
	# The lumber cart never makes a big bag smaller.
	nb.friendship["timberhold"] = 150
	var cart := {"stops": [{"village": "", "load": [], "unload": []}, {"village": "timberhold", "load": [], "unload": []}, {"village": "", "load": [], "unload": []}]}
	check(nb.trader_pack(cart, 24) >= 24, "a bag of 24 stays 24 with the lumber cart (%d)" % nb.trader_pack(cart, 24))

func _order_pay() -> void:
	var sim := make()
	var orders = sim.village_orders
	orders.gifts = {"acorn": 2, "ember": 3}
	check(orders.can_pay({}) and orders.can_pay({"any": 5}) and not orders.can_pay({"any": 6}) and not orders.can_pay({"acorn": 3}) and not orders.can_pay({"ember": 3, "any": 3}), "gifts pay for what is there")
	check(not orders.pay({"acorn": 2, "ember": 4}) and orders.gifts == {"acorn": 2, "ember": 3}, "all or nothing")
	check(orders.pay({"any": 2}) and orders.gifts == {"acorn": 1, "ember": 2}, "any kind: the one there is most of first (%s)" % str(orders.gifts))

func _order_trip() -> void:
	var sim := make()
	visit(sim, "greenrow")
	build_post(sim)
	Build.stand_by(sim, [1, 2])
	give_order(sim, "greenrow", "planks", 16)
	var orders = sim.village_orders
	# Demand: the auto limit rises by what is missing, also when the town already uses a lot.
	sim.neighbors.coins = 0
	orders.open["greenrow"]["accepted"] = false
	var quiet: int = sim.job_board.effective_limit("planks")
	orders.open["greenrow"]["accepted"] = true
	check(sim.job_board.effective_limit("planks") == quiet + 16 and sim.job_board.is_auto("planks"), "the auto limit makes room for the order (%d -> %d)" % [quiet, sim.job_board.effective_limit("planks")])
	var used := {}
	for g in sim.inventory.KINDS:
		used[g] = 0
	used["planks"] = 40
	var busy := make()
	visit(busy, "greenrow")
	busy.facts.days = [{"made": used.duplicate(), "used": used.duplicate()}]
	var plain: int = busy.job_board.effective_limit("planks")
	give_order(busy, "greenrow", "planks", 16)
	check(busy.job_board.effective_limit("planks") == plain + 16, "also with high measured use (%d -> %d)" % [plain, busy.job_board.effective_limit("planks")])
	# With none in the town the row says what to build; with some it offers to bring them.
	check(orders.view("greenrow")["status"]["kind"] == "build", "no planks and no Sawmill: build one (%s)" % str(orders.view("greenrow")["status"]))
	var lent: int = sim.inventory.receive_worker("planks", 1)
	# One tap makes a Trader and a route for orders; the goods are walked there in loads.
	check(orders.view("greenrow")["status"]["kind"] == "make_trader", "the card offers a Trader (%s)" % str(orders.view("greenrow")["status"]))
	sim.inventory.transact({"planks": lent}, {})
	var r: Dictionary = sim.apply({"cmd": "order", "action": "route", "id": "greenrow", "trader": 0})
	check(r["ok"] and sim.neighbors.is_order_route(sim.neighbors.route_of(0)), "the order route is made (%s)" % r["reason"])
	check(orders.view("greenrow")["status"]["kind"] in ["build", "making"], "then the card tells what the goods wait for (%s)" % str(orders.view("greenrow")["status"]))
	check(not sim.apply({"cmd": "jobs", "action": "route_save", "stops": sim.neighbors.route_of(0)["stops"], "trader": -1})["ok"], "an ordinary trade still needs a good")
	check(sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 4})["ok"] and orders.view("greenrow")["status"]["kind"] == "limit", "a low limit of the player's own is named, not changed")
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": -1})
	for i in range(40):
		sim.step()
	check(sim.workers[0].cargo == 0 and "goods for the order" in sim.job_board.trade_status(sim.workers[0]), "without planks he waits at home (%s)" % sim.job_board.trade_status(sim.workers[0]))
	var spare0: int = orders.spare("planks")
	var stock0: int = sim.inventory.stock_of("planks")
	sim.inventory.receive_worker("planks", 16 + int(sim.inventory.reserves["planks"]) + int(sim.job_board.pending_need().get("planks", 0)))
	var total: int = sim.inventory.stock_of("planks")
	var pay: int = orders.unit_pay("greenrow", "planks")
	var on_way := false
	var village0: int = sim.neighbors.places["greenrow"]["stock"]["planks"]
	for i in range(14000):
		sim.step()
		if not orders.open.has("greenrow") or orders.open["greenrow"]["lines"][0]["good"] != "planks":
			break
		var have: int = sim.inventory.stock_of("planks") + int(orders.open["greenrow"]["lines"][0]["done"])
		for w in sim.workers:
			have += w.cargo if w.cargo_kind == "planks" else 0
		if have != total:
			check(false, "planks add up on the way (%d of %d)" % [have, total])
			break
		if not on_way and orders.view("greenrow")["status"]["kind"] == "on_way":
			on_way = true
	check(on_way, "the card shows the load on its way")
	check(orders.gifts == {"sunflower": 1} and orders.finished == {"greenrow": 1}, "the last unit brings the gift (%s, spare was %d of %d)" % [str(orders.gifts), spare0, stock0])
	check(sim.neighbors.coins == 16 * pay and sim.inventory.stock_of("planks") == total - 16, "16 planks paid %d coins each, and only those 16 left the town (%d coins, %d of %d left)" % [pay, sim.neighbors.coins, sim.inventory.stock_of("planks"), total])
	check(sim.neighbors.places["greenrow"]["stock"]["planks"] <= village0 and sim.neighbors.friend_points("greenrow") == 48, "their stall stock and price stay out of it; friendship comes at the end (%d)" % sim.neighbors.friend_points("greenrow"))

## The whole way without a hand: an accepted order, one Sawmill, one Maker, one Trader.
func _order_made() -> void:
	var sim := make()
	visit(sim, "greenrow")
	build_post(sim)
	var placed := false
	sim.inventory.receive_worker("wood", 200)
	sim.inventory.receive_worker("scrap", 60)
	for x in range(6, 18):
		for y in range(6, 18):
			if not placed and sim.settlement.preview("sawmill", Vector2i(x, y), false, [])["ok"]:
				placed = sim.settlement.place("sawmill", Vector2i(x, y), false, [])
	sim.sync_stations()
	give_order(sim, "greenrow", "planks", 16)
	sim.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "maker", "quantity": 1})
	sim.apply({"cmd": "faction", "action": "assign", "id": 2, "value": "hauler", "quantity": 1})
	sim.apply({"cmd": "order", "action": "route", "id": "greenrow", "trader": 0})
	var wood := func() -> void:
		var low: int = 60 - sim.inventory.stock_of("wood")
		if low > 0:
			sim.inventory.receive_worker("wood", low)
	var days := 0
	while days < 12 and not sim.village_orders.finished.has("greenrow"):
		wood.call()
		for i in range(sim.clock.ticks_per_day):
			sim.step()
		days += 1
	check(placed and sim.village_orders.finished.get("greenrow", 0) == 1 and sim.job_board.is_auto("planks"), "the town makes and brings 16 planks by itself, with the auto limit untouched (%d days)" % days)

func _order_hero() -> void:
	var sim := make()
	visit(sim, "greenrow")
	give_order(sim, "greenrow", "planks", 16)
	var orders = sim.village_orders
	sim.neighbors.coins = 0
	sim.inventory.receive_worker("planks", 30)
	var total: int = sim.inventory.stock_of("planks")
	sim.hero.teleport(Vector3(0, sim.hero.position.y, 4))
	var r: Dictionary = sim.apply({"cmd": "hero", "action": "fetch_order"})
	var carried: int = sim.inventory.cargo_snapshot()["planks"]
	check(r["ok"] and carried > 0 and carried <= 16 and sim.inventory.stock_of("planks") == total - carried, "the hero takes the ordered goods (%d: %s)" % [carried, r["reason"]])
	check(not sim.apply({"cmd": "order", "action": "give", "id": "greenrow"})["ok"], "he can only give them at the village")
	sim.hero.teleport(sim.neighbors.post("greenrow") + Vector3.UP * sim.hero.position.y)
	check(sim.neighbors.stall_snapshot()["order"]["can_give"], "the stall offers Give")
	# A part is fine and pays at once.
	var kept: int = sim.inventory.remove_cargo("planks", carried - 5)
	r = sim.apply({"cmd": "order", "action": "give", "id": "greenrow"})
	check(r["ok"] and orders.left("greenrow", "planks") == 11 and sim.neighbors.coins == 5 * orders.unit_pay("greenrow", "planks") and sim.hero_fetch.is_empty(), "5 planks are paid at once, 11 are left (%s)" % r["reason"])
	r = sim.apply({"cmd": "order", "action": "give", "id": "greenrow"})
	check(not r["ok"] and r["reason"] == "You carry none of it.", "nothing more to give (%s)" % r["reason"])
	sim.inventory.cargo_capacity = 40
	sim.inventory.accept_cargo({"planks": 14})
	sim.drain_events()
	r = sim.apply({"cmd": "order", "action": "give", "id": "greenrow"})
	check(r["ok"] and not orders.open.has("greenrow") and sim.inventory.cargo_snapshot()["planks"] == 3, "the order takes the last 11 of 14 planks (%d were put aside)" % kept)
	check(sim.drain_events().filter(func(e): return e.get("type") == "order_done").size() == 1, "and is finished once")
	sim.village_orders.on_day()
	check(orders.open.has("greenrow"), "the next one comes at dawn")

## Orders that got stuck (review, 2026-12-22).
func _order_stuck() -> void:
	var sim := make()
	visit(sim, "greenrow")
	build_post(sim)
	Build.stand_by(sim, [2])
	give_order(sim, "greenrow", "planks", 8)
	var orders = sim.village_orders
	check(orders.view("greenrow")["status"]["kind"] == "build", "with no planks and no Sawmill the row says what to build (%s)" % str(orders.view("greenrow")["status"]))
	sim.inventory.receive_worker("planks", 40)
	trader(sim, 0)
	sim.apply({"cmd": "order", "action": "route", "id": "greenrow", "trader": 0})
	for i in 600:
		if str(sim.workers[0].trade_leg.get("phase", "")) == "load_home":
			break
		sim.step()
	check(orders.on_way("greenrow", "planks") > 0, "a Trader walks to the store for the order")
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "hauler", "quantity": 1})
	check(orders.on_way("greenrow", "planks") == 0, "with another job his trip is over")
	var status: Dictionary = orders.view("greenrow")["status"]
	check(status["kind"] in ["send", "make_trader"], "the row offers the next Trader (%s)" % str(status))
	trader(sim, 1)
	var again: Dictionary = sim.apply({"cmd": "order", "action": "route", "id": "greenrow", "trader": 1})
	check(again["ok"] and sim.neighbors.routes.size() == 1, "who takes over the same route (%s)" % again["reason"])
	for i in 6000:
		if int(orders.finished.get("greenrow", 0)) > 0:
			break
		sim.step()
	check(int(orders.finished.get("greenrow", 0)) == 1, "and finishes the order")

func _order_save() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://r1m4-orders.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	var sim = world.sim
	visit(sim, "greenrow")
	visit(sim, "timberhold")
	build_post(sim)
	give_order(sim, "greenrow", "planks", 16)
	sim.village_orders.open["timberhold"]["alt"] = {"lines": [{"good": "bread", "need": 13, "done": 0}], "gifts": 1}
	sim.village_orders.gifts = {"acorn": 2}
	sim.apply({"cmd": "order", "action": "route", "id": "greenrow", "trader": 0})
	sim.inventory.receive_worker("planks", 30)
	for i in range(3000):
		sim.step()
		if sim.workers[0].cargo > 0 and str(sim.workers[0].trade_leg.get("phase", "")) == "village":
			break
	check(sim.workers[0].cargo > 0 and sim.village_orders.in_hand("greenrow", "planks") > 0, "fixture: a Trader is on the way with a load")
	var data: Dictionary = Save.capture(world)
	var staged: Dictionary = Save.decode(data.duplicate(true), world.config)
	check(not staged.is_empty() and data.has("village_orders"), "a game with orders on their way saves and loads")
	var back := make()
	back.neighbors.restore(data["neighbors"])
	back.village_orders.restore(data["village_orders"])
	check(back.village_orders.snapshot() == sim.village_orders.snapshot() and str(back.village_orders.snapshot()) == str(sim.village_orders.snapshot()) and back.neighbors.routes == sim.neighbors.routes, "orders, both offers, gifts and the order route come back the same")
	# The real thing: load the game, twice the same, no plank lost, and the order gets done.
	var planks := func() -> int:
		return int(goods_total(world.sim)["planks"])
	var had: int = planks.call()
	var was: String = str(sim.village_orders.snapshot())
	check(world.save_checkpoint(world.save_path) and world.load_checkpoint(world.save_path), "saving and loading in the middle of a trip works")
	var digest: int = world.sim.state_digest()
	check(str(world.sim.village_orders.snapshot()) == was and planks.call() == had, "with the same orders and all %d planks" % had)
	check(world.load_checkpoint(world.save_path) and world.sim.state_digest() == digest, "loading it again gives the same town")
	for i in range(9000):
		world.sim.step()
		if world.sim.village_orders.finished.has("greenrow"):
			break
	check(world.sim.village_orders.finished.get("greenrow", 0) == 1, "the loaded town brings the order to its end")
	var old := data.duplicate(true)
	old.erase("village_orders")
	old["neighbors"]["requests"] = {"greenrow": {"good": "planks", "qty": 10}}
	old["neighbors"]["request_n"] = {"greenrow": 3}
	check(not Save.decode(old, world.config).is_empty(), "a save from before the orders loads; its small requests are ignored")
	for bad in [{"open": {"ghost": data["village_orders"]["open"]["greenrow"]}}, {"gifts": {"gold": 1}}, {"gifts": {"acorn": -1}}, {"other": {}}, {"open": {"greenrow": {"lines": [{"good": "planks", "need": 5, "done": 5}], "accepted": true, "gifts": 1, "credit": 0}}}]:
		var broken := data.duplicate(true)
		broken["village_orders"] = bad
		check(Save.decode(broken, world.config).is_empty(), "a broken order record is refused (%s)" % str(bad).left(60))
	Save.clear(world.save_path)
	world.queue_free()

func _hint() -> void:
	var sim := make()
	var nb = sim.neighbors
	var target: String = nb.hint_target()
	var hq := Vector3(0, 0, 4)
	var best := ""
	var best_d := 1e9
	for id in nb.order:
		var d: float = (nb.post(id) - hq).length()
		if d < best_d:
			best_d = d
			best = id
	check(target == best and target != "", "the hint points at the nearest unopened village (%s)" % target)
	var text: String = nb.hint_text(target)
	var dir: String = nb.hint_direction(target)
	check(dir in ["north", "east", "south", "west"] and text.begins_with("I came from the %s." % dir) and nb.def(target)["trait"].to_lower() in text.to_lower(), "the hint names a direction and who lives there (%s)" % text)
	visit(sim, target)
	var next: String = nb.hint_target()
	check(next != target and (next == "" or not nb.opened(next)), "an opened village is no longer hinted (%s)" % next)
	# The wanderer event carries the hint only before the first village is opened.
	var fresh := make()
	var h: Dictionary = fresh.neighbors.wanderer_hint()
	check(not h.is_empty() and h["id"] == fresh.neighbors.hint_target() and fresh.neighbors.hinted, "the first wanderer brings a hint")
	check(fresh.neighbors.wanderer_hint().is_empty(), "later wanderers do not repeat it")
	var late := make()
	visit(late, late.neighbors.order[0])
	check(late.neighbors.wanderer_hint().is_empty() and not late.neighbors.hint_active(), "no hint once a village is open")
	check(fresh.neighbors.hint_active(), "the arrow stays on until a village is opened")
	visit(fresh, h["id"])
	check(not fresh.neighbors.hint_active(), "and goes away once one is")

func _value_tune() -> void:
	var sim := make()
	sim.inventory.receive_worker("wood", 60)
	sim.inventory.receive_worker("planks", 60)
	var cell := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if cell.x < 0 and sim.settlement.preview("house", Vector2i(x, y), false, [])["ok"]:
				cell = Vector2i(x, y)
	check(cell.x >= 0 and sim.settlement.place("house", cell, false, []), "fixture: a house")
	var id: String = "house_%d_%d" % [cell.x, cell.y]
	sim.housing.building_of(id)["level"] = 2
	sim.debug_admit_survivor()
	sim.housing.assign_beds()
	var h = sim.housing
	var b: Dictionary = h.building_of(id)
	for good in h.daily_need(b):
		h.accept(id, good, h.buffer_cap(b, good))
	var tools0: int = h.supply_count(id, "tools")
	var food0: int = h.supply_count(id, "food")
	h.on_day(1)
	check(h.supply_count(id, "tools") == tools0 and h.supply_count(id, "medicine") == h.buffer_cap(b, "medicine") and h.supply_count(id, "food") == food0 - 4, "on an odd day an L2 house uses food and water but not tools or medicine")
	h.on_day(2)
	check(h.supply_count(id, "tools") == tools0 - 1 and h.supply_count(id, "medicine") == h.buffer_cap(b, "medicine") - 1, "every second day it uses one tools and one medicine")
	# Old saves: a village stock row without the newly wanted good loads and gets its target.
	var snap: Dictionary = sim.neighbors.snapshot()
	snap["places"]["ashforge"]["stock"].erase("medicine")
	snap["places"]["timberhold"]["stock"].erase("components")
	check(Neighbors.valid_data(snap, sim.neighbors.data), "a save from before Ashforge wanted medicine is still valid")
	var back := make()
	check(back.neighbors.restore(snap) and back.neighbors.places["ashforge"]["stock"]["medicine"] == 6 and back.neighbors.places["timberhold"]["stock"]["components"] == 5, "its stock fills to the target on load")
	snap["places"]["ashforge"]["stock"]["gold"] = 1
	check(not Neighbors.valid_data(snap, sim.neighbors.data), "a stock row with an unknown good is still rejected")

func _draft() -> void:
	var sim := make()
	for v in ["ashforge", "greenrow"]:
		visit(sim, v)
	var kinds = sim.inventory.KINDS
	var d = Draft.fresh(sim.neighbors, kinds)
	check(d.villages.size() == 1 and d.slots.size() == 1, "a fresh draft starts on the first opened village")
	d.home_good = "scrap"
	d.slots[0]["sell"] = "scrap"
	var r: Dictionary = d.to_route()
	check(r["stops"].size() == 3 and r["stops"][0]["load"][0]["good"] == "scrap" and r["stops"][1]["unload"][0]["good"] == "scrap", "to_route builds home, village, home with the picks")
	d.set_village(0, "greenrow", sim.neighbors, kinds)
	check(d.slots[0]["sell"] == "" and d.home_good == "", "changing the village drops picks it does not take")
	check(Draft.cycle(["", "a", "b"], "b") == "" and Draft.cycle(["", "a", "b"], "", -1) == "b", "pickers wrap in both directions")
	r["id"] = 1
	r["trader_id"] = -1
	var back = Draft.from_route(r)
	check(back.villages == ["ashforge"] and back.home_good == "scrap", "a saved route reopens as a draft")

func _cards_and_line() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://r1m4-ui.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	await process_frame
	var sim: SimWorld = world.sim
	for v in ["ashforge", "greenrow"]:
		visit(sim, v)
	build_post(sim)
	for b in sim.settlement.buildings:
		if b["kind"] == "trading_post":
			b["level"] = 2
	trader(sim, 0)
	world.management_open = true
	world.hud.management_tab = "routes"
	world._update_hud()
	var panel = world.routes_panel
	(panel.panel.find_child("NewTrade", true, false) as Button).pressed.emit()
	world._update_hud()
	var pick := func(caption: String) -> void:
		(panel.editor_box.find_child(caption, true, false) as Button).pressed.emit()
		world._update_hud()
	# The sim still refuses an empty trade, with its reason on the sheet.
	panel._save()
	check(panel.message.visible and panel.message.text == "Choose something to load." and sim.neighbors.routes.is_empty(), "an invalid draft shows the sim's reason line (%s)" % panel.message.text)
	check(panel.draft != null, "and the editor stays open")
	# Build a two-village trade with taps.
	pick.call("More")
	check(panel.editor_box.find_child("Second", true, false) != null, "level 2 offers a second village under More")
	(panel.editor_box.find_child("Second", true, false).get_child(0) as Button).pressed.emit()
	world._update_hud()
	check(panel.draft.villages.size() == 2, "one tap adds it")
	pick.call("Sell_scrap")
	check(panel.draft.home_good == "scrap" and str(panel.draft.slots[0]["sell"]) == "scrap", "picking what to sell also loads it at home")
	pick.call("Sell_scrap")
	check(str(panel.draft.slots[0]["sell"]) == "" and not panel.draft.trades_something(), "a second tap takes it back")
	pick.call("Sell_scrap")
	check((panel.footer.find_child("Save", true, false) as Button).is_visible_in_tree(), "Start trading is always on the screen")
	(panel.footer.find_child("Save", true, false) as Button).pressed.emit()
	var route: Dictionary = sim.neighbors.route_of(0)
	check(not route.is_empty() and route["stops"].size() == 4, "the sim received the two-stop route (%s)" % str(route.get("stops", []).size()))
	world._update_hud()
	check(panel.draft == null and panel.panel.find_children("Trade_*", "", true, false).size() == 1, "the card list shows it and the editor closes")
	var card: Node = panel.routes_box.get_child(0)
	var said := ""
	for l in card.find_children("*", "Label", true, false):
		said += (l as Label).text + " "
	check(card.find_child("Sells_scrap", true, false) != null and said.contains("Ashforge") and card.find_child("Net", true, false) != null, "the card shows what goes where and the coins a trip (%s)" % said)
	# M4-06: the route line shows while the Trade sheet is open and follows the path around a nest.
	check(world.route_line.visible and world.route_line.dot_positions.size() > 4, "the route line shows while the Trade sheet is open (%d dots)" % world.route_line.dot_positions.size())
	var wps := RouteLine.waypoints(sim, route)
	var straight := 0.0
	for i in range(wps.size() - 1):
		straight += wps[i].distance_to(wps[i + 1])
	var plain := RouteLine.path_points(sim, route)
	var mid: Vector3 = plain[plain.size() / 3]
	var plain_inside := 0
	for p in plain:
		if Vector2(p.x - mid.x, p.z - mid.z).length() < 4.0:
			plain_inside += 1
	sim.settlement.set_calm_nest_rings([Vector2(mid.x, mid.z)] as Array[Vector2], 4.0)
	var bent := RouteLine.path_points(sim, route)
	var inside := 0
	for p in bent:
		if Vector2(p.x - mid.x, p.z - mid.z).length() < 4.0:
			inside += 1
	var length := 0.0
	for i in range(bent.size() - 1):
		length += bent[i].distance_to(bent[i + 1])
	check(plain_inside > 0 and inside == 0 and bent != plain and length > straight, "line points follow the real path around a nest, not a straight line (%d points vs %d, %.0f m vs %.0f m straight)" % [bent.size(), plain.size(), length, straight])
	world.management_open = false
	world.selection = {}
	world._update_hud()
	check(not world.route_line.visible, "with the sheet closed and no Trader selected there is no line")
	world.selection = {"type": "worker", "id": 0}
	world._update_hud()
	check(world.route_line.visible, "selecting the Trader shows the line")
	world.overview.active = true
	world._update_hud()
	check(world.route_line.visible and world.route_line.dot_positions.size() > 0, "and it still shows in the overview camera")
	world.overview.active = false
	# Tapping a card selects its Trader.
	world.selection = {}
	world.management_open = true
	world.hud.management_tab = "routes"
	world._update_hud()
	panel.show_trader.emit(0)
	check(world.selection.get("type") == "worker" and int(world.selection["id"]) == 0, "tapping a route card selects its Trader in the world")
	# The stall shows the order with a Give button, and the hint arrow draws without error.
	# Stage 2: the stall is the Trade sheet's stall section.
	give_order(sim, "greenrow", "planks", 16)
	sim.hero.teleport(sim.neighbors.post("greenrow") + Vector3.UP * sim.hero.position.y)
	world.routes_panel.stall_view.refresh(sim.neighbors.stall_snapshot())
	var give: Button = find_button(world.routes_panel.stall_view, "Give")
	check(give != null and give.disabled, "the stall shows the order with a disabled Give until the goods are carried")
	sim.hero.teleport(Vector3(0, sim.hero.position.y, 4))
	sim.neighbors.hinted = true
	sim.neighbors._opened.clear()
	# Stage 2: the Map (overview + map layer) marks the hinted village with ? and draws without error.
	world.set_overview(true)
	world._update_hud()
	await process_frame
	check(sim.neighbors.hint_active() and world.map_layer.visible, "the hint stays active with no village opened (the Map redraws with its ?)")
	world.set_overview(false)
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

func _old_save() -> void:
	var cfg := Config.load_data()
	var world := MAIN.instantiate() as World
	world.save_path = "user://r1m4-test.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	visit(world.sim, "greenrow")
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "trader", "quantity": 1})
	world.sim.neighbors.routes = [Neighbors.route_from_rule({"trade": "greenrow", "sell": "planks", "sell_above": 8, "buy": "food", "buy_below": 12}, 0, 8)]
	world.sim.neighbors.routes[0]["id"] = 1
	world.sim.neighbors.next_route_id = 2
	var snap: Dictionary = Save.capture(world)
	check(snap["schema"] == Save.VERSION and snap["neighbors"]["routes"].size() == 1, "a current save keeps the route object")
	world.sim.neighbors.friendship = {"greenrow": 210}
	snap = Save.capture(world)
	var kept: Dictionary = Save.decode(snap.duplicate(true), world.config)
	check(not kept.is_empty() and kept["data"]["neighbors"]["friendship"].get("greenrow", 0) == 210, "save and load keep the friendship points")
	var no_friends := snap.duplicate(true)
	no_friends["schema"] = 22
	no_friends["neighbors"].erase("friendship")
	check(not Save.decode(no_friends, world.config).is_empty(), "an older save without friendship loads with none")
	var v24 := snap.duplicate(true)
	v24["schema"] = 24
	v24["neighbors"].erase("hinted")
	check(not Save.decode(v24, world.config).is_empty(), "a schema-24 save without the hint flag loads")
	world.sim.neighbors.friendship = {"greenrow": 210}
	world.sim.neighbors.hinted = true
	var hinted: Dictionary = Save.decode(Save.capture(world), world.config)
	check(not hinted.is_empty() and hinted["data"]["neighbors"]["hinted"], "the hint flag survives save and load")
	world.sim.neighbors.hinted = false
	var bad_friends := snap.duplicate(true)
	bad_friends["neighbors"]["friendship"] = {"ghost": 5}
	check(Save.decode(bad_friends, world.config).is_empty(), "friendship for an unknown village is rejected")
	var back: Dictionary = Save.decode(snap.duplicate(true), world.config)
	check(not back.is_empty() and back["data"]["neighbors"]["routes"][0]["stops"][1]["village"] == "greenrow", "and loads it")
	var old := snap.duplicate(true)
	old["schema"] = 21
	old["neighbors"].erase("routes")
	old["neighbors"].erase("next_route")
	old["workers"][0]["requested"] = "hauler"
	old["workers"][0]["role"] = "hauler"
	old["faction"]["assignments"][0] = "hauler"
	old["workers"][0]["route_def"] = {"trade": "greenrow", "sell": "planks", "sell_above": 8, "buy": "food", "buy_below": 12}
	var moved: Dictionary = Save.decode(old, world.config)
	var routes: Array = [] if moved.is_empty() else moved["data"]["neighbors"]["routes"]
	check(not moved.is_empty() and routes.size() == 1 and routes[0]["trader_id"] == 0, "an old save with a Hauler route loads as a Trader route")
	check(not moved.is_empty() and moved["data"]["workers"][0]["requested"] == "trader" and moved["data"]["faction"]["assignments"][0] == "trader" and moved["data"]["workers"][0]["route_def"].is_empty(), "and that worker is now a Trader without a Hauler rule")
	if not routes.is_empty():
		check(routes[0]["stops"][0]["load"][0]["good"] == "planks" and routes[0]["stops"][0]["load"][0]["floor"] == 8 and routes[0]["stops"][1]["load"][0]["until"] == 12, "with the sell line and the buy line kept")
	# A Trader mid-route is saved at home with the load put away: progress is runtime only.
	world.recruits[0].sim.state = "to_stop"
	world.recruits[0].sim.cargo = 3
	world.recruits[0].sim.cargo_kind = "planks"
	var mid: Dictionary = Save.capture(world)
	check(mid["workers"][0]["state"] == "returning" and mid["workers"][0]["job"].is_empty() and mid["workers"][0]["route"].is_empty() and not Save.decode(mid.duplicate(true), world.config).is_empty(), "a Trader mid-route saves as returning home and loads")
	world.recruits[0].sim.state = "waiting"
	world.recruits[0].sim.cargo = 0
	var bad := snap.duplicate(true)
	bad["neighbors"]["routes"][0]["stops"][1]["load"][0]["good"] = "components"
	check(Save.decode(bad, world.config).is_empty(), "a route buying what the village does not sell is rejected")
	bad = snap.duplicate(true)
	bad["neighbors"]["routes"][0]["trader_id"] = 7
	bad["neighbors"]["routes"].append(bad["neighbors"]["routes"][0].duplicate(true))
	check(Save.decode(bad, world.config).is_empty(), "two routes with one id/Trader are rejected")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
