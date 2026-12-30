extends RefCounted
## Headless simulation root. Owns the authoritative models and the fixed-step
## clock. Must not touch Node, Engine.time_scale, physics bodies or wall time.
const ProductionMap = preload("res://scripts/core/production_map.gd")
const Autostore = preload("res://scripts/sim/sim_autostore.gd")
const Growth = preload("res://scripts/sim/sim_growth.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Roles = preload("res://scripts/core/roles.gd")
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const Economy = preload("res://scripts/systems/faction_economy.gd")
const Strategy = preload("res://scripts/systems/strategy.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Land = preload("res://scripts/sim/sim_land.gd")
const Threats = preload("res://scripts/systems/threats.gd")
const Autonomy = preload("res://scripts/systems/autonomy.gd")
const Worker = preload("res://scripts/sim/sim_worker.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const Commands = preload("res://scripts/sim/sim_commands.gd")
const Hero = preload("res://scripts/sim/sim_hero.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const Combat = preload("res://scripts/sim/sim_combat.gd")
const Gear = preload("res://scripts/sim/sim_gear.gd")
const Guards = preload("res://scripts/sim/sim_guards.gd")
const Raids = preload("res://scripts/sim/sim_raids.gd")
const Station = preload("res://scripts/sim/sim_station.gd")
const Flow = preload("res://scripts/sim/sim_flow.gd")
const Neighbors = preload("res://scripts/sim/sim_neighbors.gd")
const Nests = preload("res://scripts/sim/sim_nests.gd")
const Orders = preload("res://scripts/sim/sim_orders.gd")
const Skills = preload("res://scripts/sim/sim_skills.gd")
const Trips = preload("res://scripts/sim/sim_trips.gd")
const Squads = preload("res://scripts/sim/sim_squads.gd")
const Styles = preload("res://scripts/sim/sim_styles.gd")
const Fine = preload("res://scripts/sim/sim_fine.gd")
const Grow = preload("res://scripts/sim/sim_grow.gd")
const Masters = preload("res://scripts/sim/sim_masters.gd")
const Heat = preload("res://scripts/sim/sim_heat.gd")
const Out = preload("res://scripts/sim/sim_out.gd")
const Spoils = preload("res://scripts/sim/sim_spoils.gd")
const Chores = preload("res://scripts/sim/sim_chores.gd")
const Steps = preload("res://scripts/sim/sim_steps.gd")
const Warden = preload("res://scripts/sim/sim_warden.gd")
const Hides = preload("res://scripts/sim/sim_hides.gd")
const Fits = preload("res://scripts/sim/sim_fits.gd")
const Moves = preload("res://scripts/sim/sim_moves.gd")
const Blasts = preload("res://scripts/sim/sim_blasts.gd")
const Cities = preload("res://scripts/sim/sim_cities.gd")
const Content = preload("res://scripts/core/content.gd")
const Housing = preload("res://scripts/sim/sim_housing.gd")
const DayNight = preload("res://scripts/sim/sim_daynight.gd")
const Paths = preload("res://scripts/sim/sim_paths.gd")
const Fields = preload("res://scripts/sim/sim_fields.gd")
const Facts = preload("res://scripts/sim/sim_facts.gd")
const JobBoard = preload("res://scripts/sim/sim_job_board.gd")
const JobRunner = preload("res://scripts/sim/sim_job_runner.gd")
const Site = preload("res://scripts/sim/sim_site.gd")
const Clock = preload("res://scripts/sim/sim_clock.gd")
const Rest = preload("res://scripts/sim/sim_rest.gd")
const Frontier = preload("res://scripts/sim/sim_frontier.gd")
const TradePost = preload("res://scripts/sim/sim_trade_post.gd")
const Army = preload("res://scripts/sim/sim_army.gd")
const Expeditions = preload("res://scripts/sim/sim_expeditions.gd")
const Dealer = preload("res://scripts/sim/sim_dealer.gd")
const Shelf = preload("res://scripts/sim/sim_shelf.gd")
const Roads = preload("res://scripts/sim/sim_roads.gd")
const Home = preload("res://scripts/sim/sim_home.gd")
const AutoStaff = preload("res://scripts/sim/sim_autostaff.gd")
const Ambitions = preload("res://scripts/sim/sim_ambitions.gd")
const DIFFICULTIES := ["relaxed", "standard", "challenge"]
var config: Dictionary
var inventory: Inventory
var faction: Economy
var strategy: Strategy
var settlement: Settlement
## The land of this run (kept by the settlement).
var land: Land:
	get: return settlement.land if settlement != null else null
var risk: Threats
var autonomy: Autonomy = Autonomy.new()
var clock: Clock = Clock.new()
var workers: Array = []
var hero: Hero = Hero.new()
var hero_work: HeroWork = HeroWork.new()
## Goods the hero took from storage for stations (good -> units); not deposited back at the pad (Phase 3).
var hero_fetch: Dictionary = {}
## The part of hero_fetch taken for village orders (runtime only): machines on the way get none of it.
var hero_order: Dictionary = {}
## What the player took out of a store by choice and still carries loose (runtime only): stored again it is no new delivery.
var hero_picked: Dictionary = {}
## The store he took them from: they stay in the bag until he leaves it (runtime only).
var hero_picked_at := ""
## The part taken for building sites, by site, and until when it counts as on its way (runtime only).
var hero_site: Dictionary = {}
var hero_site_until := 0
## Where people stand who have nothing to do.
var rest := Rest.new()
## Gatherable nodes: {id, kind, position}. Views keep their own marker records.
var resource_nodes: Array = []
## Outbound facts for views (sound, text, effects). Drained by the caller.
var events: Array = []
## Production stations by id (one per workshop building).
var stations: Dictionary = {}:
	set(value):
		stations = value
		_station_ids = []
		_lines = {} # a town without machines has none
## Houses, household supplies, tiers and wanderers.
var housing: Housing = Housing.new()
## Night, sleep, lamps and seasons.
var daynight: DayNight = DayNight.new()
## Desire paths: walk counts, dirt/worn/paved tiers.
var paths: Paths = Paths.new()
## Finite gather fields with day-tick regrowth (WO-06).
var fields: Fields = Fields.new()
var facts: Facts = Facts.new()
## Phase 0: live made/used rates per good (derived, not saved).
var flow: Flow = Flow.new()
## Phase B: the three neighbor settlements and the valley coin.
var neighbors: Neighbors = Neighbors.new()
var nests: Nests = Nests.new()
## Fighting in real time, items, hired guards and the attacks (owner, 2026-12-22).
var combat: Combat = Combat.new()
var gear: Gear = Gear.new()
var guards: Guards = Guards.new()
var raids: Raids = Raids.new()
var job_board: JobBoard = JobBoard.new()
## What the villages ask for, and the gifts they gave (owner, 2026-12-22).
var village_orders := Orders.new()
## Trade in two taps: what to sell and buy, the Traders work out the trips (owner, 2026-12-22).
var dealer := Dealer.new()
var shelf := Shelf.new()
var roads := Roads.new()
var home := Home.new()
## The skill tree: what the player did in four branches, and what he learned.
var skills := Skills.new()
## Guards beyond the valley, and the machine parts they bring home.
var trips := Trips.new()
var squads := Squads.new()
var masters := Masters.new()
## Spare fuel makes Smelters and Kilns faster (owner, 2026-12-28).
var heat := Heat.new()
var spoils := Spoils.new()
## Settlers who live on a land, Engineers who raise one, Pioneers who go ahead.
var out := Out.new()
var chores := Chores.new()
var styles := Styles.new()
var fine := Fine.new()
var grow := Grow.new()
var steps := Steps.new()
## The boss at the way out of the valley.
var warden := Warden.new()
var hides := Hides.new()
var fits := Fits.new()
var blasts := Blasts.new()
var moves := Moves.new()
var cities := Cities.new()
## V2 Frontier & Trade (owner 2026-12-10): the frontier beyond the valley, the Market lists,
## visiting traders and route risk, trained fighters, expeditions and automatic staffing.
var frontier: Frontier = Frontier.new()
var trade_post: TradePost = TradePost.new()
var army: Army = Army.new()
var expeditions: Expeditions = Expeditions.new()
var autostaff: AutoStaff = AutoStaff.new()
## Stage 3 (M5-01): the Ambitions board (saved as the top-level "ambitions" record).
var ambitions: Ambitions = Ambitions.new()
## Construction progress by site id (layout lives in settlement.sites).
var sites: Dictionary = {}
## Materials used up by finished buildings (audit counter).
var construction_consumed := {"wood": 0, "scrap": 0, "food": 0}
## Inputs supplied by the view layer each frame; the sim never reads nodes.
var hero_position: Vector3:
	get: return hero.position
## True while the hero fights (no gathering, building or operating then).
var combat_active: bool:
	get: return combat.fighting()
var recruits: Array:
	get: return workers
var difficulty := "relaxed"
var seed_value := 1
var fixed_step := 0.1
var steps_run: int:
	get: return clock.ticks
## Frame inputs and outputs shared with the view layer (plain values only).
var policy_active := false
var halt_reason := ""
var policy_acted := false
var _accumulator_us := 0 # integer microseconds: no float drift in step counts

## `land_number`: 0 = the land as it always was; the real game draws one for every new run (sim_land).
## `city`: "" the valley, else the town beyond the pass (sim_cities).
func setup(settings: Dictionary, seed_input: int, land_number: int = 0, city: String = "") -> bool:
	config = settings
	var player_config: Dictionary = config["player"]
	var economy: Dictionary = config["economy"]
	seed_value = seed_input
	clock.configure(config["clock"])
	fixed_step = clock.step_seconds
	difficulty = str(config["clock"]["default_difficulty"])
	inventory = Inventory.new(int(player_config["backpack_capacity"]), int(economy["storage_capacity"]), economy["initial"])
	inventory.cache_capacity = int(economy.get("cache_capacity", 40))
	inventory.reserves = economy["reserve"].duplicate()
	faction = Economy.new(inventory, config)
	strategy = Strategy.new(inventory, config)
	var ground := Land.new()
	ground.configure(config["content"])
	ground.make(land_number, city)
	settlement = Settlement.new(inventory, config, ground)
	risk = Threats.new(config)
	job_board.configure(self, config)
	village_orders.configure(self)
	dealer.configure(self)
	shelf.configure(self)
	roads.configure(self)
	home.configure(self)
	masters.configure(self)
	heat.configure(self)
	out.configure(self)
	spoils.configure(self)
	chores.configure(self)
	styles.configure(self)
	fine.configure(self)
	grow.configure(self)
	steps.configure(self)
	warden.configure(self)
	hides.configure(self)
	fits.configure(self)
	blasts.configure(self)
	moves.configure(self)
	cities.configure(self)
	skills.configure(self)
	trips.configure(self)
	squads.configure(self)
	housing.configure(self)
	daynight.configure(self)
	paths.configure(self)
	fields.configure(self)
	facts.configure(self)
	neighbors.configure(self)
	nests.configure(self)
	combat.configure(self)
	guards.configure(self)
	gear.configure(self)
	raids.configure(self)
	frontier.configure(self)
	trade_post.configure(self)
	army.configure(self)
	expeditions.configure(self)
	autostaff.configure(self)
	ambitions.configure(self)
	var spawn: Array = player_config["spawn"]
	# Wall boxes are 0.4 m thick, centred on the world edge: playable limit is the inner face minus body radius.
	var combat: Dictionary = config["combat"]
	hero.attack_move_factor = float(combat["attack_move_factor"])
	hero.max_hp = int(player_config["max_hp"])
	hero.hp = hero.max_hp
	hero.configure(Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2])), float(player_config["move_speed"]), float(config["world"]["size"]) / 2.0 - 0.2 - hero.radius)
	# Phase B: the neighbors' ground is blocked before nodes are scattered around it.
	neighbors.place(seed_value)
	nests.place(seed_value)
	land.place(self)
	nests.settle()
	settlement.reserve_places()
	# Phase 3: trees, scrap piles and bushes scattered over the rest of the map (seeded).
	fields.generate(seed_value)
	for i in range(faction.recruited):
		add_worker(i)
	housing.refresh()
	gear.picking = land_number != 0 and city == ""
	return risk.initialize_sites(settlement, seed_input)

func add_worker(id: int) -> Worker:
	var worker := Worker.new()
	worker.configure(id, config["workers"])
	worker.settlement = settlement
	worker.interval = strategy.work_interval()
	worker.board = job_board
	worker.strategy = strategy
	workers.append(worker)
	rest.refresh(self)
	# A building may stand on this person's usual spot by now: they arrive beside it, never inside.
	worker.position = settlement.open_point_near(worker.home)
	housing.give_identity(worker)
	return worker

## Single command entry point. Returns {ok, reason, events}.
func apply(command: Dictionary) -> Dictionary:
	job_board.forget() # a step may be half done: its figures are from before this command
	return Commands.apply(self, command)

## Safe-context gate for commands that change the settlement.
## Physical interaction available at the hero's current position.
func context_snapshot() -> Dictionary:
	var stall := neighbors.at_post()
	var nest: Dictionary = nests.nest_at(settlement.section_of(settlement.cell_at(hero.position)))
	var near_nest := not nest.is_empty() and settlement.is_revealed(nest["section"]) and not nests.danger_at(hero.position, 3.0).is_empty()
	return {"stall": stall, "near_nest": near_nest, "nest_here": int(nest["id"]) if near_nest and not nest["cleared"] else -1, "at_hq": in_safe_zone()}

func commands_allowed() -> bool:
	return true

## Workers must still have clear routes after a building is placed.
## The people a new building may not touch or trap. Who only stands and waits is not one of them: they step aside.
func actor_points() -> Array:
	var points: Array = []
	for worker in workers:
		if worker.health_status != "dead" and not Rest.resting(worker) and not Rest.at_door(worker):
			points.append(worker.position)
	return points

func refresh_worker_intervals() -> void:
	for worker in workers:
		worker.interval = strategy.work_interval()

## Seconds of the current fixed step already elapsed (for view extrapolation).
func step_progress_seconds(slot := 0) -> float:
	var since := _accumulator_us
	if _sliced: # since the turn of this slot
		var step_us := int(roundf(fixed_step * 1000000.0))
		since -= step_us * (slot + 1) / SLOTS
		if _slot == 0 or slot >= _slot:
			since += step_us
	return clampf(float(since) / 1000000.0, 0.0, fixed_step)

## Test/bot-free helper: a survivor appears without housing rules (fixtures that need more
## people). Players only ever get people through wanderers, and rescues.
func debug_admit_survivor() -> int:
	var id: int = faction.arrive()
	if id >= 0:
		admit_worker(id)
		housing.refresh()
	return id

func admit_worker(id: int) -> Worker:
	if id < workers.size():
		var worker: Worker = workers[id]
		worker.position = settlement.open_point_near(worker.home)
		# Only a dead slot is reused, and the dead carry nothing (no protected goods either).
		worker.cargo = 0
		worker.cargo_kind = ""
		worker.cargo_protected = 0
		worker.recover_health()
		worker.interval = strategy.work_interval()
		return worker
	var added := add_worker(id)
	housing.refresh()
	return added

## Advance every healthy worker one step with shared-ledger bookkeeping.
## `crew`: one of the CREWS groups, or everybody.
func tick_workers(delta: float, crew := -1) -> void:
	# Units each kind currently carried by healthy workers; every worker sees the
	# others' share (total minus its own), computed once per step instead of O(n^2).
	var carried := {"wood": 0, "scrap": 0, "food": 0}
	for worker in workers:
		if worker.health_status == "healthy" and carried.has(worker.cargo_kind):
			carried[worker.cargo_kind] += worker.cargo
	job_board.drop_list()
	if not job_board._later and crew <= 0: # where everybody waits can wait a step itself
		rest.refresh(self)
	_mark("rest.refresh")
	var strong := settlement.land.number != 0 or skills.has("g_crew") or skills.has("w_haul") or skills.has("x_twice")
	var pace := skills.gather_pace()
	var crew_pace := 1.0 + skills.power("g_crew")
	var finds := skills.has("g_finds")
	var ground := {} # what the land and the season make of gathering each kind: the same for everybody
	var aura := float(config["hero"]["aura_radius"])
	var on_way := {} # a copy of `carried` for everybody who carries none of it; made again after it changed
	for i in range(maxi(crew, 0), workers.size(), CREWS if crew >= 0 else 1):
		var worker = workers[i]
		if worker.health_status != "healthy":
			continue
		job_board.share_list(worker)
		if strong: # the load depends on the job, and jobs change any time
			worker.cap = housing.load_of(worker)
		var kind: String = worker.work_kind()
		if not carried.has(kind):
			kind = worker.requested_role
		worker.target_policy = faction.targets
		worker.production_target = int(faction.targets.get(kind, -1))
		if worker.gather_until >= 0 and carried.has(kind):
			var override: Dictionary = faction.targets.duplicate()
			override[kind] = worker.gather_until
			worker.target_policy = override
			worker.production_target = worker.gather_until
		if on_way.is_empty():
			on_way = carried.duplicate()
		var others := on_way
		if worker.cargo > 0 and carried.has(worker.cargo_kind):
			others = carried.duplicate()
			others[worker.cargo_kind] -= worker.cargo
		worker.in_flight_by_kind = others
		worker.in_flight_other = int(others.get(kind, 0))
		var before_kind: String = worker.cargo_kind
		var before_position: Vector3 = worker.position
		var before_cargo: int = worker.cargo
		var before_produced: int = worker.produced
		if not out.going.is_empty() and out.is_out(worker.recruit_id) and not combat.hides(worker) and out.step_person(worker, delta):
			paths.count_step(worker.recruit_id, worker.position)
			_account_time(worker, delta, before_position)
			continue
		# Night: people walk home and sleep unless their workplace is lit (or they are Early birds).
		if daynight.rest_step(worker, delta):
			paths.count_step(worker.recruit_id, worker.position)
			_account_time(worker, delta, before_position)
			continue
		# Quick and the transport specialist move faster; the base speed is the trait-adjusted one.
		worker.speed = housing.speed_for(worker) * paths.speed_factor(worker.position)
		if combat.hides(worker):
			combat.step_hider(worker, delta)
		elif JobRunner.active(worker):
			JobRunner.step(worker, self, delta)
		else:
			# How fast this one gathers: only asked for people who may be gathering.
			if not ground.has(kind):
				ground[kind] = [settlement.regional_factor(kind), daynight.gather_factor(kind)]
			worker.work_factor = ground[kind][0] / housing.work_bonus(worker, "gather") / ground[kind][1] / pace
			# Hero perk: workers near the hero work a little faster (balance: hero.aura_*).
			if Rules.planar_delta(hero.position, worker.position).length() <= aura:
				worker.work_factor *= float(config["hero"]["aura_interval_factor"])
			if strong and (worker.requested_role == "gatherer" or carried.has(worker.requested_role)):
				worker.work_factor /= crew_pace
			worker.step(delta, inventory)
		if worker.requested_role == "trader" or combat.hides(worker):
			job_board.drop_list()
		paths.count_step(worker.recruit_id, worker.position)
		if worker.produced > before_produced:
			housing.count_action(worker, "gather")
			facts.count_gathered(worker.cargo_kind)
			if finds:
				skills.find(worker.cargo_kind, before_produced, worker.produced)
			land.gathered(self, worker.position, worker.produced - before_produced, worker.cargo_kind)
		_account_time(worker, delta, before_position)
		# Keep totals live so later workers see this worker's updated cargo, exactly
		# as the per-worker recount did.
		if worker.cargo != before_cargo or worker.cargo_kind != before_kind:
			if carried.has(before_kind):
				carried[before_kind] -= before_cargo
			if carried.has(worker.cargo_kind):
				carried[worker.cargo_kind] += worker.cargo
			on_way = {}
	job_board.share_list(null)

## Next entry in the configured speed table, wrapping to 1x.
func next_speed(current: int) -> int:
	var speeds: Array[int] = speed_table()
	var index := speeds.find(current)
	return speeds[(index + 1) % speeds.size()] if index >= 0 else 1

## Configured speed multipliers as integers (JSON numbers load as floats).
func speed_table() -> Array[int]:
	var table: Array[int] = []
	for value in config["clock"]["speeds"]:
		table.append(int(value))
	return table

func add_resource_node(id: String, kind: String, point: Vector3) -> void:
	for node in resource_nodes:
		if node["id"] == id:
			return
	resource_nodes.append({"id": id, "kind": kind, "position": point})
	fields.register(id, kind, point)

func in_safe_zone() -> bool:
	return Rules.planar_delta(Layout.HQ_PAD, hero.position).length() <= float(config["world"]["deposit_radius"])

func emit_event(event: Dictionary) -> void:
	ambitions.on_event(event)
	dealer.on_event(event)
	flow.on_event(event)
	if events.size() < 256:
		events.append(event)

func drain_events() -> Array:
	var out := events
	events = []
	return out

## Create/update/remove stations to match the built station buildings (call after layout
## changes). Every station building in the content data gets a station running its first
## recipe; an upgrade only grows spots and buffers, never touching the contents.
func sync_stations() -> void:
	Rest.step_aside(self)
	var wanted := {}
	for building in settlement.buildings:
		var spec: Dictionary = settlement.spec(building["kind"])
		if spec.is_empty() or not spec.has("station"):
			continue
		var id := station_id(building["kind"], building["anchor"])
		wanted[id] = true
		var level := int(building.get("level", 1))
		if stations.has(id):
			_raise_station(stations[id], building["kind"], level)
			continue
		stations[id] = Station.for_building(config, settlement, building)
		skills.fit(stations[id])
		_start_like_others(id)
	for id in stations.keys():
		if not wanted.has(Station.machine_of(id)):
			stations.erase(id)
	sync_lines()
	_follow_places()
	trips.sync_machines()
	if army.sim != null:
		army.sync_buildings()
	_let_go()

func _raise_station(station, kind: String, level: int) -> void:
	var before: int = station.level_now
	station.apply_level(settlement.level_spec(kind, level), level)
	if before != level: # from level 5 on it works fast or fine (sim_styles.gd)
		skills.fit(station)

## Every line a machine's level or a skill has opened. One that is there stays.
func sync_lines() -> void:
	for building in settlement.buildings:
		var spec: Dictionary = settlement.spec(building["kind"])
		if spec.is_empty() or not spec.has("station"):
			continue
		var level := int(building.get("level", 1))
		for recipe_id in spec["recipes"].slice(1):
			var id := station_id(building["kind"], building["anchor"]) + Station.LINE_MARK + str(recipe_id)
			if stations.has(id):
				_raise_station(stations[id], building["kind"], level)
			elif skills.line_open(str(recipe_id), level):
				stations[id] = Station.for_building(config, settlement, building, str(recipe_id), true)
				skills.fit(stations[id])
				_start_like_others(id)
	_station_ids = []
	_lines = {}

## All lines of the machine a station belongs to, the first one first.
func lines(id: String) -> Array:
	station_ids()
	return _lines.get(Station.machine_of(id), [])

## What the whole machine is doing: "working" while one line runs.
func machine_state(id: String) -> String:
	var all := lines(id)
	for line in all:
		if line.state == "working":
			return "working"
	return str(all[0].state) if not all.is_empty() else ""

## The lines of a machine people work at (a line that runs alone has no places).
func crew_lines(id: String) -> Array:
	return lines(id).filter(func(line): return line.spots > 0)

## How many people can work at a machine: its places serve all its lines at once. 0 = it needs nobody.
func places(id: String) -> int:
	var most := 0
	for line in lines(id):
		most = maxi(most, int(line.spots))
	return most

## The season, the villages and the ground: how much faster (or slower) a machine runs by itself.
func run_factor(station) -> float:
	if not _paces_held: # a card asks
		return _run_factor(station)
	if not _paces.has(station.id):
		_paces[station.id] = _run_factor(station)
	return _paces[station.id]

## Kept while the machines run, until the day, a friendship or the land changes.
var _paces := {}
var _paces_of := []
var _paces_held := false
func _run_factor(station) -> float:
	return daynight.farm_factor(station.kind) * neighbors.farm_factor(station.kind) * land.work_factor(station.kind)

## What the machines that need nothing bring in of a good a day.
func made_alone(good: String) -> float:
	var total := 0.0
	for id in station_ids():
		var st = stations[id]
		if not st.alone.is_empty() and not st.paused and st.recipe_out.has(good):
			total += float(st.recipe_out[good]) * float(config["clock"]["day_seconds"]) / float(st.batch_seconds()) * st.own_rate() * run_factor(st)
	return total

## The machines: one id for each, whatever number of lines it has.
func machine_ids() -> Array:
	station_ids()
	return _lines.keys()

## Nobody keeps a place, an errand or a route at a building that is gone (a save would be refused).
func _let_go() -> void:
	var gone := func(end) -> bool:
		if not end is Dictionary:
			return false
		var id := str(end.get("id", ""))
		return (end.get("type") == "station" and not stations.has(id)) or (end.get("type") == "holder" and not inventory.has_holder(id))
	for w in workers:
		if w.workplace != "" and (not stations.has(w.workplace) or places(w.workplace) == 0):
			w.workplace = ""
		if w.drop_station != "" and not stations.has(w.drop_station):
			w.drop_station = ""
		if not w.route_def.is_empty() and (gone.call(w.route_def.get("from")) or gone.call(w.route_def.get("to"))):
			w.route_def = {}
		if w.job.has("more"): # further stops of the load that are gone: the save would be refused as long as he carries it
			w.job["more"] = w.job["more"].filter(func(part): return not gone.call(part["to"]))
			job_board.forget_people()
			if w.job["more"].is_empty():
				w.job.erase("more")
		if (w.job.get("type") == "operate" and not stations.has(str(w.job.get("station", "")))) or gone.call(w.job.get("from")) or gone.call(w.job.get("to")):
			w.job = {}
			if w.health_status == "healthy" and not w.away and not combat.hides(w):
				combat._back_to_work(w)

## The same product line of every machine of this kind, this one included.
func same_lines(sid: String) -> Array:
	var kind: String = stations[sid].kind
	var line := sid.trim_prefix(Station.machine_of(sid))
	return stations.keys().filter(func(id): return stations[id].kind == kind and str(id).trim_prefix(Station.machine_of(id)) == line).map(func(id): return stations[id])

## Switch a line off or on again, on every machine of its kind at once (owner, 2026-12-25). What lies in them goes back
## to storage first; no room for all of it, no change.
func pause_line(sid: String, off: bool) -> Dictionary:
	if not stations.has(sid):
		return {"ok": false, "reason": "No such machine."}
	var all := same_lines(sid)
	var turn := all.filter(func(st): return st.paused != off)
	if turn.is_empty():
		return {"ok": true, "reason": ""}
	if off:
		var goods := {}
		var rounds := 0
		for station in turn:
			for pile in [station.input, station.output]:
				for good in pile:
					if good == "ammo":
						rounds += int(pile[good])
					elif int(pile[good]) > 0:
						goods[good] = int(goods.get(good, 0)) + int(pile[good])
		if rounds > 0 and rounds > strategy.locker_capacity() - strategy.ammo_locker:
			return {"ok": false, "reason": "The ammo locker is full."}
		if not goods.is_empty() and not inventory.transact({}, goods):
			return {"ok": false, "reason": "No room in storage."}
		strategy.ammo_locker += rounds
	for station in turn:
		if off:
			station.empty()
		station.paused = off
	job_board.drop_list()
	if all.size() < 2:
		return {"ok": true, "reason": ""}
	var made: Dictionary = all[0].recipe_out
	var name := ProductionMap.good_name(config["content"], str(made.keys()[0])) if not made.is_empty() else "Line"
	return {"ok": true, "reason": "%s ×%d: %s %s" % [str(settlement.spec(all[0].kind).get("name", str(all[0].kind).capitalize())), all.size(), name.to_lower(), "off" if off else "on"]}

## A new machine or line starts as the others of its kind are: off when all of them are off.
func _start_like_others(id: String) -> void:
	var others := same_lines(id).filter(func(st): return st != stations[id])
	stations[id].paused = not others.is_empty() and others.all(func(st): return st.paused)

## Some goods of the first line go straight into the next one, without a walk through storage.
func _pass_on(id: String) -> void:
	var first = stations[id]
	for line in lines(id).slice(1):
		if line.paused or job_board.limit_reached(line):
			continue
		for good in line.recipe_in:
			if int(first.output.get(good, 0)) <= 0:
				continue
			var room: int = line.input_room_for(good) - job_board.in_transit_to(good, "station", line.id)
			var part := mini(mini(int(first.output[good]) - job_board.in_transit_from(good, "station", id), room), job_board.saved_draw(line, good, job_board.pending_need()))
			if part > 0:
				line.accept_input(good, first.take_output(good, part))

## A station with goods inside must be emptied before its building can be removed.
func station_blocking_demolition(cell: Vector2i):
	var index := settlement.building_at(cell)
	if index < 0:
		return null
	var building: Dictionary = settlement.buildings[index]
	var id := station_id(building["kind"], building["anchor"])
	for line in lines(id):
		if line.input_total() > 0 or line.output_total() > 0:
			return line
	return null

func site_ids() -> Array:
	var ids: Array = sites.keys()
	ids.sort()
	return ids

## Create dynamic state for every layout site that lacks it (after placement or restore).
func sync_sites() -> void:
	fields.clear_built()
	Rest.step_aside(self)
	for item in settlement.sites:
		if not sites.has(item["id"]):
			var state := Site.new()
			var target_level: int = int(item.get("level_to", 1))
			state.configure(item, settlement.site_price(item), settlement.build_work(item["kind"], target_level), config["construction"])
			sites[item["id"]] = state
	_follow_places()
	for id in sites.keys():
		var found := false
		for item in settlement.sites:
			found = found or item["id"] == id
		if not found:
			sites.erase(id)

## Where people meet a building changes with what is built round it (settlement._meet_again): machines, sites and the people who
## work there follow.
func _follow_places() -> void:
	for building in settlement.buildings:
		if settlement.spec(building["kind"]).has("station"):
			var at := Vector3(building["access"].x, 0.0, building["access"].z)
			for line in lines(station_id(building["kind"], building["anchor"])):
				line.point = at
	for item in settlement.sites:
		if sites.has(item["id"]):
			sites[item["id"]].point = Vector3(item["access"].x, 0.0, item["access"].z)
	for w in workers:
		if w.state in ["operating", "building"]:
			JobRunner.follow_door(w, self)

## Place a construction site: cells claimed, materials reserved (nothing consumed yet).
func place_site(kind: String, anchor: Vector2i, rotated: bool) -> bool:
	if not settlement.place_site(kind, anchor, rotated, actor_points()):
		return false
	sync_sites()
	return true

## Give a worker a crafted backpack (returning the old one to the HQ store). Atomic.
func assign_pack(id: int, size: int) -> bool:
	var worker: Worker = workers[id]
	if worker.pack == size:
		return true
	var carry_bonus := int(housing.trait_effect(worker, "carry"))
	if worker.cargo > size + carry_bonus:
		return false
	if size > 8 and strategy.gear_count("backpack_%d" % size) < 1:
		return false
	if size > 8:
		strategy.take_gear("backpack_%d" % size)
	if worker.pack > 8:
		strategy.add_gear("backpack_%d" % worker.pack, 1)
	worker.pack = size
	housing.apply_traits(worker)
	return true

## Plan paving on one settlement cell (materials reserved, built by people).
func place_paving(cell: Vector2i) -> bool:
	if not settlement.place_paving_site(cell):
		return false
	sync_sites()
	return true

## Effective number of people working on a site: NPC builders on site, and the hero
## standing there (the hero works faster: hero.site_work_factor).
func builders_at(site, target: Variant = false) -> float:
	var total := 0.0
	if target is bool:
		target = HeroWork.work_target(self)
	if not combat_active and target == site:
		total += float(config["hero"]["site_work_factor"])
	for worker in workers:
		if worker.health_status == "healthy" and worker.state == "building" and worker.job.get("site") == site.id and site.within_reach(worker.position):
			total += housing.work_bonus(worker, "build")
	return total * daynight.build_factor()

## Goods a site still lacks that neither lie set aside in a store nor are being carried to it.
func site_gap(id: String, good: String) -> int:
	var gap: int = sites[id].missing(good) - int(inventory.site_reservation(id).get(good, 0))
	if gap <= 0:
		return 0
	for worker in workers:
		var job: Dictionary = worker.job
		if worker.state == "to_dest" and worker.cargo_kind == good and job.get("type") == "transport" and job["to"]["type"] == "site" and job["to"]["id"] == id and not bool(job.get("own_cargo", false)):
			gap -= worker.cargo
	return maxi(0, gap - HeroWork.for_site(self, id, good))

## People run home in an attack and put their load back into a store, or a store falls: the site asks for
## those goods again, else nothing would ever be brought to it.
func renew_site_promises() -> void:
	for id in site_ids():
		for good in sites[id].needs:
			var gap := site_gap(id, good)
			if gap > 0:
				inventory.promise_more(id, good, gap)

func tick_sites(delta: float) -> void:
	if clock.ticks % 10 == 0:
		renew_site_promises()
	var target = HeroWork.work_target(self) if not sites.is_empty() else null
	for id in site_ids():
		var site = sites[id]
		var units_before: int = site.work_done
		site.step(delta, builders_at(site, target) + (1.0 if skills.has("x_alone") else 0.0), skills.build_pace(id.begins_with("upgrade_")))
		if site.work_done > units_before:
			for worker in workers:
				if worker.health_status == "healthy" and worker.state == "building" and worker.job.get("site") == site.id and site.within_reach(worker.position):
					for i in range(site.work_done - units_before):
						housing.count_action(worker, "build")
		if site.complete():
			finish_site(id)

func finish_site(id: String) -> void:
	var site = sites[id]
	for good in site.delivered:
		construction_consumed[good] = int(construction_consumed.get(good, 0)) + int(site.delivered[good])
	inventory.release_site(id)
	if skills.has("d_back"):
		for good in site.delivered:
			facts.count_found(good, inventory.receive_worker(good, int(site.delivered[good]) / 10))
	var kind: String = site.kind
	var point: Vector3 = site.point
	_mark("tick_sites")
	settlement.complete_site(id)
	job_board.enough_for_now()
	_mark("site done: ground and ways")
	sites.erase(id)
	_leave_site(id)
	sync_sites()
	_mark("site done: sites")
	sync_stations()
	_mark("site done: stations")
	housing.refresh()
	_mark("site done: housing")
	daynight.sync_lamps()
	if kind == "paving":
		paths.mark_dirty()
	if kind == "trading_post":
		dealer.post_ready()
	emit_event({"type": "site_completed", "id": id, "kind": kind, "point": point})

## Nobody keeps a job at a site that is no more: its id can be used again at once, and a save with such a job is
## refused. Cargo follows the ordinary return route.
func _leave_site(id: String) -> void:
	for worker in workers:
		var destination: Dictionary = worker.job.get("to", {})
		if worker.job.get("site") == id or (destination.get("type") == "site" and destination.get("id") == id):
			if worker.cargo > 0:
				worker._begin_return()
			else:
				worker.job = {}
				worker.route.clear()
				worker.state = "waiting"

## Undo releases a reservation. A started site follows the same salvage rule as a building.
func site_removal_preview(id: String) -> Dictionary:
	if not sites.has(id):
		return {"ok": false, "undo": false, "refund": {}, "reason": "No such construction site."}
	var site: Site = sites[id]
	var undo := site.delivered_total() == 0
	var refund := settlement.demolition_refund(site.delivered)
	var total := 0
	for amount in refund.values():
		total += int(amount)
	var fits := total <= inventory.free_storage()
	return {"ok": fits, "undo": undo, "refund": refund,
		"reason": "" if fits else "Free storage for the demolition refund."}

func cancel_site(id: String) -> bool:
	var preview := site_removal_preview(id)
	if not preview["ok"] or not preview["undo"]:
		settlement.last_result = preview["reason"] if not preview["ok"] else "Construction has received materials. Use Demolish."
		return false
	return _remove_site(id, preview["refund"], true)

func demolish_site(id: String) -> bool:
	var preview := site_removal_preview(id)
	if not preview["ok"]:
		settlement.last_result = preview["reason"]
		return false
	return _remove_site(id, preview["refund"], preview["undo"])

func _remove_site(id: String, refund: Dictionary, undo: bool) -> bool:
	if not refund.is_empty() and not inventory.transact({}, refund):
		settlement.last_result = "Refund cannot fit."
		return false
	var site: Site = sites[id]
	for good in site.delivered:
		construction_consumed[good] = int(construction_consumed.get(good, 0)) + int(site.delivered[good]) - int(refund.get(good, 0))
	inventory.release_site(id)
	settlement.remove_site(id)
	sites.erase(id)
	_leave_site(id)
	settlement.last_result = "Placement undone." if undo else "Site demolished."
	emit_event({"type": "site_cancelled", "id": id})
	return true

func station_id(kind: String, anchor: Vector2i) -> String:
	return "%s_%d_%d" % [kind, anchor.x, anchor.y]

func station_ids() -> Array:
	if _station_ids.size() != stations.size():
		_station_ids = stations.keys()
		_station_ids.sort()
		_lines = {}
		for id in _station_ids: # "sawmill_1_2" sorts before "sawmill_1_2+furniture"
			var first := Station.machine_of(id)
			if not _lines.has(first):
				_lines[first] = []
			_lines[first].append(stations[id])
	return _station_ids

var _station_ids: Array = []
## Machine id -> its lines, kept with _station_ids.
var _lines: Dictionary = {}

## Effective number of people operating a station this tick: the hero standing at it plus
## eligible NPC operators (each scaled by their Handy / Green thumb / specialist bonus).
## `crew`: only these people are looked at (tick_stations sorts them by machine once).
func operators_at(station, hero_present: Variant = null, crew: Array = workers) -> float:
	if hero_present == null:
		hero_present = not combat_active and HeroWork.is_stationary(self) and HeroWork.nearby_station(self) == station
	var count := 1.0 if hero_present else 0.0
	for worker in crew:
		if worker.health_status == "healthy" and worker.state == "operating" and worker.job.get("station") == station.machine() and station.within_reach(worker.position) and station.eligible(worker.tier):
			count += (housing.work_bonus(worker, "operate", station.kind) - housing.treats(worker)) * run_factor(station)
	return count

## What good homes add to the people there. Not part of operators_at: it counts also when every place is taken.
func treats_at(station, crew: Array) -> float:
	var sum := 0.0
	for worker in crew:
		if worker.health_status == "healthy" and worker.state == "operating" and worker.job.get("station") == station.machine() and station.within_reach(worker.position) and station.eligible(worker.tier):
			sum += housing.treats(worker)
	return sum * run_factor(station) if sum > 0.0 and station.spots > 0 else 0.0

func tick_stations(delta: float) -> void:
	var hero_station = null
	if not combat_active and HeroWork.is_stationary(self):
		hero_station = HeroWork.nearby_station(self)
	var counts: Dictionary = job_board.people_now() # nobody picks a new job while the machines run
	job_board.standing = counts
	var crews := {}
	for worker in workers:
		if worker.state == "operating" and worker.job.has("station"):
			if not crews.has(worker.job["station"]):
				crews[worker.job["station"]] = []
			crews[worker.job["station"]].append(worker)
	_paces_held = true
	var paces_of := [clock.day_index(), neighbors.farm_factor("farm"), land.ground()]
	if paces_of != _paces_of:
		_paces_of = paces_of
		_paces = {}
	var hands := 0.0
	if hero_station != null:
		hands = skills.hero_hands()
	for id in station_ids():
		var station = stations[id]
		var crew: Array = crews.get(station.machine(), []) # they serve every line of it
		var cycles_before: int = station.cycles
		station.at_limit = job_board.limit_reached(station, counts)
		station.step(delta, operators_at(station, false, crew) if not crew.is_empty() else 0.0, hands if hero_station != null and station.machine() == hero_station.id else 0.0, run_factor(station), treats_at(station, crew) if not crew.is_empty() else 0.0)
		if station.cycles > cycles_before:
			if station.line_of == "" and lines(id).size() > 1:
				_pass_on(id)
			Autostore.bank_station(self, station)
			for worker in crew if station.spots > 0 else []:
				if worker.health_status == "healthy" and worker.state == "operating" and worker.job.get("station") == station.machine() and station.within_reach(worker.position) and station.eligible(worker.tier):
					for i in range(station.cycles - cycles_before):
						housing.count_action(worker, "operate")
	job_board.standing = null
	_paces_held = false

## Facts only: classify what a worker did this step (working, walking loaded/empty, waiting, idle).
func _account_time(worker, delta: float, before: Vector3) -> void:
	var bucket := "idle"
	if worker.state in ["gathering", "operating", "guarding", "building"]:
		bucket = "working"
	elif worker.position.distance_to(before) > 0.0001:
		bucket = "walking_loaded" if worker.cargo > 0 else "walking_empty"
	elif worker.state in ["waiting", "target met", "blocked", "path blocked"]:
		bucket = "waiting"
	worker.time_in[bucket] = float(worker.time_in[bucket]) + delta
	if worker.health_status == "healthy":
		var key := "working"
		if bucket.begins_with("walking"):
			key = "walking"
		elif bucket != "working":
			key = "waiting:" + _wait_reason(worker)
		elif worker.state == "operating" and worker.job.get("type") == "operate" and stations.has(str(worker.job.get("station", ""))):
			# At the station but it makes nothing: that is waiting, and the station says why.
			var here := crew_lines(str(worker.job["station"]))
			if not here.is_empty() and not here.any(func(line): return line.state == "working"):
				key = "waiting:" + ("target met" if here[0].state == "stock_reached" else ("storage full" if here[0].state == "output_full" else "no input"))
		worker.activity[key] = float(worker.activity.get(key, 0.0)) + delta

## The fixed list of waiting reasons (M1-09).
const WAIT_REASONS := ["target met", "storage full", "no free spot", "no input", "camp full", "no route", "nothing to build", "enough stored"]

## Why this person is waiting right now, from the fixed list.
func _wait_reason(w) -> String:
	if w.state == "target met" and Roles.DIRECTED.has(w.requested_role):
		return "target met"
	if w.state == "path blocked":
		return "no route"
	if w.cargo > 0 and w.camp_id != "" and w.wait_reason == "camp full":
		return "camp full"
	if w.cargo > 0 and inventory.free_storage() <= 0:
		return "storage full"
	match Roles.job_of(w.requested_role):
		"maker":
			if w.workplace != "" and job_board.pin_problem(w).contains("no free spot"):
				return "no free spot"
			if _machines_say()["no input"]:
				return "no input"
			return "target met" if _machines_say()["at limit"] else "nothing to build"
		"trader":
			return "storage full" if inventory.free_storage() <= 0 else "no input"
		"hauler":
			if inventory.free_storage() <= 0:
				return "storage full"
			return "no input" if _machines_say()["no input"] else "nothing to build"
		"gatherer", "unassigned":
			if inventory.free_storage() <= 0:
				return "storage full"
			# "target met": it grows somewhere, but others took it or there is no way to it.
			return "enough stored" if w.state != "target met" and job_board.enough_stored(w) else "no route"
	return "target met"

## Does any machine wait for its input, does any stand at its limit? The same for everybody who waits in a step.
func _machines_say() -> Dictionary:
	var kept: Variant = job_board._memo
	if kept != null and kept.has("machines say"):
		return kept["machines say"]
	var said := {"no input": false, "at limit": false}
	for station in stations.values():
		said["no input"] = said["no input"] or station.state == "waiting_input"
		said["at limit"] = said["at limit"] or station.at_limit
	if kept != null:
		kept["machines say"] = said
	return said

## What each job did in the last in-game day (M1-09): shares of working, walking and waiting, and the top
## waiting reason ("Haulers: 40% waiting for input"). Uses the current day until one has closed.
func jobs_activity() -> Dictionary:
	var out := {}
	for job in ["unassigned", "gatherer", "hauler", "maker", "trader"]:
		out[job] = {"people": 0, "working": 0.0, "walking": 0.0, "waiting": 0.0, "top_reason": "", "top_reason_share": 0.0, "reasons": {}}
	var seconds := {}
	for job in out:
		seconds[job] = {}
	for worker in workers:
		if worker.health_status != "healthy":
			continue
		var job: String = Roles.job_of(worker.requested_role)
		out[job]["people"] = int(out[job]["people"]) + 1
		var source: Dictionary = worker.activity_prev if not worker.activity_prev.is_empty() else worker.activity
		for key in source:
			seconds[job][key] = float(seconds[job].get(key, 0.0)) + float(source[key])
	for job in out:
		var total := 0.0
		for key in seconds[job]:
			total += float(seconds[job][key])
		if total <= 0.0:
			continue
		var best := ""
		var best_secs := 0.0
		for key in seconds[job]:
			var share: float = float(seconds[job][key]) / total
			if key == "working" or key == "walking":
				out[job][key] = share
			else:
				out[job]["waiting"] = float(out[job]["waiting"]) + share
				var reason := str(key).trim_prefix("waiting:")
				out[job]["reasons"][reason] = share
				if float(seconds[job][key]) > best_secs + 0.000001 or (absf(float(seconds[job][key]) - best_secs) <= 0.000001 and WAIT_REASONS.find(reason) < WAIT_REASONS.find(best)):
					best = reason
					best_secs = float(seconds[job][key])
		out[job]["top_reason"] = best
		out[job]["top_reason_share"] = best_secs / total
	return out

## Per-role shares of time (facts for the UI). Keys are role names; values map activity -> 0..1.
## People per job (Unassigned, Gatherer, Hauler, Maker, Trader, Guard); healthy people only.
func job_counts() -> Dictionary:
	var counts := {"unassigned": 0, "gatherer": 0, "hauler": 0, "maker": 0, "trader": 0}
	for worker in workers:
		if worker.health_status == "healthy":
			var job: String = Roles.job_of(worker.requested_role)
			counts[job] = int(counts.get(job, 0)) + 1
	return counts

## Counts of trees, bushes and piles inside a Camp's reach (M1-07, for the UI).
func camp_reach_contents(camp_id: String) -> Dictionary:
	return job_board.camp_reach_contents(camp_id)

## Capacity next to the counts (M1-10): Makers vs station spots plus open sites ("Makers 6 · 5 spots (1 waiting)"),
## Gatherers vs Camp slots (the rest gather freely), Traders vs trading post route slots; Haulers have no limit.
func job_capacity() -> Dictionary:
	var counts := job_counts()
	var station_spots := 0
	for sid in machine_ids():
		station_spots += places(sid)
	var open_sites := 0
	for sid in site_ids():
		if sites[sid].work_done < sites[sid].work_total:
			open_sites += 1
	var camp_slots := 0
	var camp_info: Dictionary = job_board.camps()
	for id in camp_info:
		camp_slots += int(camp_info[id]["slots"])
	var slotted := 0
	for worker in workers:
		if worker.health_status == "healthy" and worker.requested_role == "gatherer" and worker.camp_id != "" and camp_info.has(worker.camp_id):
			slotted += 1
	var route_slots: int = neighbors.trade_slots()
	var traders := 0
	for worker in workers:
		if worker.health_status == "healthy" and not neighbors.route_of(worker.recruit_id).is_empty():
			traders += 1
	var makers: int = int(counts["maker"])
	var maker_spots: int = station_spots + open_sites
	return {
		"maker": {"count": makers, "spots": maker_spots, "stations": station_spots, "sites": open_sites, "waiting": maxi(0, makers - maker_spots)},
		"gatherer": {"count": int(counts["gatherer"]), "camp_slots": camp_slots, "slotted": slotted, "free": maxi(0, int(counts["gatherer"]) - slotted)},
		"trader": {"count": traders, "slots": route_slots, "waiting": maxi(0, traders - route_slots)},
		"hauler": {"count": int(counts["hauler"])},
	}

## Everything the People sheet shows (M1-12): counts, capacity, pins, last-day activity, what can be pinned
## to, available hiring and squad orders.
func jobs_snapshot() -> Dictionary:
	var targets: Array = []
	for sid in machine_ids():
		if places(sid) > 0:
			targets.append(sid)
	var camp_info: Dictionary = job_board.camps()
	for id in camp_info:
		targets.append(id)
	return {"counts": job_counts(), "capacity": job_capacity(), "pins": job_pins(), "activity": jobs_activity(), "pin_targets": targets, "hire_blocker": Growth.hire_blocker(self), "levels": skills.job_levels(), "tier": housing.next_tier(), "masters": masters.view(), "chores": chores.view(), "auto": autostaff.view(), "guards": guards.snapshot_view()}

## A building falls in an attack: what it held and all work on it is lost, and a plan for the same one stays.
## Returns the goods lost. Same order as a demolition (sim_commands), without refund and without conditions.
func ruin_building(building: Dictionary) -> Dictionary:
	var lost := {}
	var kind: String = building["kind"]
	var anchor: Vector2i = building["anchor"]
	for item in settlement.sites.duplicate():
		if item["anchor"] == anchor:
			_remove_site(item["id"], {}, false)
	var sid := station_id(kind, anchor)
	for line in lines(sid):
		for pile in [line.input, line.output]:
			for good in pile:
				lost[good] = int(lost.get(good, 0)) + int(pile[good])
	if Settlement.HOLDER_KINDS.has(kind):
		var held: Dictionary = inventory.lose_holder(settlement.holder_id(kind, anchor), true)
		for good in held:
			lost[good] = int(lost.get(good, 0)) + int(held[good])
	if housing.is_house(building):
		housing.forget(housing.house_id(building))
	settlement.ruin(anchor)
	sync_stations()
	housing.refresh()
	for good in faction.targets:
		faction.targets[good] = mini(int(faction.targets[good]), inventory.storage_capacity)
	autonomy.clamp_limits(inventory)
	job_board.renew()
	return lost

## A nest lies in a section the fog has lifted from.
func nests_revealed() -> bool:
	for nest in nests.nests:
		var section: Variant = nest.get("section", null)
		if section is Vector2i and settlement.is_revealed(section):
			return true
	return false

## Pinned people per job (M1-08): the snapshot shows "pinned 1" under a job.
func job_pins() -> Dictionary:
	var pins := {"unassigned": 0, "gatherer": 0, "hauler": 0, "maker": 0, "trader": 0}
	for worker in workers:
		if worker.health_status == "healthy" and worker.workplace != "":
			var job: String = Roles.job_of(worker.requested_role)
			pins[job] = int(pins.get(job, 0)) + 1
	return pins

func role_facts() -> Dictionary:
	var sums := {}
	for worker in workers:
		var role: String = worker.requested_role
		if not sums.has(role):
			sums[role] = {"working": 0.0, "walking_loaded": 0.0, "walking_empty": 0.0, "waiting": 0.0, "idle": 0.0}
		for key in worker.time_in:
			sums[role][key] += float(worker.time_in[key])
	var shares := {}
	for role in sums:
		var total := 0.0
		for key in sums[role]:
			total += float(sums[role][key])
		shares[role] = {}
		for key in sums[role]:
			shares[role][key] = float(sums[role][key]) / total if total > 0.0 else 0.0
	return shares

func set_difficulty(value: String) -> bool:
	if not DIFFICULTIES.has(value):
		return false
	if value != difficulty:
		difficulty = value
		nests.refresh_worker_rings()
	return true

## After a slow picture the engine catches up with several turns before it draws the next one. All of them together
## get the steps of a tenth of a second (one, at normal speed). Whoever asks for more time than one such turn,
## outside of them or twice in one (a test, a probe) gets all of it.
var _frame := -1
var _frame_turn := -1
var _frame_slots := 0

## The turns that are due by now. Returns the number of steps that were completed.
func _advance_slots(speed: int, limit: int, step_us: int) -> int:
	_frame_turn = Engine.get_physics_frames()
	if Engine.get_process_frames() != _frame:
		_frame = Engine.get_process_frames()
		_frame_slots = 0
	_sliced = true
	var done := 0
	var due := _accumulator_us * SLOTS / step_us - _slot
	var room := mini(speed, limit) * SLOTS - _frame_slots
	for i in mini(due, room):
		_run_slot()
		_frame_slots += 1
		if _slot == 0:
			_accumulator_us -= step_us
			done += 1
			if not halt_reason.is_empty():
				break
	if due > room:
		# The rest waits for the next picture, but never more than one step: a slow moment slows the town down
		# a little instead of making the next picture late as well.
		_accumulator_us = mini(_accumulator_us, step_us * _slot / SLOTS + step_us)
	return done

## Frame driver: converts variable frame time into whole fixed steps.
## Returns the number of steps run. The cap keeps slow devices responsive.
func advance(delta: float, speed: int = 1, max_steps: int = -1) -> int:
	var limit := int(config["clock"]["max_steps_per_frame"]) if max_steps < 0 else max_steps
	var step_us := int(roundf(fixed_step * 1000000.0))
	_accumulator_us += int(roundf(maxf(delta, 0.0) * float(maxi(speed, 1)) * 1000000.0))
	if max_steps < 0 and Engine.is_in_physics_frame() and Engine.get_physics_frames() != _frame_turn and delta * Engine.physics_ticks_per_second <= 1.01:
		return _advance_slots(maxi(speed, 1), limit, step_us)
	_sliced = false
	while _slot > 0:
		_run_slot()
		if _slot == 0:
			_accumulator_us = maxi(0, _accumulator_us - step_us)
	var wanted := _accumulator_us / step_us
	var count := mini(wanted, limit)
	_accumulator_us -= count * step_us
	if wanted > limit:
		_accumulator_us = 0 # drop the backlog so slow devices degrade gracefully
	var ran := 0
	for i in range(count):
		step()
		ran += 1
		if not halt_reason.is_empty():
			break
	return ran

## One deterministic fixed step. Its work has SLOTS turns, always in the same order. The live game gives every picture the next one or two
## of them instead of all of them to one picture in six, so no picture waits for the whole town. step() does all at once.
const SLOTS := 6
const FIGHT_SLOT := 1
## People take their turns in CREWS groups (by their number), from this slot on.
const CREW_SLOT := 2
const CREWS := 3
var _slot := 0 # the next one
var _sliced := false # how time is told: see step_progress_seconds

func step() -> void:
	while _slot > 0: # what the last picture began
		_run_slot()
	for i in SLOTS:
		_run_slot()

func _run_slot() -> void:
	if _slot == 0:
		job_board.open_step()
	else:
		job_board.go_on()
	match _slot:
		0:
			_open_step()
		FIGHT_SLOT:
			_fight_and_plans()
		SLOTS - 1:
			_close_step()
		_:
			tick_workers(fixed_step, _slot - CREW_SLOT)
			_mark("tick_workers")
	_slot = (_slot + 1) % SLOTS
	job_board.hold()

## No step is half done.
func between_steps() -> bool:
	return _slot == 0

## How many steps this slot has done: the clock counts a step when it begins.
func ticks_of(slot: int) -> int:
	return clock.ticks if _slot == 0 or slot < _slot else clock.ticks - 1

## A probe may listen how long each part takes (tests/audit/step_probe.gd): called with the name of the part that
## just ended. Nobody listens in the game.
var part_done := Callable()

func _mark(part: String) -> void:
	if part_done.is_valid():
		part_done.call(part)

func _open_step() -> void:
	_walks_at = settlement.revision
	clock.advance(1)
	daynight.on_tick()
	_mark("clock")
	if clock.ticks % clock.ticks_per_day == 0:
		if clock.season() != "winter" and clock.season_at(clock.day_index() + 1) == "winter":
			emit_event({"type": "winter_coming"})
		job_board.renew()
		job_board.enough_for_now()
		housing.on_day(clock.day_index())
		_mark("day: housing")
		neighbors.on_day()
		_mark("day: neighbors")
		village_orders.on_day()
		if not dealer.errands.is_empty(): # the Trader who went for it may be gone
			dealer.staff()
		_mark("day: orders")
		nests.on_day()
		_mark("day: nests")
		fields.on_day()
		_mark("day: fields")
		facts.on_day()
		for id in station_ids():
			stations[id].on_day()
		for worker in workers:
			worker.activity_prev = worker.activity
			worker.activity = {}
		_mark("day: facts")
		frontier.on_day()
		trade_post.on_day()
		army.on_day()
		_mark("day: trade")
		autostaff.on_day()
		_mark("day: autostaff")
		ambitions.on_day()
		_mark("day: ambitions")
	hero.move_speed = strategy.movement_speed() * gear.speed_factor() * spoils.walk() * (1.25 if combat_active and skills.has("d_chase") else 1.0)
	hero.step(fixed_step, settlement.hero_obstacles)
	gear.walked(Vector2(hero.velocity.x, hero.velocity.z).length() * fixed_step)
	paths.count_step(-1, hero.position)
	paths.tick()
	_mark("hero, paths")
	hero_work.tick(self, fixed_step)
	_mark("hero_work")
	land.step(self)
	fields.step()
	_mark("land, fields")
	# Phase A fog: the hero lifts it by walking (within 6 m of a section's edge).
	if clock.ticks % neighbors.REFILL_TICKS == 0:
		neighbors.refill()
		dealer.use_up()
	if clock.ticks % 5 == 0:
		var fresh: Array = settlement.reveal_around(hero.position, 6.0)
		for section in fresh:
			emit_event({"type": "revealed", "section": section})
		if not fresh.is_empty():
			neighbors.on_revealed(fresh)
	neighbors.visit_stall()

func _fight_and_plans() -> void:
	nests.step(fixed_step)
	_mark("nests")
	raids.step(fixed_step)
	roads.step(fixed_step)
	_mark("raids")
	combat.step(fixed_step)
	_mark("combat")
	trips.step(fixed_step)
	squads.step(fixed_step)
	masters.step()
	chores.step()
	heat.step()
	out.step(fixed_step)
	spoils.step(fixed_step)
	fine.step()
	if clock.ticks % 10 == 5:
		steps.step()
	if clock.ticks % 20 == 0 or not hides.looked():
		hides.step()
	cities.step(fixed_step)
	army.step(fixed_step)
	trade_post.step(fixed_step)
	expeditions.step(fixed_step)
	_mark("trips, army, trade")
	if not _ways_just_changed():
		_start_planned_build()
	_mark("planned build")
	autostaff.tick()
	_mark("autostaff")
	ambitions.tick()
	_mark("ambitions")
	if clock.ticks % Flow.EVERY == 0:
		flow.sample(self)
		_mark("flow")

func _close_step() -> void:
	tick_stations(fixed_step)
	_mark("tick_stations")
	Autostore.tick(self)
	_mark("autostore")
	tick_sites(fixed_step)
	_mark("tick_sites")
	if not policy_active:
		return
	var reason := autonomy.advance(self, fixed_step)
	if not reason.is_empty():
		halt_reason = reason
		return
	if autonomy.step(fixed_step, faction, workers):
		policy_acted = true
	if not autonomy.goal.is_empty() and autonomy.progress(self) >= autonomy.objective(self):
		halt_reason = "Objective reached."

## Something fell or went up in this very step, and all ways were looked at for it: the next one waits a step.
func _ways_just_changed() -> bool:
	var changed: bool = settlement.walk_revision > _walks_at
	_walks_at = settlement.revision
	_put_off = changed and not _put_off
	return _put_off

func _start_planned_build() -> void:
	if (settlement.plans.is_empty() and settlement.raises.is_empty()) or combat_active:
		return
	var id := settlement.start_next_plan(actor_points(), true)
	if id.is_empty():
		id = settlement.start_next_raise()
	if not id.is_empty():
		sync_sites()
		job_board.renew() # the plans head changed: what the town saves up for did too
		job_board.enough_for_now()
		emit_event({"type":"plan_started", "id":id, "kind":sites[id].kind})

var _walks_at := 0
var _put_off := false

## Something in line opens before all its goods are there, because the hero brings some. The site, or "".
func start_short(id: String) -> String:
	var site := settlement.start_short(id, actor_points())
	if not site.is_empty():
		sync_sites()
		emit_event({"type": "plan_started", "id": site, "kind": sites[site].kind})
	return site

func reset_accumulator() -> void:
	_accumulator_us = 0
	_slot = 0
	job_board.end_step()
	job_board.forget()

func _fog_keys() -> Array:
	var keys: Array = settlement.revealed.keys()
	keys.sort()
	return keys

## Stable digest for determinism tests. Dictionary keys are sorted.
func state_digest() -> int:
	return hash(var_to_str(state_parts()))

## The exact state the digest hashes (also used by tests to locate a divergence).
func state_parts() -> Dictionary:
	var crew: Array = []
	for worker in workers:
		crew.append([worker.position, worker.role, worker.requested_role, worker.state, worker.cargo, worker.cargo_kind, snappedf(worker.elapsed, 0.0001), worker.health_status, worker.tier, worker.earned_tier, worker.house_id, worker.survivor_trait, worker.actions, worker.sleeping, worker.route_def, worker.gather_until, worker.pack, worker.drop_station, worker.job])
	var nest_fights := []
	for nest in nests.nests:
		var infected := []
		for enemy in nest["enemies"]:
			infected.append([enemy.position, enemy.state, enemy.remaining, enemy.active])
		nest_fights.append([nest["engaged"], infected])
	var state := {"nest_fights": nest_fights, "combat": combat.snapshot(), "guards": guards.snapshot(), "items": gear.snapshot(), "raids": raids.snapshot(), "clock": clock.snapshot(), "difficulty": difficulty,
		"stock_orders": job_board.orders.duplicate(), "ledger": [inventory.stock_snapshot(), inventory.cargo_snapshot(), inventory.cache_snapshot(), inventory.deposited_snapshot(), inventory.storage_capacity],
		"hero": [hero.position, hero.facing, hero.hp, hero_work.gather_elapsed, hero.attack_phase, hero.attack_timer, hero.attack_cooldown], "sites": site_ids().map(func(id): return [id, sites[id].snapshot()]), "plans": settlement.plans_snapshot().map(func(plan): return [plan["id"], plan["rotated"]]), "raises": settlement.raises_snapshot(), "construction_consumed": construction_consumed, "stations": station_ids().map(func(id): return [id, stations[id].snapshot()]), "workers": crew, "faction": [faction.targets, faction.assignments, faction.recruited],
		"housing": housing.snapshot(), "daynight": daynight.snapshot(), "paths": paths.snapshot(), "gear": [strategy.gear_store, strategy.hero_pack, strategy.traits, hero_fetch], "neighbors": neighbors.snapshot(), "nests": nests.snapshot(), "trips": trips.snapshot(), "squads": squads.snapshot(), "masters": masters.snapshot(), "chores": chores.snapshot(), "heat": heat.snapshot(), "out": out.snapshot(), "spoils": spoils.snapshot(), "steps": steps.snapshot(), "warden": warden.snapshot(), "fields": fields.snapshot(), "facts": facts.snapshot(), "land": settlement.owned.keys(), "fog": _fog_keys(), "buildings": settlement.buildings.size(), "risk": risk.snapshot(), "autonomy": autonomy.snapshot(), "v2": v2_snapshot(), "ambitions": ambitions.snapshot(), "safe": job_board.safe, "village_orders": village_orders.snapshot(), "deal": dealer.snapshot(), "shelf": shelf.snapshot(), "roads": roads.snapshot(), "skills": skills.snapshot()}
	if cities.founded():
		state["cities"] = cities.snapshot()
	if land.number > 0:
		state["run_land"] = land.snapshot()
	return state

## V2 state in one record (saved under "v2"; the neighbors record carries village growth).
func v2_snapshot() -> Dictionary:
	return {"frontier": frontier.snapshot(), "post": trade_post.snapshot(), "army": army.snapshot(), "expeditions": expeditions.snapshot(), "autostaff": autostaff.snapshot()}

static func v2_defaults(cfg: Dictionary) -> Dictionary:
	return {"frontier": Frontier.default_data(), "post": TradePost.default_data(cfg["content"]["trade"]), "army": Army.default_data(), "expeditions": Expeditions.default_data(), "autostaff": {"enabled": false, "balances": 0}}

## Restore V2 state (after neighbors, nests and the layout). Order matters: fighters before the
## parties and routes that name them. Returns false (and changes nothing visible) when invalid.
func restore_v2(record: Dictionary) -> bool:
	if not frontier.restore(record.get("frontier", Frontier.default_data())):
		return false
	if not army.restore(record.get("army", Army.default_data())):
		return false
	if not trade_post.restore(record.get("post", TradePost.default_data(config["content"]["trade"]))):
		return false
	if not expeditions.restore(record.get("expeditions", Expeditions.default_data())):
		return false
	return autostaff.restore(record.get("autostaff", {"enabled": false, "balances": 0}))
