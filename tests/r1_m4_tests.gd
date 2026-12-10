extends SceneTree
## R1 milestone M4 (valley and trade): trade routes as objects owned by the Trading post (M4-04), the route cards
## (M4-05). Sections are appended per card.
const Build = preload("res://tests/build_helper.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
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

func make(seed_value: int = 41) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.daynight.enabled = false
	sim.inventory.storage_capacity = 600
	return sim

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(4, 26):
		for y in range(4, 26):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func build_post(sim: SimWorld, level: int = 1) -> void:
	sim.inventory.receive_worker("wood", 30)
	sim.inventory.receive_worker("scrap", 20)
	var cell := spot(sim, "trading_post")
	sim.settlement.place("trading_post", cell, false, [])
	for b in sim.settlement.buildings:
		if b["kind"] == "trading_post":
			b["level"] = level

func visit(sim: SimWorld, id: String) -> void:
	var start := sim.hero.position
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	sim.hero.teleport(sim.neighbors.post(id) + Vector3.UP * start.y)
	sim.neighbors.visit_stall()
	sim.hero.teleport(start)

func stop(village: String, loads: Array, unloads: Array) -> Dictionary:
	return {"village": village, "load": loads, "unload": unloads}

func new_route(sim: SimWorld, stops: Array, trader: int = -1) -> Dictionary:
	return sim.apply({"cmd": "jobs", "action": "trade_route", "op": "new", "stops": stops, "trader": trader})

func goods_everywhere(sim: SimWorld, good: String) -> int:
	var total: int = int(sim.inventory.stock_snapshot()[good])
	for w in sim.workers:
		if w.cargo_kind == good:
			total += w.cargo
	for id in sim.neighbors.order:
		total += int(sim.neighbors.places[id]["stock"].get(good, 0))
	return total

func _run() -> void:
	_model()
	_one_stop()
	_two_stop()
	_trait()
	_readout_and_no_trader()
	await _old_save()
	_haulers_stay_home()
	await _route_cards()
	print("R1 M4 valley and trade: %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

func _model() -> void:
	var sim := make()
	var r := new_route(sim, [stop("ashforge", [], [{"good": "scrap", "keep": 10}])])
	check(not r["ok"] and "Find" in r["reason"], "a route needs a found village (%s)" % r["reason"])
	visit(sim, "ashforge")
	visit(sim, "timberhold")
	r = new_route(sim, [stop("ashforge", [], [{"good": "scrap", "keep": 10}])])
	check(not r["ok"] and "Trading post" in r["reason"], "and a Trading post (%s)" % r["reason"])
	build_post(sim, 1)
	check(sim.neighbors.trade_slots() == 2 and sim.neighbors.max_stops() == 1, "a level 1 Trading post holds 2 routes with 1 village stop")
	r = new_route(sim, [stop("ashforge", [], [{"good": "wood", "keep": 5}])])
	check(not r["ok"] and "does not buy" in r["reason"], "a stop can only unload what the village buys (%s)" % r["reason"])
	r = new_route(sim, [stop("ashforge", [{"good": "wood", "up_to": 5}], [])])
	check(not r["ok"] and "does not sell" in r["reason"], "and load what it sells (%s)" % r["reason"])
	r = new_route(sim, [stop("ashforge", [], [])])
	check(not r["ok"] and "sell or" in r["reason"], "a stop must do something (%s)" % r["reason"])
	r = new_route(sim, [stop("ashforge", [], [{"good": "scrap", "keep": 10}]), stop("timberhold", [], [{"good": "metal", "keep": 0}])])
	check(not r["ok"] and "1 village stop" in r["reason"], "a second stop needs a level 2 post (%s)" % r["reason"])
	r = new_route(sim, [stop("ashforge", [{"good": "metal", "up_to": 12}], [{"good": "scrap", "keep": 10}])])
	check(r["ok"] and sim.neighbors.routes.size() == 1, "a one-stop route is made")
	check(new_route(sim, [stop("ashforge", [], [{"good": "scrap", "keep": 30}])])["ok"], "a second route fits")
	r = new_route(sim, [stop("ashforge", [], [{"good": "scrap", "keep": 40}])])
	check(not r["ok"] and "in use" in r["reason"], "a third does not: slots are finite (%s)" % r["reason"])
	var route_id: int = sim.neighbors.route_ids()[0]
	r = sim.apply({"cmd": "jobs", "action": "trade_route", "op": "edit", "route": route_id, "stops": [stop("ashforge", [], [{"good": "scrap", "keep": 15}])]})
	check(r["ok"] and int(sim.neighbors.routes[route_id]["stops"][0]["unload"][0]["keep"]) == 15, "a route can be edited")
	r = sim.apply({"cmd": "jobs", "action": "trade_route", "op": "remove", "route": route_id})
	check(r["ok"] and sim.neighbors.routes.size() == 1 and new_route(sim, [stop("ashforge", [], [{"good": "scrap", "keep": 40}])])["ok"], "removing a route frees its slot")
	r = new_route(sim, [stop("ashforge", [], [{"good": "scrap", "keep": 99999}])])
	check(not r["ok"], "amounts are bounded")
	# A level 2 post: 4 routes, 2 stops, chained; a village appears once.
	var big := make()
	visit(big, "ashforge")
	visit(big, "timberhold")
	build_post(big, 2)
	check(big.neighbors.trade_slots() == 4 and big.neighbors.max_stops() == 2, "a level 2 Trading post holds 4 routes with up to 2 stops")
	r = new_route(big, [stop("ashforge", [], [{"good": "scrap", "keep": 10}]), stop("ashforge", [], [{"good": "scrap", "keep": 10}])])
	check(not r["ok"] and "once" in r["reason"], "a route visits each village once (%s)" % r["reason"])
	r = new_route(big, [stop("ashforge", [{"good": "metal", "up_to": 12}], [{"good": "scrap", "keep": 10}]), stop("timberhold", [], [{"good": "metal", "keep": 0}])])
	check(r["ok"], "a two-stop chain is made")

# One trader on a one-stop route: walks, sells, buys, comes home; goods and coins are conserved.
func _one_stop() -> void:
	var sim := make()
	visit(sim, "ashforge")
	build_post(sim, 1)
	sim.inventory.receive_worker("scrap", 60)
	Build.stand_by(sim, [1, 2])
	var metal_start: int = sim.inventory.stock_snapshot()["metal"]
	var r := new_route(sim, [stop("ashforge", [{"good": "metal", "up_to": metal_start + 3}], [{"good": "scrap", "keep": 20}])], 0)
	check(r["ok"] and sim.workers[0].requested_role == "trader" and int(sim.neighbors.route_of(0)["id"]) == int(r["route"]), "a route is made and a Trader put on it (the person becomes a Trader)")
	var scrap_start: int = sim.inventory.stock_snapshot()["scrap"]
	var coin_events := 0
	var net_sold := {"scrap": 0, "metal": 0}
	var w = sim.workers[0]
	var post: Vector3 = sim.neighbors.post("ashforge")
	var closest := INF
	var coins_start: int = sim.neighbors.coins
	for i in range(9000):
		sim.step()
		closest = minf(closest, Rules.planar_delta(w.position, post).length())
		for e in sim.drain_events():
			if e.get("type") == "neighbor_trade" and e.get("worker", -1) == 0:
				coin_events += int(e["coins"])
				net_sold[str(e["good"])] = int(net_sold[str(e["good"])]) - int(e["qty"])
		if sim.neighbors.route_of(0)["trips"].size() >= 1 and sim.inventory.stock_snapshot()["metal"] >= metal_start + 3:
			break
	check(closest <= 1.0, "the Trader really walked to the stall (closest %.1f m)" % closest)
	var packs := 0
	for pw in sim.workers:
		if pw.cargo_kind == "scrap":
			packs += pw.cargo
	check(sim.inventory.stock_snapshot()["scrap"] + packs + int(net_sold["scrap"]) == scrap_start and sim.inventory.stock_snapshot()["metal"] - metal_start == -int(net_sold["metal"]), "scrap and metal are conserved: stock plus pack plus what moved through the stall equals the start (sold %d scrap, bought %d metal)" % [int(net_sold["scrap"]), -int(net_sold["metal"])])
	check(sim.neighbors.coins - coins_start == coin_events and sim.neighbors.coins >= 0, "coins are conserved: the change equals the trade events (%d)" % coin_events)
	check(int(sim.inventory.stock_snapshot()["scrap"]) >= 20 and sim.inventory.stock_snapshot()["metal"] >= metal_start + 3, "it never sold below the keep line and it brought the metal home")
	check(sim.neighbors.route_of(0)["trips"].size() >= 1, "a finished trip is recorded")

# Two stops: home -> Ashforge (sell scrap, buy metal) -> Timberhold (sell the metal, buy planks) -> home.
func _two_stop() -> void:
	var sim := make()
	visit(sim, "ashforge")
	visit(sim, "timberhold")
	build_post(sim, 2)
	sim.inventory.receive_worker("scrap", 80)
	Build.stand_by(sim, [1, 2])
	var planks_start: int = sim.inventory.stock_snapshot()["planks"]
	var r := new_route(sim, [stop("ashforge", [{"good": "metal", "up_to": 20}], [{"good": "scrap", "keep": 20}]), stop("timberhold", [{"good": "planks", "up_to": planks_start + 4}], [{"good": "metal", "keep": 0}])], 0)
	check(r["ok"], "fixture: a two-stop route with a Trader")
	var start_stock := {}
	for g in ["scrap", "metal", "planks"]:
		start_stock[g] = int(sim.inventory.stock_snapshot()[g])
	var moved := {"scrap": 0, "metal": 0, "planks": 0}
	var w = sim.workers[0]
	var seen_stops := {"ashforge": false, "timberhold": false}
	var coin_events := 0
	var coins_start: int = sim.neighbors.coins
	for i in range(16000):
		sim.step()
		for id in seen_stops:
			if Rules.planar_delta(w.position, sim.neighbors.post(id)).length() <= 1.0:
				seen_stops[id] = true
		for e in sim.drain_events():
			if e.get("type") == "neighbor_trade" and e.get("worker", -1) == 0:
				coin_events += int(e["coins"])
				moved[str(e["good"])] = int(moved[str(e["good"])]) + int(e["qty"])
		if sim.neighbors.route_of(0)["trips"].size() >= 1 and sim.inventory.stock_snapshot()["planks"] >= planks_start + 1:
			break
	check(seen_stops["ashforge"] and seen_stops["timberhold"], "the Trader walked to both stops in order")
	var carried := {"scrap": 0, "metal": 0, "planks": 0}
	for pw in sim.workers:
		if pw.cargo_kind in carried:
			carried[pw.cargo_kind] = int(carried[pw.cargo_kind]) + pw.cargo
	# qty is units bought into the pack (positive) or sold out of it (negative).
	var scrap_ok: bool = int(sim.inventory.stock_snapshot()["scrap"]) + int(carried["scrap"]) == int(start_stock["scrap"]) + int(moved["scrap"])
	var metal_ok: bool = int(sim.inventory.stock_snapshot()["metal"]) + int(carried["metal"]) == int(start_stock["metal"]) + int(moved["metal"])
	var planks_ok: bool = int(sim.inventory.stock_snapshot()["planks"]) + int(carried["planks"]) == int(start_stock["planks"]) + int(moved["planks"])
	check(scrap_ok and metal_ok and planks_ok, "goods are conserved across a two-stop trip: stock plus pack equals the start plus what the stalls moved (scrap %d, metal %d, planks %d)" % [int(moved["scrap"]), int(moved["metal"]), int(moved["planks"])])
	check(sim.neighbors.coins - coins_start == coin_events and sim.neighbors.coins >= 0, "coins are conserved across a two-stop trip (%d)" % coin_events)
	check(sim.inventory.stock_snapshot()["planks"] >= planks_start + 1 and sim.neighbors.route_of(0)["trips"].size() >= 1, "it brought planks home and the trip is recorded")

# A Trader with the trait gets 5% more for a sale and pays 5% less for a purchase.
func _trait() -> void:
	var sim := make()
	visit(sim, "ashforge")
	build_post(sim, 1)
	var nb = sim.neighbors
	var shelf: int = int(nb.places["ashforge"]["stock"]["scrap"])
	var metal_shelf: int = int(nb.places["ashforge"]["stock"]["metal"])
	nb.places["ashforge"]["stock"]["scrap"] = 0
	var base_sale: int = nb.sell_total("ashforge", "scrap", 30)
	nb.coins = 0
	var sold_plain: int = nb.worker_sell("ashforge", 1, "scrap", 30)
	var paid_plain: int = nb.coins
	nb.places["ashforge"]["stock"]["scrap"] = 0
	sim.workers[0].survivor_trait = "trader"
	nb.coins = 0
	var sold_trait: int = nb.worker_sell("ashforge", 0, "scrap", 30)
	var paid_trait: int = nb.coins
	check(sold_plain == sold_trait and sold_plain > 0 and paid_plain == base_sale and base_sale >= 40, "fixture: the same units sold on the same shelf (%d units, base %d coins)" % [sold_plain, base_sale])
	check(paid_trait == roundi(float(base_sale) * 1.05) and paid_trait > paid_plain, "the Trader trait pays 5 percent more on a sale (%d instead of %d)" % [paid_trait, paid_plain])
	nb.places["ashforge"]["stock"]["metal"] = metal_shelf
	nb.coins = 500
	var plain_cost: int = nb.buy_total("ashforge", "metal", 8)
	nb.worker_buy("ashforge", 1, "metal", 8)
	var cost_plain: int = 500 - nb.coins
	nb.places["ashforge"]["stock"]["metal"] = metal_shelf
	nb.coins = 500
	nb.worker_buy("ashforge", 0, "metal", 8)
	var cost_trait: int = 500 - nb.coins
	check(cost_plain == plain_cost and cost_trait == roundi(float(plain_cost) * 0.95) and cost_trait < cost_plain, "and pays 5 percent less when buying (%d instead of %d)" % [cost_trait, cost_plain])
	nb.places["ashforge"]["stock"]["scrap"] = shelf

func _readout_and_no_trader() -> void:
	var sim := make()
	visit(sim, "ashforge")
	build_post(sim, 1)
	var r := new_route(sim, [stop("ashforge", [{"good": "metal", "up_to": 12}], [{"good": "scrap", "keep": 10}])])
	var route: Dictionary = sim.neighbors.routes[int(r["route"])]
	var out: Dictionary = sim.neighbors.route_readout(route)
	check(out["trader_line"] == "no Trader" and out["sentence"] == "Home → Ashforge: sell scrap above 10, buy metal up to 12", "a route without a Trader says so, and its sentence reads Home → Ashforge: sell scrap above 10, buy metal up to 12 (%s)" % out["sentence"])
	for i in range(600):
		sim.step()
	check(sim.neighbors.trades == 0 and route["trips"].is_empty(), "a route with no Trader does nothing")
	check(out["trips"] == 0 and out["round_trip_seconds"] < 0.0, "no trips yet: no averages")
	sim.apply({"cmd": "jobs", "action": "trade_route", "op": "trader", "route": int(r["route"]), "id": 2})
	check(sim.workers[2].requested_role == "trader" and sim.neighbors.route_readout(route)["trader"] == 2, "putting a person on it makes them the Trader")
	sim.apply({"cmd": "faction", "action": "assign", "id": 2, "value": "gatherer"})
	for i in range(5):
		sim.step()
	check(sim.neighbors.route_readout(route)["trader_line"] == "no Trader", "moving the Trader to another job leaves the route without one")

func _old_save() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await process_frame
	var sim = world.sim
	visit(sim, "ashforge")
	var snap: Dictionary = Save.capture(world)
	var old := snap.duplicate(true)
	old["schema"] = 21
	old["neighbors"].erase("routes")
	old["neighbors"].erase("next_route")
	old["workers"][1]["role"] = "hauler"
	old["workers"][1]["requested"] = "hauler"
	old["faction"]["assignments"][1] = "hauler"
	old["workers"][1]["route_def"] = {"trade": "ashforge", "sell": "scrap", "sell_above": 10, "buy": "metal", "buy_below": 6}
	var staged: Dictionary = Save.decode(old, Config.load_data())
	check(not staged.is_empty(), "a v21 save with a Hauler trade route migrates")
	var routes: Array = staged["data"]["neighbors"]["routes"] if not staged.is_empty() else []
	check(routes.size() == 1 and routes[0]["trader"] == 1 and routes[0]["stops"][0]["village"] == "ashforge" and routes[0]["stops"][0]["unload"] == [{"good": "scrap", "keep": 10}] and routes[0]["stops"][0]["load"] == [{"good": "metal", "up_to": 6}], "it becomes a one-stop route with the same lines")
	check(not staged.is_empty() and staged["data"]["workers"][1]["requested"] == "trader" and staged["data"]["workers"][1]["route_def"].is_empty(), "and the Hauler becomes its Trader with no per-worker route data")
	var round_trip := snap.duplicate(true)
	check(not Save.decode(round_trip, Config.load_data()).is_empty() and snap["schema"] == Save.VERSION and Save.VERSION == 22, "a current save decodes (schema 22)")
	var bad := snap.duplicate(true)
	bad["neighbors"]["routes"] = [{"id": 1, "stops": [{"village": "ashforge", "load": [{"good": "wood", "up_to": 3}], "unload": []}], "trader": -1, "cur": {}, "trips": []}]
	bad["neighbors"]["next_route"] = 2
	check(Save.decode(bad, Config.load_data()).is_empty(), "a saved route loading what the village does not sell is rejected")
	bad = snap.duplicate(true)
	bad["workers"][0]["route_def"] = {"trade": "ashforge", "sell": "scrap", "sell_above": 1, "buy": "", "buy_below": 0}
	check(Save.decode(bad, Config.load_data()).is_empty(), "a per-worker trade route in a current save is rejected")
	world.queue_free()
	await process_frame

# Haulers never leave town: with a route running, a Hauler's trips never end at a village.
func _haulers_stay_home() -> void:
	var sim := make()
	visit(sim, "ashforge")
	build_post(sim, 1)
	sim.inventory.receive_worker("scrap", 60)
	sim.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "hauler"})
	new_route(sim, [stop("ashforge", [{"good": "metal", "up_to": 12}], [{"good": "scrap", "keep": 10}])], 0)
	var hauler = sim.workers[1]
	var posts: Array = []
	for id in sim.neighbors.order:
		posts.append(sim.neighbors.post(id))
	var nearest := INF
	var village_job := false
	for i in range(3000):
		sim.step()
		for p in posts:
			nearest = minf(nearest, Rules.planar_delta(hauler.position, p).length())
		if hauler.job.get("type") == "transport" and (str(hauler.job["to"]["type"]) == "village" or str(hauler.job["from"]["type"]) == "village"):
			village_job = true
	check(not village_job and nearest > 8.0, "a Hauler never gets a village trip and never goes near a stall (closest %.1f m)" % nearest)
	check(sim.job_board.best_transport_job(hauler).get("to", {}).get("type", "") != "village", "the Hauler's job list holds no village endpoints")

