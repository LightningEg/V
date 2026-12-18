extends SceneTree
## V2 "Frontier & Trade" (design/outpost_pack/DESIGN_V2.md, ported onto main 2026-12-10): goods and
## chains, the Market (lists, coin floor, walking visitors), Traders' trips beyond the valley (risk,
## escorts, lost loads), villages (types, growth), the frontier and its holdings (a route picks the
## yield up), fighters and expeditions, automatic staffing and the schema 26 save.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Content = preload("res://scripts/core/content.gd")
const Frontier = preload("res://scripts/sim/sim_frontier.gd")
const Army = preload("res://scripts/sim/sim_army.gd")
const Valley = preload("res://scripts/core/valley.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Build = preload("res://tests/build_helper.gd")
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

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for section in [Vector2i(1, 1), Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)]:
		for x in range(8):
			for y in range(8):
				var cell: Vector2i = section * 8 + Vector2i(x, y)
				if sim.settlement.preview(kind, cell, false, [])["ok"]:
					return cell
	return Vector2i(-1, -1)

func fixture(seed_value: int = 7) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.storage_capacity = 600
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	sim.settlement.tier = "settlers"
	for s in [Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)]:
		sim.settlement.owned[s] = true
	sim.settlement.rebuild_navigation()
	return sim

func put(sim: SimWorld, goods: Dictionary) -> void:
	for good in goods:
		sim.inventory.receive_worker(good, int(goods[good]))

func build(sim: SimWorld, kind: String) -> bool:
	put(sim, sim.settlement.cost(kind))
	var cell := spot(sim, kind)
	if cell.x < 0 or not sim.settlement.place(kind, cell, false, []):
		return false
	sim.sync_stations()
	return true

func reveal_all(sim: SimWorld) -> void:
	for s in Valley.all_sections():
		if not Valley.is_home(s):
			sim.settlement.revealed[s] = true

func run_seconds(sim: SimWorld, seconds: float) -> void:
	for i in range(int(seconds / sim.fixed_step)):
		sim.step()

