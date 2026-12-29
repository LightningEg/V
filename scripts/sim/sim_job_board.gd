extends RefCounted
## The job board: open jobs, priorities and reservations.
## Reservations are DERIVED from what workers currently hold (their `job`), so they can
## never go stale or be double-booked. Job categories (player-ordered) weight requests;
## buildings carry a low/normal/high priority. Requests are facts of the world: stations
## ask for inputs below 50%. No rates are hard-coded: the board only matches people to requests.
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Trader = preload("res://scripts/sim/sim_trader.gd")
const Commands = preload("res://scripts/sim/sim_commands.gd")
## Stage 3 (M4-12): drop-offs and pick-ups use the nearest hub by walk time.
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
var _sim: WeakRef
## Fixed job category order for tie-breaks and request weights (data: jobs.category_order). Not a player
## control since M1-03: the stock limit is the only station control.
var category_order: Array = []
## KEPT SAFE (owner, 2026-12-26: "machines eat out intermediary products ... set the limit of protecting something, so
## it always keeps, let's say 200"). Good -> {"n": units} or {"share": percent of all storage}, so it can grow with the
## stores. Machines leave that much alone and nobody sells it; people and machines bring in more until it is there.
## It counts only what is free: goods set aside for building come on top. Homes and what you build or learn may use it.
var safe: Dictionary = {}
## A side product (steel, furniture) leaves this share of what the town keeps of its goods, also when nothing is set.
const SIDE_LEAVES := 0.5
## But never more than this, or than the dearest building takes of it: what the town keeps grows with its stores, and a late
## town had 300 metal lying there and made no steel (owner, 2026-12-29: "In the end game a lot of stations stay waiting").
const SIDE_MOST := 40
## Stock limits ("make until stored", economy audit): good -> the most of it that station
## output is stored for. At the limit the output buffer fills and the station
## shows Output full, so a well or a sawmill can never flood shared storage and block every
## gatherer. Stage 1 (G1): this holds the player's OVERRIDES only; every other limited good
## (jobs.min_stock) follows effective_limit(): days of use with a floor, plus what the plans need.
## An override of NO_LIMIT is the player's "no limit" choice (distinct from auto, which is no entry).
var max_stock: Dictionary = {}
## Optional standing orders by output. Keep separate from caps so cancellation restores the policy.
var orders: Dictionary = {}
const NO_LIMIT := -2
## Goods with an automatic limit and its floor (data: jobs.min_stock), and the days of use kept.
var min_stock: Dictionary = {}
var stock_days := 2.0
const RAW := ["wood", "scrap", "food"]
const USE_DAYS := 3
## Less than this of a raw good in store is next to none: its machine goes on also when storage is nearly full.
const FEW := 8
const HOUSE_HURRY := 3.0
## What people who carry do first (owner, 2026-12-24: "a priority system for builders and haulers"). The higher kind
## always wins, however far away it is; only within one kind the nearest does. The order is the player's (People page).
##   sites: goods for what is being built              homes: a home that misses something for today
##   machines: a machine that stands still for want of goods      rest: filling up whatever is less than half full
## Sites come first since 2026-12-26 (owner: "no one would bring stuff to the building to build it"): what a site needs
## is a few loads and then it is done, while a big town always has some home or machine that wants something.
## Before all of them comes what the player marked "First", after all of them what is marked "Last".
const LOADS := ["sites", "homes", "machines", "rest"]
const MARKS := {"high": -10, "normal": 0, "low": 10}
const EXTRAS := 8 # comforts: after the four kinds
var load_order: Array = LOADS.duplicate()

## Which raw good Gatherers go for (owner, 2026-12-28: "give me the tools"): "high" (First) or "low" (Last), as the player
## marked it; without a mark the town goes for what runs out first. The limits of the store hold for all of them.
var raw_marks: Dictionary = {}

func rank_of(what: String, mark: String = "normal") -> int:
	return (EXTRAS if what == "extras" else load_order.find(what)) + int(MARKS.get(mark, 0))

## The mark of what stands on a cell: "high" (First), "normal" or "low" (Last).
func mark_at(anchor: Vector2i, site: bool = false) -> String:
	var marks: Dictionary = _memo["marks"] if _memo != null and _memo.has("marks") else {}
	if _memo == null or not _memo.has("marks"):
		for i in 2: # only what is marked: usually nothing
			for item in sim().settlement.sites if i == 1 else sim().settlement.buildings:
				if item.get("priority", "normal") != "normal":
					marks[[item["anchor"], i == 1]] = str(item["priority"])
		if _memo != null:
			_memo["marks"] = marks
	return marks.get([anchor, site], "normal")

## Machine -> since when it has been standing still. Not saved: after loading the count begins anew.
var _dry: Dictionary = {}

## Machines that have stood still for a while although the store has what they need: too few people carry.
const DRY_AFTER := 150
func dry_machines() -> int:
	var seen := {}
	for sid in _dry:
		var station = sim().stations.get(sid)
		if station != null and int(sim().clock.ticks) - int(_dry[sid]) >= DRY_AFTER and not station.has_inputs() and station.recipe_in.keys().any(func(good): return starves(station, good) and for_machines(station, good) > 0):
			seen[station.machine()] = true
	return seen.size()

## Does a machine stand still for want of this good? Not when something else it needs is nowhere to be had.
func starves(station, good: String) -> bool:
	if int(station.input.get(good, 0)) >= int(station.recipe_in[good]):
		return false
	return station.recipe_in.keys().all(func(other): return other == good or int(station.input.get(other, 0)) >= int(station.recipe_in[other]) or for_machines(station, other) > 0)
## What people only enjoy comes after everything a home, a machine or a site needs.
const COMFORT_WEIGHT := 0.3

## THE TOWN'S BOOK (owner, 2026-12-27: "calculate once"): what the town needs (what it saves up for, use a day, limits, what
## homes want). It is worked out once a second (COUNT_EVERY steps), each figure at its first use, and every machine, home
## and person reads the same one. It is opened anew before that when something is commanded, built or removed, and at
## dawn. What lies in the stores and what is on its way is never in it: that is always the present state, so nothing is
## taken or promised twice. Outside a step there is no book: cards, commands and tests read the present state.
## Not saved: a loaded game works it out.
const COUNT_EVERY := 10
var _memo: Variant = null
## What changes hands from one step to the next (what an order still lacks): kept for one step only.
var _step: Variant = null

func open_step() -> void:
	if _held == null or _held["of"] != sim().settlement.revision or int(sim().clock.ticks) % COUNT_EVERY == 0:
		_new_book()
	else:
		_memo = _held
	_held = null
	_step = {}
	made = {}
	_effort = 0
	_later = false

## The next one who asks counts again.
func renew() -> void:
	if _memo != null:
		_new_book()
	_held = null

func _new_book() -> void:
	_memo = {"of": sim().settlement.revision} # the layout it was made for
	_turn += 1

## Between two turns the book is shut: cards and commands read the present state.
var _held: Variant = null
func hold() -> void:
	_held = _memo
	_memo = null
	_step = null

func go_on() -> void:
	if _held != null and _held["of"] == sim().settlement.revision:
		_memo = _held
	else:
		_new_book()
	_held = null
	_step = {}

func forget() -> void:
	_held = null

## A card or an icon asks many things at once: they are worked out once for all of them, from the present state. The book of the
## town is not touched.
func begin_step() -> void:
	_new_book()
	_step = {}

func end_step() -> void:
	_memo = null
	_step = null

func forget_marks() -> void:
	if _memo != null:
		_memo.erase("marks")

func configure(sim, cfg: Dictionary) -> void:
	_sim = weakref(sim)
	_memo = null
	_held = null
	category_order = cfg["jobs"]["category_order"].duplicate()
	load_order = LOADS.duplicate()
	raw_marks = {}
	_dry = {}
	forget_people()
	_homes = {}
	_homes_of = []
	max_stock = {}
	orders = {}
	safe = {}
	_site_since = {}
	min_stock = {}
	var floors: Dictionary = cfg["jobs"].get("min_stock", {})
	for good in floors:
		min_stock[good] = int(floors[good])
	stock_days = float(cfg["jobs"].get("stock_days", 2.0))

# --- Stage 1 (G1): stock limits in days of use ----------------------------------------------
## Does this good have a stock limit at all (an override or an automatic one)? A "no limit" override has none.
func has_limit(good: String) -> bool:
	if orders.has(good):
		return true
	if max_stock.has(good):
		return int(max_stock[good]) != NO_LIMIT
	return min_stock.has(good) or _raw_machine(good)

## Is there a machine that brings in this wood, scrap or food by itself? Then it stops where gathering stops.
func _raw_machine(good: String) -> bool:
	if not RAW.has(good):
		return false
	var key := "raw_machine:" + good
	if _memo != null and _memo.has(key):
		return _memo[key]
	var found: bool = sim().stations.values().any(func(st): return not st.alone.is_empty() and st.recipe_out.has(good))
	if _memo != null:
		_memo[key] = found
	return found

## True when the player chose "no limit" for this good.
func is_no_limit(good: String) -> bool:
	return int(max_stock.get(good, 0)) == NO_LIMIT

## True when the limit follows use (no player override).
func is_auto(good: String) -> bool:
	return not max_stock.has(good)

## The limit in force: the player's override, else max(min_stock, days x use a day + pending need);
## -1 for a good without a limit.
func effective_limit(good: String) -> int:
	if _memo == null:
		return _effective_limit(good)
	var key := "limit:" + good
	if not _memo.has(key):
		_memo[key] = _effective_limit(good)
	return _memo[key]

func _effective_limit(good: String) -> int:
	var cap := base_limit(good)
	if cap >= 0:
		cap = maxi(cap, safe_of(good) + set_aside(good))
	if not orders.has(good):
		return cap
	var target := int(orders[good])
	if is_auto(good):
		return maxi(target, int(pending_need().get(good,0)) + sim().village_orders.missing(good) + sim().dealer.holds(good))
	return mini(target,cap) if cap >= 0 else target

func base_limit(good: String) -> int:
	# The number is what is free to use: what is set aside comes on top (owner: "I have 10, 5 is reserved for building,
	# so the free that I have is actually 5. So it should produce 5 more").
	var stop := stop_at(good)
	return stop + sim().shelf.over(good) if stop >= 0 else stop

## The same without what machines make for the Traders on top of it (sim_shelf.gd).
func stop_at(good: String) -> int:
	if max_stock.has(good):
		return -1 if int(max_stock[good]) == NO_LIMIT else int(max_stock[good]) + (set_aside(good) if int(max_stock[good]) > 0 else 0)
	if not min_stock.has(good) and not _raw_machine(good):
		return -1
	var pending: int = int(pending_need().get(good, 0))
	if RAW.has(good):
		# The share people who gather keep to as well. What is kept back or promised to a site comes on top, as there.
		return maxi(raw_most(good), pending + sim().dealer.holds(good)) + set_aside(good) + sim().village_orders.missing(good)
	# The ceiling is a share of all storage: a town with room keeps its machines going (owner, 2026-12-22: "gathering is way
	# faster than production"). A village order comes on top: hidden in the use a day, a busy town would never make it.
	var share: int = sim().shelf.ceiling(good)
	share = maxi(share, int(sim().chores.wish.get(good, 0))) # what happens by itself next takes it from the store
	return maxi(maxi(maxi(int(min_stock[good]), share), sim().dealer.holds(good) + pending), int(ceil(stock_days * use_per_day(good) - 0.000001)) + pending) + set_aside(good) + sim().village_orders.missing(good)

