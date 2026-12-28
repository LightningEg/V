extends SceneTree
## Two rules for every good (owner, 2026-12-28): buy when it is below this number and the price is this or better, sell when
## it is above that number and the price is that or better. Prices have five levels, no village is ever sold out, quotes of all villages when buying by hand, and
## somebody buys every raw good. Goods and coins stay conserved. Simulation only; desktop / headless.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Dealer = preload("res://scripts/sim/sim_dealer.gd")
const Neighbors = preload("res://scripts/sim/sim_neighbors.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const ALL := ["timberhold", "ashforge", "greenrow", "stonewatch", "highfort", "lastport"]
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

func make(seed_value: int, people: int, stock: int, open: Array = ALL) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.shelf.sells = false
	sim.inventory.set_holder_capacity("hq", 5000)
	for good in ["wood", "scrap", "food", "planks", "fuel", "metal"]:
		sim.inventory.receive_worker(good, 200, "hq")
	for i in people:
		sim.debug_admit_survivor()
	for y in range(8, 22):
		for x in range(8, 22):
			if sim.neighbors.trade_slots() == 0 and sim.settlement.place("trading_post", Vector2i(x, y), false):
				sim.sync_sites()
				sim.finish_site(sim.site_ids()[0]) if not sim.site_ids().is_empty() else sim.dealer.post_ready()
	for good in Ledger.KINDS: # a bare store, but for what the test wants
		sim.inventory.transact({good: sim.inventory.available(good)}, {}) if sim.inventory.available(good) > 0 else true
	for good in ["wood", "scrap", "food", "planks", "fuel"]:
		sim.inventory.receive_worker(good, stock, "hq")
	for id in open:
		if not sim.neighbors.opened(id):
			sim.neighbors.open_stall(id)
	return sim

func deal(sim, more: Dictionary) -> Dictionary:
	return sim.apply({"cmd": "deal"}.merged(more))

func all_of(sim, good: String) -> int:
	var total: int = sim.inventory.stock_of(good) + int(sim.inventory.cargo_snapshot().get(good, 0))
	for w in sim.workers:
		total += w.cargo if w.cargo_kind == good else 0
	return total

func _run() -> void:
	_levels()
	_never_empty()
	_marks()
	_both()
	_stock_up()
	_by_hand()
	_by_hand_trouble()
	_now()
	_site()
	_no_resale()
	_raw()
	_saves()
	print("Trade: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func _levels() -> void:
	var seen := {true: {}, false: {}}
	var sim := make(3, 0, 0)
	var nb = sim.neighbors
	var steady := true
	for t in 400:
		sim.clock.ticks = t * 240
		nb.refill()
		if t % 5 == 0:
			nb.on_day()
		for id in nb.order:
			for side in ["wants", "sells"]:
				for good in nb.def(id)[side]:
					var level: int = nb.deal_level(id, good, side == "wants")
					seen[side == "wants"][level] = int(seen[side == "wants"].get(level, 0)) + 1
					steady = steady and nb.deal_level(id, good, side == "wants", 30) <= level
	check(["2", "3", "4", "5"].all(func(l): return int(seen[true].get(int(l), 0)) > 200 and int(seen[false].get(int(l), 0)) > 200), "Low to Amazing all come up by themselves (sell %s, buy %s)" % [seen[true], seen[false]])
	check(int(seen[true][5]) < int(seen[true][3]) and int(seen[false][5]) < int(seen[false][3]), "Normal more often than Amazing")
	check(steady, "more units never make a price better")
	nb.places["ashforge"]["stock"]["metal"] = 0
	nb._take_in("greenrow", "planks", 300)
	check(nb.deal_level("greenrow", "planks", true) == 1, "a village flooded with planks pays Very low")
	check(Neighbors.level_word(5, true) == "Amazing" and Neighbors.level_word(5, false) == "Amazing" and Neighbors.level_word(1, false) == "Very high" and Neighbors.level_word(1, true) == "Very low", "the best word is the same both ways")

func _never_empty() -> void:
	var sim := make(1, 4, 0)
	var nb = sim.neighbors
	nb.coins = 1000000
	var first: int = nb.buy_price("ashforge", "metal")
	check(deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": 100})["ok"], "100 metal at once from a village that makes 3 a day")
	var after: int = nb.buy_price("ashforge", "metal")
	check(after > first * 2 and nb.deal_level("ashforge", "metal", false) == 1, "the price climbed instead (%d to %d)" % [first, after])
	for i in 1800:
		sim.step()
	check(nb.buy_price("ashforge", "metal") <= ceili(first * 1.8), "three minutes later it is nearly back (%d)" % nb.buy_price("ashforge", "metal"))
	check(not deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": 100000})["ok"], "but not without any limit")

func _marks() -> void:
	var sim := make(2, 4, 100)
	var top: int = sim.shelf.top("planks")
	check(deal(sim, {"action": "mark", "good": "planks", "mark": "top", "value": 40})["ok"] and sim.dealer.sell_above("planks") == 40 and sim.shelf.top("planks") == top, "sold above 40, the machines go on as before")
	check(deal(sim, {"action": "mark", "good": "planks", "mark": "floor", "value": 60})["ok"] and sim.shelf.floor_of("planks") == 60 and sim.dealer.sell_above("planks") == 60, "buying below 60 lifts it: nothing is bought to be sold again")
	check(deal(sim, {"action": "mark", "good": "planks", "mark": "top", "value": 20})["ok"] and sim.shelf.floor_of("planks") == 20, "and the other way round")
	deal(sim, {"action": "mark", "good": "planks", "mark": "top", "value": 5000})
	sim.dealer.say("planks", "sell", 1)
	sim.shelf.sells = true
	check(sim.job_board.base_limit("planks") > 5000, "above a number higher than the machines make: they make that much")
	sim.shelf.sells = false
	deal(sim, {"action": "mark", "good": "planks", "mark": "top", "value": -1})
	deal(sim, {"action": "mark", "good": "planks", "mark": "floor", "value": -1})
	check(sim.dealer.sell_above("planks") == sim.job_board.stop_at("planks") and sim.shelf.is_auto("planks", "floor"), "and back to what the game works out")
	check(not deal(sim, {"action": "mark", "good": "gold", "mark": "floor", "value": 1})["ok"] and not deal(sim, {"action": "mark", "good": "wood", "mark": "floor", "value": -2})["ok"] and not deal(sim, {"action": "say", "good": "wood", "side": "sell", "value": 6})["ok"], "nonsense is refused")
	check(not deal(sim, {"action": "say", "good": "steel", "side": "buy", "value": 1})["ok"], "nobody sells steel: Traders cannot bring it")
	sim.inventory.set_holder_capacity("hq", 20000)
	check(deal(sim, {"action": "say", "good": "metal", "side": "buy", "value": 3})["ok"] and sim.dealer.floor_of("metal") == Dealer.BUY_BELOW, "buying begins with a small number, also in a huge store")

## Metal up to the floor, planks above the ceiling, at the same time and by themselves.
func _both() -> void:
	var sim := make(4, 6, 200)
	sim.shelf.sells = true
	for good in ["wood", "scrap", "food", "fuel"]:
		deal(sim, {"action": "say", "good": good, "side": "sell", "value": 0})
	deal(sim, {"action": "mark", "good": "planks", "mark": "top", "value": 60})
	deal(sim, {"action": "mark", "good": "metal", "mark": "floor", "value": 15})
	check(sim.inventory.stock_of("metal") == 0 and sim.dealer.state("metal") == "Fine", "a number alone spends no coins")
	deal(sim, {"action": "say", "good": "metal", "side": "buy", "value": 2})
	sim.neighbors.coins = 1000
	sim.drain_events()
	var before := {}
	for good in ["planks", "metal", "wood"]:
		before[good] = all_of(sim, good)
	var moved := {}
	var coins := 1000
	var states := {}
	for i in 9000: # fifteen minutes
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "neighbor_trade":
				coins += int(e["coins"])
				moved[e["good"]] = int(moved.get(e["good"], 0)) + int(e["qty"])
		for good in ["planks", "metal"]:
			states[sim.dealer.state(good).rstrip(" 0123456789")] = true
	check(sim.inventory.stock_of("metal") == 15 and int(moved.get("metal", 0)) == 15, "Traders bought up to the number and stopped (%d, bought %d)" % [sim.inventory.stock_of("metal"), int(moved.get("metal", 0))])
	check(sim.inventory.stock_of("planks") >= 60 and int(moved.get("planks", 0)) < -90, "and sold down to the other, not deeper (%d left, %d sold)" % [sim.inventory.stock_of("planks"), -int(moved.get("planks", 0))])
	check(not moved.has("wood"), "what is kept is not sold")
	check(sim.neighbors.coins == coins, "the coins are what the stalls paid and took")
	check(all_of(sim, "planks") == before["planks"] + int(moved["planks"]) and all_of(sim, "metal") == int(moved["metal"]), "nothing appeared or vanished")
	check(states.has("Bringing") and states.has("Selling") and states.has("Fine"), "the page said Bringing, Selling and Fine (%s)" % str(states.keys()))
	sim.inventory.transact({"metal": 10}, {})
	for i in 3000:
		sim.step()
	check(sim.inventory.stock_of("metal") == 15, "used up, it is brought again")

## Only while the price is the named one or better, for every single unit.
func _stock_up() -> void:
	var sim := make(5, 6, 200)
	sim.shelf.sells = true
	for good in ["wood", "scrap", "food", "fuel"]:
		deal(sim, {"action": "say", "good": good, "side": "sell", "value": 0})
	deal(sim, {"action": "mark", "good": "planks", "mark": "top", "value": 50})
	deal(sim, {"action": "say", "good": "planks", "side": "sell", "value": 5})
	check(sim.dealer.spare("planks") == 150, "all above 50 may go")
	var worst := 5
	var sold := 0
	var waited := false
	sim.drain_events()
	for i in 9000:
		sim.step()
		waited = waited or i % 50 == 0 and sim.dealer.state("planks") == "Waits for a better price"
		for e in sim.drain_events():
			if e["type"] == "neighbor_trade" and e["good"] == "planks":
				sold -= int(e["qty"])
				var each: float = float(e["coins"]) / -float(e["qty"]) / float(sim.neighbors.usual_here(e["id"], "planks", true))
				worst = mini(worst, 5 if each >= 1.15 else 1)
	check(sold > 0 and worst == 5 and waited, "%d sold, all at Amazing, and it waited in between" % sold)
	check(sim.inventory.stock_of("planks") >= 50, "never below the number")
	var dear := {}
	for level in [1, 4]: # the same town and the same time
		var town := make(6, 6, 0)
		town.neighbors.coins = 5000
		deal(town, {"action": "mark", "good": "metal", "mark": "floor", "value": 60})
		deal(town, {"action": "say", "good": "metal", "side": "buy", "value": level})
		for i in 6000:
			town.step()
		dear[level] = [town.inventory.stock_of("metal"), float(5000 - town.neighbors.coins) / maxf(1.0, town.inventory.stock_of("metal"))]
	check(dear[4][0] > 8 and dear[4][0] < dear[1][0] and dear[4][1] < dear[1][1], "Low or better buys less and cheaper than any price (%d at %.1f, %d at %.1f)" % [dear[4][0], dear[4][1], dear[1][0], dear[1][1]])

func _by_hand() -> void:
	var sim := make(7, 4, 0)
	var nb = sim.neighbors
	nb.coins = 1000
	var list: Array = sim.dealer.quotes("metal", 10)
	check(list.size() >= 3 and range(list.size() - 1).all(func(i): return int(list[i]["sum"]) <= int(list[i + 1]["sum"])), "a price from every village that sells it, the cheapest first (%s)" % str(list.map(func(r): return [r["name"], r["each"], r["seconds"]])))
	var pick: Dictionary = list[0]
	check(deal(sim, {"action": "buy_at", "id": pick["id"], "good": "metal", "qty": 10})["ok"] and nb.coins == 1000 - int(pick["sum"]), "what stood there is what was paid (%d)" % int(pick["sum"]))
	check(sim.dealer.traders().size() >= 1 and sim.dealer.state("metal") == "Bringing 10", "a Trader goes for it")
	var took := -1.0
	for i in 6000:
		sim.step()
		if sim.inventory.stock_of("metal") >= 10:
			took = i / 10.0
			break
	check(took > 0.0 and nb.coins == 1000 - int(pick["sum"]) and sim.dealer.errands.is_empty(), "all ten are here, nothing more was paid")
	check(took > 0.4 * int(pick["seconds"]) and took < 1.6 * int(pick["seconds"]) + 10.0, "after about the time it said (%d s, took %.0f s)" % [int(pick["seconds"]), took])
	for i in 600:
		sim.step()
	check(sim.inventory.stock_of("metal") == 10, "and no more than that")

func _by_hand_trouble() -> void:
	var sim := make(8, 4, 0)
	var nb = sim.neighbors
	nb.coins = 5
	check(not deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": 5})["ok"] and nb.coins == 5 and sim.dealer.errands.is_empty(), "too few coins: nothing happens")
	nb.coins = 5000
	check(not deal(sim, {"action": "buy_at", "id": "ashforge", "good": "wood", "qty": 5})["ok"] and not deal(sim, {"action": "buy_at", "id": "nowhere", "good": "metal", "qty": 5})["ok"] and not deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": -5})["ok"] and nb.coins == 5000, "what they do not sell, nobody or less than nothing: refused")
	sim.inventory.set_holder_capacity("hq", sim.inventory.stock_total() + 8)
	var room: int = sim.inventory.free_storage()
	check(not deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": room + 1})["ok"] and deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": room})["ok"] and not deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": 1})["ok"], "no more than there is room for, what is on its way counted")
	sim.inventory.set_holder_capacity("hq", 5000)
	deal(sim, {"action": "crew", "value": 0})
	check(sim.dealer.quotes("metal", 1)[0]["problem"] == "No Traders." and sim.dealer.state("metal") != "Bringing %d" % room, "without Traders the page says so")
	for i in 600:
		sim.step()
	deal(sim, {"action": "crew", "value": 1})
	for i in 4000:
		sim.step()
	check(sim.inventory.stock_of("metal") == room and sim.dealer.errands.is_empty(), "a Trader again: it comes after all (%d)" % sim.inventory.stock_of("metal"))
	# The post is pulled down while something is paid.
	var before: int = nb.coins
	deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": 3})
	var paid: int = before - nb.coins
	for b in sim.settlement.buildings.duplicate():
		if b["kind"] == "trading_post":
			sim.settlement.buildings.erase(b)
	sim.dealer._give_back()
	check(paid > 0 and nb.coins == before and sim.dealer.errands.is_empty(), "no Trading post any more: the coins come back (%d)" % paid)

func _now() -> void:
	var sim := make(9, 2, 0)
	sim.neighbors.coins = 100
	var each: int = sim.dealer.now_price("metal", 1)
	check(sim.dealer.quotes("metal", 1).all(func(r): return int(r["each"]) < each), "Right now is dearer than any village (%d)" % each)
	check(deal(sim, {"action": "buy_now", "good": "metal", "qty": 2})["ok"] and sim.inventory.stock_of("metal") == 2 and sim.neighbors.coins == 100 - 2 * each, "it is here at once")
	check(not deal(sim, {"action": "buy_now", "good": "metal", "qty": 20})["ok"] and not deal(sim, {"action": "buy_now", "good": "metal", "qty": 0})["ok"] and sim.inventory.stock_of("metal") == 2, "not without coins, and not nothing")
	check(int(sim.dealer.day_so_far()["goods"].get("metal", 0)) == 2, "it counts as traded today")

## Owner: "Donot do arbitrage". What was bought is for the town, and Traders do not sell it on.
func _no_resale() -> void:
	var sim := make(8, 1, 0)
	for g in sim.inventory.KINDS:
		sim.dealer.says[g] = {"sell": 0}
	var have: int = sim.inventory.available("planks")
	if have > 0:
		sim.inventory.transact({"planks": have}, {})
	sim.neighbors.coins = 900
	deal(sim, {"action": "say", "good": "planks", "side": "sell", "value": 1})
	deal(sim, {"action": "mark", "good": "planks", "mark": "top", "value": 0})
	check(deal(sim, {"action": "buy_now", "good": "planks", "qty": 20})["ok"], "20 planks bought")
	check(sim.dealer.spare("planks") == 0 and sim.dealer.state("planks") == "Bought, not sold on", "they are not sold on, and it says so (%s)" % sim.dealer.state("planks"))
	sim.inventory.receive_worker("planks", 6, "hq")
	check(sim.dealer.spare("planks") == 6, "the 6 the town made are sold (%d)" % sim.dealer.spare("planks"))
	var spare: int = sim.dealer.spare("planks")
	check(deal(sim, {"action": "buy_at", "id": "timberhold", "good": "planks", "qty": 10})["ok"] and sim.dealer.spare("planks") == spare, "what is still on its way holds back nothing of the town's own (%d)" % sim.dealer.spare("planks"))
	sim.dealer._give_back() # nothing: there is a Trading post
	sim.dealer.bought["planks"] = 20
	sim.dealer.errands = []
	sim.dealer.use_up()
	sim.construction_consumed["planks"] = int(sim.construction_consumed.get("planks", 0)) + 8
	sim.dealer.use_up()
	check(int(sim.dealer.bought["planks"]) == 12, "what is built with comes out of the bought ones first (%d)" % int(sim.dealer.bought.get("planks", 0)))
	var kept: Dictionary = sim.dealer.snapshot()
	check(sim.dealer.valid_data(kept, sim.inventory.KINDS) and int(kept["bought"]["planks"]) == 12, "saved")
	kept["bought"]["planks"] = -1
	check(not sim.dealer.valid_data(kept, sim.inventory.KINDS), "a broken number is refused")

## A building waits for goods: coins buy exactly what is short.
func _site() -> void:
	var sim := make(10, 3, 0)
	sim.neighbors.coins = 5000
	var id := ""
	for y in range(8, 22):
		for x in range(8, 22):
			if id == "" and sim.settlement.place_or_plan("warehouse", Vector2i(x, y), false, []) != "":
				id = str(sim.settlement.plans[0]["id"]) if not sim.settlement.plans.is_empty() else "started"
	var lacks: Dictionary = sim.dealer.site_lacks(id)
	check(not lacks["goods"].is_empty() and int(lacks["coins"]) > 0, "a Warehouse waits for %s" % str(lacks["goods"]))
	sim.neighbors.coins = 1
	check(not deal(sim, {"action": "buy_site", "id": id})["ok"] and sim.neighbors.coins == 1, "too few coins: nothing is bought")
	sim.neighbors.coins = 5000
	check(deal(sim, {"action": "buy_site", "id": id})["ok"] and sim.neighbors.coins == 5000 - int(lacks["coins"]) and lacks["goods"].keys().all(func(good): return sim.inventory.stock_of(good) >= int(lacks["goods"][good])), "all of it for %d coins, into the store" % int(lacks["coins"]))
	for i in 100:
		sim.step()
	check(sim.settlement.plans.is_empty(), "and it begins")
	check(not deal(sim, {"action": "buy_site", "id": id})["ok"] and not deal(sim, {"action": "buy_site", "id": "nothing"})["ok"], "a second tap buys nothing")

func _raw() -> void:
	for land in [0, 7, 33]:
		var sim := make(land, 0, 0)
		var none: Array = ["wood", "scrap", "food", "stone", "flax", "sulphur"].filter(func(good): return not ALL.any(func(id): return sim.neighbors.def(id)["wants"].has(good)))
		check(none.is_empty(), "somebody buys every raw good (seed %d) %s" % [land, none])
	# A town with nothing but wood lives from it.
	var sim := make(11, 6, 0)
	sim.shelf.sells = true
	deal(sim, {"action": "mark", "good": "wood", "mark": "top", "value": 20})
	var sold := 0
	for i in 6000:
		if i % 100 == 0 and sim.inventory.stock_of("wood") < 200:
			sim.inventory.receive_worker("wood", 40, "hq")
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "neighbor_trade" and e["good"] == "wood":
				sold -= int(e["qty"])
	check(sold > 60 and sim.neighbors.coins > 300, "ten minutes of nothing but wood: %d sold, %d coins" % [sold, sim.neighbors.coins])

func _saves() -> void:
	var sim := make(12, 4, 100)
	sim.neighbors.coins = 3000
	deal(sim, {"action": "buy_at", "id": "ashforge", "good": "metal", "qty": 40})
	deal(sim, {"action": "say", "good": "tools", "side": "buy", "value": 1})
	deal(sim, {"action": "say", "good": "planks", "side": "sell", "value": 4})
	var saved: Dictionary = sim.dealer.snapshot()
	check(Dealer.valid_data(saved, Ledger.KINDS), "it can be saved with goods still on their way")
	var record: Dictionary = sim.neighbors.snapshot()
	check(int(record["places"]["ashforge"]["stock"]["metal"]) < 0 and Neighbors.valid_data(record, sim.neighbors.data, false, sim.neighbors.trade), "also a village that sold more than it had")
	var other := make(12, 4, 100)
	other.neighbors.restore(record)
	other.dealer.restore(saved)
	check(other.dealer.snapshot() == saved and other.dealer.owed() == 40, "it comes back as it was")
	for i in 9000:
		other.step()
	check(other.inventory.stock_of("metal") == 40, "and the rest arrives (%d)" % other.inventory.stock_of("metal"))
	for bad in [{"says": {"wood": {}}, "crew": 0}, {"says": {"wood": {"buy": 6}}, "crew": 0}, {"errands": [{"id": "ashforge", "good": "metal", "left": 0, "coins": 1}], "crew": 0}, {"errands": [{"id": "ashforge", "good": "gold", "left": 1, "coins": 1}], "crew": 0}]:
		check(not Dealer.valid_data(bad, Ledger.KINDS), "a broken one is refused")
	var old := {"goods": {"scrap": {"side": "sell", "at": 15}, "metal": {"side": "buy", "at": 25, "wish": "fair"}, "planks": {"side": "sell", "at": 5, "wish": "good"}}, "crew": 1}
	check(Dealer.valid_data(old, Ledger.KINDS), "a save from before is valid")
	other.dealer.restore(old)
	check(other.dealer.said("scrap", "sell") == 1 and other.dealer.sell_above("scrap") == 15 and other.dealer.said("metal", "buy") == 3 and other.dealer.floor_of("metal") == 25 and other.dealer.said("planks", "sell") == 4 and other.dealer.sell_above("planks") == 5, "its Sell and Buy go on, with the same numbers")
