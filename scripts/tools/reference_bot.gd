extends RefCounted
## Reference player (Phase 2 M7, GDD 20.1): a reasonable, non-optimal staffing and build plan
## that plays ONLY through what a player can do: sim.apply({...}) (through _send, which records them) commands plus steering the
## hero (joystick = route/direction). It never writes sim state. Targets measured from it
## (Settlers about 20 minutes, Engineers about 1.5 hours) are measurements, not pacing gates.
const Layout = preload("res://scripts/core/world_layout.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Roles = preload("res://scripts/core/roles.gd")
## One decision every N steps (the bot reacts about twice a second, like a player).
const DECIDE_EVERY := 5
## Build order; an entry is skipped while unaffordable and retried. "claim" takes a section.
const PLAN := ["sawmill", "shelter", "depot", "shelter", "well", "claim", "house", "house", "well", "depot", "shelter", "kiln", "house", "claim_farm", "farm", "depot", "herb_garden", "well", "claim", "depot", "smelter", "workshop", "house", "house"]
## M1-13 "counts" mode: the town is run only through job counts, Camp placements and the buildings houses
## and the sawmill need (plus the land claims for them). No per-person roles, no pins, no production
## targets, no trading, and the hero stops gathering once the opening deposit is done.
## Stage 1: the first house comes before the first claim. It fits on the starting land and its planks are
## ready by minute 7, while _build tries the list in order and an unpaid claim holds back every later item
## (a claim of 30 wood + 20 scrap + 6 food took until minute 13, so the first house waited until minute 15).
const PLAN_COUNTS := ["sawmill", "shelter", "depot", "shelter", "well", "house", "claim", "camp_wood", "camp_scrap", "house", "camp_food", "well", "depot", "shelter", "kiln", "house", "claim", "house", "house"]
## The M1-13 order (claim first, then the Camps, then two houses), kept so a report can run the old build
## order on the current sim (m7_report / auto_jobs_run --counts-plan=legacy_order) and separate the effect
## of the order from the effect of sim changes. Same items as PLAN_COUNTS, only the order differs.
const PLAN_COUNTS_LEGACY_ORDER := ["sawmill", "shelter", "depot", "shelter", "well", "claim", "camp_wood", "camp_scrap", "house", "house", "camp_food", "well", "depot", "shelter", "kiln", "house", "claim", "house", "house"]
## --counts-plan values: the build order counts, balance and trade modes start from.
const COUNTS_PLANS := ["house_first", "legacy_order"]
## Stage 1 "trade" mode: after Settlers the town trades for tools (logs/14 G2): a Trading post, one
## Trader on one route to the village that sells tools, a farm section and an Herb garden for medicine.
const PLAN_TRADE_EXTRA := ["trading_post", "claim_farm", "herb_garden"]
## Modes:
## * "legacy": the per-person staffing the pacing gate and economy audit are measured with;
## * "counts": M1-13, job counts only;
## * "balance": Stage 1 Balance-for-me player: the counts plan's buildings and claims, staffing only by
##   pressing Balance for me when the town changes (a building, site or station added or finished, a
##   person arrived) and at dawn;
## * "trade": balance staffing plus the trade layer after Settlers (PLAN_TRADE_EXTRA, the hero's walk
##   to the tools village to open its stall, one Trader and one route, the level-2 house).
const MODES := ["legacy", "counts", "balance", "trade"]
var mode := "legacy"
## Which counts build order (COUNTS_PLANS) the counts, balance and trade modes use.
var counts_plan := "house_first"
## Every command the bot sent, "cmd/action" -> count (bot_tests checks what each mode may send).
var sent: Dictionary = {}
## Tests only: a build order to use instead of the mode's plan.
var plan_override: Array = []
## Balance for me: the town signature at the last press and the day it was last pressed.
var _balance_signature: Array = []
var _balance_day := -1
var balances := 0
## Trade mode: the village that sells tools, the Trader's worker id and the next try for the route.
var trade_village := ""
var trader_id := -1
var trade_route_id := -1
var _route_retry := 0
## Routes the sim refused (each one's Trader was counted back to Unassigned; the next try waits for dawn).
var route_refusals := 0
## Units the hero bought at a stall (carried, but not gathered).
var hero_bought := 0
var _pending_bought := 0
var hero_gathered_after_opening := 0
## Role plan by crew size (index = crew position). Operators only count when a station exists.
## Stop making a good once this much is stored.
const LIMIT := {"planks": 14, "water": 6, "fuel": 6, "metal": 6, "tools": 4, "medicine": 4, "components": 4}
const WANT := {"wood": 40, "scrap": 26, "food": 22}
const OPENING_WANT := {"wood": 16, "scrap": 10, "food": 12}
var upgraded := false
var _last_hero := Vector3.ZERO
var _stuck := 0
var plan_index := 0
var done := {}
var report := {"first_station": -1, "settlers": -1, "first_claim": -1, "engineers": -1, "stall_opened": -1, "first_route": -1, "first_trip": -1}
var hero_gathered := 0
var _last_cargo := 0
var _fail_until := {}
var log: Array = []
## Nodes the hero walked to but could not gather from (out of reach behind an obstacle).
var _skip_nodes := {}
## Whole-run activity per job (Stage 1 idle metric): seconds per activity key ("working", "walking",
## "waiting:<reason>") summed from each worker's per-day activity, attributed to the job they hold when sampled.
## The sim's activity already counts a Maker at a station that makes nothing (no input, target met, output
## full) as waiting, unlike SimWorker.time_in, which counts any "operating" as working.
var run_activity := {}
var _activity_seen := {}
var _activity_day := -1

func act(sim) -> void:
	_track(sim)
	_deposit(sim)
	if sim.clock.ticks % DECIDE_EVERY != 0:
		return
	if mode == "counts":
		_counts(sim)
		_build(sim)
		_steer_hero_counts(sim)
		return
	if mode == "balance" or mode == "trade":
		if mode == "trade":
			_trade(sim)
		_balance_staff(sim)
		_build(sim)
		if mode == "trade":
			_upgrade_house(sim)
			_steer_hero_trade(sim)
		else:
			_steer_hero_counts(sim)
		return
	_staff(sim)
	_build(sim)
	_upgrade_house(sim)
	_steer_hero(sim)

func _track(sim) -> void:
	_track_activity(sim)
	var cargo: int = sim.inventory.cargo_total()
	# Goods bought at a stall are carried but not gathered.
	var bought: int = mini(_pending_bought, maxi(0, cargo - _last_cargo))
	_pending_bought = 0
	hero_bought += bought
	if cargo - bought > _last_cargo and not sim.in_safe_zone():
		hero_gathered += cargo - bought - _last_cargo
		if sim.settlement.opening_complete(sim.faction.first_assigned):
			hero_gathered_after_opening += cargo - bought - _last_cargo
	_last_cargo = cargo
	var minute: float = sim.clock.seconds() / 60.0
	if report["first_station"] < 0 and not sim.stations.is_empty():
		report["first_station"] = minute
	if report["first_claim"] < 0 and sim.settlement.owned.size() > 1:
		report["first_claim"] = minute
	var tier: String = sim.housing.settlement_tier
	if report["settlers"] < 0 and tier in ["settlers", "engineers", "pioneers"]:
		report["settlers"] = minute
	if report["engineers"] < 0 and tier in ["engineers", "pioneers"]:
		report["engineers"] = minute
	if trade_village != "" and report["stall_opened"] < 0 and sim.neighbors.opened(trade_village):
		report["stall_opened"] = minute
	if trade_route_id >= 0 and report["first_trip"] < 0 and int(sim.neighbors.route_report(trade_route_id)["trips"]) > 0:
		report["first_trip"] = minute

## Reads (never writes) each worker's activity for the day: the growth since the last sample goes to the
## job the worker holds now. Sampled once per decision and at each dawn (the sim moves the day's activity to
## activity_prev at dawn, so a sample right after it adds the rest of the closed day plus the new one).
func _track_activity(sim) -> void:
	var day: int = sim.clock.day_index()
	# A bot started mid-game counts from its first sample on (not the day before it).
	var rolled := _activity_day >= 0 and day != _activity_day
	if not rolled and _activity_day >= 0 and sim.clock.ticks % DECIDE_EVERY != 0:
		return
	_activity_day = day
	for w in sim.workers:
		var seen: Dictionary = _activity_seen.get(w.recruit_id, {})
		var job: String = Roles.job_of(w.requested_role)
		if not run_activity.has(job):
			run_activity[job] = {}
		var row: Dictionary = run_activity[job]
		if rolled:
			for key in w.activity_prev:
				row[key] = float(row.get(key, 0.0)) + float(w.activity_prev[key]) - float(seen.get(key, 0.0))
			seen = {}
		for key in w.activity:
			row[key] = float(row.get(key, 0.0)) + float(w.activity[key]) - float(seen.get(key, 0.0))
		_activity_seen[w.recruit_id] = w.activity.duplicate()

## Idle share of an activity dictionary: every "waiting:<reason>" second over all seconds (-1 = no time).
static func idle_share(activity: Dictionary) -> float:
	var total := 0.0
	var waiting := 0.0
	for key in activity:
		total += float(activity[key])
		if str(key).begins_with("waiting"):
			waiting += float(activity[key])
	return waiting / total if total > 0.0 else -1.0

## Every command goes through here (a player's tap): recorded, then applied by the sim.
func _send(sim, command: Dictionary) -> Dictionary:
	var key := "%s/%s" % [command.get("cmd", ""), command.get("action", "")]
	sent[key] = int(sent.get(key, 0)) + 1
	var result: Dictionary = sim.apply(command)
	if bool(result.get("ok", false)) and key == "neighbor/buy":
		_pending_bought += int(command.get("qty", 1))
	return result

# --- staffing -------------------------------------------------------------------------
func _staff(sim) -> void:
	# Until the opening deposit is done, keep the crew's targets low so the HQ keeps room for the
	# hero's own deliveries (Phase 3: the starting trees deplete, so the hero's trips take longer).
	var opening: bool = sim.settlement.opening_complete(sim.faction.first_assigned)
	for kind in WANT:
		var want: int = int(WANT[kind]) if opening else int(OPENING_WANT[kind])
		if int(sim.faction.targets[kind]) != want:
			_send(sim, {"cmd": "faction", "action": "target", "value": kind, "quantity": want})
	# Stations: pin one operator where the product is short, release them where it is stored enough
	# (storage is finite; a flooded warehouse starves everything else). Command: jobs/staff.
	var stock: Dictionary = sim.inventory.stock_snapshot()
	for sid in sim.station_ids():
		var st = sim.stations[sid]
		if not st.eligible(sim.settlement.tier):
			continue
		var good := _product(sim, sid)
		var needs: bool = good != "" and int(stock.get(good, 0)) < int(LIMIT.get(good, 10))
		var pinned := 0
		for w in sim.workers:
			if w.workplace == sid:
				pinned += 1
		# Water is staffed first (houses cannot be supplied without it), the rest once the crew has grown.
		if needs and pinned == 0 and _free_crew(sim) > (1 if good == "water" else 2):
			_send(sim, {"cmd": "jobs", "action": "staff", "target": sid, "delta": 1})
		elif not needs and pinned > 0:
			_send(sim, {"cmd": "jobs", "action": "staff", "target": sid, "delta": -1})
	var healthy: Array = []
	for w in sim.workers:
		if w.health_status == "healthy" and w.requested_role != "guard" and w.workplace == "":
			healthy.append(w)
	# Priority: one builder, one hauler (two once the crew is large), then gatherers in turn.
	# M1-01: a Maker also runs any station with inputs, so the builder slot is a Maker only while a
	# site waits; with no site that person gathers (the slot keeps its place so nobody else shifts).
	var sites: int = sim.site_ids().size()
	var builder: String = "maker" if sites > 0 else "gatherer"
	var wanted: Array = [builder, "hauler", "hauler"] if healthy.size() >= 5 else [builder, "hauler"]
	# A growing settlement carries more than it gathers: extra haulers and a second builder.
	for extra in ["hauler", "maker" if sites > 1 else "gatherer", "hauler"]:
		if healthy.size() >= 5 + 2 * (wanted.size() - 2) and wanted.size() < 5:
			wanted.append(extra)
	# A large town refills its houses every day: one more Hauler once the crew has grown.
	if healthy.size() >= 10:
		wanted.append("hauler")
	var gatherers := ["wood", "scrap", "food"]
	var turn := 0
	while wanted.size() < healthy.size():
		wanted.append(gatherers[turn % 3])
		turn += 1
	for i in range(healthy.size()):
		var role: String = wanted[i]
		if role == "gatherer":
			role = _legacy_gather_job(sim, healthy[i])
		if healthy[i].requested_role != role:
			_send(sim, {"cmd": "faction", "action": "assign", "id": healthy[i].recruit_id, "value": role})

## The legacy audit uses directed gathering so its production targets govern every gather trip.
func _legacy_gather_job(sim, worker) -> String:
	var current: String = worker.requested_role
	if worker.cargo > 0 or (WANT.has(current) and worker.role == current and worker.state in ["outbound", "gathering", "returning"]):
		return current
	var stock: Dictionary = sim.inventory.stock_snapshot()
	var best := "hauler"
	var best_cover := INF
	var best_distance := INF
	for kind in sim.job_board.category_order:
		if not WANT.has(kind) or int(stock[kind]) >= int(sim.faction.targets[kind]) or not sim.job_board.gather_open(kind):
			continue
		var carried: int = sim.job_board._carried(kind)
		if int(stock[kind]) + carried >= int(sim.faction.targets[kind]):
			continue
		var cover: float = sim.facts.cover_days(kind, carried)
		var distance: float = sim.fields.nearest_gatherable_distance(kind, worker.position)
		if cover < best_cover - 0.000001 or (is_equal_approx(cover, best_cover) and distance < best_distance):
			best = kind
			best_cover = cover
			best_distance = distance
	return best

## People not pinned to a station (the builder and the transporter come first).
func _free_crew(sim) -> int:
	var n := 0
	for w in sim.workers:
		if w.health_status == "healthy" and w.requested_role != "guard" and w.workplace == "":
			n += 1
	return n

func _product(sim, sid: String) -> String:
	var recipe: Dictionary = sim.stations[sid].recipe_out
	return str(recipe.keys()[0]) if not recipe.is_empty() else ""

# --- building ---------------------------------------------------------------------------
func _build(sim) -> void:
	var plan: Array = PLAN
	var counts_base: Array = PLAN_COUNTS_LEGACY_ORDER if counts_plan == "legacy_order" else PLAN_COUNTS
	if mode == "counts" or mode == "balance":
		plan = counts_base
	elif mode == "trade":
		plan = counts_base + PLAN_TRADE_EXTRA
	if not plan_override.is_empty():
		plan = plan_override
	if plan_index >= plan.size() or not sim.settlement.opening_complete(sim.faction.first_assigned):
		return
	if sim.site_ids().size() >= 2:
		return
	# Items are tried in order; a claim that cannot be paid yet never blocks the rest.
	for i in range(plan_index, plan.size()):
		if done.has(i):
			continue
		var kind: String = plan[i]
		# Trade mode: the trade layer waits for Settlers (the town grows first).
		if mode == "trade" and i >= counts_base.size() and not sim.housing.settlement_tier in ["settlers", "engineers", "pioneers"]:
			return
		var near: Vector3 = Layout.HQ_PAD
		if kind.begins_with("camp_"):
			# A Camp goes beside the field it should work: the wood, scrap or food cluster.
			near = sim.settlement.GOALS[kind.trim_prefix("camp_")]
			kind = "camp"
		# The Balance-for-me modes skip a building the town has no blueprint for (it would block the plan for
		# good). Legacy and counts keep waiting on it, as they were measured (the gate and M1-13 baselines).
		if (mode == "balance" or mode == "trade") and not kind.begins_with("claim") and not sim.settlement.has_blueprint(kind):
			continue
		if _fail_until.get(i, -1) > sim.clock.ticks:
			return
		if kind == "claim" or kind == "claim_farm":
			var sections: Array = [Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)] if kind == "claim" else [Vector2i(0, 2)]
			for section in sections:
				if _send(sim, {"cmd": "strategy", "action": "claim", "cell": section})["ok"]:
					done[i] = true
					log.append("%.1f min: claimed %s" % [sim.clock.seconds() / 60.0, section])
					_advance()
					return
			_fail_until[i] = sim.clock.ticks + 100
			return
		var cost: Dictionary = sim.settlement.cost(kind)
		for good in cost:
			if sim.inventory.available(good) < int(cost[good]):
				return
		var cell := _find_cell(sim, kind, near)
		if cell.x < 0:
			_fail_until[i] = sim.clock.ticks + 200
			return
		if _send(sim, {"cmd": "strategy", "action": "place", "id": kind, "cell": cell, "rotated": false})["ok"]:
			done[i] = true
			_advance()
			log.append("%.1f min: placed %s" % [sim.clock.seconds() / 60.0, kind])
		else:
			_fail_until[i] = sim.clock.ticks + 100
		return

