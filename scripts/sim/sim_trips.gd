extends RefCounted
## TRIPS (owner, 2026-12-22: "Combat: expeditions that bring back things you can't make"). Guards leave the valley
## for a place beyond it, with provisions the town makes, and bring home machine parts nobody can craft. A part
## goes into one machine of the player's choice and can be moved any time.
## The result is known before they go, nobody dies, a group that is too
## weak wears the place down for good. Guards walk the town's real routes to the edge of the known land and back;
## between the two they are away. One trip at a time. Nothing starts by itself, expires or gets worse.
## Figures: data/trips.json.
## DEEPER (owner, 2026-12-28: "There are also guard trips and machine parts"): every place goes on without an end. Winning
## its deepest stage opens the next one, which is stronger and brings more; the stages before stay open. A better gun
## counts, and people of the town can go along: an Engineer finds one more part, with a Pioneer the place is worth a visit
## again sooner. Two equal parts join to a better one (Motor II, III ..., id "motor_2"), and a part also fits in a
## tower, in the wagons and in your own weapon. Free parts find an empty place by themselves (sim_chores "parts").
## THE RIGHT GUARD (owner, 2026-12-28: "The right Guard for the place", "Game fills, I can change", "Each place its own
## thing"). A place has one to three dangers, more of them deeper; each is handled by one kind of Guard, or by any Guard
## with all stripes, who handles one. All handled: half as much again comes home. Not handled: the plain prize, nothing
## worse. `fill` picks the group, the player changes it. None of this in the practice land.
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
## Place -> its deepest open stage (0 = the first).
var deep: Dictionary = {}
## Spots the town filled by itself: only there it may put something better in.
var by_self: Dictionary = {}
## Spots the player took a part out of: they stay empty until the player fits one there.
var kept_empty: Dictionary = {}
const STRONGER := 4       # points a stage more
const MORE_PACK := 0.25   # provisions a stage more
const MORE_COINS := 0.5
const PIONEER_REST := 1
## The stage from which on there are so many dangers.
const DANGERS_AT := [0, 1, 3]
const FULL := 1.5         # all dangers handled
const MORE_FIND := 0.5    # goods and materials a stage more
const MOST_STAGE := 999
const MOST_TIER := 30
const ROMAN = preload("res://scripts/sim/sim_gear.gd")
const WAGON := "wagon"
const GUN := "gun"
const TOWER := "tower:"
var _all_parts: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	_places = {}
	for place in _rules()["places"]:
		var row: Dictionary = place.duplicate()
		for key in ["pack", "find", "plain"]: # JSON numbers are floats, the ledger takes whole units
			if not place.has(key):
				continue
			row[key] = {}
			for id in place[key]:
				row[key][id] = int(place[key][id])
		_places[place["id"]] = row
	_all_parts = {}
	for id in _rules()["parts"]:
		for tier in range(1, MOST_TIER + 1):
			_all_parts[id if tier == 1 else "%s_%d" % [id, tier]] = _tier_rule(_rules()["parts"][id], tier)

## What a part of a tier does: the first is the one of the data.
static func _tier_rule(plain: Dictionary, tier: int) -> Dictionary:
	var out := plain.duplicate()
	if tier == 1:
		return out
	out["name"] = "%s %s" % [plain["name"], ROMAN.roman(tier)]
	if plain.has("speed"):
		out["speed"] = float(plain["speed"]) + 0.3 * (tier - 1)
		out["text"] = "%.1f× speed" % out["speed"]
	if plain.has("own"):
		out["own"] = float(plain["own"]) + 0.8 * (tier - 1)
		out["text"] = "+%.1f people" % out["own"]
	if plain.has("every"):
		out["every"] = maxi(1, int(plain["every"]) - tier + 1)
		var many := 1 + maxi(0, tier - int(plain["every"]))
		out["many"] = many
		out["text"] = "+%d every batch" % many if out["every"] == 1 else "+1 every 2nd batch"
	return out

static func base_of(part: String) -> String:
	return part.split("_")[0]

static func tier_of(part: String) -> int:
	return int(part.split("_")[1]) if part.contains("_") else 1

static func next_tier(part: String) -> String:
	return "%s_%d" % [base_of(part), tier_of(part) + 1] if tier_of(part) < MOST_TIER else ""

func _rules() -> Dictionary:
	return sim.config["content"]["trips"]

func part_rules() -> Dictionary:
	return _all_parts

## What a place has lost is kept for the stage it lost it at.
static func _at(id: String, stage: int) -> String:
	return id if stage == 0 else "%s#%d" % [id, stage]