## Goods that lie in store and cannot be used: the reserve and what is promised to building sites.
func set_aside(good: String) -> int:
	return int(sim().inventory.reserves.get(good, 0)) + sim().inventory.site_reserved_total(good)

static func valid_safe(rule: Variant) -> bool:
	if not rule is Dictionary or rule.size() != 1:
		return false
	var most: int = {"n": 9999, "share": 100, "floor": 1}.get(rule.keys()[0], 0)
	return rule.values()[0] is int and rule.values()[0] > 0 and rule.values()[0] <= most

## How much of a good is kept safe now, in units.
func safe_of(good: String) -> int:
	var rule: Dictionary = safe.get(good, {})
	if rule.has("floor"):
		return sim().shelf.floor_of(good)
	if rule.has("share"):
		return ceili(float(sim().inventory.storage_capacity) * float(rule["share"]) / 100.0)
	return int(rule.get("n", 0))

## Free units missing to what is kept safe, after what is on its way in.
func unsafe(good: String) -> int:
	return maxi(0, safe_of(good) - sim().inventory.available(good) - _on_the_way_in(good)) if safe.has(good) else 0

## What a building site still misses and nobody has promised it: no machine may take that.
func _gaps(good: String) -> int:
	if sim().sites.is_empty():
		return 0
	var key := "gap:" + good
	if _memo != null and _memo.has(key):
		return _memo[key]
	var total := 0
	for id in sim().sites:
		if sim().sites[id].needs.has(good):
			total += sim().site_gap(id, good)
	if _memo != null:
		_memo[key] = total
	return total

## Units of a stored good this machine may have at all.
func for_machines(station, good: String) -> int:
	var leave := safe_of(good)
	if station.line_of != "" and not safe.has(good): # a further line lives on what the town can spare
		var half := int(float(maxi(0, base_limit(good) - set_aside(good))) * SIDE_LEAVES) if not RAW.has(good) else 0
		leave = maxi(int(LINE_LEAVES.get(good, 0)), mini(half, maxi(SIDE_MOST, sim().shelf.first_price(good))))
	return maxi(0, sim().inventory.available(good) - leave - _gaps(good))

## Use a day: the larger of the static demand (occupied houses, staffed station inputs, lamps and
## heating) and the measured average of the last days (which also counts construction).
func use_per_day(good: String) -> float:
	if _memo == null:
		return maxf(static_use_per_day(good), measured_use_per_day(good))
	var key := "all use:" + good
	if not _memo.has(key):
		_memo[key] = maxf(static_use_per_day(good), measured_use_per_day(good))
	return _memo[key]

func measured_use_per_day(good: String) -> float:
	var days: Array = sim().facts.days
	var count := mini(USE_DAYS, days.size())
	if count == 0:
		return 0.0
	var total := 0.0
	for i in range(days.size() - count, days.size()):
		total += float(days[i]["used"].get(good, 0))
	return total / float(count)

func static_use_per_day(good: String) -> float:
	if _memo == null:
		return _static_use_per_day(good)
	var key := "use:" + good
	if not _memo.has(key):
		_memo[key] = _static_use_per_day(good)
	return _memo[key]

## THE TOWN COUNTS ONCE (owner, 2026-12-27: "Can we aggregate and calculate once. So 2 homes need x, not every home
## calculating"). Who runs what and who carries what where is one pass over the people, not one for each machine, home
## and good that asks:
##   crew: machine -> people          build: site -> people
##   coming: good -> units on their way to storage          fetched: good -> units still in a store that somebody is on the
##   way to fetch for a machine or a home          for_site: site -> good -> units on the way to be fetched for it
##   to, from: kind of place -> id -> good -> units on the way there / still to fetch there
##   made: good -> units waiting in machines
func town_counts() -> Dictionary:
	var out := _count_people({})
	out["made"] = _made()
	return out

func _count_people(parts: Dictionary) -> Dictionary:
	var out := {"crew": {}, "build": {}, "coming": {}, "fetched": {}, "for_site": {}, "to": {}, "from": {}}
	for worker in sim().workers:
		if not worker.job.is_empty():
			parts[worker.get_instance_id()] = _count_one(worker, out)
	return out

## Adds what one person does. Returns what was added, so it can be taken out again.
func _count_one(worker, out: Dictionary) -> Array:
	var parts: Array = []
	var job: Dictionary = worker.job
	match job.get("type"):
		"operate":
			_put(parts, out["crew"], job["station"], 1)
		"build":
			_put(parts, out["build"], job["site"], 1)
		"transport":
			var good: String = job["good"]
			var to: Dictionary = job["to"]
			if to["type"] == "holder":
				_put(parts, out["coming"], good, int(job["qty"]))
			_put(parts, _goods_at(out["to"], to), good, int(job["qty"]))
			for part in job.get("more", []):
				_put(parts, _goods_at(out["to"], part["to"]), good, int(part["qty"]))
			if worker.state == "to_source":
				var all := _all_of(job)
				_put(parts, _goods_at(out["from"], job["from"]), good, all)
				if to["type"] == "site":
					_put(parts, _goods_at(out["for_site"], to, true), good, int(job["qty"]))
				elif to["type"] != "holder" and job["from"]["type"] == "holder":
					_put(parts, out["fetched"], good, mini(all, worker.cap))
	return parts

static func _put(parts: Array, into: Dictionary, key: String, n: int) -> void:
	into[key] = int(into.get(key, 0)) + n
	parts.append([into, key, n])

static func _goods_at(into: Dictionary, place: Dictionary, flat: bool = false) -> Dictionary:
	var ids: Dictionary = into if flat else into.get_or_add(place["type"], {})
	return ids.get_or_add(place["id"], {})

func _made() -> Dictionary:
	var made_now := {}
	for station in sim().stations.values():
		var output: Dictionary = station.output
		for good in output:
			made_now[good] = int(made_now.get(good, 0)) + int(output[good])
	return made_now

## The count is kept while the machines run (`standing`: nobody's trip changes then, sim_world.tick_stations) and while the
## people take their turns: only who did something is counted again. Null when it cannot be kept.
var standing: Variant = null:
	set(value):
		standing = value
		_turn += 1
var _people: Variant = null
## By number, never the person: people hold the board, and a circle would keep a whole old town in memory.
var _parts := {} # person -> what of the count is theirs
var _seen_as := {} # person -> the job, the doing and the load they were counted with
var _turn := 0 # goes up with every change of the count

func _now() -> Variant:
	if standing != null:
		return standing
	if _memo == null or _who == null:
		return null
	if _people == null:
		_look_round()
	else:
		_recount(_who)
	return _people

## Has this person done something since they were counted?
func _recount(worker) -> void:
	var id: int = worker.get_instance_id()
	var was: Array = _seen_as[id]
	if is_same(worker.job, was[0]) and worker.state == was[1] and worker.cap == was[2]:
		return
	for part in _parts[id]:
		part[0][part[1]] -= part[2]
	_parts[id] = _count_one(worker, _people)
	_seen_as[id] = [worker.job, worker.state, worker.cap]
	_turn += 1

## The count of before still holds for whoever does the same as then; the others are counted again. Somebody came or went, or
## a job was changed in place (forget_people): all of them.
var _counted := {}
func _look_round() -> void:
	_turn += 1
	var workers: Array = sim().workers
	if _counted.is_empty() or _seen_as.size() != workers.size() or not workers.all(func(worker): return _seen_as.has(worker.get_instance_id())):
		_parts = {}
		_seen_as = {}
		_counted = _count_people(_parts)
		for worker in workers:
			var id: int = worker.get_instance_id()
			_seen_as[id] = [worker.job, worker.state, worker.cap]
			if not _parts.has(id):
				_parts[id] = []
		_people = _counted
		return
	_people = _counted
	_people.erase("made")
	for worker in workers:
		_recount(worker)

func forget_people() -> void:
	_counted = {}
	_people = null
	_turn += 1

func _counts() -> Dictionary:
	var out: Variant = _now()
	if out == null:
		return town_counts()
	_may_keep() # what waits in the machines changes with what somebody does
	if not out.has("made"):
		out["made"] = _made()
	return out

## The same for who only needs it now: the machines, and what the town uses a day.
func people_now() -> Dictionary:
	_look_round()
	var out: Dictionary = _people
	_people = null
	return out

## Salted fish for a home that asks for food or bread: {send: how many go there now, food: is it food it lacks,
## comes: food and bread it need not be brought because fish is on its way}.
func _fish_for(hid: String, room: Dictionary, asks: Array) -> Dictionary:
	var housing = sim().housing
	var out := {"send": 0, "food": asks.has("food"), "comes": {}}
	var under_way := in_transit_to(housing.FISH, "house", hid)
	if under_way == 0 and not room.has(housing.FISH) or not asks.any(func(good): return good in housing.FISH_FILLS):
		return out
	var brings: int = under_way * housing.FISH_WORTH
	var places := 0
	for good in housing.FISH_FILLS:
		var open := maxi(0, int(room.get(good, 0)) - in_transit_to(good, "house", hid))
		out["comes"][good] = mini(brings, open)
		brings -= out["comes"][good]
		places += open - int(out["comes"][good])
	if room.has(housing.FISH):
		out["send"] = mini(ceili(float(places) / housing.FISH_WORTH), int(room[housing.FISH]))
	return out

## The houses somebody lives in (kept for the step like the other demand figures).
func _lived_in() -> Array:
	if _memo != null and _memo.has("lived_in"):
		return _memo["lived_in"]
	var home := {}
	for worker in sim().workers:
		if worker.health_status != "dead":
			home[worker.house_id] = true
	var out: Array = sim().housing.house_ids().filter(func(hid): return home.has(hid))
	if _memo != null:
		_memo["lived_in"] = out
	return out

## What the homes people live in use of a good a day.
func home_use(good: String) -> float:
	return float(_home_use().get(good, 0.0))

## What all lived-in houses use a day, by good.
func _home_use() -> Dictionary:
	return _home_figures()["use"]

## What homes use changes only with the day, the layout, a level, the beds or who lives where.
## So it is worked out when one of these changed, not in every step: {use: good -> units a day}. What a house takes: housing.lists.
var _homes := {}
var _homes_of := []
func _home_figures() -> Dictionary:
	var world = sim()
	if _memo != null and _memo.get("homes at") == world.settlement.revision:
		return _homes
	var housing = world.housing
	var ids: Array = housing.house_ids()
	var lived_in := _lived_in()
	var made_of := [world.clock.day_index(), world.settlement.revision, world.skills.power("w_beds"), ids.map(func(hid): return housing.level_of(housing.building_of(hid))), lived_in]
	if made_of != _homes_of:
		_homes_of = made_of
		var all := _work_out_home_use()
		_homes = {"all": all, "use": all, "fish": 0}
	_count_fish(housing)
	if _memo != null:
		_memo["homes at"] = world.settlement.revision
	return _homes

