extends RefCounted
## Stage 3, M5-02 "Growth: 1 a day (2 at Engineers), from three sources" (master 6b, 4.3).
## Newcomers share one daily limit (balance.json growth.per_day, growth.per_day_engineers once the town
## has Engineers). Sources:
##  - Wanderer: a free bed in a supplied house and 1 food above the reserve (nothing is spent). Walks up
##    the south road at dawn.
##  - Village migrant: a found valley village at Friendly or above sends one every
##    growth.migrant_every_days days (4 at Friendly, 2 at Trusted), into a free bed in a supplied house.
##    Walks in from that village's post; the toast names the village.
##  - Rescue: the stranded survivor the hero finds (the opportunity site; finds proper are M6-03). Joins
##    where the hero is and walks home behind them; sleeps at HQ when no bed is free. Counts toward the
##    day's limit like everyone else, so it waits for tomorrow when the day is full.
## Nobody is spawned at HQ. The founders' move from shelters into supplied houses (sim_housing._move_in)
## is not an arrival and does not use the limit. Pure helpers over SimHousing's saved counters
## (last_arrival_day, arrivals_on_day, migrant_days); simulated time only, no offline arrivals.
const Content = preload("res://scripts/core/content.gd")
## Where wanderers appear: the end of the road (south), walking in to their home.
const ROAD_ENTRY := Vector3(0.0, 0.0, 20.0)

static func cfg(sim) -> Dictionary:
	return sim.config.get("growth", {})

## Newcomers allowed per day: 1, or 2 once the town has Engineers.
static func daily_limit(sim) -> int:
	var g := cfg(sim)
	if Content.tier_rank(str(sim.housing.settlement_tier)) >= Content.tier_rank("engineers"):
		return int(g.get("per_day_engineers", 2))
	return int(g.get("per_day", 1))

## Arrivals already counted on this day.
static func arrivals_on(housing, day: int) -> int:
	return int(housing.arrivals_on_day) if int(housing.last_arrival_day) == day else 0

## How many more newcomers this day still allows.
static func room_on(sim, day: int) -> int:
	return maxi(0, daily_limit(sim) - arrivals_on(sim.housing, day))

## Count one arrival on this day (all three sources).
static func record(housing, day: int) -> void:
	if int(housing.last_arrival_day) == day:
		housing.arrivals_on_day = int(housing.arrivals_on_day) + 1
	else:
		housing.last_arrival_day = day
		housing.arrivals_on_day = 1

## The first house with a free bed that is supplied ("" when none).
static func free_home(housing) -> String:
	for id in housing.house_ids():
		if housing.free_beds(id) > 0 and housing.supplied(id):
			return id
	return ""

static func free_bed(housing) -> String:
	for id in housing.house_ids():
		if housing.free_beds(id) > 0:
			return id
	return ""

## Valley villages that can send migrants (found, not a frontier holding), in the neighbours' order.
static func villages(sim) -> Array:
	var nb = sim.neighbors
	var out: Array = []
	for id in nb.order:
		if nb.places.has(id) and not nb.frontier.has(id) and not nb.is_holding(id) and nb.found(id):
			out.append(id)
	return out

## Days between migrants from this village (0 = none: below Friendly).
static func migrant_every(sim, village: String) -> int:
	var level: int = sim.neighbors.friend_level(village)
	var every: Dictionary = cfg(sim).get("migrant_every_days", {})
	if level >= 2:
		return int(every.get("trusted", 2))
	if level >= 1:
		return int(every.get("friendly", 4))
	return 0

## Days until this village's next migrant is due, counted from `day` (0 = due; -1 = never: not Friendly).
static func migrant_in(sim, village: String, day: int) -> int:
	var every := migrant_every(sim, village)
	if every <= 0:
		return -1
	if not sim.housing.migrant_days.has(village):
		return 0
	return maxi(0, int(sim.housing.migrant_days[village]) + every - day)

## The village whose migrant is due on this day ("" when none): the one waiting longest, then neighbours' order.
static func migrant_due(sim, day: int) -> String:
	var best := ""
	var best_last := 2000000000
	for id in villages(sim):
		if migrant_in(sim, id, day) != 0:
			continue
		var last := int(sim.housing.migrant_days.get(id, -1))
		if best == "" or last < best_last:
			best = id
			best_last = last
	return best

## Dawn: newcomers walk in while the day's limit, beds and food allow (migrants first: they are due).
static func on_dawn(sim, day: int) -> int:
	var count := 0
	while room_on(sim, day) > 0:
		var village := migrant_due(sim, day)
		var came := arrive(sim, day, "migrant", village) if village != "" else false
		if not came:
			came = arrive(sim, day, "wanderer")
		if not came:
			break
		count += 1
	return count

const HIRE_FOOD := 4

static func hire_problem(sim) -> String:
	return str(hire_blocker(sim).get("text", ""))

