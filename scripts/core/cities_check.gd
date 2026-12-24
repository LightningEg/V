extends RefCounted
## Checks data/cities.json (the town beyond the pass, its lands, what founding it takes, the convoy) when the game loads.
const Combat = preload("res://scripts/core/combat_check.gd")
const Valley = preload("res://scripts/core/valley.gd")
const TYPES := ["forest", "scrap", "farm", "open"]
const WHOLE := {"wood": 40, "scrap": 40, "food": 40}
const CONVOY := {"load": [1, 200], "speed": [0.5, 20.0], "gorge": [1.0, 120.0], "there": [0.0, 300.0], "wait": [0.5, 120.0], "least": [1, 200], "enough": [1, 2000], "share": [1, 100]}

static func _amounts(table: Variant, goods: Dictionary, least: int) -> bool:
	return table is Dictionary and table.keys().all(func(good): return goods.has(good) and goods[good]["ledger"] and Combat._num(table[good], least, 9999) and float(table[good]) == floorf(float(table[good])))

static func problem(content: Dictionary, goods: Dictionary) -> String:
	var data: Dictionary = content["cities"]
	if not data.get("cities") is Dictionary or data["cities"].size() != 1:
		return "cities: one town beyond the pass"
	var kinds: Array = content["buildings"]["buildings"].map(func(b): return b["id"])
	var traits: Dictionary = content["land"]["traits"]
	for id in data["cities"]:
		var c: Variant = data["cities"][id]
		if not c is Dictionary or not ["name", "hq", "about", "no_reason"].all(func(key): return c.get(key) is String and c[key] != ""):
			return "cities.%s: name, hq, about and no_reason" % id
		if not c.get("pass") is Array or c["pass"].size() != 2 or not Valley.valid_section(Vector2i(int(c["pass"][0]), int(c["pass"][1]))) or Valley.is_home(Vector2i(int(c["pass"][0]), int(c["pass"][1]))):
			return "cities.%s: pass" % id
		if not c.get("never") is Array or not c["never"].all(func(kind): return kinds.has(kind)):
			return "cities.%s: never" % id
		if not c.get("mix") is Dictionary or not c["mix"].keys().all(func(type): return TYPES.has(type) and _amounts(c["mix"][type], goods, 0)) or not _amounts(c.get("beside"), goods, 0):
			return "cities.%s: mix and beside" % id
		if not c.get("regions") is Array:
			return "cities.%s: regions" % id
		var seen := {}
		var home := 0
		for r in c["regions"]:
			if not r is Dictionary or not ["id", "name"].all(func(key): return r.get(key) is String and r[key] != "") or seen.has(r["id"]) or not str(r["id"]).left(3) in ["sh_", "so_"] or not r.get("type") in TYPES:
				return "cities.%s.regions: id (sh_ at home, so_ further out), name and type" % id
			seen[r["id"]] = true
			home += 1 if str(r["id"]).begins_with("sh_") else 0
			if not traits.has(r.get("trait")) or not traits[r["trait"]]["types"].has(r["type"]):
				return "cities.%s.regions.%s: a trait of its type" % [id, r["id"]]
			for key in WHOLE:
				if not Combat._num(r.get(key, 0), 0, WHOLE[key]):
					return "cities.%s.regions.%s: %s" % [id, r["id"], key]
		var lands := Valley.all_sections().size() - 1
		if home < 8 or seen.size() - home < lands - 8:
			return "cities.%s.regions: 8 at home and %d further out" % [id, lands - 8]
	var found: Variant = data.get("found")
	if not found is Dictionary or not Combat._num(found.get("people"), 3, 3) or not found.get("tier") in load("res://scripts/core/content.gd").TIER_IDS or not _amounts(found.get("cart"), goods, 1):
		return "cities.found: 3 people (as many as a new town has), tier and cart"
	if not data.get("books") is Dictionary or not Combat._num(data["books"].get("every"), 1.0, 120.0) or not Combat._num(data["books"].get("days"), 1, 5):
		return "cities.books: every and days"
	if not data.get("convoy") is Dictionary:
		return "cities: convoy"
	for key in CONVOY:
		if not Combat._num(data["convoy"].get(key), CONVOY[key][0], CONVOY[key][1]):
			return "cities.convoy: " + key
	if not data.get("keeps") is Dictionary or not data["keeps"].keys().all(func(city): return (city == "" or data["cities"].has(city)) and _amounts(data["keeps"][city], goods, 0)):
		return "cities.keeps: city and goods"
	return ""
