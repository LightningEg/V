extends SceneTree
## Stage 1 bots (logs/14_AUDIT_AND_GAMEPLAN.md §5, M5-09 part, M1-13): the "balance" player presses only
## Balance for me; the "trade" player forms one Trader route to the tools village; Traders on a route are
## never reassigned by a balance; the new modes skip a plan item the town has no blueprint for.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Bot = preload("res://scripts/tools/reference_bot.gd")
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

func make(seed_value: int = 1) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	return sim

func run(sim: SimWorld, bot, ticks: int) -> void:
	for i in range(ticks):
		bot.act(sim)
		sim.step()
		sim.drain_events()

## Fixture: the opening deposit done (the plan starts after it) with goods to build.
func open_town(sim: SimWorld) -> void:
	sim.inventory.storage_capacity = 400
	sim.apply({"cmd": "jobs", "action": "count", "job": "gatherer", "delta": 1})
	var goal: Dictionary = sim.config["objectives"]["first_deposit"]
	for good in ["wood", "scrap"]:
		# The hero's deposits count for the opening: carry and store in backpack loads.
		var left: int = int(goal[good])
		while left > 0:
			var load: int = mini(left, sim.inventory.cargo_capacity - sim.inventory.cargo_total())
			sim.inventory.accept_cargo({good: load})
			left -= sim.inventory.deposit(sim.inventory.HQ_ID)
		sim.inventory.receive_worker(good, 60)
	sim.inventory.receive_worker("planks", 30)

