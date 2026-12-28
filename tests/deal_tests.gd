extends SceneTree
## Trade by itself (owner, 2026-12-22: "Trading is not easy to do at all"): the player picks goods, the town makes
## the Trader, the trip and the way. Goods and coins stay conserved. Simulation only; desktop / headless.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Dealer = preload("res://scripts/sim/sim_dealer.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Roles = preload("res://scripts/core/roles.gd")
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
	for good in ["wood", "scrap", "food", "planks", "metal", "bricks", "tools", "fuel"]:
		sim.inventory.receive_worker(good, stock, "hq")
	for i in people:
		sim.debug_admit_survivor()
	return sim

func post(sim) -> void:
	for y in range(8, 22):
		for x in range(8, 22):
			if sim.settlement.place("trading_post", Vector2i(x, y), false):
				sim.sync_sites()
				sim.finish_site(sim.site_ids()[0]) if not sim.site_ids().is_empty() else sim.dealer.post_ready()
				return

func deal(sim, more: Dictionary) -> Dictionary:
	return sim.apply({"cmd": "deal"}.merged(more))

func _run() -> void:
	_before()
	_trips()
	_people()
	_saves()
	print("Trade in two taps: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func _before() -> void:
	var sim := make(1, 4, 40)
	var r := deal(sim, {"action": "say", "good": "scrap", "side": "sell", "value": 3})
	check(not r["ok"] and "Trading post" in r["reason"], "without a Trading post nothing can be sold by itself (%s)" % r["reason"])
	check(sim.dealer.view()["villages"].is_empty(), "no village is known at the start")
	post(sim)
	check(sim.neighbors.trade_slots() == 2 and sim.dealer.villages().size() == 1, "a new Trading post brings the first village")
	check(sim.village_orders.open.has(sim.dealer.villages()[0]) and sim.settlement.is_revealed(sim.neighbors.places[sim.dealer.villages()[0]]["section"]), "it has an order and is on the map")
	check(not deal(sim, {"action": "say", "good": "gold", "side": "sell", "value": 3})["ok"], "an unknown good is refused")
	for b in sim.settlement.buildings:
		if b["kind"] == "trading_post":
			b["level"] = 3
	sim.dealer.post_ready()
	check(sim.dealer.villages().size() == 3, "a level 3 post knows all three")

func _trips() -> void:
	var sim := make(2, 6, 120)
	post(sim)
	var selling := ""
	for row in sim.dealer.rows():
		if not row["sale"].is_empty() and row["good"] in ["planks", "scrap"] and selling == "": # a good they take plenty of
			selling = row["good"]
	var buying := str(sim.dealer.rows().filter(func(row): return row["good"] != selling and not row["buy"].is_empty() and row["have"] > 0)[0]["good"])
	check(deal(sim, {"action": "say", "good": selling, "side": "sell", "value": 1})["ok"] and deal(sim, {"action": "mark", "good": selling, "mark": "top", "value": 4})["ok"] and sim.dealer.traders().size() == 1, "one tap sells %s and somebody becomes a Trader" % selling)
	var at := int(sim.inventory.stock_of(buying)) + 6
	check(deal(sim, {"action": "mark", "good": buying, "mark": "floor", "value": at})["ok"] and deal(sim, {"action": "say", "good": buying, "side": "buy", "value": 1})["ok"], "a floor, and Traders bring %s" % buying)
	sim.drain_events()
	var before := {}
	for good in Ledger.KINDS:
		before[good] = _all(sim, good)
	var coins := 0
	var flow := {}
	var low := 1000000
	for i in 7200: # twelve minutes
		sim.step()
		low = mini(low, sim.inventory.stock_of(selling))
		for e in sim.drain_events():
			if e["type"] == "neighbor_trade":
				coins += int(e["coins"])
				flow[e["good"]] = int(flow.get(e["good"], 0)) + int(e["qty"])
			elif e["type"] == "order_done":
				coins += int(e["coins"])
	print("12 min: coins %d, moved %s, trips %s" % [sim.neighbors.coins, flow, sim.neighbors.trip_log])
	check(sim.neighbors.coins == coins and coins >= 0, "the coins are exactly what the stalls paid and took (%d)" % coins)
	check(int(flow.get(selling, 0)) < -20, "it was sold, load after load (%d)" % int(flow.get(selling, 0)))
	check(int(flow.get(buying, 0)) > 0 and int(flow.get(buying, 0)) <= 6, "it was bought, and not past the number (%d)" % int(flow.get(buying, 0)))
	check(low >= 4, "the number was kept (%d)" % low)
	check(_all(sim, selling) == int(before[selling]) + int(flow.get(selling, 0)), "no unit of %s appeared or vanished" % selling)
	# Another tap stops it; the Trader stays home then.
	check(deal(sim, {"action": "say", "good": selling, "side": "sell", "value": 0})["ok"] and deal(sim, {"action": "say", "good": buying, "side": "buy", "value": 0})["ok"] and sim.dealer.says.values().all(func(row): return row == {"sell": 0}), "a second tap stops it")
	for i in 1500:
		sim.step()
	var sold: int = sim.neighbors.trades
	for i in 600:
		sim.step()
	check(sim.neighbors.trades == sold and sim.dealer.traders()[0].cargo == 0, "nothing chosen: nobody walks")
	# An order: Accept is enough.
	var id: String = sim.dealer.villages()[0]
	var line: Dictionary = sim.village_orders.open[id]["lines"][0]
	sim.inventory.receive_worker(line["good"], 200, "hq")
	check(deal(sim, {"action": "order", "id": id, "on": true})["ok"], "Accept takes the order")
	for i in 6000:
		sim.step()
		if int(sim.village_orders.finished.get(id, 0)) > 0:
			break
	check(int(sim.village_orders.finished.get(id, 0)) == 1, "the order (%d %s) was brought without another tap" % [int(line["need"]), line["good"]])

func _all(sim, good: String) -> int:
	var total: int = sim.inventory.stock_of(good) + int(sim.inventory.cargo_snapshot().get(good, 0))
	for w in sim.workers:
		total += w.cargo if w.cargo_kind == good else 0
	return total

func _sold(sim) -> String:
	return str(sim.dealer.rows().filter(func(row): return not row["sale"].is_empty())[0]["good"])

func _people() -> void:
	var sim := make(3, 6, 60)
	post(sim)
	deal(sim, {"action": "say", "good": _sold(sim), "side": "sell", "value": 3})
	deal(sim, {"action": "crew", "value": 2})
	check(sim.dealer.traders().size() == 2, "two Traders when the player asks for two")
	sim.autostaff.set_enabled(true)
	for i in 700:
		sim.step()
	check(sim.dealer.traders().size() == 2 and sim.autostaff.enabled, "automatic jobs leave them alone, and stay on")
	deal(sim, {"action": "crew", "value": 0})
	for i in 700:
		sim.step()
	check(sim.dealer.traders().is_empty(), "and none when the player wants none")

func _saves() -> void:
	var sim := make(4, 4, 60)
	check(sim.dealer.snapshot().is_empty(), "a town that never used it saves nothing about it")
	post(sim)
	deal(sim, {"action": "say", "good": _sold(sim), "side": "sell", "value": 3})
	deal(sim, {"action": "mark", "good": _sold(sim), "mark": "floor", "value": 20})
	var saved: Dictionary = sim.dealer.snapshot()
	check(Dealer.valid_data(saved, Ledger.KINDS) and Dealer.valid_data({}, Ledger.KINDS), "its save is valid")
	check(not Dealer.valid_data({"says": {"gold": {"sell": 1}}, "crew": 0}, Ledger.KINDS) and not Dealer.valid_data({"says": {"wood": {"buy": 6}}, "crew": 0}, Ledger.KINDS) and not Dealer.valid_data({"says": {}, "tops": {"wood": -1}, "crew": 0}, Ledger.KINDS) and not Dealer.valid_data({"goods": {"wood": {"side": "sell", "at": -2}}, "crew": 0}, Ledger.KINDS), "a broken one is refused")
	var other := make(4, 4, 60)
	other.dealer.restore(saved)
	check(other.dealer.snapshot() == saved, "it comes back as it was")
