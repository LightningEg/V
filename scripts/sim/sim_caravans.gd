extends RefCounted
## Walk-up barter caravans (Phase 2 M6, GDD 5.6, 22.3). A caravan arrives on the road every
## `arrive_every_days` days (sooner when fighters patrol the road: Phase 3 sets `patrolled`),
## stays `stay_days` days and leaves. Its 3-5 offers are finite, one-directional barter
## validated at load (value received <= 85% of value given), so no buy -> sell loop makes
## goods. Trading needs the hero standing at the wagon (physical participation); the player
## pays from the backpack first, then the HQ stock. Nothing is ever a wait: a caravan is world
## rhythm, never a lock on progress.
const Content = preload("res://scripts/core/content.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
## Where the wagon stops, on the road south of the settlement.
const WAGON_POINT := Vector3(0.0, 0.0, 15.0)
const REACH := 2.4
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var data: Dictionary = {}
var present := false
var caravan_id := ""
var arrived_day := -1
var leaves_day := -1
var visits := 0
## Phase 3 hook: fighters patrolling the road shorten the interval (4 days instead of 6).
var patrolled := false
## offer id -> units left
var stock: Dictionary = {}
var trades_made := 0

func configure(world) -> void:
	_world_ref = weakref(world)
	data = world.config["content"]["caravans"]

func interval() -> int:
	return int(data["arrive_every_days_patrolled"] if patrolled else data["arrive_every_days"])

func caravan_def(id: String) -> Dictionary:
	for c in data["caravans"]:
		if c["id"] == id:
			return c
	return {}

func offer_def(id: String) -> Dictionary:
	for o in caravan_def(caravan_id).get("offers", []):
		if o["id"] == id:
			return o
	return {}

func offers() -> Array:
	return caravan_def(caravan_id).get("offers", []) if present else []

## Daily schedule: arrive on days that are multiples of the interval, leave after the stay.
func on_day(day: int) -> void:
	if present and day >= leaves_day:
		present = false
		stock = {}
		sim.emit_event({"type": "caravan_left", "id": caravan_id})
	if not present and day > 0 and day % interval() == 0:
		var all: Array = data["caravans"]
		caravan_id = str(all[visits % all.size()]["id"])
		visits += 1
		present = true
		arrived_day = day
		leaves_day = day + int(data["stay_days"])
		stock = {}
		for o in caravan_def(caravan_id)["offers"]:
			stock[o["id"]] = int(o["stock"])
		sim.emit_event({"type": "caravan_arrived", "id": caravan_id})

func days_left(day: int) -> int:
	return maxi(0, leaves_day - day) if present else 0

func days_until_next(day: int) -> int:
	if present:
		return maxi(0, leaves_day - day)
	var every := interval()
	return every - (day % every) if day % every != 0 else 0

func at_wagon() -> bool:
	return present and not sim.combat_active and Rules.planar_delta(sim.hero.position, WAGON_POINT).length() <= REACH

## Why a trade cannot happen right now ("" when it can).
func blocked_reason(offer_id: String, times: int) -> String:
	if not present:
		return "No caravan is here."
	var offer := offer_def(offer_id)
	if offer.is_empty() or int(stock.get(offer_id, 0)) < 1:
		return "That offer is gone."
	if times < 1 or times > int(stock.get(offer_id, 0)):
		return "Not that many left."
	if not at_wagon():
		return "Walk up to the wagon to trade."
	# Specials must be possible before anything is paid.
	for key in offer["get"]:
		var parts := str(key).split(":")
		if parts.size() == 2:
			match parts[0]:
				"blueprint":
					if sim.settlement.blueprints.has(parts[1]):
						return "You already own that blueprint."
				"survivor":
					if sim.faction.living_count() + times > sim.faction.max_recruits:
						return "No room for another survivor."
	# Payment: backpack first, then HQ stock (never below the protected reserve).
	var cargo: Dictionary = sim.inventory.cargo_snapshot()
	for good in offer["give"]:
		var need := int(offer["give"][good]) * times
		if int(cargo.get(good, 0)) + sim.inventory.available(good) < need:
			return "Not enough %s." % str(good).replace("_", " ")
	return ""

## Execute a trade atomically. The goods leave the backpack and HQ stock and the reward is
## stored, or nothing changes at all.
func trade(offer_id: String, times: int = 1) -> Dictionary:
	var problem := blocked_reason(offer_id, times)
	if not problem.is_empty():
		return {"ok": false, "reason": problem}
	var offer := offer_def(offer_id)
	var cargo: Dictionary = sim.inventory.cargo_snapshot()
	var from_cargo := {}
	var from_stock := {}
	for good in offer["give"]:
		var need := int(offer["give"][good]) * times
		var in_pack := mini(int(cargo.get(good, 0)), need)
		from_cargo[good] = in_pack
		from_stock[good] = need - in_pack
	var rewards := {}
	var specials: Array = []
	for key in offer["get"]:
		var qty := int(offer["get"][key]) * times
		if Content.good_ids(sim.config["content"]).has(key):
			if sim.inventory.KINDS.has(key):
				rewards[key] = qty
			else:
				specials.append(["gear", str(key), qty])
		else:
			var parts := str(key).split(":")
			specials.append([parts[0], parts[1], qty])
	var spend := {}
	for good in from_stock:
		if int(from_stock[good]) > 0:
			spend[good] = int(from_stock[good])
	if not sim.inventory.transact(spend, rewards):
		return {"ok": false, "reason": "Not enough storage room for the goods."}
	for good in from_cargo:
		if int(from_cargo[good]) > 0:
			sim.inventory.remove_cargo(good, int(from_cargo[good]))
	for special in specials:
		_apply_special(special[0], special[1], special[2])
	stock[offer_id] = int(stock[offer_id]) - times
	trades_made += times
	sim.emit_event({"type": "trade", "offer": offer_id, "times": times})
	return {"ok": true, "reason": "Traded."}

func _apply_special(kind: String, what: String, qty: int) -> void:
	match kind:
		"blueprint":
			sim.settlement.grant_blueprint(what)
		"backpack":
			# "npc_12" -> the crafted 12-slot NPC backpack in the HQ gear store.
			sim.strategy.add_gear("backpack_%s" % what.trim_prefix("npc_"), qty)
		"gear":
			sim.strategy.add_gear(what, qty)
		"survivor":
			for i in range(qty):
				var id: int = sim.faction.arrive()
				if id >= 0:
					var worker = sim.admit_worker(id)
					if what != "any":
						worker.survivor_trait = what
						sim.housing.apply_traits(worker)
					worker.position = sim.housing.ROAD_ENTRY
					worker._start_role()
					sim.housing.refresh()
					sim.emit_event({"type": "wanderer_arrived", "id": id, "house": ""})

# --- save --------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"present": present, "id": caravan_id, "arrived": arrived_day, "leaves": leaves_day, "visits": visits, "stock": stock.duplicate(), "trades": trades_made, "patrolled": patrolled}

func valid_data(record: Variant) -> bool:
	if not record is Dictionary or not record.get("present") is bool or not record.get("patrolled") is bool:
		return false
	for key in ["arrived", "leaves", "visits", "trades"]:
		if not record.get(key) is int or int(record[key]) < -1 or int(record[key]) > 1000000000:
			return false
	if not record.get("stock") is Dictionary or not record.get("id") is String:
		return false
	if record["present"]:
		var def := caravan_def(record["id"])
		if def.is_empty() or int(record["leaves"]) <= int(record["arrived"]):
			return false
		for o in def["offers"]:
			var left: Variant = record["stock"].get(o["id"])
			if not left is int or int(left) < 0 or int(left) > int(o["stock"]):
				return false
		if record["stock"].size() != def["offers"].size():
			return false
	elif not record["stock"].is_empty():
		return false
	return true

func restore(record: Dictionary) -> bool:
	if not valid_data(record):
		return false
	present = record["present"]
	caravan_id = record["id"]
	arrived_day = int(record["arrived"])
	leaves_day = int(record["leaves"])
	visits = int(record["visits"])
	stock = record["stock"].duplicate()
	trades_made = int(record["trades"])
	patrolled = record["patrolled"]
	return true
