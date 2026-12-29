extends RefCounted
## Houses, household supplies, tiers and wanderers (Phase 2 M3, GDD 4.3, 4.6, 5.7, 7.1).
## There is NO hunger: nobody eats individually and nobody works slower from missing
## supplies. A house keeps a small buffer of the goods it needs, filled by transporters (or
## the hero walking in). Once a day it uses one day of supplies, all or nothing. Missing
## supplies only stop growth: no promotion, no wanderer choosing that house, and its residents
## don't count toward the next settlement tier; nobody's tier ever drops (PD-19). Everything is deterministic and runs in simulated time only.
const Content = preload("res://scripts/core/content.gd")
## Stage 3, M5-02: newcomers from three sources under one daily limit.
const Growth = preload("res://scripts/sim/sim_growth.gd")
const Roles = preload("res://scripts/core/roles.gd")
const Comforts = preload("res://scripts/sim/sim_comforts.gd")
const NAMES: Array = ["Ada", "Bram", "Cleo", "Dov", "Edda", "Finn", "Gala", "Hux", "Ines", "Jory", "Kit", "Lena", "Milo", "Nell", "Oren", "Pia", "Quin", "Rhea", "Sol", "Tove", "Ugo", "Vera", "Wren", "Xan", "Yara", "Zed", "Alma", "Bo", "Cass", "Dara", "Eli", "Faye"]
const BUFFER_DAYS := 2
## Where wanderers appear: the end of the road (south), walking in to their home.
const ROAD_ENTRY := Growth.ROAD_ENTRY
## Weak: SimWorld owns this object, a strong reference back would leak both at exit.
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var content: Dictionary = {}
## house id -> {"supplies": {good: n}, "consumed": {good: n}, "missed_days": n}
var houses: Dictionary = {}
var settlement_tier := "survivors"
## Newcomers who walked in (wanderers and village migrants).
var wanderers_total := 0
## The last day anyone arrived, and how many arrived that day (M5-02: the shared daily limit).
var last_arrival_day := -1
var arrivals_on_day := 0
## Village id -> the day its last migrant arrived (M5-02).
var migrant_days: Dictionary = {}
var last_day := 0

func configure(world) -> void:
	_world_ref = weakref(world)
	content = world.config["content"]
	_effects = {}
	_lists = {}
	_tier_work = {}
	for tier in content["tiers"]["tiers"]:
		_tier_work[tier["id"]] = float(tier["work"])

## How much more a person of each tier gets done (tiers.json "work"): on top of what a Survivor does.
var _tier_work := {}

# --- houses ----------------------------------------------------------------
func is_house(building: Dictionary) -> bool:
	var spec: Dictionary = sim.settlement.spec(building["kind"])
	return not spec.is_empty() and spec["role"] == "house"

func house_id(building: Dictionary) -> String:
	return "%s_%d_%d" % [building["kind"], building["anchor"].x, building["anchor"].y]

## Every house by id, kept until the layout changes (asked for thousands of times a second).
var _index: Dictionary = {}
var _index_ids: Array = []
var _index_of: Array = []
var _index_key := Vector2i(-1, -1)

func _indexed() -> Dictionary:
	var town = sim.settlement
	var key := Vector2i(town.revision, town.buildings.size())
	if key != _index_key or not is_same(_index_of, town.buildings):
		_index_key = key
		_index_of = town.buildings
		_index = {}
		for building in town.buildings:
			if is_house(building):
				_index[house_id(building)] = building
		_index_ids = _index.keys()
		_index_ids.sort()
	return _index

func house_ids() -> Array:
	_indexed()
	return _index_ids

func building_of(id: String) -> Dictionary:
	return _indexed().get(id, {})

func level_of(building: Dictionary) -> int:
	return int(building.get("level", 1))

func beds_of(building: Dictionary) -> int:
	var beds := int(sim.settlement.level_spec(building["kind"], level_of(building)).get("beds", 0))
	return beds + int(sim.skills.power("w_beds")) + sim.land.more_beds() if beds > 0 else 0

func total_beds() -> int:
	var total := 0
	for building in sim.settlement.buildings:
		if is_house(building):
			total += beds_of(building)
	return total

## Total population allowed: every bed plus two sleeping at HQ (GDD 4.6).
func population_cap() -> int:
	return total_beds() + 2

