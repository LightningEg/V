extends RefCounted
## P2 central HQ ledger, player cargo and bounded overflow. All stock changes go through transactions.
## All public reads return numbers or copies; deposits conserve units.

const KINDS := ["wood", "scrap", "food"]
var cargo_capacity: int
var storage_capacity: int
var treasury_capacity := 100
var _gold := 0
var _cargo := {"wood": 0, "scrap": 0, "food": 0}
var _stock := {"wood": 0, "scrap": 0, "food": 0}
var cache_capacity := 40
var _cache := {"wood": 0, "scrap": 0, "food": 0}
var reserves := {"wood": 0, "scrap": 0, "food": 0}
var _deposited := {"wood": 0, "scrap": 0, "food": 0}

func _init(carry: int = 20, storage: int = 80, initial: Dictionary = {}, treasury: int = 100) -> void:
	treasury_capacity = maxi(0,treasury)
	cargo_capacity = maxi(0, carry)
	storage_capacity = maxi(0, storage)
	for kind in KINDS:
		var amount := clampi(int(initial.get(kind, 0)), 0, storage_capacity - stock_total())
		_stock[kind] = amount
	_gold = clampi(int(initial.get("gold",0)),0,treasury_capacity)

func cargo_total() -> int:
	return int(_cargo["wood"]) + int(_cargo["scrap"]) + int(_cargo["food"])

func stock_total() -> int:
	return int(_stock["wood"]) + int(_stock["scrap"]) + int(_stock["food"])

func cargo_snapshot() -> Dictionary:
	return _cargo.duplicate()

func stock_snapshot() -> Dictionary:
	return _stock.duplicate()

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

func deposit() -> int:
	var moved := 0
	# Stable order: wood, scrap, food. Overflow remains in cargo.
	for kind in KINDS:
		var amount := mini(int(_cargo[kind]), free_storage())
		_cargo[kind] = int(_cargo[kind]) - amount
		_stock[kind] = int(_stock[kind]) + amount
		_deposited[kind] = int(_deposited[kind]) + amount
		moved += amount
	return moved

func cache_total() -> int:
	return int(_cache["wood"]) + int(_cache["scrap"]) + int(_cache["food"])

func cache_snapshot() -> Dictionary:
	return _cache.duplicate()

func cache_stock(kind: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var moved := maxi(0, mini(amount, mini(int(_stock[kind]) - int(reserves.get(kind, 0)), cache_capacity - cache_total())))
	_stock[kind] -= moved
	_cache[kind] += moved
	return moved

func recover_cache(kind: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var moved := maxi(0, mini(amount, mini(int(_cache[kind]), storage_capacity - stock_total())))
	_cache[kind] -= moved
	_stock[kind] += moved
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
			stack = _stock
			floor_amount = int(reserves.get(kind, 0))
		_: return 0
	var removed := maxi(0, mini(amount, int(stack[kind]) - floor_amount))
	stack[kind] -= removed
	return removed

func gold() -> int:
	return _gold

func free_storage() -> int:
	return maxi(0, storage_capacity - stock_total())

func available(kind: String) -> int:
	if kind == "gold":
		return _gold
	if not KINDS.has(kind):
		return 0
	return maxi(0, int(_stock[kind]) - int(reserves.get(kind,0)))

func receive_worker(kind: String, amount: int) -> int:
	if not KINDS.has(kind) or amount <= 0:
		return 0
	var moved := mini(amount, free_storage())
	_stock[kind] += moved
	return moved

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
	for kind in KINDS:
		_stock[kind] += int(rewards.get(kind,0)) - int(costs.get(kind,0))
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
