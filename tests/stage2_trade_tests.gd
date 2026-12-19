extends SceneTree
## Stage 2, package P2-trade (logs/14_AUDIT_AND_GAMEPLAN.md; master 4.9 "three ways to trade"): one
## trade surface. The Trade sheet holds the stall section (hero at a village), the route cards with the
## goods' price rules, the coin floor and the villages' requests. There is no Market sheet and no stall
## sheet of its own; visiting traders do not walk in during R1. No save-format change.
const Build = preload("res://tests/build_helper.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Sheet = preload("res://scripts/ui/components/sheet.gd")
const RoutesPanel = preload("res://scripts/ui/routes_panel.gd")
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

func make() -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 41)
	sim.daynight.enabled = false
	sim.inventory.storage_capacity = 400
	return sim

func build_post(sim) -> bool:
	sim.inventory.receive_worker("wood", 20)
	sim.inventory.receive_worker("scrap", 10)
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview("trading_post", Vector2i(x, y), false, [])["ok"]:
				return sim.settlement.place("trading_post", Vector2i(x, y), false, [])
	return false

## Open a village's stall (the hero walks there once) and come back.
func open_village(sim, id: String) -> void:
	var start: Vector3 = sim.hero.position
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	sim.hero.teleport(sim.neighbors.post(id) + Vector3.UP * start.y)
	sim.neighbors.visit_stall()
	sim.hero.teleport(start)

func stand_at(world, id: String) -> void:
	var sim = world.sim
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	sim.hero.teleport(sim.neighbors.post(id) + Vector3(0, 0.8, 0))
	world.player.position = sim.hero.position
	world._refresh_neighbor_views()

func trader(sim, id: int) -> void:
	sim.apply({"cmd": "faction", "action": "assign", "id": id, "value": "trader", "quantity": 1})

## Town goods: storage plus what workers carry.
func town_goods(sim, good: String) -> int:
	var total: int = int(sim.inventory.stock_snapshot().get(good, 0))
	for w in sim.workers:
		if w.cargo > 0 and w.cargo_kind == good:
			total += w.cargo
	return total