## The key of this house's daily supply list in tiers.json.
func supply_key(building: Dictionary) -> String:
	return "shelter" if building["kind"] == "shelter" else "house_%d" % level_of(building)

## Winter heating (GDD 8.4): +1 fuel per house per day as a household supply.
func heating_today() -> bool:
	return sim.clock.cold() >= 2

## Heating is stocked from the day before winter so the first cold day starts supplied.
func heating_soon() -> bool:
	return sim.clock.cold() > 0

func heating_need() -> Dictionary:
	var table: Dictionary = content["tiers"]["house_daily_supplies"]["winter_heating"]
	var need := {}
	for good in table:
		need[good] = int(table[good])
	return need

## What this house uses today.
func daily_need(building: Dictionary) -> Dictionary:
	return lists(building)["need"]

func _daily_need(building: Dictionary) -> Dictionary:
	var table: Dictionary = content["tiers"]["house_daily_supplies"].get(supply_key(building), {})
	var need := {}
	for good in table:
		need[good] = int(table[good])
	if heating_today():
		var heat := heating_need()
		for good in heat:
			need[good] = int(need.get(good, 0)) + int(heat[good])
	return need

## What Houses of one kind and level take, kept: the job board asks for every House and good in every step. It follows
## from the data, the heating (today, tomorrow) and the skill that adds beds. The lists are read-only.
var _lists := {}
var _lists_beds := 0
func lists(building: Dictionary) -> Dictionary:
	var beds := int(sim.skills.power("w_beds"))
	if beds != _lists_beds:
		_lists_beds = beds
		_lists.clear()
	var kind: String = building["kind"]
	if not _lists.has(kind):
		_lists[kind] = {}
	var of_kind: Dictionary = _lists[kind]
	var key: int = level_of(building) * 4 + sim.clock.cold()
	if of_kind.has(key):
		return of_kind[key]
	var out := {"wanted": _wanted_goods(building), "takes": _takes(building), "cap": {}, "comforts": Comforts.use_per_day(self, building), "need": _daily_need(building)}
	for good in out["takes"]:
		out["cap"][good] = _buffer_cap(building, good)
	for part in out.values():
		part.make_read_only()
	of_kind[key] = out
	return out

## What it takes from anybody who brings it: its supplies and what the people there enjoy.
func takes(building: Dictionary) -> Array:
	return lists(building)["takes"]

func _takes(building: Dictionary) -> Array:
	var goods := _wanted_goods(building)
	for good in Comforts.goods_for(content, building):
		if not goods.has(good):
			goods.append(good)
	return goods

## What transporters should bring: today's goods plus next-day heating.
func wanted_goods(building: Dictionary) -> Array:
	return lists(building)["wanted"]

func _wanted_goods(building: Dictionary) -> Array:
	var goods: Array = _daily_need(building).keys()
	if heating_soon():
		for good in heating_need():
			if not goods.has(good):
				goods.append(good)
	return goods

func buffer_cap(building: Dictionary, good: String) -> int:
	var caps: Dictionary = lists(building)["cap"]
	return caps[good] if caps.has(good) else _buffer_cap(building, good)

func _buffer_cap(building: Dictionary, good: String) -> int:
	var per_day := 0
	var table: Dictionary = content["tiers"]["house_daily_supplies"].get(supply_key(building), {})
	per_day += int(table.get(good, 0))
	if heating_soon():
		per_day += int(heating_need().get(good, 0))
	return per_day * BUFFER_DAYS + Comforts.cap(self, building, good)

## The tier a house grants its residents (shelter: Survivors, house L1..L3: Settlers..Pioneers).
func house_tier(building: Dictionary) -> String:
	if building["kind"] == "shelter":
		return "survivors"
	return Content.TIER_IDS[mini(level_of(building), 3)]

func state_of(id: String) -> Dictionary:
	if not houses.has(id):
		houses[id] = {"supplies": {}, "consumed": {}, "missed_days": 0}
	return houses[id]

func supply_count(id: String, good: String) -> int:
	return int(state_of(id)["supplies"].get(good, 0))

## Supplied: the buffer holds a full day of every needed good (an empty house is trivially fine).
func supplied(id: String) -> bool:
	var building := building_of(id)
	if building.is_empty():
		return false
	var need := daily_need(building)
	for good in need:
		if supply_count(id, good) < int(need[good]):
			return false
	return true

