extends RefCounted
## P2 central HQ ledger, player cargo and bounded overflow. All stock changes go through transactions.
## All public reads return numbers or copies; deposits conserve units.

const KINDS := ["wood", "scrap", "food"]
const HQ_ID := "hq"
var cargo_capacity: int
var treasury_capacity := 100
var _gold := 0
var _cargo := {"wood": 0, "scrap": 0, "food": 0}
## Physical storage: one inventory per holder (HQ, then depots in build order).
## Settlement totals (stock_snapshot, stock_total, storage_capacity, free_storage)
## are derived read-only views over the holders.
var _holders: Dictionary = {}
var _order: Array[String] = []
var cache_capacity := 40
## Materials promised to construction sites: still sitting in holders, but nobody
## else may spend them. site id -> {kind: units not yet picked up for the site}.
var _site_reserved: Dictionary = {}
var _cache := {"wood": 0, "scrap": 0, "food": 0}
var reserves := {"wood": 0, "scrap": 0, "food": 0}
var _deposited := {"wood": 0, "scrap": 0, "food": 0}
## Derived: sum of holder capacities. Assigning adjusts the HQ (compat for fixtures).
var storage_capacity: int:
	get:
		var total := 0
		for id in _order:
			total += int(_holders[id]["capacity"])
		return total
	set(value):
		_holders[HQ_ID]["capacity"] = maxi(0, int(_holders[HQ_ID]["capacity"]) + value - storage_capacity)

func _init(carry: int = 20, storage: int = 80, initial: Dictionary = {}, treasury: int = 100) -> void:
	treasury_capacity = maxi(0,treasury)
	cargo_capacity = maxi(0, carry)
	_holders[HQ_ID] = {"capacity": maxi(0, storage), "stock": {"wood": 0, "scrap": 0, "food": 0}, "position": Vector3(0, 0, 4)}
	_order.append(HQ_ID)
	for kind in KINDS:
		var amount := clampi(int(initial.get(kind, 0)), 0, storage_capacity - stock_total())
		_holders[HQ_ID]["stock"][kind] = amount
	_gold = clampi(int(initial.get("gold",0)),0,treasury_capacity)

# --- holders -----------------------------------------------------------------
func holder_ids() -> Array:
	return _order.duplicate()

func has_holder(id: String) -> bool:
	return _holders.has(id)

func holder_capacity(id: String) -> int:
	return int(_holders[id]["capacity"]) if _holders.has(id) else 0

func holder_total(id: String) -> int:
	if not _holders.has(id):
		return 0
	var stock: Dictionary = _holders[id]["stock"]
	return int(stock["wood"]) + int(stock["scrap"]) + int(stock["food"])

func holder_free(id: String) -> int:
	return maxi(0, holder_capacity(id) - holder_total(id))

func holder_stock(id: String) -> Dictionary:
	return (_holders[id]["stock"] as Dictionary).duplicate() if _holders.has(id) else {}

func holder_position(id: String) -> Vector3:
	return _holders[id]["position"] if _holders.has(id) else Vector3.ZERO

## Add a storage holder (a depot). Fails on a duplicate id or negative capacity.
func add_holder(id: String, capacity: int, position: Vector3 = Vector3.ZERO) -> bool:
	if id.is_empty() or _holders.has(id) or capacity < 0:
		return false
	_holders[id] = {"capacity": capacity, "stock": {"wood": 0, "scrap": 0, "food": 0}, "position": position}
	_order.append(id)
	return true

## Remove a holder, relocating its stock into the others. Atomic: fails (changing
## nothing) if it cannot fit. The HQ can never be removed.
func remove_holder(id: String) -> bool:
	if id == HQ_ID or not _holders.has(id):
		return false
	var others_free := 0
	for other in _order:
		if other != id:
			others_free += holder_free(other)
	if holder_total(id) > others_free:
		return false
	var moving: Dictionary = (_holders[id]["stock"] as Dictionary).duplicate()
	_order.erase(id)
	_holders.erase(id)
	for kind in KINDS:
		var left := int(moving[kind])
		left -= _put(kind, left)
		assert(left == 0)
	return true

