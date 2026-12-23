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
	if now >= _tick and now - _tick < max_age:
		return _rows
	if now < _tick:
		_since.clear()
	_tick = now
	var found := collect(sim)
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
	return _rows

func clear() -> void:
	_since.clear()
	_rows = []
	_tick = -1000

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
	out.sort_custom(func(a, b): return int(a["rank"]) < int(b["rank"]) or (int(a["rank"]) == int(b["rank"]) and str(a["key"]) < str(b["key"])))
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
	for id in sim.carts.ids():
		if bool(sim.carts.carts[id]["blocked"]):
			out.append({"key": "cart:" + id, "text": "A Drop point cart cannot unload", "fix": "Every store it can reach is full: build a Warehouse", "rank": 5, "act": "store"})

static func _houses(sim, out: Array) -> void:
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
	for good in short:
		var chain := WhyChain.house(sim, where[good])
		var n := int(short[good])
		out.append({"key": "house:" + str(good), "text": "%d home%s short of %s" % [n, " is" if n == 1 else "s are", _good(sim, str(good))], "fix": _fix_for(sim, str(good), chain), "rank": 10, "good": str(good), "point": where[good]["access"]})

## One way to get more of a good: carry it when there is some, otherwise make or gather it.
static func _fix_for(sim, good: String, chain: Dictionary = {}) -> String:
	if int(sim.inventory.stock_snapshot().get(good, 0)) > 0:
		return "It is in storage: add a Hauler (People)"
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

static func _plans(sim, out: Array) -> void:
	for plan in sim.settlement.plans:
		var status: String = sim.settlement.plan_status(plan)
		if status == "Funded":
			continue
		var needs: Dictionary = sim.settlement.price(plan["kind"], plan["anchor"])
		var fix := "It starts by itself when this is ready"
		var first := ""
		for good in needs:
			if int(needs[good]) > sim.inventory.available(good):
				first = str(good)
				if int(sim.inventory.stock_snapshot().get(good, 0)) <= 0:
					fix = _fix_for(sim, first)
				break
		out.append({"key": "plan:" + str(plan["id"]), "text": "%s plan: %s" % [_bname(sim, str(plan["kind"])), status.left(1).to_lower() + status.substr(1)], "fix": fix, "rank": 30, "good": first, "open": "build"})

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

## What a tower lacks for its next shot: "ammo", "fuel" or "" (nothing, or it is no tower).
static func dry(sim, b: Dictionary) -> String:
	var spec: Dictionary = sim.settlement.level_spec(b["kind"], int(b.get("level", 1)))
	if not spec.has("range"):
		return ""
	if spec.has("bursts"):
		return "fuel" if int(sim.combat.charge.get(b["anchor"], 0)) <= 0 and sim.inventory.available("fuel") < 1 else ""
	return "ammo" if sim.strategy.ammo_total() < int(spec.get("rounds", 1)) else ""

## Towers and Guards with guns without ammo, fire towers without fuel.
static func _weapons(sim, out: Array) -> void:
	var shooters := 0
	var guns := 0
	var wanted := 0
	var cold := {}
	var fires := 0
	for b in sim.settlement.buildings:
		var spec: Dictionary = sim.settlement.level_spec(b["kind"], int(b.get("level", 1)))
		if not spec.has("range"):
			continue
		if spec.has("bursts"):
			if dry(sim, b) != "":
				cold = b
				fires += 1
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
	if fires > 0:
		out.append({"key": "tower_fuel", "text": "%s no fuel" % ("The Fire tower has" if fires == 1 else "%d Fire towers have" % fires), "fix": _fix_for(sim, "fuel"), "rank": 4, "good": "fuel", "point": cold["access"], "now": true})

## Stopped workplaces, one row per kind and cause. A met stock limit is not a problem.
static func _stations(sim, out: Array) -> void:
	var groups := {}
	var counts: Dictionary = {}
	var saving: Dictionary = {}
	var known := {}
	var idle := {} # kind and recipe of machines without a Maker -> their row: all of them stand still for one reason
	var dry := out.any(func(r): return r["key"] == "ammo")
	for id in sim.station_ids():
		var st = sim.stations[id]
		if st.line_of != "": # a further line only uses what is over
			continue
		if str(st.state) in ["working", "stock_reached"] or (str(st.state) == "no_operator" and WhyChain.maker_coming(sim, st) != ""):
			continue
		if str(st.state) == "output_full" and sim.job_board.has_limit(str(st.recipe_out.keys()[0])) and sim.job_board.stock_room(str(st.recipe_out.keys()[0])) <= 0:
			continue
		# One count for all machines, and only when one stands still: it reads every person.
		if counts.is_empty():
			counts = sim.job_board.town_counts()
		if _enough(sim, st, counts, saving, known) and not (dry and str(st.kind) == "ammo_bench"):
			continue
		var same := "%s:%s" % [st.kind, st.recipe_id] if str(st.state) == "no_operator" else ""
		if idle.has(same):
			groups[idle[same]]["count"] += 1
			continue
		var chain := WhyChain.station(sim, st)
		if chain.is_empty() or chain["links"].size() < 2:
			continue
		var key := "station:%s:%s" % [st.kind, chain["links"][1]]
		if same != "":
			idle[same] = key
		if groups.has(key):
			groups[key]["count"] += 1
			continue
		groups[key] = {"count": 1, "row": {"key": key, "text": "%s stopped: %s" % [_bname(sim, str(st.kind)), chain["links"][1]], "fix": str(chain["levers"][0]).replace("this card", "its card") if not chain["levers"].is_empty() else "Tap it to see why", "rank": 40, "point": st.point}}
	for key in groups:
		var row: Dictionary = groups[key]["row"]
		if int(groups[key]["count"]) > 1:
			row["text"] = "%d × %s" % [int(groups[key]["count"]), row["text"]]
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