func open_stage(id: String) -> int:
	return int(deep.get(id, 0))

func pack_of(id: String, stage: int) -> Dictionary:
	var out := {}
	for good in _places[id]["pack"]:
		out[good] = ceili(float(_places[id]["pack"][good]) * (1.0 + MORE_PACK * stage))
	return out

## What comes home: parts, what monsters leave, or goods. For every stage and for an Engineer one part more, the kinds of
## the place in turn; of the rest half as much more. `full`: every danger was handled.
func find_of(id: String, stage: int, helped: bool = false, full: bool = false) -> Dictionary:
	var out: Dictionary = _places[id]["plain" if _places[id].has("plain") and not sim.out.on() else "find"].duplicate()
	var kinds: Array = out.keys()
	var more := stage + int(helped)
	if _all_parts.has(kinds[0]):
		for i in more:
			out[kinds[i % kinds.size()]] += 1
	else:
		for what in kinds:
			out[what] = ceili(float(out[what]) * (1.0 + MORE_FIND * more))
	if full:
		for what in kinds:
			out[what] = ceili(float(out[what]) * FULL)
	return out

func coins_of(id: String, stage: int, full: bool = false) -> int:
	return roundi(float(_places[id]["coins"]) * (1.0 + MORE_COINS * stage) * (FULL if full else 1.0))

## Name and picture of anything a trip can bring.
func thing(id: String) -> Dictionary:
	if _all_parts.has(id):
		return _all_parts[id]
	if sim.spoils.data["materials"].has(id):
		return sim.spoils.data["materials"][id]
	return {"name": id.replace("_", " ").capitalize(), "good": id, "text": ""}

## A place that is there at all in this land.
func here(id: String) -> bool:
	return _places.has(id) and (sim.out.on() or not _places[id].get("late", false))

# --- dangers and who handles them -------------------------------------------------------------------
func dangers_of(id: String, stage: int) -> Array:
	if not sim.out.on():
		return []
	return _places[id].get("dangers", []).slice(0, DANGERS_AT.filter(func(from): return stage >= from).size())

## The danger a kind of Guard handles.
func danger_for(kind: String) -> Dictionary:
	for id in _rules()["dangers"]:
		if _rules()["dangers"][id]["kind"] == kind:
			return _rules()["dangers"][id]
	return {}

func _veteran(g) -> bool:
	return sim.guards.stripes(g) >= sim.squads.cfg["stripes"].size()

## danger -> the Guard who handles it (0 = nobody). Everybody handles one at most; `crew`: the strongest first.
func handled(id: String, stage: int, crew: Array) -> Dictionary:
	var out := {}
	var busy := {}
	for danger in dangers_of(id, stage):
		out[danger] = 0
		for veteran in [false, true]: # one with all stripes is kept for another danger
			for gid in crew:
				var g = sim.guards.by_id(gid)
				if out[danger] == 0 and not busy.has(gid) and g.kind == _rules()["dangers"][danger]["kind"] and _veteran(g) == veteran:
					out[danger] = gid
					busy[gid] = true
	for danger in out:
		for gid in crew:
			if out[danger] == 0 and not busy.has(gid) and _veteran(sim.guards.by_id(gid)):
				out[danger] = gid
				busy[gid] = true
	return out

func _full(id: String, stage: int, crew: Array) -> bool:
	var by := handled(id, stage, crew)
	return not by.is_empty() and not by.values().has(0)

## The group the game picks: nobody hurt, as many dangers handled as that allows, and no more Guards than it takes. When
## nobody hurt is not possible, a win; when that is not either, the strongest.
func fill(id: String, stage: int) -> Array:
	var all := _ready()
	var most_go := int(_rules()["max_guards"])
	var able: Array = handled(id, stage, all).values().filter(func(gid): return gid != 0)
	able.sort_custom(func(a, b): return all.find(a) < all.find(b))
	for unhurt in [true, false]:
		for keep in range(able.size(), -1, -1):
			var crew: Array = able.slice(0, keep)
			for gid in [0] + all.filter(func(one): return not able.slice(0, keep).has(one)):
				if gid != 0:
					if crew.size() >= most_go:
						break
					crew.append(gid)
				if crew.is_empty():
					continue
				var guess := _judge(id, crew, stage)
				if guess["won"] and (guess["hurt"] == 0 or not unhurt):
					return crew
	return all.slice(0, most_go)

func place(id: String) -> Dictionary:
	return _places.get(id, {})

