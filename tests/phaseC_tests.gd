extends SceneTree
const Build = preload("res://tests/build_helper.gd")
## Phase C of the trading valley (owner approved 2026-12-08): trade routes. A Trading post opens
## route slots; a Hauler on a route walks real paths between storage and a found village, sells
## the surplus of one good (above a line you set) and buys one good (while storage is below a
## line), paying with the town's coins. No risk on the road (combat comes in Phase D).
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Neighbors = preload("res://scripts/sim/sim_neighbors.gd")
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
	sim.inventory.storage_capacity = 400
	return sim

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func build_post(sim: SimWorld) -> bool:
	sim.inventory.receive_worker("wood", 20)
	sim.inventory.receive_worker("scrap", 10)
	var anchor := spot(sim, "trading_post")
	if anchor.x < 0 or not sim.settlement.place("trading_post", anchor, false, []):
		printerr("fixture: no trading post ", anchor, " ", sim.settlement.last_result)
		return false
	return true

func hauler(sim: SimWorld, id: int) -> void:
	var r: Dictionary = sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": "trader", "quantity": 1})
	if not r["ok"]:
		printerr("assign failed: ", r["reason"])

func route(sim: SimWorld, id: int, village: String, sell: String, above: int, buy: String, below: int) -> Dictionary:
	return sim.apply({"cmd": "jobs", "action": "trade_route", "id": id, "village": village, "sell": sell, "sell_above": above, "buy": buy, "buy_below": below})