func _advance() -> void:
	while done.has(plan_index):
		plan_index += 1

func _find_cell(sim, kind: String, near: Vector3 = Layout.HQ_PAD) -> Vector2i:
	var cells: Array = []
	for section in sim.settlement.owned:
		for x in range(8):
			for y in range(8):
				var cell: Vector2i = section * 8 + Vector2i(x, y)
				var c: Vector3 = sim.settlement.cell_center(cell)
				cells.append([Rules.planar_delta(near, c).length(), cell])
	cells.sort_custom(func(a, b): return a[0] < b[0])
	for entry in cells:
		if sim.settlement.preview(kind, entry[1], false, [])["ok"]:
			return entry[1]
	return Vector2i(-1, -1)

## One house goes to level 2 once there is a tool for it (Engineers need a supplied L2 house).
func _upgrade_house(sim) -> void:
	if upgraded or sim.housing.settlement_tier != "settlers" or sim.site_ids().size() >= 2:
		return
	if sim.inventory.available("tools") < 1 or sim.inventory.available("planks") < 8 or sim.inventory.available("scrap") < 6:
		return
	for id in sim.housing.house_ids():
		var b: Dictionary = sim.housing.building_of(id)
		if b["kind"] == "house" and sim.housing.level_of(b) == 1:
			if _send(sim, {"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": b["anchor"]})["ok"]:
				upgraded = true
				log.append("%.1f min: upgrading %s to level 2" % [sim.clock.seconds() / 60.0, id])
			return