# --- the people on it -----------------------------------------------------------------------------
func active() -> bool:
	return not trip.is_empty()

func has(worker_id: int) -> bool:
	return not trip.is_empty() and trip["members"].has(worker_id)

## Where a member goes now (INF: stays put). Walked by sim_combat.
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
func points(id: String, stage: int = 0) -> int:
	return maxi(1, int(_places[id]["points"]) + STRONGER * stage - int(worn.get(_at(id, stage), 0)))

## The deepest stage these Guards win, or the first.
func best_stage(id: String, guards: int) -> int:
	var group := _strength(_ready().slice(0, maxi(0, guards)))
	for stage in range(open_stage(id), 0, -1):
		if group >= points(id, stage):
			return stage
	return 0

## A Guard, and what the marks of the gun add.
func _worth(g) -> int:
	return sim.guards.strength(g) + maxi(0, sim.gear.mark_of(int(g.gun)) - 1)

## Who of the town could go along: {engineer, pioneer} -> the person, or null. The same one never counts twice.
func company() -> Dictionary:
	var out := {"engineer": null, "pioneer": null}
	if not sim.out.on():
		return out
	var pioneers: Array = sim.out.hands("pioneers")
	out["pioneer"] = pioneers[0] if not pioneers.is_empty() else null
	for w in sim.out.hands("engineers"):
		if w != out["pioneer"]:
			out["engineer"] = w
			break
	return out

## Who can go: guards on their feet, the strongest first.
func _ready() -> Array:
	var list: Array = sim.guards.ready()
	list.sort_custom(func(a, b):
		var sa: int = _worth(a)
		var sb: int = _worth(b)
		return sa > sb or (sa == sb and a.id < b.id))
	return list.map(func(g): return g.id)

func _strength(ids: Array) -> int:
	return ids.reduce(func(sum, gid): return sum + _worth(sim.guards.by_id(gid)), 0)

func most() -> int:
	return mini(int(_rules()["max_guards"]), _ready().size())

## Nests still to clear before this place is known (never more than the valley has).
func nests_missing(id: String) -> int:
	return maxi(0, mini(int(_places[id]["nests"]), sim.nests.nests.size()) - sim.nests.cleared_count())

func days_left(id: String) -> int:
	return maxi(0, int(rests.get(id, 0)) - int(sim.clock.day_index()))

## {group, points, won, hurt}: the rule the trip follows.
func predict(id: String, guards: int, stage: int = 0) -> Dictionary:
	return _judge(id, _ready().slice(0, maxi(0, guards)), stage)

func _judge(id: String, crew: Array, stage: int) -> Dictionary:
	var cfg := _rules()
	var guards := crew.size()
	var group := _strength(crew)
	var need := points(id, stage)
	var safe := float(group) >= float(cfg["safe_ratio"]) * float(need)
	return {"group": group, "points": need, "won": group >= need, "hurt": 0 if safe or guards <= 0 else ceili(float(guards) / float(cfg["members_per_hurt"]))}

func problem(id: String, guards: int, stage: int = 0) -> String:
	if not here(id):
		return "Unknown place."
	if sim.settlement.land.city != "":
		return "Only from home."
	if active():
		return "Guards are away."
	if nests_missing(id) > 0:
		return "Clear %d more nest%s." % [nests_missing(id), "" if nests_missing(id) == 1 else "s"]
	if days_left(id) > 0:
		return "Again in %d day%s." % [days_left(id), "" if days_left(id) == 1 else "s"]
	if sim.raids.here():
		return "After the attack."
	if guards < 1 or guards > most():
		return "Needs a Guard."
	if stage < 0 or stage > open_stage(id):
		return "Win the stage before first."
	var pack := pack_of(id, stage)
	for good in pack:
		if sim.inventory.available(good) < int(pack[good]):
			return "Not enough goods."
	return ""

