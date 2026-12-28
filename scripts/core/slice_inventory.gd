extends RefCounted
## P2 central HQ ledger, player cargo and bounded overflow. All stock changes go through transactions.
## All public reads return numbers or copies; deposits conserve units.

## Every stockable good (data/goods.json minus ammo, which lives in the ammo locker and station buffers).
## V2 adds stone, flax, cloth, bread, gun parts, bricks and clothes (18 goods with ammo).
## Skills add steel and furniture, Saltmarsh sulphur and powder (session_save pads them in older saves).
const KINDS := ["wood", "scrap", "food", "water", "planks", "fuel", "metal", "tools", "medicine", "components", "stone", "flax", "cloth", "bread", "gun_parts", "bricks", "clothes", "steel", "furniture", "sulphur", "powder", "slugs", "salt", "salted_fish"]
## The three goods people gather by hand in the opening.
const RAW3 := ["wood", "scrap", "food"]
const HQ_ID := "hq"
var cargo_capacity: int
var _cargo := _zeros()
## ONE STOCK (owner, 2026-12-26: "every warehouse holds not just their own thing but the universal stuff as well").
## Every store opens onto the same goods and the same room: who puts something away or takes something out at one door
## reaches all of it. The holders below only say how the room adds up and which share of the goods stands under which
## roof, because a store that falls in an attack takes its own share with it (lose_holder). Nothing else may ask for that
## share: `held` and `holder_free` are those of the whole town.
var _holders: Dictionary = {}
## Derived views only. Invalidate on mutation so the next worker sees live values,
## even when a transfer or rollback happens in the middle of a simulation tick.
var _stock_by_kind := {}
var _free_slots := -1
var _order: Array[String] = []
## Goes up with every change of what lies in a store or is promised to somebody. Whoever keeps a list made from the stock
## (sim_job_board) sees by it that the list is out of date. Not saved.
var changes := 0
var cache_capacity := 40
## Materials promised to construction sites: still sitting in holders, but nobody
## else may spend them. site id -> {kind: units not yet picked up for the site}.
var _site_reserved: Dictionary = {}
## Protected goods (reserve or site promises) a mover carries between two holders (take_for_move):
## counted with the stock for the reserve and the promises until settle_move puts them back.
var _moving := _zeros()
var _cache := _zeros()
## Protected reserve per good. Assigning a partial dictionary pads the other goods with zero.
var reserves: Dictionary = _zeros():
	set(value):
		changes += 1
		var full := _zeros()
		for kind in value:
			if full.has(kind):
				full[kind] = int(value[kind])
		reserves = full
var _deposited := _zeros()
## Derived: sum of holder capacities. Assigning adjusts the HQ (compat for fixtures).
## Kept until a store comes, goes or grows: in a big town every machine asks for it several times a step.
var storage_capacity: int:
	get:
		if _capacity < 0:
			_capacity = 0
			for id in _order:
				_capacity += int(_holders[id]["capacity"])
		return _capacity
	set(value):
		_holders[HQ_ID]["capacity"] = maxi(0, int(_holders[HQ_ID]["capacity"]) + value - storage_capacity)
		_capacity = -1
		_free_slots = -1
		changes += 1
var _capacity := -1
## Goes up when a store comes, goes or gets another door (sim_hubs keeps who is nearest to what by it). Not saved.
var doors := 0

static func _zeros() -> Dictionary:
	var zero := {}
	for kind in KINDS:
		zero[kind] = 0
	return zero

func _init(carry: int = 20, storage: int = 80, initial: Dictionary = {}) -> void:
	cargo_capacity = maxi(0, carry)
	_holders[HQ_ID] = {"capacity": maxi(0, storage), "stock": _zeros(), "total": 0, "position": Vector3(0, 0, 4)}
	_order.append(HQ_ID)
	for kind in KINDS:
		var amount := clampi(int(initial.get(kind, 0)), 0, storage_capacity - stock_total())
		_change_holder_stock(HQ_ID, kind, amount)

# --- holders -----------------------------------------------------------------
func holder_ids() -> Array:
	return _order.duplicate()