## While there is salted fish homes use that much less food and bread, counted in quarters.
func _count_fish(housing) -> void:
	var all: Dictionary = _homes["all"]
	var eaten: float = float(all.get("food", 0.0)) + float(all.get("bread", 0.0))
	var part := 0
	if eaten > 0.0:
		part = clampi(int(4.0 * sim().inventory.available(housing.FISH) * housing.FISH_WORTH / eaten), 0, 4)
	if part == int(_homes["fish"]):
		return
	_homes["fish"] = part
	var use := all.duplicate()
	for good in housing.FISH_FILLS:
		if use.has(good):
			use[good] = float(use[good]) * (1.0 - part * 0.25)
	if part > 0:
		use[housing.FISH] = eaten * part * 0.25 / housing.FISH_WORTH
	_homes["use"] = use

## Units of food and bread all homes eat a day, whatever they eat.
func meals_a_day() -> float:
	var all: Dictionary = _home_figures()["all"]
	return float(all.get("food", 0.0)) + float(all.get("bread", 0.0))

func _work_out_home_use() -> Dictionary:
	var housing = sim().housing
	var every: Dictionary = housing.content["tiers"].get("house_supply_every_days", {})
	var heat: Dictionary = housing.heating_need() if housing.heating_soon() else {}
	var out := {}
	for hid in _lived_in():
		var lists: Dictionary = housing.lists(housing.building_of(hid))
		var need: Dictionary = lists["need"]
		for good in need:
			out[good] = float(out.get(good, 0.0)) + float(need[good]) / float(maxi(1, int(every.get(good, 1))))
		for good in heat:
			if not need.has(good):
				out[good] = float(out.get(good, 0.0)) + float(heat[good])
		var enjoyed: Dictionary = lists["comforts"]
		for good in enjoyed:
			out[good] = float(out.get(good, 0.0)) + float(enjoyed[good])
	return out

func _step_crew() -> Dictionary:
	if _memo == null:
		return _count_people({})["crew"]
	if not _memo.has("crew"):
		var now: Variant = _now()
		_memo["crew"] = (now if now != null else people_now())["crew"].duplicate()
	return _memo["crew"]

func _static_use_per_day(good: String) -> float:
	var world = sim()
	var total := 0.0
	var housing = world.housing
	total += float(_home_use().get(good, 0.0))
	# A machine that makes an ordered good counts as used. The amount itself is in base_limit.
	total += 1.0 if world.village_orders.missing(good) > 0 else 0.0
	var day_seconds: float = float(world.config["clock"]["day_seconds"])
	var crew := _step_crew()
	for station in _eaters().get(good, []):
		if _idle_line(station, good):
			continue
		var running: float = float(mini(int(crew.get(station.machine(), 0)), int(station.spots))) * station.hands
		if station.own_rate() > 0.0 and not limit_reached(station):
			running += station.own_rate()
		if running > 0.0 and float(station.work_seconds) > 0.0:
			total += float(station.recipe_in[good]) * day_seconds / float(station.batch_seconds()) * station.input_share() * running
	if good == "fuel":
		total += float(world.daynight.lamp_ids().size()) + world.heat.per_day()
	return total

## The machines that run, by each good they take in (kept for the step).
func _eaters() -> Dictionary:
	if _memo != null and _memo.has("eaters"):
		return _memo["eaters"]
	var out := {}
	for sid in sim().station_ids():
		var station = sim().stations[sid]
		if station.paused:
			continue
		for good in station.recipe_in:
			if not out.has(good):
				out[good] = []
			out[good].append(station)
	if _memo != null:
		_memo["eaters"] = out
	return out

## A further line that has none of another good it takes, and none lies in store, uses nothing: a Sawmill that also
## makes furniture must not fill the store with planks while the town has no cloth.
func _idle_line(station, good: String) -> bool:
	return station.line_of != "" and station.recipe_in.keys().any(func(other): return other != good and int(station.input.get(other, 0)) < int(station.recipe_in[other]) and sim().inventory.stock_of(other) <= 0)

## What the town saves up for (Settlement.pending_need): the pending claim plus the plans head.
## A claim the town cannot pay its coins for (outer valley land) is not pending. "Houses first" (owner):
## nor is it while a built house waits on goods (houses_stocked).
func pending_need() -> Dictionary:
	if _memo == null:
		return _pending_need()
	if not _memo.has("pending"):
		_memo["pending"] = _pending_need()
	return _memo["pending"]

func _pending_need() -> Dictionary:
	var world = sim()
	var need: Dictionary = world.settlement.pending_need(bool(world.faction.first_assigned), claim_affordable, houses_stocked())
	# A site that lost its goods needs them again.
	for id in world.site_ids():
		for good in world.sites[id].needs:
			var gap: int = world.site_gap(id, good)
			if gap > 0:
				need[good] = int(need.get(good, 0)) + gap
	return need

## Owner decision "Houses first": every built house is supplied (none waits on goods). Derived.
func houses_stocked() -> bool:
	return not sim().housing.houses_waiting()

## Is a claim pending (saved for) right now, with the coins and "Houses first" counted?
func claim_pending() -> bool:
	var world = sim()
	return world.settlement.claim_pending(bool(world.faction.first_assigned), claim_affordable, houses_stocked())

## Would a claim be saved for, were it not for a house waiting on goods ("Saving after houses are stocked")?
func claim_held_for_houses() -> bool:
	var world = sim()
	return world.settlement.claim_held_for_houses(bool(world.faction.first_assigned), claim_affordable, houses_stocked())

## Can the town pay the coins a claim of this section costs (0 for the nine home sections)?
func claim_affordable(section: Vector2i) -> bool:
	var world = sim()
	return Commands.claim_coins(world, section) <= int(world.neighbors.coins)

## Units of a raw good still missing for the pending need, with the reserve and site promises kept:
## need + reserve + site_reserved - stock (0 with nothing pending for that good).
func raw_shortfall(good: String, need: Dictionary = {}, use_given: bool = false) -> int:
	if not use_given:
		need = pending_need()
	if int(need.get(good, 0)) <= 0:
		return 0
	var ledger: Ledger = sim().inventory
	var stock := ledger.stock_of(good) + _on_the_way_in(good)
	return maxi(0, int(need[good]) + int(ledger.reserves.get(good, 0)) + ledger.site_reserved_total(good) - stock)

func raw_shortfall_total(need: Dictionary = {}, use_given: bool = false) -> int:
	if not use_given:
		need = pending_need()
	var total := 0
	for good in RAW:
		total += raw_shortfall(good, need, true)
	return total

## Storage room processed goods may take: free storage minus what the pending need still lacks.
func processed_room(need: Dictionary) -> int:
	var pending_in := 0
	for worker in sim().workers:
		var job: Dictionary = worker.job
		if job.get("type") == "transport" and job["to"]["type"] == "holder" and not RAW.has(str(job["good"])):
			pending_in += int(job["qty"])
	return sim().inventory.free_storage() - pending_in - raw_shortfall_total(need, true)

func _on_the_way_in(good: String) -> int:
	var now: Variant = _now()
	return int(now["coming"].get(good, 0)) if now != null else in_transit_to_storage(good)

## Units of a good on their way into storage.
func in_transit_to_storage(kind: String) -> int:
	var total := 0
	for worker in sim().workers:
		var job: Dictionary = worker.job
		if job.get("type") == "transport" and job["good"] == kind and job["to"]["type"] == "holder":
			total += int(job["qty"])
	return total

## How many more units of a station's output may go into storage under the stock limit
## (a large number when the good has no limit).
func stock_room(kind: String, counts: Dictionary = {}) -> int:
	var limit := effective_limit(kind)
	if limit < 0:
		return 1 << 30
	var stored: int = sim().inventory.stock_of(kind) + (_on_the_way_in(kind) if counts.is_empty() else int(counts["coming"].get(kind, 0)))
	return maxi(0, limit - stored)

## The same for one machine. A machine that needs nobody never fills the store to the roof: it leaves free what people
## who gather leave free (raw_most), with an amount of the player's own ("All" as well) too. Wood, scrap and food
## together also keep to the share of gathered goods. Unless there is next to none of its good or something waits for it.
func machine_room(station, good: String, counts: Dictionary = {}) -> int:
	var room := stock_room(good, counts)
	if room <= 0 or station.alone.is_empty():
		return room
	var ledger: Ledger = sim().inventory
	var free := ledger.free_storage()
	var raw := 0
	if RAW.has(good) and is_auto(good):
		for each in RAW:
			raw += ledger.available(each)
	if raw < raw_most("all") and free > raw_most("free"):
		return room
	# With less than a day of it left, half of that room too, as for people who gather (_picked_kind): a Scrap yard stood
	# still beside Smelters that waited for scrap (2026-12-28).
	var half := free - ceili(raw_most("free") * 0.5)
	if RAW.has(good) and is_auto(good) and raw < raw_most("all") and half > 0 and sim().facts.cover_days(good) < 1.0:
		return mini(room, half)
	var wanted := maxi(maxi(FEW, safe_of(good)), int(pending_need().get(good, 0)) + sim().village_orders.missing(good) + house_wants(good) + sim().dealer.holds(good))
	return clampi(wanted - ledger.available(good), 0, mini(room, free))

func sim():
	return _sim.get_ref() if _sim != null else null

## Category weight: the first category weighs the most.
func category_weight(category: String) -> float:
	var rank := category_order.find(category)
	return float(category_order.size() - rank) if rank >= 0 else 1.0

func building_weight(anchor: Vector2i, include_sites: bool = false) -> float:
	var weights: Dictionary = sim().config["jobs"]["building_weights"]
	for building in sim().settlement.buildings + (sim().settlement.sites if include_sites else []):
		if building["anchor"] == anchor:
			return float(weights[str(building.get("priority", "normal"))])
	return 1.0

# --- reservations (derived from workers' current jobs) -------------------------
func in_transit_to(kind: String, to_type: String, to_id: String) -> int:
	var now: Variant = _now()
	if now != null:
		return int(now["to"].get(to_type, {}).get(to_id, {}).get(kind, 0))
	var total := 0
	for worker in sim().workers:
		var job: Dictionary = worker.job
		if job.get("type") != "transport" or job["good"] != kind:
			continue
		for part in [job] + job.get("more", []):
			if part["to"]["type"] == to_type and part["to"]["id"] == to_id:
				total += int(part["qty"])
	return total

## Units set aside for a site that somebody is on the way to fetch.
func _fetching_for_site(good: String, site_id: String) -> int:
	var now: Variant = _now()
	if now != null:
		return int(now["for_site"].get(site_id, {}).get(good, 0))
	var total := 0
	for worker in sim().workers:
		var job: Dictionary = worker.job
		if worker.state == "to_source" and job.get("type") == "transport" and job["good"] == good and job["to"]["type"] == "site" and job["to"]["id"] == site_id:
			total += int(job["qty"])
	return total

