extends RefCounted
## Owner, 2026-12-22: "I want hauling to be input only, output is auto deposited". What a machine makes and
## what a Camp's Gatherers bring in goes straight into the town's storage; nobody carries it. Haulers only
## bring goods to where they are used (machines, building sites, homes, lamps).
## The storage rules stay: the nearest store that accepts the good and has room, the stock limits ("Keep"),
## and the room kept for what the town saves up for. What does not fit waits in the machine or the Camp.
## Every unit leaves one place and enters one other in the same call, so goods are always conserved.
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
## A blocked load asks again this often (ticks); a finished batch is stored at once.
const RETRY_TICKS := 10
const CAMP_GOODS := ["wood", "scrap", "food"]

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
			while allowed > 0:
				var target: String = board.output_holder(station, name)
				if target == "":
					break
				var part := mini(allowed, sim.inventory.holder_free(target) - board.in_transit_to(name, "holder", target))
				if part <= 0:
					break
				part = sim.inventory.receive_worker(name, part, target)
				if part <= 0:
					break
				station.take_output(name, part)
				stored += part
				allowed -= part
			if not board.RAW.has(name):
				processed -= stored
		if stored > 0:
			moved += stored
			sim.emit_event({"type": "auto_stored", "id": station.id, "good": name, "amount": stored})
	return moved

## Store what lies in one Camp. A move between two stores: reserved and promised goods stay counted.
static func bank_camp(sim, camp_id: String) -> int:
	var ledger = sim.inventory
	if not ledger.has_holder(camp_id):
		return 0
	var moved := 0
	for good in CAMP_GOODS:
		var waiting: int = int(ledger.holder_stock(camp_id).get(good, 0)) - sim.job_board.in_transit_from(good, "holder", camp_id)
		if waiting <= 0:
			continue
		for target in Hubs.pickup_order(sim, sim.job_board.holder_point(camp_id)):
			if waiting <= 0:
				break
			if not Hubs.is_hub(str(target)) or not ledger.accepts(target, good):
				continue
			var part := mini(waiting, Hubs.drop_room(sim, str(target), good))
			if part <= 0:
				continue
			var split: Dictionary = ledger.move_out(camp_id, good, part)
			var out := int(split["moved"])
			var stored: int = ledger.receive_worker(good, out, str(target))
			if stored < out:
				ledger.receive_worker(good, out - stored, camp_id)
			ledger.settle_move(good, int(split["protected"]))
			waiting -= stored
			moved += stored
			if stored > 0:
				sim.emit_event({"type": "auto_stored", "id": camp_id, "good": good, "amount": stored})
	return moved

## A machine whose wall touches a store takes what it needs from that store itself (owner, 2026-12-24: "putting
## storage spaces matter"): nobody has to carry it. Only what lies in that store, and only what a Hauler could take.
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
		for store in stores:
			var part := mini(room, sim.inventory.held(store, good) - board.in_transit_from(good, "holder", store))
			if part <= 0:
				continue
			var got: int = sim.inventory.take_from_holder(store, good, part)
			station.accept_input(good, got)
			room -= got
			moved += got
	return moved

## The stores (Depots, Warehouses) a building stands wall to wall with. Kept until something is built or removed.
static var _touch: Dictionary = {}
static var _touch_of := [0, -1]
static func touching(sim, anchor: Vector2i) -> Array:
	var town = sim.settlement
	var now := [town.get_instance_id(), town.revision]
	if now != _touch_of:
		_touch_of = now
		_touch.clear()
	if not _touch.has(anchor):
		var out: Array = []
		var here: Array = town.buildings.filter(func(b): return b["anchor"] == anchor and not Hubs.is_hub(town.holder_id(b["kind"], b["anchor"])))
		if not here.is_empty():
			for b in town.buildings:
				var id: String = town.holder_id(b["kind"], b["anchor"])
				if Hubs.is_hub(id) and sim.inventory.has_holder(id) and here[0]["cells"].any(func(c): return b["cells"].any(func(d): return absi(c.x - d.x) + absi(c.y - d.y) == 1)):
					out.append(id)
		_touch[anchor] = out
	return _touch[anchor]

## One in ten machines and Camps asks in each step, so they never ask all at once.
static func tick(sim) -> void:
	var turn := int(sim.clock.ticks) % RETRY_TICKS
	var ids: Array = sim.station_ids()
	for i in range(turn, ids.size(), RETRY_TICKS):
		bank_station(sim, sim.stations[ids[i]])
		feed_station(sim, sim.stations[ids[i]])
	var camps: Array = sim.job_board.camps().keys()
	for i in range(turn, camps.size(), RETRY_TICKS):
		bank_camp(sim, camps[i])