func has_holder(id: String) -> bool:
	return _holders.has(id)

func holder_capacity(id: String) -> int:
	return int(_holders[id]["capacity"]) if _holders.has(id) else 0

func holder_total(id: String) -> int:
	return int(_holders[id]["total"]) if _holders.has(id) else 0

## Room for goods at this door: that of all stores together.
func holder_free(id: String) -> int:
	return free_storage() if _holders.has(id) else 0

func _room_under(id: String) -> int:
	return maxi(0, holder_capacity(id) - holder_total(id))

## The share that stands under this one roof (saves and attacks only).
func holder_stock(id: String) -> Dictionary:
	return (_holders[id]["stock"] as Dictionary).duplicate() if _holders.has(id) else {}

## Units of one good that can be reached at this store: all there is.
func held(id: String, good: String) -> int:
	return stock_of(good) if _holders.has(id) else 0

func holder_position(id: String) -> Vector3:
	return _holders[id]["position"] if _holders.has(id) else Vector3.ZERO

## Resize a holder (upgrade). Never below what it already holds.
func set_holder_capacity(id: String, capacity: int) -> bool:
	if not _holders.has(id) or capacity < holder_total(id):
		return false
	_holders[id]["capacity"] = capacity
	changes += 1
	_capacity = -1
	_free_slots = -1
	return true

## Add a storage holder (a depot). Fails on a duplicate id or negative capacity.
func add_holder(id: String, capacity: int, position: Vector3 = Vector3.ZERO) -> bool:
	if id.is_empty() or _holders.has(id) or capacity < 0:
		return false
	_holders[id] = {"capacity": capacity, "stock": _zeros(), "total": 0, "position": position}
	_order.append(id)
	changes += 1
	doors += 1
	_capacity = -1
	_free_slots = -1
	return true

## The door of the building moved.
func move_holder(id: String, position: Vector3) -> void:
	if _holders.has(id) and id != HQ_ID:
		changes += 1
		doors += 1
		_holders[id]["position"] = position

## Remove a holder, relocating its stock into the others. Atomic: fails (changing
## nothing) if it cannot fit. The HQ can never be removed.
func remove_holder(id: String) -> bool:
	if id == HQ_ID or not _holders.has(id):
		return false
	var moving: Dictionary = (_holders[id]["stock"] as Dictionary).duplicate()
	# Dry run on copies: every unit must find room.
	var backup := {}
	for other in _order:
		if other != id:
			backup[other] = (_holders[other]["stock"] as Dictionary).duplicate()
	var position := _order.find(id)
	_order.erase(id)
	var removed: Dictionary = _holders[id]
	_holders.erase(id)
	changes += 1
	doors += 1
	_capacity = -1
	_stock_by_kind.clear()
	_free_slots = -1
	var ok := true
	for kind in KINDS:
		var left := int(moving[kind])
		left -= _put(kind, left)
		if left > 0:
			ok = false
	if not ok:
		for other in backup:
			_replace_holder_stock(other, backup[other])
		_holders[id] = removed
		_order.insert(position, id)
		changes += 1
		doors += 1
		_capacity = -1
		return false
	return true

## A store falls in an attack: everything in it is gone (promises to building sites shrink with it). The holder
## itself goes too with `whole`. HQ keeps the protected reserve, so a town can always start again. Returns the goods lost.
func lose_holder(id: String, whole: bool) -> Dictionary:
	var lost := {}
	var left := _zeros()
	if not _holders.has(id) or (whole and id == HQ_ID):
		return lost
	for kind in KINDS:
		var n := int(_holders[id]["stock"][kind])
		var kept := mini(n, int(reserves.get(kind, 0))) if id == HQ_ID else 0
		left[kind] = kept
		if n > kept:
			lost[kind] = n - kept
	_replace_holder_stock(id, left)
	if whole:
		_holders.erase(id)
		_order.erase(id)
		changes += 1
		doors += 1
		_capacity = -1
		_stock_by_kind.clear()
		_free_slots = -1
	for kind in lost:
		var over := site_reserved_total(kind) - stock_of(kind) - int(_moving[kind])
		for site in _site_reserved:
			var cut := mini(maxi(0, over), int(_site_reserved[site].get(kind, 0)))
			if cut > 0:
				_site_reserved[site][kind] = int(_site_reserved[site][kind]) - cut
				over -= cut
				changes += 1
	return lost

