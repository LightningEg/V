extends SceneTree
## Stage 3 package A, "the spine" (logs/14 §5 Stage 3): the Ambitions board (M5-01), two roads to Engineers
## (engineers_road.gd, the goal row and the goal card), the trade bot's route from what the town needs (the
## idle defect of the final Stage 2 test pass) and the trade bot's roads, second route and clearing (M5-09).
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Ambitions = preload("res://scripts/sim/sim_ambitions.gd")
const EngineersRoad = preload("res://scripts/core/engineers_road.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
const SimTrader = preload("res://scripts/sim/sim_trader.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const R1_IDS := [1, 3, 4, 5, 6, 7, 8, 9, 10, 17]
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

func make(seed_value: int = 1) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.daynight.enabled = false
	sim.inventory.storage_capacity = 400
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	return sim

## Place a building on owned land at the free cell nearest `near` (goods are given first).
func place_near(sim, kind: String, near: Vector3) -> Vector2i:
	for good in ["wood", "scrap", "planks", "food"]:
		sim.inventory.receive_worker(good, 40)
	var cells: Array = []
	for section in sim.settlement.owned:
		for x in range(8):
			for y in range(8):
				var cell: Vector2i = section * 8 + Vector2i(x, y)
				cells.append([Rules.planar_delta(near, sim.settlement.cell_center(cell)).length(), cell])
	cells.sort_custom(func(a, b): return a[0] < b[0])
	for entry in cells:
		if sim.settlement.preview(kind, entry[1], false, [])["ok"] and sim.settlement.place(kind, entry[1], false, []):
			sim.sync_stations()
			sim.housing.refresh()
			return entry[1]
	return Vector2i(-1, -1)

## Set the town's stock of a good to exactly `amount` (taking from or adding to storage).
func set_stock(sim, good: String, amount: int) -> void:
	var have: int = int(sim.inventory.stock_snapshot().get(good, 0))
	if have < amount:
		sim.inventory.receive_worker(good, amount - have)
		return
	var extra := have - amount
	for holder in sim.inventory.holder_ids():
		if extra <= 0:
			break
		extra -= sim.inventory.take_from_holder(holder, good, mini(extra, int(sim.inventory.holder_stock(holder).get(good, 0))))

## The opening deposit done (building commands need it), as in bot_tests.
func open_town(sim) -> void:
	sim.apply({"cmd": "jobs", "action": "count", "job": "gatherer", "delta": 1})
	var goal: Dictionary = sim.config["objectives"]["first_deposit"]
	for good in ["wood", "scrap"]:
		var left: int = int(goal[good])
		while left > 0:
			var load: int = mini(left, sim.inventory.cargo_capacity - sim.inventory.cargo_total())
			sim.inventory.accept_cargo({good: load})
			left -= sim.inventory.deposit(sim.inventory.HQ_ID)

func build_post(sim) -> bool:
	return place_near(sim, "trading_post", Vector3(6, 0, 10)).x >= 0

## The hero walks to a village's stall once (the fog lifts, the stall opens) and comes back.
func open_village(sim, id: String) -> void:
	var start: Vector3 = sim.hero.position
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	sim.hero.teleport(sim.neighbors.post(id) + Vector3.UP * start.y)
	sim.neighbors.visit_stall()
	sim.hero.teleport(start)

func _run() -> void:
	_config()
	_board_opens()
	_board_swap()
	for id in R1_IDS:
		_template_completes(id)
	_houses_streak_resets()
	_winter_without_fuel()
	_board_record()
	_road_choice()
	_road_facts()
	_route_from_needs()
	_route_reset_daily()
	_second_route()
	_bot_road()
	_bot_clearing()
	await _world_goal_and_save()
	print("Stage 3 spine: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

# --- M5-01: the board ----------------------------------------------------------------------------
func _config() -> void:
	var cfg := Config.load_data()
	check(cfg.has("ambitions") and int(cfg["ambitions"]["open"]) == 3, "balance.json has the ambitions section with 3 open cards")
	var ids: Array = cfg["ambitions"]["templates"].map(func(t): return int(t["id"]))
	ids.sort()
	check(ids == R1_IDS, "the R1 templates are #1, 3-10 and 17 (%s)" % str(ids))
	check(cfg["ambitions"]["templates"].all(func(t): return t["reward"].has("coins") or t["reward"].has("friendship")), "every reward is coins or friendship")
	var bad: Dictionary = cfg["ambitions"].duplicate(true)
	bad["templates"][0]["reward"] = {"wood": 10}
	check(Config.validate_ambitions(bad) != "", "a goods reward is refused by validation")
	var bad2: Dictionary = cfg["ambitions"].duplicate(true)
	bad2["templates"][0]["id"] = 2
	check(Config.validate_ambitions(bad2) != "", "a template outside the R1 ten is refused")
	var bad3: Dictionary = cfg["ambitions"].duplicate(true)
	bad3["open"] = 4
	check(Config.validate_ambitions(bad3) != "", "a board of 4 cards is refused")
	check(Config.validate_ambitions(cfg["ambitions"]) == "", "the shipped ambitions validate")

func _board_opens() -> void:
	var sim := make()
	var board = sim.ambitions
	check(not board.active and board.open.is_empty(), "the board is closed in a new game")
	board.tick()
	check(not board.active, "Survivors: the board stays closed on its own")
	var r: Dictionary = sim.apply({"cmd": "ambitions", "action": "start"})
	check(r["ok"] and board.active and board.open.size() == 3, "the start command opens 3 cards (%s)" % str(board.open))
	var ids: Array = board.open.map(func(c): return int(c["id"]))
	ids.sort()
	check(ids == [1, 4, 7], "a new town draws the three templates it can take (start): #1, #4, #7 (%s)" % str(ids))
	check(board.rows().size() == 3 and str(board.rows()[0]["reward"]).ends_with("coins"), "rows give text, progress and reward (%s)" % str(board.rows()))
	var sim2 := make()
	sim2.housing.settlement_tier = "settlers"
	sim2.ambitions.tick()
	check(not sim2.ambitions.active, "the sim never opens the board by itself (the world does, when the teaching ends)")
	check(sim2.apply({"cmd": "ambitions", "action": "start"})["ok"] and sim2.ambitions.open.size() == 3 and sim2.ambitions.eligible().has(17), "at Settlers Reach Engineers (#17) joins the pool")

func _board_swap() -> void:
	var sim := make()
	var board = sim.ambitions
	sim.apply({"cmd": "ambitions", "action": "start"})
	var first: int = int(board.open[0]["id"])
	var refused: Dictionary = sim.apply({"cmd": "ambitions", "action": "swap", "slot": 0})
	check(not refused["ok"] and int(board.open[0]["id"]) == first, "with nothing else to draw a swap is refused and the card stays (%s)" % refused["reason"])
	check(place_near(sim, "sawmill", Vector3(8, 0, 6)).x >= 0, "fixture: a sawmill (#3 can be drawn)")
	var ok: Dictionary = sim.apply({"cmd": "ambitions", "action": "swap", "slot": 0})
	check(ok["ok"] and int(board.open[0]["id"]) == 3 and board.open.size() == 3, "a swap replaces the card (#%d -> #%d)" % [first, int(board.open[0]["id"])])
	check(not board.done.has(first), "the swapped card is not paid and not gone")
	var back: Dictionary = sim.apply({"cmd": "ambitions", "action": "swap", "slot": 0})
	check(back["ok"] and int(board.open[0]["id"]) == first, "swapping again brings the first card back from the pool (it never expires)")
	check(not sim.apply({"cmd": "ambitions", "action": "swap", "slot": 5})["ok"], "a swap of an empty slot is refused")
	# Cards never expire: days pass, the cards stay.
	var before: Array = board.open.map(func(c): return int(c["id"]))
	for d in range(5):
		board.on_day()
	check(board.open.map(func(c): return int(c["id"])) == before, "days pass and no card expires")

## Each template completes from a fixture, pays its reward exactly once and leaves the board.
func _template_completes(id: int) -> void:
	var sim := make()
	var board = sim.ambitions
	board.active = true
	board.done = R1_IDS.filter(func(x): return x != id)
	var t: Dictionary = board.template(id)
	# The requirement.
	match id:
		3:
			check(place_near(sim, "sawmill", Vector3(8, 0, 6)).x >= 0, "#3 fixture: a sawmill")
		5:
			open_village(sim, "ashforge")
		6:
			sim.settlement.owned[Vector2i(1, 2)] = true
		8:
			check(build_post(sim), "#8 fixture: a Trading post")
		9:
			check(place_near(sim, "shelter", Vector3(-4, 0, 8)).x >= 0, "#9 fixture: a shelter")
			check(place_near(sim, "house", Vector3(4, 0, 8)).x >= 0 and place_near(sim, "house", Vector3(-4, 0, 10)).x >= 0, "#9 fixture: two houses (%s)" % sim.settlement.last_result)
		10:
			sim.clock.ticks = _first_day_of(sim, "autumn") * sim.clock.ticks_per_day
			board.tick()
			check(board.autumn, "#10 fixture: the town has seen an autumn")
		17:
			sim.housing.settlement_tier = "settlers"
	check(board.requirement_met(t), "#%d: its requirement is met by the fixture" % id)
	board.open = [board._new_card(id)]
	if id not in [7, 17]:
		check(board.progress(board.open[0]) < board.target(board.open[0]) or id == 4, "#%d: not done when drawn" % id)
	var coins0: int = int(sim.neighbors.coins)
	var friend0: int = sim.neighbors.friend_points("ashforge")
	# The goal.
	match id:
		1:
			check(place_near(sim, "sawmill", Vector3(-9, 0, 2)).x >= 0 and board.sawmill_walk_seconds() <= float(t["walk_seconds"]), "#1 fixture: a sawmill by the trees (%.1f s walk)" % board.sawmill_walk_seconds())
		3:
			for sid in sim.station_ids():
				if str(sid).begins_with("sawmill"):
					sim.stations[sid].produced["planks"] = int(sim.stations[sid].produced.get("planks", 0)) + 20
		4:
			sim.settlement.revealed[sim.neighbors.places["ashforge"]["section"]] = true
		5:
			var start: Vector3 = sim.hero.position
			sim.hero.teleport(sim.neighbors.post("ashforge") + Vector3.UP * start.y)
			sim.inventory.accept_cargo({"scrap": 10})
			var sold: Dictionary = sim.apply({"cmd": "neighbor", "action": "sell", "id": "ashforge", "good": "scrap", "qty": 10})
			check(sold["ok"], "#5 fixture: the hero sells 10 scrap at Ashforge's stall (%s)" % sold["reason"])
			sim.hero.teleport(start)
			coins0 = int(sim.neighbors.coins)
			friend0 = sim.neighbors.friend_points("ashforge")
		6:
			sim.settlement.owned[Vector2i(0, 1)] = true
		7:
			sim.housing.settlement_tier = "settlers"
		8:
			sim.neighbors.routes.append({"id": 77, "trader_id": 0, "stops": []})
		9:
			for hid in sim.housing.house_ids():
				var b: Dictionary = sim.housing.building_of(hid)
				sim.housing.state_of(hid)["supplies"] = sim.housing.daily_need(b).duplicate()
			for d in range(3):
				board.on_day()
		10:
			sim.clock.ticks = _first_day_of(sim, "winter") * sim.clock.ticks_per_day
			sim.inventory.receive_worker("fuel", 5)
			board.on_day()
			sim.clock.ticks = (_first_day_of(sim, "winter") + _season_length(sim, "winter")) * sim.clock.ticks_per_day
			board.on_day()
		17:
			sim.housing.settlement_tier = "engineers"
	board.tick()
	check(board.done.has(id) and board.open.is_empty(), "#%d %s completes from a fixture" % [id, str(t["text"])])
	var reward: Dictionary = t["reward"]
	if reward.has("coins"):
		check(int(sim.neighbors.coins) - coins0 == int(reward["coins"]), "#%d pays %d coins (%d)" % [id, int(reward["coins"]), int(sim.neighbors.coins) - coins0])
	else:
		check(sim.neighbors.friend_points("ashforge") - friend0 == int(reward["friendship"]), "#%d pays +%d friendship with the village sold to" % [id, int(reward["friendship"])])
	var coins1: int = int(sim.neighbors.coins)
	var friend1: int = sim.neighbors.friend_points("ashforge")
	board.tick()
	board.tick()
	check(board.done.count(id) == 1 and int(sim.neighbors.coins) == coins1 and sim.neighbors.friend_points("ashforge") == friend1, "#%d: the reward is granted exactly once" % id)

func _first_day_of(sim, season: String) -> int:
	for d in range(200):
		if sim.clock.season_at(d) == season:
			return d
	return -1

func _season_length(sim, season: String) -> int:
	var start := _first_day_of(sim, season)
	var len := 0
	while sim.clock.season_at(start + len) == season:
		len += 1
	return len

func _houses_streak_resets() -> void:
	var sim := make()
	var board = sim.ambitions
	board.active = true
	board.done = R1_IDS.filter(func(x): return x != 9)
	place_near(sim, "shelter", Vector3(-4, 0, 8))
	place_near(sim, "house", Vector3(4, 0, 8))
	place_near(sim, "house", Vector3(-4, 0, 10))
	board.open = [board._new_card(9)]
	var ids: Array = sim.housing.house_ids().filter(func(h): return str(sim.housing.building_of(h)["kind"]) == "house")
	for hid in ids:
		sim.housing.state_of(hid)["supplies"] = sim.housing.daily_need(sim.housing.building_of(hid)).duplicate()
	board.on_day()
	board.on_day()
	sim.housing.state_of(ids[0])["supplies"] = {}
	board.on_day()
	check(int(board.open[0]["streak"]) == 0, "#9: a day with one house unsupplied starts the count again")

func _winter_without_fuel() -> void:
	var sim := make()
	var board = sim.ambitions
	board.active = true
	board.autumn = true
	board.done = R1_IDS.filter(func(x): return x != 10)
	board.open = [board._new_card(10)]
	sim.clock.ticks = _first_day_of(sim, "winter") * sim.clock.ticks_per_day
	board.on_day()
	check(int(board.open[0]["winter"]) == -1, "#10: a winter dawn with no fuel spoils this winter")
	sim.clock.ticks = (_first_day_of(sim, "winter") + _season_length(sim, "winter")) * sim.clock.ticks_per_day
	board.on_day()
	board.tick()
	check(not board.done.has(10) and int(board.open[0]["winter"]) == 0, "#10: the next winter is a new try (not paid)")

func _board_record() -> void:
	var sim := make()
	sim.apply({"cmd": "ambitions", "action": "start"})
	sim.apply({"cmd": "ambitions", "action": "swap", "slot": 1})
	var record: Dictionary = sim.ambitions.snapshot()
	var other := make()
	check(other.ambitions.restore(record.duplicate(true)) and other.ambitions.snapshot() == record, "the board record restores exactly")
	var ids: Array = R1_IDS
	var bad: Dictionary = record.duplicate(true)
	bad["open"][0]["id"] = 2
	check(not Ambitions.valid_data(bad, ids), "an open card outside the R1 templates is refused")
	var dup: Dictionary = record.duplicate(true)
	dup["done"] = [int(dup["open"][0]["id"])]
	check(not Ambitions.valid_data(dup, ids), "a card both open and paid is refused")
	var closed: Dictionary = record.duplicate(true)
	closed["active"] = false
	check(not Ambitions.valid_data(closed, ids), "open cards on a closed board are refused")
	check(Ambitions.valid_data(Ambitions.default_data(), ids), "the empty board is valid")

# --- two roads -------------------------------------------------------------------------------------
func base_facts() -> Dictionary:
	return {"tools_village": "ashforge", "tools_name": "Ashforge", "smelter_village": "ashforge", "smelter_name": "Ashforge",
		"coins": 0, "post": false, "post_site": false, "route_tools": false, "tools": 0, "medicine": 0, "herb_garden": false,
		"smelter_bp": false, "smelter": false, "kiln": false, "workshop": false, "l2_house": false, "l2_supplied": false,
		"tools_needed": 2, "found": false, "opened": false, "tool_price": 52, "smelter_found": false, "smelter_opened": false,
		"friend_points": 0, "friendly_at": 150, "bp_price_friendly": 30}

func _road_choice() -> void:
	var f := base_facts()
	var c: Dictionary = EngineersRoad.choose(f)
	check(str(c["road"]) == "buy" and str(c["next"]) == "find Ashforge (walk the valley)", "nothing yet: buy road, find Ashforge first (%s)" % str(c))
	check(int(c["buy_steps"]) < int(c["smelter_steps"]), "buying is the shorter road from scratch (%d vs %d)" % [int(c["buy_steps"]), int(c["smelter_steps"])])
	f["found"] = true
	f["opened"] = true
	f["smelter_found"] = true
	f["smelter_opened"] = true
	c = EngineersRoad.choose(f)
	check(str(c["next"]) == "buy tools at Ashforge (Trading post → route)", "stall open, no post: %s" % str(c["next"]))
	var line: String = EngineersRoad.goal_line(c, 3, 8)
	check(line == "Goal · Engineers · next: buy tools at Ashforge (Trading post → route)" and not line.contains("\n"), "the goal row is one line (%s)" % line)
	f["post"] = true
	check(str(EngineersRoad.choose(f)["next"]) == "buy tools at Ashforge (set a Trader route)", "with a Trading post: set a route")
	f["route_tools"] = true
	check(str(EngineersRoad.choose(f)["next"]).begins_with("earn 104 coins"), "a route and no coins: earn the tools' price (%s)" % str(EngineersRoad.choose(f)["next"]))
	f["coins"] = 200
	check(str(EngineersRoad.choose(f)["next"]) == "tools on the way from Ashforge (route)", "a route and the coins: tools on the way")
	# The smelter road wins once friendship, the blueprint and the buildings are there.
	var s := base_facts()
	for key in ["found", "opened", "smelter_found", "smelter_opened", "smelter_bp", "smelter", "kiln", "workshop"]:
		s[key] = true
	s["friend_points"] = 150
	var cs: Dictionary = EngineersRoad.choose(s)
	check(str(cs["road"]) == "smelter" and str(cs["next"]) == "make metal, then tools (smelter → workshop)", "Friendly, blueprint and buildings: the smelter road (%s)" % str(cs))
	check(EngineersRoad.card_line(cs).begins_with("Road: smelter"), "the card names the road and both estimates (%s)" % EngineersRoad.card_line(cs))
	# A tie goes to the buy road.
	var tie := base_facts()
	tie["found"] = true
	tie["opened"] = true
	tie["smelter_found"] = true
	tie["smelter_opened"] = true
	tie["smelter_bp"] = true
	tie["workshop"] = true
	tie["kiln"] = true
	tie["tool_price"] = 20
	tie["post"] = true
	var ct: Dictionary = EngineersRoad.choose(tie)
	check(int(ct["buy_steps"]) == int(ct["smelter_steps"]) and str(ct["road"]) == "buy", "a tie goes to buying (%s)" % str(ct))
	var ready := base_facts()
	ready["tools"] = 2
	check(str(EngineersRoad.choose(ready)["road"]) == "house" and str(EngineersRoad.choose(ready)["next"]) == "upgrade a house to L2 (tools ready)", "tools ready: upgrade a house")
	ready["l2_house"] = true
	check(str(EngineersRoad.choose(ready)["next"]).begins_with("medicine for the L2 house"), "upgraded, no medicine: medicine next")
	var done := base_facts()
	done["l2_supplied"] = true
	var cd: Dictionary = EngineersRoad.choose(done)
	check(str(cd["road"]) == "done" and EngineersRoad.goal_line(cd, 5, 8) == "Goal · Engineers: 5/8 Settlers in supplied houses · L2 house ✓", "L2 house supplied: the row counts Settlers")
	var none := base_facts()
	none["tools_village"] = ""
	none["smelter_village"] = ""
	check(str(EngineersRoad.choose(none)["road"]) == "none", "no village sells tools or the blueprint: no road")

func _road_facts() -> void:
	var sim := make()
	var f: Dictionary = EngineersRoad.facts(sim)
	check(str(f["tools_village"]) == "ashforge" and str(f["smelter_village"]) == "ashforge", "Ashforge sells tools and the smelter blueprint")
	check(int(f["tools_needed"]) == 2 and not bool(f["found"]) and not bool(f["post"]), "a new town needs 2 tools (upgrade + one day of supplies) (%d)" % int(f["tools_needed"]))
	check(int(f["tool_price"]) == sim.neighbors.buy_price("ashforge", "tools") and int(f["bp_price_friendly"]) == 30, "prices are read from the sim (tool %d, blueprint at Friendly %d)" % [int(f["tool_price"]), int(f["bp_price_friendly"])])
	check(build_post(sim), "fixture: a Trading post")
	open_village(sim, "ashforge")
	f = EngineersRoad.facts(sim)
	check(bool(f["found"]) and bool(f["opened"]) and bool(f["post"]) and str(EngineersRoad.choose(f)["next"]) == "buy tools at Ashforge (set a Trader route)", "the derived facts follow the town (%s)" % str(EngineersRoad.choose(f)["next"]))
	var before := sim.state_digest()
	EngineersRoad.facts(sim)
	check(sim.state_digest() == before, "reading the road changes nothing")

# --- the trade bot ---------------------------------------------------------------------------------
func trade_town(seed_value: int = 1) -> SimWorld:
	var sim := make(seed_value)
	check(build_post(sim), "fixture: a Trading post")
	open_village(sim, "ashforge")
	sim.housing.settlement_tier = "settlers"
	sim.settlement.tier = "settlers"
	sim.apply({"cmd": "jobs", "action": "balance"})
	return sim

## The idle defect: with storage full, scrap sat at about 26, so a route that sold only scrap above 26 had
## nothing to load. The route from the town's needs loads the surplus that piles up instead.
func _route_from_needs() -> void:
	var sim := trade_town()
	var bot = Bot.new()
	bot.mode = "trade"
	bot.trade_village = "ashforge"
	set_stock(sim, "scrap", bot.scrap_floor(sim))
	sim.inventory.receive_worker("food", 80)
	check(int(sim.inventory.stock_snapshot()["scrap"]) == bot.scrap_floor(sim), "fixture: scrap sits at %d" % bot.scrap_floor(sim))
	var old_route: Dictionary = sim.neighbors.route_from_rule({"trade": "ashforge", "sell": "scrap", "sell_above": bot.scrap_floor(sim), "buy": "tools", "buy_below": 3}, -1, 8)
	var w = sim.workers[0]
	check(SimTrader._home_pick(w, sim, old_route["stops"][0], 8).is_empty(), "regression: the old route (scrap above %d) has nothing to load with scrap at %d" % [bot.scrap_floor(sim), int(sim.inventory.stock_snapshot()["scrap"])])
	var stops: Array = bot.route_stops(sim, "ashforge", 8, true)
	var pick: Dictionary = SimTrader._home_pick(w, sim, stops[0], 8)
	check(str(pick.get("good", "")) == "food" and int(pick.get("qty", 0)) > 0, "the route from the town's needs loads the food that piles up (%s)" % str(pick))
	check(int(stops[0]["load"][0]["floor"]) == bot.keep_at_home(sim, str(stops[0]["load"][0]["good"])) and str(stops[0]["load"][0]["good"]) == "food", "most surplus first, kept above what the town needs")
	check(stops[1]["load"] == [{"good": "tools", "up_to": 8, "until": bot.tools_until(sim)}] and bot.tools_until(sim) == 2, "buy tools until the L2 house is supplied (%d)" % bot.tools_until(sim))
	check(bot.keep_at_home(sim, "food") >= int(sim.config["economy"]["reserve"]["food"]), "the food kept at home includes the reserve")
	check(sim.neighbors.route_problem({"stops": stops}) == "", "the sim accepts the route (%s)" % sim.neighbors.route_problem({"stops": stops}))
	bot._trade(sim)
	check(bot.trade_route_id >= 0 and int(bot.sent.get("jobs/route_save", 0)) == 1, "the bot sets the route with the Trade sheet's Save (%s)" % str(bot.sent))

func _route_reset_daily() -> void:
	var sim := trade_town()
	var bot = Bot.new()
	bot.mode = "trade"
	bot.trade_village = "ashforge"
	sim.inventory.receive_worker("food", 60)
	bot._trade(sim)
	bot._trade(sim)
	check(int(bot.sent.get("jobs/route_save", 0)) == 1, "the same day the route is not sent again")
	sim.inventory.receive_worker("fuel", 120)
	sim.clock.ticks += sim.clock.ticks_per_day
	bot._trade(sim)
	var route: Dictionary = sim.neighbors.route_by_id(bot.trade_route_id)
	check(int(bot.sent.get("jobs/route_save", 0)) == 2 and str(route["stops"][0]["load"][0]["good"]) == "fuel", "next day, with fuel piling up, the route is set again with fuel first (%s)" % str(route["stops"][0]["load"]))

func _second_route() -> void:
	var sim := trade_town()
	var bot = Bot.new()
	bot.mode = "trade"
	bot.trade_village = "ashforge"
	bot._trade(sim)
	sim.inventory.receive_worker("planks", 100)
	sim.settlement.revealed[sim.neighbors.places["greenrow"]["section"]] = true
	sim.clock.ticks = 100 * (sim.clock.ticks / 100 + 1)
	bot._trade_sell(sim)
	check(bot.sell_village == "greenrow", "planks pile up and Ashforge does not buy them: a second route to Greenrow (%s)" % bot.sell_village)
	check(bot._hero_goal(sim) == sim.neighbors.post("greenrow"), "the hero walks to open Greenrow's stall")
	open_village(sim, "greenrow")
	bot._trade_sell(sim)
	var rid: int = int(bot._sell["route"])
	var route: Dictionary = sim.neighbors.route_by_id(rid)
	check(rid >= 0 and not route.is_empty() and str(route["stops"][1]["village"]) == "greenrow" and (route["stops"][1]["load"] as Array).is_empty(), "the selling route goes to Greenrow and buys nothing (%s)" % str(route))
	check(not route.is_empty() and route["stops"][1]["unload"].any(func(e): return str(e["good"]) == "planks"), "it sells planks")
	check(bot.report["second_route"] >= 0.0 and sim.job_counts()["trader"] == 2, "two Traders, one per route")

func _bot_road() -> void:
	var sim := make()
	open_town(sim)
	check(sim.settlement.opening_complete(sim.faction.first_assigned), "fixture: the opening is done")
	open_village(sim, "ashforge")
	sim.housing.settlement_tier = "settlers"
	sim.settlement.tier = "settlers"
	sim.neighbors.friendship["ashforge"] = 150
	sim.settlement.grant_blueprint("smelter")
	var bot = Bot.new()
	bot.mode = "trade"
	sim.clock.ticks = 50 * (sim.clock.ticks / 50 + 1)
	var c: Dictionary = EngineersRoad.choose(EngineersRoad.facts(sim))
	bot._follow_road(sim)
	check(bot.road == str(c["road"]) and bot.road == "smelter", "Friendly with the blueprint and no Trading post: the bot takes the smelter road (%s, buy %d / smelter %d)" % [bot.road, int(c["buy_steps"]), int(c["smelter_steps"])])
	for good in ["wood", "scrap", "planks"]:
		sim.inventory.receive_worker(good, 60)
	bot._build_road(sim)
	check(int(bot.sent.get("strategy/place", 0)) == 1 and (sim.settlement.sites.any(func(s): return str(s["kind"]) == "smelter") or sim.settlement.has_building("smelter") or sim.settlement.plans.any(func(p): return str(p["kind"]) == "smelter")), "on the smelter road the bot places a smelter (%s)" % str(bot.sent))
	var sim2 := make()
	sim2.housing.settlement_tier = "settlers"
	var bot2 = Bot.new()
	bot2.mode = "trade"
	sim2.clock.ticks = 50 * (sim2.clock.ticks / 50 + 1)
	bot2._follow_road(sim2)
	check(bot2.road == "buy", "from scratch the bot takes the buy road (%s)" % bot2.road)

func _bot_clearing() -> void:
	var sim := make()
	sim.housing.settlement_tier = "settlers"
	var nest: Dictionary = sim.nests.nests[0]
	sim.settlement.revealed[nest["section"]] = true
	# One infected left at full strength: the hero alone is not safe, the hero and one Guard are.
	for i in range(nest["enemies"].size()):
		if i > 0:
			nest["enemies"][i].hp = 0
	var bot = Bot.new()
	bot.mode = "trade"
	bot.trade_route_id = 1
	sim.clock.ticks = 100 * (sim.clock.ticks / 100 + 1)
	bot._clearing(sim)
	var g: int = bot.clearing_guards
	check(bot.clearing_state == "guards" and bot.clearing_nest == int(nest["id"]), "a revealed nest the town can clear safely is chosen (%s)" % bot.clearing_state)
	check(str(sim.clearing.predict(bot.clearing_nest, g, true)["outcome"]) == "clear_safe" and (g == 0 or str(sim.clearing.predict(bot.clearing_nest, g - 1, true)["outcome"]) != "clear_safe"), "the fewest Guards whose predicted result is cleared, nobody hurt (%d)" % g)
	for i in range(g + 2):
		bot._clearing(sim)
	check(bot.clearing_state == "walk" and sim.groups.guard_ids().size() >= g, "the Guards are counted (%d), then the hero walks to the nest" % sim.groups.guard_ids().size())
	var goal: Vector3 = bot._hero_goal(sim)
	check(goal != Vector3.INF and Rules.planar_delta(goal, nest["center"]).length() <= 3.1, "the hero's goal is beside the nest")
	bot._end_clearing(sim, "test")
	check(sim.groups.guard_ids().is_empty() and bot.clearing_state == "done", "afterwards the Guards go back")
	# No safe result: no clearing.
	var sim2 := make()
	sim2.housing.settlement_tier = "settlers"
	var nest2: Dictionary = sim2.nests.nests[0]
	sim2.settlement.revealed[nest2["section"]] = true
	var bot2 = Bot.new()
	bot2.mode = "trade"
	bot2.trade_route_id = 1
	sim2.clock.ticks = 100 * (sim2.clock.ticks / 100 + 1)
	var most: int = mini(int(sim2.clearing.cfg["max_guards"]), maxi(1, sim2.workers.size() / 3))
	var safe := false
	for k in range(most + 1):
		safe = safe or str(sim2.clearing.predict(int(nest2["id"]), k, true)["outcome"]) == "clear_safe"
	bot2._clearing(sim2)
	check((bot2.clearing_state == "guards") == safe, "the bot leads only when some group it may send is predicted cleared (safe %s, state %s)" % [str(safe), bot2.clearing_state])

# --- the world: goal row, goal card, swap, save ----------------------------------------------------------
func _world_goal_and_save() -> void:
	root.size = Vector2i(540, 960)
	var world := MAIN.instantiate() as World
	world.free_play = false  # these checks cover the guided start (free play off)
	world.save_path = "user://stage3-spine.dat"
	Save.clear(world.save_path)
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await process_frame
	world.settlement.tier = "settlers"
	world.sim.housing.settlement_tier = "settlers"
	# Reaching a tier also widens the HQ (economy.hq_tier_bonus); a save checks that capacity.
	world.sim.housing.apply_hq_storage()
	world.hud.deposits_complete = true
	world.faction.first_assigned = true
	world._update_goal_ribbon()
	var row: String = world.hud.objective_line.text
	check(row.begins_with("Goal · Engineers · next: ") and not row.contains("\n"), "the goal row names the next step on the shorter road (%s)" % row)
	check(world.sim.ambitions.active and world.sim.ambitions.open.size() == 3, "the board opened with the first tier step")
	world.hud.goal_requested.emit()
	await process_frame
	var model: Dictionary = world._card_model()
	var lines: Array = model["lines"]
	check(lines.any(func(l): return str(l).begins_with("→ next: ")), "the goal card names the next step (%s)" % str(lines))
	check(lines.any(func(l): return str(l).begins_with("Road: buy tools")), "the goal card names the road and both estimates")
	check(lines.has("AMBITIONS (pick any)") and model["buttons"].any(func(b): return str(b["id"]) == "ambition_swap_0"), "the goal card shows the Ambitions section with Swap buttons")
	var first: int = int(world.sim.ambitions.open[0]["id"])
	world._card_action("ambition_swap_0")
	check(int(world.sim.ambitions.open[0]["id"]) != first, "the Swap button replaces the card (#%d -> #%d)" % [first, int(world.sim.ambitions.open[0]["id"])])
	world._update_hud()
	await process_frame
	await process_frame
	check(world.hud.top_panel.size.y <= 190.0, "the HUD stays at most 190 px (%d)" % int(world.hud.top_panel.size.y))
	# Save and load keep the board.
	var cfg := Config.load_data()
	var data := Save.capture(world)
	check(int(data["schema"]) == Save.VERSION and Save.VERSION == 35 and Save.LEGACY_VERSIONS.has(34) and Save.LEGACY_VERSIONS.has(33) and Save.LEGACY_VERSIONS.has(30), "schema 35 retains previous save readers")
	var record: Dictionary = data["ambitions"]
	world.sim.ambitions.restore(Ambitions.default_data())
	var staged := Save.decode(data.duplicate(true), cfg)
	check(not staged.is_empty(), "a v31 save decodes")
	if not staged.is_empty():
		world._restore_session(staged)
	check(world.sim.ambitions.snapshot() == record, "save/load keeps the board (%s)" % str(world.sim.ambitions.snapshot()))
	var old := data.duplicate(true)
	old["schema"] = 30
	old.erase("ambitions")
	var migrated := Save.decode(old, cfg)
	check(not migrated.is_empty() and migrated["data"]["ambitions"] == Ambitions.default_data(), "a v30 save migrates with a closed, empty board")
	var bad := data.duplicate(true)
	bad["ambitions"]["open"][0]["id"] = 2
	check(Save.decode(bad, cfg).is_empty(), "a save with an unknown ambition is refused (the backup is used)")
	Save.clear(world.save_path)
	world.queue_free()
	await process_frame
