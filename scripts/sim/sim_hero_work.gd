extends RefCounted
## Hero gather/recovery on the sim tick, and the Deposit command. Pure model: results are returned
## as events (hero_gathered, hero_deposited) for views to turn into sound, text
## and effects. Uses the same shared ledger as workers.
const Rules = preload("res://scripts/core/slice_rules.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
## What he can pick up outside, and what he walks past (owner, 2026-12-27: "a button where I can toggle what i dont want
## to mistakengly gather"). Only he does: his people gather what the town needs. Saved with his gear.
const GATHERS := ["wood", "scrap", "food"]
var leaves: Dictionary = {}
var gather_elapsed := 0.0
## Swing charge built up while no node is in reach (transient, not saved: like an animation timer).
var swing_charge := 0.0

func reset() -> void:
	gather_elapsed = 0.0
	swing_charge = 0.0

func selected(sim) -> Array:
	# Phase 3: only nodes that still hold something (stumps and picked bushes are skipped).
	var reach: float = sim.strategy.swing_reach()
	var near: Array = Rules.nearby(sim.hero.position, sim.resource_nodes, reach, sim.resource_nodes.size(), sim.fields) if _grows_near(sim, reach) else []
	return near if leaves.is_empty() or near.is_empty() else near.filter(func(t): return not leaves.has(str(t["kind"])))

func set_leaves(kinds: Variant) -> void:
	leaves = {}
	for kind in kinds if kinds is Array else []:
		if kind in GATHERS:
			leaves[kind] = true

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
		sim.land.gathered(sim, target["position"], units, str(target["kind"]))
		hit.append(target["id"])
		if sim.spoils.has("hands"): # as much again, as far as the backpack has room
			var more := mini(units, sim.inventory.cargo_capacity - sim.inventory.cargo_total())
			if more > 0 and sim.inventory.accept_cargo({str(target["kind"]): more}):
				units += more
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

## What the hero works on: the nearest machine or site. A machine whose next level can be built on right now is built
## on first; with nothing to build there he operates it (owner, 2026-12-26).
static func work_target(sim):
	var near = nearest(sim)
	var up = upgrade_here(sim, near)
	return up if up != null and up.work_done < up.work_total and up.materials_allow_next_unit() else near

## The upgrade this building takes part in. Machines of a kind rise together, so each of them will do (owner,
## 2026-12-26: "i wish to be able to upgrade any machine i touch not the specific one i chose").
static func upgrade_here(sim, near):
	if near == null or not sim.stations.has(near.id):
		return near if near != null and near.id.begins_with("upgrade_") else null
	for id in sim.site_ids():
		var site = sim.sites[id]
		if id.begins_with("upgrade_") and (site.anchor == near.anchor or site.kind == near.kind and sim.settlement.level_together(site.kind)):
			return site
	return null

## The building of a site he stands at: for a shared upgrade the nearest one of its kind.
static func touched_rect(sim, site) -> Rect2:
	var rect: Rect2 = site.footprint
	if not site.id.begins_with("upgrade_") or not sim.settlement.level_together(site.kind):
		return rect
	var best := Layout.wall_distance(sim.hero.position, rect, site.point)
	for b in sim.settlement.buildings:
		if b["kind"] == site.kind:
			var distance := Layout.wall_distance(sim.hero.position, b["rect"], b["access"])
			if distance < best:
				best = distance
				rect = b["rect"]
	return rect

## Kept while he stands still and nothing is built: several things ask in every step.
var _near = null
var _near_of := []
static func nearest(sim):
	var mine = sim.hero_work
	var now := [sim.hero.position, sim.settlement.revision, sim.sites.size(), sim.stations.size()]
	if mine._near_of != now or (mine._near != null and not is_same(mine._near, sim.sites.get(mine._near.id, sim.stations.get(mine._near.id)))):
		mine._near_of = now
		mine._near = _nearest(sim)
	return mine._near

static func _nearest(sim):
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
	# A shared upgrade of houses or stores: any of them. Machines are found above.
	for id in sim.site_ids():
		var site = sim.sites[id]
		if not id.begins_with("upgrade_") or not sim.settlement.level_together(site.kind) or sim.settlement.spec(site.kind).has("station"):
			continue
		for b in sim.settlement.buildings:
			if b["kind"] != site.kind or Layout.footprint_distance(sim.hero.position, b["rect"], b["access"], site.reach) == INF:
				continue
			var distance := Layout.wall_distance(sim.hero.position, b["rect"], b["access"])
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

## A Camp only takes goods in; what is in storage is handed out at HQ, a Depot, a Warehouse or a Drop point.
static func hands_out(holder: String) -> bool:
	return not holder.is_empty() and Hubs.gives_out(holder)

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
		return {"ok": false, "amount": 0, "reason": "Storage is full. Your cargo stays in the backpack."}
	var rest: int = depositable(sim)
	sim.emit_event({"type": "hero_deposited", "amount": amount, "healed": 0, "full": rest > 0, "holder": holder})
	return {"ok": true, "amount": amount, "holder": holder, "reason": "Deposited %d unit(s)." % amount + (" Storage is full; %d stay in the backpack." % rest if rest > 0 else "")}

## Big bag 3: anywhere on his own land what he gathered goes into the nearest store with room, every few seconds. What he
## took out for a machine stays with him.
static func _send_home(sim) -> void:
	if sim.combat_active or depositable(sim) <= 0 or not sim.combat.inside(sim.hero.position):
		return
	var holder: String = Hubs.drop_target(sim, sim.hero.position, 1)
	if holder == "":
		return
	_trim_fetch(sim)
	var amount: int = sim.inventory.deposit(holder, sim.hero_fetch)
	if amount > 0:
		sim.emit_event({"type": "hero_deposited", "amount": amount, "healed": 0, "full": false, "holder": holder})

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
	if not hands_out(holder):
		return goods
	var stock: Dictionary = sim.inventory.stock_snapshot()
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
	if not hands_out(holder) or sim.combat_active:
		no["reason"] = "Stand at HQ, a Warehouse or a Drop point to take goods."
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
		sim.hero_picked_at = holder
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
static func site_loads(sim, holder: String, only: String = "", site: String = "") -> Array:
	var loads: Array = []
	var room: int = sim.inventory.cargo_capacity - sim.inventory.cargo_total()
	if not hands_out(holder) or sim.combat_active or room <= 0 or sim.sites.is_empty():
		return loads
	var ids: Array = sim.site_ids() if site == "" else [site]
	var far := func(id) -> float: return Rules.planar_delta(sim.hero.position, sim.sites[id].point).length()
	ids.sort_custom(func(a, b): return far.call(a) < far.call(b))
	var left := {}
	for id in ids:
		for good in sim.sites[id].needs:
			if only != "" and good != only:
				continue
			if not left.has(good):
				left[good] = sim.inventory.stock_of(good) - sim.job_board.being_fetched(good)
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

static func for_sites(sim, good: String) -> int:
	return sim.hero_site.keys().reduce(func(sum, id): return sum + (for_site(sim, id, good) if sim.sites.has(id) else 0), 0)

## What each site, each thing in line and each kind of machine still misses, for the Take card (owner, 2026-12-26: "what
## is missing for each build or a machine to work, so i can press take for smelter"):
## [{key, kind, level, need: good -> units, can: good -> units to take here now}]. `level` 0: a new building; -1: input.
static func wants(sim, holder: String) -> Array:
	var rows: Array = []
	if not hands_out(holder):
		return rows
	var inv = sim.inventory
	for item in sim.settlement.sites:
		var id: String = item["id"]
		if not sim.sites.has(id):
			continue
		var row := {"key": "site:" + id, "kind": item["kind"], "level": int(item["level_to"]) if item.get("upgrade", false) and int(item["level_to"]) > 1 else 0, "need": {}, "can": {}}
		for good in sim.sites[id].needs:
			var gap: int = sim.site_gap(id, good)
			var open: int = sim.job_board.site_open(id, good)
			if gap + open > 0: # the rest is on its way
				row["need"][good] = gap + open
				row["can"][good] = open + mini(gap, inv.available(good))
		if not row["need"].is_empty():
			rows.append(row)
	for plan in sim.settlement.waiting():
		if not plan.has("level_to") and plan["kind"] in sim.settlement.LINE_KINDS:
			continue # a long wall would fill the card; its open pieces are above
		if plan.has("level_to") and sim.settlement.raise_busy(plan):
			continue # comes after what is being built there
		var row := {"key": "wait:" + str(plan["id"]), "kind": plan["kind"], "level": int(plan.get("level_to", 0)), "need": sim.settlement.waiting_price(plan), "can": {}}
		for good in row["need"]:
			row["can"][good] = mini(int(row["need"][good]), inv.available(good))
		rows.append(row)
	rows.append_array(_machine_wants(sim))
	return rows

static func _machine_wants(sim) -> Array:
	var kinds := {}
	for sid in sim.station_ids():
		var station = sim.stations[sid]
		if station.paused or station.line_of != "" or sim.job_board.limit_reached(station):
			continue
		for good in station.recipe_in:
			var room: int = station.input_room_for(good) - sim.job_board.in_transit_to(good, "station", sid)
			if room > 0:
				var row: Dictionary = kinds.get_or_add(station.kind, {"key": "make:" + station.kind, "kind": station.kind, "level": -1, "need": {}, "can": {}, "stands": false})
				row["need"][good] = int(row["need"].get(good, 0)) + room
				row["stands"] = row["stands"] or int(station.input.get(good, 0)) < int(station.recipe_in[good])
	var carried := {}
	var rows: Array = []
	for row in kinds.values():
		for good in row["need"].keys():
			if not carried.has(good):
				carried[good] = maxi(0, fetched_cargo(sim, good) - for_sites(sim, good) - for_orders(sim, good))
			var has := mini(int(carried[good]), int(row["need"][good]))
			carried[good] -= has
			row["need"][good] -= has
			if row["need"][good] <= 0:
				row["need"].erase(good)
			else: # what is kept safe is not for machines
				row["can"][good] = clampi(sim.inventory.available(good) - sim.job_board.safe_of(good), 0, int(row["need"][good]))
		if not row["need"].is_empty():
			rows.append(row)
	# Those that stand still for want of it first.
	return rows.filter(func(r): return r["stands"]) + rows.filter(func(r): return not r["stands"])

## Take what one row of wants() misses, as much as is here and fits the bag.
static func take_for(sim, key: String) -> Dictionary:
	var holder := storage_in_reach(sim)
	if not hands_out(holder) or sim.combat_active:
		return {"ok": false, "reason": "Stand at HQ, a Warehouse or a Drop point to take goods."}
	var room: int = sim.inventory.cargo_capacity - sim.inventory.cargo_total()
	if room <= 0:
		return {"ok": false, "reason": "Bag full"}
	var rows := wants(sim, holder).filter(func(r): return r["key"] == key)
	if rows.is_empty() or rows[0]["can"].values().all(func(n): return int(n) <= 0):
		return {"ok": false, "reason": "None here"}
	var row: Dictionary = rows[0]
	if key.begins_with("make:"):
		return _take(sim, holder, _shared(row["can"], room), "for the " + str(sim.settlement.spec(row["kind"]).get("name", row["kind"])), "None here")
	var id := key.trim_prefix("site:")
	if key.begins_with("wait:"):
		id = sim.start_short(key.trim_prefix("wait:"))
		if id.is_empty():
			return {"ok": false, "reason": sim.settlement.last_result}
	for good in sim.sites[id].needs:
		var gap: int = sim.site_gap(id, good)
		if gap > 0:
			sim.inventory.promise_more(id, good, gap)
	return _take_for_sites(sim, holder, site_loads(sim, holder, "", id))

## A small bag gets some of each good, so the machine can start.
static func _shared(goods: Dictionary, room: int) -> Dictionary:
	var total: int = goods.values().reduce(func(sum, n): return sum + int(n), 0)
	if total <= room:
		return goods
	var out := {}
	var left := room
	for good in goods:
		out[good] = int(goods[good]) * room / total
		left -= int(out[good])
	for good in goods:
		var more := mini(left, int(goods[good]) - int(out[good]))
		out[good] += more
		left -= more
	return out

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
	if not hands_out(holder) or sim.combat_active or room <= 0:
		return goods
	for load in site_loads(sim, holder):
		goods[load["good"]] = int(goods.get(load["good"], 0)) + int(load["qty"])
	if not goods.is_empty():
		return goods
	var carried: Dictionary = sim.inventory.cargo_snapshot()
	var want := station_shortfall(sim)
	for good in want:
		var fetched := mini(int(sim.hero_fetch.get(good, 0)), int(carried.get(good, 0)))
		var need: int = int(want[good]) - fetched
		var available: int = maxi(0, sim.inventory.available(good) - sim.job_board.safe_of(good)) # what is kept safe is not for machines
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
	if not hands_out(holder) or sim.combat_active or room <= 0:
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
		return {"ok": false, "reason": "Stand at HQ, a Warehouse or a Drop point to take goods."}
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
	var near = nearest(sim)
	var up = upgrade_here(sim, near)
	if up == null and is_stationary(sim) and sim.clock.ticks % 5 == 0 and sim.inventory.cargo_total() > 0:
		_open_for_cargo(sim)
		near = nearest(sim)
		up = upgrade_here(sim, near)
	# First the building work, then the machine.
	var target = up if up != null else near
	if target != null and sim.sites.has(target.id):
		for good in target.needs:
			# First what he fetched for this very site (its promise is settled), then what he has loose. If he was
			# too long on the way the site was promised other goods: his are taken unless somebody brings those now.
			var meant: int = mini(for_site(sim, target.id, good), target.missing(good))
			var wanted := mini(loose_cargo(sim, good), target.missing(good) - meant)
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
		if up == null:
			return
	target = near if near != null and sim.stations.has(near.id) else null
	# Hand over household supplies at the building perimeter.
	for hid in sim.housing.house_ids() if target == null else []: # also while houses are being raised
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

## Free goods a site he stands at may have: not what he takes out of this very store just now.
static func loose_cargo(sim, good: String) -> int:
	var kept: int = int(sim.hero_picked.get(good, 0)) if sim.hero_picked_at != "" else 0
	return maxi(0, free_cargo(sim, good) - kept)

## He stands with goods at something that waits for them in line: it opens, so he can put them down.
static func _open_for_cargo(sim) -> void:
	if sim.inventory.cargo_total() <= 0:
		return
	var rows: Array = sim.settlement.waiting()
	var prices: Array = sim.settlement.waiting_prices(rows)
	var loose := {}
	for good in sim.inventory.cargo_snapshot():
		loose[good] = loose_cargo(sim, good)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var needs: Dictionary = prices[i]
		if not needs.keys().any(func(good): return int(needs[good]) > 0 and int(loose.get(good, 0)) > 0):
			continue
		var places: Array = [row]
		if row.has("level_to"):
			places = sim.settlement.buildings.filter(func(b): return b["kind"] == row["kind"] and (b["anchor"] == row["anchor"] or sim.settlement.level_together(b["kind"])))
		if places.any(func(b): return Layout.footprint_distance(sim.hero.position, b["rect"], b.get("access", Vector3.INF), REACH) < INF) and not sim.start_short(row["id"]).is_empty():
			return
const REACH := 1.6

## Put in what this line takes, take out what it made.
static func _serve(sim, station) -> void:
	var id: String = station.id
	for good in station.recipe_in:
		var carried: int = int(sim.inventory.cargo_snapshot().get(good, 0)) - for_orders(sim, good) - for_sites(sim, good)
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
	if sim.hero_picked_at != "" and storage_in_reach(sim) != sim.hero_picked_at:
		sim.hero_picked_at = ""
	recover(sim)
	serve_buildings(sim)
	if sim.clock.ticks % 40 == 7 and sim.skills.has("x_home"):
		_send_home(sim)
	update_gather(sim, delta)

## Seconds of a swing at this good: his weapons help (sim_gear.gathers).
func swing_seconds(sim, good: String) -> float:
	return sim.strategy.gather_interval() / (1.0 + (sim.gear.gathers(good) if good != "" else 0.0))

func update_gather(sim, delta: float) -> void:
	if gather_blocked(sim) or sim.inventory.cargo_total() >= sim.inventory.cargo_capacity:
		reset()
		return
	var targets := selected(sim)
	var interval := swing_seconds(sim, "" if targets.is_empty() else str(targets[0]["kind"]))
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
