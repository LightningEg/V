extends RefCounted
## CHORES (owner, 2026-12-28: "smarter ... automations", "give me the tools, do not pick for me"). Small jobs the player does
## over and over, each with a switch of its own; all are off until switched on. They do what the buttons do, at the same
## price, and only with goods the town has to spare: what the player keeps safe, what the plans in line wait for and
## `leave` of everything stays in the store. Nothing is ever paid in coins.
const NAMES := ["repair", "arm", "upgrade", "engineers", "fuel", "parts", "settle", "raise", "ahead", "trips", "grow", "walls"]
## These cost nothing, or only what is spare, and are on from the start (owner, 2026-12-28: "remember i dont know how to
## use them"): each can be switched off. Never in land 0.
const FROM_START := ["fuel", "parts", "settle", "raise", "ahead"]
const ON_WALL := preload("res://scripts/systems/settlement.gd").ON_WALL
const LEAVES := [0, 10, 20, 50, 100, 200]
## Up to how many people the town grows by itself (sim_grow.gd).
const MOSTS := [20, 40, 60, 80, 100, 150]
const MOST := 60
## The towers a side of walls comes with when nothing else was picked (sim_walls.gd).
const TOWER := "guard_tower"
const EVERY := 50
const WORN := 0.6 # repaired once this much or less is left: a new thing is not patched for every scratch
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var on := {}
var leave := 20
var most := MOST
## The kind of tower picked last for a side of walls ("" = none): new land gets the same ("walls").
var tower := TOWER
## Good -> how much of it the town wants in store for what happens by itself next (sim_job_board.stop_at). Without it the
## things below waited for goods the town never kept that many of. At most this share of all storage for each good.
var wish := {}
const WISH_MOST := 0.125
## The list of skills is what the player asked for: up to this share.
const LIST_MOST := 0.3
## Goods people live on: of these the usual rest stays also when the list buys; of others only what is kept safe.
const NEEDED := ["food", "water", "medicine", "fuel"]

func configure(world) -> void:
	_world_ref = weakref(world)
	restore({})

## Is this switched on, and does it count here?
func does(name: String) -> bool:
	return on.has(name) and (not FROM_START.has(name) or sim.settlement.land.number != 0)

func set_on(name: String, value: bool) -> bool:
	if not NAMES.has(name):
		return false
	if value:
		on[name] = true
	else:
		on.erase(name)
		if name == "grow":
			sim.grow.rest()
	return true

func set_leave(n: int) -> bool:
	if not LEAVES.has(n):
		return false
	leave = n
	return true

func set_most(n: int) -> bool:
	if not MOSTS.has(n):
		return false
	most = n
	return true

## Does the store have this without touching what stays? Also asked for what Engineers improve (sim_masters.gd).
## `for_skill`: the first skill of the player's list, what everything else here leaves alone.
func spare(cost: Dictionary, for_skill := false) -> bool:
	return short_of(cost, for_skill).is_empty()

## Good -> how many of a price are not to spare yet.
func short_of(cost: Dictionary, for_skill := true) -> Dictionary:
	var out := {}
	if cost.is_empty():
		return out
	var need: Dictionary = sim.job_board.pending_need()
	var saved: Dictionary = {} if for_skill else sim.skills.saves_for()
	for good in cost:
		var stays: int = maxi(0 if for_skill and not good in NEEDED else leave, sim.job_board.safe_of(good)) + int(need.get(good, 0)) + int(saved.get(good, 0))
		var short: int = int(cost[good]) + stays - sim.inventory.available(good)
		if short > 0:
			out[good] = short
	return out

func _wishes() -> void:
	wish = {}
	if sim.settlement.land.number == 0:
		return
	_want(sim.skills.saves_for(), LIST_MOST)
	if on.has("grow"):
		_want(sim.grow.wants)
	if does("raise"):
		_want(sim.out.wants())
	for kind in sim.masters.waits():
		_want(sim.masters.next_cost(kind))
	if does("fuel") and not sim.heat.machines().is_empty():
		# Fuel is made of wood: a town short of wood has better use for it.
		var hot: int = sim.heat.keeps() + sim.heat.machines().size()
		if spare({"wood": hot}):
			_want({"fuel": hot})

