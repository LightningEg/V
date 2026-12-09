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
	return made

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
	return used

func count_gathered(kind: String) -> void:
	if gathered.has(kind):
		gathered[kind] = int(gathered[kind]) + 1

## Close the day that just ended.
func on_day() -> void:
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
	return float(int(sim.inventory.stock_snapshot()[good]) + extra) / daily_use(good)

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
	return {"good": good, "stock": stock, "made_per_day": made_avg, "used_per_day": used_avg, "made_yesterday": made_yesterday, "used_yesterday": used_yesterday, "trend": trend, "runs_out_days": runs_out, "cover_days": cover_days(good)}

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
	for w in sim.workers:
		if w.health_status == "healthy" and st.eligible(w.tier):
			return ""
	return "%s: operators must be %s; you (the hero) can operate it by standing at it." % [str(st.kind).replace("_", " ").capitalize(), str(st.min_tier).capitalize()]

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
	return {"gathered": gathered.duplicate(), "days": days.duplicate(true), "base_made": _base_made.duplicate(), "base_used": _base_used.duplicate()}

static func valid_data(data: Variant) -> bool:
	if not data is Dictionary or not data.get("gathered") is Dictionary or not data.get("days") is Array or not data.get("base_made") is Dictionary or not data.get("base_used") is Dictionary:
		return false
	if data["days"].size() > KEEP_DAYS:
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
	return true
