extends RefCounted
## Homes that long for more (owner, 2026-12-23: "once I hit the luxury items, there is nothing much to do"). Houses
## enjoy goods, a finer House more of them. While it enjoys one, everybody who lives there gathers, works machines and
## builds faster. Only ever a bonus: a House without them is as supplied as before, nobody works slower, leaves or
## stops growing. Shelters enjoy nothing. From which level, how much, how long and what it brings: data/tiers.json
## house_comforts; the amounts are for four people and grow with the beds.
## The goods lie in the House's own store like its supplies, brought by Haulers or the hero.
## House state: "enjoys" {good: last day it lasts} (optional in saves).
const PEOPLE := 4.0
const HELPINGS := 2

static func table(content: Dictionary) -> Dictionary:
	return content["tiers"].get("house_comforts", {})

## What a House of this level can enjoy, in the order the levels bring it.
static func goods_at(content: Dictionary, kind: String, level: int) -> Array:
	var rows := table(content)
	return rows.keys().filter(func(good): return level >= int(rows[good]["level"])) if kind == "house" else []

static func goods_for(content: Dictionary, building: Dictionary) -> Array:
	return goods_at(content, str(building.get("kind", "")), int(building.get("level", 1)))

## Units of one helping for everybody in this House.
static func amount(housing, building: Dictionary, good: String) -> int:
	return maxi(1, roundi(float(table(housing.content)[good]["amount"]) * float(housing.beds_of(building)) / PEOPLE))

## The room for it on top of the supplies.
static func cap(housing, building: Dictionary, good: String) -> int:
	return amount(housing, building, good) * HELPINGS if goods_for(housing.content, building).has(good) else 0

static func enjoys(housing, id: String, good: String) -> bool:
	return housing.houses.has(id) and int(housing.houses[id].get("enjoys", {}).get(good, -1)) >= housing.sim.clock.day_index()

## The extra work of one person from the goods at home (0.1 = 10% faster).
static func bonus(housing, house_id: String) -> float:
	if house_id == "" or not housing.houses.has(house_id) or not housing.houses[house_id].has("enjoys"):
		return 0.0
	var total := 0.0
	var rows := table(housing.content)
	for good in housing.houses[house_id]["enjoys"]:
		if rows.has(good) and enjoys(housing, house_id, good):
			total += float(rows[good]["work"])
	return total

## Use one helping when the last one is over. Called at dawn and as soon as goods arrive. What the House needs for
## the day is never touched (Medicine is both).
static func serve(housing, id: String) -> void:
	var building: Dictionary = housing.building_of(id)
	var goods := goods_for(housing.content, building)
	if goods.is_empty() or housing.residents_of(id).is_empty():
		return
	var state: Dictionary = housing.state_of(id)
	var need: Dictionary = housing.daily_need(building)
	for good in goods:
		var units := amount(housing, building, good)
		if enjoys(housing, id, good) or housing.supply_count(id, good) - int(need.get(good, 0)) < units:
			continue
		state["supplies"][good] = housing.supply_count(id, good) - units
		state["consumed"][good] = int(state["consumed"].get(good, 0)) + units
		if not state.has("enjoys"):
			state["enjoys"] = {}
		state["enjoys"][good] = housing.sim.clock.day_index() + int(table(housing.content)[good]["days"]) - 1

## What this House would use a day, by good.
static func use_per_day(housing, building: Dictionary) -> Dictionary:
	var out := {}
	for good in goods_for(housing.content, building):
		out[good] = float(amount(housing, building, good)) / float(table(housing.content)[good]["days"])
	return out

static func valid(record: Dictionary) -> bool:
	var data: Variant = record.get("enjoys", {})
	if not data is Dictionary or data.size() > 64:
		return false
	for good in data: # one that is no longer enjoyed is harmless
		if not good is String or not data[good] is int or int(data[good]) < 0 or int(data[good]) > 1000000000:
			return false
	return true

static func problem(content: Dictionary, goods: Dictionary) -> String:
	var all := 0.0
	for good in table(content):
		var row: Variant = table(content)[good]
		if not goods.has(good) or not goods[good]["ledger"] or not row is Dictionary or int(row.get("level", 0)) < 1 or int(row.get("amount", 0)) < 1 or int(row.get("days", 0)) < 1 or float(row.get("work", 0.0)) <= 0.0:
			return "tiers.house_comforts: bad %s" % good
		all += float(row["work"])
	return "tiers.house_comforts: at most 60% more work together" if all > 0.6 else ""