## Everything the sheet draws.
## `stages`: place -> the stage picked on its card (none: the deepest these Guards win). `along`: {engineer, pioneer} -> bool.
## `crews`: place -> the Guards the player picked for it (none: the group the game fills).
func view(guards: int, stages: Dictionary = {}, along: Dictionary = {}, crews: Dictionary = {}) -> Dictionary:
	var who := company()
	var helped: bool = who["engineer"] != null and along.get("engineer", true)
	var rows: Array = []
	var free := _ready()
	for row in _rules()["places"]:
		var id := str(row["id"])
		if not here(id):
			continue
		var stage := clampi(int(stages.get(id, best_stage(id, guards))), 0, open_stage(id))
		var takes := pack_of(id, stage)
		var pack: Array = []
		for good in takes:
			pack.append({"good": good, "need": int(takes[good]), "have": sim.inventory.available(good)})
		var crew: Array = free.slice(0, maxi(0, guards))
		if sim.out.on():
			crew = crews[id].filter(func(gid): return free.has(gid)) if crews.has(id) else fill(id, stage)
		var by := handled(id, stage, crew)
		var full := _full(id, stage, crew)
		var find := find_of(id, stage, helped, full)
		var things := {}
		for what in find:
			things[what] = thing(what)
		var dangers: Array = []
		for danger in by:
			var rule: Dictionary = _rules()["dangers"][danger]
			dangers.append({"name": rule["name"], "icon": rule["icon"], "who": sim.guards.rule(rule["kind"])["name"], "handled": by[danger] != 0})
		rows.append({"id": id, "name": row["name"], "icon": row["icon"], "seconds": int(row["seconds"]), "pack": pack, "find": find, "things": things, "dangers": dangers, "crew": crew, "coins": coins_of(id, stage, full), "missing": nests_missing(id), "rest": days_left(id), "stage": stage, "open": open_stage(id), "guess": _judge(id, crew, stage), "problem": problem(id, crew.size(), stage)})
	var running := {}
	if active():
		var length := float(_places[trip["place"]]["seconds"])
		running = {"place": trip["place"], "name": _places[trip["place"]]["name"], "icon": _places[trip["place"]]["icon"], "stage": int(trip["stage"]), "people": trip["people"].size(), "state": trip["state"], "guards": int(trip["crew"]), "won": trip["won"], "hurt": trip["hurt"], "share": clampf(float(trip["time"]) / length, 0.0, 1.0) if trip["state"] == "away" else (1.0 if trip["state"] == "home" else 0.0), "left": ceili(maxf(0.0, length - float(trip["time"]))) if trip["state"] == "away" else 0}
	var people: Array = free.map(func(gid): return sim.guards.by_id(gid)).map(func(g): return {"id": g.id, "kind": sim.guards.rule(g.kind)["name"], "icon": sim.guards.rule(g.kind)["icon"], "worth": _worth(g), "stripes": sim.guards.stripes(g)})
	return {"places": rows, "guards": people, "room": int(_rules()["max_guards"]), "trip": running, "parts": parts.duplicate(), "fitted": fitted.size(), "most": most(), "along": {"engineer": who["engineer"].person_name if who["engineer"] != null else "", "pioneer": who["pioneer"].person_name if who["pioneer"] != null else ""}}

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

## `picked`: the ids of the Guards who go; empty: the `guards` strongest.
func send(id: String, guards: int, stage: int = 0, along: Dictionary = {}, picked: Array = []) -> Dictionary:
	var crew: Array = _ready().filter(func(gid): return picked.has(gid)) # the strongest first, nobody twice
	if picked.is_empty():
		crew = _ready().slice(0, maxi(0, guards))
	elif crew.size() != picked.size():
		return {"ok": false, "reason": "Somebody cannot go now."}
	else:
		guards = crew.size()
	var reason := problem(id, guards, stage)
	if reason != "":
		return {"ok": false, "reason": reason}
	var exit := _way_out(id)
	if not exit.is_finite():
		return {"ok": false, "reason": "No way out of the valley."}
	if not sim.inventory.transact(pack_of(id, stage), {}):
		return {"ok": false, "reason": "Not enough goods."}
	trip = {"place": id, "members": crew, "crew": crew.size(), "state": "out", "time": 0.0, "exit": exit, "won": false, "hurt": 0, "paid": false, "stage": stage, "people": [], "full": false}
	var who := company()
	for job in ["engineer", "pioneer"]:
		if along.get(job, false) and who[job] != null:
			trip["people"].append([who[job].recruit_id, job])
			sim.out.go(who[job], exit)
	for gid in crew:
		sim.guards.by_id(gid).route.clear()
	sim.emit_event({"type": "trip_started", "place": id, "guards": crew.size()})
	return {"ok": true, "reason": "%s · %d Guard%s on the way." % [_places[id]["name"], crew.size(), "" if crew.size() == 1 else "s"]}

## As long as they are in the valley they can be called back, with everything they took.
func call_back() -> Dictionary:
	if not active() or trip["state"] != "out":
		return {"ok": false, "reason": "They are on their way."}
	if not sim.inventory.transact({}, pack_of(trip["place"], int(trip["stage"]))):
		return {"ok": false, "reason": "No room in storage."}
	var crew: Array = trip["members"]
	_people_home()
	trip = {}
	for gid in crew:
		_let_go(gid)
	return {"ok": true, "reason": "Called back."}