func _run() -> void:
	_data()
	_frontier()
	_villages()
	_holdings()
	_market()
	_away()
	_visitors()
	_army()
	_expeditions()
	_autostaff()
	_claims()
	_determinism()
	await _save()
	print("V2 frontier and trade: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)

# --- data ---------------------------------------------------------------------------------------
func _data() -> void:
	var cfg := Config.load_data()
	check(not cfg.is_empty() and Config.validate(cfg).is_empty(), "balance and V2 content validate")
	var content: Dictionary = cfg["content"]
	var ledger := 0
	for g in content["goods"]["goods"]:
		if g["ledger"]:
			ledger += 1
	check(ledger == 17 and Content.good_ids(content).has("ammo"), "18 goods: 17 ledger goods plus ammo (%d)" % ledger)
	for good in ["stone", "flax", "cloth", "bread", "gun_parts", "bricks", "clothes"]:
		check(not Content.recipe(content, good).is_empty(), "%s has a recipe" % good)
	var ammo := Content.recipe(content, "ammo")
	check(int(ammo["inputs"].get("scrap", 0)) == 2 and int(ammo["outputs"]["ammo"]) == 3 and ammo["min_tier"] == "survivors", "one ammo type, still made from scrap so the Survivors hero can shoot")
	for id in ["quarry", "flax_field", "loom", "bakery", "gunsmith", "brickworks", "tailor"]:
		check(Content.building(content, id)["levels"].size() == 3, "%s has three levels like the other stations" % id)
	check(Content.building(content, "quarry")["regions"] == ["hills"] and Content.building(content, "flax_field")["regions"] == ["meadow"], "quarry needs hills, flax field needs meadow")
	check(Content.building(content, "barracks")["role"] == "barracks" and int(Content.building(content, "barracks")["levels"][1]["bunks"]) == 8, "barracks: 4 then 8 bunks")
	var bad: Dictionary = content.duplicate(true)
	bad["trade"]["risk"]["cap"] = 0.9
	check(not Content.validate(bad).is_empty(), "a route risk cap above 50% is rejected (losses stay the exception)")
	bad = content.duplicate(true)
	bad["frontier"]["village_cell"] = 1
	check(not Content.validate(bad).is_empty(), "villages cannot be packed closer than 3 sections")

# --- frontier ----------------------------------------------------------------------------------
func _frontier() -> void:
	var a := fixture(11)
	var b := fixture(11)
	var c := fixture(12)
	var same := true
	var differs := false
	var villages: Array = []
	for y in range(-12, 18):
		for x in range(-12, 18):
			var s := Vector2i(x, y)
			same = same and a.frontier.village_at(s) == b.frontier.village_at(s) and a.frontier.section_type(s) == b.frontier.section_type(s)
			differs = differs or a.frontier.village_at(s) != c.frontier.village_at(s)
			if not a.frontier.village_at(s).is_empty():
				villages.append(s)
	check(same and differs, "the frontier is generated from the seed (same seed same land, other seed other land)")
	var spaced := true
	for i in range(villages.size()):
		for j in range(i + 1, villages.size()):
			var d: Vector2i = villages[i] - villages[j]
			spaced = spaced and maxi(absi(d.x), absi(d.y)) >= 3
	check(villages.size() >= 4 and spaced, "frontier villages are sparse: %d in a 30x30 area, never closer than 3 sections" % villages.size())
	var edge_ok := true
	for s in villages:
		edge_ok = edge_ok and Frontier.ring(s) >= 2
	check(edge_ok, "no frontier village hugs the valley edge")
	check(not a.frontier.in_frontier(Vector2i(4 + 11, 0)) and a.frontier.in_frontier(Vector2i(4 + 10, 0)) and not a.frontier.in_frontier(Vector2i(2, 2)), "the frontier ships with a ring limit (10) and excludes the valley")
	var near := 0
	var far := 0
	for i in range(200):
		var s1 := Vector2i(5, i - 100)
		var s2 := Vector2i(13, i - 100)
		if not a.frontier.nest_spec(s1).is_empty():
			near = maxi(near, int(a.frontier.nest_spec(s1)["count"]))
		if not a.frontier.nest_spec(s2).is_empty():
			far = maxi(far, int(a.frontier.nest_spec(s2)["count"]))
	check(far > near and near >= 3, "nests grow with distance (%d near, %d far)" % [near, far])
	check(a.frontier.reachable(Vector2i(5, 1)) and not a.frontier.reachable(Vector2i(7, 1)), "expeditions reach land next to known land only")
	var seen: Array = a.frontier.scout(Vector2i(5, 1))
	check(a.frontier.scouted.has(Vector2i(6, 2)) and a.frontier.reachable(Vector2i(7, 1)), "scouting reveals neighbours and pushes the edge out")
	# Finds: once only.
	var find_at := Vector2i.MAX
	for y in range(-10, 10):
		for x in range(5, 15):
			if find_at == Vector2i.MAX and not a.frontier.find_spec(Vector2i(x, y)).is_empty():
				find_at = Vector2i(x, y)
	var coins_before: int = a.neighbors.coins
	var got: Dictionary = a.frontier.collect(find_at)
	check(not got.is_empty() and a.neighbors.coins >= coins_before and a.frontier.collect(find_at).is_empty(), "a find is collected once")

# --- villages -----------------------------------------------------------------------------------
func _villages() -> void:
	var sim := fixture()
	var nb = sim.neighbors
	check(nb.def("timberhold")["type"] == "lumber" and nb.def("ashforge")["type"] == "forge" and nb.def("greenrow")["type"] == "farm", "the valley villages are a lumber, a forge and a farm town")
	check(nb.level_of("greenrow") == 1 and not nb.def("greenrow")["wants"].has("cloth"), "a village starts at level 1 with its basic wants")
	var target0: int = int(nb.def("greenrow")["wants"]["planks"]["target"])
	# Hand sales of wanted goods grow it (growth counts coins paid).
	visit(sim, "greenrow")
	var home := sim.hero.position
	sim.hero.teleport(nb.post("greenrow") + Vector3.UP * home.y)
	var guard := 0
	while nb.level_of("greenrow") == 1 and guard < 200:
		nb.places["greenrow"]["stock"]["planks"] = 0
		sim.inventory._cargo["planks"] = 10
		nb.sell("greenrow", "planks", 10)
		guard += 1
	sim.inventory._cargo["planks"] = 0
	sim.hero.teleport(home)
	check(nb.level_of("greenrow") == 2 and nb.def("greenrow")["wants"].has("cloth"), "supplying a village grows it: level 2 adds the next want on its ladder (cloth, after %d sales)" % guard)
	check(int(nb.def("greenrow")["wants"]["planks"]["target"]) > target0 and nb.places["greenrow"]["stock"].has("cloth"), "a grown village is bigger (targets x1.5) and has a stock for its new want")
	check(nb.friend_points("greenrow") > 0, "the same trade builds friendship (%d points)" % nb.friend_points("greenrow"))
	var level: int = nb.level_of("greenrow")
	var points: int = nb.friend_points("greenrow")
	for i in range(20):
		nb.on_day()
	check(nb.level_of("greenrow") == level and nb.friend_points("greenrow") == points, "villages never shrink and friendship is never lost")
	# Type blueprints need Friendly and a Trading post.
	nb.coins = 1000
	reveal_all(sim)
	visit(sim, "ashforge")
	check(nb.type_blueprint_problem("ashforge", "gunsmith").contains("Friendly"), "the forge sells the Gunsmith blueprint only to friends")
	nb.friendship["ashforge"] = 150
	check(nb.type_blueprint_problem("ashforge", "gunsmith").contains("Trading post"), "and only through a Trading post")
	build(sim, "trading_post")
	var bought: Dictionary = sim.apply({"cmd": "market", "action": "blueprint", "village": "ashforge", "building": "gunsmith"})
	check(bought["ok"] and sim.settlement.blueprints.has("gunsmith") and nb.coins == 1000 - 120, "a Friendly forge town sells the Gunsmith blueprint (120 coins)")
	# A frontier village is seen, then opened by an expedition; it has no walkable stall.
	var v := {}
	for y in range(-12, 18):
		for x in range(-12, 18):
			if v.is_empty() and not sim.frontier.village_at(Vector2i(x, y)).is_empty():
				v = sim.frontier.village_at(Vector2i(x, y))
	check(nb.add_frontier(v) and not nb.opened(v["id"]) and nb.open_frontier(v["id"]) and nb.opened(v["id"]), "a frontier village is seen, then opened")
	check(not nb.is_valley(v["id"]) and nb.at_post() != v["id"] and nb.village_rows().any(func(row): return row["id"] == v["id"]), "an opened frontier village trades by Trader route (it has no stall) and shows in the Market")

# --- holdings: the yield waits on the land for a Trader route ---------------------------------------
func _hill(sim: SimWorld) -> Vector2i:
	for r in range(1, 6):
		for y in range(-10, 12):
			for x in range(-10, 14):
				var s := Vector2i(x, y)
				if Frontier.ring(s) == r and sim.frontier.section_type(s) == "hills" and sim.frontier.nest_spec(s).is_empty() and sim.frontier.village_at(s).is_empty():
					return s
	return Vector2i.MAX

func _post_fixture() -> SimWorld:
	var sim := fixture()
	sim.daynight.enabled = false
	reveal_all(sim)
	check(build(sim, "trading_post"), "fixture: a trading post")
	sim.neighbors.coins = 200
	return sim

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

func _holdings() -> void:
	var sim := _post_fixture()
	var hill := _hill(sim)
	check(hill != Vector2i.MAX, "fixture: a hill section beyond the valley (%s)" % str(hill))
	sim.frontier.scouted[hill] = true
	sim.neighbors.coins = 0
	check(sim.frontier.holding_problem(hill).begins_with("Needs"), "a holding costs coins")
	sim.neighbors.coins = 500
	var cost: int = sim.frontier.holding_cost()
	var claimed: Dictionary = sim.apply({"cmd": "frontier", "action": "claim", "section": hill})
	check(claimed["ok"] and sim.neighbors.coins == 500 - cost and sim.frontier.holding_cost() > cost, "a scouted hill is claimed as a holding; the next costs more")
	var hid := Frontier.holding_id(hill)
	var stone_before: int = sim.inventory.available("stone")
	sim.frontier.on_day()
	check(sim.inventory.available("stone") == stone_before and int(sim.frontier.holding_stock(hid).get("stone", 0)) == 6, "a hills holding gathers 6 stone a day on the land; nothing appears in storage by itself")
	for i in range(5):
		sim.frontier.on_day()
	check(int(sim.frontier.holding_stock(hid).get("stone", 0)) == 18, "the land holds at most 3 days of yield (18 stone)")
	# A Trader route stops at the holding and carries the stone home (a trip away, made safe here).
	sim.trade_post.cfg = sim.trade_post.cfg.duplicate(true)
	sim.trade_post.cfg["risk"]["cap"] = 0.0
	trader(sim, 0)
	Build.stand_by(sim, [1, 2])
	var bad: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
		{"village": "", "load": [{"good": "scrap", "up_to": 4}], "unload": []},
		{"village": hid, "load": [], "unload": [{"good": "scrap", "keep": 0}]},
		{"village": "", "load": [], "unload": []}]})
	check(not bad["ok"] and "buys nothing" in str(bad["reason"]), "your land buys nothing: a holding stop only loads (%s)" % bad["reason"])
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
		{"village": "", "load": [], "unload": []},
		{"village": hid, "load": [{"good": "stone", "up_to": 8}], "unload": []},
		{"village": "", "load": [], "unload": []}]})
	check(r["ok"], "a route can stop at your land (%s)" % r["reason"])
	var w = sim.workers[0]
	var saw_away := false
	var away_status := ""
	for i in range(int((sim.trade_post.away_seconds(hid) + 240.0) / sim.fixed_step)):
		sim.step()
		if not w.trade_leg.is_empty() and str(w.trade_leg.get("phase", "")) == "away":
			saw_away = true
			if away_status == "":
				away_status = sim.job_board.trade_status(w)
		if sim.inventory.available("stone") >= stone_before + 8 and w.cargo == 0:
			break
	check(saw_away and "Away" in away_status, "the Trader leaves the valley for a while (%s)" % away_status)
	check(sim.inventory.available("stone") == stone_before + 8 and int(sim.frontier.holding_stock(hid).get("stone", 0)) == 10, "it carried 8 stone home; 10 still wait on the land (%d in storage)" % sim.inventory.available("stone"))