## Shelters shelter the founders; Engineers need ten people in houses, so once the houses have room
## the shelters are taken down one at a time (residents move into free house beds).
func _retire_shelters(sim) -> void:
	if sim.housing.settlement_tier != "settlers" or sim.clock.ticks % 100 != 0:
		return
	var free := 0
	for id in sim.housing.house_ids():
		var b: Dictionary = sim.housing.building_of(id)
		if b["kind"] == "house" and sim.housing.supplied(id):
			free += sim.housing.free_beds(id)
	for id in sim.housing.house_ids():
		var b: Dictionary = sim.housing.building_of(id)
		if b["kind"] == "shelter" and sim.housing.residents_of(id).size() <= free:
			if _send(sim, {"cmd": "strategy", "action": "demolish", "id": "", "cell": b["anchor"]})["ok"]:
				log.append("%.1f min: retired %s" % [sim.clock.seconds() / 60.0, id])
			return

# --- the hero: gather what is short, carry it home -----------------------------------------
func _steer_hero(sim) -> void:
	var hero = sim.hero
	if not hero.route.is_empty():
		# A player who stops moving notices and steers again.
		if hero.position.distance_to(_last_hero) < 0.05:
			_stuck += 1
		else:
			_stuck = 0
		_last_hero = hero.position
		if _stuck < 6:
			return
		hero.route.clear()
		_stuck = 0
	var target := _hero_station_target(sim)
	if target == Vector3.INF:
		var full: bool = sim.inventory.cargo_total() >= sim.inventory.cargo_capacity
		if full or (sim.inventory.cargo_total() > 0 and _want_kind(sim) == ""):
			target = Layout.HQ_PAD
		else:
			target = _node_point(sim, _want_kind(sim))
	if Rules.planar_delta(hero.position, target).length() > 0.6:
		hero.route = sim.settlement.worker_path(hero.position, target)

