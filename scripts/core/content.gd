extends RefCounted
## Owner decision 2026-12-09 (M0-05): station cycles come from the economy model (up to 64 s); 90 s is the ceiling.
const MAX_RECIPE_SECONDS := 90.0
const MAX_LEVELS := 8
## A recipe that runs alone says what it is worth up to this level; further levels are a "speed" of the building.
const ALONE_LEVELS := 5
## The most Makers a machine that runs alone can be worth.
const MAX_ALONE := 20.0
## Data-driven content: goods, recipes, buildings, tiers, roles/traits and neighbors live in
## data/*.json and are validated at load. Invalid data fails loudly (push_error + empty result).
const DIR := "res://data/"
const FILES := ["goods", "recipes", "buildings", "tiers", "roles", "neighbors", "nests", "trade", "army", "frontier", "skills", "trips", "combat", "land", "squads", "masters", "warden", "cities", "steps"]
## V2 (owner brainstorm 2026-12): barracks hold trained fighters (bunks), the armoury repairs their gear.
const BUILDING_ROLES := ["holder", "post", "station", "house", "camp", "node", "lamp", "path", "market", "barracks", "armoury", "defence"]
const TIER_IDS := ["survivors", "settlers", "engineers", "pioneers"]
const SPECIAL_PREFIXES := ["blueprint", "survivor", "backpack"]

static func load_all(dir: String = DIR) -> Dictionary:
	var content := {}
	for name in FILES:
		var data: Variant = _read(dir + name + ".json")
		if not data is Dictionary:
			push_error("Missing or invalid content file: %s%s.json" % [dir, name])
			return {}
		content[name] = data
	var problem := validate(content)
	if not problem.is_empty():
		push_error("Content invalid: " + problem)
		return {}
	return content

static func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	return parser.data

static func _is_int(value: Variant) -> bool:
	return (value is int) or (value is float and fmod(value, 1.0) == 0.0)

static func _pos_int(value: Variant) -> bool:
	return _is_int(value) and int(value) > 0

static func good_ids(content: Dictionary) -> Array:
	var ids: Array = []
	for good in content["goods"]["goods"]:
		ids.append(good["id"])
	return ids

static func recipe(content: Dictionary, id: String) -> Dictionary:
	for r in content["recipes"]["recipes"]:
		if r["id"] == id:
			return r
	return {}

## Position of a tier id (survivors 0 .. pioneers 3); -1 for unknown.
static func tier_rank(id: String) -> int:
	return TIER_IDS.find(id)

static func building(content: Dictionary, id: String) -> Dictionary:
	var list: Array = content["buildings"]["buildings"]
	if not is_same(list, _list) or _by_id.size() != list.size():
		_list = list
		_by_id = {}
		for b in list:
			_by_id[b["id"]] = b
	return _by_id.get(id, {})

## The building list by id (looked up for every building, many times a step).
static var _list: Array = []
static var _by_id: Dictionary = {}