## Units promised to a site that still lie in a store and nobody fetches yet.
func site_open(site_id: String, good: String) -> int:
	var site = sim().sites[site_id]
	var need: int = site.missing(good) - in_transit_to(good, "site", site_id) - HeroWork.for_site(sim(), site_id, good)
	return maxi(0, mini(need, int(sim().inventory.site_reservation(site_id).get(good, 0)) - _fetching_for_site(good, site_id)))

## Units still lying in a store that somebody is already on the way to fetch.
func being_fetched(good: String) -> int:
	var now: Variant = _now()
	if now != null:
		return int(now["fetched"].get(good, 0))
	var total := 0
	for worker in sim().workers:
		var job: Dictionary = worker.job
		if worker.state == "to_source" and job.get("type") == "transport" and job["good"] == good and job["from"]["type"] == "holder" and not job["to"]["type"] in ["site", "holder"]:
			total += mini(_all_of(job), worker.cap)
	return total

func in_transit_from(kind: String, from_type: String, from_id: String) -> int:
	var now: Variant = _now()
	if now != null:
		return int(now["from"].get(from_type, {}).get(from_id, {}).get(kind, 0))
	var total := 0
	for worker in sim().workers:
		var job: Dictionary = worker.job
		if job.get("type") == "transport" and job["good"] == kind and job["from"]["type"] == from_type and job["from"]["id"] == from_id and worker.state == "to_source":
			total += _all_of(job)
	return total

## Units of a load, with those for its further stops.
static func _all_of(job: Dictionary) -> int:
	return int(job["qty"]) + job.get("more", []).reduce(func(sum, part): return sum + int(part["qty"]), 0)

func spots_taken(station_id: String) -> int:
	var now: Variant = _now()
	if now != null:
		return int(now["crew"].get(station_id, 0))
	var count := 0
	for worker in sim().workers:
		if worker.job.get("type") == "operate" and worker.job.get("station") == station_id:
			count += 1
	return count

func builders_taken(site_id: String) -> int:
	var now: Variant = _now()
	if now != null:
		return int(now["build"].get(site_id, 0))
	var count := 0
	for worker in sim().workers:
		if worker.job.get("type") == "build" and worker.job.get("site") == site_id:
			count += 1
	return count

## The best site for a builder: delivered materials allow the next work step, a builder spot is free;
## what the player marked First wins, then the nearest.
func best_build_site(worker) -> String:
	var world = sim()
	var best := ""
	var best_rank := 0
	var best_score := -1.0
	for sid in world.site_ids():
		var site = world.sites[sid]
		if site.work_done >= site.work_total or not site.materials_allow_next_unit() or builders_taken(sid) >= site.max_builders:
			continue
		# What is marked First, then what is nearest; a site well on its way counts as up to twice as near.
		var rank := rank_of("sites", mark_at(site.anchor, true))
		var score: float = (1.0 + float(site.work_done) / maxf(1.0, float(site.work_total))) / (Rules.planar_delta(worker.position, site.point).length() + 1.0)
		if best == "" or rank < best_rank or (rank == best_rank and score > best_score + 0.000001):
			best = sid
			best_rank = rank
			best_score = score
	return best

# --- open jobs ------------------------------------------------------------------
func holder_point(id: String) -> Vector3:
	return Settlement.HQ if id == Ledger.HQ_ID else sim().inventory.holder_position(id)

## Expand only configured machines. A missing producer remains a visible shortage.
## Pool shared inputs once across orders, including units already inside the chain.
func order_needs() -> Dictionary:
	if orders.is_empty():
		return {}
	var world = sim()
	var machines := {}
	var buffered := {}
	var pool := {}
	for sid in world.station_ids():
		var st = world.stations[sid]
		var product := _product_of(st)
		machines[product] = st
		for input in st.recipe_in:
			var key := product + "/" + str(input)
			pool[key] = int(pool.get(key,0)) + int(st.input.get(input,0))
		buffered[product] = int(buffered.get(product,0)) + int(st.output.get(product,0))
	for w in world.workers:
		if w.cargo <= 0 or w.job.get("type") != "transport":
			continue
		if w.job.to.type == "station" and world.stations.has(w.job.to.id):
			var key := _product_of(world.stations[w.job.to.id]) + "/" + str(w.cargo_kind)
			pool[key] = int(pool.get(key,0)) + w.cargo
		elif w.job.to.type == "holder" and w.job.from.type == "station":
			buffered[w.cargo_kind] = int(buffered.get(w.cargo_kind,0)) + w.cargo
	var need := {}
	for good in orders:
		if machines.has(good):
			var missing := maxi(0,effective_limit(good) - world.inventory.stock_of(good))
			_expand_order(good,missing,machines,buffered,pool,need,[])
	return need

func _expand_order(good: String, qty: int, machines: Dictionary, buffered: Dictionary, pool: Dictionary, need: Dictionary, path: Array) -> void:
	if qty<=0 or path.has(good):
		return
	need[good] = int(need.get(good,0)) + qty
	var ready := mini(qty,buffered.get(good,0))
	buffered[good] = int(buffered.get(good,0)) - ready
	if not machines.has(good) or ready==qty:
		return
	var st = machines[good]
	var batches := ceili(float(qty-ready)/int(st.recipe_out[good]))
	var world = sim()
	for input in st.recipe_in:
		if not pool.has(input):
			pool[input] = world.inventory.available(input)
		var key := good + "/" + str(input)
		var wanted := batches * int(st.recipe_in[input])
		for bucket in [key,input]:
			var used := mini(wanted,pool[bucket])
			pool[bucket] -= used
			wanted -= used
		_expand_order(input,wanted,machines,buffered,pool,need,path+[good])

func station_weight(station) -> float:
	return 2.0 if order_needs().has(_product_of(station)) else 1.0

## Every currently open transport request, net of goods already in transit.
func transport_jobs() -> Array:
	if not _may_keep():
		return _transport_jobs()
	if not _kept.has("jobs"):
		_kept["jobs"] = _transport_jobs()
	return _kept["jobs"]

## Lists that stay right until somebody's trip or something in a store changes: the open loads, who runs which machine, and
## which machines have a place free. While the people take their turns in a step, those who only look share them; so they
## are made again only after somebody did something, not once for each person who looks. Outside that nothing is kept.
var _kept := {}
var _picks := {} # what the person whose turn it is would gather
var _who = null # whose turn it is
var _was := [] # the load, the doing and the trip of that person when the lists were last known to be right
var _changes := -1 # the same for the stores (slice_inventory.changes)
## How often each of these was worked out anew in this step, and what that comes to (see busy).
var made := {}
var _effort := 0
const EFFORT := {"loads": 8, "machines": 4, "picks": 1}
const MOST_EFFORT := 8

func _count(what: String) -> void:
	made[what] = int(made.get(what, 0)) + 1
	_effort += int(EFFORT[what])

## Enough people have looked for new work in this step: the others look in the next ones. So ten people who come home
## together make ten steps a little longer and not one of them ten times. While the jobs are dealt out anew nobody looks
## at all: that would be everybody at once, each with half the town still at its old job.
## A list that still holds costs nothing to read, so nobody is sent away then. And whoever always comes after the same
## people gets a sure turn now and then.
const SURE_EVERY := 60
func busy() -> bool:
	if sim().autostaff.running:
		return true
	if _memo == null or (_effort < MOST_EFFORT and not _later):
		return false
	if _later or _who == null:
		return true
	if (int(sim().clock.ticks) + _who.recruit_id) % SURE_EVERY == 0:
		return false
	return not _may_keep() or not (_kept.has("jobs") or (_kept.has("machines") and not made.has("loads")))

## Something long is done in this step (a new day, a building begun or finished): who looks for work does so in the next.
var _later := false
func enough_for_now() -> void:
	_later = true

## It is this person's turn now; null when all had theirs.
func share_list(worker) -> void:
	if _who != null:
		_may_keep() # what the one before did
		if _people != null:
			_recount(_who)
	_who = worker
	if worker == null:
		drop_list()
	else:
		_picks.clear()
		_was = [worker.cargo, worker.state, worker.job]
		_changes = sim().inventory.changes

## Something changed that is not the doing of the person whose turn it is: everybody is looked at again.
func drop_list() -> void:
	_people = null # what of it still holds: _look_round
	_drop_kept()

func _drop_kept() -> void:
	_kept.clear()
	_picks.clear()
	if _people != null:
		_people.erase("made")

## May the kept lists be read? Drops them first when the person whose turn it is did something since.
func _may_keep() -> bool:
	if _memo == null or _who == null:
		return false
	var changes: int = sim().inventory.changes
	if changes == _changes and _who.cargo == _was[0] and _who.state == _was[1] and is_same(_who.job, _was[2]):
		return true
	# Walking out to gather, and what goes into one's own bag there, is on no list.
	if changes != _changes or _who.cargo < _was[0] or not _who.job.is_empty() or not _was[2].is_empty():
		_drop_kept()
	_picks.clear()
	_was = [_who.cargo, _who.state, _who.job]
	_changes = changes
	return true

func _transport_jobs() -> Array:
	_count("loads")
	return _open_requests()

