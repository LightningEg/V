extends SceneTree
## Stage 1 bots (logs/14_AUDIT_AND_GAMEPLAN.md §5, M5-09 part, M1-13): the "balance" player presses only
## Balance for me; the "trade" player forms one Trader route to the tools village; Traders on a route are
## never reassigned by a balance; the Balance-for-me modes (balance, trade) skip a plan item the town has no
## blueprint for, counts and legacy wait on it; a refused route gives its Trader back (never more than one
## bot-added Trader without a route); --counts-plan picks the counts build order; the idle metric counts a
## Maker at a station that makes nothing as idle.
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
	_route_refused()
	_counts_plans()
	_idle_metric()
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
	check(bot.scrap_floor(sim) == floor_scrap and floor_scrap == 20, "scrap kept at home = reserve + claim scrap (%d)" % bot.scrap_floor(sim))
	bot.trade_village = id
	# Stage 3: the route is a Trade-sheet route (route_save) set from what the town needs.
	var cmd: Dictionary = bot.route_command(sim, 2)
	check(str(cmd["cmd"]) == "jobs" and str(cmd["action"]) == "route_save" and int(cmd["trader"]) == 2 and int(cmd["route"]) == -1 and (cmd["stops"] as Array).size() == 3 and str(cmd["stops"][1]["village"]) == "ashforge", "the route command is a route_save to Ashforge (%s)" % str(cmd))
	# Before the stall is open nothing is sent.
	bot._trade(sim)
	check(not bot.sent.has("jobs/count") and not bot.sent.has("jobs/route_save"), "no Trader before Settlers, a Trading post and an open stall")
	trade_fixture(sim, bot)
	bot._trade(sim)
	check(int(bot.sent.get("jobs/count", 0)) == 1 and int(bot.sent.get("jobs/route_save", 0)) == 1, "one count and one route command (%s)" % str(bot.sent))
	check(sim.job_counts()["trader"] == 1 and bot.trader_id >= 0 and bot._is_trader(sim, bot.trader_id), "one Trader")
	var route: Dictionary = sim.neighbors.route_of(bot.trader_id)
	check(not route.is_empty() and int(route["id"]) == bot.trade_route_id and bot.report["first_route"] >= 0.0, "the Trader runs the saved route")
	if not route.is_empty():
		var stops: Array = route["stops"]
		check(stops.size() == 3 and str(stops[1]["village"]) == "ashforge", "home -> Ashforge -> home")
		var goods: Array = stops[0]["load"].map(func(e): return str(e["good"]))
		check(goods.has("scrap") and goods.has("food") and goods.has("fuel") and stops[0]["load"].all(func(e): return int(e["floor"]) == bot.keep_at_home(sim, str(e["good"]))), "home loads every good Ashforge buys, each above what the town keeps (%s)" % str(stops[0]["load"]))
		check(stops[1]["unload"].map(func(e): return str(e["good"])) == goods and stops[1]["load"] == [{"good": "tools", "up_to": sim.workers[bot.trader_id].cap, "until": bot.tools_until(sim)}], "Ashforge: sell them, buy tools until the L2 house is supplied (%s)" % str(stops[1]))
	bot._route_retry = 0
	bot._trade(sim)
	check(int(bot.sent.get("jobs/count", 0)) == 1 and int(bot.sent.get("jobs/route_save", 0)) == 1, "a route that holds is not sent again the same day")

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

## Balance and trade skip a plan item with no blueprint; legacy and counts still wait on it (the gate and
## the M1-13 counts baseline were measured that way).
func _build_skips() -> void:
	for mode in ["balance", "trade", "legacy", "counts"]:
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
		if mode == "legacy" or mode == "counts":
			check(shelters == 0 and not bot.done.has(0) and not bot.done.has(1), "%s: the blueprint-less smelter still blocks the plan" % mode)
		else:
			check(shelters == 1 and bot.done.has(1) and not bot.done.has(0), "%s: the smelter is skipped and the shelter placed" % mode)
		check(not bot.sent.has("strategy/place") or int(bot.sent["strategy/place"]) == (0 if mode in ["legacy", "counts"] else 1), "%s: no place command for the smelter" % mode)
		if mode == "counts":
			check(not bot.sent.has("strategy/place"), "counts: nothing placed past the blueprint-less item")

## Workers whose requested job is Trader and who run no route.
func unrouted_traders(sim: SimWorld) -> int:
	var count := 0
	for w in sim.workers:
		if w.health_status == "healthy" and Roles.job_of(w.requested_role) == "trader" and sim.neighbors.route_of(w.recruit_id).is_empty():
			count += 1
	return count

