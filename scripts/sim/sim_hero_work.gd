extends RefCounted
## Hero gather/recovery on the sim tick, and the Deposit command. Pure model: results are returned
## as events (hero_gathered, hero_deposited) for views to turn into sound, text
## and effects. Uses the same shared ledger as workers.
const Rules = preload("res://scripts/core/slice_rules.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
var gather_elapsed := 0.0
## Swing charge built up while no node is in reach (transient, not saved: like an animation timer).
var swing_charge := 0.0

func reset() -> void:
	gather_elapsed = 0.0
	swing_charge = 0.0

func selected(sim) -> Array:
	# Phase 3: only nodes that still hold something (stumps and picked bushes are skipped).
	var reach: float = sim.strategy.swing_reach()
	return Rules.nearby(sim.hero.position, sim.resource_nodes, reach, sim.resource_nodes.size(), sim.fields) if _grows_near(sim, reach) else []

## Does anything grow on the cells round him? Most of the day he stands where nothing does, and this is asked every step.
func _grows_near(sim, reach: float) -> bool:
	var town = sim.settlement
	var low: Vector2i = town.cell_at(sim.hero.position - Vector3(reach, 0, reach))
	var high: Vector2i = town.cell_at(sim.hero.position + Vector3(reach, 0, reach))
	if low == Vector2i(-1, -1) or high == Vector2i(-1, -1):
		return true # at the edge of the map: look at them all
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			if sim.fields.grown.has(Vector2i(x, y)):
				return true
	return false

func gather_blocked(sim) -> bool:
	return sim.combat_active or not sim.hero.route.is_empty()

func gather_once(sim) -> int:
	if gather_blocked(sim):
		return 0
	return _swing(sim, taking(sim))

func _swing(sim, targets: Array) -> int:
	if sim.strategy.swings() > 1 and sim.inventory.cargo_total() < sim.inventory.cargo_capacity:
		# The first swing cuts it, the next one takes it. A cut stays, also while he walks on.
		var fresh := targets.filter(func(t): return not sim.fields.cut.has(t["id"]))
		if not fresh.is_empty():
			for t in fresh:
				sim.fields.cut[t["id"]] = true
			sim.emit_event({"type": "hero_cut", "targets": fresh.map(func(t): return t["id"]), "kind": fresh[0]["kind"]})
			targets = targets.filter(func(t): return not fresh.has(t))
	return _harvest(sim, targets)

## What the next swing takes: the nearest one with its whole vein (Long arms: two of them).
func taking(sim, targets: Array = selected(sim)) -> Array:
	var out: Array = []
	var had := {}
	var swings: int = sim.strategy.swing_targets()
	if sim.strategy.swings() > 1: # what is cut already comes first
		targets = targets.filter(func(t): return sim.fields.cut.has(t["id"])) + targets.filter(func(t): return not sim.fields.cut.has(t["id"]))
	for target in targets:
		if had.has(target["id"]):
			continue
		if swings <= 0:
			break
		swings -= 1
		for id in sim.fields.vein_of(str(target["id"])):
			had[id] = true
			out.append({"id": id, "kind": sim.fields.nodes[id]["kind"], "position": sim.fields.nodes[id]["point"]})
	return out

func _harvest(sim, targets: Array) -> int:
	var gained := 0
	var hit: Array = []
	var changes := {}
	for target in targets:
		# All it holds at once; what the backpack has no room for stays where it is.
		var units: int = sim.inventory.gather([target], sim.fields.units_of(str(target["id"])), 1)
		if units <= 0:
			continue
		sim.fields.take_node(str(target["id"]), units)
		sim.land.gathered(sim, target["position"], units)
		hit.append(target["id"])
		changes[target["kind"]] = int(changes.get(target["kind"], 0)) + units
		gained += units
	if gained > 0:
		sim.emit_event({"type": "hero_gathered", "targets": hit, "changes": changes})
	return gained

## The HQ pad heals the hero automatically (owner, 2026-12-17). Cargo stays carried until the
## player taps Deposit (see deposit()).
func recover(sim) -> void:
	if not sim.in_safe_zone() or sim.combat_active:
		return
	var previous: int = sim.hero.hp
	sim.hero.hp = sim.hero.max_hp
	if sim.hero.hp > previous:
		sim.emit_event({"type": "hero_deposited", "amount": 0, "healed": sim.hero.hp - previous, "full": false, "holder": sim.inventory.HQ_ID})

## Units in the backpack a deposit may move (goods taken for stations stay carried). Read-only.
static func depositable(sim) -> int:
	var units := 0
	var held: Dictionary = sim.inventory.cargo_snapshot()
	for kind in held:
		units += maxi(0, int(held[kind]) - mini(int(sim.hero_fetch.get(kind, 0)), int(held[kind])))
	return units

## The nearest machine is the hero's only production target, including in overlapping work areas.
static func work_target(sim):
	var closest = null
	var best := INF
	for id in sim.station_ids():
		var station = sim.stations[id]
		if station.line_of != "": # the machine stands for all its lines
			continue
		if Layout.footprint_distance(sim.hero.position, station.footprint, station.point, station.reach) == INF:
			continue
		var distance := Layout.wall_distance(sim.hero.position, station.footprint, station.point)
		if distance < best:
			closest = station
			best = distance
	for id in sim.site_ids():
		var site = sim.sites[id]
		if Layout.footprint_distance(sim.hero.position, site.footprint, site.point, site.reach) == INF:
			continue
		var distance := Layout.wall_distance(sim.hero.position, site.footprint, site.point)
		if distance < best:
			closest = site
			best = distance
	return closest

static func nearby_station(sim):
	var target = work_target(sim)
	return target if target != null and sim.stations.has(target.id) else null

static func free_cargo(sim, good: String) -> int:
	return maxi(0, int(sim.inventory.cargo_snapshot().get(good, 0)) - int(sim.hero_fetch.get(good, 0)))

static func is_stationary(sim) -> bool:
	var velocity: Vector3 = sim.hero.velocity
	return sim.hero.direction.length_squared() <= 0.001 and Vector2(velocity.x, velocity.z).length() <= float(sim.config["gather"]["stationary_speed"])

static func storage_in_reach(sim) -> String:
	return sim.inventory.HQ_ID if sim.in_safe_zone() else sim.settlement.hero_holder_at(sim.hero.position)

## The Deposit command: on the HQ pad or at a depot, carried goods go into that holder (what fits;
## the rest stays carried). Returns {ok, reason, amount}. One ledger transfer, no other state.
static func deposit(sim) -> Dictionary:
	var holder := storage_in_reach(sim)
	if holder.is_empty() or sim.combat_active:
		return {"ok": false, "amount": 0, "reason": "Stand on the HQ pad, or near a Drop point or Warehouse, to deposit."}
	if depositable(sim) <= 0:
		return {"ok": false, "amount": 0, "reason": "Nothing to deposit." if sim.inventory.cargo_total() == 0 else "You carry only goods for your stations."}
	_trim_fetch(sim)
	var amount: int = _put_back(sim, holder) + sim.inventory.deposit(holder, sim.hero_fetch)
	if amount <= 0:
		return {"ok": false, "amount": 0, "reason": "HQ storage is full; your cargo stays in the backpack." if holder == sim.inventory.HQ_ID else ("This Drop point is full; its cart makes room soon." if Hubs.is_drop_point(holder) else "This store is full; carry the rest to another one.")}
	var rest: int = depositable(sim)
	sim.emit_event({"type": "hero_deposited", "amount": amount, "healed": 0, "full": rest > 0, "holder": holder})
	return {"ok": true, "amount": amount, "holder": holder, "reason": ("Left %d here. The cart takes them to your store." if Hubs.is_drop_point(holder) else "Deposited %d unit(s).") % amount + ((" It is full until the cart is back; %d stay in your bag." if Hubs.is_drop_point(holder) else " Storage is full; %d stay in the backpack.") % rest if rest > 0 else "")}

## What was taken by choice goes back first and is no new delivery.
static func _put_back(sim, holder: String) -> int:
	_trim_picked(sim)
	var moved := 0
	for good in sim.hero_picked.keys():
		var amount: int = sim.inventory.receive_worker(good, sim.hero_picked[good], holder)
		sim.inventory.remove_cargo(good, amount)
		sim.hero_picked[good] -= amount
		moved += amount
	_trim_picked(sim)
	return moved

## Goods that were used, sold or handed over are no longer in the bag.
static func _trim_picked(sim) -> void:
	for good in sim.hero_picked.keys():
		sim.hero_picked[good] = mini(int(sim.hero_picked[good]), free_cargo(sim, good))
		if int(sim.hero_picked[good]) <= 0:
			sim.hero_picked.erase(good)

## What can be taken out of this store by choice: good -> units, 0 for goods that lie here but are kept back. Goods
## promised to a building site can still be taken for that site.
static func takeable(sim, holder: String) -> Dictionary:
	var goods := {}
	if holder.is_empty():
		return goods
	var stock: Dictionary = sim.inventory.holder_stock(holder)
	for good in stock:
		if int(stock[good]) > 0:
			var free: int = mini(int(stock[good]), sim.inventory.available(good))
			goods[good] = free if free > 0 else _sum_loads(site_loads(sim, holder, good))
	return goods

static func _sum_loads(loads: Array) -> int:
	return loads.reduce(func(sum, load): return sum + int(load["qty"]), 0)

## Take this good out of the store in reach, as much as asked for and as fits the bag. It is carried loose: it can be
## used, handed over, sold or stored again like anything that was gathered.
static func take(sim, good: String, amount: int) -> Dictionary:
	var holder := storage_in_reach(sim)
	var no := {"ok": false, "amount": 0, "reason": ""}
	if holder.is_empty() or sim.combat_active:
		no["reason"] = "Stand on the HQ pad or near a warehouse to take goods."
		return no
	if not sim.inventory.KINDS.has(good) or amount <= 0 or sim.inventory.held(holder, good) <= 0:
		no["reason"] = "None here"
		return no
	var room: int = sim.inventory.cargo_capacity - sim.inventory.cargo_total()
	if room <= 0:
		no["reason"] = "Bag full"
		return no
	var wanted := mini(room, amount)
	var got: int = sim.inventory.take_from_holder(holder, good, wanted)
	if got > 0:
		_trim_picked(sim)
		if not sim.inventory.accept_cargo({good: got}):
			sim.inventory.receive_worker(good, got, holder)
			no["reason"] = "Bag full"
			return no
		sim.hero_picked[good] = int(sim.hero_picked.get(good, 0)) + got
		return {"ok": true, "amount": got, "reason": "Took %d %s" % [got, good.replace("_", " ")]}
	var loads: Array = []
	for load in site_loads(sim, holder, good):
		load["qty"] = mini(int(load["qty"]), wanted)
		wanted -= int(load["qty"])
		if int(load["qty"]) > 0:
			loads.append(load)
	if loads.is_empty():
		no["reason"] = "Kept for building"
		return no
	var done := _take_for_sites(sim, holder, loads)
	return {"ok": done["ok"], "amount": int(done.get("taken", {}).get(good, 0)), "reason": done["reason"]}

## This reverses a fetch, so it must not credit fresh deposits or touch loose cargo.
static func return_supplies(sim) -> Dictionary:
	var holder := storage_in_reach(sim)
	if holder.is_empty() or sim.combat_active:
		return {"ok": false, "amount": 0, "reason": "Return to HQ or a Warehouse outside combat."}
	_trim_fetch(sim)
	if sim.hero_fetch.is_empty():
		return {"ok": false, "amount": 0, "reason": "No station supplies to return."}
	var moved := 0
	for good in sim.hero_fetch.keys():
		var amount: int = sim.inventory.receive_worker(good, sim.hero_fetch[good], holder)
		sim.inventory.remove_cargo(good, amount)
		sim.hero_fetch[good] -= amount
		if sim.hero_fetch[good] == 0:
			sim.hero_fetch.erase(good)
		moved += amount
	if sim.hero_fetch.is_empty():
		sim.hero_site = {}
	var reason := "Returned %d station supplies." % moved
	if not sim.hero_fetch.is_empty():
		reason += " No room here for the rest."
	return {"ok": moved > 0, "amount": moved, "reason": reason}

## Fetched units can never exceed what the backpack holds (a station or site may have taken some).
static func _trim_fetch(sim) -> void:
	var held: Dictionary = sim.inventory.cargo_snapshot()
	for good in sim.hero_fetch.keys():
		sim.hero_fetch[good] = mini(int(sim.hero_fetch[good]), int(held.get(good, 0)))
		if int(sim.hero_fetch[good]) <= 0:
			sim.hero_fetch.erase(good)
	for good in sim.hero_order.keys():
		sim.hero_order[good] = mini(int(sim.hero_order[good]), int(sim.hero_fetch.get(good, 0)))
		if int(sim.hero_order[good]) <= 0:
			sim.hero_order.erase(good)

## Units in the bag that were taken for a village order which still wants them.
static func for_orders(sim, good: String) -> int:
	return mini(int(sim.hero_order.get(good, 0)), mini(int(sim.hero_fetch.get(good, 0)), sim.village_orders.missing(good))) if sim.hero_order.has(good) else 0

## The remaining input space at stations, in units per good. Used by the
## hero's "take for stations" at storage (Phase 3): the hero then carries them on foot.
static func station_shortfall(sim) -> Dictionary:
	var want := {}
	for sid in sim.station_ids():
		var station = sim.stations[sid]
		if station.paused or station.line_of != "": # further lines take what people bring, not the hero's bag
			continue
		for good in station.recipe_in:
			var room: int = station.input_room_for(good) - sim.job_board.in_transit_to(good, "station", sid)
			if room > 0:
				want[good] = int(want.get(good, 0)) + room
	return want

## Goods in this store that are promised to a site and that nobody fetches yet, the nearest site first:
## [{site, good, qty}], as much as the bag holds. `only`: just this good.
static func site_loads(sim, holder: String, only: String = "") -> Array:
	var loads: Array = []
	var room: int = sim.inventory.cargo_capacity - sim.inventory.cargo_total()
	if holder.is_empty() or sim.combat_active or room <= 0 or sim.sites.is_empty():
		return loads
	var ids: Array = sim.site_ids()
	var far := func(id) -> float: return Rules.planar_delta(sim.hero.position, sim.sites[id].point).length()
	ids.sort_custom(func(a, b): return far.call(a) < far.call(b))
	var left := {}
	for id in ids:
		for good in sim.sites[id].needs:
			if only != "" and good != only:
				continue
			if not left.has(good):
				left[good] = sim.inventory.held(holder, good) - sim.job_board.in_transit_from(good, "holder", holder)
			var qty: int = mini(mini(room, int(left[good])), sim.job_board.site_open(id, good))
			if qty > 0:
				loads.append({"site": id, "good": good, "qty": qty})
				left[good] = int(left[good]) - qty
				room -= qty
	return loads

## Units of a good in the hero's bag on the way to this site. After a minute they no longer count, so a site never
## waits for somebody who went off with its goods.
const ERRAND_TICKS := 600
static func for_site(sim, id: String, good: String) -> int:
	if sim.clock.ticks >= sim.hero_site_until or not sim.hero_site.has(id):
		return 0
	return mini(int(sim.hero_site[id].get(good, 0)), fetched_cargo(sim, good))

## After loading: what a site was promised and nobody else has is what he was bringing it.
static func resume_errand(sim) -> void:
	sim.hero_site = {}
	sim.hero_site_until = sim.clock.ticks + ERRAND_TICKS
	var left: Dictionary = sim.hero_fetch.duplicate()
	for id in sim.site_ids():
		for good in sim.sites[id].needs:
			var his: int = mini(sim.site_gap(id, good), int(left.get(good, 0)))
			if his > 0:
				sim.hero_site.get_or_add(id, {})[good] = his
				left[good] = int(left[good]) - his

## Units in the bag that were fetched (for sites, machines or orders).
static func fetched_cargo(sim, good: String) -> int:
	return mini(int(sim.hero_fetch.get(good, 0)), int(sim.inventory.cargo_snapshot().get(good, 0)))

## The goods available for the next trip, from the holder the hero can actually access. Building sites come first.
static func fetchable_goods(sim, holder: String) -> Dictionary:
	var goods := {}
	var room: int = sim.inventory.cargo_capacity - sim.inventory.cargo_total()
	if holder.is_empty() or sim.combat_active or room <= 0:
		return goods
	for load in site_loads(sim, holder):
		goods[load["good"]] = int(goods.get(load["good"], 0)) + int(load["qty"])
	if not goods.is_empty():
		return goods
	var stock: Dictionary = sim.inventory.holder_stock(holder)
	var carried: Dictionary = sim.inventory.cargo_snapshot()
	var want := station_shortfall(sim)
	for good in want:
		var fetched := mini(int(sim.hero_fetch.get(good, 0)), int(carried.get(good, 0)))
		var need: int = int(want[good]) - fetched
		var available: int = mini(int(stock.get(good, 0)), sim.inventory.available(good))
		var amount := mini(room, mini(need, available))
		if amount > 0:
			goods[good] = amount
			room -= amount
	return goods

## Take what a site still misses, else station inputs, from the nearby holder without spending reserves or
## overfilling the backpack.
static func fetch_for_stations(sim) -> Dictionary:
	var loads := site_loads(sim, storage_in_reach(sim))
	if not loads.is_empty():
		return _take_for_sites(sim, storage_in_reach(sim), loads)
	return _take(sim, storage_in_reach(sim), fetchable_goods(sim, storage_in_reach(sim)), "for the machines",
		"Nothing to take here now.")

## What the hero can take from this store for accepted village orders, in order of the villages. Goods he or a
## Trader already carries for them are not taken twice.
static func order_goods(sim, holder: String) -> Dictionary:
	var goods := {}
	var room: int = sim.inventory.cargo_capacity - sim.inventory.cargo_total()
	if holder.is_empty() or sim.combat_active or room <= 0:
		return goods
	var carried: Dictionary = sim.inventory.cargo_snapshot()
	for id in sim.neighbors.order:
		if not sim.village_orders.accepted(id):
			continue
		for row in sim.village_orders.open[id]["lines"]:
			var good := str(row["good"])
			var need: int = maxi(0, sim.village_orders.left(id, good) - sim.village_orders.in_hand(id, good))
			var covered := mini(need, int(carried.get(good, 0)))
			carried[good] = int(carried.get(good, 0)) - covered
			var taken := int(goods.get(good, 0))
			var amount := mini(mini(room, need - covered), mini(sim.village_orders.spare(good), sim.inventory.held(holder, good)) - taken)
			if amount > 0:
				goods[good] = taken + amount
				room -= amount
	return goods

## Take goods for village orders. They are kept like station goods: Deposit leaves them in the bag, houses and
## tables and machines on the way get none of them, and Return supplies gives them back.
static func fetch_for_orders(sim) -> Dictionary:
	var done := _take(sim, storage_in_reach(sim), order_goods(sim, storage_in_reach(sim)), "for the orders.", "Nothing here for the orders (or your bag is full).")
	for good in done.get("taken", {}):
		sim.hero_order[good] = int(sim.hero_order.get(good, 0)) + int(done["taken"][good])
	return done

## Goods set aside for a site leave its promise and go into the bag; there they are kept like station goods.
static func _take_for_sites(sim, holder: String, loads: Array) -> Dictionary:
	_trim_fetch(sim)
	if sim.clock.ticks >= sim.hero_site_until:
		sim.hero_site = {}
	var taken := {}
	var names := {}
	for load in loads:
		var good: String = load["good"]
		var got: int = sim.inventory.take_reserved(holder, good, load["qty"], load["site"])
		if got <= 0:
			continue
		if not sim.inventory.accept_cargo({good: got}):
			sim.inventory.receive_worker(good, got, holder)
			sim.inventory.promise_more(load["site"], good, got)
			continue
		sim.hero_fetch[good] = int(sim.hero_fetch.get(good, 0)) + got
		if not sim.hero_site.has(load["site"]):
			sim.hero_site[load["site"]] = {}
		sim.hero_site[load["site"]][good] = int(sim.hero_site[load["site"]].get(good, 0)) + got
		taken[good] = int(taken.get(good, 0)) + got
		names[str(sim.settlement.spec(sim.sites[load["site"]].kind).get("name", sim.sites[load["site"]].kind))] = true
	if taken.is_empty():
		return {"ok": false, "reason": "Nothing here for the building site."}
	sim.hero_site_until = sim.clock.ticks + ERRAND_TICKS
	var parts: Array = taken.keys().map(func(good): return "%d %s" % [int(taken[good]), good.replace("_", " ")])
	return {"ok": true, "reason": "Took %s for the %s" % [", ".join(PackedStringArray(parts)), " and the ".join(PackedStringArray(names.keys()))], "taken": taken}

static func _take(sim, holder: String, goods: Dictionary, purpose: String, nothing: String) -> Dictionary:
	if holder.is_empty() or sim.combat_active:
		return {"ok": false, "reason": "Stand on the HQ pad or near a warehouse to take goods."}
	_trim_fetch(sim)
	var taken := {}
	for good in goods:
		var amount: int = goods[good]
		var got: int = sim.inventory.take_from_holder(holder, good, amount)
		if got <= 0:
			continue
		if not sim.inventory.accept_cargo({good: got}):
			sim.inventory.receive_worker(good, got, holder)
			continue
		sim.hero_fetch[good] = int(sim.hero_fetch.get(good, 0)) + got
		taken[good] = got
	if taken.is_empty():
		return {"ok": false, "reason": nothing}
	var parts: PackedStringArray = []
	for good in taken:
		parts.append("%d %s" % [int(taken[good]), good])
	return {"ok": true, "reason": "Took %s %s" % [", ".join(parts), purpose], "taken": taken}

## Deliver goods to sites and homes, and supply and collect from a station while stopped.
func serve_buildings(sim) -> void:
	if sim.combat_active:
		return
	var target = work_target(sim)
	if target != null and sim.sites.has(target.id):
		for good in target.needs:
			# First what he fetched for this very site (its promise is settled), then what he has loose. If he was
			# too long on the way the site was promised other goods: his are taken unless somebody brings those now.
			var meant: int = mini(for_site(sim, target.id, good), target.missing(good))
			var wanted := mini(free_cargo(sim, good), target.missing(good) - meant)
			var late: int = mini(int(sim.hero_site.get(target.id, {}).get(good, 0)), fetched_cargo(sim, good)) - meant
			var fetched := clampi(target.missing(good) - meant - wanted - sim.job_board.in_transit_to(good, "site", target.id), 0, maxi(0, late))
			if meant + wanted + fetched > 0:
				var accepted: int = target.accept(good, meant + wanted + fetched)
				sim.inventory.remove_cargo(good, accepted)
				# Never more set aside than it still misses, also when it was planned anew while he was on his way.
				var spare: int = int(sim.inventory.site_reservation(target.id).get(good, 0)) - target.missing(good)
				sim.inventory.release_partial(target.id, good, maxi(wanted + fetched, spare))
				if meant + fetched > 0:
					sim.hero_site[target.id][good] = int(sim.hero_site[target.id][good]) - meant - fetched
				if meant + fetched > 0:
					sim.hero_fetch[good] = int(sim.hero_fetch[good]) - meant - fetched
					if sim.hero_fetch[good] <= 0:
						sim.hero_fetch.erase(good)
				sim.emit_event({"type": "site_fed", "id": target.id, "good": good, "amount": accepted})
		return
	# Hand over household supplies at the building perimeter.
	for hid in sim.housing.house_ids() if target == null else []:
		var home: Dictionary = sim.housing.building_of(hid)
		if Layout.footprint_distance(sim.hero.position, home["rect"], home["access"], 1.6) == INF:
			continue
		var delivered := false
		for good in sim.housing.takes(home):
			var held := free_cargo(sim, good)
			if held > 0:
				var given: int = sim.housing.accept(hid, good, held)
				sim.inventory.remove_cargo(good, given)
				if given > 0:
					delivered = true
					sim.emit_event({"type": "house_fed", "id": hid, "good": good, "amount": given})
		if delivered:
			return
	if not is_stationary(sim):
		return
	var station = target
	if station == null:
		return
	for line in sim.lines(station.id):
		_serve(sim, line)

## Put in what this line takes, take out what it made.
static func _serve(sim, station) -> void:
	var id: String = station.id
	for good in station.recipe_in:
		var carried: int = int(sim.inventory.cargo_snapshot().get(good, 0)) - for_orders(sim, good)
		var room: int = station.input_room_for(good) if not station.paused else 0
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

## One tick of the hero's passive work: heal on the HQ pad, hand goods over at stations, then
## (outside a clearing fight) auto-gather on foot or at rest. Depositing is a tap (Deposit command).
func tick(sim, delta: float) -> void:
	_trim_picked(sim)
	recover(sim)
	serve_buildings(sim)
	update_gather(sim, delta)

func update_gather(sim, delta: float) -> void:
	if gather_blocked(sim) or sim.inventory.cargo_total() >= sim.inventory.cargo_capacity:
		reset()
		return
	var targets := selected(sim)
	var interval: float = sim.strategy.gather_interval()
	# Owner request (2026-12-20): gathering on the move should feel smooth. Out of reach the swing
	# keeps charging, capped at one swing, so the hero hits as soon as a node comes into range and
	# walking between nodes in a cluster never restarts the timer. The cadence cap is unchanged:
	# never more than one swing per interval.
	# The charge lives in swing_charge so gather_elapsed (saved state) reads 0 out of reach, as before.
	if targets.is_empty():
		swing_charge = minf(maxf(swing_charge, gather_elapsed) + delta, interval)
		gather_elapsed = 0.0
		return
	if swing_charge > 0.0:
		gather_elapsed = maxf(gather_elapsed, swing_charge)
		swing_charge = 0.0
	gather_elapsed += delta
	if gather_elapsed >= interval:
		gather_elapsed -= interval
		_swing(sim, taking(sim, targets))