## Returns "" when everything is consistent, otherwise the first problem found.
static func validate(content: Dictionary) -> String:
	for name in FILES:
		if not content.get(name) is Dictionary or content[name].get("schema") != 1:
			return "%s: unsupported schema" % name
	var goods: Dictionary = {}
	if not content["goods"].get("goods") is Array or content["goods"]["goods"].size() < 11:
		return "goods: expected the 11 goods of GDD 5.1"
	for g in content["goods"]["goods"]:
		if not g is Dictionary or not g.get("id") is String or goods.has(g["id"]):
			return "goods: bad or duplicate id"
		if not g.get("kind") in ["raw", "processed", "ammo", "gear"] or not _pos_int(g.get("value")) or not g.get("ledger") is bool:
			return "goods.%s: invalid kind/value/ledger" % g["id"]
		goods[g["id"]] = g
	for required in ["wood", "scrap", "food", "water", "planks", "fuel", "metal", "tools", "medicine", "components", "ammo"]:
		if not goods.has(required):
			return "goods: missing " + required
	if goods.has("gold") or goods.has("coin"):
		return "goods: there is no currency (barter only)"
	# Buildings first (recipes refer to their stations).
	var buildings := {}
	var stations := {}
	if not content["buildings"].get("buildings") is Array or content["buildings"]["buildings"].is_empty():
		return "buildings: empty"
	for b in content["buildings"]["buildings"]:
		var problem := _validate_building(b, goods)
		if not problem.is_empty():
			return problem
		if buildings.has(b["id"]):
			return "buildings: duplicate id " + str(b["id"])
		buildings[b["id"]] = b
		if b.has("station"):
			stations[b["station"]] = b["id"]
	var tags: Variant = content["buildings"].get("region_tags")
	if not tags is Dictionary or tags.is_empty():
		return "buildings: region_tags missing"
	for tag in tags:
		if not tags[tag] is Array: # an empty one: the first land has none of it
			return "buildings.region_tags.%s: needs sections" % str(tag)
		for section in tags[tag]:
			if not section is Array or section.size() != 2 or not _is_int(section[0]) or not _is_int(section[1]) or int(section[0]) < -1 or int(section[0]) > 4 or int(section[1]) < -1 or int(section[1]) > 4:
				return "buildings.region_tags.%s: sections are [x,y] inside the valley (-1..4)" % str(tag)
	for b in buildings.values():
		for tag in b.get("regions", []):
			if not tags.has(tag):
				return "buildings.%s: unknown region tag %s" % [b["id"], str(tag)]
	var crate: Variant = content["buildings"].get("starting_blueprints")
	if not crate is Array:
		return "buildings: starting_blueprints missing"
	for id in crate:
		if not buildings.has(id) or not buildings[id]["requires_blueprint"]:
			return "buildings.starting_blueprints: %s needs no blueprint" % str(id)
	if not content["tiers"].get("tiers") is Array or content["tiers"]["tiers"].size() != 4:
		return "tiers: expected four tiers"
	for i in range(4):
		var tier: Dictionary = content["tiers"]["tiers"][i]
		if tier.get("id") != TIER_IDS[i] or not tier.get("unlocks") is Array or not tier.get("supplies_per_person") is Dictionary:
			return "tiers: bad tier %d" % i
		if not tier.get("work") is float or tier["work"] < 0.0 or tier["work"] > 5.0 or (i > 0 and tier["work"] < content["tiers"]["tiers"][i - 1]["work"]) or not tier.get("gives") is Array or not tier["gives"].all(func(row): return row is Dictionary and row.get("icon") is String and row.get("text") is String):
			return "tiers.%s: work, never less than the one before, and gives" % tier["id"]
		for good in tier["supplies_per_person"]:
			if not goods.has(good) or float(tier["supplies_per_person"][good]) <= 0.0:
				return "tiers.%s: bad supply %s" % [tier["id"], good]
	var daily: Variant = content["tiers"].get("house_daily_supplies")
	if not daily is Dictionary:
		return "tiers: missing house_daily_supplies"
	for house in daily:
		for good in daily[house]:
			if not goods.has(good) or not _pos_int(daily[house][good]):
				return "tiers.house_daily_supplies.%s: bad %s" % [house, good]
	var comfort_problem: String = load("res://scripts/sim/sim_comforts.gd").problem(content, goods)
	if comfort_problem != "":
		return comfort_problem
	for b in buildings.values(): # a home of every level needs its list, or its people would live on nothing
		for at in range(1, b["levels"].size() + 1) if b["id"] == "house" else []:
			if not daily.has("house_%d" % at):
				return "tiers.house_daily_supplies: house_%d is missing" % at
	var recipes := {}
	if not content["recipes"].get("recipes") is Array:
		return "recipes: missing"
	for r in content["recipes"]["recipes"]:
		var problem := _validate_recipe(r, goods, stations)
		if not problem.is_empty():
			return problem
		if recipes.has(r["id"]):
			return "recipes: duplicate id " + str(r["id"])
		recipes[r["id"]] = r
	for b in buildings.values():
		for recipe_id in b.get("recipes", []):
			if not recipes.has(recipe_id):
				return "buildings.%s: unknown recipe %s" % [b["id"], recipe_id]
			# Every level's buffers must hold at least one whole cycle of every recipe.
			var r: Dictionary = recipes[recipe_id]
			if r["station"] != b.get("station"):
				return "buildings.%s: recipe %s belongs to station %s" % [b["id"], recipe_id, str(r["station"])]
			var in_sum := 0
			var out_sum := 0
			for g in r["inputs"]:
				in_sum += int(r["inputs"][g])
			for g in r["outputs"]:
				out_sum += int(r["outputs"][g])
			for level in b["levels"]:
				if in_sum > int(level["input_capacity"]) or out_sum > int(level["output_capacity"]):
					return "buildings.%s: buffers cannot hold one %s cycle" % [b["id"], recipe_id]
			# No places at a level: fine only while every line open there runs alone.
			if not r.has("alone"):
				for i in range(maxi(0, int(r.get("line", 1)) - 1), b["levels"].size()):
					if int(b["levels"][i]["spots"]) < 1:
						return "buildings.%s: %s needs people, level %d has no places" % [b["id"], recipe_id, i + 1]
	# Roles and traits.
	var role_ids := {}
	for r in content["roles"].get("roles", []):
		if not r is Dictionary or not r.get("id") is String or role_ids.has(r["id"]):
			return "roles: bad or duplicate id"
		role_ids[r["id"]] = true
	if role_ids.size() < 5:
		return "roles: expected the five jobs"
	var trait_ids := {}
	for t in content["roles"].get("traits", []):
		if not t is Dictionary or not t.get("id") is String or trait_ids.has(t["id"]) or not t.get("effect") is Dictionary or t["effect"].is_empty():
			return "traits: bad or duplicate trait"
		for key in t["effect"]:
			if not (t["effect"][key] is float or t["effect"][key] is int):
				return "traits.%s: non-numeric effect" % t["id"]
		trait_ids[t["id"]] = true
	if trait_ids.size() < 6:
		return "traits: expected the six traits of GDD 4.5"
	var specialist: Variant = content["roles"].get("specialist")
	if not specialist is Dictionary or not _pos_int(specialist.get("actions")) or float(specialist.get("bonus", 0.0)) <= 0.0:
		return "roles: invalid specialist rule"
	var neighbor_problem := _validate_neighbors(content["neighbors"], goods, buildings)
	if not neighbor_problem.is_empty():
		return neighbor_problem
	var nest_problem := _validate_nests(content["nests"])
	if nest_problem.is_empty():
		nest_problem = load("res://scripts/sim/sim_spoils.gd").problem(content["nests"], content)
	if not nest_problem.is_empty():
		return nest_problem
	var trade_problem := _validate_trade(content["trade"], goods, buildings)
	if trade_problem.is_empty():
		trade_problem = load("res://scripts/sim/sim_fine.gd").problem(content)
	if not trade_problem.is_empty():
		return trade_problem
	for n in content["neighbors"]["neighbors"]:
		if not content["trade"]["types"].has(str(n.get("type", ""))):
			return "neighbors: %s needs a village type from trade.json" % str(n.get("id"))
	var roads_problem: String = load("res://scripts/sim/sim_roads.gd").problem(content, goods)
	if roads_problem != "":
		return roads_problem
	var army_problem := _validate_army(content["army"], goods)
	if not army_problem.is_empty():
		return army_problem
	var frontier_problem := _validate_frontier(content["frontier"], goods, buildings, content["trade"])
	if frontier_problem != "":
		return frontier_problem
	var orders_problem: String = load("res://scripts/core/orders_check.gd").problem(content)
	if orders_problem != "":
		return orders_problem
	var trips_problem: String = load("res://scripts/sim/sim_trips.gd").problem_in(content, goods)
	if trips_problem != "":
		return trips_problem
	var combat_problem: String = load("res://scripts/core/combat_check.gd").problem(content, goods)
	if combat_problem != "":
		return combat_problem
	var squads_problem: String = load("res://scripts/sim/sim_squads.gd").problem_in(content)
	if squads_problem != "":
		return squads_problem
	var steps_problem: String = load("res://scripts/sim/sim_steps.gd").problem_in(content)
	if steps_problem != "":
		return steps_problem
	var masters_problem: String = load("res://scripts/sim/sim_masters.gd").problem_in(content)
	if masters_problem != "":
		return masters_problem
	var warden_problem: String = load("res://scripts/sim/sim_warden.gd").problem_in(content)
	if warden_problem != "":
		return warden_problem
	var rim_problem := rim_nests_problem(content["nests"], content["combat"]["enemies"], goods)
	if rim_problem != "":
		return rim_problem
	var land_problem: String = load("res://scripts/core/land_check.gd").problem(content, goods)
	if land_problem != "":
		return land_problem
	var cities_problem: String = load("res://scripts/core/cities_check.gd").problem(content, goods)
	if cities_problem != "":
		return cities_problem
	return load("res://scripts/core/skills_check.gd").problem(content)

