extends RefCounted
## Owner, 2026-12-22: "I want hauling to be input only, output is auto deposited". What a machine makes and
## what a Camp's Gatherers bring in is in the town's storage at once; nobody carries it. Haulers only
## bring goods to where they are used (machines, building sites, homes, lamps).
## The storage rules stay: the stock limits and the room kept for what the town saves up for. What does not fit
## waits in the machine.
## Every unit leaves one place and enters one other in the same call, so goods are always conserved.
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
## A blocked load asks again this often (ticks); a finished batch is stored at once.
const RETRY_TICKS := 10

## Store what waits in one machine. Returns the units moved.
static func bank_station(sim, station) -> int:
	if station.output_total() <= 0:
		return 0
	var board = sim.job_board
	var moved := 0
	var processed := -1
	for good in station.output:
		var name := str(good)
		# A person sent before this rule (an older save) may still be coming for part of it.
		var waiting: int = int(station.output[good]) - board.in_transit_from(name, "station", station.id)
		if waiting <= 0:
			continue
		var stored := 0
		if name == "ammo":
			# The hero at the bench fills up first; the rest goes to the HQ locker.
			if station.within_reach(sim.hero.position):
				stored = sim.strategy.add_ammo(waiting)
			var rest := mini(waiting - stored, maxi(0, sim.strategy.locker_capacity() - sim.strategy.ammo_locker - board.in_transit_to(name, "locker", Ledger.HQ_ID)))
			sim.strategy.ammo_locker += rest
			stored += rest
			station.take_output(name, stored)
		elif name.begins_with("backpack_") or name.begins_with("hero_pack_"):
			stored = station.take_output(name, waiting)
			sim.strategy.add_gear(name, stored)
		else:
			var allowed := mini(waiting, board.machine_room(station, name))
			if not board.RAW.has(name):
				if processed < 0:
					processed = maxi(0, board.processed_room(board.pending_need()))
				allowed = mini(allowed, processed)
			if allowed > 0:
				stored = sim.inventory.receive_worker(name, allowed, Hubs.pickup(sim, station.point))
				station.take_output(name, stored)
			if not board.RAW.has(name):
				processed -= stored
		if stored > 0:
			moved += stored
			sim.emit_event({"type": "auto_stored", "id": station.id, "good": name, "amount": stored})
	return moved

## A machine whose wall touches a store takes what it needs from storage itself (owner, 2026-12-24: "putting
## storage spaces matter"): nobody has to carry it. Only what a Hauler could take.
static func feed_station(sim, station) -> int:
	if station.recipe_in.is_empty() or station.paused:
		return 0
	var moved := 0
	var stores := []
	for good in station.recipe_in:
		var room: int = station.input_room_for(good)
		if room <= 0 or sim.inventory.available(good) <= 0:
			continue
		if stores.is_empty():
			stores = touching(sim, station.anchor)
			if stores.is_empty():
				return 0
		var board = sim.job_board
		if station.line_of != "" and board.limit_reached(station):
			return moved
		var saving: Dictionary = board.pending_need().duplicate()
		for wanted in sim.village_orders.wanted_goods():
			saving[wanted] = int(saving.get(wanted, 0)) + sim.village_orders.missing(wanted)
		room = mini(room, board.saved_draw(station, good, saving))
		if board.orders.has(board._product_of(station)):
			room = mini(room, board.input_for_limit(station, good))
		var part := mini(room, sim.inventory.available(good) - board.being_fetched(good))
		if part > 0:
			var got: int = sim.inventory.take_from_holder(stores[0], good, part)
			station.accept_input(good, got)
			moved += got
	return moved

## The stores (Depots, Warehouses) a building stands wall to wall with. Kept until something is built or removed.
## The town is looked through once after that, not once for each machine.
static var _touch: Dictionary = {}
static var _touch_of := [0, -1]
static var _others := {} # anchor -> cells of what is no store
static var _store_at := {} # cell -> number of the store on it, in the order they were built
static var _store_ids: Array = []
static func touching(sim, anchor: Vector2i) -> Array:
	var town = sim.settlement
	var now := [town.get_instance_id(), town.revision]
	if now != _touch_of:
		_touch_of = now
		_touch.clear()
		_others = {}
		_store_at = {}
		_store_ids = []
		for b in town.buildings:
			var id: String = town.holder_id(b["kind"], b["anchor"])
			if not Hubs.is_hub(id):
				if not _others.has(b["anchor"]):
					_others[b["anchor"]] = b["cells"]
			elif sim.inventory.has_holder(id):
				for c in b["cells"]:
					_store_at[c] = _store_ids.size()
				_store_ids.append(id)
	if not _touch.has(anchor):
		var numbers: Array = []
		for c in _others.get(anchor, []):
			for way in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var number: int = _store_at.get(c + way, -1)
				if number >= 0 and not numbers.has(number):
					numbers.append(number)
		numbers.sort()
		_touch[anchor] = numbers.map(func(number): return _store_ids[number])
	return _touch[anchor]

## One in ten machines asks in each step, so they never ask all at once.
static func tick(sim) -> void:
	var turn := int(sim.clock.ticks) % RETRY_TICKS
	var ids: Array = sim.station_ids()
	for i in range(turn, ids.size(), RETRY_TICKS):
		bank_station(sim, sim.stations[ids[i]])
		feed_station(sim, sim.stations[ids[i]])