# M4-05: route cards, the stop picker and stop cards, the Trader stepper; invalid choices show the sim's reason.
func _press_until(world: World, button_of: Callable, wanted: String) -> bool:
	for i in range(10):
		var b: Button = button_of.call()
		if b.text == wanted:
			return true
		b.pressed.emit()
		world._update_hud()
	return (button_of.call() as Button).text == wanted

func _route_cards() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://r1m4-ui.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	await process_frame
	world.sim.inventory.storage_capacity = 600
	visit(world.sim, "ashforge")
	visit(world.sim, "timberhold")
	build_post(world.sim, 2)
	world.paused_game = false
	world.close_guide()
	world.set_management(true, "routes")
	world._update_hud()
	await process_frame
	var panel = world.routes_panel
	check(panel.panel.visible and panel.new_button.visible and "routes 0/4" in panel.help_label.text, "the Trade sheet shows the slots (%s)" % panel.help_label.text)
	# An invalid draft shows the sim's reason as it came.
	panel.new_button.pressed.emit()
	world._update_hud()
	panel.make_button.pressed.emit()
	world._update_hud()
	check("sell or" in panel.message.text.to_lower() and world.sim.neighbors.routes.is_empty() and not panel.draft.is_empty(), "an empty stop shows the sim's reason and makes nothing (%s)" % panel.message.text)
	# Build a two-stop route through the stop cards.
	check(_press_until(world, func(): return panel.stop_widgets[0]["village"], "Stop 1: Ashforge"), "the first stop's picker lists the opened villages (%s)" % panel.stop_widgets[0]["village"].text)
	check(_press_until(world, func(): return panel.stop_widgets[0]["unload"][0]["good"], "Sell: scrap"), "stop 1 sells scrap")
	check(_press_until(world, func(): return panel.stop_widgets[0]["load"][0]["good"], "Buy: metal"), "and buys metal")
	panel.stop_widgets[0]["unload"][0]["stepper"].plus.pressed.emit()
	world._update_hud()
	panel.stop_widgets[0]["load"][0]["stepper"].plus.pressed.emit()
	world._update_hud()
	check(panel.add_stop_button != null, "a level 2 post offers a second stop")
	panel.add_stop_button.pressed.emit()
	world._update_hud()
	check(panel.stop_widgets.size() == 2 and panel.add_stop_button == null, "the second stop card appears and no third")
	check(_press_until(world, func(): return panel.stop_widgets[1]["village"], "Stop 2: Timberhold"), "stop 2 is Timberhold (%s)" % panel.stop_widgets[1]["village"].text)
	check(_press_until(world, func(): return panel.stop_widgets[1]["unload"][0]["good"], "Sell: metal"), "stop 2 sells the metal")
	check(_press_until(world, func(): return panel.stop_widgets[1]["load"][0]["good"], "Buy: planks"), "and buys planks")
	var expected: Array = panel.draft_stops()
	panel.make_button.pressed.emit()
	world._update_hud()
	await process_frame
	var ids: Array = world.sim.neighbors.route_ids()
	check(ids.size() == 1 and world.sim.neighbors.routes[ids[0]]["stops"] == expected and expected.size() == 2, "the sim received the two-stop route built through the cards")
	check(int(world.sim.neighbors.routes[ids[0]]["stops"][0]["unload"][0]["keep"]) == 15 and int(world.sim.neighbors.routes[ids[0]]["stops"][0]["load"][0]["up_to"]) == 15, "with the stepper amounts (+5 from 10)")
	var card: Node = panel.routes_box.get_child(0)
	var sentence: String = (card.find_child("Sentence", true, false) as Button).text
	check(panel.draft.is_empty() and sentence.begins_with("Home → Ashforge → Timberhold → Home") and (card.find_child("Trader", true, false) as Label).text == "no Trader", "a route card shows the sentence and no Trader (%s)" % sentence)
	check("No trips yet" in (card.find_child("Payoff", true, false) as Label).text, "and a payoff line (No trips yet)")
	# The Trader stepper puts a person on the route; tapping the card looks at them.
	var stepper = card.find_child("TraderStepper", true, false)
	stepper.plus.pressed.emit()
	world._update_hud()
	await process_frame
	var tid: int = int(world.sim.neighbors.routes[ids[0]]["trader"])
	check(tid >= 0 and world.sim.workers[tid].requested_role == "trader", "the Trader stepper (+) puts a Trader on the route")
	world._update_hud()
	card = panel.routes_box.get_child(0)
	var looked := []
	panel.focus.connect(func(p: Vector3): looked.append(p))
	(card.find_child("Sentence", true, false) as Button).pressed.emit()
	check(looked.size() == 1 and looked[0] == world.sim.workers[tid].position, "tapping the route card shows that Trader in the world")
	check(not world.management_open, "looking at the Trader closes the sheet so the world shows")
	world.set_management(true, "routes")
	world._update_hud()
	card = panel.routes_box.get_child(0)
	(card.find_child("TraderStepper", true, false) as Node).minus.pressed.emit()
	world._update_hud()
	check(int(world.sim.neighbors.routes[ids[0]]["trader"]) == -1 and world.sim.workers[tid].requested_role == "unassigned", "the stepper (-) takes the Trader off")
	# Edit and remove.
	card = panel.routes_box.get_child(0)
	(card.find_child("Edit", true, false) as Button).pressed.emit()
	world._update_hud()
	check(panel.draft["edit"] == ids[0] and panel.stop_widgets.size() == 2, "Edit opens the route in the builder with both stops")
	panel.stop_widgets[0]["unload"][0]["stepper"].plus.pressed.emit()
	world._update_hud()
	panel.make_button.pressed.emit()
	world._update_hud()
	check(int(world.sim.neighbors.routes[ids[0]]["stops"][0]["unload"][0]["keep"]) == 20, "Save changes edits the route")
	card = panel.routes_box.get_child(0)
	(card.find_child("Remove", true, false) as Button).pressed.emit()
	world._update_hud()
	check(world.sim.neighbors.routes.is_empty(), "Remove route removes it")
	# Rules: at most one primary button; touch sizes.
	panel.new_button.pressed.emit()
	world._update_hud()
	var primaries := 0
	var small := 0
	for b in panel.panel.find_children("*", "Button", true, false):
		if (b as Button).visible and b.has_meta("primary"):
			primaries += 1
	world._touch_pass_tick = -1000
	world._update_hud()
	var counts: Array = world.TouchSizes.audit(panel)
	check(primaries == 1 and counts[0] == 0 and counts[1] == 0, "the builder has one primary button and every control is at least 48 px with 15 px text")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
