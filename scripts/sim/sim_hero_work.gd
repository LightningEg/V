extends RefCounted
## Hero gather/deposit/recovery on the sim tick. Pure model: results are returned
## as events (hero_gathered, hero_deposited) for views to turn into sound, text
## and effects. Uses the same shared ledger as workers.
const Rules = preload("res://scripts/core/slice_rules.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
var gather_elapsed := 0.0
var gather_ids: Array = []

func reset() -> void:
	gather_elapsed = 0.0
	gather_ids = []

func selected(sim) -> Array:
	var gather: Dictionary = sim.config["gather"]
	# Phase 3: only nodes that still hold something (stumps and picked bushes are skipped).
	var live: Array = sim.resource_nodes.filter(func(node): return sim.fields.units_of(str(node["id"])) > 0)
	return Rules.nearby(sim.hero.position, live, float(gather["radius"]), int(gather["max_targets"]))

func gather_blocked(sim) -> bool:
	return sim.combat_active or sim.risk.is_active() or sim.in_safe_zone() or sim.settlement.at_depot(sim.hero.position) or Layout.inside_arena(sim.hero.position) or not sim.hero.route.is_empty()

func gather_once(sim) -> int:
	if gather_blocked(sim):
		return 0
	var gather: Dictionary = sim.config["gather"]
	var targets := selected(sim)
	var previous: Dictionary = sim.inventory.cargo_snapshot()
	var gained: int = sim.inventory.gather(targets, int(gather["units_per_target"]), int(gather["max_targets"]))
	if gained > 0:
		var hit: Array = []
		var remaining := gained
		for target in targets:
			if remaining <= 0:
				break
			hit.append(target["id"])
			remaining -= int(gather["units_per_target"])
		var current: Dictionary = sim.inventory.cargo_snapshot()
		var changes := {}
		for kind in current:
			var added := int(current[kind]) - int(previous[kind])
			if added > 0:
				changes[kind] = added
		# Each hit node gives exactly the unit the backpack received.
		for id in hit:
			sim.fields.take_node(str(id), int(gather["units_per_target"]))
		sim.emit_event({"type": "hero_gathered", "targets": hit, "changes": changes})
	return gained

func deposit_and_recover(sim) -> int:
	var safe: bool = sim.in_safe_zone()
	var at_depot: bool = sim.settlement.at_depot(sim.hero.position)
	if (not safe and not at_depot) or sim.combat_active:
		return 0
	# Physical drop-off: the HQ pad feeds the HQ, a depot entry feeds that depot.
	var holder: String = sim.inventory.HQ_ID if safe else sim.settlement.holder_id_at(sim.hero.position)
	var previous: int = sim.hero.hp
	_trim_fetch(sim)
	var amount: int = sim.inventory.deposit(holder, sim.hero_fetch)
	if safe:
		sim.hero.hp = sim.hero.max_hp
	var full: bool = amount <= 0 and sim.inventory.cargo_total() > 0 and sim.inventory.holder_free(holder) == 0
	if amount > 0 or sim.hero.hp > previous or full:
		sim.emit_event({"type": "hero_deposited", "amount": amount, "healed": sim.hero.hp - previous, "full": full, "holder": holder})
	return amount

## Fetched units can never exceed what the backpack holds (a station or site may have taken some).
static func _trim_fetch(sim) -> void:
	var held: Dictionary = sim.inventory.cargo_snapshot()
	for good in sim.hero_fetch.keys():
		sim.hero_fetch[good] = mini(int(sim.hero_fetch[good]), int(held.get(good, 0)))
		if int(sim.hero_fetch[good]) <= 0:
			sim.hero_fetch.erase(good)

## What stations are short of, in goods storage has (good -> units), most short first. Used by the
## hero's "take for stations" at storage (Phase 3): the hero then carries them on foot.
static func station_shortfall(sim) -> Dictionary:
	var want := {}
	for sid in sim.station_ids():
		var station = sim.stations[sid]
		for good in station.recipe_in:
			var room: int = station.input_room_for(good) - sim.job_board.in_transit_to(good, "station", sid)
			if room > 0:
				want[good] = int(want.get(good, 0)) + room
	return want

## At HQ or a depot: take station inputs out of this holder into the backpack (never below the
## protected reserve, never past backpack room). Atomic per good; nothing is created.
static func fetch_for_stations(sim) -> Dictionary:
	var holder := ""
	if sim.in_safe_zone():
		holder = sim.inventory.HQ_ID
	elif sim.settlement.at_depot(sim.hero.position):
		holder = sim.settlement.holder_id_at(sim.hero.position)
	if holder == "" or sim.combat_active:
		return {"ok": false, "reason": "Stand at HQ or a warehouse to take goods for stations."}
	var want := station_shortfall(sim)
	var already: Dictionary = sim.hero_fetch
	var taken := {}
	for good in want:
		var room: int = sim.inventory.cargo_capacity - sim.inventory.cargo_total()
		var need: int = int(want[good]) - int(already.get(good, 0))
		var amount := mini(room, need)
		if amount <= 0:
			continue
		var got: int = sim.inventory.take_from_holder(holder, good, amount)
		if got <= 0:
			continue
		if not sim.inventory.accept_cargo({good: got}):
			sim.inventory.receive_worker(good, got, holder)
			continue
		sim.hero_fetch[good] = int(sim.hero_fetch.get(good, 0)) + got
		taken[good] = got
	if taken.is_empty():
		return {"ok": false, "reason": "No station is short of anything this storage has (or your backpack is full)."}
	var parts: PackedStringArray = []
	for good in taken:
		parts.append("%d %s" % [int(taken[good]), good])
	return {"ok": true, "reason": "Took %s for your stations. Walk to a station to hand it over." % ", ".join(parts), "taken": taken}

## Standing at a station: deliver carried inputs into it and collect finished goods.
func serve_stations(sim) -> void:
	if sim.combat_active:
		return
	for sid in sim.site_ids():
		var site = sim.sites[sid]
		if site.within_reach(sim.hero.position):
			for good in site.needs:
				var carried_here: int = sim.inventory.cargo_snapshot().get(good, 0)
				var wanted: int = mini(carried_here, site.missing(good))
				if wanted > 0:
					# The hero's own cargo counts against the site's reservation: release that much.
					var accepted: int = site.accept(good, wanted)
					sim.inventory.remove_cargo(good, accepted)
					if accepted > 0:
						sim.inventory.release_partial(site.id, good, accepted)
						sim.emit_event({"type": "site_fed", "id": sid, "good": good, "amount": accepted})
	# Standing at a house door: hand over carried household supplies.
	for hid in sim.housing.house_ids():
		var home: Dictionary = sim.housing.building_of(hid)
		if Vector3(sim.hero.position.x - home["access"].x, 0.0, sim.hero.position.z - home["access"].z).length() > 1.6:
			continue
		for good in sim.housing.wanted_goods(home):
			var held: int = sim.inventory.cargo_snapshot().get(good, 0)
			if held > 0:
				var given: int = sim.housing.accept(hid, good, held)
				sim.inventory.remove_cargo(good, given)
				if given > 0:
					sim.emit_event({"type": "house_fed", "id": hid, "good": good, "amount": given})
	for id in sim.station_ids():
		var station = sim.stations[id]
		if not station.within_reach(sim.hero.position):
			continue
		for good in station.recipe_in:
			var carried: int = sim.inventory.cargo_snapshot().get(good, 0)
			var room: int = station.input_room_for(good)
			if carried > 0 and room > 0:
				var accepted: int = station.accept_input(good, mini(carried, room))
				sim.inventory.remove_cargo(good, accepted)
				if sim.hero_fetch.has(good):
					sim.hero_fetch[good] = maxi(0, int(sim.hero_fetch[good]) - accepted)
				if accepted > 0:
					sim.emit_event({"type": "station_fed", "id": id, "good": good, "amount": accepted})
		for good in station.output:
			var waiting: int = int(station.output[good])
			if waiting <= 0:
				continue
			if good == "ammo":
				var taken: int = sim.strategy.add_ammo(waiting)
				station.take_output("ammo", taken)
				if taken > 0:
					sim.emit_event({"type": "ammo_collected", "id": id, "amount": taken})
				continue
			if good.begins_with("backpack_") or good.begins_with("hero_pack_"):
				sim.strategy.add_gear(good, waiting)
				station.take_output(good, waiting)
				sim.emit_event({"type": "station_collected", "id": id, "good": good, "amount": waiting})
				continue
			# Other finished goods go into the backpack (what fits), to be carried to storage.
			var fits: int = mini(waiting, sim.inventory.cargo_capacity - sim.inventory.cargo_total())
			if fits > 0 and sim.inventory.accept_cargo({good: fits}):
				station.take_output(good, fits)
				sim.emit_event({"type": "station_collected", "id": id, "good": good, "amount": fits})

## One tick of the hero's passive work. Mirrors the v0.20 frame order: deposit
## when on a pad, then (outside risk and combat) auto-gather while stationary.
func tick(sim, delta: float) -> void:
	if sim.in_safe_zone() or sim.settlement.at_depot(sim.hero.position):
		deposit_and_recover(sim)
	serve_stations(sim)
	if sim.risk.is_active() or sim.combat_active:
		return
	update_gather(sim, delta)

func update_gather(sim, delta: float) -> void:
	var targets := selected(sim)
	var ids: Array = []
	for target in targets:
		ids.append(target["id"])
	if ids != gather_ids:
		gather_elapsed = 0.0
		gather_ids = ids
	var guided: bool = not sim.hero.route.is_empty()
	if guided or sim.in_safe_zone() or sim.settlement.at_depot(sim.hero.position) or Layout.inside_arena(sim.hero.position):
		gather_elapsed = 0.0
		return
	if sim.inventory.cargo_total() >= sim.inventory.cargo_capacity or targets.is_empty():
		gather_elapsed = 0.0
		return
	var horizontal := Vector2(sim.hero.velocity.x, sim.hero.velocity.z).length()
	if sim.hero.direction.length_squared() > 0.001 or horizontal > float(sim.config["gather"]["stationary_speed"]):
		gather_elapsed = 0.0
		return
	var interval: float = sim.strategy.gather_interval()
	gather_elapsed += delta
	if gather_elapsed >= interval:
		gather_elapsed -= interval
		gather_once(sim)