func _want(cost: Dictionary, share := WISH_MOST) -> void:
	for good in cost:
		var many: int = maxi(leave, sim.job_board.safe_of(good)) + int(cost[good])
		wish[good] = maxi(int(wish.get(good, 0)), mini(many, int(sim.inventory.storage_capacity * share)))

func step() -> void:
	if sim.clock.ticks % EVERY == 24:
		_wishes()
	if sim.clock.ticks % EVERY != 25:
		return
	sim.skills.buy_next()
	if on.is_empty():
		return
	if on.has("repair"):
		_repair()
	if on.has("arm"):
		if not sim.gear.arm_plan().is_empty():
			sim.gear.arm_best()
	if on.has("engineers"):
		_place_engineer()
	if does("parts") and not sim.trips.parts.is_empty():
		sim.trips.tidy_parts()
	if does("trips"):
		_send_trip()
	if on.has("upgrade") and sim.clock.ticks % (EVERY * 2) == 25:
		_upgrade()
	if on.has("grow"):
		sim.grow.look()

## The one that matters most first (sim_gear.damaged: yours, the Guards', the rest); one at each look.
func _repair() -> void:
	for id in sim.gear.damaged():
		if sim.gear.left(id) <= WORN and spare(sim.gear.repair_cost(id)):
			sim.gear.repair(id)
			return

## The Guards go on a trip by themselves: only one that is safe, at the deepest stage it is, with provisions to spare,
## and never while an attack is here. Off until switched on: whoever is away does not defend.
func _send_trip() -> void:
	var trips = sim.trips
	if trips.active() or sim.raids.here() or sim.combat_active:
		return
	var many := 0
	var best := []
	for id in trips._places:
		for stage in range(trips.open_stage(id), -1, -1):
			var crew: Array = trips.fill(id, stage)
			many = crew.size()
			var guess: Dictionary = trips._judge(id, crew, stage)
			if guess["won"] and guess["hurt"] == 0 and trips.problem(id, many, stage) == "" and spare(trips.pack_of(id, stage)):
				if best.is_empty() or int(guess["points"]) > best[0]:
					best = [int(guess["points"]), id, stage, crew]
				break
	if not best.is_empty():
		trips.send(best[1], 0, best[2], {"engineer": true, "pioneer": true}, best[3])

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
		var both := cost.duplicate() # what the town saves up for a home is left alone; while that is built it is their turn
		for good in sim.grow.wants:
			both[good] = int(both.get(good, 0)) + int(sim.grow.wants[good])
		if spare(both):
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
	return {"on": on.duplicate(), "leave": leave, "most": most, "grow": sim.grow.says}

func snapshot() -> Dictionary:
	var out := {"on": NAMES.filter(func(name): return on.has(name) and not FROM_START.has(name)), "leave": leave}
	var off: Array = FROM_START.filter(func(name): return not on.has(name))
	if not off.is_empty():
		out["off"] = off
	if not wish.is_empty():
		out["wish"] = wish.duplicate()
	if most != MOST:
		out["most"] = most
	if tower != TOWER:
		out["tower"] = tower
	return out if out["on"] != [] or leave != 20 or most != MOST or tower != TOWER or not off.is_empty() or not wish.is_empty() else {}

static func valid_data(record: Variant) -> bool:
	if not record is Dictionary or record.is_empty():
		return record is Dictionary
	var off: Variant = record.get("off", [])
	if not off is Array or not off.all(func(name): return name is String and FROM_START.has(name)):
		return false
	var want: Variant = record.get("wish", {})
	if not want is Dictionary or not want.keys().all(func(good): return good is String and want[good] is int and want[good] >= 0 and want[good] <= 1000000):
		return false
	if not record.get("most", MOST) is int or not MOSTS.has(record.get("most", MOST)):
		return false
	if not record.get("tower", "") is String or not record.get("tower", "") in [""] + ON_WALL:
		return false
	return record.get("on") is Array and record["on"].all(func(name): return name is String and NAMES.has(name)) and record.get("leave") is int and LEAVES.has(record["leave"])

func restore(record: Dictionary) -> void:
	wish = record.get("wish", {}).duplicate()
	on = {}
	for name in FROM_START + record.get("on", []):
		on[name] = true
	for name in record.get("off", []):
		on.erase(name)
	leave = int(record.get("leave", 20))
	most = int(record.get("most", MOST))
	tower = str(record.get("tower", TOWER))