## A transporter picks goods up from one holder (never below the protected reserve).
func take_from_holder(id: String, kind: String, amount: int) -> int:
	if not _holders.has(id) or not KINDS.has(kind) or amount <= 0:
		return 0
	var moved := mini(amount, mini(int(_holders[id]["stock"][kind]), available(kind)))
	_holders[id]["stock"][kind] -= moved
	return moved

# --- construction reservations -------------------------------------------------
func site_reserved_total(kind: String) -> int:
	var total := 0
	for id in _site_reserved:
		total += int(_site_reserved[id].get(kind, 0))
	return total

func site_reservation(site_id: String) -> Dictionary:
	return (_site_reserved[site_id] as Dictionary).duplicate() if _site_reserved.has(site_id) else {}

## Reserve a site's full material cost (atomic). Nothing moves; the goods are just promised.
func reserve_for_site(site_id: String, costs: Dictionary) -> bool:
	if _site_reserved.has(site_id) or site_id.is_empty():
		return false
	for kind in costs:
		if not KINDS.has(kind) or not costs[kind] is int or int(costs[kind]) < 0 or int(costs[kind]) > available(kind):
			return false
	var record := {}
	for kind in costs:
		if int(costs[kind]) > 0:
			record[kind] = int(costs[kind])
	_site_reserved[site_id] = record
	return true

## Give back whatever the site had not yet picked up.
func release_site(site_id: String) -> void:
	_site_reserved.erase(site_id)

## Pick reserved goods up from a holder for the site (counts against its reservation).
func take_reserved(holder_id: String, kind: String, amount: int, site_id: String) -> int:
	if not _holders.has(holder_id) or not _site_reserved.has(site_id) or amount <= 0:
		return 0
	var promised := int(_site_reserved[site_id].get(kind, 0))
	var moved := mini(amount, mini(promised, int(_holders[holder_id]["stock"][kind])))
	if moved <= 0:
		return 0
	_holders[holder_id]["stock"][kind] -= moved
	_site_reserved[site_id][kind] = promised - moved
	return moved

## The hero delivered units from its own backpack: those units no longer need a reservation
## (reserved goods in holders stay available for other deliveries only if still needed).
func release_partial(site_id: String, kind: String, amount: int) -> void:
	if _site_reserved.has(site_id):
		_site_reserved[site_id][kind] = maxi(0, int(_site_reserved[site_id].get(kind, 0)) - amount)

func site_reservations_snapshot() -> Dictionary:
	return _site_reserved.duplicate(true)

## Replace reservations from validated save data (each kind must not exceed stock).
func restore_site_reservations(data: Dictionary) -> bool:
	var sums := {"wood": 0, "scrap": 0, "food": 0}
	for id in data:
		if not data[id] is Dictionary:
			return false
		for kind in data[id]:
			if not KINDS.has(kind) or not data[id][kind] is int or int(data[id][kind]) < 0:
				return false
			sums[kind] += int(data[id][kind])
	for kind in KINDS:
		if sums[kind] > _total_of(kind):
			return false
	_site_reserved = data.duplicate(true)
	return true

## Copies of every holder for saving.
func holders_snapshot() -> Dictionary:
	var out := {}
	for id in _order:
		out[id] = {"capacity": int(_holders[id]["capacity"]), "stock": (_holders[id]["stock"] as Dictionary).duplicate()}
	return out

