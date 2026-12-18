extends RefCounted
## Stage 3 · M5-01 (master 4.13, U10/U30): the Ambitions board. Three cards are open at a time, drawn from the
## R1 templates (#1, 3-10, 17 in balance.json "ambitions") whose requirement the town meets. A card never
## expires and can be swapped for another at any time (the swapped card goes back to the pool). Each template
## pays once, in coins or friendship, the moment its goal is met. The board opens when the goal row reaches the
## first tier step (the world sends {cmd: "ambitions", action: "start"} once the teaching steps are done), and
## at the latest when the town reaches Settlers.
##
## Progress counts from the moment a card is drawn (planks made, goods sold at a stall, forest land claimed,
## days with every house supplied), so a swapped-back card starts again. Goals that are a state of the town
## (a sawmill near the trees, a village found, a tier, a route) are met whenever that state holds.
## Saved as the top-level "ambitions" record (session_save v31).
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const TIERS := ["survivors", "settlers", "engineers", "pioneers"]
## Home sections that hold trees (Timber reserve, Woodland); valley sections of type "forest" count too.
const HOME_FOREST := [Vector2i(0, 0), Vector2i(0, 1)]
## Progress is checked this often (ticks); day goals are checked at dawn.
const CHECK_EVERY := 10
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
var templates: Array = []
var active := false
## Open cards in slot order: {id, base, streak, winter, sold}.
var open: Array = []
## Template ids already paid.
var done: Array = []
## Goods the hero sold at each village's stall (village id -> units), counted from the board's start.
var sold: Dictionary = {}
## Draw counter: which of the eligible templates the next draw takes (deterministic, no RNG).
var draws := 0
## The town has seen an autumn (template #10's requirement).
var autumn := false

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config.get("ambitions", {})
	templates = cfg.get("templates", [])

static func default_data() -> Dictionary:
	return {"active": false, "open": [], "done": [], "sold": {}, "draws": 0, "autumn": false}

func template(id: int) -> Dictionary:
	for t in templates:
		if int(t["id"]) == id:
			return t
	return {}

func open_count() -> int:
	return int(cfg.get("open", 3))

# --- requirements and progress ---------------------------------------------------------------------
static func tier_rank(tier: String) -> int:
	return TIERS.find(tier)

func _tier_at_least(tier: String) -> bool:
	return tier_rank(str(sim.housing.settlement_tier)) >= tier_rank(tier)

func _village_found() -> bool:
	var nb = sim.neighbors
	for id in nb.order:
		if nb.is_valley(id) and nb.found(id):
			return true
	return false

func _house_count() -> int:
	var n := 0
	for id in sim.housing.house_ids():
		if str(sim.housing.building_of(id)["kind"]) == "house":
			n += 1
	return n

func requirement_met(t: Dictionary) -> bool:
	match str(t.get("requires", "start")):
		"start":
			return true
		"sawmill":
			return sim.settlement.has_building("sawmill")
		"village":
			return _village_found()
		"claimed":
			return sim.settlement.owned.size() > 1
		"settlers":
			return _tier_at_least("settlers")
		"trading_post":
			return sim.settlement.has_building("trading_post")
		"houses_2":
			return _house_count() >= 2
		"autumn":
			return autumn
	return false

static func is_forest(s: Vector2i) -> bool:
	if HOME_FOREST.has(s):
		return true
	return Valley.OUTER.has(s) and str(Valley.OUTER[s][1]) == "forest"

func forest_owned() -> int:
	var n := 0
	for s in sim.settlement.owned:
		if is_forest(s):
			n += 1
	return n

func sold_total() -> int:
	var n := 0
	for id in sold:
		n += int(sold[id])
	return n

## Walking seconds from a sawmill to the nearest tree that still holds wood (straight line at worker speed).
func sawmill_walk_seconds() -> float:
	var speed: float = maxf(0.1, float(sim.config["workers"]["speed"]))
	var best := INF
	for sid in sim.station_ids():
		if not str(sid).begins_with("sawmill"):
			continue
		var p: Vector3 = sim.stations[sid].point
		for nid in sim.fields.order:
			var node: Dictionary = sim.fields.nodes[nid]
			if str(node["kind"]) != "wood" or int(node["units"]) <= 0:
				continue
			best = minf(best, Rules.planar_delta(p, node["point"]).length() / speed)
	return best

## Base value of a counting goal when its card is drawn.
func _base_for(t: Dictionary) -> int:
	match str(t["goal"]):
		"make":
			return int(sim.facts.totals_made().get(str(t["good"]), 0))
		"stall_sell":
			return sold_total()
		"claim_forest":
			return forest_owned()
	return 0

