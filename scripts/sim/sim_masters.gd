extends RefCounted
## MASTERS (owner, 2026-12-24: "better people mean faster production but what also? maybe they give me something or
## access to something"). One Engineer or Pioneer looks after all buildings of one kind: they work faster, and five
## kinds give the town something nobody else can (data/masters.json "crafts"). A person is Master of one kind only and
## keeps their job. There are more kinds than Engineers: that is the choice.
## Who becomes one is picked here (the one who knows machines best); a Workshop gets a Pioneer first, for mark III.
##
## MORE ENGINEERS THAN KINDS (owner, 2026-12-28: "at 16 engineers I can do nothing"). Any number can look after one kind.
## The first is its Master, each further one adds "more" to the pace, and together the further ones go on improving it: every
## improvement makes all machines of the kind faster for good. There is no last one; each takes longer and costs more, in
## the goods of the kind's own highest level. Goods are only taken when the store has them to spare (spare()).
const Content = preload("res://scripts/core/content.gd")
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## Kind of building -> id of the person.
var masters: Dictionary = {}
## Kind -> ids of the further Engineers, and kind -> [improvements made, seconds of work in the next one, paid for].
var helpers: Dictionary = {}
var better: Dictionary = {}
const EVERY := 10

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["masters"]
	masters = {}
	helpers = {}
	better = {}

func open() -> bool:
	return Content.tier_rank(str(sim.housing.settlement_tier)) >= Content.tier_rank(str(cfg["from"]))

## The Master of these buildings, or null.
func who(kind: String):
	var id := int(masters.get(kind, -1))
	if id < 0 or id >= sim.workers.size() or sim.workers[id].health_status == "dead":
		return null
	return sim.workers[id]

## Does the town have what this craft gives?
func gives(kind: String) -> bool:
	return masters.has(kind) and who(kind) != null

## 0..3, -1 without a Master.
func rank(kind: String) -> int:
	return Content.tier_rank(str(who(kind).earned_tier)) if gives(kind) else -1

## How much faster their buildings run.
func pace(kind: String) -> float:
	return 1.0 + (float(cfg["pace"]) if gives(kind) else 0.0) + float(cfg["more"]) * helpers.get(kind, []).size() + float(cfg["better"]["gives"]) * improved(kind)

func improved(kind: String) -> int:
	return int(better[kind][0]) if better.has(kind) else 0

## Everybody who looks after a kind, the Master first.
func team(kind: String) -> Array:
	return ([masters[kind]] if masters.has(kind) else []) + helpers.get(kind, [])

func _taken() -> Dictionary:
	var out := {}
	for kind in masters:
		for id in team(kind):
			out[id] = kind
	return out

# --- improving ------------------------------------------------------------------------------------------------
## What the next improvement of a kind takes: a share of its highest level, a little more each time.
func next_cost(kind: String) -> Dictionary:
	var top: Dictionary = sim.settlement.spec(kind)["levels"].back()["cost"]
	var out := {}
	for good in top:
		out[good] = maxi(1, ceili(float(top[good]) * float(cfg["better"]["share"]) * pow(float(cfg["better"]["dearer"]), improved(kind)) - 0.0001))
	return out

## How long it takes the helpers who are there, in seconds.
func next_seconds(kind: String) -> float:
	return float(cfg["better"]["seconds"]) * pow(float(cfg["better"]["longer"]), improved(kind))

## Kinds whose further Engineers have nothing to do for want of goods.
func waits() -> Array:
	var here := kinds() if not helpers.is_empty() else []
	return helpers.keys().filter(func(kind): return here.has(kind) and masters.has(kind) and not better.get(kind, [0, 0.0, false])[2])

