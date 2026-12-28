extends RefCounted
## FLOOR AND CEILING of every good (owner, 2026-12-27: "50 floor and 200 ceiling. I would rather the game calculates this
## as a % so basically automate it for me"). Nothing is sold below the floor; what is above the ceiling is sold by itself,
## never deeper. Building and machines use everything, below the floor too ("this does not mean that it cannot be used for
## production"), unless the player locks the floor of one good (job_board.safe {"floor": 1}).
## Both are shares of all storage, so they grow with it. The goods this town uses share ROOM of the storage between them,
## as jobs.raw_share and jobs.stock_share of balance.json say; the rest stays free, so the stores never jam. The player
## can set both for a good, in percent of all storage.
const Content = preload("res://scripts/core/content.gd")
const ROOM := 0.8
## 50 of 200.
const FLOOR_PART := 0.25
const RAW := ["wood", "scrap", "food"]
## A small store still leaves this much at home.
const LEAST := {true: 15, false: 4}
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## good -> {"floor": percent, "ceiling": percent}: what the player set, either or both.
var own: Dictionary = {}
## What is above the ceiling is sold by itself.
var sells := true
var _shares := {}
var _shares_of := []

func configure(world) -> void:
	_world_ref = weakref(world)
	own = {}
	sells = true
	_shares = {}
	_shares_of = []

## The weight of a good among the others.
func _weight(good: String) -> float:
	var jobs: Dictionary = sim.config["jobs"]
	return float(jobs["raw_share"].get(good, 0.0)) if RAW.has(good) else float(jobs.get("stock_share", {}).get(good, 0.03))

## Goods this town makes, works with or lives on.
func used() -> Dictionary:
	_look()
	return _shares["used"]

func _look() -> void:
	var now := [sim.settlement.revision, sim.stations.size(), sim.clock.day_index(), sim.settlement.blueprints.size(), sim.settlement.tier]
	if _shares_of == now:
		return
	_shares_of = now
	var goods := {}
	for good in RAW:
		goods[good] = true
	for st in sim.stations.values():
		for list in [st.recipe_in, st.recipe_out]:
			for good in list:
				goods[good] = true
	for good in sim.inventory.KINDS:
		if sim.job_board.home_use(good) > 0.0:
			goods[good] = true
	var sum := 0.0
	for good in goods:
		sum += _weight(good)
	var prices := {}
	for b in sim.config["content"]["buildings"]["buildings"]:
		var kind := str(b["id"])
		if not b.get("retired", false) and not sim.settlement.land.never(kind) and sim.settlement.has_blueprint(kind) and sim.settlement.unlock_rank(kind) <= Content.tier_rank(sim.settlement.tier):
			for good in b["levels"][0]["cost"]:
				prices[good] = maxi(int(prices.get(good, 0)), int(b["levels"][0]["cost"][good]))
	_shares = {"used": goods, "sum": sum, "prices": prices}

## The part of all storage a good may fill, 0-1. More than its own weight nobody gets, also where few goods are used.
func share(good: String) -> float:
	_look()
	var weight := _weight(good)
	return weight * minf(1.0, ROOM / maxf(0.01, float(_shares["sum"]) + (0.0 if _shares["used"].has(good) else weight)))

func ceiling(good: String) -> int:
	var row: Dictionary = own.get(good, {})
	if row.has("ceiling"):
		return ceili(float(sim.inventory.storage_capacity) * float(row["ceiling"]) / 100.0)
	return maxi(int(float(sim.inventory.storage_capacity) * share(good)), first_price(good))

## A small store still makes enough of a made good for the dearest building that can be put up: a town once stopped for good at
## 16 planks, four short of its first yard. Never more than a fifth of the store.
func first_price(good: String) -> int:
	_look()
	if RAW.has(good) or not _shares["prices"].has(good):
		return int(LEAST[false])
	return clampi(int(_shares["prices"][good]) + int(sim.inventory.reserves.get(good, 0)), int(LEAST[false]), maxi(int(LEAST[false]), sim.inventory.storage_capacity / 5))

func floor_of(good: String) -> int:
	var row: Dictionary = own.get(good, {})
	if row.has("floor"):
		return ceili(float(sim.inventory.storage_capacity) * float(row["floor"]) / 100.0)
	if sim.dealer.floors.has(good): # units, from before there were marks
		return int(sim.dealer.floors[good])
	var rule: Dictionary = sim.job_board.safe.get(good, {})
	if not rule.is_empty() and not rule.has("floor"):
		return sim.job_board.safe_of(good)
	if sim.dealer.floor_all >= 0:
		return sim.dealer.floor_all
	return mini(ceiling(good), maxi(ceili(float(ceiling(good)) * FLOOR_PART), int(LEAST[RAW.has(good)])))

