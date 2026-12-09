extends RefCounted
## Save migration for building kinds the owner retired (the fishery in v14; lamp posts follow with M0-02).
## Works on the raw save dictionary before it is validated: every retired building and unfinished
## site is removed, everything it cost (all levels) and everything it held goes back into
## storage. Nothing is deleted: what does not fit in a holder goes to the cache, and what does
## not fit there either raises the cache limit for this save (the card's "over the cap" rule).
## Workers that were heading for a removed building drop that errand and keep their cargo.
const Ledger = preload("res://scripts/core/slice_inventory.gd")

## table: kind -> {"levels": [cost per level], "fuel_good": "fuel" (optional lamp stock)}
## Returns {"removed": n, "refund": {good: n}}.
static func retire(data: Dictionary, table: Dictionary) -> Dictionary:
	var refund := {}
	var removed := 0
	var gone_ids: Array = []
	var gone_sites: Array = []
	var kept_buildings: Array = []
	for record in data.get("buildings", []):
		var kind := str(record.get("kind", "")) if record is Dictionary else ""
		if not table.has(kind):
			kept_buildings.append(record)
			continue
		removed += 1
		var anchor: Vector2i = record["anchor"]
		gone_ids.append("%s_%d_%d" % [kind, anchor.x, anchor.y])
		var levels: Array = table[kind]["levels"]
		for level in range(mini(int(record.get("level", 1)), levels.size())):
			_add(refund, levels[level])
		_add(refund, _held_by_station(data, gone_ids[-1]))
		_add(refund, _held_by_lamp(data, gone_ids[-1]))
	data["buildings"] = kept_buildings
	var kept_sites: Array = []
	for record in data.get("sites", []):
		var kind := str(record.get("kind", "")) if record is Dictionary else ""
		if not table.has(kind):
			kept_sites.append(record)
			continue
		removed += 1
		var anchor: Vector2i = record["anchor"]
		var site_id := "upgrade_%s_%d_%d_L%d" % [kind, anchor.x, anchor.y, int(record.get("level_to", 1))] if record.get("upgrade", false) == true else "site_%s_%d_%d" % [kind, anchor.x, anchor.y]
		gone_sites.append(site_id)
		var state: Variant = record.get("state", {})
		if state is Dictionary and state.get("delivered") is Dictionary:
			_add(refund, state["delivered"])
	if data.get("sites") is Array:
		data["sites"] = kept_sites
	var ledger: Variant = data.get("ledger")
	if ledger is Dictionary and ledger.get("site_reserved") is Dictionary:
		for id in gone_sites:
			ledger["site_reserved"].erase(id)
	if data.get("stations") is Dictionary:
		for id in gone_ids:
			data["stations"].erase(id)
	if data.get("daynight") is Dictionary and data["daynight"].get("lamps") is Dictionary:
		for id in gone_ids:
			data["daynight"]["lamps"].erase(id)
	_clear_errands(data, gone_ids + gone_sites)
	_store(data, refund)
	return {"removed": removed, "refund": refund}

static func _add(into: Dictionary, goods: Variant) -> void:
	if not goods is Dictionary:
		return
	for good in goods:
		var amount: Variant = goods[good]
		if amount is int and int(amount) > 0:
			into[str(good)] = int(into.get(str(good), 0)) + int(amount)

static func _held_by_station(data: Dictionary, id: String) -> Dictionary:
	var held := {}
	var record: Variant = data.get("stations", {}).get(id) if data.get("stations") is Dictionary else null
	if record is Dictionary:
		_add(held, record.get("input"))
		_add(held, record.get("output"))
	return held

static func _held_by_lamp(data: Dictionary, id: String) -> Dictionary:
	var held := {}
	var lamps: Variant = data["daynight"].get("lamps") if data.get("daynight") is Dictionary else null
	if lamps is Dictionary and lamps.get(id) is Dictionary and int(lamps[id].get("fuel", 0)) > 0:
		held["fuel"] = int(lamps[id]["fuel"])
	return held

## Workers drop errands that name a removed building or site (their cargo stays with them and
## goes home through the normal return path).
static func _clear_errands(data: Dictionary, ids: Array) -> void:
	if ids.is_empty() or not data.get("workers") is Array:
		return
	for worker in data["workers"]:
		if not worker is Dictionary:
			continue
		var touched := false
		if str(worker.get("drop", "")) in ids:
			worker["drop"] = ""
			touched = true
		if str(worker.get("workplace", "")) in ids:
			worker["workplace"] = ""
		if _mentions(worker.get("job"), ids):
			worker["job"] = {}
			touched = true
		if _mentions(worker.get("route_def"), ids):
			worker["route_def"] = {}
		if touched:
			worker["route"] = []
			worker["route_fresh"] = false
			worker["state"] = "returning" if int(worker.get("cargo", 0)) > 0 else "waiting"
			worker["task"] = "" if worker.get("task", "") in ["builder"] else worker.get("task", "")

static func _mentions(value: Variant, ids: Array) -> bool:
	if value is Dictionary:
		for key in value:
			if _mentions(value[key], ids):
				return true
	elif value is String:
		return value in ids
	return false

## Put the refund into storage: HQ first, then depots, then the cache (limit raised if needed).
static func _store(data: Dictionary, refund: Dictionary) -> void:
	if refund.is_empty():
		return
	var ledger: Variant = data.get("ledger")
	if not ledger is Dictionary or not ledger.get("holders") is Dictionary or not ledger.get("stock") is Dictionary:
		return
	var order: Array = [Ledger.HQ_ID]
	for id in ledger["holders"]:
		if id != Ledger.HQ_ID:
			order.append(id)
	var left := refund.duplicate()
	for id in order:
		var holder: Variant = ledger["holders"].get(id)
		if not holder is Dictionary or not holder.get("stock") is Dictionary:
			continue
		var used := 0
		for good in holder["stock"]:
			used += int(holder["stock"][good])
		var room := int(holder.get("capacity", 0)) - used
		for good in left.keys():
			var moved := mini(int(left[good]), maxi(room, 0))
			if moved <= 0:
				continue
			holder["stock"][good] = int(holder["stock"].get(good, 0)) + moved
			ledger["stock"][good] = int(ledger["stock"].get(good, 0)) + moved
			left[good] = int(left[good]) - moved
			room -= moved
	for good in left:
		if int(left[good]) <= 0:
			continue
		if not ledger.get("cache") is Dictionary:
			ledger["cache"] = {}
		ledger["cache"][good] = int(ledger["cache"].get(good, 0)) + int(left[good])