func _improve() -> void:
	if helpers.is_empty():
		return
	var here := kinds()
	for kind in helpers:
		if not here.has(kind):
			continue # none of them stands any more: nothing is taken for it
		var hands: int = helpers[kind].filter(func(id): return sim.workers[id].health_status == "healthy").size()
		if hands == 0 or not masters.has(kind):
			continue
		var now: Array = better.get_or_add(kind, [0, 0.0, false])
		if not now[2]:
			var cost := next_cost(kind)
			if not sim.chores.spare(cost) or not sim.inventory.transact(cost, {}):
				continue
			now[2] = true
		now[1] += float(hands) * EVERY * sim.fixed_step
		if now[1] >= next_seconds(kind):
			better[kind] = [int(now[0]) + 1, 0.0, false]
			_refit()
			sim.emit_event({"type": "improved", "kind": kind, "n": better[kind][0]})

## Every kind of machine that stands in the town, those with a craft first.
func kinds() -> Array:
	var here := {}
	for station in sim.stations.values():
		here[station.kind] = true
	var out: Array = cfg["crafts"].keys().filter(func(kind): return here.has(kind))
	var rest: Array = here.keys().filter(func(kind): return not cfg["crafts"].has(kind))
	rest.sort()
	return out + rest

## Who could become one, the best first.
func free_for(kind: String) -> Array:
	var least := Content.tier_rank(str(cfg["from"]))
	var taken := _taken()
	var out: Array = sim.workers.filter(func(w): return w.health_status != "dead" and Content.tier_rank(str(w.earned_tier)) >= least and not taken.has(w.recruit_id))
	var up := 1 if kind == "workshop" else -1
	out.sort_custom(func(a, b):
		var ra := Content.tier_rank(str(a.earned_tier)) * up
		var rb := Content.tier_rank(str(b.earned_tier)) * up
		if ra != rb:
			return ra > rb
		var wa := int(a.actions.get("operate", 0))
		var wb := int(b.actions.get("operate", 0))
		return wa > wb or (wa == wb and a.recruit_id < b.recruit_id))
	return out

func choose(kind: String) -> Dictionary:
	if not kinds().has(kind):
		return {"ok": false, "reason": "Build one first."}
	var best := free_for("" if gives(kind) else kind)
	if best.is_empty():
		return {"ok": false, "reason": "No free Engineer."}
	if gives(kind):
		helpers.get_or_add(kind, []).append(best[0].recruit_id)
		_refit()
		return {"ok": true, "reason": "%s helps there now." % best[0].person_name}
	masters[kind] = best[0].recruit_id
	_refit()
	return {"ok": true, "reason": "%s is Master now." % best[0].person_name}

## The one who came last goes first; the Master is the last to go.
func release(kind: String) -> Dictionary:
	if helpers.has(kind):
		helpers[kind].pop_back()
		if helpers[kind].is_empty():
			helpers.erase(kind)
		_refit()
		return {"ok": true, "reason": ""}
	if not masters.erase(kind):
		return {"ok": false, "reason": "It has no Master."}
	_refit()
	return {"ok": true, "reason": ""}

## Whoever died is no Master any more, and the first helper takes over. Looked at every few seconds.
func step() -> void:
	if masters.is_empty() or sim.clock.ticks % EVERY != 0:
		return
	if sim.clock.ticks % 50 == 0:
		# The place of somebody who died may already belong to a newcomer: they are no Engineer.
		var least := Content.tier_rank(str(cfg["from"]))
		_keep(func(id): return sim.workers[id].health_status != "dead" and Content.tier_rank(str(sim.workers[id].earned_tier)) >= least)
	_improve()

## This person goes away for good.
func leave(id: int) -> void:
	_keep(func(one): return one != id)

func _keep(stays: Callable) -> void:
	for kind in masters.keys():
		var all := team(kind)
		var left: Array = all.filter(stays)
		if left.size() == all.size():
			continue
		masters.erase(kind)
		helpers.erase(kind)
		if not left.is_empty():
			masters[kind] = left[0]
			if left.size() > 1:
				helpers[kind] = left.slice(1)
		_refit()

func _refit() -> void:
	for station in sim.stations.values():
		sim.skills.fit(station)