func find_button(root: Node, prefix: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(prefix):
			return b
	return null

## The action button under a stall price pill ("Food 4 · cheap" → [1] [5]).
func pill_button(box: Node, good: String, caption: String) -> Button:
	for card in box.get_children():
		if card.is_queued_for_deletion():
			continue
		var quote := card.find_child("Quote", true, false) as Label
		if quote != null and quote.text.begins_with(good.capitalize()):
			for b in card.find_children("*", "Button", true, false):
				if (b as Button).text == caption:
					return b
	return null

func _run() -> void:
	var sim := make()
	open_village(sim,"ashforge")
	var nb = sim.neighbors
	sim.hero.teleport(nb.post("ashforge"))
	nb.add_friendship("ashforge",150)
	nb.coins=30
	var offer: Dictionary = nb.stall_snapshot().blueprints[0]
	check(offer.kind=="smelter" and offer.price==30 and offer.problem.is_empty(),"Friendly stall displays the discounted Smelter price")
	check(nb.buy_blueprint("ashforge","smelter").ok and nb.coins==0,"Smelter charges exactly the displayed discount")
	_route_income()
	await _stall_in_trade_sheet()
	await _route_card_fields()
	_trader_obeys_rule()
	_floor_stops_purchases()
	_no_visitors()
	await _save_round_trip()
	print("Stage 2 trade: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

# --- A. the stall is a section of the Trade sheet ----------------------------------------------
func _stall_in_trade_sheet() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://stage2-trade-a.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await process_frame
	var sim = world.sim
	var nb = sim.neighbors
	# No Market and no stall sheet anywhere in the scene.
	check(world.get("market_panel") == null and world.get("neighbor_panel") == null, "the world has no Market panel and no separate stall panel")
	check(not World.PLANNING_TABS.has("market"), "'market' is no planning tab")
	check(world.find_children("*Market*", "", true, false).is_empty() and world.find_children("NeighborPanel", "", true, false).is_empty(), "no Market or NeighborPanel node exists in the scene")
	var hosts := 0
	var stray := false
	for node in world.find_children("*", "", true, false):
		if node.get_script() == Sheet:
			if node.views.has("routes"):
				hosts += 1
			if node.views.has("stall") or node.views.has("market"):
				stray = true
	check(hosts == 1 and not stray, "one sheet hosts Trade; no sheet hosts a stall or Market view")
	# At Greenrow: the context button opens the Trade sheet with the stall section first.
	stand_at(world, "greenrow")
	nb.coins = 100
	sim.inventory.cargo_capacity = 80
	world._update_hud()
	check(not world.management_open and world.mobile.return_button.visible and world.mobile.return_button.text == "Trade", "at the stall the context button says Trade")
	world._mobile_command("stall")
	var panel = world.routes_panel
	var stall = panel.stall_view
	check(world.management_open and world.hud.management_tab == "routes" and panel.panel.visible, "Trade at the stall opens the Trade sheet")
	check(world.management_sheet.title.text == "Trade", "the sheet title stays Trade (%s)" % world.management_sheet.title.text)
	check(stall.visible and stall.get_index() == 0 and stall.title.text.begins_with("AT GREENROW · Farmers · ") and "Friendly" not in stall.title.text and "Known (0/" in stall.title.text, "the stall section comes first: %s" % stall.title.text)
	check(stall.summary.text.begins_with("Your pack: ") and stall.summary.text.ends_with("100 coins"), "the pack line shows the pack and coins (%s)" % stall.summary.text)
	# Buy one unit: goods and coins move together.
	var buy_row: Dictionary = nb.stall_snapshot()["sells"][0]
	var good: String = buy_row["good"]
	check(buy_row.five_total==nb.buy_total("greenrow",good,5),"Buy 5 shows the exact batch quote")
	var price: int = nb.buy_total("greenrow", good, 1)
	var stock_before: int = int(nb.places["greenrow"]["stock"][good])
	var cargo_before: int = int(sim.inventory.cargo_snapshot().get(good, 0))
	var buy := pill_button(stall.sells, good, "Buy 1")
	check(buy != null and not buy.disabled, "They sell: %s has a [1] button" % good)
	if buy != null:
		buy.pressed.emit()
	check(nb.coins == 100 - price and int(nb.places["greenrow"]["stock"][good]) == stock_before - 1 and int(sim.inventory.cargo_snapshot().get(good, 0)) == cargo_before + 1, "buying 1 %s from the section moves 1 unit and %d coins (conserved)" % [good, price])
	check(stall.message.text.begins_with("Bought"), "the section says what happened (%s)" % stall.message.text)
	# Sell buttons only for goods in the pack.
	check(pill_button(stall.buys, "Planks", "Sell 1") == null, "no sell button for planks before they are in the pack")
	sim.inventory.accept_cargo({"planks": 4})
	world._update_hud()
	var sell := pill_button(stall.buys, "Planks", "Sell all")
	check(sell != null and not sell.disabled, "with planks in the pack, They buy: Planks offers [1] [all]")
	var coins_before: int = nb.coins
	var paid: int = nb.sell_total("greenrow", "planks", 4)
	check(nb.stall_snapshot().buys[0].all_total==paid,"Sell all quotes actual proceeds")
	var planks_stock: int = int(nb.places["greenrow"]["stock"]["planks"])
	if sell != null:
		sell.pressed.emit()
	check(nb.coins == coins_before + paid and int(sim.inventory.cargo_snapshot().get("planks", 0)) == 0 and int(nb.places["greenrow"]["stock"]["planks"]) == planks_stock + 4, "selling all 4 planks pays %d coins and moves the 4 planks (conserved)" % paid)
	# A request given from the section pays coins and friendship together.
	nb.add_friendship("greenrow", 150)
	nb.on_day()
	check(nb.requests.has("greenrow"), "fixture: Greenrow asks for something")
	var req: Dictionary = nb.requests["greenrow"].duplicate()
	var reward: Dictionary = nb.request_reward("greenrow")
	world._update_hud()
	var rows: String = ""
	for label in panel.requests_box.find_children("*", "Label", true, false):
		rows += (label as Label).text
	check(rows.begins_with("Greenrow wants %d %s: +%d friendship, +%d coins · give them at the stall" % [req["qty"], req["good"], reward["friendship"], reward["coins"]]), "the Trade header lists the open request (%s)" % rows)
	var give := find_button(stall.request_box, "Give")
	check(give != null and give.disabled, "without the goods the request's Give is off")
	var pts_before: int = nb.friend_points("greenrow")
	coins_before = nb.coins
	var refused: Dictionary = world.neighbor_trade("request", "greenrow", "", 1)
	check(not refused["ok"] and nb.coins == coins_before and nb.friend_points("greenrow") == pts_before and nb.requests.has("greenrow"), "a refused request changes nothing")
	sim.inventory.accept_cargo({str(req["good"]): int(req["qty"])})
	world._update_hud()
	give = find_button(stall.request_box, "Give")
	check(give != null and not give.disabled, "carrying the goods enables Give")
	if give != null:
		give.pressed.emit()
	check(not nb.requests.has("greenrow") and nb.coins == coins_before + int(reward["coins"]) and nb.friend_points("greenrow") == pts_before + int(reward["friendship"]) and int(sim.inventory.cargo_snapshot().get(str(req["good"]), 0)) == 0, "Give hands over %d %s and pays %d coins and %d friendship at once" % [req["qty"], req["good"], reward["coins"], reward["friendship"]])
	# Walking away hides the section; the sheet stays on the routes.
	sim.hero.teleport(Vector3(0, sim.hero.position.y, 4))
	world.player.position = sim.hero.position
	world._update_hud()
	check(not stall.visible and world.management_open and world.hud.management_tab == "routes" and panel.panel.visible, "away from the stall the section hides and the Trade sheet stays open")
	world.set_management(false)
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

# --- B. route cards: price rules, coin floor, villages ------------------------------------------
func _route_card_fields() -> void:
	var world := MAIN.instantiate() as World
	world.save_path = "user://stage2-trade-b.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await process_frame
	var sim = world.sim
	sim.inventory.storage_capacity = 400
	open_village(sim, "ashforge")
	check(build_post(sim), "fixture: a trading post")
	trader(sim, 0)
	var saved: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
		{"village": "", "load": [{"good": "scrap", "up_to": 8}], "unload": []},
		{"village": "ashforge", "load": [{"good": "metal", "up_to": 4, "until": 30}], "unload": [{"good": "scrap", "keep": 0}]},
		{"village": "", "load": [], "unload": []}]})
	check(saved["ok"], "fixture: a route to Ashforge (%s)" % saved["reason"])
	sim.neighbors.coins = 37
	world.set_management(true, "routes")
	world._update_hud()
	var panel = world.routes_panel
	check(panel.help_label.text.begins_with("TRADE · 37 coins · Trading post L1 (") and "route" in panel.help_label.text, "the header reads TRADE · coins · Trading post level (%s)" % panel.help_label.text.get_slice("\n", 0))
	check(panel.villages_label.text.begins_with("VILLAGES ") and "Ashforge ●○○" in panel.villages_label.text and "? (not found)" in panel.villages_label.text, "the villages line shows pips and the villages not found yet (%s)" % panel.villages_label.text)
	# Price rule on the stop: stored in trade_post.lists[good].rule, nothing else changes.
	var sell_row: Node = panel.routes_box.find_child("Rule_sell_scrap", true, false)
	var buy_row: Node = panel.routes_box.find_child("Rule_buy_metal", true, false)
	check(sell_row != null and buy_row != null, "the stop shows a price-rule line for what it sells and buys")
	var lines := ""
	for label in panel.routes_box.find_children("*", "Label", true, false):
		lines += (label as Label).text + "|"
	check("Sell scrap only when the price is" in lines and "Buy metal only when the price is" in lines, "the lines read 'Sell scrap only when the price is …'")
	if sell_row != null:
		var high := find_button(sell_row, "high")
		var any := find_button(sell_row, "any")
		check(high != null and any != null and any.button_pressed and find_button(sell_row, "fair or better") != null, "the sell line offers [any] [fair or better] [high], any chosen")
		check(high != null and "every route" in high.tooltip_text, "the tooltip says the rule holds for every route")
		if high != null:
			high.pressed.emit()
	var rule: Dictionary = sim.trade_post.rule_of("scrap")
	check(sim.trade_post.lists.has("scrap") and str(rule["rule"]) == "high" and str(rule["mode"]) == "off" and int(rule["keep"]) == 0, "the rule is stored in trade_post.lists.scrap.rule (%s)" % str(rule))
	check("every route" in panel.message.text, "the sheet says the rule holds for every route (%s)" % panel.message.text)
	world._update_hud()
	sell_row = panel.routes_box.find_child("Rule_sell_scrap", true, false)
	check(sell_row != null and find_button(sell_row, "high") != null and find_button(sell_row, "high").button_pressed and not find_button(sell_row, "any").button_pressed, "the card shows high as chosen")
	buy_row = panel.routes_box.find_child("Rule_buy_metal", true, false)
	var cheap: Button = find_button(buy_row, "cheap") if buy_row != null else null
	if cheap != null:
		cheap.pressed.emit()
	check(str(sim.trade_post.rule_of("metal")["rule"]) == "cheap" and str(sim.trade_post.rule_of("scrap")["rule"]) == "high", "a buy rule is per good too (metal cheap, scrap still high)")
	# Coin floor stepper (step 5).
	var floor_before: int = sim.trade_post.coin_floor
	check(panel.floor_row.visible, "the header shows 'Traders keep at least [−] n [+] coins'")
	panel.floor_stepper.plus.pressed.emit()
	panel.floor_stepper.plus.pressed.emit()
	check(sim.trade_post.coin_floor == floor_before + 10, "two [+] raise the coin floor by 10 (%d)" % sim.trade_post.coin_floor)
	world._update_hud()
	check(panel.floor_stepper.value_label.text == str(floor_before + 10), "the stepper shows the floor")
	panel.floor_stepper.minus.pressed.emit()
	check(sim.trade_post.coin_floor == floor_before + 5, "[−] lowers it by 5")
	sim.neighbors.set_trader(sim.neighbors.routes[0].id, -1)
	sim.workers[0].requested_role = "gatherer"
	world._update_hud()
	var pick := find_button(panel.routes_box, "Trader: none")
	check(pick != null and pick.disabled, "the assignment button explains when no Trader is available")
	sim.workers[0].requested_role = "trader"
	world._update_hud()
	pick = find_button(panel.routes_box, "Trader: none")
	check(pick != null and not pick.disabled, "a newly available Trader enables assignment")
	panel.routes_box.get_child(0).get_child(0).pressed.emit()
	world._update_hud()
	for i in 4:
		await process_frame
	check(panel.draft != null and panel.scroll.scroll_vertical > 0 and panel.scroll.get_global_rect().has_point(panel.editor_box.global_position + Vector2(4, 8)), "an unassigned route opens at the first editor row")
	world.set_management(false)
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