# --- the Market: lists, coin floor, Traders obey the price rule -------------------------------------
func _market() -> void:
	var sim := _post_fixture()
	var post = sim.trade_post
	check(post.coin_floor == 0, "the coin floor starts at 0: Traders keep buying as before until you set one")
	check(sim.apply({"cmd": "market", "action": "rule", "good": "planks", "mode": "sell", "keep": 30, "rule": "any"})["ok"], "a sell line: keep 30 planks, sell the rest")
	check(not sim.apply({"cmd": "market", "action": "rule", "good": "planks", "mode": "sell", "keep": 30, "rule": "cheap"})["ok"], "a sell line cannot be 'cheap only'")
	check(not sim.apply({"cmd": "market", "action": "rule", "good": "ammo", "mode": "sell", "keep": 0, "rule": "any"})["ok"], "ammo is never traded")
	check(not sim.apply({"cmd": "market", "action": "floor", "value": -1})["ok"] and sim.apply({"cmd": "market", "action": "floor", "value": 150})["ok"] and post.budget() == 50, "the floor keeps coins back (200 coins, floor 150: 50 to spend)")
	# A Trader buying food stops at the floor.
	visit(sim, "greenrow")
	trader(sim, 0)
	Build.stand_by(sim, [1, 2])
	sim.apply({"cmd": "market", "action": "floor", "value": sim.neighbors.coins})
	var food_before: int = sim.inventory.available("food")
	sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
		{"village": "", "load": [], "unload": []},
		{"village": "greenrow", "load": [{"good": "food", "up_to": 6, "until": 60}], "unload": []},
		{"village": "", "load": [], "unload": []}]})
	run_seconds(sim, 120.0)
	check(sim.inventory.available("food") == food_before and sim.neighbors.coins >= int(post.coin_floor), "a Trader never spends below the coin floor (food %d -> %d)" % [food_before, sim.inventory.available("food")])
	sim.apply({"cmd": "market", "action": "floor", "value": 0})
	run_seconds(sim, 160.0)
	check(sim.inventory.available("food") > food_before, "with the floor at 0 the same route buys food (%d -> %d)" % [food_before, sim.inventory.available("food")])
	# A price rule: "cheap only" when Greenrow's food is not cheap stops the Trader buying it.
	var word: String = sim.neighbors.buy_word("greenrow", "food")
	sim.apply({"cmd": "market", "action": "rule", "good": "food", "mode": "buy", "below": 999, "upto": 999, "rule": "cheap"})
	check(post.trader_may_buy("greenrow", "food") == (word == "cheap"), "a buy line's price rule also binds Traders (%s food, cheap-only: %s)" % [word, str(post.trader_may_buy("greenrow", "food"))])