## THE HOMES ASK TOGETHER (owner, 2026-12-27: "Can we aggregate and calculate once. So 2 homes need x, not every home
## calculating"). All homes are looked at once in a step of the simulation; when goods come into one, only that one is
## looked at again (`_moved`).
##   room: home -> good -> units that still fit      all: good -> the same of all homes together
##   asks: home -> goods it wants brought now (less than half full, or a part of a day over)
##   fed: home -> holds all it needs for a day       hungry: how many do not
## Half a buffer is one full day. A part of a day on top (3 water at 2 a day) would leave the house short tomorrow morning, so
## that is topped up as well. A home nobody lives in takes its supplies, but nothing to enjoy.
func table() -> Dictionary:
	var kept: Variant = sim.job_board._memo
	if kept != null and kept.has("table") and kept["table"]["of"] == sim.settlement.revision:
		return kept["table"]
	var out := {"of": sim.settlement.revision, "room": {}, "all": {}, "asks": {}, "fed": {}, "hungry": 0, "lived_in": sim.job_board._lived_in()}
	for id in house_ids():
		_look(out, id)
	if kept != null:
		kept["table"] = out
	return out

func _look(out: Dictionary, id: String) -> void:
	var row := lists(building_of(id))
	var has: Dictionary = state_of(id)["supplies"]
	var part := float(sim.config["jobs"]["request_fraction"])
	var room := {}
	var asks: Array = []
	for good in row["takes" if out["lived_in"].has(id) else "wanted"]:
		var most: int = row["cap"][good]
		var holds := int(has.get(good, 0))
		room[good] = maxi(0, most - holds)
		out["all"][good] = int(out["all"].get(good, 0)) + room[good]
		if room[good] > 0 and (float(holds) < float(most) * part + 0.001 or holds % maxi(1, most / BUFFER_DAYS) != 0):
			asks.append(good)
	var fed := true
	for good in row["need"]:
		fed = fed and int(has.get(good, 0)) >= int(row["need"][good])
	if sim.inventory.available(FISH) > 0:
		var meals := _meals(room)
		if meals > 0:
			room[FISH] = meals
			out["all"][FISH] = int(out["all"].get(FISH, 0)) + meals
	out["room"][id] = room
	out["fed"][id] = fed
	out["hungry"] += 0 if fed else 1
	out["asks"][id] = asks

## SALTED FISH (owner, 2026-12-28: "One feeds as many people as three breads"). A home takes it in place of food and bread:
## one fish fills three places of either, food first. Nothing else changes for the home, so it is not in its store or save.
const FISH := "salted_fish"
const FISH_FILLS := ["food", "bread"]
const FISH_WORTH := 3
static func _meals(room: Dictionary) -> int:
	var places := 0
	for good in FISH_FILLS:
		places += int(room.get(good, 0))
	return ceili(float(places) / FISH_WORTH)

func _eat_fish(id: String, building: Dictionary, many: int) -> void:
	var left := many * FISH_WORTH
	var supplies: Dictionary = state_of(id)["supplies"]
	for good in FISH_FILLS:
		var part := mini(left, maxi(0, buffer_cap(building, good) - supply_count(id, good)))
		if part > 0:
			supplies[good] = supply_count(id, good) + part
			left -= part
	if left > 0: # the rest of the last one
		supplies["food"] = supply_count(id, "food") + left

## What this home needs for a day comes out of the store at once (a town that wakes up, sim_far_town.gd).
func stock_up(id: String) -> void:
	var need := daily_need(building_of(id))
	for good in need:
		var short := mini(int(need[good]) - supply_count(id, good), sim.inventory.available(good))
		if short > 0 and sim.inventory.transact({good: short}, {}):
			state_of(id)["supplies"][good] = supply_count(id, good) + short
	_moved(id)

## Goods came into this home or left it.
func _moved(id: String) -> void:
	var kept: Variant = sim.job_board._memo
	if kept == null: # not in a step: what was counted before no longer holds
		sim.job_board.forget()
		return
	if not kept.has("table"):
		return
	var out: Dictionary = kept["table"]
	if out["of"] != sim.settlement.revision or not out["room"].has(id):
		kept.erase("table")
		return
	for good in out["room"][id]:
		out["all"][good] -= out["room"][id][good]
	out["hungry"] -= 0 if out["fed"][id] else 1
	_look(out, id)