## Trader churn: a refused route counts the bot's Trader back (-1) and waits for the next dawn; retries never
## leave more than one bot-added Trader without a route, and the route forms once it can.
func _route_refused() -> void:
	var sim := make(2)
	var bot = Bot.new()
	bot.mode = "trade"
	trade_fixture(sim, bot)
	bot.trade_village = bot.tools_village(sim)
	# Every route slot taken by a route with no Trader, so trade_route is refused ("All N trade routes are in use").
	var stops: Array = sim.neighbors.route_from_rule({"trade": bot.trade_village, "sell": "scrap", "sell_above": 26, "buy": "tools", "buy_below": 3}, -1, 4)["stops"]
	var blockers: Array = []
	for i in range(sim.neighbors.trade_slots()):
		var saved: Dictionary = sim.apply({"cmd": "jobs", "action": "route_save", "route": -1, "stops": stops})
		check(saved["ok"], "fixture: a route with no Trader fills slot %d (%s)" % [i + 1, saved["reason"]])
		blockers.append(int(saved["route"]))
	var day: int = sim.clock.day_index()
	bot._trade(sim)
	check(int(bot.sent.get("jobs/route_save", 0)) == 1 and bot.route_refusals == 1, "the route was sent and refused (%s)" % str(bot.sent))
	check(int(bot.sent.get("jobs/count", 0)) == 2 and sim.job_counts()["trader"] == 0 and unrouted_traders(sim) == 0, "the Trader the bot added was counted back (+1, -1; traders now %d)" % sim.job_counts()["trader"])
	check(bot.trader_id == -1 and bot._route_retry == (day + 1) * sim.clock.ticks_per_day, "the next try waits for the next dawn (retry tick %d)" % bot._route_retry)
	bot._trade(sim)
	check(int(bot.sent.get("jobs/count", 0)) == 2 and int(bot.sent.get("jobs/route_save", 0)) == 1, "no retry before dawn")
	var most := 0
	for attempt in range(4):
		bot._route_retry = 0
		bot._trade(sim)
		most = maxi(most, unrouted_traders(sim))
		check(unrouted_traders(sim) == 0 and sim.job_counts()["trader"] == 0, "retry %d refused again: no Trader left without a route" % (attempt + 1))
	check(bot.route_refusals == 5 and int(bot.sent.get("jobs/count", 0)) == 10, "five refusals, each one +1 and one -1 (%s)" % str(bot.sent))
	# Through a run of trade mode (balances included) the bot never holds more than one unrouted Trader.
	for t in range(1200):
		bot.act(sim)
		sim.step()
		sim.drain_events()
		most = maxi(most, unrouted_traders(sim))
	check(most <= 1, "never more than one Trader without a route (most %d)" % most)
	check(int(bot.sent.get("jobs/count", 0)) % 2 == 0 and unrouted_traders(sim) == 0, "every refused Trader was given back (%s)" % str(bot.sent))
	# Free a slot: the retry at the next dawn forms the route.
	for rid in blockers:
		sim.apply({"cmd": "jobs", "action": "route_remove", "route": rid})
	bot._route_retry = 0
	bot._trade(sim)
	check(bot.trade_route_id >= 0 and bot.trader_id >= 0 and not sim.neighbors.route_of(bot.trader_id).is_empty() and sim.job_counts()["trader"] == 1, "with a free slot the route forms with one Trader")

## --counts-plan: house_first (Stage 1, default) puts the first house before the first claim; legacy_order
## (M1-13) claims first. Same items, different order.
func _counts_plans() -> void:
	var a: Array = Bot.PLAN_COUNTS.duplicate()
	var b: Array = Bot.PLAN_COUNTS_LEGACY_ORDER.duplicate()
	check(a != b, "the two counts orders differ")
	a.sort()
	b.sort()
	check(a == b, "the two counts orders hold the same items")
	check(Bot.PLAN_COUNTS.find("house") < Bot.PLAN_COUNTS.find("claim") and Bot.PLAN_COUNTS_LEGACY_ORDER.find("claim") < Bot.PLAN_COUNTS_LEGACY_ORDER.find("house"), "house_first: house before claim; legacy_order: claim before house")
	check(Bot.new().counts_plan == "house_first" and Bot.COUNTS_PLANS == ["house_first", "legacy_order"], "default counts plan is house_first")
	for plan in Bot.COUNTS_PLANS:
		var sim := make(1)
		open_town(sim)
		var bot = Bot.new()
		bot.mode = "counts"
		bot.counts_plan = plan
		var order: Array = Bot.PLAN_COUNTS if plan == "house_first" else Bot.PLAN_COUNTS_LEGACY_ORDER
		var first := mini(order.find("house"), order.find("claim"))
		# Everything before the first house/claim is taken as done, so _build tries that item first.
		for i in range(first):
			bot.done[i] = true
		bot._advance()
		bot._build(sim)
		var houses := 0
		for id in sim.site_ids():
			if str(sim.sites[id].kind) == "house":
				houses += 1
		if plan == "house_first":
			check(houses == 1 and int(bot.sent.get("strategy/claim", 0)) == 0, "house_first: the first house is placed before any claim (%s)" % str(bot.sent))
		else:
			check(houses == 0 and int(bot.sent.get("strategy/claim", 0)) >= 1, "legacy_order: the claim is tried before the first house (%s)" % str(bot.sent))

