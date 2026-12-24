extends RefCounted
## MASTERS (owner, 2026-12-24: "better people mean faster production but what also? maybe they give me something or
## access to something"). One Engineer or Pioneer looks after all buildings of one kind: they work faster, and five
## kinds give the town something nobody else can (data/masters.json "crafts"). A person is Master of one kind only and
## keeps their job. There are more kinds than Engineers: that is the choice.
## Who becomes one is picked here (the one who knows machines best); a Workshop gets a Pioneer first, for mark III.
const Content = preload("res://scripts/core/content.gd")
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## Kind of building -> id of the person.
var masters: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["masters"]
	masters = {}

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
	return 1.0 + float(cfg["pace"]) if gives(kind) else 1.0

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
	var taken := masters.values()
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
	if gives(kind):
		return {"ok": false, "reason": "It has a Master."}
	var best := free_for(kind)
	if best.is_empty():
		return {"ok": false, "reason": "No free Engineer."}
	masters[kind] = best[0].recruit_id
	_refit()
	return {"ok": true, "reason": "%s is Master now." % best[0].person_name}

func release(kind: String) -> Dictionary:
	if not masters.erase(kind):
		return {"ok": false, "reason": "It has no Master."}
	_refit()
	return {"ok": true, "reason": ""}

## Whoever died is no Master any more. Looked at every few seconds.
func step() -> void:
	if masters.is_empty() or sim.clock.ticks % 50 != 0:
		return
	for kind in masters.keys():
		if who(kind) == null:
			masters.erase(kind)
			_refit()

func _refit() -> void:
	for station in sim.stations.values():
		sim.skills.fit(station)

## For the People page: one row for each kind of machine.
func view() -> Array:
	if not open():
		return []
	var some := not free_for("").is_empty()
	return kinds().map(func(kind): return {"kind": kind, "name": who(kind).person_name if gives(kind) else "", "text": str(cfg["crafts"].get(kind, {}).get("text", "")), "free": some})

# --- data and save (optional field) ---------------------------------------------------------------------------
static func problem_in(content: Dictionary) -> String:
	var data: Variant = content.get("masters")
	if not data is Dictionary or not Content.TIER_IDS.has(data.get("from")) or not (data.get("pace") is float) or data["pace"] <= 0.0 or not data.get("crafts") is Dictionary:
		return "masters: from, pace and crafts"
	for kind in data["crafts"]:
		if not content["buildings"]["buildings"].any(func(b): return b["id"] == kind and b.has("station")) or not data["crafts"][kind].get("text") is String:
			return "masters.crafts.%s: a machine and a text" % str(kind)
	return ""

func snapshot() -> Dictionary:
	return masters.duplicate()

static func valid_data(record: Variant, content: Dictionary, people: int) -> bool:
	if not record is Dictionary:
		return false
	var used := {}
	for kind in record:
		if not kind is String or not content["buildings"]["buildings"].any(func(b): return b["id"] == kind and b.has("station")) or not record[kind] is int or record[kind] < 0 or record[kind] >= people or used.has(record[kind]):
			return false
		used[record[kind]] = true
	return true

## After the people and the machines.
func restore(record: Dictionary) -> void:
	masters = record.duplicate()
	_refit()