## Owner decision "Houses first": some built house is not supplied, so it waits on goods (the claim is not
## saved for until none does). Derived.
func houses_waiting() -> bool:
	if sim.job_board._memo != null:
		return int(table()["hungry"]) > 0
	for id in house_ids():
		if not supplied(id):
			return true
	return false

func room_for(id: String, good: String) -> int:
	var building := building_of(id)
	if building.is_empty():
		return 0
	if good == FISH:
		var room := {}
		for part in FISH_FILLS:
			room[part] = maxi(0, buffer_cap(building, part) - supply_count(id, part))
		return _meals(room)
	return maxi(0, buffer_cap(building, good) - supply_count(id, good))

## A transporter or the hero hands goods over; returns how many fit.
func accept(id: String, good: String, amount: int) -> int:
	var moved := mini(maxi(amount, 0), room_for(id, good))
	if moved > 0:
		var was_supplied := supplied(id)
		var state := state_of(id)
		if good == FISH:
			_eat_fish(id, building_of(id), moved)
		else:
			state["supplies"][good] = supply_count(id, good) + moved
		Comforts.serve(self, id)
		_moved(id)
		if not was_supplied and supplied(id) and building_of(id).get("kind", "") == "house":
			# "Founders move in": a house that just became supplied takes shelter residents into its free
			# beds at once, and they count toward the tier (refresh: beds, tier, promotions).
			refresh()
	return moved

func supply_total(id: String) -> int:
	var total := 0
	for good in state_of(id)["supplies"]:
		total += int(state_of(id)["supplies"][good])
	return total

## Hand the stored supplies back to storage before the house goes away (atomic).
func release(id: String) -> bool:
	var state := state_of(id)
	var goods := {}
	for good in state["supplies"]:
		if int(state["supplies"][good]) > 0:
			goods[good] = int(state["supplies"][good])
	if not goods.is_empty() and not sim.inventory.transact({}, goods):
		return false
	state["supplies"] = {}
	_moved(id)
	return true

func forget(id: String) -> void:
	houses.erase(id)

# --- residents and beds -----------------------------------------------------
func residents_of(id: String) -> Array:
	var out: Array = []
	for worker in sim.workers:
		if worker.house_id == id and worker.health_status != "dead":
			out.append(worker.recruit_id)
	return out

func free_beds(id: String) -> int:
	var building := building_of(id)
	return maxi(0, beds_of(building) - residents_of(id).size()) if not building.is_empty() else 0

## Keep existing residents where they are; everyone without a bed takes the first free one
## (lowest house id, lowest worker id). People without a bed sleep at HQ.
func assign_beds() -> void:
	var valid := {}
	for id in house_ids():
		valid[id] = true
		state_of(id)
	for id in houses.keys():
		if not valid.has(id):
			houses.erase(id)
	var counts := {}
	for worker in sim.workers:
		if worker.house_id != "" and (not valid.has(worker.house_id) or counts.get(worker.house_id, 0) >= beds_of(building_of(worker.house_id))):
			worker.house_id = ""
		if worker.house_id != "":
			counts[worker.house_id] = int(counts.get(worker.house_id, 0)) + 1
	_move_in(counts)
	for worker in sim.workers:
		if worker.house_id != "" or worker.health_status == "dead":
			continue
		for id in house_ids():
			if int(counts.get(id, 0)) < beds_of(building_of(id)):
				worker.house_id = id
				counts[id] = int(counts.get(id, 0)) + 1
				break

## Owner decision "Founders move in" (Stage 1 finish C): anyone living in a shelter (the founders first of
## all) moves into a free bed of a supplied house, lowest house id and lowest worker id first, so they count
## toward the settlement tier. Only free beds are taken (capacities stay finite); the shelter bed left behind
## can take a newcomer. Nobody moves out of a house. `counts`: house id -> residents (kept up to date).
func _move_in(counts: Dictionary) -> void:
	var open: Array = []
	for id in house_ids():
		var building := building_of(id)
		if building["kind"] == "house" and supplied(id) and int(counts.get(id, 0)) < beds_of(building):
			open.append(id)
	if open.is_empty():
		return
	for worker in sim.workers:
		if worker.house_id == "" or worker.health_status == "dead" or building_of(worker.house_id).get("kind", "") != "shelter":
			continue
		for id in open:
			if int(counts.get(id, 0)) < beds_of(building_of(id)):
				counts[worker.house_id] = int(counts.get(worker.house_id, 0)) - 1
				worker.house_id = id
				counts[id] = int(counts.get(id, 0)) + 1
				break

