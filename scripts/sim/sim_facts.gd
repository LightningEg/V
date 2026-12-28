extends RefCounted
## Quartermaster facts (Phase 2 M6, GDD 5.5): what the settlement makes and uses per day,
## the trend, how long a stock lasts, the season forecast and the heating need. Facts only:
## counters read from the sim, never an automatic fix. Totals come from real counters
## (stations' produced/consumed, gatherers, construction, houses, lamps) so they always agree
## with what actually happened.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const KEEP_DAYS := 5
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Units gathered by people (the hero's deposits are counted by the ledger).
var gathered: Dictionary = {"wood": 0, "scrap": 0, "food": 0}
## Stage 2: goods found as a reward (a cleared nest), good -> units; counted as made.
var found: Dictionary = {}
## Finished days, oldest first: {"made": {good: n}, "used": {good: n}}.
var days: Array = []
var _base_made: Dictionary = {}
var _base_used: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	_base_made = _zeros()
	_base_used = _zeros()

static func _zeros() -> Dictionary:
	var z := {}
	for good in Ledger.KINDS:
		z[good] = 0
	return z

## Cumulative units made so far, from live counters.
func totals_made() -> Dictionary:
	var made := _zeros()
	for id in sim.station_ids():
		for good in sim.stations[id].produced:
			if made.has(good):
				made[good] += int(sim.stations[id].produced[good])
	var deposited: Dictionary = sim.inventory.deposited_snapshot()
	for good in gathered:
		made[good] += int(gathered[good]) + int(deposited.get(good, 0))
	for good in found:
		if made.has(good):
			made[good] += int(found[good])
	return made

func count_found(good: String, amount: int) -> void:
	if amount > 0:
		found[good] = int(found.get(good, 0)) + amount

## Cumulative units used so far (recipes, construction, houses, lamps).
func totals_used() -> Dictionary:
	var used := _zeros()
	for id in sim.station_ids():
		for good in sim.stations[id].consumed:
			if used.has(good):
				used[good] += int(sim.stations[id].consumed[good])
	for good in sim.construction_consumed:
		if used.has(good):
			used[good] += int(sim.construction_consumed[good])
	for hid in sim.housing.houses:
		for good in sim.housing.houses[hid]["consumed"]:
			if used.has(good):
				used[good] += int(sim.housing.houses[hid]["consumed"][good])
	for lid in sim.daynight.lamps:
		used["fuel"] += int(sim.daynight.lamps[lid]["burned"])
	used["fuel"] += int(sim.heat.burned)
	return used

func count_gathered(kind: String) -> void:
	if gathered.has(kind):
		gathered[kind] = int(gathered[kind]) + 1

## Close the day that just ended.
## M1-11 (not saved, but for today's round trips: the automatic jobs go by them since 2026-12-28, so a loaded game must
## know them too): gather round trips of today and the medians of past days, and the wood
## each day went into planks, fuel and construction.
var _trips_today: Dictionary = {}
var trip_days: Array = []
var _base_wood: Dictionary = {"planks": 0, "fuel": 0, "construction": 0}
var wood_days: Array = []

## A gatherer finished a round trip (left for a node, deposited the load) in this many seconds.
func record_trip(good: String, seconds: float) -> void:
	if not _trips_today.has(good):
		_trips_today[good] = []
	_trips_today[good].append(seconds)

static func _median(values: Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	var n := sorted.size()
	if n == 0:
		return -1.0
	return float(sorted[n / 2]) if n % 2 == 1 else (float(sorted[n / 2 - 1]) + float(sorted[n / 2])) / 2.0

## Median round-trip seconds for a raw good over the last closed day (-1 when no trip finished).
func trip_seconds(good: String) -> float:
	return float(trip_days[trip_days.size() - 1].get(good, -1.0)) if not trip_days.is_empty() else -1.0

## The same value from 3 days earlier, for comparison (-1 when there is no such day).
func trip_seconds_earlier(good: String) -> float:
	var index := trip_days.size() - 4
	return float(trip_days[index].get(good, -1.0)) if index >= 0 else -1.0

## Last-day shares of the wood used by planks, fuel and construction; they sum to 1 when any was used.
func wood_split() -> Dictionary:
	var out := {"planks": 0.0, "fuel": 0.0, "construction": 0.0, "total": 0}
	if wood_days.is_empty():
		return out
	var day: Dictionary = wood_days[wood_days.size() - 1]
	var total := int(day["planks"]) + int(day["fuel"]) + int(day["construction"])
	out["total"] = total
	if total > 0:
		for key in ["planks", "fuel", "construction"]:
			out[key] = float(day[key]) / float(total)
	return out

func _close_trips_and_wood() -> void:
	var day_trips := {}
	for good in ["wood", "scrap", "food"]:
		day_trips[good] = _median(_trips_today.get(good, []))
	trip_days.append(day_trips)
	_trips_today = {}
	var now := {"planks": 0, "fuel": 0, "construction": int(sim.construction_consumed.get("wood", 0))}
	for id in sim.station_ids():
		var st = sim.stations[id]
		if st.recipe_id == "planks":
			now["planks"] += int(st.consumed.get("wood", 0))
		elif st.recipe_id in ["fuel", "fuel_slow"]:
			now["fuel"] += int(st.consumed.get("wood", 0))
	var day_wood := {}
	for key in now:
		day_wood[key] = maxi(0, int(now[key]) - int(_base_wood[key]))
	_base_wood = now
	wood_days.append(day_wood)
	while trip_days.size() > 8:
		trip_days.pop_front()
	while wood_days.size() > 8:
		wood_days.pop_front()

func on_day() -> void:
	_close_trips_and_wood()
	var made := totals_made()
	var used := totals_used()
	var day := {"made": {}, "used": {}}
	for good in Ledger.KINDS:
		day["made"][good] = maxi(0, int(made[good]) - int(_base_made[good]))
		day["used"][good] = maxi(0, int(used[good]) - int(_base_used[good]))
	_base_made = made
	_base_used = used
	days.append(day)
	while days.size() > KEEP_DAYS:
		days.pop_front()

func _average(key: String, good: String, last: int) -> float:
	var count := mini(last, days.size())
	if count == 0:
		return 0.0
	var total := 0.0
	for i in range(days.size() - count, days.size()):
		total += float(days[i][key][good])
	return total / float(count)

## Measured use of a good yesterday (house supplies, station inputs, construction), at least 1 so a
## good nobody uses yet still has a finite cover.
func daily_use(good: String) -> float:
	var yesterday := float(days[days.size() - 1]["used"][good]) if not days.is_empty() else 0.0
	return maxf(1.0, yesterday)

## Days of cover (M1-05): stock (plus what is already on its way, `extra`) over the daily use.
func cover_days(good: String, extra: int = 0) -> float:
	return float(sim.inventory.stock_of(good) + extra) / daily_use(good)

## Days the food lasts, for display: over yesterday's use or what the homes eat in a day, whichever is more.
## -1 while neither is known (the first day of a town without homes). The job board keeps to cover_days.
func food_days() -> float:
	var a_day := float(days[days.size() - 1]["used"].get("food", 0)) if not days.is_empty() else 0.0
	a_day = maxf(a_day, sim.job_board.home_use("food"))
	return float(sim.inventory.stock_of("food")) / a_day if a_day > 0.0 else -1.0

## Per job: shares of working, walking and waiting over the last day and the top waiting reason (M1-09).
func jobs_activity() -> Dictionary:
	return sim.jobs_activity()

## One row of the per-good table.
func good_row(good: String) -> Dictionary:
	var made_yesterday := float(days[days.size() - 1]["made"][good]) if not days.is_empty() else 0.0
	var used_yesterday := float(days[days.size() - 1]["used"][good]) if not days.is_empty() else 0.0
	var made_avg := _average("made", good, 3)
	var used_avg := _average("used", good, 3)
	var net := made_avg - used_avg
	var earlier := 0.0
	if days.size() >= 2:
		earlier = float(days[days.size() - 2]["made"][good]) - float(days[days.size() - 2]["used"][good])
	var latest := made_yesterday - used_yesterday
	var trend := "steady"
	if days.size() >= 2 and latest > earlier + 0.5:
		trend = "rising"
	elif days.size() >= 2 and latest < earlier - 0.5:
		trend = "falling"
	var stock: int = sim.inventory.stock_snapshot()[good]
	var runs_out := -1.0
	if net < -0.001 and stock > 0:
		runs_out = float(stock) / -net
	return {"good": good, "stock": stock, "made_per_day": made_avg, "used_per_day": used_avg, "made_yesterday": made_yesterday, "used_yesterday": used_yesterday, "trend": trend, "runs_out_days": runs_out, "cover_days": cover_days(good), "trip_seconds": trip_seconds(good), "trip_seconds_3d_ago": trip_seconds_earlier(good)}

func rows() -> Array:
	var out: Array = []
	for good in Ledger.KINDS:
		out.append(good_row(good))
	return out

## Per station: its state shares (working / waiting for input / output full / no operator).
func station_rows() -> Array:
	var out: Array = []
	for id in sim.station_ids():
		var st = sim.stations[id]
		out.append({"id": id, "kind": st.kind, "recipe": st.recipe_id, "state": st.state, "shares": st.fact_shares(), "point": st.point, "why": operate_problem(st)})
	return out

## Resource fields: units left, capacity and daily regrowth (WO-06).
func field_rows() -> Array:
	return sim.fields.rows()

## Why nobody can operate this station right now ("" when someone can).
func operate_problem(st) -> String:
	if st.spots <= 0:
		return "" # it needs nobody
	for w in sim.workers:
		if w.health_status == "healthy" and st.eligible(w.tier):
			return ""
	return "%s needs a healthy Maker, or stand here yourself." % str(st.kind).replace("_", " ").capitalize()

## Per role: working / walking / idle shares and head count.
func role_rows() -> Array:
	var shares: Dictionary = sim.role_facts()
	var counts := {}
	for w in sim.workers:
		counts[w.requested_role] = int(counts.get(w.requested_role, 0)) + 1
	var out: Array = []
	for role in shares:
		var s: Dictionary = shares[role]
		out.append({"role": role, "count": int(counts.get(role, 0)), "working": float(s["working"]), "walking": float(s["walking_loaded"]) + float(s["walking_empty"]), "idle": float(s["waiting"]) + float(s["idle"])})
	return out

## Season, what comes next, and the winter heating need (fuel per day across all houses).
func forecast() -> Dictionary:
	var clock = sim.clock
	var day: int = clock.day_index()
	var today: String = clock.season()
	var left := 0
	while clock.season_at(day + left) == today and left < 40:
		left += 1
	var until_winter := 0
	while clock.season_at(day + until_winter) != "winter" and until_winter < 40:
		until_winter += 1
	var houses: int = sim.housing.house_ids().size()
	var fuel_per_day := houses * int(sim.housing.heating_need().get("fuel", 0))
	var fuel_stock: int = sim.inventory.stock_snapshot()["fuel"]
	return {"season": today, "days_left_in_season": left, "next_season": clock.season_at(day + left), "days_until_winter": until_winter if today != "winter" else 0, "winter_now": today == "winter", "houses": houses, "heating_fuel_per_day": fuel_per_day, "fuel_stock": fuel_stock, "fuel_days": (float(fuel_stock) / float(fuel_per_day)) if fuel_per_day > 0 else -1.0}

# --- save ---------------------------------------------------------------------------
func snapshot() -> Dictionary:
	var out := {"gathered": gathered.duplicate(), "days": days.duplicate(true), "base_made": _base_made.duplicate(), "base_used": _base_used.duplicate(), "found": found.duplicate()}
	if not _trips_today.is_empty():
		out["today"] = _trips_today.duplicate(true)
	return out

static func valid_data(data: Variant) -> bool:
	if not data is Dictionary or not data.get("gathered") is Dictionary or not data.get("days") is Array or not data.get("base_made") is Dictionary or not data.get("base_used") is Dictionary:
		return false
	if data["days"].size() > KEEP_DAYS or not data.get("today", {}) is Dictionary:
		return false
	for good in data.get("today", {}):
		var all: Variant = data["today"][good]
		if not good in ["wood", "scrap", "food"] or not all is Array or all.size() > 100000 or not all.all(func(t): return t is float and is_finite(t) and t >= 0.0):
			return false
	# Optional (Stage 2): goods found as rewards.
	if not data.get("found", {}) is Dictionary:
		return false
	for good in data.get("found", {}):
		if not good in Ledger.KINDS or not data["found"][good] is int or int(data["found"][good]) < 0:
			return false
	for kind in ["wood", "scrap", "food"]:
		if not data["gathered"].get(kind) is int or int(data["gathered"][kind]) < 0:
			return false
	for table in [data["base_made"], data["base_used"]]:
		if table.size() != Ledger.KINDS.size():
			return false
		for good in Ledger.KINDS:
			if not table.get(good) is int or int(table[good]) < 0:
				return false
	for day in data["days"]:
		if not day is Dictionary or not day.get("made") is Dictionary or not day.get("used") is Dictionary:
			return false
		for key in ["made", "used"]:
			if day[key].size() != Ledger.KINDS.size():
				return false
			for good in Ledger.KINDS:
				if not day[key].get(good) is int or int(day[key][good]) < 0:
					return false
	return true

func restore(data: Dictionary) -> bool:
	if not valid_data(data):
		return false
	gathered = data["gathered"].duplicate()
	days = data["days"].duplicate(true)
	_base_made = data["base_made"].duplicate()
	_base_used = data["base_used"].duplicate()
	found = data.get("found", {}).duplicate()
	_trips_today = data.get("today", {}).duplicate(true)
	trip_days = []
	return true