# --- a Trader skips a sale whose price fails the rule -----------------------------------------
func _trader_obeys_rule() -> void:
	var sim := make()
	open_village(sim, "ashforge")
	build_post(sim)
	sim.inventory.receive_worker("scrap", 60)
	trader(sim, 0)
	Build.stand_by(sim, [1, 2])
	var nb = sim.neighbors
	var target := int(nb.def("ashforge")["wants"]["scrap"]["target"])
	var pinned := target
	nb.places["ashforge"]["stock"]["scrap"] = pinned
	while nb.sell_word("ashforge", "scrap") == "high" and pinned < 2 * target - 10:
		pinned += 1
		nb.places["ashforge"]["stock"]["scrap"] = pinned
	check(nb.sell_word("ashforge", "scrap") != "high" and nb.room_for("ashforge", "scrap") > 0, "fixture: Ashforge pays a %s price for scrap and has room" % nb.sell_word("ashforge", "scrap"))
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
		{"village": "", "load": [{"good": "scrap", "up_to": 8}], "unload": []},
		{"village": "ashforge", "load": [], "unload": [{"good": "scrap", "keep": 0}]},
		{"village": "", "load": [], "unload": []}]})
	check(r["ok"], "fixture: Home → Ashforge sells scrap (%s)" % r["reason"])
	var cmd: Dictionary = RoutesPanel.rule_command(sim.trade_post, "sell", "scrap", "high")
	check(sim.apply(cmd)["ok"] and str(sim.trade_post.lists["scrap"]["rule"]) == "high", "the route card's command sets scrap to 'high only'")
	var coins: int = nb.coins
	var scrap: int = town_goods(sim, "scrap")
	var w = sim.workers[0]
	var post: Vector3 = nb.post("ashforge")
	var closest := INF
	var sold := 0
	sim.drain_events()
	for i in range(int(600.0 / sim.fixed_step)):
		sim.step()
		if sim.clock.ticks % sim.clock.ticks_per_day == 0:
			nb.places["ashforge"]["stock"]["scrap"] = pinned  # keep the price below 'high' (the village ate some)
		closest = minf(closest, Vector2(w.position.x - post.x, w.position.z - post.z).length())
		for e in sim.drain_events():
			if e.get("type") == "neighbor_trade" and e.get("good") == "scrap" and int(e.get("qty", 0)) < 0:
				sold += 1
	check(closest <= 1.0, "the Trader really reached the stall (%.1f m)" % closest)
	check(sold == 0 and nb.coins == coins and town_goods(sim, "scrap") == scrap, "10 minutes: no sale below 'high'; scrap and coins are unchanged (%d scrap, %d coins)" % [town_goods(sim, "scrap"), nb.coins])
	# The same route sells once the rule allows it (the fixture is live).
	sim.apply(RoutesPanel.rule_command(sim.trade_post, "sell", "scrap", "any"))
	check(not sim.trade_post.lists.has("scrap"), "'any' clears the rule line")
	var got := 0
	for i in range(int(600.0 / sim.fixed_step)):
		sim.step()
		for e in sim.drain_events():
			if e.get("type") == "neighbor_trade" and e.get("good") == "scrap" and int(e.get("qty", 0)) < 0:
				got += -int(e["qty"])
				coins += int(e["coins"])
		if got > 0:
			break
	check(got > 0 and nb.coins == coins and town_goods(sim, "scrap") == scrap - got, "with 'any' the Trader sells; scrap out equals the units paid for (%d)" % got)