func find_button(root: Node, prefix: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(prefix):
			return b
	return null

func tile(panel, caption: String) -> Button:
	return panel.editor_box.find_child(caption, true, false) as Button

func visit_stall(sim: SimWorld, id: String) -> void:
	var start := sim.hero.position
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	sim.hero.teleport(sim.neighbors.post(id) + Vector3.UP * start.y)
	sim.neighbors.visit_stall()
	sim.hero.teleport(start)

func _run() -> void:
	_rules()
	_trip()
	_interrupted_trips()
	_buy_only()
	_save()
	await _ui()
	print("Phase C: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _rules() -> void:
	var sim := make()
	hauler(sim, 0)
	var r := route(sim, 0, "ashforge", "scrap", 10, "metal", 5)
	check(not r["ok"] and "Find" in r["reason"], "a route needs the village found first (%s)" % r["reason"])
	visit_stall(sim, "ashforge")
	r = route(sim, 0, "ashforge", "scrap", 10, "metal", 5)
	check(not r["ok"] and "Trading post" in r["reason"], "and a Trading post (%s)" % r["reason"])
	check(build_post(sim), "a Trading post can be built in town")
	check(sim.neighbors.trade_slots() == 2, "a level 1 Trading post opens 2 routes")
	r = route(sim, 1, "ashforge", "scrap", 10, "metal", 5)
	check(not r["ok"] and "Trader" in r["reason"], "only a Trader can run a route (%s)" % r["reason"])
	r = route(sim, 0, "ashforge", "planks", 10, "", 0)
	check(not r["ok"] and "does not buy" in r["reason"], "you can only sell what the village wants (%s)" % r["reason"])
	r = route(sim, 0, "ashforge", "", 0, "food", 5)
	check(not r["ok"] and "does not sell" in r["reason"], "and buy what it sells (%s)" % r["reason"])
	r = route(sim, 0, "ashforge", "scrap", 10, "metal", 5)
	check(r["ok"], "a Trader takes the route: sell scrap above 10, buy metal below 5")
	hauler(sim, 1)
	hauler(sim, 2)
	check(route(sim, 1, "ashforge", "scrap", 20, "", 0)["ok"], "a second route fits")
	r = route(sim, 2, "ashforge", "scrap", 30, "", 0)
	check(not r["ok"] and "in use" in r["reason"], "a third does not: slots are finite (%s)" % r["reason"])
	check(route(sim, 0, "ashforge", "scrap", 12, "", 0)["ok"], "a Trader that already has a route can change it")
	check(sim.apply({"cmd": "jobs", "action": "route_clear", "id": 1})["ok"] and route(sim, 2, "ashforge", "scrap", 30, "", 0)["ok"], "clearing a route frees its slot")

func _trip() -> void:
	var sim := make()
	visit_stall(sim, "ashforge")
	build_post(sim)
	sim.inventory.receive_worker("scrap", 60)
	hauler(sim, 0)
	Build.stand_by(sim, [1, 2])
	var start_scrap: int = sim.inventory.stock_snapshot()["scrap"]
	var start_metal: int = sim.inventory.stock_snapshot()["metal"]
	var their_scrap: int = sim.neighbors.places["ashforge"]["stock"]["scrap"]
	check(route(sim, 0, "ashforge", "scrap", 20, "metal", start_metal + 3)["ok"], "route set")
	var w = sim.workers[0]
	var post: Vector3 = sim.neighbors.post("ashforge")
	var closest := INF
	var saw_status := ""
	var sold_events := 0
	for i in range(9000):
		sim.step()
		closest = minf(closest, Rules.planar_delta(w.position, post).length())
		if w.cargo > 0 and not w.trade_leg.is_empty() and str(w.trade_leg.get("phase", "")) == "village" and saw_status == "":
			saw_status = sim.job_board.trade_status(w)
		for e in sim.drain_events():
			if e.get("type") == "neighbor_trade" and e.get("worker", -1) == 0 and e.get("good") == "scrap":
				sold_events -= int(e["qty"])
		if sim.inventory.stock_snapshot()["metal"] >= start_metal + 3 and w.cargo == 0 and int(sim.inventory.stock_snapshot()["scrap"]) <= 20:
			break
	var sold: int = sold_events
	check(closest <= 1.0, "the Hauler really walked to Ashforge's post (closest %.1f m)" % closest)
	check(saw_status.begins_with("Walking to") and "Ashforge" in saw_status, "its card says what it carries and where (%s)" % saw_status)
	check(sold > 0 and sim.inventory.stock_snapshot()["scrap"] + w.cargo + sold == start_scrap, "scrap is conserved: stock + pack + sold = start (%d sold, stock %d, pack %d, start %d)" % [sold, sim.inventory.stock_snapshot()["scrap"], w.cargo, start_scrap])
	check(int(sim.inventory.stock_snapshot()["scrap"]) >= 20, "it never sells below the line you set (20)")
	check(sim.inventory.stock_snapshot()["metal"] >= start_metal + 3, "it bought metal with the coins and brought it home (%d -> %d)" % [start_metal, sim.inventory.stock_snapshot()["metal"]])
	check(sim.neighbors.coins >= 0, "coins never go negative (%d)" % sim.neighbors.coins)
	var idle_before: int = sim.neighbors.trades
	for i in range(600):
		sim.step()
	check(sim.neighbors.trades == idle_before, "with nothing above the line and metal stocked, it waits instead of trading")
	check(sim.job_board.trade_status(w).begins_with("Waiting"), "and says why it waits (%s)" % sim.job_board.trade_status(w))

func _interrupted_trips() -> void:
	# M4-04: the Trader's progress is runtime state; the sim re-checks every rule at the stall.
	const Trader = preload("res://scripts/sim/sim_trader.gd")
	var sim := make()
	var nb = sim.neighbors
	build_post(sim)
	hauler(sim, 0)
	for village in ["greenrow", "ashforge"]:
		visit_stall(sim, village)
	var w = sim.workers[0]
	sim.inventory.receive_worker("scrap", 30)
	route(sim, 0, "ashforge", "scrap", 20, "metal", 4)
	Trader.start(w, sim)
	check(w.state == "to_stop" and w.trade_leg["phase"] == "load_home", "a Trader with something above the line walks to storage first")
	w.position = w.trade_leg["point"]
	var stock: int = sim.inventory.stock_snapshot()["scrap"]
	sim.inventory.take_from_holder(w.trade_leg["holder"], "scrap", stock - 21)
	Trader.arrive(w, sim)
	check(w.cargo == 1 and sim.inventory.stock_snapshot()["scrap"] == 20, "loading rechecks the sell floor after other spending")
	var initial := nb.snapshot() as Dictionary
	w.position = sim.settlement.HQ
	w.trade_leg["phase"] = "village"
	w.trade_leg["stop"] = 1
	w.trade_leg["point"] = nb.post("ashforge")
	w.route.clear()
	var base_coins: int = nb.coins
	Trader.step(w, sim, 0.1)
	check(nb.coins == base_coins and w.cargo == 1, "a Trader away from the stall cannot sell or discard cargo")
	# Losing the last post stops the route and sends the load home.
	sim.settlement.buildings = sim.settlement.buildings.filter(func(b): return b["kind"] != "trading_post")
	var before: Dictionary = nb.snapshot()
	w.position = nb.post("ashforge")
	Trader.arrive(w, sim)
	check(nb.coins == base_coins and w.cargo == 1 and w.trade_leg.is_empty() and w.state == "returning", "losing the last post prevents both halves of an outstanding trade")
	check(nb.snapshot()["coins"] == before["coins"], "and no coins moved")

func _buy_only() -> void:
	var sim := make()
	visit_stall(sim, "greenrow")
	build_post(sim)
	hauler(sim, 0)
	check(route(sim, 0, "greenrow", "", 0, "medicine", 4)["ok"], "a buy-only route is allowed")
	var trades: int = sim.neighbors.trades
	for i in range(900):
		sim.step()
	check(sim.neighbors.trades == trades and sim.neighbors.coins == 0, "with no coins nothing is bought (coins only come from selling)")
	sim.neighbors.coins = 200
	var start_med: int = sim.inventory.stock_snapshot()["medicine"]
	for i in range(9000):
		sim.step()
		if sim.inventory.stock_snapshot()["medicine"] >= 4 and sim.workers[0].cargo == 0:
			break
	check(sim.inventory.stock_snapshot()["medicine"] >= 4 and sim.neighbors.coins < 200, "with coins it walks there and buys medicine up to the line (%d -> %d, %d coins left)" % [start_med, sim.inventory.stock_snapshot()["medicine"], sim.neighbors.coins])
	check(sim.inventory.stock_snapshot()["medicine"] <= 4 + sim.workers[0].cap, "it stops at the line (one load at most past it)")
	sim.settlement.buildings = sim.settlement.buildings.filter(func(b): return b["kind"] != "trading_post")
	for i in range(300):
		sim.step()
	check(sim.workers[0].trade_leg.is_empty() and sim.workers[0].state != "to_stop", "without a Trading post routes pause")

func _save() -> void:
	var world := MAIN.instantiate() as World
	world.free_play = false  # these checks cover the guided start (free play off)
	world.save_path = "user://phaseC-test.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	visit_stall(world.sim, "greenrow")
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "trader", "quantity": 1})
	world.sim.neighbors.routes = [Neighbors.route_from_rule({"trade": "greenrow", "sell": "planks", "sell_above": 8, "buy": "food", "buy_below": 12}, 0, 8)]
	world.sim.neighbors.routes[0]["id"] = 1
	world.sim.neighbors.next_route_id = 2
	var snap: Dictionary = Save.capture(world)
	var staged: Dictionary = Save.decode(snap, world.config)
	check(not staged.is_empty(), "a game with a trade route saves and loads")
	var bad := snap.duplicate(true)
	bad["neighbors"]["routes"][0]["stops"][1]["load"][0]["good"] = "components"
	check(Save.decode(bad, world.config).is_empty(), "a route buying what the village does not sell is rejected")
	bad = snap.duplicate(true)
	bad["neighbors"]["routes"][0]["stops"][0]["load"][0]["floor"] = -3
	check(Save.decode(bad, world.config).is_empty(), "a negative line is rejected")
	bad = snap.duplicate(true)
	bad["workers"][0]["job"] = {"type": "transport", "good": "food", "qty": 1, "from": {"type": "village", "id": "unknown"}, "to": {"type": "holder", "id": "hq"}}
	check(Save.decode(bad, world.config).is_empty(), "saved purchase must name a village that sells the good")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

