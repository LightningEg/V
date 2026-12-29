extends RefCounted
## Automatic jobs (V2). When on, the town reruns "Balance for me" (jobs/balance, M1-04) at dawn and
## whenever a building, site, station or person is added or removed. Setting jobs by hand (counts,
## assignments, pins, routes) turns it off again.
## Off by default: in the bare sim, and in a new game (owner Q1, 2026-12-17: balance.json
## jobs.auto_staff_new_games is false). The player presses "Balance for me" at the top of the People
## sheet; Auto jobs is alongside it.
## In a run (attacks on) they switch on by themselves once, after jobs.auto_after_seconds: everything by hand first,
## then the town looks after itself (owner, 2026-12-22). Who switches them off again keeps them off.
##
## A NUMBER OF YOUR OWN (owner, 2026-12-28: "give me the tools to do it, do not pick for me"): with automatic jobs on, + and
## - set the number of one job (`fixed`) and only the other jobs go on by themselves. Before, one tap switched all of it off.
##
## WHAT ONE MORE PERSON WOULD BRING (owner, 2026-12-28: "smarter people"). Every four seconds the town looks at its
## machines: which stand still for want of a raw good, which for want of hands, which although everything lies in the
## store (look()). From that comes what one more Gatherer, Hauler and Maker would be worth a day, in goods value; once
## a minute a few people go from the job that brings less to the one that brings more. Before, the number of Gatherers was a
## guess from what all machines could use at best, and in a big town that was always "more than there are".
const Rules = preload("res://scripts/core/slice_rules.gd")
const Roles = preload("res://scripts/core/roles.gd")
const COMMANDS = preload("res://scripts/sim/sim_commands.gd")
const JOBS := ["gatherer", "hauler", "maker"]
const CHECK_EVERY := 20
const LOOK_EVERY := 40
## And once a minute: what the machines need changes while nothing is built.
const AGAIN_EVERY := 600
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var enabled := false
## True while the balance runs (its own assignments must not count as "by hand").
var running := false
var balances := 0
## The one time they switch on by themselves is over (done, or the player chose before).
var offered := false
var _signature := []
## Job -> how many the player wants there (all who show in that row, pinned people too).
var fixed := {}
## Averages of the last half minute or so: what one more person in each job would bring a day, and which part of those who
## have it do something else or nothing (`idle`). `looks`: how often it was looked at.
var worth := {}
var idle := {}
var looks := 0
## Raw good -> seconds a real trip for it took yesterday.
var trips := {}
const SLOW := 0.87 # what the last average keeps at each look
const LOOKS := 6 # so many before anybody is moved for it
const CLEARLY := 1.25 # so much more it must bring
const SPARE := 0.3 # more of a job than this with nothing to do in it: no more of them
const FEWEST := 10 # a handful of people is reckoned from what the town needs: there one person is a tenth and more
const STEP := 12 # one in so many people changes in a minute, twice as many where it is worth TWICE as much
const TWICE := 2.0
const MOST := {"gatherer": 0.8, "hauler": 0.8, "maker": 0.8}
const SITE_WORTH := 8.0 # what one unit carried to a building site counts for, in goods value
const HOME_WORTH := 4.0 # so many times its value counts what a home eats
const FOR_LATER := 0.25 # the same for raw goods nobody waits for
const HALF_LOAD := 0.6 # a machine seldom takes all that a person carries

func configure(world) -> void:
	_world_ref = weakref(world)
	_nothing_known()

func _nothing_known() -> void:
	worth = {"gatherer": 0.0, "hauler": 0.0, "maker": 0.0}
	idle = worth.duplicate()
	looks = 0
	_now = {}
	_last = {}

func set_enabled(value: bool) -> void:
	offered = offered or value
	if enabled != value:
		fixed = {}
		_nothing_known()
	enabled = value
	_signature = []

## Called when somebody is given a job by name: from then on all of it is by hand.
func manual_change() -> void:
	if not running and enabled:
		set_enabled(false)
		sim.emit_event({"type": "auto_staff", "enabled": false})

