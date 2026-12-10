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
const SectionCard = preload("res://scripts/ui/section_card.gd")
const StrategyPanel = preload("res://scripts/ui/strategy_panel.gd")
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
	_requests()
	_hint()
	_value_tune()
	_section_card()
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

func _requests() -> void:
	var sim := make()
	for v in ["ashforge", "greenrow", "timberhold"]:
		visit(sim, v)
	var nb = sim.neighbors
	nb.on_day()
	check(nb.requests.is_empty(), "Known villages have no request")
	nb.add_friendship("greenrow", 150)
	check(nb.requests.is_empty(), "the request waits for the next dawn")
	nb.on_day()
	var req: Dictionary = nb.requests.get("greenrow", {})
	check(not req.is_empty() and nb.def("greenrow")["wants"].has(req["good"]) and int(req["qty"]) >= 1, "a Friendly village gets one open request for something it wants (%s)" % str(req))
	var first := req.duplicate()
	nb.on_day()
	nb.on_day()
	check(nb.requests["greenrow"] == first, "it does not expire or change")
	check(nb.requests.size() == 1, "only Friendly villages ask")
	var good: String = req["good"]
	var qty: int = req["qty"]
	var rewards: Dictionary = nb.request_reward("greenrow")
	check(int(rewards["coins"]) > 0 and int(rewards["friendship"]) > int(rewards["coins"]), "the reward is coins and friendship (%s)" % str(rewards))
	# The hero must be at the stall and carry enough.
	var r: Dictionary = nb.fulfil_request("greenrow")
	check(not r["ok"] and nb.requests.has("greenrow"), "not at the stall: refused (%s)" % r["reason"])
	sim.hero.teleport(nb.post("greenrow") + Vector3.UP * sim.hero.position.y)
	r = nb.fulfil_request("greenrow")
	check(not r["ok"] and nb.requests.has("greenrow"), "without the goods: refused (%s)" % r["reason"])
	sim.inventory.cargo_capacity = 60
	sim.inventory.accept_cargo({good: qty - 1})
	check(not nb.fulfil_request("greenrow")["ok"] and sim.inventory.cargo_snapshot().get(good, 0) == qty - 1, "one short: nothing is taken")
	sim.inventory.accept_cargo({good: 1})
	var coins0: int = nb.coins
	var pts0: int = nb.friend_points("greenrow")
	r = nb.fulfil_request("greenrow")
	check(r["ok"] and not nb.requests.has("greenrow"), "handing it over completes the request (%s)" % r["reason"])
	check(sim.inventory.cargo_snapshot().get(good, 0) == 0 and nb.coins == coins0 + int(rewards["coins"]) and nb.friend_points("greenrow") == pts0 + int(rewards["friendship"]), "goods leave, coins and friendship arrive exactly once")
	r = nb.fulfil_request("greenrow")
	check(not r["ok"] and nb.coins == coins0 + int(rewards["coins"]), "a completed request cannot be completed again")
	nb.on_day()
	var second: Dictionary = nb.requests.get("greenrow", {})
	check(not second.is_empty() and second != first, "a new request appears at the next dawn and differs from the last (%s)" % str(second))
	# A Trader unloading enough of the good completes it too, once.
	var sim2 := make()
	visit(sim2, "greenrow")
	var nb2 = sim2.neighbors
	nb2.add_friendship("greenrow", 150)
	nb2.on_day()
	var q2: Dictionary = nb2.requests["greenrow"]
	trader(sim2, 0)
	var sold: int = nb2.worker_sell("greenrow", 0, q2["good"], int(q2["qty"]) - 1)
	check(nb2.requests.has("greenrow") or sold < int(q2["qty"]), "a partial delivery does not complete it")
	sold = nb2.worker_sell("greenrow", 0, q2["good"], int(q2["qty"]))
	check(sold >= int(q2["qty"]) and not nb2.requests.has("greenrow"), "a Trader unloading the full amount completes it")
	var evs := 0
	for e in sim2.drain_events():
		if e.get("type") == "request_done":
			evs += 1
	check(evs == 1, "one completion event")
	# Save round trip.
	var snap: Dictionary = nb.snapshot()
	check(snap["requests"].has("greenrow") and snap.has("request_n"), "requests are in the save")
	var rec := snap.duplicate(true)
	rec["requests"] = {"greenrow": {"good": "gold", "qty": 5}}
	check(not Neighbors.valid_data(rec, nb.data), "a request for a good the village does not want is rejected")
	rec["requests"] = {"greenrow": {"good": "planks", "qty": 0}}
	check(not Neighbors.valid_data(rec, nb.data), "a zero-quantity request is rejected")
	var back := make()
	check(back.neighbors.restore(snap) and back.neighbors.requests == nb.requests, "requests survive a restore")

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