## Whoever of the town went along is back at the edge and walks home to work.
func _people_home() -> void:
	if trip["state"] == "home":
		return # they have long gone home, and may be somewhere else by now
	for one in trip["people"]:
		sim.out.let_go(int(one[0]))

## The people of the town who are on it: is one of this kind there?
func _with(job: String) -> bool:
	return trip["people"].any(func(one): return one[1] == job)

func _people_step() -> void:
	if trip["state"] == "home":
		return
	for one in trip["people"].duplicate():
		var w = sim.workers[int(one[0])]
		if w.health_status != "healthy" or not sim.out.is_out(w.recruit_id):
			trip["people"].erase(one)
			sim.out.let_go(w.recruit_id)
		elif sim.out.there(w.recruit_id):
			w.away = true

func _let_go(gid: int) -> void:
	var g = sim.guards.by_id(gid)
	if g != null:
		g.away = false
		g.route.clear()

# --- on the way -----------------------------------------------------------------------------------
func step(delta: float) -> void:
	if trip.is_empty():
		return
	trip["time"] = float(trip["time"]) + delta
	_people_step()
	_leave_out_the_lost()
	if trip.is_empty():
		return
	match str(trip["state"]):
		"out":
			_step_out()
		"away":
			if float(trip["time"]) >= float(_places[trip["place"]]["seconds"]):
				trip["state"] = "home"
				trip["time"] = 0.0
				for one in trip["people"]:
					sim.out.let_go(int(one[0])) # they walk home to their work from there
		"home":
			_step_home()

## Whoever falls on the way (an attack) is off the trip. What was won is never lost with them.
func _leave_out_the_lost() -> void:
	for gid in trip["members"].duplicate():
		var g = sim.guards.by_id(gid)
		if g == null or g.hp <= 0:
			trip["members"].erase(gid)
			_let_go(gid)
	if trip["members"].is_empty():
		if not trip["paid"] and trip["state"] != "out":
			_pay()
		_people_home()
		trip = {}

func _step_out() -> void:
	var there: Array = []
	for gid in trip["members"]:
		var w = sim.guards.by_id(gid)
		w.away = w.away or _near(w, trip["exit"])
		if w.away:
			there.append(gid)
	var all_here: bool = there.size() == trip["members"].size() and trip["people"].all(func(one): return sim.workers[int(one[0])].away)
	if not all_here and (float(trip["time"]) < PATIENCE or there.is_empty()):
		return
	var late: Array = trip["members"].filter(func(gid): return not there.has(gid))
	trip["members"] = there
	trip["crew"] = there.size()
	for gid in late:
		_let_go(gid)
	for one in trip["people"].duplicate():
		if not sim.workers[int(one[0])].away:
			trip["people"].erase(one)
			sim.out.let_go(int(one[0]))
	var id := str(trip["place"])
	var stage := int(trip["stage"])
	var result := _judge(id, there, stage)
	trip["state"] = "away"
	trip["time"] = 0.0
	trip["won"] = result["won"]
	trip["hurt"] = result["hurt"]
	trip["full"] = result["won"] and _full(id, stage, there)
	if result["won"]:
		worn.erase(_at(id, stage))
		rests[id] = int(sim.clock.day_index()) + (PIONEER_REST if _with("pioneer") else int(_rules()["rest_days"]))
	else:
		worn[_at(id, stage)] = int(worn.get(_at(id, stage), 0)) + int(result["group"])

func _step_home() -> void:
	var out: Array = trip["members"].duplicate()
	var slot := int(trip["crew"]) - out.size()
	for gid in out:
		var w = sim.guards.by_id(gid)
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
	if trip["won"]:
		sim.guards.fought(sim.guards.by_id(gid))
	if int(trip["hurt"]) > 0:
		trip["hurt"] = int(trip["hurt"]) - 1
		var g = sim.guards.by_id(gid)
		g.hp = maxi(1, g.max_hp / 5)