func _run() -> void:
	_balance_only()
	_balance_on_change()
	_route_command()
	_traders_kept()
	_build_skips()
	print("Stage 1 bots: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

## Balance mode sends Balance for me and nothing else about jobs (no counts, no assignments, no pins).
func _balance_only() -> void:
	var sim := make(1)
	var bot = Bot.new()
	bot.mode = "balance"
	run(sim, bot, int(8 * 60.0 / sim.fixed_step))
	var jobs_keys: Array = []
	for key in bot.sent:
		if str(key).begins_with("jobs/") or str(key).begins_with("faction/"):
			jobs_keys.append(key)
	check(jobs_keys == ["jobs/balance"], "balance mode: the only job command is Balance for me (%s)" % str(bot.sent))
	check(int(bot.sent.get("jobs/balance", 0)) >= 2 and bot.balances >= 2, "balance mode pressed Balance for me more than once in 8 min (%d)" % bot.balances)
	check(sim.faction.first_assigned, "the first balance starts the opening objective")
	for key in bot.sent:
		check(str(key) in ["jobs/balance", "hero/deposit", "strategy/place", "strategy/claim"], "balance mode sends only balance, deposit, place and claim (%s)" % key)
	check(int(bot.sent.get("hero/deposit", 0)) >= 1, "the hero's opening deposit uses the Deposit command")

## A press on each change of the town (a person arrived, a building placed) and at dawn; none otherwise.
func _balance_on_change() -> void:
	var sim := make(2)
	open_town(sim)
	var bot = Bot.new()
	bot.mode = "balance"
	bot._balance_staff(sim)
	check(bot.balances == 1, "the first decision presses Balance for me")
	bot._balance_staff(sim)
	check(bot.balances == 1 and int(bot.sent["jobs/balance"]) == 1, "no change: no second press")
	sim.debug_admit_survivor()
	bot._balance_staff(sim)
	check(int(bot.sent["jobs/balance"]) == 2, "a person arrived: one press")
	var spot := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if spot.x < 0 and sim.settlement.preview("shelter", Vector2i(x, y), false, [])["ok"]:
				spot = Vector2i(x, y)
	var placed: Dictionary = sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": spot, "rotated": false})
	check(spot.x >= 0 and placed["ok"], "fixture: a shelter site placed (%s %s)" % [spot, placed["reason"]])
	bot._balance_staff(sim)
	check(int(bot.sent["jobs/balance"]) == 3, "a site added: one press")
	bot._balance_day = sim.clock.day_index() - 1
	bot._balance_staff(sim)
	check(int(bot.sent["jobs/balance"]) == 4, "a new day: one press at dawn")
	bot._balance_staff(sim)
	check(int(bot.sent["jobs/balance"]) == 4, "same day, same town: no press")

func trade_fixture(sim: SimWorld, bot) -> void:
	sim.inventory.storage_capacity = 400
	sim.inventory.receive_worker("wood", 20)
	sim.inventory.receive_worker("scrap", 10)
	var anchor := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if anchor.x < 0 and sim.settlement.preview("trading_post", Vector2i(x, y), false, [])["ok"]:
				anchor = Vector2i(x, y)
	check(anchor.x >= 0 and sim.settlement.place("trading_post", anchor, false, []), "fixture: a Trading post")
	var id: String = bot.tools_village(sim)
	sim.settlement.revealed[sim.neighbors.places[id]["section"]] = true
	var start := sim.hero.position
	sim.hero.teleport(sim.neighbors.post(id) + Vector3.UP * start.y)
	sim.neighbors.visit_stall()
	sim.hero.teleport(start)
	sim.housing.settlement_tier = "settlers"
	sim.apply({"cmd": "jobs", "action": "balance"})

## The route: a Trader to the village that sells tools, selling scrap above reserve + claim, buying tools below 3.
func _route_command() -> void:
	var sim := make(1)
	var bot = Bot.new()
	bot.mode = "trade"
	var id: String = bot.tools_village(sim)
	check(id == "ashforge" and sim.neighbors.def(id)["sells"].has("tools"), "the tools village is Ashforge (%s)" % id)
	var floor_scrap: int = int(sim.config["economy"]["reserve"]["scrap"]) + int(sim.settlement.cost("claim")["scrap"])
	check(bot.scrap_floor(sim) == floor_scrap and floor_scrap == 26, "scrap kept at home = reserve + claim scrap (%d)" % bot.scrap_floor(sim))
	bot.trade_village = id
	var cmd: Dictionary = bot.route_command(sim, 2)
	check(cmd == {"cmd": "jobs", "action": "trade_route", "id": 2, "village": "ashforge", "sell": "scrap", "sell_above": 26, "buy": "tools", "buy_below": 3}, "the route command is formed as the sim expects (%s)" % str(cmd))
	# Before the stall is open nothing is sent.
	bot._trade(sim)
	check(not bot.sent.has("jobs/count") and not bot.sent.has("jobs/trade_route"), "no Trader before Settlers, a Trading post and an open stall")
	trade_fixture(sim, bot)
	bot._trade(sim)
	check(int(bot.sent.get("jobs/count", 0)) == 1 and int(bot.sent.get("jobs/trade_route", 0)) == 1, "one count and one route command (%s)" % str(bot.sent))
	check(sim.job_counts()["trader"] == 1 and bot.trader_id >= 0 and bot._is_trader(sim, bot.trader_id), "one Trader")
	var route: Dictionary = sim.neighbors.route_of(bot.trader_id)
	check(not route.is_empty() and int(route["id"]) == bot.trade_route_id and bot.report["first_route"] >= 0.0, "the Trader runs the saved route")
	if not route.is_empty():
		var stops: Array = route["stops"]
		check(stops.size() == 3 and str(stops[1]["village"]) == "ashforge", "home -> Ashforge -> home")
		check(stops[0]["load"] == [{"good": "scrap", "up_to": sim.workers[bot.trader_id].cap, "floor": 26}], "home loads scrap above 26 (%s)" % str(stops[0]["load"]))
		check(stops[1]["unload"] == [{"good": "scrap", "keep": 0}] and stops[1]["load"] == [{"good": "tools", "up_to": sim.workers[bot.trader_id].cap, "until": 3}], "Ashforge: sell scrap, buy tools until 3 (%s)" % str(stops[1]))
	bot._route_retry = 0
	bot._trade(sim)
	check(int(bot.sent.get("jobs/count", 0)) == 1 and int(bot.sent.get("jobs/trade_route", 0)) == 1, "a route that holds is not sent again")

## Balance for me never moves a Trader who runs a route; a Trader with no route is still balanced.
func _traders_kept() -> void:
	var sim := make(3)
	var bot = Bot.new()
	bot.mode = "trade"
	trade_fixture(sim, bot)
	bot._trade(sim)
	var tid: int = bot.trader_id
	check(tid >= 0 and not sim.neighbors.route_of(tid).is_empty(), "fixture: a Trader on a route")
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "balance"})
	check(r["ok"] and Roles.job_of(sim.workers[tid].requested_role) == "trader", "jobs balance keeps the routed Trader (%s)" % r["reason"])
	sim.debug_admit_survivor()
	bot._balance_staff(sim)
	check(Roles.job_of(sim.workers[tid].requested_role) == "trader" and sim.job_counts()["trader"] == 1, "the bot's balance press keeps the Trader")
	run(sim, bot, 600)
	check(Roles.job_of(sim.workers[tid].requested_role) == "trader" and not sim.neighbors.route_of(tid).is_empty(), "after 600 ticks of trade mode the Trader still runs the route")
	check(int(bot.sent.get("jobs/count", 0)) == 1, "the bot never re-counts the Trader")
	# A Trader with no route is not protected (Balance keeps its old rule for people with nothing to run).
	var sim2 := make(3)
	sim2.apply({"cmd": "jobs", "action": "balance"})
	sim2.apply({"cmd": "jobs", "action": "count", "job": "trader", "delta": 1})
	check(sim2.job_counts()["trader"] == 1, "fixture: a Trader with no route")
	sim2.apply({"cmd": "jobs", "action": "balance"})
	check(sim2.job_counts()["trader"] == 0, "Balance for me still moves a Trader with no route")

## New modes skip a plan item with no blueprint; legacy still waits on it (the gate depends on it).
func _build_skips() -> void:
	for mode in ["balance", "trade", "legacy"]:
		var sim := make(1)
		open_town(sim)
		check(sim.settlement.opening_complete(sim.faction.first_assigned), "fixture (%s): the opening is complete" % mode)
		check(not sim.settlement.has_blueprint("smelter"), "fixture: no smelter blueprint")
		var bot = Bot.new()
		bot.mode = mode
		bot.plan_override = ["smelter", "shelter"]
		bot._build(sim)
		var shelters := 0
		for id in sim.site_ids():
			if str(sim.sites[id].kind) == "shelter":
				shelters += 1
		if mode == "legacy":
			check(shelters == 0 and not bot.done.has(0) and not bot.done.has(1), "legacy: the blueprint-less smelter still blocks the plan")
		else:
			check(shelters == 1 and bot.done.has(1) and not bot.done.has(0), "%s: the smelter is skipped and the shelter placed" % mode)
		check(not bot.sent.has("strategy/place") or int(bot.sent["strategy/place"]) == (0 if mode == "legacy" else 1), "%s: no place command for the smelter" % mode)