## Owner, 2026-12-17: nothing deposits on its own. Like a player, tap Deposit whenever the hero
## stands on the HQ pad or at a depot with goods to store (checked every step, so walking over a
## depot entry counts just as the old automatic drop-off did).
func _deposit(sim) -> void:
	if (sim.in_safe_zone() or sim.settlement.at_depot(sim.hero.position)) and sim.hero_work.depositable(sim) > 0:
		_send(sim, {"cmd": "hero", "action": "deposit"})

func _inputs_ok(sim, st) -> bool:
	var stock: Dictionary = sim.inventory.stock_snapshot()
	for good in st.recipe_in:
		if int(st.input[good]) + int(stock[good]) < int(st.recipe_in[good]):
			return false
	return true

## Stations only the hero can run until there are Engineers: stand at them while goods are short.
func _hero_station_target(sim) -> Vector3:
	if sim.settlement.tier != "settlers":
		return Vector3.INF
	var stock: Dictionary = sim.inventory.stock_snapshot()
	for pair in [["smelter", "metal", 4], ["workshop", "tools", 4]]:
		for sid in sim.station_ids():
			if sid.begins_with(pair[0]) and int(stock[pair[1]]) < int(pair[2]) and _inputs_ok(sim, sim.stations[sid]):
				return sim.stations[sid].point
	return Vector3.INF