func _open_requests() -> Array:
	var world = sim()
	var jobs: Array = []
	var fraction := float(world.config["jobs"]["request_fraction"])
	var ledger: Ledger = world.inventory
	# Stage 1 (G1): what the town saves up for. Station inputs take it out of storage only as far as
	# their product's stock limit needs. Output is no transport request (owner, 2026-12-22): machines and
	# Camps store what they make by themselves (sim_autostore.gd), Haulers only bring goods to their use.
	var saving := pending_need().duplicate()
	for good in world.village_orders.wanted_goods():
		saving[good] = int(saving.get(good, 0)) + world.village_orders.missing(good)
	var ordered := order_needs()
	var now := int(world.clock.ticks)
	# What of a good nobody is on the way to fetch yet. Every store opens onto all of it, so the nearest one is asked.
	var fetched := {}
	var left := func(good: String) -> int:
		if not fetched.has(good):
			fetched[good] = being_fetched(good)
		return maxi(0, ledger.available(good) - int(fetched[good]))
	for sid in _dry.keys():
		if not world.stations.has(sid) or world.stations[sid].has_inputs():
			_dry.erase(sid)
	var none := {} # goods of which there is nothing to bring
	for good in Ledger.KINDS:
		if ledger.available(good) <= 0:
			none[good] = true
	for sid in world.station_ids():
		var station = world.stations[sid]
		if station.recipe_in.is_empty() or station.paused:
			continue
		# Input below the request fraction: bring the missing goods from holders that have them.
		for good in station.recipe_in:
			if none.has(good) or float(station.input.get(good, 0)) >= float(station.input_cap(good)) * fraction + 0.001:
				continue
			if station.line_of != "" and limit_reached(station):
				break
			var want: int = station.input_room_for(good) - in_transit_to(good, "station", sid)
			if want <= 0:
				continue
			if orders.has(_product_of(station)):
				want = mini(want,input_for_limit(station,good) - in_transit_to(good,"station",sid))
				if want <= 0:
					continue
			var spare := saved_draw(station, good, saving)
			if spare <= 0:
				continue
			# Who stands still for long comes before who only just stopped: 10 s count as much as half the way.
			var still := starves(station, good)
			var longer := 1.0
			if still:
				longer += float(now - int(_dry.get_or_add(sid, now))) / 100.0
			var qty := mini(want, mini(left.call(good), spare))
			if qty > 0:
				var weight := category_weight("supply") * (2.0 if ordered.has(_product_of(station)) else 1.0)
				var mark := mark_at(station.anchor)
				var source := Hubs.pickup(world, station.point)
				jobs.append({"type": "transport", "id": "in:%s:%s:%s" % [sid, good, source], "good": good, "qty": qty,
					"from": {"type": "holder", "id": source}, "to": {"type": "station", "id": sid},
					"category": "supply", "weight": weight * longer, "rank": rank_of("machines" if still else "rest", mark)})
	# Houses ask for their household supplies (food, water, ... GDD 5.7) below the request fraction: sim_housing.table.
	var homes: Dictionary = world.housing.table()
	for hid in homes["asks"]:
		var building: Dictionary = world.housing.building_of(hid)
		# "Houses first" (owner): a house that misses something for today comes before topping up buffers.
		var fed: bool = homes["fed"][hid]
		var needed: Array = world.housing.wanted_goods(building)
		var asks: Array = homes["asks"][hid]
		var meals: Dictionary = _fish_for(hid, homes["room"][hid], asks) # food and bread that fish takes the place of
		if meals["send"] > 0:
			asks = asks.filter(func(good): return not good in world.housing.FISH_FILLS) + [world.housing.FISH]
			if meals["food"]:
				needed = needed + [world.housing.FISH]
		for good in asks:
			if none.has(good):
				continue
			var want: int = int(homes["room"][hid][good]) - in_transit_to(good, "house", hid) - int(meals["comes"].get(good, 0))
			if good == world.housing.FISH:
				want = meals["send"]
			if want <= 0:
				continue
			var qty := mini(want, left.call(good))
			if qty > 0:
				var first := (1.0 if fed else HOUSE_HURRY) if needed.has(good) else COMFORT_WEIGHT
				var rank := rank_of("extras" if not needed.has(good) else ("rest" if fed else "homes"), str(building.get("priority", "normal")))
				var source := Hubs.pickup(world, Vector3(building["access"].x, 0.0, building["access"].z))
				jobs.append({"type": "transport", "id": "house:%s:%s:%s" % [hid, good, source], "good": good, "qty": qty,
					"from": {"type": "holder", "id": source}, "to": {"type": "house", "id": hid},
					"category": "supply", "weight": category_weight("supply") * first, "rank": rank})
	# Lamp posts ask for fuel (one unit burns per night).
	for lid in world.daynight.lamp_ids():
		if float(world.daynight.lamp_fuel(lid)) >= float(world.daynight.LAMP_FUEL_CAP) * fraction + 0.001:
			continue
		var lamp_want: int = world.daynight.lamp_room(lid) - in_transit_to("fuel", "lamp", lid)
		if lamp_want <= 0:
			continue
		var lamp: Dictionary = world.daynight.lamp_building(lid)
		var fuel_source := Hubs.pickup(world, Vector3(lamp["access"].x, 0.0, lamp["access"].z))
		var fuel_qty := mini(lamp_want, left.call("fuel"))
		if fuel_qty > 0:
			jobs.append({"type": "transport", "id": "lamp:%s:fuel:%s" % [lid, fuel_source], "good": "fuel", "qty": fuel_qty,
				"from": {"type": "holder", "id": fuel_source}, "to": {"type": "lamp", "id": lid},
				"category": "supply", "weight": category_weight("supply"), "rank": rank_of("rest", str(lamp.get("priority", "normal")))})
	# Construction sites ask for the materials reserved for them (picked up from holders).
	for site_id in world.site_ids():
		var site = world.sites[site_id]
		var site_weight := category_weight("build")
		var site_rank := rank_of("sites", mark_at(site.anchor, true))
		var source := Hubs.pickup(world, site.point)
		var lies := false
		for good in site.needs:
			var need := mini(site_open(site_id, good), ledger.stock_of(good))
			if need > 0:
				lies = true
				jobs.append({"type": "transport", "id": "site:%s:%s:%s" % [site_id, good, source], "good": good, "qty": need,
					"from": {"type": "holder", "id": source}, "to": {"type": "site", "id": site_id},
					"category": "build", "weight": site_weight, "rank": site_rank})
		if not lies:
			_site_since.erase(site_id)
		elif not _site_since.has(site_id):
			_site_since[site_id] = now
	for site_id in _site_since.keys():
		if not world.sites.has(site_id):
			_site_since.erase(site_id)
	return jobs

func point_of(end: Dictionary) -> Vector3:
	match str(end["type"]):
		"station":
			return sim().stations[end["id"]].point
		"site":
			return sim().sites[end["id"]].point
		"house":
			var home: Dictionary = sim().housing.building_of(end["id"])
			return Vector3(home["access"].x, 0.0, home["access"].z) if not home.is_empty() else Vector3.INF
		"lamp":
			var post: Dictionary = sim().daynight.lamp_building(end["id"])
			return Vector3(post["access"].x, 0.0, post["access"].z) if not post.is_empty() else Vector3.INF
		"holder", "locker", "gear":
			return holder_point(end["id"])
		"village":
			return sim().neighbors.post(end["id"]) if sim().neighbors.places.has(end["id"]) else Vector3.INF
	return Vector3.ZERO

## The most pressing kind first (rank_of), then weight / (walk to source + walk source -> destination); ties by job id.
## Unassigned people only bring goods to building sites: machines and houses are for people with a job.
func best_transport_job(worker) -> Dictionary:
	if not worker.route_def.is_empty():
		return route_job(worker)
	return _best_load(worker, worker.role == "unassigned")

func _best_load(worker, sites_only: bool) -> Dictionary:
	if sites_only and sim().sites.is_empty():
		return {}
	var best: Dictionary = {}
	var best_rank := 0
	var best_score := -1.0
	var jobs := transport_jobs()
	var legs := _legs(jobs)
	for i in jobs.size():
		var job: Dictionary = jobs[i]
		if sites_only and job["to"]["type"] != "site":
			continue
		var rank: int = job["rank"]
		if not best.is_empty() and rank > best_rank:
			continue
		var walk: float = Rules.planar_delta(worker.position, legs[i][0]).length() + legs[i][1]
		var score: float = float(job["weight"]) / (walk + 1.0)
		if best.is_empty() or rank < best_rank or score > best_score + 0.000001 or (absf(score - best_score) <= 0.000001 and str(job["id"]) < str(best.get("id", "~"))):
			best = job
			best_rank = rank
			best_score = score
	return best

## What one person takes of a load: as much as they carry. What still fits is for others who wait for the same good
## from the same store, the most pressing first, so one good load of fuel serves several machines on one walk.
const STOPS := 4
func taken_by(worker, job: Dictionary) -> Dictionary:
	var mine := job.duplicate()
	mine["qty"] = mini(int(job["qty"]), maxi(1, worker.cap - worker.cargo))
	var room: int = worker.cap - worker.cargo - int(mine["qty"])
	if room <= 0 or not job.has("rank") or not str(job["to"]["type"]) in ["station", "house", "lamp"]:
		return mine
	var from := point_of(job["to"])
	var others: Array = []
	for other in transport_jobs():
		if other["good"] == job["good"] and other["from"] == job["from"] and other["to"] != job["to"] and str(other["to"]["type"]) in ["station", "house", "lamp"]:
			others.append([int(other["rank"]), Rules.planar_delta(from, point_of(other["to"])).length(), str(other["id"]), other])
	others.sort()
	var left: int = sim().inventory.available(job["good"]) - being_fetched(job["good"]) - int(mine["qty"])
	var more: Array = []
	for row in others.slice(0, (int(sim().config["workers"]["hauler"]["stops"]) if sim().housing.hauls(worker) else STOPS) - 1):
		var qty := mini(mini(int(row[3]["qty"]), room), left)
		if qty <= 0:
			break
		more.append({"to": (row[3]["to"] as Dictionary).duplicate(), "qty": qty})
		room -= qty
		left -= qty
	if not more.is_empty():
		mine["more"] = more
	return mine

## Where each open load lies, and how far it has to go from there.
func _legs(jobs: Array) -> Array:
	var keep := _may_keep()
	if keep and _kept.has("legs"):
		return _kept["legs"]
	var out: Array = []
	for job in jobs:
		var source := point_of(job["from"])
		out.append([source, Rules.planar_delta(source, point_of(job["to"])).length()])
	if keep:
		_kept["legs"] = out
	return out

## A station asking for the carried good (input below capacity after goods already on the way),
## nearest first; "" when none. Gatherers bring raw goods straight to it instead of a warehouse.
func station_dropoff(worker) -> String:
	var world = sim()
	var kind: String = worker.cargo_kind
	if not Ledger.KINDS.has(kind):
		return ""
	var best := ""
	var best_distance := INF
	var short := raw_shortfall(kind) if RAW.has(kind) else 0
	for sid in world.station_ids():
		var station = world.stations[sid]
		if station.paused or station.line_of != "" or not station.recipe_in.has(kind):
			continue
		var claimed := 0
		for other in world.workers:
			if other != worker and other.drop_station == sid and other.cargo_kind == kind:
				claimed += other.cargo
		var room: int = station.input_room_for(kind) - in_transit_to(kind, "station", sid) - claimed
		# Stage 1: a load the town is short of for its pending need goes to storage, except what the station
		# needs to bring its product up to its stock limit (the same rule as inputs taken from storage).
		if short > 0 or orders.has(_product_of(station)):
			room = mini(room, input_for_limit(station, kind))
		# What is kept safe is filled up in storage first.
		if room <= 0 or unsafe(kind) > 0:
			continue
		var d: float = Rules.planar_delta(worker.position, station.point).length()
		if d < best_distance:
			best = sid
			best_distance = d
	return best

func station_point(sid: String) -> Vector3:
	return sim().stations[sid].point if sim().stations.has(sid) else Vector3.INF

## Hand the load to the station (what fits); the rest stays in the backpack for a warehouse.
func deliver_gathered(worker, sid: String) -> void:
	var world = sim()
	if not world.stations.has(sid):
		return
	var moved: int = world.stations[sid].accept_input(worker.cargo_kind, worker.cargo)
	worker.cargo -= moved
	if worker.cargo == 0:
		worker.cargo_kind = ""