func _current_signature() -> Array:
	var healthy := 0
	for w in sim.workers:
		if w.health_status == "healthy":
			healthy += 1
	return [sim.settlement.buildings.size(), sim.settlement.sites.size(), sim.stations.size(), healthy]

func balance() -> void:
	running = true
	var result: Dictionary = sim.apply({"cmd": "jobs", "action": "balance"})
	running = false
	if bool(result.get("ok", false)):
		balances += 1
	_signature = _current_signature()

## The look that is under way ({} = none). Not saved: after loading the next one simply begins anew.
var _now := {}
const PIECES := 8

func tick() -> void:
	if sim.clock.ticks % CHECK_EVERY != 0:
		if enabled and sim.clock.ticks % LOOK_EVERY == 1:
			_now = _begin()
		elif not _now.is_empty() and _now["next"] < _now["ids"].size():
			_machines(_now, ceili(_now["ids"].size() / float(PIECES)))
		return
	if not offered and sim.raids.enabled and sim.clock.ticks * sim.fixed_step >= float(sim.config["jobs"].get("auto_after_seconds", INF)):
		set_enabled(true)
		sim.emit_event({"type": "auto_staff", "enabled": true})
	if not enabled or sim.clock.ticks % sim.clock.ticks_per_day == 0: # at midnight there is enough to do
		return
	if not _now.is_empty() and sim.clock.ticks % LOOK_EVERY == 0:
		_machines(_now, _now["ids"].size())
		_learn(_finish(_now))
		_now = {}
	if _current_signature() != _signature or sim.clock.ticks % AGAIN_EVERY == 0:
		balance()

## A new day: at the next check.
func on_day() -> void:
	_signature = []
	for kind in sim.job_board.RAW:
		var seconds: float = sim.facts.trip_seconds(kind)
		if seconds > 0.0:
			trips[kind] = seconds

# --- a number of your own -----------------------------------------------------------------------
## + or - on a job while the others go on by themselves. "" or why not.
func fix(job: String, delta: int) -> String:
	var before: Dictionary = fixed.duplicate()
	var now := int(sim.job_counts()[job])
	var want := now + delta
	var pinned := int(sim.job_pins().get(job, 0))
	if want < pinned:
		return "Those people are pinned." if pinned > 0 else "Nobody to move."
	fixed[job] = want
	balance()
	if int(sim.job_counts()[job]) == now and delta != 0:
		fixed = before
		balance()
		return "Nobody free."
	return ""

func let_go(job: String) -> void:
	if fixed.erase(job):
		balance()

# --- what holds the town up ---------------------------------------------------------------------
## One look at every machine: {raw: good -> machines that stand still for want of it, carry: machines that stand still
## although what they need lies somewhere in town (or are full), hands: free places at machines that could work, and what
## one more person would be worth a day: gather, haul: [...], make: [...], the best places first}.
func look() -> Dictionary:
	var board = sim.job_board
	var alone: bool = board._memo == null # not in the middle of a step: work out the town's figures once for all of it
	if alone:
		board.begin_step()
	var at := _begin()
	_machines(at, at["ids"].size())
	var out := _finish(at)
	if alone:
		board.end_step()
	return out

## A look in pieces: the machines are gone through a few at a time (tick), so that no step pays for all of them.
func _begin() -> Dictionary:
	var load: float = float(sim.config["workers"]["cargo"]) + sim.skills.power("w_haul") + (float(sim.config["workers"]["hauler"]["carry"]) if sim.settlement.land.number != 0 else 0.0)
	return {"ids": sim.machine_ids(), "next": 0, "made": sim.job_board._made(), "given": {}, "per_unit": {}, "load": load,
		"carried": load * HALF_LOAD * float(sim.config["clock"]["day_seconds"]) / _way(),
		"out": {"raw": {}, "carry": 0, "hands": 0, "gather": 0.0, "haul": [], "make": []}}