# --- tiers ------------------------------------------------------------------
func tier_rank(id: String) -> int:
	return Content.tier_rank(id)

## People living in supplied houses of at least this level.
func housed_count(min_level: int) -> int:
	var total := 0
	var known := {}
	for worker in sim.workers:
		var id: String = worker.house_id
		if id == "" or worker.health_status == "dead":
			continue
		if not known.has(id):
			var building := building_of(id)
			known[id] = not building.is_empty() and building["kind"] == "house" and level_of(building) >= min_level and supplied(id)
		if known[id]:
			total += 1
	return total

func has_supplied_house(min_level: int) -> bool:
	for id in house_ids():
		var building := building_of(id)
		if building["kind"] == "house" and level_of(building) >= min_level and supplied(id):
			return true
	return false

## A supplied House of this level whose people enjoy that good now.
func has_fine_house(min_level: int, good: String) -> bool:
	return house_ids().any(func(id): return building_of(id)["kind"] == "house" and level_of(building_of(id)) >= min_level and supplied(id) and Comforts.enjoys(self, id, good))

## The way to the next tier, for the People page: {now, next ("" = the last), name, needs [{icon, text, done}], gives}.
func next_tier() -> Dictionary:
	var at := tier_rank(settlement_tier)
	var list: Array = content["tiers"]["tiers"]
	var out := {"now": settlement_tier, "next": "", "name": str(list[at]["name"]), "needs": [], "gives": []}
	if at + 1 >= list.size():
		return out
	var need: Dictionary = list[at + 1]["reached_when"]
	out["next"] = str(list[at + 1]["id"])
	out["name"] = str(list[at + 1]["name"])
	out["gives"] = list[at + 1]["gives"]
	var level := int(need["house_level"])
	var least: int = [1, 1, 2][at]
	var many := int(need[["people_in_supplied_houses", "settlers", "engineers"][at]])
	var here := housed_count(least)
	out["needs"].append({"icon": "people", "text": "%d/%d people in supplied Houses%s" % [mini(here, many), many, "" if least == 1 else " of level %d" % least], "done": here >= many})
	if level > 1:
		out["needs"].append({"icon": "house", "text": "One supplied House of level %d" % level, "done": has_supplied_house(level)})
	if need.has("enjoys"):
		out["needs"].append({"good": str(need["enjoys"]), "text": "%s in that House" % str(need["enjoys"]).capitalize(), "done": has_fine_house(level, str(need["enjoys"]))})
	if need.has("blueprint") and not sim.settlement.blueprints.has(str(need["blueprint"])):
		out["needs"].append({"icon": "cog", "text": "Plans for a %s" % str(need["blueprint"]).capitalize(), "done": false})
	return out

## Settlement milestones (GDD 7.1). A reached tier is kept.
func update_settlement_tier() -> void:
	var reached := tier_rank(settlement_tier)
	var rules: Dictionary = {}
	for tier in content["tiers"]["tiers"]:
		rules[tier["id"]] = tier
	if reached < 1:
		var need: Dictionary = rules["settlers"]["reached_when"]
		if housed_count(int(need["house_level"])) >= int(need["people_in_supplied_houses"]):
			reached = 1
	if reached == 1:
		var need2: Dictionary = rules["engineers"]["reached_when"]
		if housed_count(1) >= int(need2["settlers"]) and sim.settlement.blueprints.has(str(need2["blueprint"])) and has_supplied_house(int(need2["house_level"])):
			reached = 2
	if reached == 2:
		var need3: Dictionary = rules["pioneers"]["reached_when"]
		if housed_count(2) >= int(need3["engineers"]) and has_fine_house(int(need3["house_level"]), str(need3["enjoys"])):
			reached = 3
	var new_tier: String = Content.TIER_IDS[reached]
	if new_tier != settlement_tier:
		settlement_tier = new_tier
		sim.emit_event({"type": "tier_reached", "tier": new_tier})
		apply_hq_storage()
	sim.settlement.tier = settlement_tier

