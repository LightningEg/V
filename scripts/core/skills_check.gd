extends RefCounted
## Checks data/skills.json when the game loads.
const Content = preload("res://scripts/core/content.gd")
const BRANCHES := ["make", "gather", "fight", "trade"]
const GIFT_KINDS := ["ember", "acorn", "sunflower", "any"]
const ROWS := 4

static func _count(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and fmod(float(v), 1.0) == 0.0 and int(v) >= lo and int(v) <= hi

static func problem(content: Dictionary) -> String:
	var data: Dictionary = content["skills"]
	if not data.get("levels") is Dictionary or not data.get("gift") is Dictionary or not data.get("perks") is Array or not _count(data.get("coin_rate"), 1, 20):
		return "skills: needs levels, gift, coin_rate and perks"
	for branch in BRANCHES:
		var steps: Variant = data["levels"].get(branch)
		if not steps is Array or steps.size() != ROWS or not data["gift"].get(branch) in GIFT_KINDS:
			return "skills.%s: needs %d levels and a gift" % [branch, ROWS]
		var last := 0
		for step in steps:
			if not _count(step, last + 1, 100000000):
				return "skills.%s: levels must rise" % branch
			last = int(step)
	var goods := {}
	for g in content["goods"]["goods"]:
		if g["ledger"]:
			goods[g["id"]] = true
	var perks := {}
	for p in data["perks"]:
		if not p is Dictionary or not p.get("id") is String or perks.has(p["id"]):
			return "skills: bad or duplicate id"
		perks[p["id"]] = p
	var row_four := {}
	for id in perks:
		var p: Dictionary = perks[id]
		if not p.get("branch") in BRANCHES or not _count(p.get("tier"), 1, ROWS) or not (p.get("col") is float or p.get("col") is int) or not p.get("needs") is Array or not p.get("cost") is Dictionary or not _count(p.get("gifts"), 0, 9) or not p.get("icon") is String:
			return "skills.%s: branch, tier, col, icon, needs, cost and gifts" % id
		if not p.get("name") is String or p["name"].is_empty() or p["name"].length() > 14 or not p.get("text") is String or p["text"].is_empty() or p["text"].split(" ", false).size() > 8:
			return "skills.%s: a name of 14 letters and a text of 8 words at most" % id
		if p["needs"].is_empty() != (int(p["tier"]) == 1):
			return "skills.%s: only the first row needs nothing" % id
		for need in p["needs"]:
			if not perks.has(need) or perks[need]["branch"] != p["branch"] or int(perks[need]["tier"]) != int(p["tier"]) - 1 or absf(float(perks[need]["col"]) - float(p["col"])) > 1.0:
				return "skills.%s: %s must be a neighbour in the row below" % [id, str(need)]
		if p["cost"].is_empty():
			return "skills.%s: needs a price" % id
		for good in p["cost"]:
			if not goods.has(good) or not _count(p["cost"][good], 1, 60):
				return "skills.%s: bad price good %s" % [id, str(good)]
		var twin: Variant = p.get("twin", "")
		if twin != "" and (not perks.has(twin) or perks[twin].get("twin", "") != id or perks[twin]["branch"] == p["branch"] or perks[twin].get("recipes", []) != p.get("recipes", [])):
			return "skills.%s: a twin points back, from another branch, with the same recipes" % id
		if int(p["tier"]) == ROWS:
			row_four[p["branch"]] = int(row_four.get(p["branch"], 0)) + 1
	for branch in BRANCHES:
		if int(row_four.get(branch, 0)) != 2:
			return "skills.%s: the last row is a choice of two" % branch
	return _recipe_problem(content, perks)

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
		if not b.get("recipes", []).is_empty() and Content.recipe(content, b["recipes"][0]).has("skill"):
			return "buildings.%s: the first recipe must need no skill" % b["id"]
	return ""