func progress(card: Dictionary) -> int:
	var t := template(int(card["id"]))
	if t.is_empty():
		return 0
	match str(t["goal"]):
		"sawmill_near_trees":
			return 1 if sawmill_walk_seconds() <= float(t["walk_seconds"]) else 0
		"make":
			return maxi(0, int(sim.facts.totals_made().get(str(t["good"]), 0)) - int(card["base"]))
		"find_village":
			return 1 if _village_found() else 0
		"stall_sell":
			return maxi(0, sold_total() - int(card["base"]))
		"claim_forest":
			return maxi(0, forest_owned() - int(card["base"]))
		"tier":
			return 1 if _tier_at_least(str(t["tier"])) else 0
		"route":
			for r in sim.neighbors.routes:
				if int(r["trader_id"]) >= 0:
					return 1
			return 0
		"houses_supplied_days":
			return int(card["streak"])
		"winter_fuel":
			return 1 if int(card["winter"]) == 2 else 0
	return 0

func target(card: Dictionary) -> int:
	return int(template(int(card["id"])).get("target", 1))

static func reward_text(t: Dictionary) -> String:
	var reward: Dictionary = t.get("reward", {})
	if reward.has("coins"):
		return "%d coins" % int(reward["coins"])
	return "+%d friendship" % int(reward.get("friendship", 0))

# --- the board ---------------------------------------------------------------------------------------
func _new_card(id: int) -> Dictionary:
	return {"id": id, "base": _base_for(template(id)), "streak": 0, "winter": 0, "sold": sold.duplicate()}

func _open_ids() -> Array:
	return open.map(func(c): return int(c["id"]))

## Template ids a draw may take now, in template order.
func eligible(exclude: Array = []) -> Array:
	var out: Array = []
	var taken := _open_ids()
	for t in templates:
		var id := int(t["id"])
		if done.has(id) or taken.has(id) or exclude.has(id):
			continue
		if requirement_met(t):
			out.append(id)
	return out

func _draw(exclude: Array = []) -> int:
	var pool := eligible(exclude)
	if pool.is_empty():
		return -1
	var id: int = int(pool[draws % pool.size()])
	draws += 1
	return id

func _fill() -> void:
	while open.size() < open_count():
		var id := _draw()
		if id < 0:
			return
		open.append(_new_card(id))

func start() -> Dictionary:
	if active:
		return {"ok": true, "reason": ""}
	active = true
	_fill()
	sim.emit_event({"type": "ambitions_open"})
	return {"ok": true, "reason": "Ambitions are open (tap the goal row)."}

## Swap the card in a slot for another one the town can take now. Never expires anything.
func swap(slot: int) -> Dictionary:
	if not active:
		return {"ok": false, "reason": "Ambitions open after the first steps."}
	if slot < 0 or slot >= open.size():
		return {"ok": false, "reason": "No ambition there."}
	var old := int(open[slot]["id"])
	var id := _draw([old])
	if id < 0:
		return {"ok": false, "reason": "No other ambition is open to you yet."}
	open[slot] = _new_card(id)
	return {"ok": true, "reason": "New ambition: %s" % str(template(id)["text"])}

## The village a friendship reward goes to: where the most goods were sold since the card was drawn,
## else the first village found.
func _reward_village(card: Dictionary) -> String:
	var best := ""
	var most := 0
	var base: Dictionary = card.get("sold", {})
	for id in sim.neighbors.order:
		var n := int(sold.get(id, 0)) - int(base.get(id, 0))
		if n > most:
			most = n
			best = str(id)
	if best == "":
		for id in sim.neighbors.order:
			if sim.neighbors.is_valley(id) and sim.neighbors.found(id):
				return str(id)
	return best

func _complete(slot: int) -> void:
	var card: Dictionary = open[slot]
	var t := template(int(card["id"]))
	var reward: Dictionary = t.get("reward", {})
	var village := ""
	if reward.has("coins"):
		sim.neighbors.coins += int(reward["coins"])
	elif reward.has("friendship"):
		village = _reward_village(card)
		if village != "":
			sim.neighbors.add_friendship(village, int(reward["friendship"]))
	done.append(int(card["id"]))
	var next := _draw()
	if next >= 0:
		open[slot] = _new_card(next)
	else:
		open.remove_at(slot)
	sim.emit_event({"type": "ambition_done", "id": int(t["id"]), "text": str(t["text"]), "reward": reward_text(t), "village": village})