## For the People page: one row for each kind of machine.
func view() -> Array:
	if not open():
		return []
	var free := free_for("").size()
	# A kind that was torn down keeps its row while somebody looks after it: they can be freed there.
	var here := kinds()
	return (here + masters.keys().filter(func(kind): return not here.has(kind))).map(func(kind):
		var row := {"kind": kind, "name": who(kind).person_name if gives(kind) else "", "text": str(cfg["crafts"].get(kind, {}).get("text", "")), "free": free, "team": team(kind).size(), "faster": roundi((pace(kind) - 1.0) * 100.0), "improved": improved(kind), "done": -1.0, "cost": {}, "waits": false, "gone": not here.has(kind)}
		if helpers.has(kind):
			row["done"] = snappedf(float(better[kind][1]) / next_seconds(kind), 0.05) if better.has(kind) else 0.0
			row["waits"] = row["gone"] or not better.has(kind) or not better[kind][2]
			row["cost"] = next_cost(kind)
		return row)

# --- data and save (optional field) ---------------------------------------------------------------------------
static func problem_in(content: Dictionary) -> String:
	var data: Variant = content.get("masters")
	if not data is Dictionary or not Content.TIER_IDS.has(data.get("from")) or not (data.get("pace") is float) or data["pace"] <= 0.0 or not data.get("crafts") is Dictionary:
		return "masters: from, pace and crafts"
	if not data.get("more") is float or data["more"] < 0.0 or not data.get("better") is Dictionary or not ["gives", "seconds", "longer", "share", "dearer"].all(func(key): return (data["better"].get(key) is float or data["better"].get(key) is int) and data["better"][key] > 0) or data["better"]["longer"] < 1.0 or data["better"]["dearer"] < 1.0:
		return "masters: more and better"
	for kind in data["crafts"]:
		if not content["buildings"]["buildings"].any(func(b): return b["id"] == kind and b.has("station")) or not data["crafts"][kind].get("text") is String:
			return "masters.crafts.%s: a machine and a text" % str(kind)
	return ""

func snapshot() -> Dictionary:
	var out := masters.duplicate()
	if not helpers.is_empty():
		out[HELPERS] = helpers.duplicate(true)
	if not better.is_empty():
		out[BETTER] = better.duplicate(true)
	return out
const HELPERS := "+helpers"
const BETTER := "+better"

static func valid_data(record: Variant, content: Dictionary, people: int) -> bool:
	if not record is Dictionary or not record.get(HELPERS, {}) is Dictionary or not record.get(BETTER, {}) is Dictionary:
		return false
	var used := {}
	var machine := func(kind): return kind is String and content["buildings"]["buildings"].any(func(b): return b["id"] == kind and b.has("station"))
	var person := func(id): return id is int and id >= 0 and id < people and not used.has(id)
	for kind in record:
		if kind is String and kind in [HELPERS, BETTER]:
			continue
		if not machine.call(kind) or not person.call(record[kind]):
			return false
		used[record[kind]] = true
	for kind in record.get(HELPERS, {}):
		var ids: Variant = record[HELPERS][kind]
		if not record.has(kind) or not machine.call(kind) or not ids is Array or ids.is_empty():
			return false
		for id in ids:
			if not person.call(id):
				return false
			used[id] = true
	for kind in record.get(BETTER, {}):
		var row: Variant = record[BETTER][kind]
		if not machine.call(kind) or not row is Array or row.size() != 3 or not row[0] is int or row[0] < 0 or row[0] > 10000 or not row[1] is float or not is_finite(row[1]) or row[1] < 0.0 or not row[2] is bool:
			return false
	return true

## After the people and the machines.
func restore(record: Dictionary) -> void:
	helpers = record.get(HELPERS, {}).duplicate(true)
	better = record.get(BETTER, {}).duplicate(true)
	masters = record.duplicate()
	masters.erase(HELPERS)
	masters.erase(BETTER)
	_refit()