func _pay() -> void:
	var id := str(trip["place"])
	var found := {}
	var coins := 0
	var stage := int(trip["stage"])
	var opened := 0
	if trip["won"]:
		won[id] = mini(int(won.get(id, 0)) + 1, MAX_COUNT)
		found = find_of(id, stage, _with("engineer"), trip["full"])
		var goods := {}
		for what in found:
			if _all_parts.has(what):
				parts[what] = mini(int(parts.get(what, 0)) + int(found[what]), MAX_COUNT)
			elif sim.spoils.data["materials"].has(what):
				sim.spoils.have[what] = mini(int(sim.spoils.have.get(what, 0)) + int(found[what]), sim.spoils.MOST)
			else:
				goods[what] = int(found[what])
		if not goods.is_empty():
			sim.nests.give(goods) # what finds no room waits in the cache
		coins = coins_of(id, stage, trip["full"])
		if stage == open_stage(id) and stage < MOST_STAGE:
			deep[id] = stage + 1
			opened = stage + 2 # as the player counts them
		sim.neighbors.coins += coins
	sim.emit_event({"type": "trip_home", "place": id, "won": trip["won"], "parts": found, "coins": coins, "points": points(id, stage), "opened": opened})

# --- parts in machines ----------------------------------------------------------------------------
## Put a free part into a machine ("" takes it out). The one that was there is free again.
func fit(station_id: String, part: String, by_hand: bool = true) -> Dictionary:
	if not is_spot(station_id):
		return {"ok": false, "reason": "No such machine."}
	if part != "" and not fits(station_id, part):
		return {"ok": false, "reason": "It does not fit there."}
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
	if by_hand:
		by_self.erase(station_id)
		if part == "":
			kept_empty[station_id] = true
		else:
			kept_empty.erase(station_id)
	else:
		by_self[station_id] = true
	sync_machines()
	return {"ok": true, "reason": "%s fitted." % part_rules()[part]["name"] if part != "" else "%s taken out." % part_rules()[old]["name"]}

func _count(part: String, by: int) -> void:
	parts[part] = int(parts.get(part, 0)) + by
	if int(parts[part]) <= 0:
		parts.erase(part)

# --- where a part goes ----------------------------------------------------------------------------
static func tower_spot(anchor: Vector2i) -> String:
	return "%s%d,%d" % [TOWER, anchor.x, anchor.y]

func _tower_stands(spot: String) -> bool:
	var at := spot.trim_prefix(TOWER).split(",")
	if at.size() != 2:
		return false
	var i: int = sim.settlement.building_at_anchor(Vector2i(int(at[0]), int(at[1])))
	return i >= 0 and _shoots(sim.settlement.buildings[i])

func _shoots(b: Dictionary) -> bool:
	return sim.settlement.level_spec(b["kind"], int(b.get("level", 1))).has("range")

func is_spot(spot: String) -> bool:
	return sim.stations.has(spot) or spot == WAGON or spot == GUN or (spot.begins_with(TOWER) and _tower_stands(spot))

## A tower and the wagons take a Motor, your weapon a Fine gauge, a machine anything.
func fits(spot: String, part: String) -> bool:
	if not _all_parts.has(part):
		return false
	if sim.stations.has(spot):
		return true
	return base_of(part) == ("gauge" if spot == GUN else "motor")

func _rule_at(spot: String) -> Dictionary:
	return _all_parts.get(fitted.get(spot, ""), {})

## How much faster this tower shoots, the wagons go, how much harder your strong move hits.
func tower_speed(anchor: Vector2i) -> float:
	return float(_rule_at(tower_spot(anchor)).get("speed", 1.0)) if not fitted.is_empty() else 1.0

func wagon_speed() -> float:
	return 1.0 + (float(_rule_at(WAGON).get("speed", 1.0)) - 1.0) * 0.5

func move_factor() -> float:
	return 1.0 + 0.3 * tier_of(fitted[GUN]) if fitted.has(GUN) else 1.0

## What a part does in a spot, in a few words.
func does(spot: String, part: String) -> String:
	var rule: Dictionary = _all_parts[part]
	if spot == WAGON:
		return "Traders %d%% faster" % roundi((float(rule["speed"]) - 1.0) * 50.0)
	if spot == GUN:
		return "Strong move %d%% harder" % (30 * tier_of(part))
	return "Shoots %.1f× as fast" % float(rule["speed"]) if spot.begins_with(TOWER) else str(rule["text"])

## Two equal ones make one of the next tier.
func join(part: String) -> Dictionary:
	if int(parts.get(part, 0)) < 2:
		return {"ok": false, "reason": "Needs two of the same."}
	var better := next_tier(part)
	if better == "":
		return {"ok": false, "reason": "It cannot get any better."}
	_count(part, -2)
	_count(better, 1)
	return {"ok": true, "reason": "%s made." % _all_parts[better]["name"]}