## Every CHECK_EVERY ticks: open the board at Settlers at the latest, pay finished cards, refill.
func tick() -> void:
	if sim.clock.ticks % CHECK_EVERY != 0:
		return
	if not autumn and str(sim.clock.season()) in ["autumn", "winter"]:
		autumn = true
	if not active:
		if _tier_at_least("settlers"):
			start()
		return
	var slot := 0
	while slot < open.size():
		if progress(open[slot]) >= target(open[slot]):
			_complete(slot)
			continue
		slot += 1
	_fill()

## At dawn: streaks of days with every house supplied, and the winter with fuel to spare.
func on_day() -> void:
	if not active:
		return
	var houses := 0
	var all_supplied := true
	for id in sim.housing.house_ids():
		if str(sim.housing.building_of(id)["kind"]) != "house":
			continue
		houses += 1
		if not sim.housing.supplied(id):
			all_supplied = false
	var winter: bool = str(sim.clock.season()) == "winter"
	var fuel := int(sim.inventory.stock_snapshot().get("fuel", 0))
	for card in open:
		match str(template(int(card["id"])).get("goal", "")):
			"houses_supplied_days":
				card["streak"] = int(card["streak"]) + 1 if houses >= 2 and all_supplied else 0
			"winter_fuel":
				# 0 = no winter yet, 1 = in a winter with fuel every dawn, -1 = ran out this winter, 2 = done.
				if winter:
					if int(card["winter"]) == 0:
						card["winter"] = 1
					if fuel <= 0:
						card["winter"] = -1
				elif int(card["winter"]) == 1:
					card["winter"] = 2
				elif int(card["winter"]) == -1:
					card["winter"] = 0

## Stall sales by the hero (not Traders or visitors) count for "Sell 10 goods at a stall".
func on_event(event: Dictionary) -> void:
	if str(event.get("type", "")) != "neighbor_trade" or event.has("worker") or event.has("visitor") or not event.has("qty"):
		return
	var qty := int(event["qty"])
	if qty < 0:
		var id := str(event.get("id", ""))
		sold[id] = int(sold.get(id, 0)) - qty

## Card rows for the goal card: {slot, id, text, progress, target, reward}.
func rows() -> Array:
	var out: Array = []
	for i in range(open.size()):
		var card: Dictionary = open[i]
		var t := template(int(card["id"]))
		out.append({"slot": i, "id": int(card["id"]), "text": str(t.get("text", "")), "progress": mini(progress(card), target(card)), "target": target(card), "reward": reward_text(t)})
	return out

# --- save --------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"active": active, "open": open.duplicate(true), "done": done.duplicate(), "sold": sold.duplicate(), "draws": draws, "autumn": autumn}

static func _int(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or (v is float and fmod(v, 1.0) == 0.0)) and int(v) >= lo and int(v) <= hi

static func _sold_ok(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	for k in d:
		if not k is String or not _int(d[k], 0, 1000000000):
			return false
	return true

## The record is checked before anything is restored. `ids` are the template ids of this build.
static func valid_data(record: Variant, ids: Array, open_max: int = 3) -> bool:
	if not record is Dictionary:
		return false
	if not record.get("active") is bool or not record.get("autumn") is bool or not _int(record.get("draws"), 0, 1000000000):
		return false
	if not record.get("done") is Array or not record.get("open") is Array or record["open"].size() > open_max:
		return false
	var seen := {}
	for id in record["done"]:
		if not _int(id, 0, 999) or not ids.has(int(id)) or seen.has(int(id)):
			return false
		seen[int(id)] = true
	for card in record["open"]:
		if not card is Dictionary or not _int(card.get("id"), 0, 999) or not ids.has(int(card["id"])) or seen.has(int(card["id"])):
			return false
		seen[int(card["id"])] = true
		if not _int(card.get("base"), 0, 1000000000) or not _int(card.get("streak"), 0, 100000) or not _int(card.get("winter"), -1, 2) or not _sold_ok(card.get("sold")):
			return false
	if not record["open"].is_empty() and not record["active"]:
		return false
	return _sold_ok(record.get("sold"))

func restore(record: Dictionary) -> bool:
	var ids: Array = templates.map(func(t): return int(t["id"]))
	if not valid_data(record, ids, open_count()):
		return false
	active = bool(record["active"])
	autumn = bool(record["autumn"])
	draws = int(record["draws"])
	done = (record["done"] as Array).map(func(v): return int(v))
	open = []
	for card in record["open"]:
		var sold_base := {}
		for k in card["sold"]:
			sold_base[str(k)] = int(card["sold"][k])
		open.append({"id": int(card["id"]), "base": int(card["base"]), "streak": int(card["streak"]), "winter": int(card["winter"]), "sold": sold_base})
	sold = {}
	for k in record["sold"]:
		sold[str(k)] = int(record["sold"][k])
	return true