func _machines(at: Dictionary, many: int) -> void:
	var board = sim.job_board
	var counted: bool = board.standing == null # who carries what where: counted once here, not for every line that asks
	if counted:
		board.standing = board.people_now()
	var value: Dictionary = sim.neighbors.goods_value
	var day := float(sim.config["clock"]["day_seconds"])
	var out: Dictionary = at["out"]
	var made: Dictionary = at["made"]
	var given: Dictionary = at["given"]
	var per_unit: Dictionary = at["per_unit"]
	var carried: float = at["carried"]
	var crew: Dictionary = board._step_crew()
	var from: int = at["next"]
	at["next"] = from + many
	for sid in at["ids"].slice(from, from + many):
		if not sim.stations.has(sid):
			continue # torn down since the look began
		var waits := "" # the raw good it stands still for
		var beside := 0.0 # it stands still, and all it needs lies in town, or it is full: so much is one unit carried worth
		var runs := false
		var best := 0.0
		for line in sim.lines(sid):
			if line.paused or line.at_limit:
				continue
			var adds := 0.0
			for good in line.recipe_out:
				adds += float(int(line.recipe_out[good]) * int(value.get(good, 1)))
			if not line.has_inputs():
				# What lies in town is shared out once: eight planks are no planks for twenty machines.
				var lacks: Array = line.recipe_in.keys().filter(func(good): return int(line.input.get(good, 0)) < int(line.recipe_in[good]))
				if lacks.all(func(good): return board.in_transit_to(good, "station", line.id) > 0):
					continue # it is on its way
				var short: Array = lacks.filter(func(good): return board.for_machines(line, good) + int(made.get(good, 0)) - int(given.get(good, 0)) < int(line.recipe_in[good]))
				for good in lacks:
					given[good] = int(given.get(good, 0)) + ceili(line.input_cap(good) * 0.5)
				if short.is_empty():
					var whole: int = line.recipe_in.values().reduce(func(sum, n): return sum + int(n), 0)
					beside = maxf(beside, adds / float(whole))
				elif short.all(func(good): return board.RAW.has(good)):
					waits = short[0]
					# The whole batch waits for these: so much is one unit of them worth.
					var units: int = short.reduce(func(sum, good): return sum + int(line.recipe_in[good]), 0)
					for good in short:
						per_unit[good] = maxf(float(per_unit.get(good, 0.0)), adds / float(units))
			elif not line.output_fits():
				var out_units: int = line.recipe_out.values().reduce(func(sum, n): return sum + int(n), 0)
				beside = maxf(beside, adds / float(out_units))
			else:
				runs = true
				for good in line.recipe_in:
					adds -= float(int(line.recipe_in[good]) * int(value.get(good, 1)))
				best = maxf(best, maxf(1.0, adds) * line.hands * day / line.batch_seconds())
		if not runs and waits != "":
			out["raw"][waits] = int(out["raw"].get(waits, 0)) + 1
		elif not runs and beside > 0.0:
			out["carry"] = int(out["carry"]) + 1
			out["haul"].append(beside * carried)
		var free: int = sim.places(sid) - int(crew.get(sid, 0))
		if runs and free > 0:
			out["hands"] = int(out["hands"]) + free
			for i in free:
				out["make"].append(best)
	if counted:
		board.standing = null