## Replace holder contents from validated data (ids must already exist with matching capacity).
func restore_holder_stock(data: Dictionary) -> bool:
	if data.size() != _order.size():
		return false
	for id in _order:
		var record: Variant = data.get(id)
		if not record is Dictionary or not record.get("stock") is Dictionary or int(record.get("capacity", -1)) != holder_capacity(id):
			return false
		var total := 0
		for kind in KINDS:
			var amount: Variant = record["stock"].get(kind)
			if not amount is int or int(amount) < 0:
				return false
			total += int(amount)
		if total > holder_capacity(id):
			return false
	for id in _order:
		_holders[id]["stock"] = {"wood": int(data[id]["stock"]["wood"]), "scrap": int(data[id]["stock"]["scrap"]), "food": int(data[id]["stock"]["food"])}
	return true

## Place a legacy shared total: HQ first, overflow into depots in build order.
func load_shared_stock(stock: Dictionary) -> bool:
	var total := 0
	for kind in KINDS:
		total += int(stock.get(kind, 0))
	if total > storage_capacity:
		return false
	for id in _order:
		_holders[id]["stock"] = {"wood": 0, "scrap": 0, "food": 0}
	for kind in KINDS:
		var left := int(stock.get(kind, 0))
		left -= _put(kind, left)
	return true

func _total_of(kind: String) -> int:
	var total := 0
	for id in _order:
		total += int(_holders[id]["stock"][kind])
	return total

## Add up to amount into holders in order (HQ first). Returns units placed.
func _put(kind: String, amount: int, only: String = "") -> int:
	var left := amount
	for id in (_order if only.is_empty() else [only]):
		if not _holders.has(id):
			continue
		var room := mini(left, holder_free(id))
		_holders[id]["stock"][kind] += room
		left -= room
	return amount - left

## Remove up to amount from holders in order (HQ first). Returns units removed.
func _take(kind: String, amount: int) -> int:
	var left := amount
	for id in _order:
		var have := mini(left, int(_holders[id]["stock"][kind]))
		_holders[id]["stock"][kind] -= have
		left -= have
	return amount - left

func cargo_total() -> int:
	return int(_cargo["wood"]) + int(_cargo["scrap"]) + int(_cargo["food"])

func stock_total() -> int:
	return _total_of("wood") + _total_of("scrap") + _total_of("food")

func cargo_snapshot() -> Dictionary:
	return _cargo.duplicate()

func stock_snapshot() -> Dictionary:
	return {"wood": _total_of("wood"), "scrap": _total_of("scrap"), "food": _total_of("food")}

func deposited_snapshot() -> Dictionary:
	return _deposited.duplicate()

func gather(targets: Array, units_per_target: int, max_targets: int) -> int:
	if units_per_target <= 0 or max_targets <= 0:
		return 0
	var gained := 0
	var used := {}
	for target in targets:
		if not target is Dictionary or not target.has("id") or not KINDS.has(target.get("kind")):
			continue
		var id: String = str(target["id"])
		if used.has(id):
			continue
		if used.size() >= max_targets:
			break
		used[id] = true
		var kind: String = str(target["kind"])
		var amount := mini(units_per_target, cargo_capacity - cargo_total())
		if amount <= 0:
			break
		_cargo[kind] = int(_cargo[kind]) + amount
		gained += amount
	return gained

## Move backpack cargo into a holder (physical drop-off). With no id, fill holders
## in order. Overflow stays in the backpack.
func deposit(holder_id: String = "") -> int:
	var moved := 0
	# Stable order: wood, scrap, food.
	for kind in KINDS:
		var placed := _put(kind, int(_cargo[kind]), holder_id)
		_cargo[kind] = int(_cargo[kind]) - placed
		_deposited[kind] = int(_deposited[kind]) + placed
		moved += placed
	return moved