static func _num(v: Variant) -> bool:
	return v is float or v is int

## V2 trade (on main): visitors, route risk for Traders, away trips, growth, claims and the five village types.
static func _validate_trade(data: Dictionary, goods: Dictionary, buildings: Dictionary) -> String:
	for key in ["away", "visitors", "risk", "growth", "claims", "types"]:
		if not data.get(key) is Dictionary:
			return "trade: missing " + key
	var levels: Variant = data.get("levels")
	if not levels is Dictionary or not ["sell", "buy"].all(func(side): return levels.get(side) is Array and levels[side].size() == 4 and levels[side].all(func(v): return _num(v) and float(v) > 0.0)):
		return "trade: levels need four bounds for sell and for buy"
	if not _is_int(data.get("coin_floor")) or int(data["coin_floor"]) < 0:
		return "trade: coin_floor"
	for key in ["seconds_per_section", "trade_seconds"]:
		if not _num(data["away"].get(key)) or float(data["away"][key]) <= 0.0:
			return "trade: away.%s" % key
	if not _pos_int(data["visitors"].get("load")) or not _num(data["visitors"].get("convenience")) or float(data["visitors"]["convenience"]) < 0.0 or float(data["visitors"]["convenience"]) >= 0.5:
		return "trade: visitors need a load and a convenience cut below 0.5"
	var risk: Dictionary = data["risk"]
	if not _num(risk.get("cap")) or float(risk["cap"]) <= 0.0 or float(risk["cap"]) > 0.5:
		return "trade: risk cap must be in (0, 0.5]: losses stay the exception"
	var growth: Dictionary = data["growth"]
	if not growth.get("thresholds") is Array or growth["thresholds"].size() != 3:
		return "trade: growth needs three thresholds (levels 2-4)"
	var last := 0
	for t in growth["thresholds"]:
		if not _pos_int(t) or int(t) <= last:
			return "trade: growth thresholds must rise"
		last = int(t)
	if growth.has("use_per_level") and (not _num(growth["use_per_level"]) or float(growth["use_per_level"]) < 0.0):
		return "trade: growth.use_per_level"
	var eager: Variant = data.get("eager")
	if not eager is Dictionary or not _num(eager.get("chance")) or float(eager["chance"]) < 0.0 or float(eager["chance"]) > 1.0 or not ["pay", "pay_cheap", "pay_far"].all(func(key): return eager.get(key) is Array and eager[key].size() == 2 and eager[key].all(func(n): return _num(n) and float(n) >= 1.0 and float(n) <= 3.0)) or not _num(eager.get("rare")) or float(eager["rare"]) <= 0.0 or not _num(eager.get("points")) or float(eager["points"]) < 1.0 or not eager.get("goods") is Dictionary or eager["goods"].size() < 8:
		return "trade: eager needs chance 0-1, pay 1-3, rare, points and goods"
	for good in eager["goods"]:
		var rule: Variant = eager["goods"][good]
		if not goods.has(good) or not goods[good]["ledger"] or not rule is Dictionary or not _pos_int(rule.get("target")) or not _pos_int(rule.get("per_day")):
			return "trade.eager.goods.%s: target and per_day" % str(good)
	var swaps: Variant = data.get("swaps")
	if not swaps is Dictionary or not _num(swaps.get("chance")) or float(swaps["chance"]) < 0.0 or float(swaps["chance"]) > 1.0 or not _num(swaps.get("price")) or float(swaps["price"]) <= 0.0 or float(swaps["price"]) > 1.0:
		return "trade: swaps needs chance and price 0-1"
	if not _pos_int(swaps.get("lacks")) or not _pos_int(swaps.get("rich")):
		return "trade.swaps: lacks and rich, how much likelier a deal is for what the home land has little or plenty of"
	for side in ["takes", "gives"]:
		if not swaps.get(side) is Dictionary or swaps[side].size() < 4:
			return "trade.swaps.%s: four goods and more" % side
		for good in swaps[side]:
			var rule: Variant = swaps[side][good]
			if not goods.has(good) or not goods[good]["ledger"] or not rule is Dictionary or not _pos_int(rule.get("target")) or not _pos_int(rule.get("per_day")) or (side == "gives" and not _pos_int(rule.get("often"))):
				return "trade.swaps.%s.%s: target, per_day (and often)" % [side, good]
	var tired: Variant = data.get("tired")
	if not tired is Dictionary or not _num(tired.get("half_days")) or float(tired["half_days"]) <= 0.0 or not _num(tired.get("at")) or float(tired["at"]) <= 0.0 or not _num(tired.get("low")) or float(tired["low"]) <= 0.0 or float(tired["low"]) > 1.0:
		return "trade: tired needs half_days and at above 0 and low in (0, 1]"
	for id in data["types"]:
		var t: Variant = data["types"][id]
		if not t is Dictionary or not t.get("sells") is Dictionary or not t.get("wants") is Dictionary or not t.get("ladder") is Array or t["ladder"].size() != 3 or not _num(t.get("pay")):
			return "trade.types.%s: sells, wants, a ladder of 3 and pay" % str(id)
		for side in ["sells", "wants"]:
			for good in t[side]:
				var row: Variant = t[side][good]
				if not goods.has(good) or not goods[good]["ledger"] or not row is Array or row.size() != 2 or not _pos_int(row[0]) or not _is_int(row[1]):
					return "trade.types.%s.%s.%s" % [str(id), side, str(good)]
		for good in t["ladder"]:
			if not goods.has(good) or not goods[good]["ledger"] or t["sells"].has(good) or t["wants"].has(good):
				return "trade.types.%s: ladder good %s must be a new ledger good" % [str(id), str(good)]
		if not t.get("blueprints") is Dictionary:
			return "trade.types.%s: blueprints" % str(id)
		for b in t["blueprints"]:
			if not buildings.has(b) or not _pos_int(t["blueprints"][b]):
				return "trade.types.%s: blueprint %s" % [str(id), str(b)]
	return ""