## Free parts find a place by themselves: an empty spot first, else two equal ones join, else a better one takes the
## place of a lesser one the town had put there itself. One thing a look. What the player fitted stays where it is.
func tidy_parts() -> void:
	var free: Array = parts.keys()
	free.sort_custom(func(a, b): return tier_of(a) > tier_of(b) or (tier_of(a) == tier_of(b) and a < b))
	for part in free:
		for spot in _spots(base_of(part)):
			if not fitted.has(spot):
				_fit_self(spot, part)
				return
	for part in free:
		if int(parts[part]) >= 2 and next_tier(part) != "":
			join(part)
			return
	for part in free:
		var worst := ""
		for spot in _spots(base_of(part)):
			if by_self.has(spot) and base_of(fitted[spot]) == base_of(part) and tier_of(fitted[spot]) < tier_of(part) and (worst == "" or tier_of(fitted[spot]) < tier_of(fitted[worst])):
				worst = spot
		if worst != "":
			_fit_self(worst, part)
			return

func _fit_self(spot: String, part: String) -> void:
	if fit(spot, part, false)["ok"]:
		sim.emit_event({"type": "part_fitted", "spot": spot, "part": part})

## Where this kind of part does something, the best place first: machines that work (the highest level first), and in
## between them your weapon, the wagons and the towers.
func _spots(base: String) -> Array:
	var rows: Array = []
	var machines: Array = sim.machine_ids().filter(func(id): return sim.machine_state(id) == "working" or fitted.has(id))
	machines.sort_custom(func(a, b):
		var la := _level_of(a)
		var lb := _level_of(b)
		return la > lb or (la == lb and a < b))
	for i in machines.size():
		rows.append([float(i), machines[i]])
	if base == "gauge" and int(sim.gear.worn["weapon"]) > 0:
		rows.append([0.5, GUN])
	if base == "motor":
		if not sim.dealer.traders().is_empty():
			rows.append([1.5, WAGON])
		var i := 0
		for b in sim.settlement.buildings:
			if _shoots(b):
				rows.append([2.5 + 2.0 * i, tower_spot(b["anchor"])])
				i += 1
	rows.sort()
	return rows.map(func(row): return row[1]).filter(func(spot): return not kept_empty.has(spot))

func _level_of(machine: String) -> int:
	var i: int = sim.settlement.building_at_anchor(sim.stations[machine].anchor)
	return int(sim.settlement.buildings[i].get("level", 1)) if i >= 0 else 0

## Every machine runs with its part; a removed machine gives its part back.
func sync_machines() -> void:
	for id in kept_empty.keys():
		if not is_spot(id):
			kept_empty.erase(id)
	for id in fitted.keys():
		if not is_spot(id):
			by_self.erase(id)
			_count(str(fitted[id]), 1)
			fitted.erase(id)
	for id in sim.stations:
		sim.stations[id].set_part(str(fitted.get(sim.stations[id].machine(), "")), part_rules().get(fitted.get(sim.stations[id].machine(), ""), {}))

# --- save -----------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if trip.is_empty() and parts.is_empty() and fitted.is_empty() and worn.is_empty() and rests.is_empty() and won.is_empty() and deep.is_empty():
		return {}
	var now := trip.duplicate(true)
	if active():
		now["away"] = trip["members"].filter(func(gid): return sim.guards.by_id(gid).away)
		now["people"] = trip["people"].map(func(one): return [one[0], one[1], sim.workers[int(one[0])].away])
	return {"trip": now, "parts": parts.duplicate(), "fitted": fitted.duplicate(), "worn": worn.duplicate(), "rests": rests.duplicate(), "won": won.duplicate(), "deep": deep.duplicate(), "by_self": by_self.keys(), "empty": kept_empty.keys()}

static func _counts(table: Variant, known: Array) -> bool:
	if not table is Dictionary:
		return false
	for key in table:
		if not known.has(key) or not table[key] is int or int(table[key]) < 0 or int(table[key]) > MAX_COUNT:
			return false
	return true