## Take goods out of the backpack (e.g. delivering them into a station input).
func remove_cargo(kind: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var moved := mini(amount, int(_cargo[kind]))
	_cargo[kind] = int(_cargo[kind]) - moved
	return moved

func cache_total() -> int:
	return int(_cache["wood"]) + int(_cache["scrap"]) + int(_cache["food"])

func cache_snapshot() -> Dictionary:
	return _cache.duplicate()

func cache_stock(kind: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var moved := maxi(0, mini(amount, mini(_total_of(kind) - int(reserves.get(kind, 0)) - site_reserved_total(kind), cache_capacity - cache_total())))
	moved = _take(kind, moved)
	_cache[kind] += moved
	return moved

func recover_cache(kind: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var moved := maxi(0, mini(amount, mini(int(_cache[kind]), free_storage())))
	moved = _put(kind, moved)
	_cache[kind] -= moved
	# Recovery is not new production and does not count toward the opening goal.
	return moved

func discard_surplus(kind: String, source: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var stack: Dictionary
	var floor_amount := 0
	match source:
		"cargo": stack = _cargo
		"cache": stack = _cache
		"stock":
			var removable := maxi(0, mini(amount, _total_of(kind) - int(reserves.get(kind, 0)) - site_reserved_total(kind)))
			return _take(kind, removable)
		_: return 0
	var removed := maxi(0, mini(amount, int(stack[kind]) - floor_amount))
	stack[kind] -= removed
	return removed

func gold() -> int:
	return _gold

func free_storage() -> int:
	var free := 0
	for id in _order:
		free += holder_free(id)
	return free

func available(kind: String) -> int:
	if kind == "gold":
		return _gold
	if not KINDS.has(kind):
		return 0
	return maxi(0, _total_of(kind) - int(reserves.get(kind,0)) - site_reserved_total(kind))

## Worker drop-off. With a holder id the goods go into that holder only (partial
## if it is full); without one they fill holders in order.
func receive_worker(kind: String, amount: int, holder_id: String = "") -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	return _put(kind, amount, holder_id)

func transact(costs: Dictionary, rewards: Dictionary) -> bool:
	# Validate complete net result before mutating. A purchase cannot exceed reserve,
	# and outputs must fit the shared physical pool and separate treasury.
	for key in costs.keys() + rewards.keys():
		if key != "gold" and not KINDS.has(key):
			return false
		var cost: Variant = costs.get(key,0)
		var reward: Variant = rewards.get(key,0)
		if not cost is int or not reward is int or int(cost) < 0 or int(reward) < 0:
			return false
		if int(cost) > available(str(key)):
			return false
		var capacity:=treasury_capacity if key=="gold" else storage_capacity
		if int(reward)>capacity:
			return false
	var new_total := stock_total()
	for kind in KINDS:
		new_total += int(rewards.get(kind,0)) - int(costs.get(kind,0))
	var new_gold := _gold + int(rewards.get("gold",0)) - int(costs.get("gold",0))
	if new_total < 0 or new_total > storage_capacity or new_gold < 0 or new_gold > treasury_capacity:
		return false
	# Spend first (HQ first), then store rewards; the net result was validated above.
	for kind in KINDS:
		_take(kind, int(costs.get(kind,0)))
	for kind in KINDS:
		_put(kind, int(rewards.get(kind,0)))
	_gold = new_gold
	return true

func accept_cargo(reward: Dictionary) -> bool:
	var total:=0
	for kind in reward:
		if not KINDS.has(kind) or not reward[kind] is int or int(reward[kind])<0:
			return false
		if int(reward[kind])>cargo_capacity:
			return false
		total+=int(reward[kind])
	if total<=0 or total>cargo_capacity-cargo_total():
		return false
	for kind in reward:
		_cargo[kind]+=int(reward[kind])
	return true

func bounded_loss(fraction: float, cap: float,exposure: Dictionary={}) -> Dictionary:
	var losses: Dictionary={}
	if not is_finite(fraction) or not is_finite(cap):
		return {}
	var rate:=clampf(fraction,0.0,clampf(cap,0.0,0.2))
	for kind in KINDS:
		var exposed:=mini(available(kind),maxi(0,int(exposure.get(kind,available(kind)))))
		losses[kind]=floori(float(exposed)*rate)
	if not transact(losses,{}):
		return {}
	return losses