## V2 army: four fighter types bought with ledger goods and coins, three armour choices.
static func _validate_army(data: Dictionary, goods: Dictionary) -> String:
	if not data.get("fighters") is Dictionary or data["fighters"].size() < 1 or not data.get("armour") is Dictionary or not data["armour"].has("none"):
		return "army: fighters and armour (with none)"
	for id in data["fighters"]:
		var f: Variant = data["fighters"][id]
		if not f is Dictionary or not f.get("cost") is Dictionary or not _pos_int(f.get("hp")) or not _is_int(f.get("damage")) or not _pos_int(f.get("targets")) or not _is_int(f.get("coins")):
			return "army.fighters.%s" % str(id)
		for good in f["cost"]:
			if not goods.has(good) or not goods[good]["ledger"] or not _pos_int(f["cost"][good]):
				return "army.fighters.%s: cost %s" % [str(id), str(good)]
	for id in data["armour"]:
		var a: Variant = data["armour"][id]
		if not a is Dictionary or not a.get("cost") is Dictionary or not _num(a.get("reduce")) or float(a["reduce"]) < 0.0 or float(a["reduce"]) >= 0.9:
			return "army.armour.%s" % str(id)
		for good in a["cost"]:
			if not goods.has(good) or not goods[good]["ledger"]:
				return "army.armour.%s: cost %s" % [str(id), str(good)]
	for key in ["retreat_at", "retreat_with_medic", "spread"]:
		if not _num(data.get(key)) or float(data[key]) < 0.0 or float(data[key]) >= 1.0:
			return "army: %s in [0, 1)" % key
	if not _pos_int(data.get("prediction_runs")) or not _pos_int(data.get("max_rounds")) or not data.get("enemy") is Dictionary or not data.get("names") is Array or data["names"].is_empty():
		return "army: prediction_runs, max_rounds, enemy and names"
	return ""