## The ceiling in force: an amount set on the card of a machine ("Keep", in units) stands until the page changes it.
## -1 = no ceiling.
func top(good: String) -> int:
	return int(sim.job_board.max_stock[good]) if sim.job_board.max_stock.has(good) else ceiling(good)

func is_auto(good: String, mark: String) -> bool:
	if own.get(good, {}).has(mark):
		return false
	return not sim.job_board.max_stock.has(good) if mark == "ceiling" else not sim.dealer.floors.has(good) and sim.dealer.floor_all < 0 and (not sim.job_board.safe.has(good) or sim.job_board.safe[good].has("floor"))

## Everything of this good by itself again.
func automatic(good: String) -> Dictionary:
	own.erase(good)
	sim.job_board.max_stock.erase(good)
	sim.dealer.floors.erase(good)
	if sim.job_board.safe.has(good):
		sim.job_board.safe[good] = {"floor": 1}
	sim.job_board.forget()
	return {"ok": true, "reason": ""}

## Machines stand still when they reach the ceiling. While somebody takes what is above it they go on for so many loads
## more, or there would never be anything above it.
const LOADS_OVER := 2
func over(good: String) -> int:
	if not sold_over(good) or not sim.dealer.can_sell(good):
		return 0
	# The player may sell only what is above a higher number: they go on until there is something to sell.
	return LOADS_OVER * int(sim.config["workers"]["cargo"]) + maxi(0, int(sim.dealer.tops.get(good, 0)) - sim.job_board.stop_at(good))

## Units of it that are sold by themselves now. What use, plans, sites and orders want comes before (job_board.stop_at).
func spare(good: String) -> int:
	if not sold_over(good):
		return 0
	var line: int = sim.job_board.stop_at(good)
	return maxi(0, sim.inventory.stock_of(good) - line) if line >= 0 else 0

## Percent of all storage, for the page.
func percent(amount: int) -> int:
	return roundi(100.0 * float(amount) / maxf(1.0, float(sim.inventory.storage_capacity)))

## What is above the ceiling goes, unless the player keeps it.
func sold_over(good: String) -> bool:
	return sim.dealer.sells(good)

# --- what the player says ---------------------------------------------------------------------------------------
## `floor` and `ceiling` in percent of all storage, -1 = the game works it out. The other one gives way.
func set_mark(good: String, mark: String, value: int) -> Dictionary:
	if not sim.inventory.KINDS.has(good) or not mark in ["floor", "ceiling"] or value < -1 or value > 100:
		return {"ok": false, "reason": "Choose 0-100 % of storage."}
	var row: Dictionary = own.get(good, {}).duplicate()
	if value < 0:
		row.erase(mark)
	else:
		row[mark] = value
		var other := "ceiling" if mark == "floor" else "floor"
		var there := percent(ceiling(good) if mark == "floor" else floor_of(good))
		if there < value if mark == "floor" else there > value:
			row[other] = value
	if row.is_empty():
		own.erase(good)
	else:
		own[good] = row
	if mark == "ceiling":
		sim.job_board.max_stock.erase(good) # units, from before or from the card of a machine
	else:
		sim.dealer.floors.erase(good)
		if sim.job_board.safe.has(good): # still locked, at the new floor
			sim.job_board.safe[good] = {"floor": 1}
	sim.job_board.forget()
	return {"ok": true, "reason": ""}

## Locked: machines leave the floor alone as well (owner, 2026-12-26: "set a protection limit").
func lock(good: String, on: bool) -> Dictionary:
	if not sim.inventory.KINDS.has(good):
		return {"ok": false, "reason": "Unknown good."}
	if not on:
		sim.job_board.safe.erase(good)
	elif not sim.job_board.safe.has(good):
		sim.job_board.safe[good] = {"floor": 1}
	sim.job_board.forget()
	return {"ok": true, "reason": ""}

# --- save (optional field) ---------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"own": own.duplicate(true), "sells": sells} if not own.is_empty() or not sells else {}

static func valid_data(data: Variant, kinds: Array) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("own") is Dictionary or not data.get("sells") is bool:
		return false
	for good in data["own"]:
		var row: Variant = data["own"][good]
		if not kinds.has(good) or not row is Dictionary or row.is_empty():
			return false
		for mark in row:
			if not mark in ["floor", "ceiling"] or not row[mark] is int or row[mark] < 0 or row[mark] > 100:
				return false
	return true

func restore(data: Dictionary) -> void:
	own = (data.get("own", {}) as Dictionary).duplicate(true)
	sells = bool(data.get("sells", true))
	_shares_of = []
