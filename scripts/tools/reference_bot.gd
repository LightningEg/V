extends RefCounted
## Reference player (Phase 2 M7, GDD 20.1): a reasonable, non-optimal staffing and build plan
## that plays ONLY through what a player can do: sim.apply({...}) commands plus steering the
## hero (joystick = route/direction). It never writes sim state. Targets measured from it
## (Settlers about 20 minutes, Engineers about 1.5 hours) are measurements, not pacing gates.
const Layout = preload("res://scripts/core/world_layout.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
## One decision every N steps (the bot reacts about twice a second, like a player).
const DECIDE_EVERY := 5
## Build order; an entry is skipped while unaffordable and retried. "claim" takes a section.
const PLAN := ["sawmill", "shelter", "depot", "shelter", "well", "claim", "house", "house", "well", "depot", "shelter", "kiln", "house", "claim_farm", "farm", "depot", "herb_garden", "well", "claim", "depot", "smelter", "workshop", "house", "house"]
## M1-13 "counts" mode: the town is run only through job counts, Camp placements and the buildings houses
## and the sawmill need (plus the land claims for them). No per-person roles, no pins, no production
## targets, no trading, and the hero stops gathering once the opening deposit is done.
const PLAN_COUNTS := ["sawmill", "shelter", "depot", "shelter", "well", "claim", "camp_wood", "camp_scrap", "house", "house", "camp_food", "well", "depot", "shelter", "kiln", "house", "claim", "house", "house"]
## "legacy" = the per-person staffing the pacing gate and economy audit are measured with; "counts" = M1-13.
var mode := "legacy"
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
var report := {"first_station": -1, "settlers": -1, "first_claim": -1, "engineers": -1}
var hero_gathered := 0
var _last_cargo := 0
var _fail_until := {}
var log: Array = []
## Nodes the hero walked to but could not gather from (out of reach behind an obstacle).
var _skip_nodes := {}

func act(sim) -> void:
	_track(sim)
	if sim.clock.ticks % DECIDE_EVERY != 0:
		return
	if mode == "counts":
		_counts(sim)
		_build(sim)
		_steer_hero_counts(sim)
		return
	_staff(sim)
	_build(sim)
	_trade(sim)
	_upgrade_house(sim)
	_steer_hero(sim)

func _track(sim) -> void:
	var cargo: int = sim.inventory.cargo_total()
	if cargo > _last_cargo and not sim.in_safe_zone():
		hero_gathered += cargo - _last_cargo
		if sim.settlement.opening_complete(sim.faction.first_assigned):
			hero_gathered_after_opening += cargo - _last_cargo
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

# --- staffing -------------------------------------------------------------------------
func _staff(sim) -> void:
	# Until the opening deposit is done, keep the crew's targets low so the HQ keeps room for the
	# hero's own deliveries (Phase 3: the starting trees deplete, so the hero's trips take longer).
	var opening: bool = sim.settlement.opening_complete(sim.faction.first_assigned)
	for kind in WANT:
		var want: int = int(WANT[kind]) if opening else int(OPENING_WANT[kind])
		if int(sim.faction.targets[kind]) != want:
			sim.apply({"cmd": "faction", "action": "target", "value": kind, "quantity": want})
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
			sim.apply({"cmd": "jobs", "action": "staff", "target": sid, "delta": 1})
		elif not needs and pinned > 0:
			sim.apply({"cmd": "jobs", "action": "staff", "target": sid, "delta": -1})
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
			sim.apply({"cmd": "faction", "action": "assign", "id": healthy[i].recruit_id, "value": role})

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
	var plan: Array = PLAN_COUNTS if mode == "counts" else PLAN
	if plan_index >= plan.size() or not sim.settlement.opening_complete(sim.faction.first_assigned):
		return
	if sim.site_ids().size() >= 2:
		return
	# Items are tried in order; a claim that cannot be paid yet never blocks the rest.
	for i in range(plan_index, plan.size()):
		if done.has(i):
			continue
		var kind: String = plan[i]
		var near: Vector3 = Layout.HQ_PAD
		if kind.begins_with("camp_"):
			# A Camp goes beside the field it should work: the wood, scrap or food cluster.
			near = sim.settlement.GOALS[kind.trim_prefix("camp_")]
			kind = "camp"
		if _fail_until.get(i, -1) > sim.clock.ticks:
			return
		if kind == "claim" or kind == "claim_farm":
			var sections: Array = [Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)] if kind == "claim" else [Vector2i(0, 2)]
			for section in sections:
				if sim.apply({"cmd": "strategy", "action": "claim", "cell": section})["ok"]:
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
		if sim.apply({"cmd": "strategy", "action": "place", "id": kind, "cell": cell, "rotated": false})["ok"]:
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