# --- trips beyond the valley: risk, escorts, a lost load -------------------------------------------
func _far_village(sim: SimWorld, min_distance: float) -> Dictionary:
	for y in range(-14, 20):
		for x in range(-14, 20):
			var s := Vector2i(x, y)
			if not sim.frontier.village_at(s).is_empty() and Frontier.distance(s) > min_distance:
				return sim.frontier.village_at(s)
	return {}

func _away() -> void:
	var sim := _post_fixture()
	var post = sim.trade_post
	visit(sim, "greenrow")
	check(post.base_risk("greenrow") == 0.0 and post.away_seconds("greenrow") == 0.0, "valley stops are safe and close (Traders walk around nests)")
	var v := _far_village(sim, 9.0)
	sim.neighbors.add_frontier(v)
	sim.neighbors.open_frontier(v["id"])
	var far: float = post.base_risk(v["id"])
	check(far > 0.08 and far <= 0.35, "a far frontier stop carries risk (%d%%), capped at 35%%" % roundi(far * 100.0))
	check(is_equal_approx(post.risk(v["id"], 1), far * 0.5) and post.risk(v["id"], 2) == 0.0, "one escort halves the risk, two make it safe")
	check(post.away_seconds(v["id"]) > 60.0, "a far stop keeps the Trader away for a while (%d s)" % int(post.away_seconds(v["id"])))
	# Force the odds: the load is lost, the Trader walks home, goods are conserved apart from the load.
	post.cfg = post.cfg.duplicate(true)
	post.cfg["risk"]["per_section"] = 1.0
	post.cfg["risk"]["cap"] = 1.0
	var want: String = (sim.neighbors.def(v["id"])["wants"] as Dictionary).keys()[0]
	sim.inventory.receive_worker(want, 40)
	trader(sim, 0)
	Build.stand_by(sim, [1, 2])
	var people := sim.workers.size()
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
		{"village": "", "load": [{"good": want, "up_to": 8}], "unload": []},
		{"village": v["id"], "load": [], "unload": [{"good": want, "keep": 0}]},
		{"village": "", "load": [], "unload": []}]})
	check(r["ok"], "a route can run to an opened frontier village (%s)" % r["reason"])
	var before := goods_total(sim)
	var lost := {}
	var w = sim.workers[0]
	for i in range(int((post.away_seconds(v["id"]) + 200.0) / sim.fixed_step)):
		sim.step()
		for e in sim.drain_events():
			if e.get("type") == "load_lost" and lost.is_empty():
				lost = e
		if not lost.is_empty() and w.trade_leg.is_empty():
			break
	var after := goods_total(sim)
	check(not lost.is_empty() and int(lost["qty"]) > 0 and post.loads_lost >= 1, "on a deadly trip the load is lost with an event (%s)" % str(lost))
	check(not lost.is_empty() and int(before[want]) - int(after[want]) == int(lost["qty"]), "only the load is gone (%d -> %d %s)" % [int(before[want]), int(after[want]), want])
	check(sim.workers.size() == people and w.cargo == 0 and w.trade_leg.is_empty(), "the Trader always comes home (nobody is hurt)")
	check(post.log_lines.size() >= 1 and "walking home" in str(post.log_lines.back()), "the Market log says what happened (%s)" % (str(post.log_lines.back()) if not post.log_lines.is_empty() else "-"))