## Promote residents of supplied houses (never above the settlement tier). PD-19 (owner
## decision 2026-12-08): a person's tier is their earned tier and never drops. A house missing
## a supply only stops growth there: no promotion, no wanderer choosing it, and its residents
## don't count toward the next settlement tier (housed_count uses supplied houses).
func update_people() -> void:
	var cap := tier_rank(settlement_tier)
	var grants := {} # the tier each house gives now, -1 for one that lacks something
	for worker in sim.workers:
		if worker.house_id != "":
			var id: String = worker.house_id
			if not grants.has(id):
				var building := building_of(id)
				grants[id] = mini(tier_rank(house_tier(building)), cap) if not building.is_empty() and supplied(id) else -1
			var granted: int = grants[id]
			if granted >= 0:
				if granted > tier_rank(worker.earned_tier):
					worker.earned_tier = Content.TIER_IDS[granted]
					sim.emit_event({"type": "promoted", "id": worker.recruit_id, "tier": worker.earned_tier})
		worker.tier = worker.earned_tier

func refresh() -> void:
	assign_beds()
	update_settlement_tier()
	update_people()

# --- the daily cycle ----------------------------------------------------------
## M4-10: tools and medicine are used every 2nd day (data: tiers.house_supply_every_days); the house
## must still hold them, so it is "supplied" on the days between.
func _due(good: String, day: int) -> bool:
	var every := int(content["tiers"].get("house_supply_every_days", {}).get(good, 1))
	return every <= 1 or day % every == 0

## Called once at every day boundary.
func on_day(day: int) -> void:
	last_day = day
	assign_beds()
	for id in house_ids():
		var building := building_of(id)
		if residents_of(id).is_empty():
			continue
		var state := state_of(id)
		if supplied(id):
			var need := daily_need(building)
			for good in need:
				if not _due(good, day):
					continue
				state["supplies"][good] = supply_count(id, good) - int(need[good])
				state["consumed"][good] = int(state["consumed"].get(good, 0)) + int(need[good])
			sim.emit_event({"type": "house_used_supplies", "id": id})
		else:
			state["missed_days"] = int(state["missed_days"]) + 1
		Comforts.serve(self, id)
		_moved(id)
	update_settlement_tier()
	update_people()
	Growth.on_dawn(sim, day)

## One wanderer, within the day's shared limit (M5-02): needs a free bed in a supplied house and food
## above the reserve. They walk in along the road (GDD 4.6). Dawn arrivals go through Growth.on_dawn.
func try_wanderer(day: int) -> bool:
	return Growth.arrive(sim, day, "wanderer")

# --- identity -----------------------------------------------------------------
func trait_ids_from(content_data: Dictionary) -> Array:
	var ids: Array = []
	for t in content_data["roles"]["traits"]:
		ids.append(str(t["id"]))
	return ids

func trait_ids() -> Array:
	var ids: Array = []
	for t in content["roles"]["traits"]:
		ids.append(str(t["id"]))
	return ids

## Trait id -> its effects (asked for several times a person and step).
var _effects: Dictionary = {}

func trait_effect(worker, key: String) -> float:
	if _effects.is_empty():
		for t in content["roles"]["traits"]:
			_effects[t["id"]] = t["effect"]
	return float(_effects.get(worker.survivor_trait, {}).get(key, 0.0))

## Name for everyone; one trait for every survivor who arrives later. The three founders
## start without a trait so the opening economy and its tests stay exactly as tuned
## (owner question: give founders traits too?). Deterministic from the world seed and slot.
func give_identity(worker, with_trait: bool = true) -> void:
	var ids := trait_ids()
	var salt: int = int(sim.seed_value) * 31 + worker.recruit_id * 17 + wanderers_total * 7
	worker.person_name = str(NAMES[absi(salt) % NAMES.size()])
	worker.survivor_trait = ids[absi(salt / 7) % ids.size()] if with_trait and worker.recruit_id >= int(sim.config["workers"]["initial"]) else ""
	apply_traits(worker)