func _finish(at: Dictionary) -> Dictionary:
	var board = sim.job_board
	var value: Dictionary = sim.neighbors.goods_value
	var day := float(sim.config["clock"]["day_seconds"])
	var out: Dictionary = at["out"]
	var per_unit: Dictionary = at["per_unit"]
	var carried: float = at["carried"]
	var load: float = at["load"]
	var way := _way()
	# Building sites and homes that wait for what lies in the store, and sites nobody works at.
	for id in sim.sites:
		var site = sim.sites[id]
		if site.needs.keys().any(func(good): return site.missing(good) > board.in_transit_to(good, "site", id) and sim.site_gap(id, good) < site.missing(good)):
			out["carry"] = int(out["carry"]) + 1
			out["haul"].append(SITE_WORTH * carried)
		elif site.work_done < site.work_total and site.materials_allow_next_unit() and board.builders_taken(id) == 0:
			out["hands"] = int(out["hands"]) + 1
			out["make"].append(SITE_WORTH * carried)
	for good in ["food", "water"]:
		var lacking := mini(board.house_wants(good), sim.inventory.available(good))
		for i in mini(floori(lacking / (load * HALF_LOAD)), 20):
			out["haul"].append(HOME_WORTH * float(value.get(good, 1)) * carried)
	for list in [out["make"], out["haul"]]:
		list.sort()
		list.reverse()
	# Homes without food, and what the town saves up for, need it as much as a machine does.
	if sim.facts.cover_days("food") < 1.0 and board.home_use("food") > 0.0:
		per_unit["food"] = maxf(float(per_unit.get("food", 0.0)), HOME_WORTH * float(value.get("food", 1)))
	var need: Dictionary = board.pending_need()
	var room: bool = board.gather_room() > 0
	for kind in board.RAW:
		# Nothing waits for it, but the store has room: worth a little, so nobody stands idle beside a wood.
		if room and not per_unit.has(kind) and int(board.stock_room(kind)) > 0:
			per_unit[kind] = FOR_LATER * float(value.get(kind, 1))
		if board.raw_shortfall(kind, need, true) > 0:
			per_unit[kind] = maxf(float(per_unit.get(kind, 0.0)), 2.0 * float(value.get(kind, 1)))
		if per_unit.has(kind) and sim.fields.has_gatherable(kind):
			# Somebody has to bring it on to the machine as well: that time belongs to it.
			var bag: float = float(sim.config["workers"]["cargo"]) + sim.skills.power("g_crew", 1)
			var trip: float = bag * day / COMMANDS.gather_yield(sim, kind)
			out["gather"] = maxf(float(out["gather"]), float(per_unit[kind]) * bag * day / (trip + way))
	return out

## For the People page: is it on, whose number is the player's, and what waits for whom right now.
func view() -> Dictionary:
	if _last.is_empty() or absi(sim.clock.ticks - _last_at) > LOOK_EVERY:
		_last = look()
		_last_at = sim.clock.ticks
	var now := _last
	return {"on": enabled, "fixed": fixed.duplicate(), "raw": now["raw"], "carry": now["carry"], "hands": now["hands"], "marks": sim.job_board.raw_marks.duplicate()}

## Seconds for a load from the store to a machine and back, from where the machines stand.
var _way_kept := 0.0
var _way_of := []
func _way() -> float:
	var of := [sim.settlement.revision, sim.stations.size()]
	if _way_of != of:
		_way_of = of
		var ids: Array = sim.machine_ids()
		var total := 0.0
		for id in ids:
			total += Rules.planar_delta(sim.stations[id].point, sim.settlement.HQ).length()
		_way_kept = 2.0 * total / maxf(1.0, ids.size()) / float(sim.config["workers"]["speed"]) + 2.0
	return _way_kept

var _last := {} # the last look, for the People page, and when it was
var _last_at := 0
func _learn(now: Dictionary) -> void:
	_last = now
	_last_at = sim.clock.ticks
	var people := {"gatherer": 0, "hauler": 0, "maker": 0}
	var out_of_work := people.duplicate()
	for w in sim.workers:
		var job: String = Roles.job_of(w.requested_role)
		if w.health_status == "healthy" and w.role == w.requested_role and people.has(job):
			people[job] += 1
			if w.state == "waiting" or w.state == "going_home" or (job == "gatherer" and not sim.job_board.RAW.has(w.task)):
				out_of_work[job] += 1
	var move := _step(sim.workers.size())
	var seen := {"gatherer": float(now["gather"]), "hauler": _last_of(now["haul"], move), "maker": _last_of(now["make"], move)}
	var keep := SLOW if looks >= LOOKS else 1.0 - 1.0 / float(looks + 1)
	for job in JOBS:
		worth[job] = float(worth[job]) * keep + float(seen[job]) * (1.0 - keep)
		idle[job] = float(idle[job]) * keep + float(out_of_work[job]) / maxf(1.0, people[job]) * (1.0 - keep)
	looks = mini(LOOKS, looks + 1)

static func _step(people: int) -> int:
	return maxi(1, people / STEP)

## So many would come: what the last of them finds to do counts, not the best place in town.
static func _last_of(list: Array, move: int) -> float:
	if list.size() >= move:
		return float(list[move - 1])
	return float(list.back()) * 0.5 if not list.is_empty() else 0.0

