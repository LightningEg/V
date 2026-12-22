extends RefCounted
## TRIPS (owner, 2026-12-22: "Combat: expeditions that bring back things you can't make"). Guards leave the valley
## for a place beyond it, with provisions the town makes, and bring home machine parts nobody can craft. A part
## goes into one machine of the player's choice and can be moved any time.
## Same rules as a clearing (sim_clearing): the result is known before they go, nobody dies, a group that is too
## weak wears the place down for good. Guards walk the town's real routes to the edge of the known land and back;
## between the two they are away. One trip at a time. Nothing starts by itself, expires or gets worse.
## Figures: data/trips.json.
const Content = preload("res://scripts/core/content.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const STATES := ["out", "away", "home"]
## So close counts as there.
const THERE := 1.8
## They come back one after the other.
const GAP := 0.8
## Longest walk to the edge or home. Whoever has not reached the edge by then stays; at home everyone is let go.
const PATIENCE := 150.0
const MAX_COUNT := 100000
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## {} or {place, members: [ids still on it], crew, state, time, exit, won, hurt, paid}
var trip: Dictionary = {}
## Parts not in a machine, part -> units.
var parts: Dictionary = {}
## Station id -> part.
var fitted: Dictionary = {}
## Place -> points it has lost since it was last won.
var worn: Dictionary = {}
## Place -> the day it is worth a visit again.
var rests: Dictionary = {}
## Place -> times won.
var won: Dictionary = {}
var _places: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	_places = {}
	for place in _rules()["places"]:
		var row: Dictionary = place.duplicate()
		for key in ["pack", "find"]: # JSON numbers are floats, the ledger takes whole units
			row[key] = {}
			for id in place[key]:
				row[key][id] = int(place[key][id])
		_places[place["id"]] = row

func _rules() -> Dictionary:
	return sim.config["content"]["trips"]

func part_rules() -> Dictionary:
	return _rules()["parts"]

func place(id: String) -> Dictionary:
	return _places.get(id, {})

# --- the people on it -----------------------------------------------------------------------------
func active() -> bool:
	return not trip.is_empty()

func has(worker_id: int) -> bool:
	return not trip.is_empty() and trip["members"].has(worker_id)

## Where a member goes now (INF: stays put). Walked by sim_groups.step.
func goal(w) -> Vector3:
	match str(trip["state"]):
		"out":
			return Vector3.INF if w.away else trip["exit"]
		"home":
			return Vector3.INF if w.away else Settlement.HQ
	return Vector3.INF

func _near(w, point: Vector3) -> bool:
	return Rules.planar_delta(w.position, point).length() <= THERE

# --- what the player sees before sending ----------------------------------------------------------
func points(id: String) -> int:
	return maxi(1, int(_places[id]["points"]) - int(worn.get(id, 0)))

## Who can go: healthy Guards on duty. Someone still finishing another job (a carrier with goods) is not one yet.
func _ready() -> Array:
	return sim.clearing.healthy_guards().filter(func(gid): return sim.workers[gid].role == "guard" and sim.workers[gid].job.is_empty())

func most() -> int:
	return mini(int(_rules()["max_guards"]), _ready().size())

## Nests still to clear before this place is known (never more than the valley has).
func nests_missing(id: String) -> int:
	return maxi(0, mini(int(_places[id]["nests"]), sim.nests.nests.size()) - sim.nests.cleared_count())

func days_left(id: String) -> int:
	return maxi(0, int(rests.get(id, 0)) - int(sim.clock.day_index()))

## {group, points, won, hurt}: the rule the trip follows, the same as for a nest.
func predict(id: String, guards: int) -> Dictionary:
	var cfg: Dictionary = sim.clearing.cfg
	var group: int = maxi(0, guards) * sim.clearing.guard_strength()
	var need := points(id)
	var safe := float(group) >= float(cfg["safe_ratio"]) * float(need)
	return {"group": group, "points": need, "won": group >= need, "hurt": 0 if safe or guards <= 0 else ceili(float(guards) / float(cfg["members_per_hurt"]))}

func problem(id: String, guards: int) -> String:
	if not _places.has(id):
		return "Unknown place."
	if active():
		return "Guards are away."
	if nests_missing(id) > 0:
		return "Clear %d more nest%s." % [nests_missing(id), "" if nests_missing(id) == 1 else "s"]
	if days_left(id) > 0:
		return "Again in %d day%s." % [days_left(id), "" if days_left(id) == 1 else "s"]
	if sim.clearing.active():
		return "After the fight."
	if guards < 1 or guards > most():
		return "Needs a Guard."
	for good in _places[id]["pack"]:
		if sim.inventory.available(good) < int(_places[id]["pack"][good]):
			return "Not enough goods."
	return ""

## Everything the sheet draws.
func view(guards: int) -> Dictionary:
	var rows: Array = []
	for row in _rules()["places"]:
		var id := str(row["id"])
		var pack: Array = []
		for good in row["pack"]:
			pack.append({"good": good, "need": int(row["pack"][good]), "have": sim.inventory.available(good)})
		rows.append({"id": id, "name": row["name"], "icon": row["icon"], "seconds": int(row["seconds"]), "pack": pack, "find": row["find"], "coins": int(row["coins"]), "missing": nests_missing(id), "rest": days_left(id), "guess": predict(id, guards), "problem": problem(id, guards)})
	var running := {}
	if active():
		var length := float(_places[trip["place"]]["seconds"])
		running = {"place": trip["place"], "name": _places[trip["place"]]["name"], "icon": _places[trip["place"]]["icon"], "state": trip["state"], "guards": int(trip["crew"]), "won": trip["won"], "hurt": trip["hurt"], "share": clampf(float(trip["time"]) / length, 0.0, 1.0) if trip["state"] == "away" else (1.0 if trip["state"] == "home" else 0.0), "left": ceili(maxf(0.0, length - float(trip["time"]))) if trip["state"] == "away" else 0}
	return {"places": rows, "trip": running, "parts": parts.duplicate(), "fitted": fitted.size(), "most": most()}

# --- sending --------------------------------------------------------------------------------------
## The point where they leave the known land: in the seen section farthest towards the place that people can walk to.
func _way_out(id: String) -> Vector3:
	var dir := Vector2(float(_places[id]["dir"][0]), float(_places[id]["dir"][1])).normalized()
	var seen: Array = Valley.all_sections().filter(func(s): return sim.settlement.is_revealed(s))
	var reach := func(s) -> float:
		var c: Vector3 = Valley.section_center(s)
		return Vector2(c.x, c.z).dot(dir) - 0.3 * absf(Vector2(c.x, c.z).dot(Vector2(-dir.y, dir.x)))
	seen.sort_custom(func(a, b):
		var ra: float = reach.call(a)
		var rb: float = reach.call(b)
		return ra > rb or (is_equal_approx(ra, rb) and a < b))
	for s in seen:
		var c: Vector3 = Valley.section_center(s)
		for step in [6.0, 3.0, 0.0]:
			var p: Vector3 = c + Vector3(signf(roundf(dir.x)) * step, 0.0, signf(roundf(dir.y)) * step)
			if not sim.settlement.worker_path(Settlement.HQ, p).is_empty():
				return p
	return Vector3.INF

func send(id: String, guards: int) -> Dictionary:
	var reason := problem(id, guards)
	if reason != "":
		return {"ok": false, "reason": reason}
	var exit := _way_out(id)
	if not exit.is_finite():
		return {"ok": false, "reason": "No way out of the valley."}
	if not sim.inventory.transact(_places[id]["pack"], {}):
		return {"ok": false, "reason": "Not enough goods."}
	# Those at home first; the ones who follow the hero only when they are needed.
	var with_hero: Array = sim.groups.followers()
	var on_duty := _ready()
	var ids: Array = on_duty.filter(func(g): return not with_hero.has(g)) + on_duty.filter(func(g): return with_hero.has(g))
	var crew: Array = ids.slice(0, guards)
	trip = {"place": id, "members": crew, "crew": crew.size(), "state": "out", "time": 0.0, "exit": exit, "won": false, "hurt": 0, "paid": false}
	for gid in crew:
		sim.workers[gid].route.clear()
	sim.emit_event({"type": "trip_started", "place": id, "guards": crew.size()})
	return {"ok": true, "reason": "%s · %d Guard%s on the way." % [_places[id]["name"], crew.size(), "" if crew.size() == 1 else "s"]}

## As long as they are in the valley they can be called back, with everything they took.
func call_back() -> Dictionary:
	if not active() or trip["state"] != "out":
		return {"ok": false, "reason": "They are on their way."}
	if not sim.inventory.transact({}, _places[trip["place"]]["pack"]):
		return {"ok": false, "reason": "No room in storage."}
	var crew: Array = trip["members"]
	trip = {}
	for gid in crew:
		_let_go(gid)
	return {"ok": true, "reason": "Called back."}

func _let_go(gid: int) -> void:
	var w = sim.workers[gid]
	w.away = false
	sim.groups.release(gid)
	if w.health_status == "healthy" and w.role != "guard" and w.state == "guarding":
		# Got a new job meanwhile: it starts now (a load is put away first).
		w.route.clear()
		if w.cargo > 0:
			w.state = "waiting"
			w._begin_return()
		else:
			w._start_role()

# --- on the way -----------------------------------------------------------------------------------
func step(delta: float) -> void:
	if trip.is_empty():
		return
	trip["time"] = float(trip["time"]) + delta
	_leave_out_the_ill()
	if trip.is_empty():
		return
	match str(trip["state"]):
		"out":
			_step_out()
		"away":
			if float(trip["time"]) >= float(_places[trip["place"]]["seconds"]):
				trip["state"] = "home"
				trip["time"] = 0.0
		"home":
			_step_home()

## Whoever falls ill on the way (another system's doing) is off the trip. What was won is never lost with them.
func _leave_out_the_ill() -> void:
	for gid in trip["members"].duplicate():
		if sim.workers[gid].health_status != "healthy":
			trip["members"].erase(gid)
			_let_go(gid)
	if trip["members"].is_empty():
		if not trip["paid"] and trip["state"] != "out":
			_pay()
		trip = {}

func _step_out() -> void:
	var there: Array = []
	for gid in trip["members"]:
		var w = sim.workers[gid]
		w.away = w.away or _near(w, trip["exit"])
		if w.away:
			there.append(gid)
	if there.size() < trip["members"].size() and (float(trip["time"]) < PATIENCE or there.is_empty()):
		return
	var late: Array = trip["members"].filter(func(gid): return not there.has(gid))
	trip["members"] = there
	trip["crew"] = there.size()
	for gid in late:
		_let_go(gid)
	var id := str(trip["place"])
	var result := predict(id, there.size())
	trip["state"] = "away"
	trip["time"] = 0.0
	trip["won"] = result["won"]
	trip["hurt"] = result["hurt"]
	if result["won"]:
		worn.erase(id)
		rests[id] = int(sim.clock.day_index()) + int(_rules()["rest_days"])
	else:
		worn[id] = int(worn.get(id, 0)) + int(result["group"])
	sim.skills.add_xp("fight", mini(int(result["group"]), int(result["points"])) * int(_rules()["xp_per_point"]))

func _step_home() -> void:
	var out: Array = trip["members"].duplicate()
	var slot := int(trip["crew"]) - out.size()
	for gid in out:
		var w = sim.workers[gid]
		if w.away and float(trip["time"]) >= GAP * float(slot):
			w.away = false
		slot += 1
		if not w.away and (_near(w, Settlement.HQ) or float(trip["time"]) >= PATIENCE):
			_arrive(gid)
	if trip["members"].is_empty():
		trip = {}

## The first one home hands over what they found.
func _arrive(gid: int) -> void:
	trip["members"].erase(gid)
	if not trip["paid"]:
		trip["paid"] = true
		_pay()
	_let_go(gid)
	if int(trip["hurt"]) > 0:
		trip["hurt"] = int(trip["hurt"]) - 1
		var w = sim.workers[gid]
		# The healthy floor may refuse: then nobody is hurt for this one.
		if w.health_status == "healthy" and sim.faction.set_casualty(gid, "injured"):
			if w.gather_node != "":
				sim.fields.release(gid)
				w.gather_node = ""
			w.job = {}
			w.casualty("injured")
			sim.emit_event({"type": "worker_injured", "id": gid, "nest": -1, "clearing": true})

func _pay() -> void:
	var id := str(trip["place"])
	var found := {}
	var coins := 0
	if trip["won"]:
		won[id] = mini(int(won.get(id, 0)) + 1, MAX_COUNT)
		for part in _places[id]["find"]:
			found[part] = int(_places[id]["find"][part])
			parts[part] = mini(int(parts.get(part, 0)) + int(found[part]), MAX_COUNT)
		coins = int(_places[id]["coins"])
		sim.neighbors.coins += coins
	sim.emit_event({"type": "trip_home", "place": id, "won": trip["won"], "parts": found, "coins": coins, "points": points(id)})

# --- parts in machines ----------------------------------------------------------------------------
## Put a free part into a machine ("" takes it out). The one that was there is free again.
func fit(station_id: String, part: String) -> Dictionary:
	if not sim.stations.has(station_id):
		return {"ok": false, "reason": "No such machine."}
	var old := str(fitted.get(station_id, ""))
	if part == old:
		return {"ok": true, "reason": ""}
	if part != "" and int(parts.get(part, 0)) <= 0:
		return {"ok": false, "reason": "None left."}
	if part != "":
		_count(part, -1)
		fitted[station_id] = part
	else:
		fitted.erase(station_id)
	if old != "":
		_count(old, 1)
	sync_machines()
	return {"ok": true, "reason": "%s fitted." % part_rules()[part]["name"] if part != "" else "%s taken out." % part_rules()[old]["name"]}

func _count(part: String, by: int) -> void:
	parts[part] = int(parts.get(part, 0)) + by
	if int(parts[part]) <= 0:
		parts.erase(part)

## Every machine runs with its part; a removed machine gives its part back.
func sync_machines() -> void:
	for id in fitted.keys():
		if not sim.stations.has(id):
			_count(str(fitted[id]), 1)
			fitted.erase(id)
	for id in sim.stations:
		sim.stations[id].set_part(str(fitted.get(id, "")), part_rules().get(fitted.get(id, ""), {}))

# --- save -----------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if trip.is_empty() and parts.is_empty() and fitted.is_empty() and worn.is_empty() and rests.is_empty() and won.is_empty():
		return {}
	var now := trip.duplicate(true)
	if active():
		now["away"] = trip["members"].filter(func(gid): return sim.workers[gid].away)
	return {"trip": now, "parts": parts.duplicate(), "fitted": fitted.duplicate(), "worn": worn.duplicate(), "rests": rests.duplicate(), "won": won.duplicate()}

static func _counts(table: Variant, known: Array) -> bool:
	if not table is Dictionary:
		return false
	for key in table:
		if not known.has(key) or not table[key] is int or int(table[key]) < 0 or int(table[key]) > MAX_COUNT:
			return false
	return true

static func valid_data(record: Variant, workers: Array, content: Dictionary) -> bool:
	if not record is Dictionary:
		return false
	if record.is_empty():
		return true
	var places: Array = content["trips"]["places"].map(func(p): return p["id"])
	var kinds: Array = content["trips"]["parts"].keys()
	for key in ["worn", "rests", "won"]:
		if not _counts(record.get(key), places):
			return false
	if not _counts(record.get("parts"), kinds) or not record.get("fitted") is Dictionary or not record.get("trip") is Dictionary:
		return false
	for id in record["fitted"]:
		if not id is String or not kinds.has(record["fitted"][id]):
			return false
	var t: Dictionary = record["trip"]
	if t.is_empty():
		return true
	if not places.has(t.get("place")) or not t.get("state") in STATES or not t.get("members") is Array or t["members"].is_empty() or not t.get("away") is Array or not t["away"].all(func(id): return t["members"].has(id)) or not t.get("won") is bool or not t.get("paid") is bool:
		return false
	for key in ["crew", "hurt"]:
		if not t.get(key) is int or int(t[key]) < 0 or int(t[key]) > 100:
			return false
	if not t.get("time") is float or not is_finite(t["time"]) or t["time"] < 0.0 or not t.get("exit") is Vector3 or not t["exit"].is_finite() or not Valley.valid_section(Valley.section_at(t["exit"])):
		return false
	var seen := {}
	for id in t["members"]:
		if not id is int or id < 0 or id >= workers.size() or seen.has(id):
			return false
		seen[id] = true
	return int(t["crew"]) >= t["members"].size()

## After the people and the machines.
func restore(record: Dictionary) -> void:
	trip = record.get("trip", {}).duplicate(true)
	parts = record.get("parts", {}).duplicate()
	fitted = record.get("fitted", {}).duplicate()
	worn = record.get("worn", {}).duplicate()
	rests = record.get("rests", {}).duplicate()
	won = record.get("won", {}).duplicate()
	var gone: Array = trip.get("away", [])
	trip.erase("away") # the people know it themselves
	for w in sim.workers:
		w.away = gone.has(w.recruit_id)
	sync_machines()

# --- data check -----------------------------------------------------------------------------------
static func problem_in(content: Dictionary, goods: Dictionary) -> String:
	var data: Dictionary = content["trips"]
	for key in ["max_guards", "rest_days", "xp_per_point"]:
		if not (data.get(key) is float or data.get(key) is int) or int(data[key]) < 1 or int(data[key]) > 100:
			return "trips: bad " + key
	if not data.get("parts") is Dictionary or not data.get("places") is Array or data["parts"].is_empty() or data["places"].is_empty():
		return "trips: needs parts and places"
	for id in data["parts"]:
		var p: Variant = data["parts"][id]
		if not p is Dictionary or not p.get("name") is String or not p.get("icon") is String or not p.get("text") is String or p["text"].split(" ", false).size() > 8:
			return "trips.%s: name, icon and a text of 8 words at most" % id
		if float(p.get("speed", 1.0)) < 1.0 or float(p.get("speed", 1.0)) > 3.0 or float(p.get("own", 0.0)) < 0.0 or float(p.get("own", 0.0)) > 3.0 or (p.has("every") and int(p["every"]) < 2):
			return "trips.%s: bad figures" % id
	var seen := {}
	for p in data["places"]:
		if not p is Dictionary or not p.get("id") is String or seen.has(p["id"]) or not p.get("name") is String or not p.get("icon") is String or not p.get("pack") is Dictionary or not p.get("find") is Dictionary or p["find"].is_empty() or not p.get("dir") is Array or p["dir"].size() != 2:
			return "trips: bad place"
		seen[p["id"]] = true
		if int(p.get("points", 0)) < 1 or int(p.get("seconds", 0)) < 1 or int(p.get("nests", -1)) < 0 or int(p.get("coins", -1)) < 0 or (int(p["dir"][0]) == 0 and int(p["dir"][1]) == 0):
			return "trips.%s: bad figures" % p["id"]
		for good in p["pack"]:
			if not goods.has(good) or int(p["pack"][good]) < 1:
				return "trips.%s: unknown provisions" % p["id"]
		for part in p["find"]:
			if not data["parts"].has(part) or int(p["find"][part]) < 1:
				return "trips.%s: unknown part" % p["id"]
	return ""
