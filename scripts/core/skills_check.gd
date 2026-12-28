extends RefCounted
## Checks data/skills.json when the game loads.
const Content = preload("res://scripts/core/content.gd")
const BRANCHES := ["make", "gather", "fight", "trade", "town", "command", "engineer", "powder"]
const ROWS := 3
const LEVELS := 3
## How a figure is written: +12%, -12%, 12% of all, +3, x 1.5, 3, one in four.
const FORMS := ["percent", "less", "share", "plus", "times", "count", "every"]
## Goods of deeper chains: the third level of a price holds one of them.
const DEEP := ["steel", "components", "furniture", "clothes", "bricks", "tools"]
## Every effect the game asks for, and how many figures it has. "x_" new things of third levels, "o_" opens a recipe, "d_" two
## skills together.
const EFFECTS := {"m_pace": 1, "o_fuel_slow": 1, "o_metal_scrap": 1, "m_early": 1, "m_hands": 1, "o_furniture": 1, "m_mass": 1, "x_ahead": 1, "m_fine": 1, "x_fine": 1,
	"m_more": 1, "m_care": 1, "o_steel": 1, "o_components_steel": 1, "m_crew": 1, "x_fifth": 1, "g_crew": 2, "x_spare": 1, "g_bag": 1, "g_hero": 2,
	"x_home": 1, "g_feet": 2, "g_axe": 1, "g_camp": 1, "x_twice": 1, "g_quick": 1, "x_regrow": 1, "g_more": 1, "g_finds": 1, "f_arm": 2, "f_quick": 1,
	"x_beside": 1, "f_drill": 3, "x_rise": 1, "f_tower": 2, "e_range": 1, "x_two": 1, "f_blood": 1, "x_drink": 1, "f_volley": 1, "x_along": 1,
	"f_more": 1, "x_last": 1, "t_pack": 1, "x_round": 1, "t_price": 1, "t_coin": 2, "t_bonus": 1, "t_pick": 1, "t_fleet": 1, "x_ride": 1, "t_more": 1,
	"t_route": 1, "f_roads": 2, "x_grip": 1, "w_store": 1, "w_beds": 1, "w_build": 1, "x_alone": 1, "w_haul": 1, "x_run": 1, "w_land": 1, "x_gift": 1,
	"w_raise": 1, "x_cheap": 1, "w_more": 1, "w_roads": 1, "w_heal": 1, "o_medicine_broth": 1, "c_march": 1, "c_food": 1, "f_loot": 1, "c_squads": 1,
	"c_stripes": 1, "f_spoils": 1, "c_size": 1, "x_carry": 1, "c_scout": 1, "x_fetch": 1, "c_more": 1, "x_rest": 1, "e_wear": 1, "x_whole": 1,
	"e_walls": 1, "x_thorns": 1, "e_crack": 1, "x_split": 1, "e_mend": 1, "x_now": 1, "e_more": 1, "e_marks": 1, "x_half": 1, "p_blast": 1, "p_range": 1,
	"p_burn": 1, "p_mill": 1, "p_cart": 1, "x_grain": 1, "p_nest": 1, "x_stun": 1, "p_mines": 1, "x_relay": 1, "p_more": 1, "x_echo": 1, "d_boom": 1,
	"d_full": 1, "d_dear": 1, "d_heal": 1, "d_chase": 1, "d_alarm": 1, "d_back": 1, "d_part": 1}
## "Every so many": here the smaller figure is the better one.
const FEWER := ["m_care", "m_fine", "g_finds", "f_quick"]

