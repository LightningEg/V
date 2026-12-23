extends RefCounted
## Drop point carts (owner, 2026-12-22: "distribution points where I can just deposit ... it routes things to
## the warehouse automatically"). Every Drop point owns one cart. When goods lie there it loads them, walks the
## workers' own routes at a worker's speed to the nearest Warehouse with room (without one: the nearest Depot or
## HQ), unloads and comes back. No worker is needed and nothing teleports: a far Warehouse means longer trips.
## Units are conserved: goods on a cart are off the ledger like a Hauler's load, and the part the reserve or a
## site promise protects stays counted through move_out / settle_move. Pure model, deterministic, saved.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
## A cart waits this long for more goods before it leaves (a full Drop point leaves at once).
const LOAD_WAIT := 3.0
## While every store is full it asks again this often.
const RETRY := 1.0
const STATES := ["home", "out", "back", "holding"]
const ARRIVED := 0.3
const MAX_LOAD := 60
var _sim: WeakRef
## Drop point id -> cart record (see _new_cart).
var carts: Dictionary = {}

func configure(sim) -> void:
	_sim = weakref(sim)
	carts = {}

func sim():
	return _sim.get_ref() if _sim != null else null

static func _new_cart(id: String, point: Vector3) -> Dictionary:
	return {"id": id, "state": "home", "position": point, "route": [], "revision": -1, "target": "",
		"load": {}, "guarded": {}, "timer": 0.0, "blocked": false}

func ids() -> Array:
	var out: Array = carts.keys()
	out.sort()
	return out

# --- what is on the way -------------------------------------------------------------------------------
static func units(load: Dictionary) -> int:
	var total := 0
	for good in load:
		total += int(load[good])
	return total

## Units of a good on all carts.
func loaded(kind: String) -> int:
	var total := 0
	for id in carts:
		total += int(carts[id]["load"].get(kind, 0))
	return total

func loaded_total() -> int:
	var total := 0
	for id in carts:
		total += units(carts[id]["load"])
	return total

## Units of a good on their way to one store ("" for kind: every good).
func incoming(kind: String, holder: String) -> int:
	var total := 0
	for id in carts:
		if carts[id]["target"] == holder:
			total += units(carts[id]["load"]) if kind.is_empty() else int(carts[id]["load"].get(kind, 0))
	return total

# --- choosing where to go -----------------------------------------------------------------------------
## Stores in the order a cart tries them from a point: Warehouses by walk time, then Depots and HQ by walk time.
static func store_order(world, from: Vector3) -> Array:
	var big: Array = []
	var rest: Array = []
	for id in Hubs.hub_ids(world):
		(big if Hubs.is_warehouse(str(id)) else rest).append(id)
	return Hubs.ranked(world, from, big) + Hubs.ranked(world, from, rest)

## Free room at a store after everything already on its way there (workers and carts).
func room_at(holder: String) -> int:
	var world = sim()
	var coming := incoming("", holder)
	for worker in world.workers:
		var job: Dictionary = worker.job
		if job.get("type") == "transport" and job["to"]["type"] == "holder" and job["to"]["id"] == holder:
			coming += int(job["qty"])
	return world.inventory.holder_free(holder) - coming

## The first store on the list that takes at least one unit of these goods, or "".
func pick_target(from: Vector3, goods: Dictionary) -> String:
	var world = sim()
	for id in store_order(world, from):
		if room_at(str(id)) <= 0 or not is_finite(Hubs.walk_seconds(world, from, str(id))):
			continue
		for good in goods:
			if int(goods[good]) > 0 and world.inventory.accepts(str(id), str(good)):
				return str(id)
	return ""

## Goods at a Drop point the cart may take: what lies there minus what a worker is walking over to fetch.
func waiting_goods(id: String) -> Dictionary:
	var world = sim()
	var out := {}
	var stock: Dictionary = world.inventory.holder_stock(id)
	for good in Ledger.KINDS:
		var n: int = int(stock.get(good, 0))
		if n > 0:
			n -= world.job_board.in_transit_from(good, "holder", id)
		if n > 0:
			out[good] = n
	return out

# --- the trip -----------------------------------------------------------------------------------------
func step(delta: float) -> void:
	var world = sim()
	if world == null:
		return
	for id in world.inventory.holder_ids():
		if Hubs.is_drop_point(str(id)) and not carts.has(id):
			carts[id] = _new_cart(str(id), world.inventory.holder_position(id))
	for id in ids():
		var cart: Dictionary = carts[id]
		match str(cart["state"]):
			"home":
				_at_home(cart, delta)
			"out", "back":
				_roll(cart, delta)
			"holding":
				cart["timer"] = float(cart["timer"]) - delta
				if float(cart["timer"]) <= 0.0:
					_send(cart)