## A routed transporter loops only on its own route (GDD 18.2): source -> destination for one good.
func route_job(worker) -> Dictionary:
	var world = sim()
	var ledger: Ledger = world.inventory
	var route: Dictionary = worker.route_def
	var good: String = route["good"]
	var src: Dictionary = route["from"]
	var dst: Dictionary = route["to"]
	var have := 0
	match str(src["type"]):
		"holder":
			if not ledger.has_holder(src["id"]):
				return {}
			have = mini(ledger.held(src["id"], good) - in_transit_from(good, "holder", src["id"]), ledger.available(good))
		"station":
			if not world.stations.has(src["id"]):
				return {}
			have = int(world.stations[src["id"]].output.get(good, 0)) - in_transit_from(good, "station", src["id"])
	var room := 0
	match str(dst["type"]):
		"holder":
			if not ledger.has_holder(dst["id"]):
				return {}
			room = ledger.holder_free(dst["id"]) - in_transit_to(good, "holder", dst["id"])
		"station":
			if not world.stations.has(dst["id"]):
				return {}
			room = world.stations[dst["id"]].input_room_for(good) - in_transit_to(good, "station", dst["id"])
		"house":
			room = world.housing.room_for(dst["id"], good) - in_transit_to(good, "house", dst["id"])
		"lamp":
			room = world.daynight.lamp_room(dst["id"]) - in_transit_to(good, "lamp", dst["id"])
	var qty := mini(have, room)
	if qty <= 0:
		return {}
	return {"type": "transport", "id": "route:%d" % worker.recruit_id, "good": good, "qty": qty, "from": src.duplicate(), "to": dst.duplicate(), "category": "supply", "weight": 1.0}

## The nearest door to put a load away at, "" when storage has no room for it.
func holder_with_room(near: Vector3, qty: int = 1) -> String:
	return Hubs.drop_target(sim(), near, qty)

## What a Trader is doing, in plain words (M4-04).
func trade_status(worker) -> String:
	return Trader.status(worker, sim())

## Does an endpoint refer to something that exists? (route commands and saved routes)
func endpoint_exists(end: Dictionary, as_source: bool) -> bool:
	var world = sim()
	match str(end.get("type", "")):
		"holder":
			return world.inventory.has_holder(str(end.get("id", "")))
		"station":
			return world.stations.has(str(end.get("id", "")))
		"house":
			return not as_source and not world.housing.building_of(str(end.get("id", ""))).is_empty()
		"lamp":
			return not as_source and not world.daynight.lamp_building(str(end.get("id", ""))).is_empty()
	return false

## An operator spot: a station with a free spot for an eligible tier and its product below its limit.
## Workable first, then the product the town needs most (station_need), then the nearest.
func best_operator_station(worker) -> String:
	if worker.workplace != "":
		return pinned_station(worker)
	var best := ""
	var best_need: Array = []
	var best_dist := INF
	var best_workable := false
	var best_idle := false
	for row in _open_machines():
		if not row["station"].eligible(worker.tier):
			continue
		var workable: bool = row["workable"]
		var need: Array = row["need"]
		var idle: bool = row["idle"]
		var dist: float = Rules.planar_delta(worker.position, row["station"].point).length()
		var better := false
		if best == "" or workable != best_workable:
			better = best == "" or workable
		elif int(need[0]) == int(best_need[0]) and idle != best_idle:
			better = idle
		elif need != best_need:
			better = _need_above(need, best_need)
		else:
			better = dist < best_dist - 0.000001
		if better:
			best = row["machine"] # people work a machine, all lines at once
			best_need = need
			best_dist = dist
			best_workable = workable
			best_idle = idle
	return best

## Every line with a place free at its machine and its product below its limit, with how much the town needs it.
func _open_machines() -> Array:
	var keep := _may_keep()
	if keep and _kept.has("machines"):
		return _kept["machines"]
	_count("machines")
	var world = sim()
	var saving := pending_need()
	var demand := order_needs()
	var counts := _counts()
	var out: Array = []
	for sid in world.station_ids():
		var station = world.stations[sid]
		var taken := int(counts["crew"].get(station.machine(), 0))
		if taken >= station.spots or limit_reached(station, counts):
			continue
		# A machine that stands still without a person comes before one that runs by itself.
		out.append({"station": station, "machine": station.machine(), "workable": station.can_work(), "need": station_need(station, saving, demand, counts), "idle": station.base_auto <= 0.0 and taken == 0})
	if keep:
		_kept["machines"] = out
	return out

## Stage 1: how much the town needs a station's product now, as [rank, value]; a higher rank wins, then a
## higher value. Rank 3: the product is short of what the town saves up for (the next plan or the claim)
## plus what the houses and lamps ask for (house_wants): value = units missing. Rank 2: the product is used (use_per_day: houses, station inputs, lamps,
## heating, measured construction): value = minus its days of cover beyond the pending need, so the fewest
## days first. Rank 1: nothing uses it and nothing waits for it: value = the share below its limit. Stock
## counts what is stored, on its way to storage and waiting in station buffers.
## A machine marked First counts like one the next plan waits for, one marked Last comes after all others.
func station_need(station, saving: Dictionary = {}, demand: Variant = null, counts: Dictionary = {}) -> Array:
	var need: Array
	if _memo != null and _memo.has("pending") and is_same(saving, _memo["pending"]) and _may_keep():
		# It is the good that is needed: all machines that make it are needed as much.
		var needs: Dictionary = _kept.get_or_add("needs", {})
		var product := _product_of(station)
		if not needs.has(product):
			needs[product] = _station_need(station, saving, demand, counts)
		need = needs[product]
	else:
		need = _station_need(station, saving, demand, counts)
	match mark_at(station.anchor):
		"high":
			return [4, need[1]]
		"low":
			return [0, need[1]]
	return need

func _station_need(station, saving: Dictionary = {}, demand: Variant = null, counts: Dictionary = {}) -> Array:
	var product := _product_of(station)
	if product == "":
		return [0, 0.0]
	if counts.is_empty():
		counts = _counts()
	var have := float(sim().inventory.stock_of(product)) + float(counts["coming"].get(product, 0)) + float(counts["made"].get(product, 0))
	var pending := float(saving.get(product, 0)) + float(house_wants(product))
	var ordered := int((order_needs() if demand == null else demand).get(product,0))
	if ordered > 0 and have < float(sim().inventory.stock_of(product)) + ordered:
		return [3, maxf(float(ordered),pending-have)]
	if have < pending:
		return [3, pending - have]
	# Below what is kept safe: before everything that is only used, the emptiest first.
	var wanted := float(safe_of(product))
	var free := have - float(set_aside(product))
	if free < wanted:
		return [2, 1.0 + (wanted - free) / wanted]
	var use := use_per_day(product)
	if use > 0.000001:
		return [2, -(have - pending) / use]
	return [1, stock_need(station)]

## Units of a good the houses and lamp posts ask for right now: the room in their supply buffers, less what is
## on its way. An empty house still asks (it must hold a day of supplies before a wanderer moves in).
func house_wants(good: String) -> int:
	if _memo == null:
		return _house_wants(good)
	var key := "wants:" + good
	if not _memo.has(key):
		_memo[key] = _house_wants(good)
	return _memo[key]

func _house_wants(good: String) -> int:
	var world = sim()
	var now: Variant = _now()
	if now == null:
		now = people_now()
	# What all homes together have room for, less what is on its way to one of them.
	var homes: Dictionary = world.housing.table()
	var total := int(homes["all"].get(good, 0))
	if total > 0:
		var on_way: Dictionary = now["to"].get("house", {})
		for hid in on_way:
			total -= mini(int(on_way[hid].get(good, 0)), int(homes["room"].get(hid, {}).get(good, 0)))
	if good == "fuel":
		var lamps: Dictionary = now["to"].get("lamp", {})
		for lid in world.daynight.lamp_ids():
			total += maxi(0, world.daynight.lamp_room(lid) - int(lamps.get(lid, {}).get("fuel", 0)))
	return total

## A workable station whose product the houses, lamps or the pending need are short of (rank 3).
## Here and below only the lines people work at count: a line that runs alone needs nobody.
func urgent_station(station) -> bool:
	var saving := pending_need()
	return sim().crew_lines(station.id).any(func(line): return line.can_work() and int(station_need(line, saving)[0]) >= 3)

## Some line of this machine could work now.
func workable(station) -> bool:
	return sim().crew_lines(station.id).any(func(line): return line.can_work())

## The most needed line of a machine: its rank (station_need).
func _rank(station, saving: Dictionary, demand: Variant) -> int:
	var best := 0
	for line in sim().crew_lines(station.id):
		if not limit_reached(line):
			best = maxi(best, int(station_need(line, saving, demand)[0]))
	return best

## The lines people work at go on, slower, when they leave.
func _goes_alone(id: String) -> bool:
	return sim().crew_lines(id).all(func(line): return line.base_auto > 0.0)

func _need_above(a: Array, b: Array) -> bool:
	if int(a[0]) != int(b[0]):
		return int(a[0]) > int(b[0])
	return float(a[1]) > float(b[1]) + 0.000001

## Stage 1: should an unpinned Maker leave the station it runs? Yes when its product reached the stock
## limit (it would only stand there), or when nothing uses its product while another station this person
## can run has a free spot and a product the town does use or waits for, or when it cannot work now.
func operator_should_leave(worker, station) -> bool:
	if worker.workplace != "":
		return false
	if sim().crew_lines(station.id).all(func(line): return limit_reached(line)):
		return true
	var saving := pending_need()
	var demand := order_needs()
	if not demand.is_empty() and not sim().crew_lines(station.id).any(func(line): return demand.has(_product_of(line))):
		var candidate := best_operator_station(worker)
		if candidate!="" and sim().crew_lines(candidate).any(func(line): return demand.has(_product_of(line))) and urgent_station(sim().stations[candidate]):
			return true
	var rank := _rank(station, saving, demand)
	if _goes_alone(station.id):
		# This machine goes on without its Maker: help one that stands still, when it is needed as much.
		var still := best_operator_station(worker)
		if still != "":
			var st = sim().stations[still]
			if not _goes_alone(still) and spots_taken(still) == 0 and workable(st) and _rank(st, saving, demand) >= maxi(2, rank):
				return true
	# A machine that stands still with nothing on its way to it does not hold its Maker, however much its
	# product is wanted: the parts it waits for may be waiting for this very person.
	var stuck: bool = not workable(station) and not sim().crew_lines(station.id).any(func(line): return line.recipe_in.keys().any(func(good): return in_transit_to(good, "station", line.id) > 0))
	if rank >= 2 and not stuck:
		return false
	var other := best_operator_station(worker)
	if other == "" or other == station.id:
		return false
	var there = sim().stations[other]
	return workable(there) and _rank(there, saving, demand) >= 2

## Units of an input a station still needs to bring its product up to the stock limit. Stage 1: 0 when the
## product has no stock limit (ammo, food from a farm, packs, or the player's "no limit"): nothing
## says how much of it the town needs, so such a station earns no share of goods being saved up.
func input_for_limit(station, good: String) -> int:
	var product := _product_of(station)
	if product == "" or not has_limit(product) or not station.recipe_in.has(good):
		return 0
	var room: int = stock_room(product)
	if orders.has(product):
		room = mini(room,order_shortfall(product))
	var per_cycle: int = maxi(1, int(station.recipe_out[product]))
	var cycles: int = int(ceil(float(maxi(0, room)) / float(per_cycle)))
	return maxi(0, cycles * int(station.recipe_in[good]) - int(station.input.get(good, 0)))