func _want_kind(sim) -> String:
	var best := ""
	var ratio := INF
	var stock: Dictionary = sim.inventory.stock_snapshot()
	# The opening asks for scrap and wood in storage: bring what is still missing first.
	if not sim.settlement.opening_complete(sim.faction.first_assigned):
		var deposited: Dictionary = sim.inventory.deposited_snapshot()
		var goal: Dictionary = sim.config["objectives"]["first_deposit"]
		for kind in ["scrap", "wood"]:
			if int(deposited[kind]) < int(goal[kind]):
				return kind
	for kind in WANT:
		var r := float(stock[kind]) / float(WANT[kind])
		if r < ratio:
			ratio = r
			best = kind
	return best if ratio < 1.0 else ""

## Where the hero stands to gather a kind (Phase 3: nodes deplete and are scattered): the nearest
## node of that kind that still holds something, like a player walking to the next tree. Falls back
## to the starting cluster's open ground.
func _node_point(sim, kind: String) -> Vector3:
	var ranked: Array = []
	for id in sim.fields.order:
		var node: Dictionary = sim.fields.nodes[id]
		if str(node["kind"]) != kind or int(node["units"]) <= 0:
			continue
		# Phase A: the bot plays the town; it does not walk into the fogged valley.
		if sim.fields.is_valley_node(str(id)):
			continue
		var p: Vector3 = node["point"]
		ranked.append([Rules.planar_delta(sim.hero.position, p).length() + 0.35 * Rules.planar_delta(Layout.HQ_PAD, p).length(), id])
	ranked.sort_custom(func(a, b): return a[0] < b[0])
	# Skip a node the hero cannot walk to (boxed in by buildings) or could not reach to gather.
	ranked = ranked.filter(func(e): return not _skip_nodes.has(e[1]))
	for entry in ranked.slice(0, 6):
		var stand: Vector3 = sim.fields.stand_point(entry[1])
		var at: Vector3 = sim.fields.nodes[entry[1]]["point"]
		var reach: float = float(sim.config["gather"]["radius"]) * 0.8
		if Rules.planar_delta(stand, at).length() > reach:
			# The shared crew spot can be just outside the hero's own reach: step closer to the node.
			stand = at + Rules.planar_delta(at, stand).normalized() * reach
		if Rules.planar_delta(sim.hero.position, stand).length() <= 0.6:
			if sim.hero_work.selected(sim).is_empty():
				_skip_nodes[entry[1]] = true # arrived, yet out of reach: try the next one
				continue
			return stand
		if not sim.settlement.worker_path(sim.hero.position, stand).is_empty():
			return stand
	return sim.settlement.GOALS.get(kind, Layout.HQ_PAD)

