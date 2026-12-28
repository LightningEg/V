extends RefCounted
## FAST OR FINE (owner, 2026-12-28: "You can rework production chains as well"). At level 5 a kind of machine takes a way
## to work: fast (more of everything a minute, and it eats as much more) or fine (every third batch gives double, for the
## same goods). So a town short of raw goods and a town short of time get other machines. It holds for all machines of
## the kind and can be changed at any time. Yards use nothing up, so there is nothing to choose there.
const Content = preload("res://scripts/core/content.gd")
const FROM := 5
const FASTER := 0.4
const EVERY := 3
const WAYS := {
	"fast": {"icon": "fast-forward", "name": "Fast", "text": "40% faster"},
	"fine": {"icon": "gem", "name": "Fine", "text": "Every 3rd double"},
}
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Kind of machine -> "fast" or "fine".
var chosen: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	chosen = {}

## Can this machine take one?
func open(station) -> bool:
	return station.level_now >= FROM and station.alone.is_empty()

func of(station) -> String:
	return str(chosen.get(station.kind, "")) if open(station) else ""

func pace(station) -> float:
	return 1.0 + FASTER if of(station) == "fast" else 1.0

func every(station) -> int:
	return EVERY if of(station) == "fine" else 0

func choose(kind: String, way: String) -> Dictionary:
	if not WAYS.has(way) or not sim.stations.values().any(func(st): return st.kind == kind and open(st)):
		return {"ok": false, "reason": "First: level %d." % FROM}
	chosen[kind] = way
	for station in sim.stations.values():
		if station.kind == kind:
			sim.skills.fit(station)
	return {"ok": true, "reason": "%s: %s." % [WAYS[way]["name"], WAYS[way]["text"]]}

# --- save (optional field) --------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return chosen.duplicate()

static func valid_data(record: Variant, content: Dictionary) -> bool:
	return record is Dictionary and record.keys().all(func(kind): return kind is String and WAYS.has(record[kind]) and content["buildings"]["buildings"].any(func(b): return b["id"] == kind and b.has("station")))

func restore(record: Dictionary) -> void:
	chosen = record.duplicate()
	for station in sim.stations.values():
		sim.skills.fit(station)