## Units of an input a station may take out of storage now (Stage 1, G1). The rule: a good the town is
## saving up for (the pending claim or the plans head) leaves storage for a station only above that need
## (spendable stock minus the need); below it, only as much as the station needs to bring its product up
## to its stock limit. A product without a limit gets no share of the saved goods.
## Why a machine gets nothing of a stored good although there is some: the id of the village that
## ordered it, or "".
func held_back(station, good: String) -> String:
	var world = sim()
	if world.inventory.stock_of(good) <= 0:
		return ""
	var saving: Dictionary = pending_need().duplicate()
	var ordered: int = world.village_orders.missing(good)
	saving[good] = int(saving.get(good, 0)) + ordered
	if ordered > 0 and saved_draw(station, good, saving) <= 0:
		for id in world.neighbors.order:
			if world.village_orders.accepted(id) and world.village_orders.left(id, good) > 0:
				return id
	return ""

## What a second or third product line leaves in store for everything else.
const LINE_LEAVES := {"planks": 8, "metal": 4, "cloth": 2, "food": 10, "fuel": 4, "tools": 2, "steel": 1}

func saved_draw(station, good: String, saving: Dictionary) -> int:
	var spare := for_machines(station, good)
	if int(saving.get(good, 0)) <= 0:
		return spare
	return mini(spare, maxi(spare - int(saving[good]), input_for_limit(station, good)))

## How far a station's product is below its limit: (limit - stock) / limit, 1.0 with no limit. Stage 1:
## output still waiting in station buffers counts as stock here.
func stock_need(station) -> float:
	var product := _product_of(station)
	var limit := effective_limit(product) if product != "" else -1
	if limit <= 0:
		return 1.0
	var counts := _counts()
	var stored: float = float(sim().inventory.stock_of(product)) + float(counts["coming"].get(product, 0)) + float(counts["made"].get(product, 0))
	return clampf((float(limit) - stored) / float(limit), 0.0, 1.0)

## True when storage holds the stock limit of this station's product ("stock reached").
func order_shortfall(product: String) -> int:
	var missing := stock_room(product)
	for sid in sim().station_ids():
		var st = sim().stations[sid]
		missing -= maxi(0,int(st.output.get(product,0)) - in_transit_from(product,"station",sid))
	return maxi(0,missing)

## It is a question about the good, not about the machine: ten machines that make the same get one answer, until something
## comes into a store or leaves it.
var _full := {}
var _full_of := Vector2i(-1, -1)
func limit_reached(station, counts: Dictionary = {}) -> bool:
	if station.paused:
		return true
	var product := _product_of(station)
	if orders.has(product):
		return order_shortfall(product)<=0
	if product == "":
		return false
	var alone: bool = not station.alone.is_empty()
	if _memo == null or _now() == null:
		return (alone or has_limit(product)) and machine_room(station, product, counts) <= 0
	var now := Vector2i(_turn, sim().inventory.changes)
	if now != _full_of:
		_full_of = now
		_full = {}
	var key := product + LINE if alone else product
	if not _full.has(key):
		var full: bool = (alone or has_limit(product)) and machine_room(station, product, counts) <= 0
		if _full_of != now: # asked again on the way here
			return full
		_full[key] = full
	return _full[key]
const LINE := " alone"

func _product_of(station) -> String:
	return str(station.recipe_out.keys()[0]) if not station.recipe_out.is_empty() else ""

## The station a pinned operator works at, or "" while it cannot (not eligible or no free spot).
func pinned_station(worker) -> String:
	return "" if pin_problem(worker) != "" else str(worker.workplace)

## Why a pinned person cannot work at their station right now ("" when they can).
func pin_problem(worker) -> String:
	var world = sim()
	if worker.workplace == "":
		return ""
	if camps().has(worker.workplace):
		return ""
	if not world.stations.has(worker.workplace):
		return "Waiting: the station is gone."
	var station = world.stations[worker.workplace]
	if not station.eligible(worker.tier):
		return "Waiting for an available Maker."
	var mine: bool = worker.job.get("type") == "operate" and worker.job.get("station") == worker.workplace
	if not mine and spots_taken(worker.workplace) >= world.places(worker.workplace):
		return "Waiting: no free spot."
	return ""

## A soft ceiling for automatic harvesting only. Existing cargo is always delivered.
## Count each queued cost against surplus once, including repeated plans for the same good.
## Everybody who gathers asks in every step: kept for the step until a store, the layout or the plans change.
const PLAN_ROOM := 8
func plan_room() -> int:
	var town = sim().settlement
	if town.plans.is_empty():
		return 0
	if _memo == null:
		return _plan_room()
	var made_of := [sim().inventory.changes, town.revision, town.plans.size(), town.sites.size()]
	if _memo.get("plan room of") != made_of:
		_memo["plan room of"] = made_of
		_memo["plan room"] = _plan_room()
	return _memo["plan room"]

func _plan_room() -> int:
	var world = sim()
	var total := 0
	var left := {}
	for plan in world.settlement.plans:
		var cost: Dictionary = world.settlement.price(plan.kind, plan.anchor)
		for good in cost:
			if good in RAW:
				continue
			if not left.has(good):
				left[good] = world.inventory.available(good)
			var used := mini(left[good],cost[good])
			left[good] -= used
			total += int(cost[good]) - used
			if total >= PLAN_ROOM:
				return PLAN_ROOM
	return total

func gather_room() -> int:
	var world = sim()
	var free: int = world.inventory.free_storage()
	if free <= 0 or world.settlement.plans.is_empty():
		return free
	var reserved := plan_room()
	if reserved == 0:
		return free
	for w in world.workers:
		if w.health_status == "healthy" and w.cargo_kind in RAW and w.job.is_empty():
			reserved += w.cargo
	return maxi(0,free-reserved)

## Open work for undirected gatherers requires a live field and free storage.
func gather_open(kind: String, center: Vector3 = Vector3.INF, radius: float = INF) -> bool:
	var world = sim()
	return gather_room() > 0 and world.fields.has_gatherable(kind, center, radius)

func _carried(kind: String) -> int:
	var total := 0
	for worker in sim().workers:
		if worker.health_status == "healthy" and worker.cargo_kind == kind:
			total += worker.cargo
	return total

## Generalist: the best available job among gather (food/wood/scrap) and transport (supply/storage),
## in the player's category order. Returns "wood"/"scrap"/"food"/"transporter" or "".
func generalist_choice(worker) -> String:
	for category in category_order:
		match str(category):
			"food", "wood", "scrap":
				if gather_open(category):
					return category
			"supply", "storage", "build":
				if category == "build" and sim().job_board.best_build_site(worker) != "":
					return "builder"
				for job in transport_jobs():
					if job["category"] == category:
						return "transporter"
	return ""

## Gatherers seek the fewest days of cover and carry deliveries when gathering is unavailable.
func gatherer_choice(worker) -> String:
	return _gather_pick(worker, true)

## Unassigned people help at a building site first (carry, then build), and else gather the good with the fewest
## days of cover. They never run a machine: that is a job to give.
func unassigned_choice(worker) -> String:
	var help := site_help(worker)
	return help if help != "" else _gather_pick(worker, false)

## What there is to do at the building sites: goods to bring, else work for one more pair of hands.
func site_help(worker) -> String:
	if sim().sites.is_empty():
		return ""
	if not _best_load(worker, true).is_empty():
		return "transporter"
	return "builder" if best_build_site(worker) != "" else ""

## Should somebody unassigned who is out gathering come for a site? With an empty bag at once; with a load only
## when nobody else is on the way back already, so one tree does not lose all its people for two planks.
func site_calls(worker) -> bool:
	if site_help(worker) == "":
		return false
	return worker.cargo == 0 or not sim().workers.any(func(w): return w != worker and w.role == "unassigned" and w.health_status == "healthy" and w.state == "returning")

## Site -> since when goods for it lie in store and nobody is on the way for all of them. Not saved.
var _site_since: Dictionary = {}
const SITE_PATIENCE := 150

## Goods lie ready for a site and no Hauler brings them: there is none, or for 15 seconds none had a hand free. Then
## Gatherers and Makers bring them too, whatever they are at.
func site_forgotten(worker) -> bool:
	if sim().sites.is_empty():
		return false
	if sim().workers.any(func(w): return w.requested_role == "hauler" and w.health_status == "healthy" and w.route_def.is_empty()) and not _site_since.values().any(func(since): return int(sim().clock.ticks) - int(since) >= SITE_PATIENCE):
		return false
	return not _best_load(worker, true).is_empty()

## A site that could go on and has nobody at it: one person goes there before any machine, so that a town where a
## machine is always urgent still builds.
func site_stands_still(worker) -> bool:
	var id := best_build_site(worker)
	return id != "" and builders_taken(id) == 0

func _gather_pick(worker, helps: bool) -> String:
	if helps and site_forgotten(worker):
		return "transporter"
	# M1-07: a Camp Gatherer only considers what lies inside the Camp's ring.
	var ring := ring_of(worker)
	var best := _pick_kind(worker, ring.get("center", Vector3.INF), ring.get("radius", INF))
	if best == "" and sim().out.lives_out(worker): # their land is bare: like everybody else until it has grown back
		best = _pick_kind(worker, Vector3.INF, INF)
	if best != "":
		return best
	if not helps:
		return ""
	# Nothing worth gathering now: a Gatherer builds, carries or lends a hand at a machine until there is.
	if best_build_site(worker) != "":
		return "builder"
	if not best_transport_job(worker).is_empty():
		return "transporter"
	if worker.workplace == "":
		var sid := best_operator_station(worker)
		if sid != "" and workable(sim().stations[sid]):
			return "operator"
	return ""

## A Gatherer who helps at a machine goes back when a whole load is worth fetching again.
func gather_again(worker) -> bool:
	var ring := ring_of(worker)
	return _pick_kind(worker, ring.get("center", Vector3.INF), ring.get("radius", INF), worker.cap) != ""

## The raw good to gather inside a ring (everywhere with no ring), "" when none is open.
## `load`: room for that many more units must be left under the limits.
func _pick_kind(worker, center: Vector3, radius: float, load: int = 0) -> String:
	# The same person asks twice in one look round (for a place at a Camp, and then what to do).
	var key := [center, radius, load, worker.barred, worker.position]
	if _who != worker or not _may_keep():
		return _picked_kind(worker, center, radius, load)
	if not _picks.has(key):
		_picks[key] = _picked_kind(worker, center, radius, load)
	return _picks[key]