# --- barter: the smelter blueprint comes from the road ----------------------------------
func _wants_wagon(sim) -> bool:
	return sim.caravans.present and _next_trade(sim) != ""

## The offer to take now: metal until there is enough, then the smelter blueprint.
func _next_trade(sim) -> String:
	if sim.settlement.blueprints.has("smelter") or false:
		return ""
	var c = sim.caravans
	if c.caravan_id != "rust_road_traders":
		return ""
	var avail := func(good: String) -> int: return sim.inventory.available(good) + int(sim.inventory.cargo_snapshot().get(good, 0))
	if int(c.stock.get("rr5", 0)) > 0 and avail.call("scrap") >= 10 and avail.call("planks") >= 4 and avail.call("metal") >= 3:
		return "rr5"
	if int(c.stock.get("rr3", 0)) > 0 and avail.call("metal") < 3 and avail.call("planks") >= 4 + (4 if avail.call("metal") + int(c.stock["rr3"]) >= 3 else 0):
		return "rr3"
	return ""

func _trade(sim) -> void:
	if not _wants_wagon(sim) or not sim.caravans.at_wagon():
		return
	var offer := _next_trade(sim)
	if offer != "":
		var r: Dictionary = sim.apply({"cmd": "caravan", "action": "trade", "offer": offer, "times": 1})
		if r["ok"]:
			log.append("%.1f min: traded %s" % [sim.clock.seconds() / 60.0, offer])

## One house goes to level 2 once there is a tool for it (Engineers need a supplied L2 house).
func _upgrade_house(sim) -> void:
	if upgraded or sim.housing.settlement_tier != "settlers" or sim.site_ids().size() >= 2:
		return
	if sim.inventory.available("tools") < 1 or sim.inventory.available("planks") < 8 or sim.inventory.available("scrap") < 6:
		return
	for id in sim.housing.house_ids():
		var b: Dictionary = sim.housing.building_of(id)
		if b["kind"] == "house" and sim.housing.level_of(b) == 1:
			if sim.apply({"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": b["anchor"]})["ok"]:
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
			if sim.apply({"cmd": "strategy", "action": "demolish", "id": "", "cell": b["anchor"]})["ok"]:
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
	if target == Vector3.INF and _wants_wagon(sim) and not sim.caravans.at_wagon():
		target = sim.caravans.WAGON_POINT
	if target == Vector3.INF:
		var full: bool = sim.inventory.cargo_total() >= sim.inventory.cargo_capacity
		if full or (sim.inventory.cargo_total() > 0 and _want_kind(sim) == ""):
			target = Layout.HQ_PAD
		else:
			target = _node_point(sim, _want_kind(sim))
	if Rules.planar_delta(hero.position, target).length() > 0.6:
		hero.route = sim.settlement.worker_path(hero.position, target)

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
		sim.apply({"cmd": "jobs", "action": "count", "job": "gatherer", "delta": 1})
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
	for pair in [["maker", want_makers], ["hauler", want_haulers], ["gatherer", want_gatherers]]:
		var job: String = pair[0]
		var want: int = int(pair[1])
		if int(counts[job]) < want:
			if int(counts["unassigned"]) > 0 or sim.job_counts()["gatherer"] > 0:
				sim.apply({"cmd": "jobs", "action": "count", "job": job, "delta": 1})
				return
		elif int(counts[job]) > want and job != "gatherer":
			sim.apply({"cmd": "jobs", "action": "count", "job": job, "delta": -1})
			return

## The hero finishes the opening deposit like a player, then stays at the HQ pad: no gathering.
func _steer_hero_counts(sim) -> void:
	if not sim.settlement.opening_complete(sim.faction.first_assigned):
		_steer_hero(sim)
		return
	var hero = sim.hero
	if hero.route.is_empty() and Rules.planar_delta(hero.position, Layout.HQ_PAD).length() > 0.6:
		hero.route = sim.settlement.worker_path(hero.position, Layout.HQ_PAD)