## The one thing that stops hiring now, and where it is fixed ({} = nothing does):
## {text, act: "wait" | "build" | "look" | "food", point? (the house that lacks supplies)}.
static func hire_blocker(sim) -> Dictionary:
	if sim.combat_active:
		return {"text": "Finish the fight first", "act": "wait"}
	var housing = sim.housing
	if free_home(housing).is_empty():
		for id in housing.house_ids():
			if housing.free_beds(id) <= 0:
				continue
			var house: Dictionary = housing.building_of(id)
			var need: Dictionary = housing.daily_need(house)
			for good in need:
				var short: int = int(need[good]) - housing.supply_count(id, str(good))
				if short > 0:
					return {"text": "A free bed needs %d %s in its house" % [short, str(good).replace("_", " ")], "act": "look", "point": house["access"]}
		return {"text": "Build a House: no free bed", "act": "build"}
	if sim.faction.living_count() >= housing.population_cap():
		return {"text": "Build a House: no free bed", "act": "build"}
	var missing: int = HIRE_FOOD - sim.inventory.available("food")
	return {"text": "%d more food needed" % missing, "act": "food"} if missing > 0 else {}

## Paid hires use the same road and beds as dawn arrivals but no daily slot.
## One newcomer walks in. Automatic arrivals need room in the day's limit and a
## free bed in a supplied house; a wanderer also needs 1 food above the reserve.
static func arrive(sim, day: int, source: String, village: String = "") -> bool:
	var housing = sim.housing
	if source == "hire":
		if hire_problem(sim) != "":
			return false
	elif not source in ["freed", "woken"] and room_on(sim, day) <= 0: # who was set free from a nest comes on top
		return false
	# "woken": they lived there while nobody looked (sim_far_town.gd), also when the home ran short of something.
	var home := free_home(housing) if source != "woken" else free_bed(housing)
	if home.is_empty():
		return false
	if source == "wanderer" and sim.inventory.available("food") < 1:
		return false
	if source == "migrant" and (village == "" or migrant_in(sim, village, day) != 0):
		return false
	if sim.faction.living_count() >= housing.population_cap():
		return false
	if source == "hire" and not sim.inventory.transact({"food": HIRE_FOOD}, {}):
		return false
	var arrival: int = sim.faction.arrive()
	if arrival < 0:
		return false
	var worker = sim.admit_worker(arrival)
	worker.house_id = home
	var entry: Vector3 = ROAD_ENTRY
	if source == "migrant":
		entry = sim.neighbors.post(village)
	if sim.settlement.worker_path(entry, sim.settlement.HQ).is_empty():
		entry = ROAD_ENTRY
		if sim.settlement.worker_path(entry, sim.settlement.HQ).is_empty():
			entry = sim.settlement.open_point_near(worker.home)
	worker.position = entry
	worker._start_role()
	if not source in ["hire", "freed", "woken"]:
		record(housing, day)
		housing.wanderers_total += 1
	var event := {"type": "wanderer_arrived", "id": arrival, "house": home, "source": source}
	if source == "migrant":
		housing.migrant_days[village] = day
		event["village"] = village
		event["village_name"] = str(sim.neighbors.def(village).get("name", village))
	else:
		var hint: Dictionary = sim.neighbors.wanderer_hint()
		if not hint.is_empty():
			event["hint"] = hint["text"]
			event["hint_village"] = hint["id"]
	sim.emit_event(event)
	housing.refresh()
	return true

## A rescue may join today (the day's limit is not used up).
static func rescue_allowed(sim) -> bool:
	return room_on(sim, sim.clock.day_index()) > 0

## Count a rescue toward today's limit.
static func record_rescue(sim) -> void:
	record(sim.housing, sim.clock.day_index())

# --- what the goal card shows -----------------------------------------------------------------------
## "Next newcomer at dawn: a wanderer" / "...: a migrant from Millbrook" / the first thing missing.
static func next_line(sim) -> String:
	var day: int = sim.clock.day_index() + 1
	if free_home(sim.housing).is_empty():
		return "Next newcomer: needs a free bed in a stocked house"
	var village := migrant_due(sim, day)
	if village != "":
		return "Next newcomer at dawn: a migrant from %s" % str(sim.neighbors.def(village).get("name", village))
	if sim.inventory.available("food") < 1:
		return "Next newcomer: needs 1 food above the reserve"
	return "Next newcomer at dawn: a wanderer"

## The three sources in one line: "Newcomers 1 a day · wanderers · Millbrook migrant in 3 days · a survivor to rescue".
static func sources_line(sim) -> String:
	var day: int = sim.clock.day_index() + 1
	var parts: PackedStringArray = ["Newcomers %d a day" % daily_limit(sim), "wanderers"]
	var soonest := ""
	var soonest_days := -1
	for id in villages(sim):
		var days := migrant_in(sim, id, day)
		if days >= 0 and (soonest_days < 0 or days < soonest_days):
			soonest = id
			soonest_days = days
	if soonest == "":
		parts.append("migrants from a Friendly village")
	else:
		var vname := str(sim.neighbors.def(soonest).get("name", soonest))
		parts.append(("%s migrant at dawn" % vname) if soonest_days == 0 else ("%s migrant in %d day%s" % [vname, soonest_days, "" if soonest_days == 1 else "s"]))
	var risk = sim.get("risk")
	if risk != null and "site_state" in risk and risk.site_state.size() > 1 and str(risk.site_state[1]) in ["open", "earned"]:
		parts.append("a survivor to rescue")
	else:
		parts.append("rescues from finds")
	return " · ".join(parts)