static func _count(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and fmod(float(v), 1.0) == 0.0 and int(v) >= lo and int(v) <= hi

static func problem(content: Dictionary) -> String:
	var data: Dictionary = content["skills"]
	if not data.get("perks") is Array or not _count(data.get("coin_rate"), 1, 20) or not _part(data.get("coin_share"), 0.0, 1.0):
		return "skills: needs coin_rate, coin_share and perks"
	for branch in data.get("coin_share_of", {}):
		if not data["perks"].any(func(p): return p is Dictionary and p.get("branch") == branch) or not _part(data["coin_share_of"][branch], 0.0, 1.0):
			return "skills.coin_share_of: a branch, and how much of a skill coins may pay there"
	if not _part(data.get("dearer"), 1.0, 1.5):
		return "skills: dearer, what every level owned does to all other prices"
	if not _part(data.get("dearer_most"), 1.0, 5.0):
		return "skills: dearer_most, where that ends"
	var closed: Variant = data.get("branches")
	if not closed is Dictionary or not closed.keys().all(func(id): return id in BRANCHES and (closed[id] in Content.TIER_IDS or content["cities"]["cities"].has(closed[id]))):
		return "skills: branches, the tier or the city that opens each later one"
	if not data.get("gone") is Dictionary or not data["gone"].values().all(func(row): return row is Array and row.all(func(n): return _count(n, 1, 100000))):
		return "skills.gone: skills there are no more, what each of their levels is paid back with"
	var goods := {}
	for g in content["goods"]["goods"]:
		if g["ledger"]:
			goods[g["id"]] = int(g["value"])
	if not data.get("loot") is Dictionary or _price_problem(data["loot"], goods) != "":
		return "skills.loot: what a cleared nest gives with Quick march"
	var perks := {}
	for p in data["perks"]:
		if not p is Dictionary or not p.get("id") is String or perks.has(p["id"]):
			return "skills: bad or duplicate id"
		perks[p["id"]] = p
	var endless := {}
	var from := {} # effect -> the skill that gives it
	for id in perks:
		var p: Dictionary = perks[id]
		if not p.get("branch") in BRANCHES or not _count(p.get("tier"), 1, ROWS) or not (p.get("col") is float or p.get("col") is int) or not p.get("needs") is Array or not p.get("icon") is String:
			return "skills.%s: branch, tier, col, icon and needs" % id
		if not p.get("name") is String or p["name"].is_empty() or p["name"].length() > 14 or not _short(p.get("text")) or not _short(p.get("new")):
			return "skills.%s: a name of 14 letters, a text and `new` of 8 words at most" % id
		if p["needs"].is_empty() != (int(p["tier"]) == 1):
			return "skills.%s: only the first row needs nothing" % id
		for need in p["needs"]:
			if not perks.has(need) or perks[need]["branch"] != p["branch"] or int(perks[need]["tier"]) != int(p["tier"]) - 1 or absf(float(perks[need]["col"]) - float(p["col"])) > 1.0:
				return "skills.%s: %s must be a neighbour in the row below" % [id, str(need)]
		var bad := _levels_problem(p, goods)
		if bad != "":
			return "skills.%s: %s" % [id, bad]
		for effect in p["levels"][LEVELS - 1]["gives"]:
			if from.has(effect):
				return "skills.%s: %s comes from %s already" % [id, effect, from[effect]]
			from[effect] = id
		# A fork: two in one row, and only one of them can be had. What stands above must be within reach of both.
		var fork: Variant = p.get("fork", "")
		if fork != "" and (not perks.has(fork) or perks[fork].get("fork", "") != id or perks[fork]["branch"] != p["branch"] or int(perks[fork]["tier"]) != int(p["tier"]) or fork == id or p.has("endless")):
			return "skills.%s: a fork points back, from the same row" % id
		if p["needs"].size() == 1 and perks[p["needs"][0]].has("fork"):
			return "skills.%s: hangs on one side of a fork alone" % id
		if p.has("endless"):
			endless[p["branch"]] = int(endless.get(p["branch"], 0)) + (1 if int(p["tier"]) == ROWS else 2)
	for branch in BRANCHES:
		if int(endless.get(branch, 0)) != 1:
			return "skills.%s: the last row holds the one skill without an end" % branch
	if not data.get("pairs") is Dictionary:
		return "skills.pairs"
	for id in data["pairs"]:
		var pair: Variant = data["pairs"][id]
		if not str(id).begins_with("d_") or not pair is Dictionary or not pair.get("of") is Array or pair["of"].size() != 2 or pair["of"][0] == pair["of"][1] or not pair["of"].all(func(one): return perks.has(one)) or not _short(pair.get("text")) or perks[pair["of"][0]].get("fork", "") == pair["of"][1]:
			return "skills.pairs.%s: of two skills that can be had together, and a text" % id
		from[id] = "pairs"
	for effect in EFFECTS:
		if not from.has(effect):
			return "skills: nothing gives %s" % effect
	for effect in from:
		if not EFFECTS.has(effect):
			return "skills: nobody asks for %s" % effect
	var before := _before_problem(data.get("before"), perks)
	return before if before != "" else _recipe_problem(content, perks)

static func _short(text: Variant) -> bool:
	return text is String and not text.is_empty() and text.split(" ", false).size() <= 8

## Old skills: the new one each went into, and what its levels gave under the name of an effect that is still there.
static func _before_problem(before: Variant, perks: Dictionary) -> String:
	if not before is Dictionary:
		return "skills.before: the skills of older saves"
	for id in before:
		var row: Variant = before[id]
		if not row is Dictionary or not perks.has(row.get("now")) or int(row.has("gives")) + int(row.has("step")) + int(row.has("opens")) != 1:
			return "skills.before.%s: now, and one of gives, step or opens" % id
		if row.has("gives") and (not EFFECTS.has(id) or not row["gives"] is Array or row["gives"].is_empty() or not row["gives"].all(func(g): return g is Array and g.size() == EFFECTS[id] and g.all(func(n): return _part(n, 0.0, 100.0))) or not _count(row.get("was", 1), 1, row["gives"].size())):
			return "skills.before.%s: gives" % id
		if row.has("step") and (int(EFFECTS.get(id, 0)) != 1 or not _part(row["step"], 0.01, 0.2)):
			return "skills.before.%s: step" % id
		if row.has("opens") and (not row["opens"] is Array or not row["opens"].all(func(r): return EFFECTS.has("o_" + str(r)))):
			return "skills.before.%s: opens" % id
	return ""

static func _part(v: Variant, lo: float, hi: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi

static func _price_problem(cost: Variant, goods: Dictionary) -> String:
	if not cost is Dictionary or cost.is_empty():
		return "needs a price"
	for good in cost:
		if not goods.has(good) or not _count(cost[good], 1, 200):
			return "bad price good %s" % str(good)
	return ""

## Three levels, each dearer than the one before. The top one of a tree goes on after that: `step` more each time, for `cost`
## that grows by `rate`.
static func _levels_problem(p: Dictionary, goods: Dictionary) -> String:
	if not p.get("levels") is Array or p["levels"].size() != LEVELS:
		return "three levels"
	var before := 0
	for i in LEVELS:
		var row: Variant = p["levels"][i]
		if not row is Dictionary or not row.get("gives") is Dictionary or not row["gives"].has(p["id"]):
			return "level %d: gives, the effect with its own name among them" % (i + 1)
		for effect in row["gives"]:
			var figures: Variant = row["gives"][effect]
			if not EFFECTS.has(effect) or not figures is Array or figures.size() != int(EFFECTS[effect]) or not figures.all(func(v): return _part(v, 0.01, 100.0)):
				return "level %d: %s" % [i + 1, effect]
		if i > 0 and not p["levels"][i - 1]["gives"].keys().all(func(effect): return row["gives"].has(effect)):
			return "level %d: gives less than the one before" % (i + 1)
		var bad := _price_problem(row.get("cost"), goods)
		if bad != "":
			return "level %d: %s" % [i + 1, bad]
		var worth := 0
		for good in row["cost"]:
			worth += int(row["cost"][good]) * int(goods[good])
		if worth <= before:
			return "level %d: dearer than the one before" % (i + 1)
		if i == LEVELS - 1 and not p.has("recipes") and not row["cost"].keys().any(func(good): return DEEP.has(good)):
			return "level %d: needs a good of a deeper chain" % (i + 1)
		before = worth
	var last: Dictionary = p["levels"][LEVELS - 1]["gives"]
	for r in p.get("recipes", []):
		if not last.has("o_" + str(r)):
			return "the third level opens %s" % str(r)
	if not p.get("gains") is Array or p["gains"].is_empty() or not p["gains"].all(func(g): return g is Dictionary and g.get("form") in FORMS and g.get("icon") is String and _part(g.get("from", 0), 0.0, 10.0) and last.has(g.get("of")) and _count(g.get("at"), 0, int(EFFECTS[g["of"]]) - 1)):
		return "gains: which figures of it the card shows"
	if p.has("endless") != str(p["id"]).ends_with("_more"):
		return "endless: the _more skills"
	if p.has("endless"):
		var on: Variant = p["endless"]
		if not on is Dictionary or not on.get("step") is Dictionary or on["step"].is_empty() or not _part(on.get("rate"), 1.05, 3.0) or not on["step"].keys().all(func(effect): return last.has(effect) and on["step"][effect] is Array and on["step"][effect].size() == int(EFFECTS[effect]) and on["step"][effect].all(func(v): return _part(v, 0.01, 0.2))):
			return "endless: step, rate and cost"
		return _price_problem(on.get("cost"), goods)
	return ""

## Recipes and perks must name each other, and every machine must be able to start without any skill.
static func _recipe_problem(content: Dictionary, perks: Dictionary) -> String:
	for id in perks:
		for recipe_id in perks[id].get("recipes", []):
			if not Content.recipe(content, recipe_id).get("skill", []).has(id):
				return "skills.%s: recipe %s does not name it" % [id, str(recipe_id)]
	for r in content["recipes"]["recipes"]:
		for id in r.get("skill", []):
			if not perks.has(id) or not perks[id].get("recipes", []).has(r["id"]):
				return "recipes.%s: unknown skill %s" % [r["id"], str(id)]
		if r.has("replaces"):
			var old: Dictionary = Content.recipe(content, str(r["replaces"]))
			# The goods in the machine stay where they are, so both must use the same ones.
			if old.is_empty() or not r.has("skill") or old.has("skill") or old["station"] != r["station"] or old["inputs"].keys() != r["inputs"].keys() or old["outputs"].keys() != r["outputs"].keys():
				return "recipes.%s: replaces a free recipe with the same goods" % r["id"]
	for b in content["buildings"]["buildings"]:
		for id in b.get("recipes", []).slice(1):
			var r: Dictionary = Content.recipe(content, id)
			# A further product line opens with a level; a better recipe takes the place of the first.
			if r.has("replaces") == r.has("line") or (r.has("line") and (not r["line"] is int and not r["line"] is float or int(r["line"]) < 2 or int(r["line"]) > b["levels"].size())):
				return "buildings.%s: recipe %s is a line of a level or a better way" % [b["id"], str(id)]
		if not b.get("recipes", []).is_empty() and Content.recipe(content, b["recipes"][0]).has("skill"):
			return "buildings.%s: the first recipe must need no skill" % b["id"]
	return ""