## A transporter picks goods up from one holder (never below the protected reserve).
func take_from_holder(id: String, kind: String, amount: int) -> int:
	if not _holders.has(id) or not KINDS.has(kind) or amount <= 0:
		return 0
	return _take(kind, mini(amount, available(kind)), id)

## Stage 1: take goods out of a holder to carry them into another storage holder (a Camp's store into a
## warehouse, a keep rule). The goods stay the town's stock, so the reserve and the site promises do not
## limit the move (take_from_holder would refuse them and a full Camp could never be emptied).
## The part of the load beyond available() is protected: it stays on the ledger as goods in transit
## (_moving) until it is put back into a holder, so a loss in transit can never touch it.
func take_for_move(id: String, kind: String, amount: int) -> int:
	return move_out(id, kind, amount)["moved"]

## take_for_move with the split: {"moved": units out of the holder, "protected": of those, units that
## belong to the reserve or a site promise and must come back into storage (settle_move)}.
func move_out(id: String, kind: String, amount: int) -> Dictionary:
	if not _holders.has(id) or not KINDS.has(kind) or amount <= 0:
		return {"moved": 0, "protected": 0}
	var free_before := available(kind)
	var moved := _take(kind, amount, id)
	var guarded := maxi(0, moved - free_before)
	_moving[kind] += guarded
	changes += 1
	return {"moved": moved, "protected": guarded}