# --- M1-13: the counts-only town ----------------------------------------------------------
## Job counts only (`jobs count`), one step per decision: Makers = station spots (plus one while a site
## waits), Haulers about one per 3 stations and houses, Gatherers = the slots of the Camps built; everyone
## else stays Unassigned and gathers whatever runs out soonest.
func _counts(sim) -> void:
	var counts: Dictionary = sim.job_counts()
	var capacity: Dictionary = sim.job_capacity()
	if not sim.faction.first_assigned:
		# The first count also starts the opening objective (a Gatherer for the first deposit).
		_send(sim, {"cmd": "jobs", "action": "count", "job": "gatherer", "delta": 1})
		return
	var stations: int = sim.station_ids().size()
	var houses: int = sim.housing.house_ids().size()
	var want_makers: int = int(capacity["maker"]["stations"]) + (1 if int(capacity["maker"]["sites"]) > 0 else 0)
	var want_haulers: int = 0 if stations + houses == 0 else maxi(1, int(round(float(stations + houses) / 3.0)))
	var want_gatherers: int = int(capacity["gatherer"]["camp_slots"])
	var people: int = sim.workers.size()
	# Never more than a third of the crew each as Makers and as Haulers (one of each once there is work),
	# so most people keep gathering.
	var third: int = maxi(1, people / 3)
	want_makers = mini(want_makers, third)
	want_haulers = mini(want_haulers, third)
	# Stage 1 bot fix: the three wants must fit the crew. With 4 people and 3 Camps (1 Maker + 1 Hauler +
	# 3 Camp Gatherers) the bot moved one person between Hauler and Gatherer at every decision, so the Camps
	# filled up with nobody hauling. Camp Gatherers take only the people the other two jobs leave.
	want_gatherers = mini(want_gatherers, maxi(0, people - want_makers - want_haulers))
	for pair in [["maker", want_makers], ["hauler", want_haulers], ["gatherer", want_gatherers]]:
		var job: String = pair[0]
		var want: int = int(pair[1])
		if int(counts[job]) < want:
			if int(counts["unassigned"]) > 0 or sim.job_counts()["gatherer"] > 0:
				_send(sim, {"cmd": "jobs", "action": "count", "job": job, "delta": 1})
				return
		elif int(counts[job]) > want and job != "gatherer":
			_send(sim, {"cmd": "jobs", "action": "count", "job": job, "delta": -1})
			return

## The hero finishes the opening deposit like a player, then stays at the HQ pad: no gathering.
func _steer_hero_counts(sim) -> void:
	if not sim.settlement.opening_complete(sim.faction.first_assigned):
		_steer_hero(sim)
		return
	var hero = sim.hero
	if hero.route.is_empty() and Rules.planar_delta(hero.position, Layout.HQ_PAD).length() > 0.6:
		hero.route = sim.settlement.worker_path(hero.position, Layout.HQ_PAD)

# --- Stage 1: the Balance-for-me player -------------------------------------------------------
## The town as the player sees it change: buildings, sites, stations and people.
func _town_signature(sim) -> Array:
	return [sim.settlement.buildings.size(), sim.settlement.sites.size(), sim.stations.size(), sim.workers.size()]

## Press Balance for me when the town changed since the last press, and once each dawn. Nothing else
## touches jobs (the trade mode's Trader is set by count and left alone by the balance).
func _balance_staff(sim) -> void:
	var signature := _town_signature(sim)
	var day: int = sim.clock.day_index()
	if signature == _balance_signature and day == _balance_day:
		return
	_balance_signature = signature
	_balance_day = day
	if bool(_send(sim, {"cmd": "jobs", "action": "balance"}).get("ok", false)):
		balances += 1

# --- Stage 1: the trading player ---------------------------------------------------------------
## The valley village that sells tools ("" when none).
func tools_village(sim) -> String:
	for id in sim.neighbors.order:
		if sim.neighbors.is_valley(id) and sim.neighbors.def(id)["sells"].has("tools"):
			return str(id)
	return ""

## Scrap the route keeps at home: the protected reserve plus what a land claim costs.
func scrap_floor(sim) -> int:
	return int(sim.config["economy"]["reserve"].get("scrap", 0)) + int(sim.settlement.cost("claim").get("scrap", 0))

