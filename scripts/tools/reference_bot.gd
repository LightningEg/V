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
const PLAN := ["sawmill", "shelter", "depot", "shelter", "well", "house", "house", "claim", "depot", "shelter", "kiln", "house", "herb_garden", "smelter", "workshop", "house", "house"]
## Role plan by crew size (index = crew position). Operators only count when a station exists.
## Stop making a good once this much is stored.
const LIMIT := {"planks": 14, "water": 6, "fuel": 6, "metal": 6, "tools": 4, "medicine": 4, "components": 4}
const WANT := {"wood": 46, "scrap": 30, "food": 24}
var plan_index := 0
var done := {}
var report := {"first_station": -1, "settlers": -1, "first_claim": -1, "engineers": -1}
var hero_gathered := 0
var _last_cargo := 0
var _fail_until := {}
var log: Array = []

func act(sim) -> void:
	_track(sim)
	if sim.clock.ticks % DECIDE_EVERY != 0:
		return
	_staff(sim)
	_build(sim)
	_steer_hero(sim)

func _track(sim) -> void:
	var cargo: int = sim.inventory.cargo_total()
	if cargo > _last_cargo and not sim.in_safe_zone():
		hero_gathered += cargo - _last_cargo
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
	for kind in WANT:
		if int(sim.faction.targets[kind]) != int(WANT[kind]):
			sim.apply({"cmd": "faction", "action": "target", "value": kind, "quantity": int(WANT[kind])})
	var healthy: Array = []
	for w in sim.workers:
		if w.health_status == "healthy" and w.requested_role != "guard":
			healthy.append(w)
	# Priority: one builder, one transporter, an operator for each station whose product is
	# short (storage is finite: a full warehouse of planks starves everything else), then
	# gatherers in turn (a second transporter once the crew is large).
	var wanted: Array = ["builder", "transporter", "transporter"] if healthy.size() >= 5 else ["builder", "transporter"]
	var stock: Dictionary = sim.inventory.stock_snapshot()
	for sid in sim.station_ids():
		var good := _product(sim, sid)
		if good != "" and int(stock.get(good, 0)) < int(LIMIT.get(good, 10)):
			wanted.append("operator")
	var gatherers := ["wood", "scrap", "food"]
	var turn := 0
	while wanted.size() < healthy.size():
		if wanted.size() == 8:
			wanted.append("transporter")
		else:
			wanted.append(gatherers[turn % 3])
			turn += 1
	for i in range(healthy.size()):
		var role: String = wanted[i]
		if healthy[i].requested_role != role:
			sim.apply({"cmd": "faction", "action": "assign", "id": healthy[i].recruit_id, "value": role})

func _product(sim, sid: String) -> String:
	var recipe: Dictionary = sim.stations[sid].recipe_out
	return str(recipe.keys()[0]) if not recipe.is_empty() else ""

# --- building ---------------------------------------------------------------------------
func _build(sim) -> void:
	if plan_index >= PLAN.size() or not sim.settlement.opening_complete(sim.faction.first_assigned):
		return
	if sim.site_ids().size() >= 2:
		return
	# Items are tried in order; a claim that cannot be paid yet never blocks the rest.
	for i in range(plan_index, PLAN.size()):
		if done.has(i):
			continue
		var kind: String = PLAN[i]
		if _fail_until.get(i, -1) > sim.clock.ticks:
			return
		if kind == "claim":
			for section in [Vector2i(1, 2), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 0)]:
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
		var cell := _find_cell(sim, kind)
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

func _find_cell(sim, kind: String) -> Vector2i:
	var cells: Array = []
	for section in sim.settlement.owned:
		for x in range(8):
			for y in range(8):
				var cell: Vector2i = section * 8 + Vector2i(x, y)
				var c: Vector3 = sim.settlement.cell_center(cell)
				cells.append([Rules.planar_delta(Layout.HQ_PAD, c).length(), cell])
	cells.sort_custom(func(a, b): return a[0] < b[0])
	for entry in cells:
		if sim.settlement.preview(kind, entry[1], false, [])["ok"]:
			return entry[1]
	return Vector2i(-1, -1)

# --- the hero: gather what is short, carry it home -----------------------------------------
func _steer_hero(sim) -> void:
	var hero = sim.hero
	if not hero.route.is_empty():
		return
	var full: bool = sim.inventory.cargo_total() >= sim.inventory.cargo_capacity
	var target: Vector3
	if full or (sim.inventory.cargo_total() > 0 and _want_kind(sim) == ""):
		target = Layout.HQ_PAD
	else:
		target = _node_point(sim, _want_kind(sim))
	if Rules.planar_delta(hero.position, target).length() > 0.6:
		hero.route = sim.settlement.worker_path(hero.position, target)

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

## Where the hero stands to gather a kind: the open ground at the resource cluster (the same
## spot the crew uses), within the hero's gather radius of the nodes.
func _node_point(sim, kind: String) -> Vector3:
	return sim.settlement.GOALS.get(kind, Layout.HQ_PAD)
