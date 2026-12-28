extends RefCounted
## FUEL HEATS MACHINES (owner, 2026-12-28: "give more meaning to the items we have"). Spare fuel makes Smelters and Kilns
## run hotter: a minute of work of one of them takes one fuel from the store, and all of them are faster for it. By
## itself, with a switch on the People page (sim_chores "fuel"). What the homes need for three cold days, what the
## player keeps safe, what plans wait for and what always stays are never burned. Never in land 0.
const KINDS := ["smelter", "kiln"]
const FASTER := 1.5
const SECONDS := 60.0
const COLD_DAYS := 3
const EVERY := 10
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Seconds of work paid for that are left, for one machine; and all the fuel ever burned here.
var paid := 0.0
var burned := 0

func configure(world) -> void:
	_world_ref = weakref(world)
	paid = 0.0
	burned = 0

func on() -> bool:
	return sim.chores.does("fuel")

## The machines that could run hot: one line of each is enough to count it.
func machines() -> Array:
	var out: Array = []
	for id in sim.machine_ids():
		if KINDS.has(sim.stations[id].kind):
			out.append(id)
	return out

func hot(kind: String) -> bool:
	return KINDS.has(kind) and paid > 0.0

## Fuel a day while they all work: the Kilns make that much more of it.
func per_day() -> float:
	if not on():
		return 0.0
	return float(sim.config["clock"]["day_seconds"]) / SECONDS * float(machines().filter(func(id): return sim.machine_state(id) == "working").size())

func _spare(n: int) -> bool:
	return sim.chores.spare({"fuel": n + keeps()})

## What the homes may need: left alone.
func keeps() -> int:
	return sim.housing.house_ids().size() * int(sim.housing.heating_need().get("fuel", 0)) * COLD_DAYS

func step() -> void:
	if sim.clock.ticks % EVERY != 3:
		return
	var busy := 0
	if on():
		busy = machines().filter(func(id): return sim.machine_state(id) == "working").size()
	paid = maxf(0.0, paid - float(busy) * EVERY * sim.fixed_step)
	if busy > 0 and paid <= 0.0 and _spare(busy) and sim.inventory.transact({"fuel": busy}, {}):
		paid = SECONDS * float(busy)
		burned += busy
	refit()

func refit() -> void:
	var warm := FASTER if paid > 0.0 and on() else 1.0
	for st in sim.stations.values():
		st.heat = warm if KINDS.has(st.kind) else 1.0

func snapshot() -> Dictionary:
	return {"paid": paid, "burned": burned} if burned > 0 else {}

static func valid_data(record: Variant) -> bool:
	if not record is Dictionary or record.is_empty():
		return record is Dictionary
	return record.get("paid") is float and is_finite(record["paid"]) and record["paid"] >= 0.0 and record["paid"] <= SECONDS * 1000.0 and record.get("burned") is int and record["burned"] > 0

func restore(record: Dictionary) -> void:
	paid = float(record.get("paid", 0.0))
	burned = int(record.get("burned", 0))
	refit()