## The one route: sell scrap above the floor, buy tools while fewer than 3 are stored.
func route_command(sim, worker_id: int) -> Dictionary:
	return {"cmd": "jobs", "action": "trade_route", "id": worker_id, "village": trade_village, "sell": "scrap", "sell_above": scrap_floor(sim), "buy": "tools", "buy_below": 3}

func _settled(sim) -> bool:
	return sim.housing.settlement_tier in ["settlers", "engineers", "pioneers"]

## One Trader and one route, once the Trading post stands and the stall is open; retried until it holds.
## A refused route counts the Trader the bot just added back to Unassigned (jobs count -1) and the next try
## waits for the next dawn, so the bot never holds more than one Trader without a route (a Trader with no
## route is moved by the next Balance for me, and re-adding one at every retry churned people through the job).
func _trade(sim) -> void:
	if trade_village == "":
		trade_village = tools_village(sim)
	if trade_village == "" or not _settled(sim) or not sim.neighbors.opened(trade_village) or sim.neighbors.trade_slots() == 0:
		return
	if trader_id >= 0 and not sim.neighbors.route_of(trader_id).is_empty():
		return
	if sim.clock.ticks < _route_retry:
		return
	_route_retry = sim.clock.ticks + 100
	if not _is_trader(sim, trader_id):
		var before := _trader_ids(sim)
		if not bool(_send(sim, {"cmd": "jobs", "action": "count", "job": "trader", "delta": 1}).get("ok", false)):
			return
		trader_id = -1
		for id in _trader_ids(sim):
			if not before.has(id):
				trader_id = id
		if trader_id < 0:
			return
	var result := _send(sim, route_command(sim, trader_id))
	if bool(result.get("ok", false)):
		trade_route_id = int(result["route"])
		if report["first_route"] < 0:
			report["first_route"] = sim.clock.seconds() / 60.0
		log.append("%.1f min: route %s" % [sim.clock.seconds() / 60.0, sim.neighbors.route_sentence(sim.neighbors.route_by_id(trade_route_id))])
	else:
		log.append("%.1f min: route refused: %s" % [sim.clock.seconds() / 60.0, result.get("reason", "")])
		route_refusals += 1
		if _is_trader(sim, trader_id) and sim.neighbors.route_of(trader_id).is_empty():
			# jobs count -1 returns the worst-fit Trader; with another Trader in town that could be someone
			# else's routed Trader, so then the bot's own Trader is set back to Unassigned by name.
			if _trader_ids(sim).size() == 1:
				_send(sim, {"cmd": "jobs", "action": "count", "job": "trader", "delta": -1})
			else:
				_send(sim, {"cmd": "faction", "action": "assign", "id": trader_id, "value": "unassigned"})
		trader_id = -1
		_route_retry = (sim.clock.day_index() + 1) * sim.clock.ticks_per_day

func _is_trader(sim, id: int) -> bool:
	return id >= 0 and id < sim.workers.size() and Roles.job_of(sim.workers[id].requested_role) == "trader"

func _trader_ids(sim) -> Array:
	var out: Array = []
	for i in range(sim.workers.size()):
		if _is_trader(sim, i):
			out.append(i)
	return out

## Like the counts hero (opening deposit, then park at HQ), except that after Settlers the hero walks
## once to the tools village's trading post to open its stall (the thumbstick: a route), then home.
func _steer_hero_trade(sim) -> void:
	if trade_village == "" or not _settled(sim) or sim.neighbors.opened(trade_village):
		_steer_hero_counts(sim)
		return
	var hero = sim.hero
	var post: Vector3 = sim.neighbors.post(trade_village)
	if not hero.route.is_empty():
		if hero.position.distance_to(_last_hero) < 0.05:
			_stuck += 1
		else:
			_stuck = 0
		_last_hero = hero.position
		if _stuck < 6:
			return
		hero.route.clear()
		_stuck = 0
	if Rules.planar_delta(hero.position, post).length() > 0.6:
		hero.route = sim.settlement.worker_path(hero.position, post)

