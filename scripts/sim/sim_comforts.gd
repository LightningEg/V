extends RefCounted
## "Good life" (2026-12-22): Houses enjoy Bread and Clothes. While a House enjoys one, everybody who lives there
## works faster. Only ever a bonus: a House without comforts is as supplied as before, nobody works slower,
## leaves or stops growing. Shelters have none. Amounts, days and bonus: data/tiers.json house_comforts.
## The goods lie in the House's own store like its supplies, brought by Haulers or the hero.
## House state: "enjoys" {good: last day it lasts} (optional in saves).

static func table(content: Dictionary) -> Dictionary:
	return content["tiers"].get("house_comforts", {})

static func goods_for(content: Dictionary, building: Dictionary) -> Array:
	return table(content).keys() if building.get("kind", "") == "house" else []

## Two helpings at the most lie in a House.
static func cap(content: Dictionary, building: Dictionary, good: String) -> int:
	return int(table(content)[good]["amount"]) * 2 if goods_for(content, building).has(good) else 0

static func enjoys(housing, id: String, good: String) -> bool:
	return housing.houses.has(id) and int(housing.houses[id].get("enjoys", {}).get(good, -1)) >= housing.sim.clock.day_index()

static func enjoyed(housing, id: String) -> Array:
	return goods_for(housing.content, housing.building_of(id)).filter(func(good): return enjoys(housing, id, good))

## The extra work of one person from the comforts at home (0.1 = 10% faster).
static func bonus(housing, house_id: String) -> float:
	if house_id == "" or not housing.houses.has(house_id) or not housing.houses[house_id].has("enjoys"):
		return 0.0
	var total := 0.0
	var rows := table(housing.content)
	for good in housing.houses[house_id]["enjoys"]:
		if rows.has(good) and enjoys(housing, house_id, good):
			total += float(rows[good]["work"])
	return total

## Use one helping when the last one is over. Called at dawn and as soon as goods arrive.
static func serve(housing, id: String) -> void:
	var building: Dictionary = housing.building_of(id)
	var goods := goods_for(housing.content, building)
	if goods.is_empty() or housing.residents_of(id).is_empty():
		return
	var state: Dictionary = housing.state_of(id)
	for good in goods:
		var row: Dictionary = table(housing.content)[good]
		var amount := int(row["amount"])
		if enjoys(housing, id, good) or housing.supply_count(id, good) < amount:
			continue
		state["supplies"][good] = housing.supply_count(id, good) - amount
		state["consumed"][good] = int(state["consumed"].get(good, 0)) + amount
		if not state.has("enjoys"):
			state["enjoys"] = {}
		state["enjoys"][good] = housing.sim.clock.day_index() + int(row["days"]) - 1
		housing.sim.emit_event({"type": "house_cosy", "id": id, "good": good})

## Units a day all lived-in Houses would use.
static func use_per_day(housing, houses: Array, good: String) -> float:
	var rows := table(housing.content)
	if not rows.has(good):
		return 0.0
	var homes: int = houses.filter(func(id): return housing.building_of(id).get("kind", "") == "house").size()
	return float(homes) * float(rows[good]["amount"]) / float(rows[good]["days"])

## {people: living in a House that enjoys something, all: everybody alive, bonus: average extra work}.
static func summary(housing) -> Dictionary:
	var out := {"people": 0, "all": 0, "bonus": 0.0}
	for w in housing.sim.workers:
		if w.health_status == "dead":
			continue
		out["all"] += 1
		var extra := bonus(housing, w.house_id)
		out["people"] += 1 if extra > 0.0 else 0
		out["bonus"] += extra
	out["bonus"] = float(out["bonus"]) / float(maxi(1, int(out["all"])))
	return out

static func valid(content: Dictionary, record: Dictionary) -> bool:
	var data: Variant = record.get("enjoys", {})
	if not data is Dictionary:
		return false
	for good in data:
		if not good is String or not table(content).has(good) or not data[good] is int or int(data[good]) < 0 or int(data[good]) > 1000000000:
			return false
	return true

static func problem(content: Dictionary, goods: Dictionary) -> String:
	for good in table(content):
		var row: Variant = table(content)[good]
		if not goods.has(good) or not row is Dictionary or int(row.get("amount", 0)) < 1 or int(row.get("days", 0)) < 1 or float(row.get("work", 0.0)) <= 0.0 or float(row.get("work", 0.0)) > 0.5:
			return "tiers.house_comforts: bad %s" % good
	return ""
