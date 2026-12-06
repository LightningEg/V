extends RefCounted
## P1-only physical stock and cargo. P2 replaces stock side with full ledger.
## All public reads return numbers or copies; deposits conserve units.

const KINDS := ["wood", "scrap", "food"]
var cargo_capacity: int
var storage_capacity: int
var _cargo := {"wood": 0, "scrap": 0, "food": 0}
var _stock := {"wood": 0, "scrap": 0, "food": 0}
var cache_capacity := 40
var _cache := {"wood": 0, "scrap": 0, "food": 0}
var reserves := {"wood": 0, "scrap": 0, "food": 0}
var _deposited := {"wood": 0, "scrap": 0, "food": 0}

func _init(carry: int = 20, storage: int = 80, initial: Dictionary = {}) -> void:
	cargo_capacity = maxi(0, carry)
	storage_capacity = maxi(0, storage)
	for kind in KINDS:
		var amount := clampi(int(initial.get(kind, 0)), 0, storage_capacity - stock_total())
		_stock[kind] = amount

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
		var amount := mini(int(_cargo[kind]), storage_capacity - stock_total())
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