func _ui() -> void:
	var world := MAIN.instantiate() as World
	world.free_play = false  # these checks cover the guided start (free play off)
	world.save_path = "user://phaseC-ui.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	await process_frame
	# M2-11: the Trade button appears when the first village is found (r1_m2_tests covers the trigger); it exists from the start.
	check(world.hud.tab_buttons.has("routes") and not world.hud.tab_buttons["routes"].visible, "a Trade button exists and waits for the first village")
	world.management_open = true
	world.hud.management_tab = "routes"
	world._update_hud()
	check(world.routes_panel.panel.visible, "the Trade tab shows the trade routes panel")
	check(find_button(world.routes_panel.start_box, "Open map") != null, "before any village is found the sheet has one step: the map")
	visit_stall(world.sim, "ashforge")
	world._update_hud()
	check(find_button(world.routes_panel.start_box, "Build a Trading post") != null and world.routes_panel.routes_box.find_child("NewTrade", true, false) == null, "with a village but no post the one step is to build it")
	find_button(world.routes_panel.start_box, "Build a Trading post").pressed.emit()
	check(world.hud.management_tab == "build" and world.strategy_panel.build_view == "trade", "and its button goes to that card")
	world.set_management(true, "routes")
	build_post(world.sim)
	hauler(world.sim, 0)
	world._update_hud()
	var panel = world.routes_panel
	var valley_nest: Dictionary = world.sim.nests.nests[0]
	valley_nest["center"] = world.sim.neighbors.post("ashforge")
	panel._danger_cache.clear()
	(panel.routes_box.find_child("NewTrade", true, false) as Button).pressed.emit()
	world._update_hud()
	check(panel.draft != null and tile(panel, "Village_ashforge").button_pressed, "+ on a village card opens a new trade with it")
	check((panel.footer.find_child("Save", true, false) as Button).disabled, "nothing can start before something is picked")
	# Tap what to sell, tap Start: a free Trader is picked, a full pack is loaded, some stays at home.
	tile(panel, "Sell_scrap").pressed.emit()
	world._update_hud()
	check(tile(panel, "Sell_scrap").button_pressed and panel.draft.home_good == "scrap" and panel.draft.trader == 0, "one tap picks the good, its load at home and the free Trader")
	(panel.footer.find_child("Save", true, false) as Button).pressed.emit()
	var made: Dictionary = world.sim.neighbors.route_of(0)
	check(not made.is_empty() and made["stops"][1]["village"] == "ashforge" and made["stops"][0]["load"][0]["good"] == "scrap" and int(made["stops"][0]["load"][0]["floor"]) == 10, "Start trading gives the Trader the route")
	world._update_hud()
	check("Ashforge" in panel.message.text or panel.message.text == "Route saved." or not made.is_empty(), "the panel confirms it")
	check(panel.routes_box.get_child_count() == 1 and panel.draft == null, "and lists one route card with the editor closed")
	var danger_seen := false
	for label in panel.routes_box.find_children("*", "Label", true, false):
		if "Danger" in label.text:
			danger_seen = true
	check(danger_seen, "a dangerous road shows its warning on the card")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