# --- the coin floor stops Trader purchases ------------------------------------------------------
func _floor_stops_purchases() -> void:
	var sim := make()
	open_village(sim, "ashforge")
	build_post(sim)
	trader(sim, 0)
	Build.stand_by(sim, [1, 2])
	var nb = sim.neighbors
	nb.coins = 200
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
		{"village": "", "load": [], "unload": []},
		{"village": "ashforge", "load": [{"good": "metal", "up_to": 6, "until": 60}], "unload": []},
		{"village": "", "load": [], "unload": []}]})
	check(r["ok"], "fixture: Home → Ashforge buys metal (%s)" % r["reason"])
	check(sim.apply({"cmd": "market", "action": "floor", "value": 200})["ok"] and sim.trade_post.coin_floor == 200, "the stepper's command sets the floor to 200")
	var metal: int = town_goods(sim, "metal")
	var lowest: int = nb.coins
	var bought := 0
	sim.drain_events()
	for i in range(int(600.0 / sim.fixed_step)):
		sim.step()
		lowest = mini(lowest, nb.coins)
		for e in sim.drain_events():
			if e.get("type") == "neighbor_trade" and e.has("worker") and int(e.get("qty", 0)) > 0:
				bought += int(e["qty"])
	check(bought == 0 and lowest >= 200 and town_goods(sim, "metal") == metal, "10 minutes at floor 200: the Trader buys nothing and coins never drop below it")
	sim.apply({"cmd": "market", "action": "floor", "value": 150})
	var spent := 0
	for i in range(int(600.0 / sim.fixed_step)):
		sim.step()
		lowest = mini(lowest, nb.coins)
		for e in sim.drain_events():
			if e.get("type") == "neighbor_trade" and e.has("worker") and int(e.get("qty", 0)) > 0:
				bought += int(e["qty"])
				spent -= int(e["coins"])
		if bought > 0 and sim.workers[0].cargo == 0 and sim.workers[0].trade_leg.is_empty():
			break
	check(bought > 0 and lowest >= 150 and nb.coins == 200 - spent, "at floor 150 it buys with the 50 above the floor only (%d metal for %d coins)" % [bought, spent])
	check(town_goods(sim, "metal") == metal + bought, "every unit bought reaches the town (conserved)")