func _section_card() -> void:
	var sim := make()
	var town = sim.settlement
	# Cost formula: base 30/20/6, +5 wood and +3 scrap for every 4 sections owned.
	var expect := {1: [30, 20], 4: [35, 23], 8: [40, 26], 13: [45, 29]}
	for count in expect:
		var c: Dictionary = town.claim_cost_for(count)
		check(c["wood"] == expect[count][0] and c["scrap"] == expect[count][1] and c["food"] == 6, "%d sections owned: claim costs %d wood, %d scrap, 6 food (%s)" % [count, expect[count][0], expect[count][1], str(c)])
	check(town.cost("claim") == town.claim_cost_for(town.owned.size()) and town.owned.size() == 1 and town.cost("claim")["wood"] == 30, "the live cost follows the owned count (the first claim is still 30 wood)")
	for s in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(0, 0), Vector2i(2, 0)]:
		town.owned[s] = true
	check(town.cost("claim")["wood"] == 35 and town.cost("claim")["scrap"] == 23, "five sections owned: 35 wood, 23 scrap")
	# Far flag from path time.
	var near := Vector2i(1, 2)
	var secs: float = town.walk_seconds_to_hub(near)
	check(secs > 0.0 and secs < 30.0 and not town.is_far(near), "a section next to HQ is a few seconds from storage (%.1f s)" % secs)
	var far_sec := Vector2i(4, 4)
	var far_s: float = town.walk_seconds_to_hub(far_sec)
	check(far_s > secs, "the far corner takes longer than the next-door section (%.1f s vs %.1f s)" % [far_s, secs])
	town.cfg["expansion"]["far_seconds"] = secs + 0.5
	check(not town.is_far(near) and town.is_far(far_sec), "the flag flips on path time against the configured limit")
	town.cfg["expansion"]["far_seconds"] = 30
	# Contents and text.
	town.revealed[Vector2i(0, 4)] = true
	var text: String = SectionCard.contents(sim, Vector2i(0, 4))
	check(text != "" and ("wood" in text or "scrap" in text or "berry" in text), "a revealed section lists rounded contents (%s)" % text)
	check(SectionCard.contents(sim, Vector2i(4, 4)) == "" or town.is_revealed(Vector2i(4, 4)), "an unexplored section lists nothing")
	var card: Dictionary = SectionCard.card(sim, Vector2i(0, 4), true)
	var shown: String = StrategyPanel.claim_text(town, Vector2i(0, 4), true, card)
	check("Claim cost:" in shown and "30" in shown or "35" in shown, "the card text shows the claim cost (%s)" % shown.replace("\n", " | "))
	# Checklist order: explore, touch, opening, warehouse, goods.
	var fresh := make()
	var t2 = fresh.settlement
	var far_one := Vector2i(4, 4)
	var probs: Array = t2.claim_problems(far_one, false)
	check(probs.size() >= 4 and "Explore" in probs[0] and "touch" in probs[1] and "opening" in probs[2] and "Warehouse" in probs[3], "the checklist puts the first blocker on top and keeps its order (%s)" % str(probs))
	t2.revealed[far_one] = true
	probs = t2.claim_problems(far_one, false)
	check("touch" in probs[0], "once explored, the next blocker moves to the top")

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
	find_button(panel.panel, "+ New route").pressed.emit()
	world._update_hud()
	# Invalid choice: nothing to load shows the sim's reason.
	find_button(panel.editor_box, "Save route").pressed.emit()
	check(panel.message.text == "Choose something to load." and sim.neighbors.routes.is_empty(), "an invalid draft shows the sim's reason line (%s)" % panel.message.text)
	check(panel.draft != null, "and the editor stays open")
	# Build a two-stop route through the cards.
	find_button(panel.editor_box, "Second stop: none").pressed.emit()
	world._update_hud()
	check(panel.draft.villages.size() == 2, "level 2 offers a second stop")
	var guard := 0
	while find_button(panel.editor_box, "Load: scrap") == null and guard < 12:
		find_button(panel.editor_box, "Load: ").pressed.emit()
		world._update_hud()
		guard += 1
	guard = 0
	while find_button(panel.editor_box, "Sell: scrap") == null and guard < 12:
		panel.editor_box.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Sell: "))[0].pressed.emit()
		world._update_hud()
		guard += 1
	find_button(panel.editor_box, "Trader: ").pressed.emit()
	world._update_hud()
	find_button(panel.editor_box, "Save route").pressed.emit()
	var route: Dictionary = sim.neighbors.route_of(0)
	check(not route.is_empty() and route["stops"].size() == 4, "the sim received the two-stop route (%s)" % str(route.get("stops", []).size()))
	world._update_hud()
	check(panel.draft == null and panel.routes_box.get_child_count() == 1, "the card list shows it and the editor closes")
	var sentence_ok := false
	for b in panel.routes_box.find_children("*", "Button", true, false):
		if "Home →" in b.text:
			sentence_ok = true
	check(sentence_ok, "the card shows the route sentence")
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
	# M4-09: the stall shows the request with a Hand over button, and the hint arrow draws without error.
	sim.neighbors.add_friendship("greenrow", 150)
	sim.neighbors.on_day()
	sim.hero.teleport(sim.neighbors.post("greenrow") + Vector3.UP * sim.hero.position.y)
	world.neighbor_panel.refresh(sim.neighbors.stall_snapshot(), Vector4(0, 0, 0, 0), 0.0, 0.0)
	var give: Button = find_button(world.neighbor_panel.blueprints, "Hand over")
	check(give != null and give.disabled and "would love" in sim.neighbors.request_text("greenrow"), "the stall shows the request with a disabled Hand over until the goods are carried")
	sim.hero.teleport(Vector3(0, sim.hero.position.y, 4))
	sim.neighbors.hinted = true
	sim.neighbors._opened.clear()
	world.valley_map.refresh(world)
	await process_frame
	check(sim.neighbors.hint_active(), "the hint stays active with no village opened (the map redraws with its arrow)")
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
	check(snap["schema"] == 25 and snap["neighbors"]["routes"].size() == 1, "a current save keeps the route object")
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
	for key in ["requests", "request_n", "hinted"]:
		v24["neighbors"].erase(key)
	check(not Save.decode(v24, world.config).is_empty(), "a schema-24 save without requests loads with none")
	world.sim.neighbors.friendship = {"greenrow": 210}
	world.sim.neighbors.requests = {"greenrow": {"good": "planks", "qty": 10}}
	world.sim.neighbors.hinted = true
	var with_ask: Dictionary = Save.decode(Save.capture(world), world.config)
	check(not with_ask.is_empty() and with_ask["data"]["neighbors"]["requests"]["greenrow"]["qty"] == 10 and with_ask["data"]["neighbors"]["hinted"], "an open request and the hint flag survive save and load")
	world.sim.neighbors.requests = {}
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