func _at_home(cart: Dictionary, delta: float) -> void:
	var world = sim()
	var id: String = cart["id"]
	if not world.inventory.has_holder(id):
		carts.erase(id)
		return
	var door: Vector3 = world.inventory.holder_position(id)
	if Rules.planar_delta(cart["position"], door).length() > ARRIVED: # something was built in front of it
		cart["position"] = door
	var goods := waiting_goods(id)
	if goods.is_empty():
		cart["timer"] = 0.0
		cart["blocked"] = false
		return
	cart["timer"] = float(cart["timer"]) + delta
	if cart["blocked"]:
		if float(cart["timer"]) < RETRY:
			return
	elif float(cart["timer"]) < LOAD_WAIT and world.inventory.holder_free(id) > 0:
		return
	var target := pick_target(cart["position"], goods)
	cart["blocked"] = target.is_empty()
	cart["timer"] = 0.0
	if target.is_empty():
		return
	var room := room_at(target)
	for good in goods:
		if room <= 0:
			break
		if not world.inventory.accepts(target, good):
			continue
		var split: Dictionary = world.inventory.move_out(id, good, mini(room, int(goods[good])))
		if int(split["moved"]) <= 0:
			continue
		cart["load"][good] = int(split["moved"])
		if int(split["protected"]) > 0:
			cart["guarded"][good] = int(split["protected"])
		room -= int(split["moved"])
	if not cart["load"].is_empty():
		_send(cart, target)

## Send a loaded cart to a store (the best one now unless given); with nowhere to go it stands and holds.
func _send(cart: Dictionary, target: String = "") -> void:
	if target.is_empty():
		cart["target"] = ""
		target = pick_target(cart["position"], cart["load"])
	cart["target"] = target
	cart["blocked"] = target.is_empty()
	if target.is_empty() or not _route(cart, Hubs.point_of(sim(), target)):
		cart["state"] = "holding"
		cart["target"] = ""
		cart["route"] = []
		cart["timer"] = RETRY
		return
	cart["state"] = "out"

func _route(cart: Dictionary, to: Vector3) -> bool:
	var town = sim().settlement
	cart["revision"] = town.revision
	var from: Vector3 = cart["position"]
	if Rules.planar_delta(from, to).length() <= ARRIVED:
		cart["route"] = []
		return true
	var path: Array = town.worker_path(from, to)
	cart["route"] = path
	return not path.is_empty()

func _roll(cart: Dictionary, delta: float) -> void:
	var world = sim()
	var going_out: bool = cart["state"] == "out"
	if int(cart["revision"]) != world.settlement.revision:
		# The town changed under way: a new route, another store if this one is gone.
		if going_out:
			_send(cart, cart["target"] if world.inventory.has_holder(cart["target"]) else "")
			if cart["state"] != "out":
				return
		elif not _head_home(cart):
			return
	var left: float = float(world.config["workers"]["speed"]) * world.paths.speed_factor(cart["position"]) * delta
	var route: Array = cart["route"]
	var at: Vector3 = cart["position"]
	while not route.is_empty() and left > 0.00001:
		var gap := at.distance_to(route[0])
		if gap <= left:
			at = route.pop_front()
			left -= gap
		else:
			at = at.move_toward(route[0], left)
			left = 0.0
	cart["position"] = at
	if not route.is_empty():
		return
	if going_out:
		_unload(cart)
	else:
		cart["state"] = "home"
		cart["timer"] = 0.0

func _unload(cart: Dictionary) -> void:
	var world = sim()
	var store: String = cart["target"]
	var put := 0
	for good in cart["load"].keys():
		var stored: int = world.inventory.receive_worker(good, int(cart["load"][good]), store)
		if stored <= 0:
			continue
		put += stored
		cart["load"][good] -= stored
		var settled := mini(stored, int(cart["guarded"].get(good, 0)))
		if settled > 0:
			world.inventory.settle_move(good, settled)
			cart["guarded"][good] -= settled
			if int(cart["guarded"][good]) == 0:
				cart["guarded"].erase(good)
		if int(cart["load"][good]) == 0:
			cart["load"].erase(good)
	if put > 0:
		world.emit_event({"type": "cart_unloaded", "id": cart["id"], "holder": store, "amount": put, "position": cart["position"]})
	if not cart["load"].is_empty():
		_send(cart)
		return
	cart["target"] = ""
	_head_home(cart)