# --- Stage 1 report ------------------------------------------------------------------------------
## The numbers m7_report and stage1_run print: milestones (minutes, -1 = not yet), who carried the goods
## in (hero gathered / hero bought / workers), idle per job over the last in-game day and over the whole run,
## coins, stall trades and the route's last-3-trip averages.
## Idle is the sim's per-day activity ("waiting:<reason>" over all seconds), so a Maker at a station that
## makes nothing (no input, target met, output full) is idle there.
## * "idle" (the Stage 1 acceptance number): people-weighted idle over the last complete in-game day, the mean
##   over healthy people of each one's idle share (the current day until one has closed);
## * "idle_run": idle share of every person-second of the whole run (run_activity);
## * "idle_by_job" (last day) and "idle_by_job_run" (whole run), per job.
## Milestone minutes: the sim evaluates the settlement tier at dawn (every day_seconds, 2 min) and when a
## building completes or a person arrives, not when a house is supplied, so Settlers mostly lands on an even
## minute. _track reads it every step: the minute is the sim's, not a sampling artefact.
func snapshot(sim) -> Dictionary:
	var workers_gathered := 0
	for k in sim.facts.gathered:
		workers_gathered += int(sim.facts.gathered[k])
	var carried: int = hero_gathered + hero_bought + workers_gathered
	var idle_by_job := {}
	var activity: Dictionary = sim.jobs_activity()
	for job in activity:
		if int(activity[job]["people"]) > 0:
			idle_by_job[job] = {"people": int(activity[job]["people"]), "idle": float(activity[job]["waiting"]), "why": str(activity[job]["top_reason"])}
	var idle_sum := 0.0
	var idle_people := 0
	for w in sim.workers:
		if w.health_status != "healthy":
			continue
		var share := idle_share(w.activity_prev if not w.activity_prev.is_empty() else w.activity)
		if share >= 0.0:
			idle_sum += share
			idle_people += 1
	var idle_by_job_run := {}
	var run_total := {}
	for job in run_activity:
		var share := idle_share(run_activity[job])
		if share >= 0.0:
			var seconds := 0.0
			for key in run_activity[job]:
				seconds += float(run_activity[job][key])
			idle_by_job_run[job] = {"idle": share, "person_minutes": seconds / 60.0}
		for key in run_activity[job]:
			run_total[key] = float(run_total.get(key, 0.0)) + float(run_activity[job][key])
	return {
		"minute": sim.clock.seconds() / 60.0, "mode": mode,
		"first_claim": float(report["first_claim"]), "settlers": float(report["settlers"]), "stall_opened": float(report["stall_opened"]),
		"first_route": float(report["first_route"]), "first_trip": float(report["first_trip"]), "engineers": float(report["engineers"]),
		"hero_gathered": hero_gathered, "hero_bought": hero_bought, "workers_gathered": workers_gathered,
		"hero_share": float(hero_gathered + hero_bought) / float(maxi(1, carried)),
		"hero_gathered_share": float(hero_gathered) / float(maxi(1, carried)),
		"idle_by_job": idle_by_job, "idle": idle_sum / float(idle_people) if idle_people > 0 else 0.0,
		"idle_by_job_run": idle_by_job_run, "idle_run": maxf(0.0, idle_share(run_total)), "route_refusals": route_refusals,
		"coins": int(sim.neighbors.coins), "trades": int(sim.neighbors.trades),
		"route": sim.neighbors.route_report(trade_route_id) if trade_route_id >= 0 else {},
		"people": sim.workers.size(), "tier": str(sim.housing.settlement_tier), "jobs": sim.job_counts(), "balances": balances,
	}

static func minute_text(v: float) -> String:
	return "%.1f" % v if v >= 0.0 else "-"

## One line per snapshot (m7_report checkpoints, stage1_run rows).
static func snapshot_text(s: Dictionary) -> String:
	var idle_parts: Array = []
	for job in s["idle_by_job"]:
		idle_parts.append("%s x%d %d%%" % [job, int(s["idle_by_job"][job]["people"]), roundi(float(s["idle_by_job"][job]["idle"]) * 100.0)])
	var run_parts: Array = []
	for job in s.get("idle_by_job_run", {}):
		run_parts.append("%s %d%%" % [job, roundi(float(s["idle_by_job_run"][job]["idle"]) * 100.0)])
	var route_text := "-"
	if not (s["route"] as Dictionary).is_empty():
		route_text = "%d trips, %d coins, %d goods, %.0f s" % [int(s["route"]["trips"]), int(s["route"]["coins"]), int(s["route"]["goods"]), float(s["route"]["seconds"])]
	return "t=%3d min %s | claim %s settlers %s stall %s route %s trip %s engineers %s | hero gathered %d bought %d workers %d (hero %d%%) | idle last day %d%% [%s] whole run %d%% [%s] | coins %d trades %d | route_report %s | people %d tier %s" % [
		roundi(float(s["minute"])), s["mode"], minute_text(s["first_claim"]), minute_text(s["settlers"]), minute_text(s["stall_opened"]), minute_text(s["first_route"]), minute_text(s["first_trip"]), minute_text(s["engineers"]),
		int(s["hero_gathered"]), int(s["hero_bought"]), int(s["workers_gathered"]), roundi(float(s["hero_share"]) * 100.0), roundi(float(s["idle"]) * 100.0), ", ".join(idle_parts), roundi(float(s.get("idle_run", 0.0)) * 100.0), ", ".join(run_parts),
		int(s["coins"]), int(s["trades"]), route_text, int(s["people"]), s["tier"]]