func _picked_kind(worker, center: Vector3, radius: float, load: int) -> String:
	var world = sim()
	if gather_room() <= 0:
		return ""
	_count("picks")
	var distances: Dictionary = world.fields.nearest_by_kind(worker.position, center, radius)
	if distances.is_empty():
		return ""
	var best := ""
	var best_cover := INF
	var best_dist := INF
	var best_short := 0
	var best_mark := 0
	var need := pending_need().duplicate() # the figures kept for the step stay as they are
	var required := order_needs()
	for input in required:
		if input in RAW:
			need[input] = maxi(need.get(input,0),world.inventory.available(input)+int(required[input]))
	for good in RAW:
		need[good] = maxi(need.get(good, 0), safe_of(good))
	# A House waiting on planks must not starve the Sawmill behind it of scrap.
	for plan in world.settlement.plans:
		var cost: Dictionary = world.settlement.price(plan.kind, plan.anchor)
		var ready := true
		for good in cost:
			if good not in RAW and world.inventory.available(good) < cost[good]:
				ready = false
				break
		if ready:
			for good in RAW:
				need[good] = maxi(need.get(good,0),cost.get(good,0))
			break
	# Raw goods together leave room for what the machines make. The reserve and what is promised to sites cannot
	# be spent, so they do not count as "enough"; but some of the storage always stays free.
	var have := {}
	var raw_total := load
	var coming := load
	var on_ways := {}
	for good in RAW:
		var on_way := _coming(good, worker)
		on_ways[good] = on_way
		coming += on_way
		have[good] = world.inventory.available(good) + on_way + load
		raw_total += int(have[good]) - load
	var room: int = world.inventory.free_storage() - coming
	var crowded: bool = raw_total >= raw_most("all") or room <= raw_most("free")
	for category in category_order:
		var kind := str(category)
		if not kind in ["food", "wood", "scrap"] or not distances.has(kind) or kind == worker.barred:
			continue
		# Stage 1 (G1): a raw good still short for what the town saves up for (the pending claim,
		# the plans head) wins, the largest shortfall first; otherwise M1-05: the good with the
		# fewest days of cover first, the nearer field breaking ties. A good with less than a day of
		# cover (houses about to go unsupplied) is never passed over for savings: it outranks any shortfall.
		# Who is out for it already counts with a full load, or everybody would run for the same berries.
		var cover: float = world.facts.cover_days(kind, on_ways[kind])
		var short: int = maxi(0, raw_shortfall(kind, need, true) - on_ways[kind])
		if cover < 1.0:
			short = 1 << 20
		# Storage is small: no raw good takes more than its share of it (a quarter more when it is needed), so
		# people never fill it with one thing and block everything else.
		# With less than a day of it left that share does not count; the room kept free does, unless it is food or
		# there is next to none.
		# (Half of that room, 2026-12-28: a town with 280 places free sat on 5 wood while its Sawmills stood still.)
		# What the town saves up for may use that room too while it fits: else it would wait for ever.
		if crowded and (cover >= 1.0 or (kind != "food" and int(have[kind]) >= worker.cap and room * 2 <= raw_most("free"))) and (short <= 0 or cover < 1.0 or room < mini(short, worker.cap)):
			continue
		if cover >= 1.0 and int(have[kind]) >= maxf(raw_most(kind) * (1.25 if short > 0 else 1.0), safe_of(kind)):
			continue
		var dist: float = distances[kind]
		var better := false
		var mark := int(MARKS[raw_marks.get(kind, "normal")])
		if best != "" and mark != best_mark:
			better = mark < best_mark
		elif short != best_short and (short > 0 or best_short > 0):
			better = short > best_short
		else:
			better = cover < best_cover - 0.000001 or (absf(cover - best_cover) <= 0.000001 and dist < best_dist)
		if better:
			best = kind
			best_cover = cover
			best_dist = dist
			best_short = short
			best_mark = mark
	return best

## Something grows or lies in reach, but there is enough of it (or no room for more).
func enough_stored(worker) -> bool:
	var key := "enough:%s" % worker.camp_id
	if _memo != null and _memo.has(key):
		return _memo[key]
	var ring: Dictionary = camp_ring(worker.camp_id) if worker.camp_id != "" else {}
	var out := RAW.any(func(kind): return sim().fields.has_gatherable(kind, ring.get("center", Vector3.INF), ring.get("radius", INF)))
	if _memo != null:
		_memo[key] = out
	return out

## What of all storage one raw good may fill on its own (its ceiling), all of them ("all"), and what
## gathering always leaves free ("free").
func raw_most(kind: String) -> int:
	var world = sim()
	if RAW.has(kind):
		return world.shelf.ceiling(kind)
	return int(world.inventory.storage_capacity * float(world.config["jobs"].get("raw_share", {}).get(kind, 0.0 if kind == "free" else 1.0)))

## What others bring of it: their load, and a full load for who is still at it.
func _coming(kind: String, but) -> int:
	var total := 0
	for w in sim().workers:
		if w == but or w.health_status != "healthy":
			continue
		if w.task == kind and w.state in ["outbound", "gathering"]:
			total += w.cap
		elif w.cargo_kind == kind:
			total += w.cargo
	return total

## Camps (M1-07) ------------------------------------------------------------------------------
## The built Camps: holder id -> {door, slots, reach}. A Camp's ring is its reach around its door.
func camps() -> Dictionary:
	var out := {}
	var town = sim().settlement
	var roomier := int(sim().skills.power("g_camp"))
	for b in town.buildings:
		if str(b["kind"]) != "camp":
			continue
		var spec: Dictionary = town.level_spec("camp", int(b.get("level", 1)))
		out[town.holder_id("camp", b["anchor"])] = {"door": Vector3(b["access"]), "slots": int(spec.get("slots", 1)) + roomier, "reach": float(spec.get("reach", 12.0))}
	return out

## Where this Gatherer gathers: round their Camp, on the land they live on, or anywhere ({}).
func ring_of(worker) -> Dictionary:
	return camp_ring(worker.camp_id) if worker.camp_id != "" else sim().out.ring(worker.recruit_id)

## {center, door, radius} of a Camp, {} when it is gone.
func camp_ring(camp_id: String) -> Dictionary:
	var all := camps()
	if not all.has(camp_id):
		return {}
	return {"center": all[camp_id]["door"], "door": all[camp_id]["door"], "radius": all[camp_id]["reach"]}

## Gatherers working from a Camp.
func camp_members(camp_id: String) -> int:
	var count := 0
	for w in sim().workers:
		if w.health_status == "healthy" and w.requested_role == "gatherer" and w.camp_id == camp_id:
			count += 1
	return count

## Keep this Gatherer's Camp slot, or take a free one at the nearest Camp (free Gatherers fill the slots,
## nearest first, as they pick their next task). Returns the Camp id or "".
func camp_for(worker) -> String:
	if sim().out.lives_out(worker):
		worker.camp_id = ""
		return ""
	var all := camps()
	if worker.workplace != "" and all.has(worker.workplace) and worker.requested_role == "gatherer":
		# A pinned Gatherer always works from the Camp they are pinned to; they take a slot from an unpinned one.
		worker.camp_id = worker.workplace
		var slots: int = int(all[worker.workplace]["slots"])
		while camp_members(worker.workplace) > slots:
			var drop = null
			for w in sim().workers:
				if w.camp_id == worker.workplace and w.workplace == "" and (drop == null or w.recruit_id > drop.recruit_id):
					drop = w
			if drop == null:
				break
			drop.camp_id = ""
		return worker.camp_id
	# Stage 1: an unpinned Gatherer works from a Camp only for the good they would gather anyway (the free
	# pick: short for the pending need first, then the fewest days of cover). A Camp that cannot reach that
	# good does not hold them, so a scrap Camp no longer piles up scrap while the houses run out of food.
	var wanted := _pick_kind(worker, Vector3.INF, INF) if worker.requested_role == "gatherer" and worker.workplace == "" else ""
	if worker.camp_id != "" and all.has(worker.camp_id) and camp_reaches(worker.camp_id, wanted):
		return worker.camp_id
	worker.camp_id = ""
	if wanted == "":
		return ""
	var best := ""
	var best_dist := INF
	for id in all:
		if camp_members(id) >= int(all[id]["slots"]) or not camp_reaches(id, wanted):
			continue
		var dist: float = Rules.planar_delta(worker.position, all[id]["door"]).length()
		if dist < best_dist - 0.000001:
			best = id
			best_dist = dist
	worker.camp_id = best
	return best

## Can a Camp reach a live field of this raw good (and take its drop-offs)?
func camp_reaches(camp_id: String, kind: String) -> bool:
	var ring := camp_ring(camp_id)
	return kind != "" and not ring.is_empty() and gather_open(kind, ring["center"], ring["radius"])

## What a Camp can reach: counts of trees, bushes and piles inside its ring (for the UI).
func camp_reach_contents(camp_id: String) -> Dictionary:
	var ring := camp_ring(camp_id)
	if ring.is_empty():
		return {"trees": 0, "bushes": 0, "piles": 0}
	return sim().fields.contents_in_reach(ring["center"], ring["radius"])

## Maker (Phase 3): build a site that can take work, else run a station, else carry a waiting
## delivery. A Maker pinned to a station always runs that station.
func maker_choice(worker) -> String:
	if worker.workplace != "":
		return "operator"
	var sid := best_operator_station(worker)
	# Stage 1: a station whose product the houses or the next plan are waiting for (station_need rank 3)
	# comes before building: an unsupplied house takes no wanderer, so a site can wait for its Maker.
	if sid != "" and not site_stands_still(worker) and urgent_station(sim().stations[sid]):
		return "operator"
	if best_build_site(worker) != "":
		return "builder"
	if site_forgotten(worker):
		return "transporter"
	if sid != "" and workable(sim().stations[sid]):
		return "operator"
	if not best_transport_job(worker).is_empty():
		return "transporter"
	return "operator" if sid != "" else ""

## Snapshot of every job and who holds it, for the UI and tests.
func listing() -> Array:
	var world = sim()
	var out: Array = []
	for kind in ["food", "wood", "scrap"]:
		var holders: Array = []
		for worker in world.workers:
			if worker.health_status == "healthy" and worker.work_kind() == kind:
				holders.append(worker.recruit_id)
		out.append({"type": "gather", "id": "gather:" + kind, "category": kind, "open": gather_open(kind), "workers": holders})
	for job in transport_jobs():
		var holders: Array = []
		for worker in world.workers:
			if worker.job.get("type") == "transport" and worker.job["good"] == job["good"] and worker.job["to"] == job["to"]:
				holders.append(worker.recruit_id)
		out.append({"type": "transport", "id": job["id"], "category": job["category"], "open": true, "workers": holders, "qty": job["qty"]})
	for sid in world.site_ids():
		var holders: Array = []
		for worker in world.workers:
			if worker.job.get("type") == "build" and worker.job.get("site") == sid:
				holders.append(worker.recruit_id)
		out.append({"type": "build", "id": "build:" + sid, "category": "build", "open": holders.size() < world.sites[sid].max_builders and world.sites[sid].materials_allow_next_unit(), "workers": holders})
	for sid in world.machine_ids():
		if world.places(sid) == 0:
			continue # it runs by itself: no job for anybody
		var holders: Array = []
		for worker in world.workers:
			if worker.job.get("type") == "operate" and worker.job.get("station") == sid:
				holders.append(worker.recruit_id)
		out.append({"type": "operate", "id": "operate:" + sid, "category": "supply", "open": holders.size() < world.places(sid), "workers": holders})
	return out