static func valid_data(record: Variant, guard_ids: Array, content: Dictionary, town_people: int = 0) -> bool:
	if not record is Dictionary:
		return false
	if record.is_empty():
		return true
	var places: Array = content["trips"]["places"].map(func(p): return p["id"])
	var kinds: Array = []
	for id in content["trips"]["parts"]:
		for tier in range(1, MOST_TIER + 1):
			kinds.append(id if tier == 1 else "%s_%d" % [id, tier])
	for key in ["rests", "won"]:
		if not _counts(record.get(key), places):
			return false
	if not _counts(record.get("deep", {}), places) or not record.get("deep", {}).values().all(func(n): return n <= MOST_STAGE) or not ["by_self", "empty"].all(func(key): return record.get(key, []) is Array and record.get(key, []).all(func(id): return id is String)):
		return false
	if not record.get("worn") is Dictionary or not record["worn"].keys().all(func(k): return k is String and places.has(k.split("#")[0]) and (not k.contains("#") or k.split("#")[1].is_valid_int())) or not _counts(record["worn"], record["worn"].keys()):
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
	var stage: Variant = t.get("stage", 0)
	var people: Variant = t.get("people", [])
	if not t.get("full", false) is bool or not stage is int or stage < 0 or stage > MOST_STAGE or not people is Array or people.size() > 2:
		return false
	for one in people:
		if not one is Array or one.size() != 3 or not one[0] is int or one[0] < 0 or one[0] >= town_people or not one[1] in ["engineer", "pioneer"] or not one[2] is bool:
			return false
	for key in ["crew", "hurt"]:
		if not t.get(key) is int or int(t[key]) < 0 or int(t[key]) > 100:
			return false
	if not t.get("time") is float or not is_finite(t["time"]) or t["time"] < 0.0 or not t.get("exit") is Vector3 or not t["exit"].is_finite() or not Valley.valid_section(Valley.section_at(t["exit"])):
		return false
	var seen := {}
	for id in t["members"]:
		if not id is int or not guard_ids.has(id) or seen.has(id):
			return false
		seen[id] = true
	return int(t["crew"]) >= t["members"].size()

## After the guards and the machines.
func restore(record: Dictionary) -> void:
	trip = record.get("trip", {}).duplicate(true)
	parts = record.get("parts", {}).duplicate()
	fitted = record.get("fitted", {}).duplicate()
	worn = record.get("worn", {}).duplicate()
	rests = record.get("rests", {}).duplicate()
	won = record.get("won", {}).duplicate()
	deep = record.get("deep", {}).duplicate()
	if not record.has("deep"): # from before there were stages: what was won once is open one deeper
		for id in won:
			if int(won[id]) > 0:
				deep[id] = 1
	by_self = {}
	for spot in record.get("by_self", []):
		by_self[spot] = true
	kept_empty = {}
	for spot in record.get("empty", []):
		kept_empty[spot] = true
	if not trip.is_empty():
		trip.get_or_add("stage", 0)
		trip.get_or_add("full", false)
		trip["people"] = trip.get("people", []).map(func(one): return [one[0], one[1]])
		_people_were = record["trip"].get("people", [])
	var gone: Array = trip.get("away", [])
	trip.erase("away") # the people know it themselves
	for g in sim.guards.units:
		g.away = gone.has(g.id)
	sync_machines()

var _people_were: Array = []
## After sim_out: the people of the town who are on it go on.
func people_again() -> void:
	for one in _people_were:
		if active() and trip["state"] != "home":
			var w = sim.workers[int(one[0])]
			sim.out.go(w, trip["exit"])
			if one[2]:
				w.away = true
				sim.out.going[w.recruit_id].merge({"there": true, "down": true}, true)
	_people_were = []

# --- data check -----------------------------------------------------------------------------------
static func problem_in(content: Dictionary, goods: Dictionary) -> String:
	var data: Dictionary = content["trips"]
	for key in ["max_guards", "rest_days", "members_per_hurt"]:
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
	var kinds: Dictionary = content["combat"]["guards"]
	if not data.get("dangers") is Dictionary or data["dangers"].is_empty():
		return "trips: needs dangers"
	for id in data["dangers"]:
		var d: Variant = data["dangers"][id]
		if not d is Dictionary or not d.get("name") is String or not d.get("icon") is String or not kinds.has(d.get("kind")):
			return "trips.dangers.%s: name, icon and a kind of Guard" % id
	var known: Array = data["parts"].keys() + content["nests"]["materials"].keys() + goods.keys()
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
		for list in [p["find"], p.get("plain", {"motor": 1})]:
			for what in list:
				if not known.has(what) or int(list[what]) < 1 or data["parts"].has(what) != data["parts"].has(list.keys()[0]):
					return "trips.%s: finds parts, or materials and goods" % p["id"]
		if not p.get("dangers") is Array or p["dangers"].size() != DANGERS_AT.size() or not p["dangers"].all(func(id): return data["dangers"].has(id) and p["dangers"].count(id) == 1):
			return "trips.%s: three different dangers" % p["id"]
	return ""