## Who does what among these jobs, of `now` (job -> how many) and `most` people in all. {}: nothing is known yet, reckon it.
func split(now: Dictionary, most: int) -> Dictionary:
	if not running or not enabled or looks < LOOKS or most < FEWEST or now.is_empty():
		return {}
	var out := now.duplicate()
	var jobs: Array = now.keys()
	var brings := {}
	for job in jobs:
		brings[job] = float(worth[job]) if float(idle[job]) <= SPARE else 0.0
	jobs.sort_custom(func(a, b): return brings[a] > brings[b] if brings[a] != brings[b] else a < b)
	# Newcomers go where they bring most, a few at a time from job to job.
	var new: int = most - now.values().reduce(func(sum, n): return sum + int(n), 0)
	out[jobs[0]] = maxi(0, int(out[jobs[0]]) + new)
	# At midnight nothing is counted (tick), so that turn comes with the first balance of the new day.
	var minute: bool = sim.clock.ticks % AGAIN_EVERY == 0 or sim.clock.ticks % sim.clock.ticks_per_day == CHECK_EVERY
	if minute and jobs.size() > 1:
		var from: String = jobs.back()
		for job in jobs.slice(1): # the one that brings least and has somebody to give
			if int(out[job]) > 1:
				from = job
		if brings[jobs[0]] > brings[from] * CLEARLY and brings[jobs[0]] > 0.0 and int(out[from]) > 1:
			var step := mini(_step(sim.workers.size()) * (2 if brings[jobs[0]] > brings[from] * TWICE else 1), int(out[from]) - 1)
			step = mini(step, maxi(0, ceili(most * float(MOST[jobs[0]])) - int(out[jobs[0]])))
			out[jobs[0]] += step
			out[from] -= step
	return out

func snapshot() -> Dictionary:
	var out := {"enabled": enabled, "balances": balances, "offered": offered, "town": _signature.duplicate()}
	if not fixed.is_empty():
		out["fixed"] = fixed.duplicate()
	if looks > 0:
		out["seen"] = [worth.duplicate(), idle.duplicate(), looks]
	if not trips.is_empty():
		out["trips"] = trips.duplicate()
	return out

static func _learned_ok(record: Dictionary) -> bool:
	for key in ["fixed", "trips"]:
		if not record.get(key, {}) is Dictionary:
			return false
	for job in record.get("fixed", {}):
		if not JOBS.has(job) or not record["fixed"][job] is int or record["fixed"][job] < 0 or record["fixed"][job] > 100000:
			return false
	for kind in record.get("trips", {}):
		if not kind in ["wood", "scrap", "food"] or not record["trips"][kind] is float or not is_finite(record["trips"][kind]) or record["trips"][kind] <= 0.0:
			return false
	var seen: Variant = record.get("seen", [])
	if not seen is Array or not seen.size() in [0, 3]:
		return false
	for part in seen.slice(0, 2):
		if not part is Dictionary or part.size() != JOBS.size() or not JOBS.all(func(job): return part.get(job) is float and is_finite(part[job]) and part[job] >= 0.0):
			return false
	return seen.is_empty() or (seen[2] is int and seen[2] > 0 and seen[2] <= LOOKS)

static func valid_data(record: Variant) -> bool:
	return record is Dictionary and _learned_ok(record) and record.get("enabled") is bool and record.get("balances") is int and int(record["balances"]) >= 0 and (not record.has("offered") or record["offered"] is bool) and _town_ok(record.get("town", []))

static func _town_ok(town: Variant) -> bool:
	return town is Array and town.size() in [0, 4] and town.all(func(n): return n is int and n >= 0)

func restore(record: Dictionary) -> bool:
	if not valid_data(record):
		return false
	enabled = bool(record["enabled"])
	offered = bool(record.get("offered", true)) # older games: as they were
	balances = int(record["balances"])
	_signature = record.get("town", []).duplicate()
	fixed = record.get("fixed", {}).duplicate()
	trips = record.get("trips", {}).duplicate()
	_nothing_known()
	if record.has("seen") and not record["seen"].is_empty():
		worth = record["seen"][0].duplicate()
		idle = record["seen"][1].duplicate()
		looks = record["seen"][2]
	return true
