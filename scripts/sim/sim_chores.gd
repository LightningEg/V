extends RefCounted
## CHORES (owner, 2026-12-28: "smarter ... automations", "give me the tools, do not pick for me"). Small jobs the player does
## over and over, each with a switch of its own; all are off until switched on. They do what the buttons do, at the same
## price, and only with goods the town has to spare: what the player keeps safe, what the plans in line wait for and
## `leave` of everything stays in the store. Nothing is ever paid in coins.
const NAMES := ["repair", "arm", "upgrade", "engineers"]
const LEAVES := [0, 10, 20, 50, 100, 200]
const EVERY := 50
const WORN := 0.6 # repaired once this much or less is left: a new thing is not patched for every scratch
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var on := {}
var leave := 20

func configure(world) -> void:
	_world_ref = weakref(world)
	on = {}
	leave = 20

func set_on(name: String, value: bool) -> bool:
	if not NAMES.has(name):
		return false
	if value:
		on[name] = true
	else:
		on.erase(name)
	return true

func set_leave(n: int) -> bool:
	if not LEAVES.has(n):
		return false
	leave = n
	return true

## Does the store have this without touching what stays? Also asked for what Engineers improve (sim_masters.gd).
func spare(cost: Dictionary) -> bool:
	var need: Dictionary = sim.job_board.pending_need()
	for good in cost:
		var stays: int = maxi(leave, sim.job_board.safe_of(good)) + int(need.get(good, 0))
		if sim.inventory.available(good) - stays < int(cost[good]):
			return false
	return true

func step() -> void:
	if on.is_empty() or sim.clock.ticks % EVERY != 25:
		return
	if on.has("repair"):
		_repair()
	if on.has("arm"):
		if not sim.gear.arm_plan().is_empty():
			sim.gear.arm_best()
	if on.has("engineers"):
		_place_engineer()
	if on.has("upgrade") and sim.clock.ticks % (EVERY * 2) == 25:
		_upgrade()

## The one that matters most first (sim_gear.damaged: yours, the Guards', the rest); one at each look.
func _repair() -> void:
	for id in sim.gear.damaged():
		if sim.gear.left(id) <= WORN and spare(sim.gear.repair_cost(id)):
			sim.gear.repair(id)
			return

## A free Engineer goes where the fewest are, a kind that gives the town something first.
func _place_engineer() -> void:
	var masters = sim.masters
	if not masters.open() or masters.free_for("").is_empty():
		return
	var best := ""
	for kind in masters.kinds():
		if best == "" or masters.team(kind).size() < masters.team(best).size():
			best = kind
	if best != "":
		masters.choose(best)

## The cheapest next level of any kind of machine, one at a time, and never before what the player has in line.
func _upgrade() -> void:
	var town = sim.settlement
	if not town.raises.is_empty() or not town.plans.is_empty() or town.sites.any(func(s): return s.get("upgrade", false)):
		return
	var ways: Array = []
	var seen := {}
	for i in town.buildings.size():
		var b: Dictionary = town.buildings[i]
		var kind: String = b["kind"]
		if seen.has(kind) or not town.spec(kind).has("station") or town.level_ahead(i) >= town.max_level(kind):
			continue
		seen[kind] = true
		var cost: Dictionary = town.price(kind, b["anchor"], int(b.get("level", 1)) + 1)
		if spare(cost):
			ways.append([sim.skills.worth(cost), kind, b["anchor"]])
	ways.sort()
	var said: String = town.last_result
	for way in ways.slice(0, 3):
		if town.place_upgrade_site(way[2]):
			sim.sync_sites()
			var id: String = town.sites.back()["id"]
			sim.emit_event({"type": "plan_started", "id": id, "kind": way[1]})
			break
	town.last_result = said

func view() -> Dictionary:
	return {"on": on.duplicate(), "leave": leave}

func snapshot() -> Dictionary:
	return {"on": NAMES.filter(func(name): return on.has(name)), "leave": leave} if not on.is_empty() or leave != 20 else {}

static func valid_data(record: Variant) -> bool:
	if not record is Dictionary or record.is_empty():
		return record is Dictionary
	return record.get("on") is Array and record["on"].all(func(name): return name is String and NAMES.has(name)) and record.get("leave") is int and LEAVES.has(record["leave"])

func restore(record: Dictionary) -> void:
	on = {}
	for name in record.get("on", []):
		on[name] = true
	leave = int(record.get("leave", 20))