## V2 frontier: the endless map beyond the valley (ships with a limit).
static func _validate_frontier(data: Dictionary, goods: Dictionary, buildings: Dictionary, trade: Dictionary) -> String:
	if not _pos_int(data.get("limit")) or int(data["limit"]) > 64:
		return "frontier: limit 1-64 rings"
	if not data.get("types") is Dictionary or data["types"].is_empty():
		return "frontier: section types"
	for t in data.get("village_types", {}):
		if not trade["types"].has(t):
			return "frontier: unknown village type %s" % str(t)
	if not _pos_int(data.get("village_cell")) or int(data["village_cell"]) < 3:
		return "frontier: village_cell >= 3 keeps villages sparse"
	for t in data.get("holding_yield", {}):
		for good in data["holding_yield"][t]:
			if not goods.has(good) or not goods[good]["ledger"]:
				return "frontier: holding yield %s" % str(good)
	for b in data.get("find_blueprints", []):
		if not buildings.has(b) or not buildings[b]["requires_blueprint"]:
			return "frontier: find blueprint %s must need a blueprint" % str(b)
	for t in data.get("finds", {}):
		for good in data["finds"][t].get("goods", {}):
			if not goods.has(good) or not goods[good]["ledger"]:
				return "frontier: find good %s" % str(good)
	return ""

## Phase D valley nests: 1-6 named nests of 1-8 infected each, bounded areas, and hits before a
## guard or hauler is injured (at least one).
static func _validate_nests(data: Dictionary) -> String:
	if not data.get("names") is Array or data["names"].is_empty() or data["names"].size() > 6:
		return "nests: 1-6 names"
	var lo: Variant = data.get("infected_min")
	var hi: Variant = data.get("infected_max")
	if not _pos_int(lo) or not _pos_int(hi) or int(lo) > int(hi) or int(hi) > 8:
		return "nests: infected 1-8, min <= max"
	for key in ["aggro", "leash", "area"]:
		var v: Variant = data.get(key)
		if not (v is float or v is int) or float(v) <= 0.0 or float(v) > 16.0:
			return "nests: %s must be in (0, 16]" % key
	if float(data["aggro"]) > float(data["leash"]) or float(data["area"]) > float(data["leash"]):
		return "nests: aggro and area must fit inside the leash"
	if not _pos_int(data.get("min_distance")) or not _pos_int(data.get("friendship")):
		return "nests: min_distance and friendship must be positive"
	if not data.get("moods") is Dictionary or data["moods"].is_empty() or not data["moods"].values().all(func(m): return m is Dictionary and _num(m.get("weight")) and float(m["weight"]) > 0.0 and m.get("inner") is Array and m["inner"].size() == 2 and m["inner"].all(_is_int) and int(m["inner"][0]) >= 0 and int(m["inner"][0]) <= int(m["inner"][1]) and int(m["inner"][1]) <= 12 and _num(m.get("share")) and float(m["share"]) >= 0.0 and float(m["share"]) <= 1.0):
		return "nests: moods need weight, inner (from, to) 0-12 and share 0-1"
	if not _num(data.get("tough_chance")) or float(data["tough_chance"]) < 0.0 or float(data["tough_chance"]) > 1.0:
		return "nests: tough_chance 0-1"
	if not data.get("grades") is Array or data["grades"].is_empty():
		return "nests: grades"
	var from := -1.0
	for g in data["grades"]:
		if not g is Dictionary or not g.get("name") is String or not Color.html_is_valid(str(g.get("color", ""))) or not _num(g.get("from")) or float(g["from"]) <= from or not g.get("reward") is Dictionary or g["reward"].is_empty() or not g["reward"].values().all(func(n): return _pos_int(n)):
			return "nests.grades: name, color, a rising from and a reward"
		from = float(g["from"])
	if float(data["grades"][0]["from"]) != 0.0:
		return "nests.grades: the first starts at 0"
	return ""