## What a person carries: the pack, a strong back, and a skill for the job (Strong crew).
func load_of(worker) -> int:
	var total: int = worker.pack + int(trait_effect(worker, "carry"))
	if sim.skills.has("g_crew") and Roles.job_of(worker.requested_role) == "gatherer":
		total += int(sim.skills.power("g_crew", 1))
	if sim.skills.has("w_haul") and Roles.job_of(worker.requested_role) == "hauler":
		total += int(sim.skills.power("w_haul"))
	if hauls(worker):
		total += int(sim.config["workers"]["hauler"]["carry"])
	if sim.out.lives_out(worker) and Roles.job_of(worker.requested_role) == "gatherer":
		total *= sim.out.LOADS # whoever lives on a land brings one big load
	elif worker.camp_id != "" and sim.skills.has("x_twice"):
		total *= 2
	return total

## A Hauler in a run carries more and walks faster than others (owner, 2026-12-29: "In the end game a lot of stations
## stay waiting for materials / I think haulers might need a bump"; data: workers.hauler). Not in the practice land.
func hauls(worker) -> bool:
	return Roles.job_of(worker.requested_role) == "hauler" and sim.settlement.land.number != 0

## Strong: +4 carry; Quick: +10% speed (static, applied here).
func apply_traits(worker) -> void:
	worker.cap = load_of(worker)
	worker.speed = float(sim.config["workers"]["speed"]) * (1.0 + trait_effect(worker, "speed")) * (1.0 + sim.skills.power("w_roads"))

## Specialist rule: after N actions in a role a person is better at it (+10%).
func specialist(worker, role: String) -> bool:
	return int(worker.actions.get(role, 0)) >= int(content["roles"]["specialist"]["actions"])

## Multiplier for work in a role category ("gather", "operate", "build", "transport"):
## tier, trait effect, specialist bonus, (farm/herb garden) green thumb, a good home and the steps of land (sim_land.steps_work), all additive on 1.0.
func work_bonus(worker, role: String, station_kind: String = "") -> float:
	var bonus: float = _tier_work.get(worker.earned_tier, 0.0)
	if role == "build" or role == "operate":
		bonus += trait_effect(worker, role)
	if role == "operate" and station_kind in ["farm", "herb_garden"]:
		bonus += trait_effect(worker, "farm")
	if specialist(worker, role):
		bonus += float(content["roles"]["specialist"]["bonus"])
	return 1.0 + bonus + treats(worker) + sim.land.steps_work()

## What a good home adds to anybody's work.
func treats(worker) -> float:
	return Comforts.bonus(self, worker.house_id)

## Walking speed: Quick (applied in apply_traits) times the transport specialist bonus.
func speed_for(worker) -> float:
	var base: float = float(sim.config["workers"]["speed"]) * (1.0 + trait_effect(worker, "speed")) * (1.0 + sim.skills.power("w_roads")) * (1.0 + sim.spoils.power("strides"))
	if worker.job.get("type") == "transport" and specialist(worker, "transport"):
		base *= 1.0 + float(content["roles"]["specialist"]["bonus"])
	if worker.job.get("type") == "transport" and hauls(worker):
		base *= float(sim.config["workers"]["hauler"]["speed"])
	if worker.requested_role == "trader":
		base *= sim.trips.wagon_speed() * (2.0 if sim.skills.has("x_ride") else 1.0)
	elif worker.cargo == 0 and worker.job.get("type") == "transport" and sim.skills.has("x_run") and Roles.job_of(worker.requested_role) == "hauler":
		base *= 1.5
	return base

func count_action(worker, role: String) -> void:
	worker.actions[role] = int(worker.actions.get(role, 0)) + 1

# --- save ------------------------------------------------------------------
## Fresh data for a save that predates housing (every house starts with empty buffers).
## HQ storage for a settlement tier (Phase 3, economy fix E6): the base capacity plus the
## bonus of every tier reached (balance.json economy.hq_tier_bonus). Never shrinks.
static func hq_capacity(cfg: Dictionary, tier: String, store_factor: float = 1.0) -> int:
	var economy: Dictionary = cfg["economy"]
	var capacity := int(economy["storage_capacity"])
	var bonus: Dictionary = economy.get("hq_tier_bonus", {})
	for id in Content.TIER_IDS.slice(1, Content.TIER_IDS.find(tier) + 1):
		capacity += int(bonus.get(id, 0))
	return floori(float(capacity) * store_factor + 0.0001)

func apply_hq_storage() -> void:
	var ledger = sim.inventory
	var wanted := hq_capacity(sim.config, settlement_tier, sim.settlement.store_factor)
	if wanted > ledger.holder_capacity(ledger.HQ_ID):
		ledger.set_holder_capacity(ledger.HQ_ID, wanted)