# --- visitors walk in from Friendly villages --------------------------------------------------------
func _visitors() -> void:
	var sim := _post_fixture()
	var post = sim.trade_post
	visit(sim, "greenrow")
	sim.inventory.receive_worker("planks", 60)
	sim.apply({"cmd": "market", "action": "rule", "good": "planks", "mode": "sell", "keep": 10, "rule": "any"})
	post.on_day()
	check(post.visitors.is_empty(), "no visitors while every village is only Known")
	sim.neighbors.friendship["greenrow"] = 150
	var coins: int = sim.neighbors.coins
	var full_price: int = sim.neighbors.sell_total("greenrow", "planks", 8)
	post.on_day()
	check(post.visitors.size() == 1 and sim.inventory.available("planks") == 60, "a Friendly village sends a visitor; nothing changes hands until they arrive")
	var start: Vector3 = post.visitors[0]["position"]
	var arrived := false
	for i in range(int(240.0 / sim.fixed_step)):
		sim.step()
		if sim.inventory.available("planks") < 60:
			arrived = true
			break
	check(arrived and (post.visitors.is_empty() or (post.visitors[0]["position"] as Vector3).distance_to(start) > 4.0), "the visitor walked to your storage")
	var sold: int = 60 - sim.inventory.available("planks")
	check(sold == 8 and sim.neighbors.coins - coins < full_price and sim.neighbors.coins - coins > 0, "they buy a small load (8) for a bit less than the market price (%d < %d)" % [sim.neighbors.coins - coins, full_price])
	post.on_day()
	check(post.visitors.size() <= 1 and post.visitors.filter(func(x): return int(x["id"]) > 1).is_empty(), "Friendly visitors come every other day")

# --- army ---------------------------------------------------------------------------------------
func _army_fixture() -> SimWorld:
	var sim := fixture()
	reveal_all(sim)
	sim.neighbors.coins = 1000
	put(sim, {"metal": 40, "planks": 40, "gun_parts": 20, "tools": 10, "medicine": 10, "cloth": 20})
	return sim