# --- visitors are off in R1 ---------------------------------------------------------------------
func _no_visitors() -> void:
	var sim := make()
	open_village(sim, "greenrow")
	build_post(sim)
	sim.inventory.receive_worker("planks", 60)
	sim.apply({"cmd": "market", "action": "rule", "good": "planks", "mode": "sell", "keep": 10, "rule": "any"})
	sim.neighbors.friendship["greenrow"] = 150
	check(sim.neighbors.friend_level("greenrow") >= 1 and sim.neighbors.trade_slots() > 0, "fixture: a Friendly village and a Trading post")
	var seen := 0
	var planks: int = sim.inventory.available("planks")
	sim.drain_events()
	for d in range(5):
		sim.clock.ticks = (sim.clock.day_index() + 1) * sim.clock.ticks_per_day - 1
		for i in range(200):
			sim.step()
			for e in sim.drain_events():
				if str(e.get("type", "")) in ["visitor_coming", "visitor"]:
					seen += 1
	check(sim.clock.day_index() >= 5, "five dawns passed (day %d)" % sim.clock.day_index())
	check(sim.trade_post.visitors.is_empty() and seen == 0 and sim.inventory.available("planks") == planks, "no visitor walks in during R1 (and no planks leave)")
	check(not sim.trade_post.visitors_enabled(), "data/trade.json keeps visitors off")
	# The visitor code is kept: with the flag on, the same fixture would send one.
	sim.trade_post.cfg = sim.trade_post.cfg.duplicate(true)
	sim.trade_post.cfg["visitors"]["enabled"] = true
	sim.trade_post.on_day()
	check(sim.trade_post.visitors.size() == 1, "the kept visitor code still runs when the flag is on")