static func default_data(town) -> Dictionary:
	var houses := {}
	for b in town.buildings:
		var spec: Dictionary = town.spec(b["kind"])
		if not spec.is_empty() and spec["role"] == "house":
			houses["%s_%d_%d" % [b["kind"], b["anchor"].x, b["anchor"].y]] = {"supplies": {}, "consumed": {}, "missed_days": 0}
	return {"houses": houses, "tier": "survivors", "wanderers": 0, "last_arrival": -1, "last_day": 0, "arrivals": 0, "migrants": {}}

## M5-02 counters (save v33): arrivals on the last arrival day (0..8) and village -> last migrant day.
static func valid_growth(data: Dictionary) -> bool:
	if not data.get("arrivals") is int or int(data["arrivals"]) < 0 or int(data["arrivals"]) > 8:
		return false
	if not data.get("migrants") is Dictionary:
		return false
	for id in data["migrants"]:
		if not id is String or not data["migrants"][id] is int or int(data["migrants"][id]) < 0 or int(data["migrants"][id]) > 1000000000:
			return false
	return true

## Structural check of saved housing data against the restored layout (before any world is touched).
static func valid_data(data: Variant, town, content: Dictionary) -> bool:
	if not data is Dictionary or not data.get("houses") is Dictionary or not data.get("tier") in Content.TIER_IDS:
		return false
	for key in ["wanderers", "last_arrival", "last_day"]:
		if not data.get(key) is int or int(data[key]) < -1 or int(data[key]) > 1000000000:
			return false
	if not valid_growth(data):
		return false
	var expected: Dictionary = default_data(town)["houses"]
	if data["houses"].size() != expected.size():
		return false
	for id in data["houses"]:
		var record: Variant = data["houses"][id]
		if not expected.has(id) or not record is Dictionary or not record.get("supplies") is Dictionary or not record.get("consumed") is Dictionary or not record.get("missed_days") is int or int(record["missed_days"]) < 0 or not Comforts.valid(record):
			return false
		for good in record["supplies"]:
			if not record["supplies"][good] is int or int(record["supplies"][good]) < 0 or int(record["supplies"][good]) > 1000:
				return false
		for good in record["consumed"]:
			if not record["consumed"][good] is int or int(record["consumed"][good]) < 0:
				return false
	return true

func snapshot() -> Dictionary:
	return {"houses": houses.duplicate(true), "tier": settlement_tier, "wanderers": wanderers_total, "last_arrival": last_arrival_day, "last_day": last_day, "arrivals": arrivals_on_day, "migrants": migrant_days.duplicate()}

func restore(data: Dictionary) -> bool:
	if not data.get("houses") is Dictionary or not data.get("tier") in Content.TIER_IDS:
		return false
	for key in ["wanderers", "last_arrival", "last_day"]:
		if not data.get(key) is int or int(data[key]) < -1 or int(data[key]) > 1000000000:
			return false
	if not valid_growth(data):
		return false
	var valid := {}
	for id in house_ids():
		valid[id] = true
	if data["houses"].size() != valid.size():
		return false
	var restored := {}
	for id in data["houses"]:
		var record: Variant = data["houses"][id]
		if not valid.has(id) or not record is Dictionary or not record.get("supplies") is Dictionary or not record.get("consumed") is Dictionary or not record.get("missed_days") is int or int(record["missed_days"]) < 0 or not Comforts.valid(record):
			return false
		# Not against today's room: in spring a House still has winter fuel, and beds from a skill come later. A refusal
		# here kept the homes of before, or empty ones (2026-12-24). The same bound as `valid_data`.
		for good in record["supplies"]:
			if not record["supplies"][good] is int or int(record["supplies"][good]) < 0 or int(record["supplies"][good]) > 1000:
				return false
		for good in record["consumed"]:
			if not record["consumed"][good] is int or int(record["consumed"][good]) < 0:
				return false
		restored[id] = record.duplicate(true)
	houses = restored
	settlement_tier = str(data["tier"])
	apply_hq_storage()
	wanderers_total = int(data["wanderers"])
	last_arrival_day = int(data["last_arrival"])
	arrivals_on_day = int(data["arrivals"])
	migrant_days = data["migrants"].duplicate()
	last_day = int(data["last_day"])
	sim.settlement.tier = settlement_tier
	return true