func _army() -> void:
	var sim := _army_fixture()
	check(sim.apply({"cmd": "army", "action": "train", "fighter": "brawler", "armour": "none"})["reason"].contains("Barracks"), "training needs a Barracks")
	check(build(sim, "barracks") and sim.army.bunks() == 4, "a Barracks has 4 bunks")
	var people := sim.workers.size()
	var metal: int = sim.inventory.available("metal")
	var r: Dictionary = sim.apply({"cmd": "army", "action": "train", "fighter": "brawler", "armour": "plated"})
	check(r["ok"] and sim.inventory.available("metal") == metal - 4 and sim.neighbors.coins == 985 and sim.workers.size() == people, "a plated Brawler costs 2+2 metal, planks, cloth and 15 coins; the population is untouched")
	for t in ["shotgunner", "rifleman", "medic"]:
		sim.apply({"cmd": "army", "action": "train", "fighter": t, "armour": "padded"})
	check(not sim.apply({"cmd": "army", "action": "train", "fighter": "brawler", "armour": "none"})["ok"], "bunks are the only limit (4 of 4 taken)")
	run_seconds(sim, 61.0)
	check(sim.army.ready_ids().size() == 1, "one Barracks trains one fighter at a time (60 s)")
	run_seconds(sim, 185.0)
	check(sim.army.ready_ids().size() == 4, "all four are trained")
	var ids: Array = sim.army.ready_ids()
	var weak: Dictionary = sim.army.predict([ids[0]], [40, 40, 40, 40, 40, 40, 40, 40])
	var strong: Dictionary = sim.army.predict(ids, [40, 40, 40])
	check(strong["win_chance"] >= 0.9 and weak["win_chance"] <= 0.2, "the prediction separates easy and hopeless fights (%s / %s)" % [strong["text"], weak["text"]])
	check(sim.army.predict(ids, [40, 40, 40]) == strong, "the prediction is stable (seeded)")
	check(strong["text"].contains("not enough ammo"), "the prediction warns when the locker is short of ammo")
	sim.strategy.extra_locker = 100
	sim.strategy.ammo_locker = 100
	var with_ammo: Dictionary = sim.army.predict(ids, [40, 40, 40])
	check(not with_ammo["text"].contains("ammo"), "with ammo in the locker the warning goes")
	var a := Army.simulate(sim.army._squad(ids), [40, 40, 40], 6.0, 100, sim.army.cfg, 99)
	var b := Army.simulate(sim.army._squad(ids), [40, 40, 40], 6.0, 100, sim.army.cfg, 99)
	check(a == b and a["won"], "a fight is a pure function of its inputs and seed")
	var shotgun := {"id": 1, "hp": 40, "max_hp": 40, "damage": 10.0, "targets": 3, "first": 1, "ammo": 1, "heal": 0, "front": false, "reduce": 0.0}
	var rifle := {"id": 2, "hp": 36, "max_hp": 36, "damage": 14.0, "targets": 1, "first": 2, "ammo": 1, "heal": 0, "front": false, "reduce": 0.0}
	var sg := Army.simulate([shotgun], [30, 30, 30], 0.0, 100, sim.army.cfg, 1)
	check(int(sg["turns"]) >= 1 and sg["enemies"].filter(func(v): return int(v) < 30).size() == 3, "a shotgun blast hits three enemies at once")
	var rf := Army.simulate([rifle], [200], 50.0, 100, sim.army.cfg, 1)
	check(int(rf["turns"]) - int(rf["rounds"]) == 2, "a rifleman fires two rounds before contact")
	# A real, deadly fight: retreat is automatic and the fallen lose their gear.
	var lone: int = ids[0]
	var hard: Dictionary = sim.army.resolve([lone], [40, 40, 40, 40, 40, 40, 40, 40, 40, 40], "test")
	check(not hard["won"] and (hard["retreated"] or hard["dead"].has(lone)), "a hopeless fight ends in retreat or a fall")
	if hard["dead"].has(lone):
		check(sim.army.fighter(lone).is_empty() and sim.army.fallen == 1, "a fallen fighter is gone with their gear")
	else:
		check(int(sim.army.fighter(lone)["weapon"]) < 100, "the survivor's gear wore down")
	# Armoury repairs with metal at dawn.
	var survivor: Dictionary = sim.army.fighter(ids[1])
	survivor["weapon"] = 40
	sim.settlement.tier = "settlers"
	check(build(sim, "armoury") and sim.strategy.extra_locker == 60, "an Armoury adds 60 ammo room")
	metal = sim.inventory.available("metal")
	sim.army.on_day()
	check(int(survivor["weapon"]) == 100 and sim.inventory.available("metal") == metal - 3, "the Armoury repaired 60 points of wear with 3 metal")

