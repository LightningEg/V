extends SceneTree
## Trade that runs by itself (owner, 2026-12-23: "I just build trading post, set how many traders, and when to buy or
## sell in terms of price fair or not"): the price wish holds for every unit at the stall, prices ebb and flow from
## the seed alone, the number of Traders holds, old saves go on as they were. Desktop / headless.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Dealer = preload("res://scripts/sim/sim_dealer.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const MAIN = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/core/session_save.gd")
const SAVE_PATH := "user://round2_trade_tests.dat"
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

func make(seed_value: int, people: int, stock: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	for good in Ledger.KINDS: # only what is chosen by hand is looked at here
		sim.dealer.says[good] = {"sell": 0}
	sim.dealer.floor_all = 4
	sim.inventory.set_holder_capacity("hq", 5000)
	for good in ["wood", "scrap", "food", "planks", "metal", "fuel"]:
		sim.inventory.receive_worker(good, stock, "hq")
	for i in people:
		sim.debug_admit_survivor()
	return sim

## Sold above 4 (as long as nothing else is said) from this price on.
func sell(sim, good: String, level: int) -> bool:
	return deal(sim, {"action": "say", "good": good, "side": "sell", "value": level})["ok"] and (sim.dealer.tops.has(good) or deal(sim, {"action": "mark", "good": good, "mark": "top", "value": 4})["ok"])

func post(sim) -> void:
	for y in range(8, 22):
		for x in range(8, 22):
			if sim.settlement.place("trading_post", Vector2i(x, y), false):
				sim.sync_sites()
				sim.finish_site(sim.site_ids()[0]) if not sim.site_ids().is_empty() else sim.dealer.post_ready()
				for id in ["timberhold", "ashforge", "greenrow"]:
					if not sim.neighbors.opened(id):
						sim.neighbors.open_stall(id)
				return

func deal(sim, more: Dictionary) -> Dictionary:
	return sim.apply({"cmd": "deal"}.merged(more))

func _run() -> void:
	_prices()
	_wish()
	_stall()
	_people()
	_kept()
	_saves()
	await _page()
	print("Trade by itself: %s" % ("ok/all %d" % n if fail == 0 else "%d of %d failed" % [fail, n]))
	quit(1 if fail else 0)

func _prices() -> void:
	var a := make(5, 0, 0)
	var b := make(5, 0, 0)
	var low := 9.0
	var high := 0.0
	var same := true
	var bounds := true
	var free := false
	var step := 0.0
	var before := 0.0
	for t in 720: # an hour of game time
		a.clock.ticks = t * 50
		b.clock.ticks = t * 50
		var now: float = a.neighbors.ebb("greenrow", "planks")
		same = same and now == b.neighbors.ebb("greenrow", "planks")
		low = minf(low, now)
		high = maxf(high, now)
		step = maxf(step, absf(now - before)) if t > 0 else 0.0
		before = now
		for id in ["timberhold", "ashforge", "greenrow"]:
			for good in a.neighbors.def(id)["sells"].keys() + a.neighbors.def(id)["wants"].keys():
				for stock in [0, int(a.neighbors._row(id, good)["target"]), 2 * int(a.neighbors._row(id, good)["target"])]:
					var f: float = a.neighbors._factor(id, good, stock)
					bounds = bounds and f >= 0.45 and f <= 1.6
					free = free or a.neighbors.sell_price_at(id, good, stock) >= a.neighbors.buy_price_at(id, good, stock)
	check(same, "the same seed and the same moment give the same price")
	check(low < 0.85 and low >= 0.7 and high > 1.15 and high <= 1.3 and step < 0.05, "prices rise and fall gently (%.2f-%.2f, at most %.3f in 5 seconds)" % [low, high, step])
	check(bounds, "and the store of a village moves them only so far")
	check(not free, "no village pays more for a good than it asks for it")

func _wish() -> void:
	var sim := make(2, 6, 200)
	post(sim)
	check(sell(sim, "planks", 3) and sim.dealer.said("planks", "sell") == 3 and sim.dealer.traders().size() == 1, "planks are sold at a normal price or better and somebody goes")
	check(sell(sim, "planks", 4) and sim.dealer.sell_above("planks") == 4, "the price changes alone")
	check(not deal(sim, {"action": "say", "good": "planks", "side": "sell", "value": 9})["ok"], "an unknown price is refused")
	sell(sim, "scrap", 3)
	deal(sim, {"action": "mark", "good": "metal", "mark": "floor", "value": 260})
	deal(sim, {"action": "say", "good": "metal", "side": "buy", "value": 3})
	var worst := {"planks": 9.0, "scrap": 9.0, "metal": 0.0}
	var units := {}
	var friends := {}
	var coins := 0
	for i in 14400: # twelve days
		for id in sim.neighbors.order:
			friends[id] = sim.neighbors.friend_level(id)
		sim.step()
		for e in sim.drain_events():
			if e["type"] in ["neighbor_trade", "order_done"]:
				coins += int(e["coins"])
			if e["type"] == "neighbor_trade":
				var good := str(e["good"])
				var each: float = absf(float(e["coins"]) / float(e["qty"])) / float(sim.neighbors.usual_here(e["id"], good, good != "metal"))
				if sim.neighbors.friend_level(e["id"]) != friends[e["id"]]: # it became a friend with this very sale
					continue
				worst[good] = minf(worst[good], each) if good != "metal" else maxf(worst[good], each)
				units[good] = int(units.get(good, 0)) - int(e["qty"])
	check(int(units.get("planks", 0)) >= 10 and worst["planks"] > 1.05, "planks went only at a high price (%d, never under %.2f of the usual one)" % [int(units.get("planks", 0)), worst["planks"]])
	check(int(units.get("scrap", 0)) >= 50 and worst["scrap"] >= 0.85, "scrap at least at a normal one (%d, %.2f)" % [int(units.get("scrap", 0)), worst["scrap"]])
	check(int(units.get("metal", 0)) <= -15 and worst["metal"] <= 1.15, "metal was bought, never dear (%d, %.2f)" % [-int(units.get("metal", 0)), worst["metal"]])
	check(sim.neighbors.coins == coins and coins >= Dealer.PURSE, "the coins are exactly what the stalls paid and took, the purse stays (%d)" % coins)

## Somebody arrives and finds the price worse than wished: nothing is sold, everything comes home.
func _stall() -> void:
	var sim := make(3, 5, 60)
	post(sim)
	for id in ["timberhold", "ashforge", "greenrow"]:
		sim.neighbors.places[id]["stock"]["planks"] = 0
	sell(sim, "planks", 3)
	var went := false
	var home: int = sim.inventory.stock_of("planks")
	for i in 1200:
		sim.step()
		if sim.workers.any(func(w): return w.cargo_kind == "planks" and str(w.trade_leg.get("phase", "")) == "village"):
			went = true
			break
	for id in ["greenrow"]:
		sim.neighbors._take_in(id, "planks", 60)
	sell(sim, "planks", 5)
	sim.drain_events()
	check(went and sim.dealer.state("planks") == "Selling 8", "he is on the way with planks")
	for i in 1500:
		sim.step()
	check(not sim.drain_events().any(func(e): return e["type"] == "neighbor_trade") and sim.inventory.stock_of("planks") == home, "the price is worse than wished: all planks are home again (%d)" % sim.inventory.stock_of("planks"))
	check(sim.dealer.state("planks") == "Waits for a better price", "and the row says why (%s)" % sim.dealer.state("planks"))
	sell(sim, "planks", 1)
	check(sim.dealer.state("planks") in ["Goes next", "Waits for a better price", "They have enough"] and sim.trade_post.sell_limit("greenrow", "planks", 2) == 2, "at any price they may go")

func _people() -> void:
	var sim := make(4, 8, 60)
	post(sim)
	check(deal(sim, {"action": "crew", "value": 2})["ok"] and sim.dealer.traders().size() == 2, "two Traders before anything is chosen")
	sim.autostaff.set_enabled(true)
	for i in 1300:
		sim.step()
	check(sim.dealer.traders().size() == 2 and sim.autostaff.enabled, "automatic jobs do not take them away")
	sim.apply({"cmd": "jobs", "action": "count", "job": "trader", "delta": -1})
	check(sim.dealer.traders().size() == 1 and sim.dealer.crew == 1, "the People page changes the same number")
	deal(sim, {"action": "crew", "value": 0})
	sell(sim, "planks", 3)
	check(sim.dealer.traders().is_empty() and sim.dealer.state("planks") == "No Traders", "none stays none")

func _kept() -> void:
	var sim := make(6, 6, 20)
	post(sim)
	sell(sim, "planks", 1)
	check(sim.dealer.spare("planks") == sim.inventory.stock_of("planks") - 4, "a few stay at home by themselves (%d may go)" % sim.dealer.spare("planks"))
	var id: String = "greenrow"
	sim.village_orders.open[id] = {"lines": [{"good": "planks", "need": 9, "done": 0}], "accepted": true, "gifts": 1, "credit": 0}
	check(sim.dealer.spare("planks") == sim.inventory.stock_of("planks") - 13, "what an accepted order wants is not sold (%d)" % sim.dealer.spare("planks"))
	check(sim.trade_post.coin_floor == Dealer.PURSE, "a small purse is kept")

func _saves() -> void:
	var old := {"goods": {"scrap": {"side": "sell", "at": 15}, "metal": {"side": "buy", "at": 25}}, "crew": 1}
	check(Dealer.valid_data(old, Ledger.KINDS), "a save from before is valid")
	var sim := make(4, 4, 60)
	sim.dealer.restore(old)
	check(sim.dealer.said("scrap", "sell") == 1 and sim.dealer.sell_above("scrap") == 15 and sim.dealer.said("metal", "buy") == 1 and sim.dealer.floor_of("metal") == 25 and sim.dealer.crew == 1, "it goes on as it was: any price, the same numbers")
	var again: Dictionary = sim.dealer.snapshot()
	check(Dealer.valid_data(again, Ledger.KINDS), "and saves well")
	again["says"]["scrap"]["sell"] = 9
	check(not Dealer.valid_data(again, Ledger.KINDS) and not Dealer.valid_data({"goods": {}, "crew": 0, "today": {"day": 0, "coins": 0, "goods": {"gold": 1}}}, Ledger.KINDS), "a broken one is refused")

## The page: Sell on the row, and it runs; the whole game saves and loads with it.
func _page() -> void:
	var world = MAIN.instantiate()
	world.autosave_enabled = false
	world.save_path = SAVE_PATH
	Save.clear(SAVE_PATH)
	root.add_child(world)
	for i in 3:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	var sim = world.sim
	for i in 4:
		sim.debug_admit_survivor()
	for good in ["planks", "wood", "scrap"]:
		sim.inventory.receive_worker(good, 14, "hq")
	post(sim)
	world.set_management(true, "routes")
	var page = world.routes_panel
	for i in 60:
		await process_frame
		if page.goods_box.has_node("Good_planks"):
			break
	var tap := func(path: String, button: String):
		(page.goods_box.get_node("Good_planks").find_child(path, true, false) if path != "" else page.goods_box.get_node("Good_planks")).find_child(button, true, false).pressed.emit()
		for i in 6:
			await process_frame
	await tap.call("", "Open")
	var row: Node = page.goods_box.get_node("Good_planks")
	check(row.find_child("SellRule", true, false) != null and row.find_child("ByHand", true, false) != null and row.find_child("State", true, false).text != "", "a tap on a good opens its two rules and buying by hand")
	await tap.call("SellRule", "Level_4")
	check(sim.dealer.said("planks", "sell") == 4 and sim.shelf.sells, "High or better")
	await tap.call("BuyRule", "Switch")
	check(sim.dealer.said("planks", "buy") == 3, "buying switched on begins at Normal or better")
	var before: int = sim.shelf.floor_of("planks")
	page.goods_box.get_node("Good_planks").find_child("BuyRule", true, false).find_child("Number", true, false).plus.pressed.emit()
	for i in 6:
		await process_frame
	check(sim.shelf.floor_of("planks") > before, "one more")
	sim.neighbors.coins = 500
	for i in 6:
		await process_frame
	var had: int = sim.inventory.stock_of("planks")
	await tap.call("RightNow", "Pay")
	check(sim.inventory.stock_of("planks") >= had + 10 and sim.neighbors.coins < 500, "ten planks right now")
	await tap.call("From_timberhold", "Pay")
	check(sim.dealer.owed() == 10, "ten more from Timberhold, a Trader goes")
	page.tabs.get_node("Tab_villages").pressed.emit()
	for i in 40:
		await process_frame
	check(page.orders_box.visible and not page.goods_box.visible and page.orders_box.get_child_count() > 0, "the villages have a tab of their own")
	var kept: Dictionary = sim.dealer.snapshot()
	check(world.save_checkpoint(SAVE_PATH) and world.load_checkpoint(SAVE_PATH) and world.sim.dealer.snapshot() == kept, "the game saves and loads with it")
	Save.clear(SAVE_PATH)
	world.queue_free()
	await process_frame
