extends RefCounted
## FINE GOODS (owner, 2026-12-28: "Fine goods": a good machine now and then makes a fine piece, villages pay double for
## it, and a weapon made of them starts one mark higher). A fine piece is one of the pieces the machine makes anyway: it
## lies in the store like any other, takes no room of its own, and here is only counted how many of each good are fine.
## Everything uses the plain ones first. How often: by the level of the machine, its Master and what Engineers improved;
## no luck in it, the count just fills up. Those a weapon can use are kept back, the rest goes along when that good is
## sold. Figures: data/trade.json "fine". Never in land 0.
const Content = preload("res://scripts/core/content.gd")
const EVERY := 20
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## good -> fine pieces.
var have: Dictionary = {}
## good -> how far the next one is, 0..1.
var work: Dictionary = {}
## The first one ever was announced.
var told := false
var _seen: Dictionary = {} # station -> batches counted, not saved
var _kept: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["trade"]["fine"]
	have = {}
	work = {}
	told = false
	_seen = {}
	_kept = {}
	var weapons: Dictionary = world.config["content"]["combat"]["weapons"]
	for kind in weapons:
		var asks := wanted_by(kind)
		if not asks.is_empty():
			_kept[asks["good"]] = maxi(int(_kept.get(asks["good"], 0)), int(asks["n"]))

func on() -> bool:
	return sim.settlement.land.number != 0

## The share of its batches that has a fine piece in it, 0.0 = none.
func share(station) -> float:
	if not on() or station.level_now < (1 if sim.skills.has("x_fine") else int(cfg["from"])) or not station.recipe_out.keys().any(func(good): return cfg["goods"].has(good)):
		return 0.0
	var out: float = float(cfg["share"]) + float(cfg["each_level"]) * maxi(0, station.level_now - int(cfg["from"]))
	out += (float(cfg["master"]) if sim.masters.gives(station.kind) else 0.0) + float(cfg["improved"]) * sim.masters.improved(station.kind)
	return minf(float(cfg["most"]), out * (float(cfg["way"]) if sim.styles.of(station) == "fine" else 1.0))

## The machines' new batches, once a second.
func step() -> void:
	if sim.clock.ticks % EVERY != 0 or not on():
		return
	for id in sim.stations:
		var station = sim.stations[id]
		var before := int(_seen.get(id, station.cycles))
		_seen[id] = station.cycles
		if station.cycles <= before:
			continue
		var part: float = share(station) * (station.cycles - before)
		if part <= 0.0:
			continue
		for good in station.recipe_out:
			if cfg["goods"].has(good):
				_add(good, part)

func _add(good: String, part: float) -> void:
	if int(have.get(good, 0)) >= int(cfg["room"]):
		return
	work[good] = float(work.get(good, 0.0)) + part
	while float(work[good]) >= 1.0:
		work[good] -= 1.0
		have[good] = mini(int(cfg["room"]), int(have.get(good, 0)) + 1)
		if not told:
			told = true
			sim.emit_event({"type": "first_fine", "good": good})

## Fine ones among those that are free to use.
func there(good: String) -> int:
	return mini(int(have.get(good, 0)), sim.inventory.available(good)) if on() else 0

func _take(good: String, n: int) -> void:
	have[good] = int(have.get(good, 0)) - n
	if int(have[good]) <= 0:
		have.erase(good)

# --- weapons ----------------------------------------------------------------------------------------------------
## What it takes to begin one mark higher: a few fine ones of the dearest good a weapon is made of ({} = it has none).
func wanted_by(kind: String) -> Dictionary:
	var content: Dictionary = sim.config["content"]
	var cost: Dictionary = content["combat"]["weapons"].get(kind, {}).get("cost", {})
	var best := {}
	var worth := -1.0
	for row in content["goods"]["goods"]:
		if cost.has(row["id"]) and cfg["goods"].has(row["id"]) and float(row["value"]) > worth:
			worth = float(row["value"])
			best = {"good": str(row["id"]), "n": mini(int(cfg["weapon"]), int(cost[row["id"]]))}
	return best

func enough_for(kind: String) -> bool:
	var asks := wanted_by(kind)
	return not asks.is_empty() and there(asks["good"]) >= int(asks["n"])

## A weapon was paid for: its fine ones went into it.
func used_for(kind: String) -> void:
	var asks := wanted_by(kind)
	_take(asks["good"], int(asks["n"]))

# --- trade ------------------------------------------------------------------------------------------------------
## Kept back for the next weapon.
func kept(good: String) -> int:
	return int(_kept.get(good, 0))

## Of `n` sold for `paid` coins these were fine, and bring that much on top: {n, coins}.
func sold(good: String, n: int, paid: int) -> Dictionary:
	var fine := clampi(int(have.get(good, 0)) - kept(good), 0, n) if on() else 0
	if fine <= 0:
		return {"n": 0, "coins": 0}
	_take(good, fine)
	return {"n": fine, "coins": roundi(float(paid) * (float(cfg["pays"]) - (0.0 if sim.skills.has("d_dear") else 1.0)) * fine / n)}

# --- save (optional field) ----------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"have": have.duplicate(), "work": work.duplicate()} if told else {}

static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary or record.keys().any(func(key): return key not in ["have", "work"]):
		return false
	var goods: Array = content["trade"]["fine"]["goods"]
	var counts: Variant = record.get("have", {})
	var works: Variant = record.get("work", {})
	if not counts is Dictionary or not works is Dictionary:
		return false
	return counts.keys().all(func(good): return goods.has(good) and counts[good] is int and counts[good] > 0 and counts[good] <= int(content["trade"]["fine"]["room"])) \
		and works.keys().all(func(good): return goods.has(good) and works[good] is float and is_finite(works[good]) and works[good] >= 0.0 and works[good] < 1.0)

func restore(record: Dictionary) -> void:
	have = record.get("have", {}).duplicate()
	work = record.get("work", {}).duplicate()
	told = not record.is_empty()
	_seen = {}

static func problem(content: Dictionary) -> String:
	var rules: Variant = content["trade"].get("fine")
	if not rules is Dictionary or not rules.get("goods") is Array or rules["goods"].is_empty():
		return "trade: fine goods missing"
	for good in rules["goods"]:
		if not content["goods"]["goods"].any(func(g): return g["id"] == good) or not content["recipes"]["recipes"].any(func(r): return r["outputs"].has(good) and not r["inputs"].is_empty()):
			return "trade: no machine makes fine %s" % good
	for key in ["from", "share", "each_level", "master", "improved", "way", "most", "room", "weapon", "pays"]:
		if not (rules.get(key) is float or rules.get(key) is int) or float(rules[key]) <= 0.0:
			return "trade: fine %s must be above 0" % key
	return "" if float(rules["most"]) <= 1.0 and float(rules["pays"]) >= 1.0 else "trade: fine goods out of bounds"