## The Stage 1 idle metric: last-day idle is people-weighted from the sim's activity (where a Maker at a
## station that makes nothing is waiting), and the whole-run tally matches the per-day activity.
func _idle_metric() -> void:
	var share: float = Bot.idle_share({"working": 30.0, "walking": 10.0, "waiting:no input": 60.0})
	check(is_equal_approx(share, 0.6), "idle share counts every waiting reason (%.2f)" % share)
	check(Bot.idle_share({}) < 0.0, "no time: no share")
	var sim := make(1)
	var bot = Bot.new()
	bot.mode = "balance"
	var day_ticks: int = sim.clock.ticks_per_day
	run(sim, bot, day_ticks * 3 + 7)
	var snap: Dictionary = bot.snapshot(sim)
	# Last day: the mean over healthy people of each one's waiting share of activity_prev.
	var sum := 0.0
	var heads := 0
	var closed := 0
	for w in sim.workers:
		if w.health_status != "healthy":
			continue
		if not w.activity_prev.is_empty():
			closed += 1
		var one: float = Bot.idle_share(w.activity_prev if not w.activity_prev.is_empty() else w.activity)
		if one >= 0.0:
			sum += one
			heads += 1
	check(closed > 0, "fixture: after three days people have a closed day of activity")
	check(heads > 0 and is_equal_approx(float(snap["idle"]), sum / float(heads)), "idle = people-weighted idle over the last in-game day (%.3f vs %.3f)" % [float(snap["idle"]), sum / float(maxi(1, heads))])
	# Whole run: the bot's tally equals every worker's closed days plus today, to the last decision sample.
	var tallied := 0.0
	for job in bot.run_activity:
		for key in bot.run_activity[job]:
			tallied += float(bot.run_activity[job][key])
	var healthy_seconds := 0.0
	for w in sim.workers:
		for key in w.time_in:
			healthy_seconds += float(w.time_in[key])
	check(tallied > 0.0 and tallied <= healthy_seconds + 0.001 and tallied >= healthy_seconds - float(sim.workers.size()) * sim.fixed_step * (Bot.DECIDE_EVERY + 1), "whole-run activity covers the run (%.1f of %.1f person-s)" % [tallied, healthy_seconds])
	check(snap.has("idle_run") and snap.has("idle_by_job_run") and not (snap["idle_by_job_run"] as Dictionary).is_empty(), "the snapshot reports whole-run idle and its per-job split")
	# A Maker standing at a station that makes nothing is idle (activity "waiting:..."), not working, and the
	# snapshot's idle counts it.
	var sim2 := make(1)
	# The start stock is mostly protected reserve (Stage 1 stock limits), so the fixture pays from fresh stock.
	sim2.inventory.receive_worker("wood", 20)
	sim2.inventory.receive_worker("scrap", 10)
	var anchor := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if anchor.x < 0 and sim2.settlement.preview("sawmill", Vector2i(x, y), false, [])["ok"]:
				anchor = Vector2i(x, y)
	check(anchor.x >= 0 and sim2.settlement.place("sawmill", anchor, false, []), "fixture: a sawmill")
	sim2.sync_stations()
	var sid := ""
	for id in sim2.station_ids():
		sid = id
	check(sid != "", "fixture: the sawmill is a station")
	if sid == "":
		return
	var w0 = sim2.workers[0]
	sim2.apply({"cmd": "faction", "action": "assign", "id": w0.recruit_id, "value": "maker"})
	w0.state = "operating"
	w0.job = {"type": "operate", "station": sid}
	for state in ["waiting_input", "stock_reached", "output_full"]:
		sim2.stations[sid].state = state
		w0.activity = {}
		sim2._account_time(w0, 1.0, w0.position)
		check(not w0.activity.has("working") and Bot.idle_share(w0.activity) == 1.0, "a Maker operating a station that is %s is counted idle (%s)" % [state, str(w0.activity)])
	sim2.stations[sid].state = "working"
	w0.activity = {}
	sim2._account_time(w0, 1.0, w0.position)
	check(w0.activity.has("working") and Bot.idle_share(w0.activity) == 0.0, "a Maker at a station that is making something is working (%s)" % str(w0.activity))
	# Old metric (SimWorker.time_in) called all four seconds working; the new one sees three idle of four.
	check(float(w0.time_in["working"]) >= 4.0, "time_in counts every operating second as working (%.1f)" % float(w0.time_in["working"]))