# --- expeditions --------------------------------------------------------------------------------
func _expeditions() -> void:
	var sim := _army_fixture()
	build(sim, "barracks")
	build(sim, "barracks")
	for t in ["brawler", "brawler", "shotgunner", "rifleman", "medic", "brawler"]:
		sim.apply({"cmd": "army", "action": "train", "fighter": t, "armour": "padded"})
	run_seconds(sim, 200.0)
	sim.strategy.extra_locker = 200
	sim.strategy.ammo_locker = 200
	var ids: Array = sim.army.ready_ids()
	check(ids.size() == 6, "fixture: six fighters ready")
	check(not sim.apply({"cmd": "expedition", "action": "send", "fighters": ids, "section": Vector2i(9, 1)})["ok"], "an expedition cannot jump past unknown land")
	var target := Vector2i(5, 2)
	var preview: Dictionary = sim.apply({"cmd": "expedition", "action": "preview", "fighters": ids, "section": target})
	check(preview.has("preview") and float(preview["preview"]["seconds"]) > 0.0, "the Explore sheet gets a preview (travel time%s)" % (", fight prediction" if not preview["preview"]["fight"].is_empty() else ""))
	var sent: Dictionary = sim.apply({"cmd": "expedition", "action": "send", "fighters": ids, "section": target})
	check(sent["ok"] and sim.army.ready_ids().is_empty(), "the squad sets out")
	run_seconds(sim, sim.expeditions.seconds_to(target) * 2.0 + 2.0)
	check(sim.frontier.scouted.has(target) and sim.expeditions.parties.is_empty() and sim.expeditions.reports.size() == 1, "the party scouted the section and came home (%s)" % (sim.expeditions.reports.back() if not sim.expeditions.reports.is_empty() else "-"))
	check(not sim.frontier.has_live_nest(target) or sim.expeditions.reports.back().contains("retreated"), "a nest there was cleared (or the squad retreated)")
	# Open a village by sending a party to it.
	var v := {}
	for y in range(-12, 18):
		for x in range(-12, 18):
			var s := Vector2i(x, y)
			if v.is_empty() and not sim.frontier.village_at(s).is_empty() and Frontier.ring(s) == 2:
				v = sim.frontier.village_at(s)
	if not v.is_empty():
		var vs: Vector2i = v["section"]
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if Frontier.ring(vs + Vector2i(dx, dy)) >= 1:
					sim.frontier.scouted[vs + Vector2i(dx, dy)] = true
		var home: Array = sim.army.ready_ids()
		var go: Dictionary = sim.apply({"cmd": "expedition", "action": "send", "fighters": home, "section": vs})
		run_seconds(sim, sim.expeditions.seconds_to(vs) * 2.0 + 2.0)
		check(go["ok"] and sim.neighbors.found(v["id"]), "an expedition opens the village it reaches (%s)" % v["name"])
	# Clear a valley nest with fighters.
	var nest: Dictionary = sim.nests.nests[0]
	var squad: Array = sim.army.ready_ids()
	var p: Dictionary = sim.army.predict(squad, sim.expeditions.enemies_at(nest["section"]))
	sim.apply({"cmd": "expedition", "action": "send", "fighters": squad, "section": nest["section"]})
	run_seconds(sim, sim.expeditions.seconds_to(nest["section"]) * 2.0 + 2.0)
	check(nest["cleared"] == (sim.nests.alive(nest) == 0) and (nest["cleared"] or p["win_chance"] < 1.0), "fighters can clear a valley nest (prediction %s)" % p["text"])

# --- automatic staffing -------------------------------------------------------------------------
func _autostaff() -> void:
	var sim := fixture()
	put(sim, {"wood": 60, "scrap": 40})
	build(sim, "sawmill")
	for i in range(3):
		sim.debug_admit_survivor()
	check(not sim.autostaff.enabled, "the bare sim keeps manual jobs (fixtures unchanged)")
	check(sim.apply({"cmd": "jobs", "action": "auto", "value": true})["ok"] and sim.autostaff.enabled, "people can be set to staff themselves")
	var makers := 0
	for w in sim.workers:
		if w.requested_role == "maker":
			makers += 1
	check(makers >= 1, "auto staffing filled the sawmill (%d makers)" % makers)
	build(sim, "kiln")
	run_seconds(sim, 3.0)
	var makers2 := 0
	for w in sim.workers:
		if w.requested_role == "maker":
			makers2 += 1
	check(makers2 > makers or makers2 == sim.workers.size(), "a new station is staffed without asking (%d -> %d)" % [makers, makers2])
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "hauler"})
	check(not sim.autostaff.enabled, "setting a job by hand switches to Advanced (manual) mode")

# --- claims -------------------------------------------------------------------------------------
func _claims() -> void:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 7)
	check(SimWorld.Commands.claim_coins(sim, Vector2i(1, 2)) == 0 and SimWorld.Commands.claim_coins(sim, Vector2i(3, 1)) == 30, "home sections cost goods only; outer valley land also costs coins (30, rising)")
	sim.settlement.owned[Vector2i(3, 1)] = true
	check(SimWorld.Commands.claim_coins(sim, Vector2i(3, 2)) == 50, "each outer section owned raises the next one's price")


# --- determinism --------------------------------------------------------------------------------
func _determinism() -> void:
	var digests: Array = []
	for k in range(2):
		var sim := _post_fixture()
		visit(sim, "greenrow")
		put(sim, {"planks": 60, "metal": 20})
		trader(sim, 0)
		sim.neighbors.friendship["greenrow"] = 150
		sim.apply({"cmd": "market", "action": "rule", "good": "planks", "mode": "sell", "keep": 10, "rule": "fair"})
		sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
			{"village": "", "load": [{"good": "planks", "up_to": 8, "floor": 20}], "unload": []},
			{"village": "greenrow", "load": [], "unload": [{"good": "planks", "keep": 0}]},
			{"village": "", "load": [], "unload": []}]})
		sim.trade_post.on_day()
		run_seconds(sim, 300.0)
		digests.append(sim.state_digest())
	check(digests[0] == digests[1], "two runs with the same commands give the same state (Traders and visitors included)")

