extends RefCounted
## Checks data/skills.json when the game loads.
const Content = preload("res://scripts/core/content.gd")
const BRANCHES := ["make", "gather", "fight", "trade", "town", "command", "engineer", "powder"]
const ROWS := 4
const MOST_LEVELS := 5
## How a figure is written: +12%, -12%, 12% of all, +3, x 1.5, 3, one in four.
const FORMS := ["percent", "less", "share", "plus", "times", "count", "every"]
## Goods of deeper chains: from the third level on a price holds one of them.
const DEEP := ["steel", "components", "furniture", "clothes", "bricks", "tools"]
## Skills whose further figures the code reads: id -> how many each level gives.
const GIVES := {"m_hands": 1, "m_crew": 1, "m_pace": 1, "m_early": 1, "m_care": 1, "m_mass": 1, "m_fine": 1, "g_bag": 1, "g_feet": 2, "g_camp": 1, "g_quick": 1, "g_finds": 1, "g_hero": 2, "g_crew": 2, "f_arm": 2, "f_drill": 3, "f_quick": 1, "f_blood": 1, "f_volley": 1, "f_roads": 2, "f_tower": 2, "f_spoils": 1, "t_pack": 1, "t_price": 1, "t_route": 1, "t_coin": 2, "t_bonus": 1, "t_fleet": 1, "w_store": 1, "w_haul": 1, "w_build": 1, "w_land": 1, "w_raise": 1, "w_beds": 1, "w_heal": 1, "w_roads": 1, "m_more": 1, "g_more": 1, "f_more": 1, "t_more": 1, "w_more": 1,
	"c_march": 1, "c_squads": 1, "c_food": 1, "c_size": 1, "c_scout": 1, "c_stripes": 1, "c_more": 1, "e_wear": 1, "e_walls": 1, "e_range": 1, "e_crack": 1, "e_mend": 1, "e_marks": 1, "e_more": 1, "p_blast": 1, "p_mill": 1, "p_cart": 1, "p_burn": 1, "p_range": 1, "p_nest": 1, "p_mines": 1, "p_more": 1}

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
	var perks := {}
	for p in data["perks"]:
		if not p is Dictionary or not p.get("id") is String or perks.has(p["id"]):
			return "skills: bad or duplicate id"
		perks[p["id"]] = p
	for id in GIVES:
		if not perks.has(id):
			return "skills: %s is missing" % id
	if not perks.has("f_loot") or not perks["f_loot"].get("loot") is Dictionary or _price_problem(perks["f_loot"]["loot"], goods) != "":
		return "skills.f_loot: needs loot"
	var endless := {}
	for id in perks:
		var p: Dictionary = perks[id]
		if not p.get("branch") in BRANCHES or not _count(p.get("tier"), 1, ROWS) or not (p.get("col") is float or p.get("col") is int) or not p.get("needs") is Array or not p.get("icon") is String:
			return "skills.%s: branch, tier, col, icon and needs" % id
		if not p.get("name") is String or p["name"].is_empty() or p["name"].length() > 14 or not p.get("text") is String or p["text"].is_empty() or p["text"].split(" ", false).size() > 8:
			return "skills.%s: a name of 14 letters and a text of 8 words at most" % id
		if p["needs"].is_empty() != (int(p["tier"]) == 1):
			return "skills.%s: only the first row needs nothing" % id
		for need in p["needs"]:
			if not perks.has(need) or perks[need]["branch"] != p["branch"] or int(perks[need]["tier"]) != int(p["tier"]) - 1 or absf(float(perks[need]["col"]) - float(p["col"])) > 1.0:
				return "skills.%s: %s must be a neighbour in the row below" % [id, str(need)]
		var bad := _levels_problem(p, goods)
		if bad != "":
			return "skills.%s: %s" % [id, bad]
		var twin: Variant = p.get("twin", "")
		if twin != "" and (not perks.has(twin) or perks[twin].get("twin", "") != id or perks[twin]["branch"] == p["branch"] or perks[twin].get("recipes", []) != p.get("recipes", [])):
			return "skills.%s: a twin points back, from another branch, with the same recipes" % id
		# A fork: two in one row, and only one of them can be had. What stands above must be within reach of both.
		var fork: Variant = p.get("fork", "")
		if fork != "" and (not perks.has(fork) or perks[fork].get("fork", "") != id or perks[fork]["branch"] != p["branch"] or int(perks[fork]["tier"]) != int(p["tier"]) or fork == id or p.has("endless") or p.has("twin")):
			return "skills.%s: a fork points back, from the same row" % id
		if p["needs"].size() == 1 and perks[p["needs"][0]].has("fork"):
			return "skills.%s: hangs on one side of a fork alone" % id
		if p.has("endless"):
			endless[p["branch"]] = int(endless.get(p["branch"], 0)) + (1 if int(p["tier"]) == ROWS else 2)
	for branch in BRANCHES:
		if int(endless.get(branch, 0)) != 1:
			return "skills.%s: the last row holds the one skill without an end" % branch
	return _recipe_problem(content, perks)

static func _part(v: Variant, lo: float, hi: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi

static func _price_problem(cost: Variant, goods: Dictionary) -> String:
	if not cost is Dictionary or cost.is_empty():
		return "needs a price"
	for good in cost:
		if not goods.has(good) or not _count(cost[good], 1, 200):
			return "bad price good %s" % str(good)
	return ""

## One price, or up to five levels each dearer than the one before, or one price that grows for ever.
static func _levels_problem(p: Dictionary, goods: Dictionary) -> String:
	var many := int(GIVES.get(p["id"], 0))
	var gains: Variant = p.get("gains", [])
	if not gains is Array or gains.size() != many or not gains.all(func(g): return g is Dictionary and g.get("form") in FORMS and g.get("icon") is String and _part(g.get("from", 0), 0.0, 10.0)):
		return "one entry in gains for each figure a level gives, with an icon and a form"
	if p.has("endless") != str(p["id"]).ends_with("_more") or p.has("levels") == p.has("cost") or (many > 0) != (p.has("levels") or p.has("endless")):
		return "levels, or a cost"
	if not p.has("levels"):
		if p.has("endless") and (not p["endless"] is Dictionary or not _part(p["endless"].get("step"), 0.01, 0.2) or not _part(p["endless"].get("rate"), 1.1, 3.0)):
			return "endless: step and rate"
		return _price_problem(p["cost"], goods)
	if not p["levels"] is Array or p["levels"].size() < 2 or p["levels"].size() > MOST_LEVELS or not _count(p.get("was", 1), 1, p["levels"].size()):
		return "two to five levels, `was` is one of them"
	var before := 0
	for i in p["levels"].size():
		var row: Variant = p["levels"][i]
		if not row is Dictionary or not row.get("gives") is Array or row["gives"].size() != many or not row["gives"].all(func(v): return _part(v, 0.01, 100.0)):
			return "level %d: gives" % (i + 1)
		var bad := _price_problem(row.get("cost"), goods)
		if bad != "":
			return "level %d: %s" % [i + 1, bad]
		var worth := 0
		for good in row["cost"]:
			worth += int(row["cost"][good]) * int(goods[good])
		if worth <= before:
			return "level %d: dearer than the one before" % (i + 1)
		if i >= 2 and not row["cost"].keys().any(func(good): return DEEP.has(good)):
			return "level %d: needs a good of a deeper chain" % (i + 1)
		before = worth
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