## The nests of the rim (sim_nests.gd). `enemies`: combat.json, read after this file's own checks.
static func rim_nests_problem(data: Dictionary, enemies: Dictionary, goods: Dictionary) -> String:
	var rim: Variant = data.get("rim")
	if not rim is Dictionary or not _num(rim.get("share")) or float(rim["share"]) < 0.0 or float(rim["share"]) > 1.0 or not _num(rim.get("wakes_near")) or float(rim["wakes_near"]) <= 0.0 or not _pos_int(rim.get("stroll_seconds")):
		return "nests.rim: share 0-1, wakes_near and stroll_seconds"
	if not rim.get("names") is Array or rim["names"].is_empty() or not rim["names"].all(func(n): return n is String and n != ""):
		return "nests.rim: names"
	if not rim.get("kinds") is Dictionary or rim["kinds"].is_empty() or not rim["kinds"].keys().all(func(k): return enemies.has(k) and _num(rim["kinds"][k]) and float(rim["kinds"][k]) > 0.0 and not bool(enemies[k].get("boss", false))):
		return "nests.rim: kinds"
	# One that runs through walls or lets others out does not fit in a nest.
	if not rim.get("bosses") is Array or rim["bosses"].is_empty() or not rim["bosses"].all(func(k): return enemies.has(k) and bool(enemies[k].get("boss", false)) and str(enemies[k].get("attack", "")) != "charge" and not enemies[k].has("brood")):
		return "nests.rim: bosses that stay in their place"
	# Whose land it is decides who lives there; bosses as above.
	if not rim.get("homes") is Dictionary or not ["forest", "open", "scrap", "farm"].all(func(type): return rim["homes"].get(type) is Dictionary):
		return "nests.rim.homes: forest, open, scrap and farm"
	for type in rim["homes"]:
		var home: Dictionary = rim["homes"][type]
		if not home.get("kinds") is Dictionary or home["kinds"].is_empty() or not home["kinds"].keys().all(func(k): return rim["kinds"].has(k) and _num(home["kinds"][k]) and float(home["kinds"][k]) > 0.0) or not home.get("bosses") is Array or home["bosses"].is_empty() or not home["bosses"].all(func(k): return rim["bosses"].has(k)):
			return "nests.rim.homes.%s: kinds and bosses of the rim" % type
	if not rim.get("beyond") is Dictionary or not rim["beyond"].values().all(func(type): return rim["homes"].has(type)):
		return "nests.rim.beyond: a home for each trait"
	if not rim.get("levels") is Array or rim["levels"].size() != 2:
		return "nests.rim: two levels"
	for level in rim["levels"]:
		if not level is Dictionary or not level.get("infected") is Array or level["infected"].size() != 2 or not _pos_int(level["infected"][0]) or not _pos_int(level["infected"][1]) or int(level["infected"][0]) > int(level["infected"][1]) or int(level["infected"][1]) > 8:
			return "nests.rim.levels: infected 1-8"
		for key in {"hp": 4.0, "damage": 4.0, "boss": 1.0, "stroll": 7.0}:
			if not _num(level.get(key)) or float(level[key]) < 0.0 or float(level[key]) > float({"hp": 4.0, "damage": 4.0, "boss": 1.0, "stroll": 7.0}[key]):
				return "nests.rim.levels: %s" % key
		if not _pos_int(level.get("friendship")):
			return "nests.rim.levels: friendship"
	for g in data["grades"]:
		if not g["reward"].keys().all(func(good): return goods.has(good) and goods[good]["ledger"]):
			return "nests.grades: reward must be goods"
	return ""

## Phase B neighbor settlements: three, each with goods it sells and goods it wants (ledger goods,
## positive targets), blueprints for existing buildings, and selling always paying less than buying.
static func _validate_neighbors(data: Dictionary, goods: Dictionary, buildings: Dictionary) -> String:
	var ratio: Variant = data.get("sell_ratio")
	if not (ratio is float or ratio is int) or float(ratio) <= 0.0 or float(ratio) >= 0.8:
		return "neighbors: sell_ratio must be in (0, 0.8): selling always pays less than buying"
	var swing: Variant = data.get("price_swing")
	if not (swing is float or swing is int) or float(swing) < 0.0 or float(swing) > 0.6:
		return "neighbors: price_swing must be in [0, 0.6]"
	if not data.get("neighbors") is Array or data["neighbors"].size() < 3:
		return "neighbors: three settlements or more"
	var seen := {}
	for n in data["neighbors"]:
		if not n is Dictionary or not n.get("id") is String or seen.has(n["id"]) or not n.get("region") in ["forest", "scrap", "farm", "open"] or (n.has("depth") and not int(n["depth"]) in [2, 3]):
			return "neighbors: invalid settlement"
		seen[n["id"]] = true
		for side in ["sells", "wants"]:
			if not n.get(side) is Dictionary or n[side].is_empty():
				return "neighbors: %s needs %s" % [n["id"], side]
			for good in n[side]:
				var g: Dictionary = goods.get(good, {})
				var row: Variant = n[side][good]
				if g.is_empty() or not bool(g.get("ledger", false)) or not row is Dictionary or not _pos_int(row.get("target")) or not _is_int(row.get("per_day")) or int(row["per_day"]) < 0 or int(row["target"]) < 5:
					return "neighbors: %s %s %s" % [n["id"], side, good]
		for good in n["sells"]:
			if n["wants"].has(good):
				return "neighbors: %s both sells and wants %s" % [n["id"], good]
		if not n.get("blueprints") is Dictionary:
			return "neighbors: %s blueprints" % n["id"]
		for b in n["blueprints"]:
			if not buildings.has(b) or not _pos_int(n["blueprints"][b]):
				return "neighbors: %s blueprint %s" % [n["id"], b]
	var friends: Variant = data.get("friendship")
	if not friends is Dictionary or not friends.get("levels") is Array or friends["levels"].size() != 4 or not friends["levels"].all(func(n): return _pos_int(n)) or int(friends["levels"][0]) != int(friends.get("friendly", 0)) or int(friends["levels"][1]) != int(friends.get("trusted", 0)):
		return "neighbors: friendship needs four levels, the first two are friendly and trusted"
	for i in 3:
		if int(friends["levels"][i + 1]) <= int(friends["levels"][i]):
			return "neighbors: friendship levels must rise"
	for key in ["sell", "buy", "firm"]:
		if not friends.get(key) is Array or friends[key].size() != 5 or not friends[key].all(func(n): return _num(n) and float(n) >= 0.0 and float(n) <= 1.5):
			return "neighbors: friendship.%s needs a figure for each of the five levels" % key
	return ""