## Turn back to the Drop point; a cart whose Drop point was removed is done. False when it cannot roll now.
func _head_home(cart: Dictionary) -> bool:
	var world = sim()
	if not world.inventory.has_holder(cart["id"]):
		carts.erase(cart["id"])
		return false
	cart["state"] = "back"
	if not _route(cart, world.inventory.holder_position(cart["id"])):
		cart["revision"] = -1 # boxed in: look for a way again next step
		return false
	return true

# --- facts for the cards ------------------------------------------------------------------------------
## Where this Drop point sends goods now: {"target": id or "", "seconds": one-way trip}.
func destination(id: String) -> Dictionary:
	var world = sim()
	if not world.inventory.has_holder(id):
		return {"target": "", "seconds": INF}
	var from: Vector3 = world.inventory.holder_position(id)
	var cart: Dictionary = carts.get(id, {})
	var target: String = str(cart.get("target", ""))
	if target.is_empty():
		for store in store_order(world, from):
			if room_at(str(store)) > 0:
				target = str(store)
				break
	return {"target": target, "seconds": Hubs.walk_seconds(world, from, target) if not target.is_empty() else INF}

# --- save ---------------------------------------------------------------------------------------------
func snapshot() -> Array:
	var out: Array = []
	var town = sim().settlement
	for id in ids():
		var c: Dictionary = carts[id]
		out.append({"id": id, "state": c["state"], "position": c["position"], "route": (c["route"] as Array).duplicate(),
			"fresh": int(c["revision"]) == town.revision, "target": c["target"], "load": c["load"].duplicate(),
			"guarded": c["guarded"].duplicate(), "timer": snappedf(float(c["timer"]), 0.0001), "blocked": c["blocked"]})
	return out

## Check a saved record against the restored ledger; false refuses the save.
static func valid_data(data: Variant, ledger) -> bool:
	if not data is Array or data.size() > Valley.CELLS:
		return false
	var seen := {}
	for c in data:
		if not c is Dictionary or not c.get("id") is String or not Hubs.is_drop_point(c["id"]) or seen.has(c["id"]):
			return false
		seen[c["id"]] = true
		if not c.get("state") in STATES or not _point_ok(c.get("position")) or not c.get("fresh") is bool or not c.get("blocked") is bool:
			return false
		if not c.get("route") is Array or c["route"].size() > 512 or not c["route"].all(func(p): return _point_ok(p)):
			return false
		if not c.get("target") is String or (c["target"] != "" and not (Hubs.is_hub(c["target"]) and ledger.has_holder(c["target"]))):
			return false
		if (c["state"] == "out") != (c["target"] != ""):
			return false
		if not (c.get("timer") is float or c.get("timer") is int) or not is_finite(float(c["timer"])) or absf(float(c["timer"])) > 60.0:
			return false
		if not c.get("load") is Dictionary or not c.get("guarded") is Dictionary:
			return false
		for good in c["load"]:
			if not Ledger.KINDS.has(good) or not c["load"][good] is int or int(c["load"][good]) <= 0:
				return false
		for good in c["guarded"]:
			if not c["guarded"][good] is int or int(c["guarded"][good]) <= 0 or int(c["guarded"][good]) > int(c["load"].get(good, 0)):
				return false
		if units(c["load"]) > MAX_LOAD:
			return false
		# An empty cart waits at home or walks back; a loaded one is out or holding.
		if (c["state"] in ["home", "back"]) != c["load"].is_empty():
			return false
	return true

static func _point_ok(p: Variant) -> bool:
	return p is Vector3 and p.is_finite() and absf(p.x) <= 200.0 and absf(p.z) <= 200.0

## Reserve / site-promised units on carts, for the ledger's in-transit count: good -> units.
static func protected_in(data: Array) -> Dictionary:
	var out := {}
	for c in data:
		for good in c["guarded"]:
			out[good] = int(out.get(good, 0)) + int(c["guarded"][good])
	return out

func restore(data: Array) -> void:
	carts = {}
	for c in data:
		var cart := _new_cart(c["id"], c["position"])
		cart["state"] = c["state"]
		cart["route"] = (c["route"] as Array).duplicate()
		cart["revision"] = sim().settlement.revision if c["fresh"] else -1
		cart["target"] = c["target"]
		cart["load"] = c["load"].duplicate()
		cart["guarded"] = c["guarded"].duplicate()
		cart["timer"] = float(c["timer"])
		cart["blocked"] = c["blocked"]
		carts[c["id"]] = cart
