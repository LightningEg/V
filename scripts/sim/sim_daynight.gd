extends RefCounted
## Night, sleep, lamps and seasons (Phase 2 M4, GDD 8.4). Pure simulation state in simulated
## time: nothing here reads a wall clock, so 16x and 1x runs are identical step for step.
##
## At night people walk home and sleep unless their workplace is lit by a lamp that has fuel
## (or they are an Early bird in the first third of the night). Lamps burn one fuel per night.
## The hero can always act. Seasons scale gathering, farms and outdoor building; winter adds
## heating to the household supplies (see sim_housing.gd).
const Content = preload("res://scripts/core/content.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const LAMP_FUEL_CAP := 2
const SUMMER_GATHER := 1.15
const AUTUMN_FARM := 1.25
const WINTER_FOOD_GATHER := 0.70
const WINTER_BUILD := 0.85
## Re-check which workplaces are lit this often (steps); keeps the per-step cost flat.
const CHECK_STEPS := 10
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var enabled := true
## False (the game): night changes only the look. True: the old rules (bed, lamps) apply.
var night_sleep := true
## lamp id -> {"fuel": n, "lit": bool, "burned": n}
var lamps: Dictionary = {}
var _cache_tick := -1000
var _lit_points: Array = []
var _request_points: Array = []

func configure(world) -> void:
	_world_ref = weakref(world)
	# PD-20 (owner decision 2026-12-08): night is cosmetic. With clock.night_sleep false nobody
	# goes to bed and work never stops at night (the clock, the dusk/dawn events and the visual
	# night stay). The sleep/lamp rules remain only for fixtures that turn night_sleep back on.
	night_sleep = bool(world.config["clock"].get("night_sleep", true))

# --- seasons ----------------------------------------------------------------
func season() -> String:
	return sim.clock.season()

## Multiplier on gathering speed for a resource kind this season.
func gather_factor(kind: String) -> float:
	match season():
		"summer":
			return SUMMER_GATHER if kind in ["wood", "scrap", "food"] else 1.0
		"winter":
			return WINTER_FOOD_GATHER if kind == "food" else 1.0
	return 1.0

func farm_factor(station_kind: String) -> float:
	return AUTUMN_FARM if season() == "autumn" and station_kind == "farm" else 1.0

## Building outdoors is slower in winter.
func build_factor() -> float:
	return WINTER_BUILD if season() == "winter" else 1.0

# --- lamps --------------------------------------------------------------------
func is_lamp(building: Dictionary) -> bool:
	var spec: Dictionary = sim.settlement.spec(building["kind"])
	return not spec.is_empty() and spec["role"] == "lamp"

func lamp_id(building: Dictionary) -> String:
	return "%s_%d_%d" % [building["kind"], building["anchor"].x, building["anchor"].y]

## Kept until the layout changes, like the house list (sim_housing.gd).
var _lamps: Array = []
var _lamps_of: Array = []
var _lamps_key := Vector2i(-1, -1)

func lamp_ids() -> Array:
	var town = sim.settlement
	var key := Vector2i(town.revision, town.buildings.size())
	if key != _lamps_key or not is_same(_lamps_of, town.buildings):
		_lamps_key = key
		_lamps_of = town.buildings
		_lamps = []
		for building in town.buildings:
			if is_lamp(building):
				_lamps.append(lamp_id(building))
		_lamps.sort()
	return _lamps

func lamp_building(id: String) -> Dictionary:
	for building in sim.settlement.buildings:
		if is_lamp(building) and lamp_id(building) == id:
			return building
	return {}

func lamp_radius(building: Dictionary) -> float:
	return float(sim.settlement.level_spec(building["kind"], int(building.get("level", 1))).get("radius", 0))

func lamp_state(id: String) -> Dictionary:
	if not lamps.has(id):
		lamps[id] = {"fuel": 0, "lit": false, "burned": 0}
	return lamps[id]

func lamp_fuel(id: String) -> int:
	return int(lamp_state(id)["fuel"])

func lamp_room(id: String) -> int:
	return maxi(0, LAMP_FUEL_CAP - lamp_fuel(id)) if not lamp_building(id).is_empty() else 0

## Fuel handed to a lamp by a transporter; returns how many units fit.
func lamp_accept(id: String, good: String, amount: int) -> int:
	if good != "fuel":
		return 0
	var moved := mini(maxi(amount, 0), lamp_room(id))
	if moved > 0:
		lamp_state(id)["fuel"] = lamp_fuel(id) + moved
	return moved

func sync_lamps() -> void:
	var valid := {}
	for id in lamp_ids():
		valid[id] = true
		lamp_state(id)
	for id in lamps.keys():
		if not valid.has(id):
			lamps.erase(id)

## Fuel goes back to storage before the lamp post is removed (atomic).
func release_lamp(id: String) -> bool:
	var fuel := lamp_fuel(id)
	if fuel > 0 and not sim.inventory.transact({}, {"fuel": fuel}):
		return false
	lamps.erase(id)
	return true

## A point is lit when a burning lamp's radius covers it.
func lit_at(point: Vector3) -> bool:
	for id in lamps:
		if not bool(lamps[id]["lit"]):
			continue
		var building := lamp_building(id)
		if building.is_empty():
			continue
		var access: Vector3 = building["access"]
		if Rules.planar_delta(point, access).length() <= lamp_radius(building):
			return true
	return false

# --- dusk and dawn ----------------------------------------------------------------
## Called every step after the clock advanced. Dusk lights lamps that have fuel (each burns
## one unit for the whole night); dawn puts them out.
func on_tick() -> void:
	sync_lamps()
	var t: int = sim.clock.tick_of_day()
	if t == sim.clock.daylight_ticks:
		for id in lamp_ids():
			var state := lamp_state(id)
			if int(state["fuel"]) >= 1:
				state["fuel"] = int(state["fuel"]) - 1
				state["burned"] = int(state["burned"]) + 1
				state["lit"] = true
			else:
				state["lit"] = false
		sim.emit_event({"type": "dusk"})
	elif t == 0:
		for id in lamps:
			lamps[id]["lit"] = false
		sim.emit_event({"type": "dawn"})
		_heal_sleepers()

## A night in a bed heals for free (GDD 4.4); people without a bed need the clinic route.
func _heal_sleepers() -> void:
	for worker in sim.workers:
		if worker.health_status == "injured" and worker.house_id != "":
			sim.faction.health[worker.recruit_id] = "healthy"
			worker.recover_health()
			sim.emit_event({"type": "healed_overnight", "id": worker.recruit_id})

func is_night() -> bool:
	return enabled and sim.clock.is_night()

# --- who works at night ---------------------------------------------------------------
func _refresh_cache() -> void:
	if sim.clock.ticks - _cache_tick < CHECK_STEPS:
		return
	_cache_tick = sim.clock.ticks
	_lit_points.clear()
	for id in lamps:
		if bool(lamps[id]["lit"]):
			_lit_points.append(id)
	_request_points = []
	for job in sim.job_board.transport_jobs():
		_request_points.append(sim.job_board.point_of(job["from"]))
		_request_points.append(sim.job_board.point_of(job["to"]))

func _any_lit(points: Array) -> bool:
	for p in points:
		if p is Vector3 and p != Vector3.INF and lit_at(p):
			return true
	return false

## Points a person of this role would work at.
func work_points(worker) -> Array:
	var points: Array = []
	var role: String = worker.requested_role
	if role in ["wood", "scrap", "food", "unassigned", "gatherer"]:
		var kinds: Array = [role] if role in ["wood", "scrap", "food"] else ["wood", "scrap", "food"]
		for kind in kinds:
			points.append(sim.settlement.GOALS[kind])
			for section in sim.settlement.EXTRA_GOALS:
				if sim.settlement.owned.has(section) and sim.settlement.EXTRA_GOALS[section].has(kind):
					points.append(sim.settlement.EXTRA_GOALS[section][kind])
	if role == "maker":
		for sid in sim.station_ids():
			if sim.stations[sid].eligible(worker.tier):
				points.append(sim.stations[sid].point)
	if role == "maker":
		for site_id in sim.site_ids():
			points.append(sim.sites[site_id].point)
	if role in ["hauler", "trader", "gatherer", "maker"]:
		if worker.job.get("type") == "transport":
			points.append(sim.job_board.point_of(worker.job["from"]))
			points.append(sim.job_board.point_of(worker.job["to"]))
		points.append_array(_request_points)
	return points

## Early bird: works into the first part of the night regardless of lamps.
func early_bird_awake(worker) -> bool:
	return worker.survivor_trait == "early_bird" and sim.clock.night_progress() < sim.housing.trait_effect(worker, "night_fraction")

func may_work(worker) -> bool:
	if not night_sleep or not is_night() or worker.requested_role == "guard":
		return true
	if early_bird_awake(worker):
		return true
	_refresh_cache()
	return _any_lit(work_points(worker))

## Where a person sleeps: the door of their house, else their HQ spot.
func sleep_point(worker) -> Vector3:
	if worker.house_id != "":
		var home: Dictionary = sim.housing.building_of(worker.house_id)
		if not home.is_empty():
			return Vector3(home["access"].x, 0.0, home["access"].z)
	return worker.home

## One resting step. Returns true while the person is asleep or walking to bed (the
## normal worker step is skipped), false when they should carry on working.
func rest_step(worker, delta: float) -> bool:
	if not enabled or worker.health_status != "healthy":
		worker.sleeping = false
		return false
	if not night_sleep:
		if worker.sleeping:
			# A save from before PD-20 may hold sleepers: wake them and send them back to work.
			worker.sleeping = false
			worker.route.clear()
			worker._start_role()
		return false
	if worker.sleeping:
		if not sim.clock.is_night() or may_work(worker):
			worker.sleeping = false
			worker.route.clear()
			worker._start_role()
			return false
		if not worker.route.is_empty():
			if worker._travel(delta):
				worker.state = "sleeping"
		else:
			worker.state = "sleeping"
		return true
	if is_night() and not may_work(worker) and worker.cargo == 0:
		worker.sleeping = true
		worker.job = {}
		worker.route.clear()
		var bed := sleep_point(worker)
		if Vector3(worker.position.x - bed.x, 0.0, worker.position.z - bed.z).length() > 0.2:
			worker.route = sim.settlement.worker_path(worker.position, bed)
			worker.state = "going_home" if not worker.route.is_empty() else "sleeping"
		else:
			worker.state = "sleeping"
		return true
	return false

# --- save --------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"lamps": lamps.duplicate(true)}

static func default_data(town) -> Dictionary:
	var out := {}
	for b in town.buildings:
		var spec: Dictionary = town.spec(b["kind"])
		if not spec.is_empty() and spec["role"] == "lamp":
			out["%s_%d_%d" % [b["kind"], b["anchor"].x, b["anchor"].y]] = {"fuel": 0, "lit": false, "burned": 0}
	return {"lamps": out}

static func valid_data(data: Variant, town) -> bool:
	if not data is Dictionary or not data.get("lamps") is Dictionary:
		return false
	var expected: Dictionary = default_data(town)["lamps"]
	if data["lamps"].size() != expected.size():
		return false
	for id in data["lamps"]:
		var record: Variant = data["lamps"][id]
		if not expected.has(id) or not record is Dictionary or not record.get("fuel") is int or int(record["fuel"]) < 0 or int(record["fuel"]) > LAMP_FUEL_CAP or not record.get("lit") is bool or not record.get("burned") is int or int(record["burned"]) < 0:
			return false
	return true

func restore(data: Dictionary) -> bool:
	if not valid_data(data, sim.settlement):
		return false
	lamps = data["lamps"].duplicate(true)
	return true