static func _validate_building(b: Variant, goods: Dictionary) -> String:
	if not b is Dictionary or not b.get("id") is String:
		return "buildings: bad entry"
	var id: String = b["id"]
	if not b.get("size") is Array or b["size"].size() != 2 or not _pos_int(b["size"][0]) or not _pos_int(b["size"][1]) or int(b["size"][0]) > 4 or int(b["size"][1]) > 4:
		return "buildings.%s: invalid size" % id
	if not b.get("role") in BUILDING_ROLES or not b.get("requires_blueprint") is bool:
		return "buildings.%s: invalid role or requires_blueprint" % id
	# Owner (2026-12-22): every building says in one plain sentence what it is for (Build tab, cards).
	if not b.get("about") is String or str(b["about"]).strip_edges().is_empty() or str(b["about"]).length() > 100:
		return "buildings.%s: needs an about sentence (100 characters at most)" % id
	# Owner (2026-12-20): every blueprint can be bought at HQ with goods from storage.
	var bp_cost: Variant = b.get("blueprint_cost")
	if b["requires_blueprint"] != (bp_cost != null):
		return "buildings.%s: blueprint_cost goes with requires_blueprint" % id
	if bp_cost != null:
		if not bp_cost is Dictionary or bp_cost.is_empty():
			return "buildings.%s: blueprint_cost needs goods" % id
		for good in bp_cost:
			if not goods.has(good) or not goods[good]["ledger"] or not _pos_int(bp_cost[good]):
				return "buildings.%s: bad blueprint_cost good %s" % [id, good]
	var levels: Variant = b.get("levels")
	if not levels is Array or levels.is_empty() or levels.size() > MAX_LEVELS:
		return "buildings.%s: 1-%d levels" % [id, MAX_LEVELS]
	var previous_capacity := 0
	var previous_spots := 0
	var previous_auto := 0.0
	var previous_speed := 1.0
	for level in levels:
		if not level is Dictionary or not level.get("cost") is Dictionary or level["cost"].is_empty():
			return "buildings.%s: level needs a cost" % id
		for good in level["cost"]:
			if not goods.has(good) or not goods[good]["ledger"] or not _pos_int(level["cost"][good]):
				return "buildings.%s: bad cost good %s" % [id, good]
		var work: Variant = level.get("build_work")
		if not _is_int(work) or int(work) < 1 or int(work) > 40:
			return "buildings.%s: build_work must be 1-40 work units" % id
		if b["role"] == "holder":
			# A holder of 0 only takes goods in (the Drop point: they are in storage at once).
			if not (_pos_int(level.get("capacity")) or _is_int(level.get("capacity")) and int(level["capacity"]) == 0) or int(level["capacity"]) < previous_capacity:
				return "buildings.%s: capacity must grow with level" % id
			previous_capacity = int(level["capacity"])
		if b["role"] == "station":
			var spots: Variant = level.get("spots")
			if not _is_int(spots) or int(spots) < 0 or int(spots) > 6 or int(spots) < previous_spots:
				return "buildings.%s: 0-6 operator spots, not shrinking" % id
			previous_spots = int(spots)
			# How many Makers the machine is worth with nobody there (owner, 2026-12-22).
			var auto: Variant = level.get("auto", 0.0)
			if not (auto is float or auto is int) or float(auto) < previous_auto or float(auto) > 5.0:
				return "buildings.%s: a machine runs itself at 0-5 Makers, not shrinking" % id
			previous_auto = float(auto)
			for key in ["input_capacity", "output_capacity"]:
				if not _is_int(level.get(key)) or int(level[key]) < 6 or int(level[key]) > 120:
					return "buildings.%s: station buffers hold 6-120" % id
			var speed: Variant = level.get("speed", 1.0)
			if not _num(speed) or float(speed) < previous_speed or float(speed) > 3.0:
				return "buildings.%s: speed is 1-3, not shrinking" % id
			previous_speed = float(speed)
		if b["role"] == "house" and not _pos_int(level.get("beds")):
			return "buildings.%s: houses need beds" % id
		if b["role"] == "barracks" and (not _pos_int(level.get("bunks")) or int(level["bunks"]) > 16):
			return "buildings.%s: barracks hold 1-16 bunks" % id
		if b["role"] == "armoury" and (not _is_int(level.get("repair_per_day")) or not _is_int(level.get("ammo_room"))):
			return "buildings.%s: armouries need repair_per_day and ammo_room" % id
		if b["role"] == "market" and (not _pos_int(level.get("routes")) or int(level["routes"]) > 8):
			return "buildings.%s: a trading post opens 1-8 trade routes" % id
		if b["role"] == "camp":
			if not _pos_int(level.get("slots")) or not _pos_int(level.get("capacity")) or int(level["capacity"]) < previous_capacity or not (level.get("reach") is float or level.get("reach") is int) or float(level["reach"]) <= 0.0:
				return "buildings.%s: camps need Gatherer slots, a reach and a capacity that grows with level" % id
			previous_capacity = int(level["capacity"])
	if b["role"] == "station" and (not b.get("station") is String or not b.get("recipes") is Array or b["recipes"].is_empty()):
		return "buildings.%s: stations need a station id and recipes" % id
	return ""