# --- save ---------------------------------------------------------------------------------------
func _save() -> void:
	var cfg := Config.load_data()
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await process_frame
	var sim: SimWorld = world.sim
	reveal_all(sim)
	sim.settlement.tier = "settlers"
	for s in [Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)]:
		sim.settlement.owned[s] = true
	sim.settlement.rebuild_navigation()
	sim.neighbors.coins = 900
	# The HQ holds 80 (the save checks it against the tier): build first, then bring what is used.
	put(sim, sim.settlement.cost("trading_post"))
	var post_cell := spot(sim, "trading_post")
	check(post_cell.x >= 0 and sim.settlement.place("trading_post", post_cell, false, []), "fixture: a trading post (%s)" % sim.settlement.last_result)
	put(sim, sim.settlement.cost("barracks"))
	var barracks_cell := spot(sim, "barracks")
	check(barracks_cell.x >= 0 and sim.settlement.place("barracks", barracks_cell, false, []), "fixture: a barracks (%s)" % sim.settlement.last_result)
	put(sim, {"planks": 14, "metal": 2, "cloth": 2})
	sim.sync_stations()
	visit(sim, "greenrow")
	sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "trader", "quantity": 1})
	sim.apply({"cmd": "market", "action": "rule", "good": "planks", "mode": "sell", "keep": 5, "rule": "fair"})
	sim.apply({"cmd": "market", "action": "floor", "value": 40})
	var hill := _hill(sim)
	sim.frontier.scouted[hill] = true
	sim.apply({"cmd": "frontier", "action": "claim", "section": hill})
	sim.frontier.on_day()
	var hid := Frontier.holding_id(hill)
	var routed: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "trader": 0, "stops": [
		{"village": "", "load": [], "unload": []},
		{"village": hid, "load": [{"good": "stone", "up_to": 6}], "unload": []},
		{"village": "", "load": [], "unload": []}]})
	check(routed["ok"], "fixture: a route to your land (%s)" % routed["reason"])
	sim.apply({"cmd": "army", "action": "train", "fighter": "brawler", "armour": "padded"})
	sim.frontier.scout(Vector2i(5, 1))
	sim.neighbors.add_growth("greenrow", 50)
	run_seconds(sim, 2.0)
	var data := Save.capture(world)
	check(data["schema"] == 30 and Save.VERSION == 30 and Save.LEGACY_VERSIONS.has(29) and Save.LEGACY_VERSIONS.has(28) and Save.LEGACY_VERSIONS.has(27) and Save.LEGACY_VERSIONS.has(26) and Save.LEGACY_VERSIONS.has(25), "the save is schema 30; 29, 28, 27, 26 and 25 are legacy versions")
	var staged := Save.decode(data.duplicate(true), cfg)
	check(not staged.is_empty(), "a V2 save decodes")
	var before: Dictionary = sim.v2_snapshot()
	var neighbors_before: Dictionary = sim.neighbors.snapshot()
	if not staged.is_empty():
		world._restore_session(staged)
	var after: Dictionary = sim.v2_snapshot()
	check(str(after["post"]) == str(before["post"]) and str(after["army"]) == str(before["army"]) and str(after["frontier"]) == str(before["frontier"]) and str(sim.neighbors.snapshot()) == str(neighbors_before), "lists, the floor, fighters, the frontier, holdings' waiting yield, routes and village growth survive save and load")
	var old := data.duplicate(true)
	old["schema"] = 25
	old.erase("v2")
	old["neighbors"].erase("growth")
	old["neighbors"].erase("frontier")
	old["neighbors"]["routes"] = []
	var migrated := Save.decode(old, cfg)
	check(not migrated.is_empty() and migrated["data"]["v2"]["army"]["fighters"].is_empty() and not migrated["data"]["v2"]["autostaff"]["enabled"], "a schema 25 save loads with no V2 state and manual jobs")
	var bad := data.duplicate(true)
	bad["v2"]["army"]["fighters"][0]["hp"] = 9999
	check(Save.decode(bad, cfg).is_empty(), "a tampered fighter is rejected")
	bad = data.duplicate(true)
	bad["neighbors"]["routes"][0]["stops"][1]["village"] = "h_99_99"
	check(Save.decode(bad, cfg).is_empty(), "a route to land you do not hold is rejected")
	bad = data.duplicate(true)
	bad["v2"]["frontier"]["scouted"].append(Vector2i(2, 2))
	check(Save.decode(bad, cfg).is_empty(), "valley land cannot be stored as frontier")
	bad = data.duplicate(true)
	bad["v2"]["post"]["floor"] = -5
	check(Save.decode(bad, cfg).is_empty(), "a negative coin floor is rejected")
	world.queue_free()
	await process_frame