## Protected goods a mover put back into storage (or returned): they leave the in-transit count.
func settle_move(kind: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var settled := mini(amount, int(_moving[kind]))
	_moving[kind] -= settled
	changes += 1
	return settled

## Protected units of a good currently in a mover's hands (reserve / site goods between two holders).
func moving(kind: String) -> int:
	return int(_moving.get(kind, 0))

func moving_snapshot() -> Dictionary:
	return _moving.duplicate()

## Rebuild the in-transit count from the movers' records (load). Every unit must be a known good.
func restore_moving(data: Dictionary) -> bool:
	var fresh := _zeros()
	for kind in data:
		if not KINDS.has(kind) or not data[kind] is int or int(data[kind]) < 0:
			return false
		fresh[kind] = int(data[kind])
	_moving = fresh
	changes += 1
	return true

# --- construction reservations -------------------------------------------------
## Added up once for all goods and kept until something changes: every machine asks for it, whatever it works with.
var _promised := {}
var _promised_at := -1
func site_reserved_total(kind: String) -> int:
	if _promised_at != changes:
		_promised_at = changes
		_promised = {}
		for id in _site_reserved:
			for good in _site_reserved[id]:
				_promised[good] = int(_promised.get(good, 0)) + int(_site_reserved[id][good])
	return int(_promised.get(kind, 0))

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
	changes += 1
	return true

## Give back whatever the site had not yet picked up.
func release_site(site_id: String) -> void:
	_site_reserved.erase(site_id)
	changes += 1

## Pick reserved goods up from a holder for the site (counts against its reservation).
func take_reserved(holder_id: String, kind: String, amount: int, site_id: String) -> int:
	if not _holders.has(holder_id) or not _site_reserved.has(site_id) or amount <= 0:
		return 0
	var promised := int(_site_reserved[site_id].get(kind, 0))
	var moved := _take(kind, mini(amount, promised), holder_id)
	if moved <= 0:
		return 0
	_site_reserved[site_id][kind] = promised - moved
	changes += 1
	return moved

## The hero delivered units from its own backpack: those units no longer need a reservation
## (reserved goods in holders stay available for other deliveries only if still needed).
func release_partial(site_id: String, kind: String, amount: int) -> void:
	if _site_reserved.has(site_id):
		_site_reserved[site_id][kind] = maxi(0, int(_site_reserved[site_id].get(kind, 0)) - amount)
		changes += 1

## Set more goods aside for a site whose promise was lost (a load brought back to a store, a store that fell).
## Never more than what is free to spend. Returns the units set aside.
func promise_more(site_id: String, kind: String, amount: int) -> int:
	if not _site_reserved.has(site_id):
		return 0
	var more := mini(amount, available(kind))
	if more <= 0:
		return 0
	_site_reserved[site_id][kind] = int(_site_reserved[site_id].get(kind, 0)) + more
	changes += 1
	return more

func site_reservations_snapshot() -> Dictionary:
	return _site_reserved.duplicate(true)

## Replace reservations from validated save data (each kind must not exceed stock).
func restore_site_reservations(data: Dictionary) -> bool:
	var sums := _zeros()
	for id in data:
		if not data[id] is Dictionary:
			return false
		for kind in data[id]:
			if not KINDS.has(kind) or not data[id][kind] is int or int(data[id][kind]) < 0:
				return false
			sums[kind] += int(data[id][kind])
	for kind in KINDS:
		if sums[kind] > stock_of(kind) + int(_moving[kind]):
			return false
	_site_reserved = data.duplicate(true)
	changes += 1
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
		var fresh := _zeros()
		for kind in KINDS:
			fresh[kind] = int(data[id]["stock"][kind])
		_replace_holder_stock(id, fresh)
	return true

## Place a legacy shared total: HQ first, overflow into depots in build order.
func load_shared_stock(stock: Dictionary) -> bool:
	var total := 0
	for kind in KINDS:
		total += int(stock.get(kind, 0))
	if total > storage_capacity:
		return false
	for id in _order:
		_replace_holder_stock(id, _zeros())
	for kind in KINDS:
		var left := int(stock.get(kind, 0))
		left -= _put(kind, left)
	return true

## Keep holder occupancy beside its stock so capacity checks do not scan every good.
func _change_holder_stock(id: String, kind: String, delta: int) -> void:
	_holders[id]["stock"][kind] += delta
	_holders[id]["total"] += delta
	_stock_by_kind.erase(kind)
	changes += 1
	_free_slots = -1

func _replace_holder_stock(id: String, stock: Dictionary) -> void:
	_holders[id]["stock"] = stock
	_holders[id]["total"] = _sum(stock)
	changes += 1
	_stock_by_kind.clear()
	_free_slots = -1

## Count one good without assembling a snapshot of every good.
func stock_of(kind: String) -> int:
	if _stock_by_kind.has(kind):
		return _stock_by_kind[kind]
	var total := 0
	for id in _order:
		var stock: Dictionary = _holders[id]["stock"]
		total += int(stock.get(kind, 0))
	if KINDS.has(kind):
		_stock_by_kind[kind] = total
	return total

## The roofs to try, the one somebody stands at first, then HQ and the others in the order they were built.
func _doors(first: String) -> Array:
	if first.is_empty() or first == HQ_ID or not _holders.has(first):
		return _order
	return [first] + _order.filter(func(id): return id != first)

## Add up to amount. Returns units placed.
func _put(kind: String, amount: int, first: String = "") -> int:
	var left := amount
	for id in _doors(first):
		if left == 0:
			break
		var room := mini(left, _room_under(id))
		if room > 0:
			_change_holder_stock(id, kind, room)
			left -= room
	return amount - left

## Remove up to amount. Returns units removed.
func _take(kind: String, amount: int, first: String = "") -> int:
	var left := maxi(0, amount)
	for id in _doors(first):
		if left == 0:
			break
		var have := mini(left, int(_holders[id]["stock"][kind]))
		if have > 0:
			_change_holder_stock(id, kind, -have)
			left -= have
	return amount - left

func cargo_total() -> int:
	return _sum(_cargo)

static func _sum(stack: Dictionary) -> int:
	var total := 0
	for kind in KINDS:
		total += int(stack[kind])
	return total

func stock_total() -> int:
	var total := 0
	for id in _order:
		total += holder_total(id)
	return total

func cargo_snapshot() -> Dictionary:
	return _cargo.duplicate()

func stock_snapshot() -> Dictionary:
	var snapshot := {}
	for kind in KINDS:
		snapshot[kind] = stock_of(kind)
	return snapshot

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

## Move backpack cargo into storage at a store's door. What finds no room stays in the backpack.
func deposit(holder_id: String = "", keep: Dictionary = {}) -> int:
	var moved := 0
	# Stable order: wood, scrap, food. `keep`: units of a kind that stay in the backpack
	# (goods the hero took out of storage to carry to a station, Phase 3).
	for kind in KINDS:
		var placed := _put(kind, maxi(0, int(_cargo[kind]) - int(keep.get(kind, 0))), holder_id)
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
	return _sum(_cache)

func cache_snapshot() -> Dictionary:
	return _cache.duplicate()

func cache_stock(kind: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var moved := maxi(0, mini(amount, mini(available(kind), cache_capacity - cache_total())))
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
			var removable := maxi(0, mini(amount, available(kind)))
			return _take(kind, removable)
		_: return 0
	var removed := maxi(0, mini(amount, int(stack[kind]) - floor_amount))
	stack[kind] -= removed
	return removed

func free_storage() -> int:
	if _free_slots < 0:
		_free_slots = 0
		for id in _order:
			_free_slots += _room_under(id)
	return _free_slots

func available(kind: String) -> int:
	if not KINDS.has(kind):
		return 0
	# Protected goods in a mover's hands still count against the reserve and the promises, but
	# never more than what physically sits in the holders can be spent.
	var physical := stock_of(kind)
	return maxi(0, mini(physical, physical + int(_moving[kind]) - int(reserves.get(kind,0)) - site_reserved_total(kind)))

## Somebody puts goods away at a store's door (any store when none is named).
func receive_worker(kind: String, amount: int, holder_id: String = "") -> int:
	if not KINDS.has(kind) or amount <= 0 or (holder_id != "" and not _holders.has(holder_id)):
		return 0
	return _put(kind, amount, holder_id)

## Units that left and came by `transact` since the game was opened (land, skills, gear, refunds): only for the figures of
## the In / Out page, so they are not saved.
var spent := {}
var given := {}

func transact(costs: Dictionary, rewards: Dictionary) -> bool:
	# Validate the complete net result before mutating. A spend cannot exceed the
	# protected reserve (or goods promised to construction sites), and rewards must fit.
	for key in costs.keys() + rewards.keys():
		if not KINDS.has(key):
			return false
		var cost: Variant = costs.get(key,0)
		var reward: Variant = rewards.get(key,0)
		if not cost is int or not reward is int or int(cost) < 0 or int(reward) < 0:
			return false
		if int(cost) > available(str(key)):
			return false
		if int(reward) > storage_capacity:
			return false
	var new_total := stock_total()
	for kind in KINDS:
		new_total += int(rewards.get(kind,0)) - int(costs.get(kind,0))
	if new_total < 0 or new_total > storage_capacity:
		return false
	# Spend first (HQ first), then store rewards; the whole change rolls back if any unit finds no room.
	var backup := {}
	for id in _order:
		backup[id] = (_holders[id]["stock"] as Dictionary).duplicate()
	for kind in KINDS:
		_take(kind, int(costs.get(kind,0)))
	for kind in KINDS:
		var wanted := int(rewards.get(kind,0))
		if _put(kind, wanted) != wanted:
			for id in backup:
				_replace_holder_stock(id, backup[id])
			return false
	for kind in costs:
		spent[kind] = int(spent.get(kind, 0)) + int(costs[kind])
	for kind in rewards:
		given[kind] = int(given.get(kind, 0)) + int(rewards[kind])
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
	# Raids only ever expose the three gathered goods (v0.20 behaviour, kept in Phase 2).
	for kind in RAW3:
		var exposed:=mini(available(kind),maxi(0,int(exposure.get(kind,available(kind)))))
		losses[kind]=floori(float(exposed)*rate)
	if not transact(losses,{}):
		return {}
	return losses