static func _validate_recipe(r: Variant, goods: Dictionary, stations: Dictionary) -> String:
	if not r is Dictionary or not r.get("id") is String:
		return "recipes: bad entry"
	var id: String = r["id"]
	if not stations.has(r.get("station")):
		return "recipes.%s: no building provides station %s" % [id, str(r.get("station"))]
	var source: bool = r.get("source", false) == true
	for side in ["inputs", "outputs"]:
		if not r.get(side) is Dictionary or (r[side].is_empty() and not (side == "inputs" and source)):
			return "recipes.%s: needs %s" % [id, side]
		if source and side == "inputs" and not r[side].is_empty():
			return "recipes.%s: a source recipe takes nothing in" % id
		for good in r[side]:
			if not goods.has(good) or not _pos_int(r[side][good]):
				return "recipes.%s: bad %s good %s" % [id, side, str(good)]
	var seconds: Variant = r.get("work_seconds")
	if not (seconds is float or seconds is int) or float(seconds) < 1.0 or float(seconds) > MAX_RECIPE_SECONDS:
		return "recipes.%s: work is a station cycle of 1-%d s, never a timer" % [id, int(MAX_RECIPE_SECONDS)]
	if not r.get("min_tier") in TIER_IDS:
		return "recipes.%s: unknown min_tier" % id
	# Runs with nobody there: how many Makers it is worth at each building level.
	if r.has("alone"):
		if not source:
			return "recipes.%s: only a source recipe runs alone" % id
		if not r["alone"] is Array or r["alone"].size() < ALONE_LEVELS or r["alone"].size() > MAX_LEVELS:
			return "recipes.%s: alone needs a number for each of the first %d levels" % [id, ALONE_LEVELS]
		var last := 0.0
		for rate in r["alone"]:
			if not (rate is float or rate is int) or float(rate) <= last or float(rate) > MAX_ALONE:
				return "recipes.%s: alone must grow, up to %d Makers" % [id, int(MAX_ALONE)]
			last = float(rate)
	return ""

## Worth of a barter side. Goods use their `value`; blueprint/survivor/backpack use the special table.
static func side_value(side: Dictionary, goods: Dictionary, specials: Dictionary) -> int:
	var total := 0
	for key in side:
		var qty := int(side[key])
		if goods.has(key):
			total += int(goods[key]["value"]) * qty
		else:
			total += int(specials.get(str(key).get_slice(":", 0), 0)) * qty
	return total

static func _validate_offer(offer: Variant, goods: Dictionary, buildings: Dictionary, trait_ids: Dictionary, specials: Dictionary, ratio: float) -> String:
	if not offer is Dictionary or not offer.get("id") is String or not _pos_int(offer.get("stock")):
		return "needs an id and a finite stock >= 1"
	for side in ["give", "get"]:
		if not offer.get(side) is Dictionary or offer[side].is_empty():
			return "needs give and get"
		for key in offer[side]:
			if not _pos_int(offer[side][key]):
				return "quantities are positive integers"
			if goods.has(key):
				continue
			var parts := str(key).split(":")
			if parts.size() != 2 or not parts[0] in SPECIAL_PREFIXES:
				return "unknown item " + str(key)
			if parts[0] == "blueprint" and not (buildings.has(parts[1]) and buildings[parts[1]]["requires_blueprint"]):
				return "blueprint for a building that does not need one: " + parts[1]
			if parts[0] == "survivor" and parts[1] != "any" and not trait_ids.has(parts[1]):
				return "unknown trait " + parts[1]
			if side == "give":
				return "players cannot give " + parts[0] + "s"
	var given := side_value(offer["give"], goods, specials)
	var received := side_value(offer["get"], goods, specials)
	if float(received) > float(given) * ratio + 0.0001:
		return "arbitrage: receives %d of value for %d (max return %.2f)" % [received, given, ratio]
	return ""
