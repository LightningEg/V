extends RefCounted
## Resource fields (Phase 2.5 WO-06, GDD 18.2/18.3): each gather area is a finite pool, a cluster of
## trees, junk piles or berry bushes. Gathering takes units from the nearest non-empty field of a kind;
## an empty field is "target met" for gatherers. Wood and food regrow a little each in-game day (world
## rhythm on the day tick, like wanderers and caravans: it never gates a build); scrap never regrows,
## so claims bring new scrap. Data lives in balance.json `gather.fields`.
const Rules = preload("res://scripts/core/slice_rules.gd")
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## field id -> units left
var amounts: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["gather"]["fields"]

## Fields that exist now: the three start-map areas plus the areas of claimed sections.
## id -> {kind, point}
func fields() -> Dictionary:
	var out := {}
	for kind in ["wood", "scrap", "food"]:
		out[kind] = {"kind": kind, "point": sim.settlement.GOALS[kind]}
	for section in sim.settlement.EXTRA_GOALS:
		if sim.settlement.owned.has(section):
			for kind in sim.settlement.EXTRA_GOALS[section]:
				out["%s@%d,%d" % [kind, section.x, section.y]] = {"kind": kind, "point": sim.settlement.EXTRA_GOALS[section][kind]}
	return out

func capacity(kind: String) -> int:
	return int(cfg[kind]["amount"])

func regrow_per_day(kind: String) -> int:
	return int(cfg[kind]["regrow"])

## A field's current units (full when never touched).
func units(id: String, kind: String) -> int:
	return int(amounts.get(id, capacity(kind)))

func has_any(kind: String) -> bool:
	for id in fields():
		var f: Dictionary = fields()[id]
		if f["kind"] == kind and units(id, kind) > 0:
			return true
	return false

## Take up to `want` units of a kind near a point (nearest non-empty field first).
## Returns how many were granted.
func take(kind: String, point: Vector3, want: int) -> int:
	var all := fields()
	var best := ""
	var best_distance := INF
	for id in all:
		var f: Dictionary = all[id]
		if f["kind"] != kind or units(id, kind) <= 0:
			continue
		var d: float = Rules.planar_delta(point, f["point"]).length()
		if d < best_distance:
			best_distance = d
			best = id
	if best == "":
		return 0
	var granted := mini(want, units(best, kind))
	amounts[best] = units(best, kind) - granted
	return granted

func on_day() -> void:
	var all := fields()
	for id in all:
		var kind: String = all[id]["kind"]
		var grow := regrow_per_day(kind)
		if grow > 0 and units(id, kind) < capacity(kind):
			amounts[id] = mini(capacity(kind), units(id, kind) + grow)

## Facts rows: [{id, kind, left, max, regrow}].
func rows() -> Array:
	var out: Array = []
	var all := fields()
	var ids: Array = all.keys()
	ids.sort()
	for id in ids:
		var kind: String = all[id]["kind"]
		out.append({"id": id, "kind": kind, "left": units(id, kind), "max": capacity(kind), "regrow": regrow_per_day(kind), "point": all[id]["point"]})
	return out

# --- save --------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return amounts.duplicate()

func valid_data(data: Variant) -> bool:
	if not data is Dictionary or data.size() > 16:
		return false
	for id in data:
		var kind := str(id).get_slice("@", 0)
		if not id is String or not cfg.has(kind) or not data[id] is int or int(data[id]) < 0 or int(data[id]) > capacity(kind):
			return false
	return true

func restore(data: Dictionary) -> bool:
	if not valid_data(data):
		return false
	amounts = data.duplicate()
	return true
