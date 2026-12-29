extends RefCounted
## "What's needed from me" (owner, 2026-12-22): everything in the town that is stuck right now, each with one
## plain way out. Facts only and pull-based (free play stays the default): nothing here sets a goal, changes the
## game or fixes itself. Shown as Town → Needs, with their number on the HUD chip and marks on the mini map.
## A row: {key, text, fix, rank, good?, open? (a tab), act? ("store"), point?}. Lower rank = more urgent.
const ProductionMap = preload("res://scripts/core/production_map.gd")
const WhyChain = preload("res://scripts/ui/why_chain.gd")
const SiteCard = preload("res://scripts/ui/site_card.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const ALL_WELL := "Nothing is stuck. Your town is running."
## Short pauses are normal (a Hauler is on the way): a row about waiting shows only after this long.
const SETTLE_SECONDS := 12.0
const NEARLY_FULL := 0.9
const WINTER_DAYS := 3
## Ammo is low below this many shots for each tower and Guard with a gun: not one small attack long.
const SHOTS := 6
## key -> tick it was first seen.
var _since: Dictionary = {}
var _rows: Array = []
var _tick := -1000

## The rows to show now. Reading every machine and house takes over a millisecond, so the chip and the mini map look
## every 2 seconds (`max_age` in ticks); the open list twice a second.
func rows(sim, max_age := 20) -> Array:
	var now: int = sim.clock.ticks
	if now >= _tick and (now - _tick < max_age or (max_age >= 20 and not _round.is_empty())):
		return _rows
	if now < _tick:
		_since.clear()
	_keep(sim, collect(sim))
	return _rows

func _keep(sim, found: Array) -> void:
	var now: int = sim.clock.ticks
	_tick = now
	_round.clear()
	var seen := {}
	_rows = []
	var wait := int(SETTLE_SECONDS / sim.clock.step_seconds)
	for row in found:
		var key := str(row["key"])
		seen[key] = true
		if not _since.has(key):
			_since[key] = now
		if bool(row.get("now", false)) or now - int(_since[key]) >= wait:
			_rows.append(row)
	for key in _since.keys():
		if not seen.has(key):
			_since.erase(key)

func clear() -> void:
	_since.clear()
	_rows = []
	_tick = -1000
	_round.clear()

## The same for the running game, a small part in each call: reading the whole town at once took longer than a third
## of a frame. The rows change when the round is complete, every `max_age` ticks.
var _round: Array = [] # what is still to be read: [callable, the station or nothing]
var _found: Array = []
func look(sim, max_age := 15) -> void:
	if _round.is_empty():
		var now: int = sim.clock.ticks
		if now >= _tick and now - _tick < max_age:
			return
		if now < _tick:
			_since.clear()
		_found = []
		_round = PARTS.map(func(part): return [part, null])
		var book := {"groups": {}, "counts": {}, "saving": {}, "known": {}, "idle": {}}
		_round.append(["count_people", book])
		_round.append(["count_wishes", book])
		for id in sim.station_ids():
			_round.append(["one_station", [id, book]])
		_round.append(["station_rows", book])
		_round.append(["_people", null])
	var part: Array = _round.pop_front()
	while part[0] == "one_station" and (not sim.stations.has(part[1][0]) or str(sim.stations[part[1][0]].state) == "working"):
		part = _round.pop_front() # nothing to say about it
	sim.job_board.begin_step()
	match part[0]:
		"one_station":
			_one_station(sim, sim.stations[part[1][0]], _found, part[1][1])
		"_houses":
			for row in _short_homes(sim):
				_round.push_front(["home_row", row])
		"home_row":
			if sim.settlement.buildings.has(part[1][2]):
				_home_row(sim, part[1], _found)
		"count_people":
			part[1]["counts"] = sim.job_board.town_counts()
		"count_wishes":
			part[1]["saving"].merge(sim.job_board.pending_need())
		"station_rows":
			_station_rows(part[1], _found)
		_:
			call(part[0], sim, _found)
	sim.job_board.end_step()
	if _round.is_empty():
		_sort(_found)
		_keep(sim, _found)

## The list on the screen is older than two seconds and the next one is not ready yet.
func late(sim) -> bool:
	return not _round.is_empty() and sim.clock.ticks - _tick > 20

const PARTS := ["_storage", "_powers", "_weapons", "_houses", "_winter", "_sites", "_plans"]

static func _sort(out: Array) -> void:
	out.sort_custom(func(a, b): return int(a["rank"]) < int(b["rank"]) or (int(a["rank"]) == int(b["rank"]) and str(a["key"]) < str(b["key"])))

## Everything stuck at this moment, most urgent first.
static func collect(sim) -> Array:
	var out: Array = []
	# Nothing changes while the list is made, so the town's demand figures are worked out once for all rows.
	sim.job_board.begin_step()
	_storage(sim, out)
	_weapons(sim, out)
	_houses(sim, out)
	_winter(sim, out)
	_sites(sim, out)
	_plans(sim, out)
	_stations(sim, out)
	_people(sim, out)
	sim.job_board.end_step()
	_sort(out)
	return out

static func _good(sim, good: String) -> String:
	return ProductionMap.good_name(sim.config["content"], good).to_lower()

static func _bname(sim, kind: String) -> String:
	return ProductionMap.building_name(sim.config["content"], kind)

static func _storage(sim, out: Array) -> void:
	var used: int = sim.inventory.stock_total()
	var cap: int = sim.inventory.storage_capacity
	if used >= cap:
		out.append({"key": "storage", "text": "Storage is full (%d/%d)" % [used, cap], "fix": "Build a Warehouse, or spend some goods", "rank": 0, "act": "store", "now": true})
	elif float(used) >= NEARLY_FULL * float(cap):
		out.append({"key": "storage_soon", "text": "Storage is nearly full (%d/%d)" % [used, cap], "fix": "A Warehouse adds room for %d" % int(sim.settlement.level_spec("warehouse", 1)["capacity"]), "rank": 60, "act": "store", "now": true})

static func _houses(sim, out: Array) -> void:
	for row in _short_homes(sim):
		_home_row(sim, row, out)

## [[good, homes without it, one of them], ...]
static func _short_homes(sim) -> Array:
	var short := {}
	var where := {}
	for b in sim.settlement.buildings:
		if not sim.housing.is_house(b):
			continue
		var id: String = sim.housing.house_id(b)
		if sim.housing.residents_of(id).is_empty():
			continue
		var need: Dictionary = sim.housing.daily_need(b)
		for good in need:
			if sim.housing.supply_count(id, str(good)) < int(need[good]):
				short[good] = int(short.get(good, 0)) + 1
				where[good] = b
	return short.keys().map(func(good): return [str(good), int(short[good]), where[good]])

static func _home_row(sim, short: Array, out: Array) -> void:
	var good: String = short[0]
	var n: int = short[1]
	out.append({"key": "house:" + good, "text": "%d home%s short of %s" % [n, " is" if n == 1 else "s are", _good(sim, good)], "fix": _fix_for(sim, good, WhyChain.house(sim, short[2])), "rank": 10, "good": good, "point": short[2]["access"]})

## One way to get more of a good: carry it when there is some, otherwise make or gather it.
static func _fix_for(sim, good: String, chain: Dictionary = {}) -> String:
	if int(sim.inventory.stock_snapshot().get(good, 0)) > 0:
		return "It is in storage: add a Hauler (People)"
	if sim.cities.founded() and sim.cities.free_in(sim.cities.books, good) > 0:
		var far: String = sim.cities.name_of(sim.cities.other())
		return ("Trade: let the Convoy bring it from %s" if sim.cities.hold.has(good) or sim.cities.send[sim.cities.here()].has(good) else "The Convoy brings it from %s") % far
	var levers: Array = WhyChain._good_links(sim, good, false)["levers"] if chain.is_empty() or str(chain["links"][1]) != "no " + _good(sim, good) else chain["levers"]
	return str(levers[0]) if not levers.is_empty() else "Gather or trade for it"

static func _winter(sim, out: Array) -> void:
	var f: Dictionary = sim.facts.forecast()
	if int(f["heating_fuel_per_day"]) <= 0:
		return
	var soon: bool = not bool(f["winter_now"]) and int(f["days_until_winter"]) <= WINTER_DAYS
	if not soon and not bool(f["winter_now"]):
		return
	var days := float(f["fuel_days"])
	if days >= float(WINTER_DAYS):
		return
	out.append({"key": "winter", "text": "%s: fuel for %.1f days of heating" % ["Winter is here" if bool(f["winter_now"]) else "Winter in %d days" % int(f["days_until_winter"]), days], "fix": "Homes use %d fuel a day. Make more fuel at a %s" % [int(f["heating_fuel_per_day"]), _bname(sim, "kiln")], "rank": 15, "good": "fuel", "now": true})

static func _sites(sim, out: Array) -> void:
	for id in sim.site_ids():
		var site = sim.sites[id]
		var stuck: Dictionary = SiteCard.reason(sim, site)
		if stuck.is_empty():
			continue
		var name := _bname(sim, str(site.kind))
		var short: PackedStringArray = []
		var first := ""
		for good in site.needs:
			# What is promised to the site but still in storage is only waiting to be carried.
			var gap: int = site.missing(good) - int(sim.inventory.stock_snapshot().get(good, 0))
			if gap > 0:
				short.append("%d %s" % [gap, _good(sim, str(good))])
				if first == "":
					first = str(good)
		if not short.is_empty():
			out.append({"key": "site:" + id, "text": "%s site needs %s" % [name, ", ".join(short)], "fix": _fix_for(sim, first), "rank": 20, "good": first, "point": site.point})
		else:
			var builds := str(stuck["why"]) == "builder"
			out.append({"key": ("site_build:" if builds else "site_carry:") + id, "text": ("Nobody is free to build the %s" if builds else "Nobody is free to bring goods to the %s") % name, "fix": "Everybody has another job (People)", "rank": 21 if builds else 22, "open": "faction", "point": site.point})

## One row for all that waits of one kind for one reason: a line of walls is one thing to see to, not a hundred.
static func _plans(sim, out: Array) -> void:
	var town = sim.settlement
	var stock = sim.inventory
	var slots: bool = town.sites.size() >= town.MAX_SAVED_SITES
	var rows := {} # [kind, is it an upgrade, good it lacks first, other reason] -> {count, sum: what all of them take, id}
	var all: Array = town.waiting()
	var prices: Array = town.waiting_prices(all)
	for i in all.size():
		var plan: Dictionary = all[i]
		if plan.has("level_to") and town.raise_busy(plan):
			continue
		var needs: Dictionary = prices[i]
		var first := ""
		for good in needs:
			if first == "" and int(needs[good]) > stock.available(good):
				first = str(good)
		var why := "" if first != "" else ("Waiting for a free construction slot" if slots else str(town.plan_problems.get(plan["id"], "")))
		if first == "" and why == "":
			continue
		var key := [plan["kind"], plan.has("level_to"), first, why]
		if not rows.has(key):
			rows[key] = {"count": 0, "sum": {}, "id": plan["id"]}
		rows[key]["count"] += 1
		for good in needs:
			rows[key]["sum"][good] = int(rows[key]["sum"].get(good, 0)) + int(needs[good])
	for key in rows:
		var row: Dictionary = rows[key]
		var good: String = key[2]
		var many: int = row["count"]
		var why: String = key[3]
		if good != "":
			var lacks: Array = row["sum"].keys().filter(func(g): return int(row["sum"][g]) > stock.available(g))
			why = "Needs " + ", ".join(lacks.map(func(g): return "%d %s" % [int(row["sum"][g]) - stock.available(g), str(g).replace("_", " ")])) + (" · Storage full" if stock.free_storage() == 0 else "")
		out.append({"key": "plan:" + str(row["id"]) if many == 1 else "plans:%s:%s:%s" % [key[0], good, key[3]],
			"text": "%s%s %s%s: %s" % ["%d " % many if many > 1 else "", _bname(sim, str(key[0])), "upgrade" if key[1] else "plan", "s" if many > 1 else "", why.left(1).to_lower() + why.substr(1)],
			"fix": _fix_for(sim, good) if good != "" and int(stock.stock_snapshot().get(good, 0)) <= 0 else "It starts by itself when this is ready", "rank": 30, "good": good, "open": "build"})

## Nobody waits for what this machine makes: its limit is reached, or some is in store and nothing uses it now.
static func _enough(sim, st, counts: Dictionary, saving: Dictionary, known: Dictionary) -> bool:
	if st.recipe_out.is_empty():
		return false
	# One answer for all machines that make the same.
	var product := str(st.recipe_out.keys()[0])
	if not known.has(product):
		known[product] = _made_enough(sim, st, counts, saving)
	return known[product]

static func _made_enough(sim, st, counts: Dictionary, saving: Dictionary) -> bool:
	if sim.job_board.limit_reached(st, counts):
		return true
	if saving.is_empty():
		saving.merge(sim.job_board.pending_need())
	return sim.inventory.stock_of(str(st.recipe_out.keys()[0])) > 0 and int(sim.job_board.station_need(st, saving, null, counts)[0]) < 2

## What a tower lacks for its next shot: "ammo", "fuel", "powder" or "" (nothing, or it is no tower).
static func dry(sim, b: Dictionary) -> String:
	var spec: Dictionary = sim.settlement.level_spec(b["kind"], int(b.get("level", 1)))
	if not spec.has("range"):
		return ""
	if spec.has("bursts"):
		var good := str(spec.get("loads", "fuel"))
		return good if int(sim.combat.charge.get(b["anchor"], 0)) <= 0 and sim.inventory.available(good) < 1 else ""
	return "ammo" if sim.strategy.ammo_total() < int(spec.get("rounds", 1)) else ""

## Towers and Guards with guns without ammo, fire towers without fuel.
static func _weapons(sim, out: Array) -> void:
	var shooters := 0
	var guns := 0
	var wanted := 0
	# Towers that burn or blow up: good -> [how many stand without it, one of them].
	var cold := {}
	for b in sim.settlement.buildings:
		var spec: Dictionary = sim.settlement.level_spec(b["kind"], int(b.get("level", 1)))
		if not spec.has("range"):
			continue
		if spec.has("bursts"):
			var lacks := dry(sim, b)
			if lacks != "":
				cold[lacks] = [int(cold.get(lacks, [0])[0]) + 1, b]
			continue
		shooters += 1
		wanted += SHOTS * int(spec.get("rounds", 1))
	for g in sim.guards.own():
		var rounds := int(sim.gear.weapon_of(g.gun)["ammo"])
		if rounds > 0:
			guns += 1
			wanted += SHOTS * rounds
	var have: int = sim.strategy.ammo_total()
	# A full locker is all one can do.
	if shooters + guns > 0 and have < mini(wanted, sim.strategy.locker_capacity()):
		var who := "Towers" if guns == 0 else ("Guards" if shooters == 0 else "Towers and Guards")
		var row := {"key": "ammo", "text": "%s %s ammo" % [who, "have no" if have == 0 else "need"], "fix": "%d left" % have, "rank": 3 if have == 0 else 12, "good": "ammo", "act": "ammo", "now": true}
		for id in sim.station_ids():
			if str(sim.stations[id].kind) == "ammo_bench":
				row["point"] = sim.stations[id].point
				row["fix"] += " · see the Ammo bench"
				break
		if not row.has("point"):
			row["open"] = "build"
		out.append(row)
	for good in cold:
		var many: int = cold[good][0]
		var name := "Fire tower" if good == "fuel" else "Mortar tower"
		out.append({"key": "tower_" + str(good), "text": "%s no %s" % ["The %s has" % name if many == 1 else "%d %ss have" % [many, name], good], "fix": _fix_for(sim, good), "rank": 4, "good": good, "point": cold[good][1]["access"], "now": true})

## A beaten nest offers a power and none is picked yet.
static func _powers(sim, out: Array) -> void:
	if not sim.spoils.open.is_empty():
		out.append({"key": "power", "text": "Pick a power", "fix": "In Gear", "rank": 5, "open": "gear", "icon": "zap", "now": true})

## Stopped workplaces, one row per kind and cause. A met stock limit is not a problem.
static func _stations(sim, out: Array) -> void:
	var book := {"groups": {}, "counts": {}, "saving": {}, "known": {}, "idle": {}}
	for id in sim.station_ids():
		_one_station(sim, sim.stations[id], out, book)
	_station_rows(book, out)

## `book`: what is found out once for all of them. `idle`: kind and recipe of machines without a Maker -> their row,
## because all of them stand still for one reason.
static func _one_station(sim, st, out: Array, book: Dictionary) -> void:
	if st.line_of != "": # a further line only uses what is over
		return
	if str(st.state) in ["working", "stock_reached"] or (str(st.state) == "no_operator" and WhyChain.maker_coming(sim, st) != ""):
		return
	if str(st.state) == "output_full" and sim.job_board.has_limit(str(st.recipe_out.keys()[0])) and sim.job_board.stock_room(str(st.recipe_out.keys()[0])) <= 0:
		return
	# One count for all machines, and only when one stands still: it reads every person.
	if book["counts"].is_empty():
		book["counts"] = sim.job_board.town_counts()
	var no_ammo := str(st.kind) == "ammo_bench" and out.any(func(r): return r["key"] == "ammo")
	if _enough(sim, st, book["counts"], book["saving"], book["known"]) and not no_ammo:
		return
	var groups: Dictionary = book["groups"]
	var idle: Dictionary = book["idle"]
	var same := "%s:%s" % [st.kind, st.recipe_id] if str(st.state) == "no_operator" else ""
	if idle.has(same):
		groups[idle[same]]["count"] += 1
		return
	var chain := WhyChain.station(sim, st)
	if chain.is_empty() or chain["links"].size() < 2:
		return
	var key := "station:%s:%s" % [st.kind, chain["links"][1]]
	if same != "":
		idle[same] = key
	if groups.has(key):
		groups[key]["count"] += 1
		return
	groups[key] = {"count": 1, "row": {"key": key, "text": "%s stopped: %s" % [_bname(sim, str(st.kind)), chain["links"][1]], "fix": str(chain["levers"][0]).replace("this card", "its card") if not chain["levers"].is_empty() else "Tap it to see why", "rank": 40, "point": st.point}}

static func _station_rows(book: Dictionary, out: Array) -> void:
	for key in book["groups"]:
		var row: Dictionary = book["groups"][key]["row"]
		var n := int(book["groups"][key]["count"])
		if n > 1:
			row["text"] = "%d × %s" % [n, row["text"]]
		out.append(row)

static func _people(sim, out: Array) -> void:
	var homeless := 0
	for w in sim.workers:
		if w.health_status != "dead" and str(w.house_id) == "":
			homeless += 1
	if homeless > 0:
		out.append({"key": "beds", "text": "%d %s no bed of their own" % [homeless, "person has" if homeless == 1 else "people have"], "fix": "Build a Shelter or a House", "rank": 70, "open": "build", "now": true})

## "Storage is full (40/40) · Build a Warehouse, or spend some goods".
static func line(row: Dictionary) -> String:
	return "%s · %s" % [row["text"], row["fix"]]
