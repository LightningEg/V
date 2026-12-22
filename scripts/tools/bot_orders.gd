extends RefCounted
## The part of the reference bot that plays village orders and skills (off unless `bot.orders` is set; trade
## mode only). It accepts orders, sends a Trader or carries the goods by hand, learns the cheapest skill that is
## open, and builds the machine that the next order or skill waits for. Like the rest of the bot it only sends
## commands and steers the hero. What it reaches is a measurement of a bot, not of a person.
const Layout = preload("res://scripts/core/world_layout.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Roles = preload("res://scripts/core/roles.gd")
const RAW := ["wood", "scrap", "food"]
## A town that keeps growing: this many houses, one after another whenever every bed is taken.
const MOST_HOUSES := 8
## A second machine for a good that stays short: one more for this many people.
const PEOPLE_PER_MACHINE := 15
## Never more Traders than one in this many people.
const PEOPLE_PER_TRADER := 5
## What a gift counts for when the prices of two skills are compared.
const GIFT_WORTH := 60
var bot
## false: always the cheapest open skill. true: the cheapest of the highest open row, so the town reaches the upper rows.
var climb := false
## What happened, in minutes: "make" -> [level 1, level 2, ..], skills [[minute, id]], orders [[minute, village, gifts]].
var levels := {"make": [], "gather": [], "fight": [], "trade": []}
var learned: Array = []
var orders: Array = []
var hero_given := 0
## Why the cheapest skill was not learned, reason -> decisions (one every 5 seconds).
var waits := {}
var _finished := {}
## The village the hero walks to with goods or to open its stall.
var _errand := ""
var _wants_goods: Array = []
## Goods put aside for the next skill, and for the next machine that is needed: nothing less urgent may use them.
var _skill_cost := {}
var _saving := {}
var _retry := {}
var _clear_day := -1

func _init(owner) -> void:
	bot = weakref(owner)

func _send(sim, command: Dictionary) -> bool:
	return bool(bot.get_ref()._send(sim, command).get("ok", false))

func _minute(sim) -> float:
	return sim.clock.seconds() / 60.0

## Every decision of the bot.
func act(sim) -> void:
	_watch(sim)
	if sim.clock.ticks % 50 != 0 or not sim.settlement.opening_complete(sim.faction.first_assigned):
		return
	_learn(sim)
	_orders(sim)
	_choose_recipes(sim)
	if sim.site_ids().size() < 2:
		_grow(sim)
	if bot.get_ref().clearing_state == "done" and sim.clock.day_index() >= _clear_day + 3:
		# Another nest, a few days after the last one.
		bot.get_ref().clearing_state = ""

func _watch(sim) -> void:
	for branch in levels:
		while levels[branch].size() < sim.skills.level(branch):
			levels[branch].append(_minute(sim))
	for id in sim.village_orders.finished:
		var n := int(sim.village_orders.finished[id])
		if n > int(_finished.get(id, 0)):
			_finished[id] = n
			orders.append([_minute(sim), id])
	if bot.get_ref().clearing_state != "done":
		_clear_day = sim.clock.day_index()

# --- skills ---------------------------------------------------------------------------------------
func _price(sim, perk: Dictionary) -> int:
	var total := 0
	for good in perk["cost"]:
		total += int(perk["cost"][good]) * int(sim.neighbors.goods_value.get(good, 1))
	for kind in perk["gifts"]:
		total += int(perk["gifts"][kind]) * GIFT_WORTH
	return total

func _before(sim, perk: Dictionary, other: Dictionary) -> bool:
	if other.is_empty():
		return true
	if climb and int(perk["tier"]) != int(other["tier"]):
		return int(perk["tier"]) > int(other["tier"])
	return _price(sim, perk) < _price(sim, other)

func _learn(sim) -> void:
	_wants_goods = []
	_skill_cost = {}
	if sim.skills.points() <= 0:
		_count("no star")
		return
	var best := {}
	var target := {}
	for branch in levels:
		for perk in sim.skills.view(branch)["perks"]:
			if perk["learned"] or perk["twin"]:
				continue
			if perk["block"] == "" and _before(sim, perk, best):
				best = perk
			if perk["block"] in ["goods", "gifts"] and _before(sim, perk, target):
				target = perk
	if climb and not best.is_empty() and not target.is_empty() and int(target["tier"]) >= 3 and int(best["tier"]) < 3 and sim.skills.points() < 2:
		best = {} # the last star waits for the upper rows
	if not best.is_empty():
		if _send(sim, {"cmd": "skills", "action": "learn", "id": best["id"]}):
			learned.append([_minute(sim), best["id"]])
	elif not target.is_empty():
		var short: Array = target["cost"].keys().filter(func(good): return int(target["have"][good]) < int(target["cost"][good]))
		_count("%s: %s" % [target["id"], "gifts" if short.is_empty() else "goods " + ", ".join(PackedStringArray(short))])
		_wants_goods = short
		_skill_cost = target["cost"]
	else:
		_count("nothing open")

func _count(why: String) -> void:
	waits[why] = int(waits.get(why, 0)) + 1

# --- orders ---------------------------------------------------------------------------------------
func _orders(sim) -> void:
	var town = sim.village_orders
	for id in town.open.keys():
		var view: Dictionary = town.view(id)
		if not view["accepted"]:
			# Far from anything the town makes: ask for another one, else take it.
			if int(view["swap_in"]) == 0 and view["lines"].any(func(row): return town.steps(row["good"]) > 2) and _send(sim, {"cmd": "order", "action": "swap", "id": id}):
				continue
			if _send(sim, {"cmd": "order", "action": "accept", "id": id, "on": true}):
				bot.get_ref().log.append("%.1f min: took the order of %s: %s for %d gifts" % [_minute(sim), id, ", ".join(PackedStringArray(view["lines"].map(func(row): return "%d %s" % [int(row["need"]), row["good"]]))), int(view["gifts"])])
			continue
		var status: Dictionary = view["status"]
		if status["kind"] in ["send", "make_trader"] and int(sim.job_counts()["trader"]) < maxi(1, sim.workers.size() / PEOPLE_PER_TRADER) + (1 if status["kind"] == "send" else 0):
			_send(sim, {"cmd": "order", "action": "route", "id": id, "trader": int(status["trader"])})

## Goods that need a skill (steel, furniture) are made only where the player chose them: one machine is switched
## while an order or a skill wants the good, or for good when the town has a second machine of that kind.
func _choose_recipes(sim) -> void:
	for r in sim.config["content"]["recipes"]["recipes"]:
		if not r.has("skill") or r.has("replaces") or not sim.skills.recipe_open(str(r["id"])):
			continue
		var good := str(r["outputs"].keys()[0])
		var kind: String = sim.village_orders._maker_of(str(r["station"]))
		var first := str(sim.settlement.spec(kind)["recipes"][0])
		if sim.config["content"]["recipes"]["recipes"].any(func(other): return str(other["id"]) == first and other["outputs"].has(good)):
			continue # only another way to make the same good
		var all: Array = sim.station_ids().filter(func(sid): return sim.stations[sid].kind == kind)
		var makers: Array = all.filter(func(sid): return sim.stations[sid].recipe_id == str(r["id"]))
		var wanted: bool = all.size() > 1 or sim.village_orders.wanted_goods().has(good) or _wants_goods.has(good)
		if wanted and makers.is_empty() and not all.is_empty():
			_send(sim, {"cmd": "jobs", "action": "recipe", "station": all.back(), "recipe": r["id"]})
		elif not wanted and not makers.is_empty():
			_send(sim, {"cmd": "jobs", "action": "recipe", "station": makers[0], "recipe": first})

## The hero's part: open the stalls one by one, and bring order goods by hand. INF = nothing to carry or open.
func hero_goal(sim) -> Vector3:
	var nb = sim.neighbors
	var here: String = nb.at_post()
	if here != "" and sim.village_orders.view(here).get("can_give", false):
		if _send(sim, {"cmd": "order", "action": "give", "id": here}):
			hero_given += 1
	if _errand != "" and nb.opened(_errand) and not _carries_for(sim, _errand):
		_errand = ""
	if _errand == "":
		for id in nb.order:
			if _carries_for(sim, id):
				_errand = id
				break
	if _errand == "" and sim.housing.settlement_tier != "survivors" and sim.inventory.cargo_total() == 0:
		if nb.hint_target() != "":
			_errand = nb.hint_target()
		elif sim.in_safe_zone() and _worth_a_walk(sim):
			_send(sim, {"cmd": "hero", "action": "fetch_order"})
	return nb.post(_errand) if _errand != "" else Vector3.INF

func _carries_for(sim, id: String) -> bool:
	return sim.village_orders.accepted(id) and sim.village_orders.open[id]["lines"].any(func(row): return int(sim.hero_fetch.get(row["good"], 0)) > 0 and int(row["done"]) < int(row["need"]))

## Half a bag, or the last goods of a line, and no Trader who does it.
func _worth_a_walk(sim) -> bool:
	var goods: Dictionary = sim.hero_work.order_goods(sim, sim.hero_work.storage_in_reach(sim))
	var total := 0
	for good in goods:
		total += int(goods[good])
	return total >= sim.inventory.cargo_capacity / 2 or goods.keys().any(func(good): return int(goods[good]) >= sim.village_orders.missing(good))

# --- the next building ----------------------------------------------------------------------------
func _afford(sim, cost: Dictionary) -> bool:
	return cost.keys().all(func(good): return sim.inventory.available(good) >= int(cost[good]) + int(_saving.get(good, 0)))

## The same for a machine that is needed now: what it lacks is saved for from here on.
func _afford_or_save(sim, cost: Dictionary) -> bool:
	if _afford(sim, cost):
		return true
	if _saving.is_empty() or _saving == _skill_cost:
		_saving = cost.duplicate()
	return false

## Goods the next skill lacks, with how many it needs: a Trader may buy them.
func to_buy() -> Dictionary:
	var out := {}
	for good in _wants_goods:
		out[good] = int(_skill_cost[good]) + 2
	return out

## One thing at a time: room to store, beds, the machine an order or skill waits for, then better machines.
func _grow(sim) -> void:
	var b = bot.get_ref()
	var town = sim.settlement
	if not b._settled(sim):
		return
	_saving = {}
	# An order waits: the Trading post comes before the rest of the build order.
	if not town.has_building("trading_post") and not sim.village_orders.open.is_empty() and _build(sim, "trading_post", 1):
		b.skip_planned("trading_post")
		return
	if sim.inventory.free_storage() < 30 and _build(sim, "warehouse", 3):
		return
	var free := 0
	for id in sim.housing.house_ids():
		free += sim.housing.free_beds(id)
	if free == 0 and sim.workers.size() < 24 and town.building_count("house") < MOST_HOUSES and _build(sim, "house", MOST_HOUSES):
		return
	# An order without a Trader and without a free trade: the Trading post first.
	if sim.village_orders.open.keys().any(func(id): return sim.village_orders.view(id)["status"]["kind"] == "bring"):
		for b2 in town.buildings:
			var level := int(b2.get("level", 1))
			if str(b2["kind"]) == "trading_post" and level < 2 and _afford_or_save(sim, town.cost("trading_post", level + 1)):
				if _send(sim, {"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": b2["anchor"]}):
					return
	var needed: Array = sim.village_orders.wanted_goods() + _wants_goods
	for good in _goods_to_make(sim):
		if _reach(sim, good, 0, needed.has(good)):
			return
	if _saving.is_empty():
		_saving = _skill_cost.duplicate()
	if free == 0 and town.building_count("house") < MOST_HOUSES and _build(sim, "house", MOST_HOUSES):
		return
	_upgrade(sim)

func _goods_to_make(sim) -> Array:
	var out: Array = sim.village_orders.wanted_goods()
	for good in _wants_goods + ["fuel", "medicine", "metal", "tools", "cloth", "bread", "bricks", "clothes", "components"]:
		if not out.has(good):
			out.append(good)
	return out

## Is one more machine of this kind useful? Only for a good somebody waits for, and with the people to run it.
func _enough(sim, kind: String, good: String, needed: bool) -> bool:
	var town = sim.settlement
	if town.sites.any(func(site): return str(site["kind"]) == kind):
		return true
	var count: int = town.building_count(kind)
	return count > 0 and not (needed and sim.inventory.available(good) < 4 and count < 1 + sim.workers.size() / PEOPLE_PER_MACHINE)

## Take one step towards making a good: its inputs first, then land, blueprint, building. True = something was sent.
func _reach(sim, good: String, depth: int, needed: bool) -> bool:
	if RAW.has(good) or depth > 5:
		return false
	var town = sim.settlement
	for r in sim.config["content"]["recipes"]["recipes"]:
		if not r["outputs"].has(good) or not sim.skills.recipe_open(str(r["id"])):
			continue
		var kind: String = sim.village_orders._maker_of(str(r["station"]))
		if kind == "" or _enough(sim, kind, good, needed):
			return false
		if not _tier_ok(sim, str(r["min_tier"])):
			return false
		for input in r["inputs"]:
			if _reach(sim, str(input), depth + 1, needed):
				return true
		if not sim.village_orders._land_for(kind):
			return _claim_for(sim, kind)
		if not town.has_blueprint(kind):
			return _send(sim, {"cmd": "strategy", "action": "buy_blueprint", "id": kind}) if _afford_or_save(sim, town.blueprint_cost(kind)) else false
		return _afford_or_save(sim, town.cost(kind)) and _build(sim, kind, 9)
	return false

func _tier_ok(sim, tier: String) -> bool:
	var tiers := ["survivors", "settlers", "engineers", "pioneers"]
	return tiers.find(sim.housing.settlement_tier) >= tiers.find(tier)

func _claim_for(sim, kind: String) -> bool:
	if not _afford_or_save(sim, sim.settlement.cost("claim")):
		return false
	for tag in sim.settlement.spec(kind).get("regions", []):
		for section in sim.settlement.region_sections(str(tag)):
			if sim.settlement.adjacent(section) and _send(sim, {"cmd": "strategy", "action": "claim", "cell": section}):
				return true
	return false

func _build(sim, kind: String, most: int) -> bool:
	var town = sim.settlement
	if town.planned_count(kind) >= most or not _afford(sim, town.cost(kind)) or int(_retry.get(kind, 0)) > sim.clock.ticks:
		return false
	var cell: Vector2i = bot.get_ref()._find_cell(sim, kind)
	if cell.x >= 0 and _send(sim, {"cmd": "strategy", "action": "place", "id": kind, "cell": cell, "rotated": false}):
		bot.get_ref().log.append("%.1f min: placed %s (orders)" % [_minute(sim), kind])
		return true
	# No room: more land, else wait a day.
	_retry[kind] = sim.clock.ticks + sim.clock.ticks_per_day
	if _afford(sim, town.cost("claim")):
		for section in town.owned.duplicate():
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if town.adjacent(section + d) and _send(sim, {"cmd": "strategy", "action": "claim", "cell": section + d}):
					_retry.erase(kind)
					return true
	return false

## The lowest machine, trading post or house that can be paid now goes one level up.
func _upgrade(sim) -> void:
	var town = sim.settlement
	var best := {}
	for b in town.buildings:
		var level := int(b.get("level", 1))
		if not (str(b["kind"]) in ["trading_post", "house"] or town.spec(b["kind"]).has("station")) or level >= town.max_level(b["kind"]):
			continue
		if (best.is_empty() or level < int(best.get("level", 1))) and _afford(sim, town.cost(b["kind"], level + 1)) and int(_retry.get(b["anchor"], 0)) <= sim.clock.ticks:
			best = b
	if not best.is_empty() and not _send(sim, {"cmd": "strategy", "action": "upgrade_building", "id": "", "cell": best["anchor"]}):
		_retry[best["anchor"]] = sim.clock.ticks + sim.clock.ticks_per_day

# --- report ---------------------------------------------------------------------------------------
func text(sim) -> String:
	var gifts := 0
	for kind in sim.village_orders.gifts:
		gifts += int(sim.village_orders.gifts[kind])
	var made := {"steel": 0, "furniture": 0}
	for station in sim.stations.values():
		for good in made:
			made[good] += int(station.produced.get(good, 0))
	return "t=%d orders %d, gifts owned %d %s, skills %d, stars free %d, xp %s, levels %s, made %s, people %d, tier %s, Traders %d, coins %d" % [roundi(_minute(sim)), orders.size(), gifts, str(sim.village_orders.gifts), learned.size(), sim.skills.points(), str(sim.skills.xp), str(sim.skills._levels), str(made), sim.workers.size(), sim.housing.settlement_tier, int(sim.job_counts()["trader"]), int(sim.neighbors.coins)]