# --- save and load keep the rule and the floor (no schema change) --------------------------------
func _save_round_trip() -> void:
	var cfg := Config.load_data()
	var world := MAIN.instantiate() as World
	world.save_path = "user://stage2-trade-save.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await process_frame
	var sim = world.sim
	check(sim.apply(RoutesPanel.rule_command(sim.trade_post, "sell", "planks", "fair"))["ok"], "fixture: planks fair or better")
	check(sim.apply({"cmd": "market", "action": "floor", "value": 35})["ok"], "fixture: floor 35")
	var data := Save.capture(world)
	check(int(data["schema"]) == Save.VERSION, "the save keeps the current schema (%d)" % int(data["schema"]))
	sim.trade_post.lists.clear()
	sim.trade_post.coin_floor = 0
	var staged := Save.decode(data.duplicate(true), cfg)
	check(not staged.is_empty(), "the save decodes")
	if not staged.is_empty():
		world._restore_session(staged)
	var post = world.sim.trade_post
	check(str(post.rule_of("planks")["rule"]) == "fair" and str(post.rule_of("planks")["mode"]) == "off" and post.coin_floor == 35, "the price rule and the floor survive save and load (%s, %d)" % [str(post.rule_of("planks")), post.coin_floor])
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame

func _route_income() -> void:
	var sim := make()
	var nb=sim.neighbors
	open_village(sim,"ashforge")
	build_post(sim)
	sim.inventory.receive_worker("scrap",60)
	trader(sim,0)
	Build.stand_by(sim,[1,2])
	var route := {"stops":[{"village":"","load":[{"good":"scrap","up_to":4,"floor":10}],"unload":[]},
		{"village":"ashforge","load":[],"unload":[{"good":"scrap","keep":0}]},{"village":"","load":[],"unload":[]}],"trader_id":0}
	var result: Dictionary = nb.save_route(route)
	var price: int = nb.sale_proceeds("ashforge",0,"scrap",4)
	var before := sim.state_digest()
	var quote := preload("res://scripts/sim/sim_trader.gd").preview(sim,route,0)
	check(quote.contains("+%d coins" % price) and sim.state_digest()==before,"route preview matches current price and makes no transfers")
	var changed := false
	var start: int = nb.coins
	for tick in 1800:
		sim.step()
		if not changed and not sim.workers[0].trade_leg.is_empty():
			nb.coins+=100
			changed=true
		if nb.route_report(result.id).trips>0:
			break
	var report: Dictionary=nb.route_report(result.id)
	check(changed and report.trips==1 and report.coins==nb.coins-start-100 and report.coins>0,"trip excludes unrelated treasury changes")
	nb.record_trip(999,8,4,20.0)
	nb.record_trip(999,-3,1,40.0)
	check(is_equal_approx(nb.route_report(999).net_per_minute,5.0),"earnings use total coins over total travel time")
	var draft = preload("res://scripts/ui/route_draft.gd").from_route(nb.route_by_id(result.id))
	for tick in 1800:
		sim.step()
		if sim.workers[0].cargo > 0 and sim.workers[0].trade_leg.get("phase")=="village":
			break
	var worker = sim.workers[0]
	var carried: int = worker.cargo
	var balance: int = nb.coins
	draft.home_up_to = 2
	sim.apply(draft.command())
	check(carried>0 and nb.route_report(result.id).trips==0 and sim.job_board.trade_status(worker).contains("Route changed"),"route edit clears old results and flags the previous destination")
	for tick in 1800:
		sim.step()
		if worker.trade_leg.is_empty():
			break
	check(worker.trade_leg.is_empty() and worker.cargo==carried and nb.coins==balance,"old waypoint cannot trigger a sale under new instructions")
	draft.trader = -1
	sim.apply(draft.command())
	check(nb.route_of(0).is_empty(),"saving an unassigned route releases its previous Trader")
