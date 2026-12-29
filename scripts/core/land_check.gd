extends RefCounted
## Checks data/land.json (the lands of a run, their special places, what you arrive with) when the game loads.
const Combat = preload("res://scripts/core/combat_check.gd")
const Valley = preload("res://scripts/core/valley.gd")
const TYPES := ["forest", "scrap", "farm", "open"]
const TAGS := ["farmland", "meadow", "hills", "vents"]
const WHOLE := {"wood": 40, "scrap": 40, "food": 40, "store": 200}
## What one land adds for the whole town: shares, or a number for units and room.
const TRAIT := {"units": [1, 3], "regrow": [0.01, 2.0], "chance": [0.01, 0.5], "faster": [0.01, 1.0], "cheaper": [0.01, 0.5], "room": [1, 200], "reach": [0.01, 0.6]}
const PLACE := {"every": [1, 100], "faster": [0.01, 1.0], "cheaper": [0.01, 0.5], "pays": [1.0, 2.0], "price": [0.3, 1.0], "ammo": [0, 200], "coins": [0, 1000]}

static func _words(row: Dictionary, keys: Array) -> bool:
	return keys.all(func(key): return row.get(key) is String and row[key] != "")

static func _sorted(list: Array) -> Array:
	var out := list.duplicate()
	out.sort()
	return out

static func _gift(row: Dictionary, content: Dictionary, goods: Dictionary) -> bool:
	if row.has("goods") and not Combat._cost(row["goods"], goods):
		return false
	var gear: Dictionary = content["combat"]
	return row.get("items", []) is Array and row.get("items", []).all(func(kind): return gear["weapons"].has(kind) or gear["armour"].has(kind) or gear["shoes"].has(kind))

static func problem(content: Dictionary, goods: Dictionary) -> String:
	var data: Dictionary = content["land"]
	if not data.get("regions") is Array or not data.get("places") is Dictionary or not data.get("arrivals") is Array or data["arrivals"].is_empty() or not data.get("home_mixes") is Array or data["home_mixes"].is_empty() or not data.get("outer") is Dictionary:
		return "land: regions, places, arrivals, home_mixes and outer"
	if not data.get("traits") is Dictionary:
		return "land: traits"
	for id in data["traits"]:
		var t: Variant = data["traits"][id]
		if not t is Dictionary or not _words(t, ["icon", "text"]) or not t.get("types") is Array or not t["types"].all(func(type): return TYPES.has(type)):
			return "land.traits.%s: icon, text and types" % id
		for key in TRAIT:
			if t.has(key) and not Combat._num(t[key], TRAIT[key][0], TRAIT[key][1]):
				return "land.traits.%s: %s" % [id, key]
		if (t.has("find") and (not goods.has(t["find"]) or not t.has("chance"))) or (["faster", "units", "regrow", "chance"].any(func(k): return t.has(k)) and not t.get("kinds") is Array) or not TAGS.has(t.get("tag", "hills")):
			return "land.traits.%s: what it does" % id
	var seen := {}
	var pool := {}
	for r in data["regions"]:
		if not r is Dictionary or not _words(r, ["id", "name", "text"]) or seen.has(r["id"]) or not r.get("type") in TYPES or not str(r["id"]).left(2) in ["h_", "o_", "r_"]:
			return "land.regions: id (h_ at home, o_ further out, r_ in the outermost ring), name, type and text"
		seen[r["id"]] = true
		if not r.get("tags", []).all(func(tag): return TAGS.has(tag)) or not r.get("bonus", "wood") in ["wood", "scrap", "food"]:
			return "land.regions.%s: tags and bonus" % r["id"]
		if not data["traits"].has(r.get("trait")) or not data["traits"][r["trait"]]["types"].has(r["type"]) or r["text"] != data["traits"][r["trait"]]["text"]:
			return "land.regions.%s: a trait of its type, and its text" % r["id"]
		for key in WHOLE:
			if not Combat._num(r.get(key, 0), 0, WHOLE[key]):
				return "land.regions.%s: %s" % [r["id"], key]
		var key := "%s%s%s" % [str(r["id"]).left(2), r["type"], "+" if r.has("bonus") and r["type"] != "farm" else ""]
		pool[key] = int(pool.get(key, 0)) + 1
		if r["type"] == "open" and r.has("tags"):
			pool[key + " stony"] = int(pool.get(key + " stony", 0)) + 1
	for mix in data["home_mixes"]:
		if not mix is Dictionary or not ["forest", "scrap", "farm"].all(func(type): return Combat._num(mix.get(type), 1, 4)) or mix["forest"] + mix["scrap"] + mix["farm"] > 7:
			return "land.home_mixes: forest, scrap and farm of the 8 sections round HQ, one open at least"
		if pool.get("h_forest+", 0) < 1 or pool.get("h_scrap+", 0) < 1 or pool.get("h_forest", 0) < mix["forest"] - 1 or pool.get("h_scrap", 0) < mix["scrap"] - 1 or pool.get("h_farm", 0) < mix["farm"] or pool.get("h_open stony", 0) < 1 or pool.get("h_open", 0) - pool.get("h_open stony", 0) < 7 - mix["forest"] - mix["scrap"] - mix["farm"]:
			return "land.regions: too few home sections"
	for part in [["outer", "o_", Valley.old_sections().size() - 9], ["rim", "r_", Valley.new_sections().size()]]:
		var least := 0
		var most := 0
		var lands: int = part[2]
		for type in TYPES:
			var span: Variant = data[part[0]].get(type) if data.get(part[0]) is Dictionary else null
			if not span is Array or span.size() != 2 or not Combat._num(span[0], 1, lands) or not Combat._num(span[1], span[0], lands) or pool.get(part[1] + type, 0) < span[1]:
				return "land.%s.%s: least and most, with a region for each" % [part[0], type]
			least += int(span[0])
			most += int(span[1])
		if least > lands or most < lands or pool.get(part[1] + "open stony", 0) < 2:
			return "land.%s: %d sections, two stony open ones at least" % [part[0], lands]
	if not data.get("rim_finds") is Dictionary or not Combat._num(data.get("rim_regrow"), 1, 4) or not Combat._num(data.get("places_rim"), 0, 6):
		return "land: rim_finds, rim_regrow and places_rim"
	for type in TYPES:
		var finds: Variant = data["rim_finds"].get(type)
		if not finds is Dictionary or not finds.keys().all(func(good): return goods.has(good) and goods[good]["ledger"] and Combat._num(finds[good], 0.0001, 0.2)):
			return "land.rim_finds.%s: goods and how often" % type
	for id in data["places"]:
		var p: Variant = data["places"][id]
		if not p is Dictionary or not _words(p, ["name", "icon", "text"]) or not p.get("when") in ["own", "find"] or not p.get("types") is Array or p["types"].is_empty() or not p["types"].all(func(type): return TYPES.has(type)):
			return "land.places.%s: name, icon, text, when and types" % id
		for key in PLACE:
			if p.has(key) and not Combat._num(p[key], PLACE[key][0], PLACE[key][1]):
				return "land.places.%s: %s" % [id, key]
		if not _gift(p, content, goods) or (p.has("good") and not goods.has(p["good"])) or (p.has("every") and not p.has("good")) or (p.has("faster") and not p.get("kinds") is Array) or not TAGS.has(p.get("tag", "hills")):
			return "land.places.%s: what it gives" % id
		if (p.has("guard") and (not content["combat"]["guards"].has(p["guard"]) or not p.has("price"))) or (p.has("building") and not content["buildings"]["buildings"].any(func(b): return b["id"] == p["building"])):
			return "land.places.%s: guard with price, or building" % id
	var count: Variant = data.get("places_outer")
	if not count is Array or count.size() != 2 or not Combat._num(count[0], 2, 20) or not Combat._num(count[1], count[0], 20) or not data.get("places_home") is Array or data["places_home"].is_empty() or not data["places_home"].all(func(n): return Combat._num(n, 1, 8)) or not Combat._num(data.get("seen_at"), 3, 40) or not Combat._num(data.get("found_at"), 1, 6):
		return "land: places_home, places_outer, seen_at and found_at"
	var one: Variant = data.get("one_land")
	if not one is Dictionary or not Combat._num(one.get("price"), 0.1, 2) or not Combat._num(one.get("danger"), 0.1, 1):
		return "land.one_land: price 0.1-2, danger 0.1-1"
	var steps: Variant = data.get("steps")
	if not steps is Dictionary or not steps.get("at") is Array or steps["at"].is_empty() or not steps["at"].all(func(n): return Combat._num(n, 1, 60)) or steps["at"] != _sorted(steps["at"]) or not Combat._num(steps.get("work"), 0.01, 0.2):
		return "land.steps: at (rising numbers of lands) and work 0.01-0.2"
	var bonus: Variant = data.get("bonus")
	if not bonus is Dictionary or not Combat._num(bonus.get("share"), 0, 1) or not bonus.get("likes") is Dictionary or not TYPES.all(func(type): return bonus["likes"].get(type) is Dictionary and not bonus["likes"][type].is_empty() and bonus["likes"][type].keys().all(func(id): return data.get("jobs", {}).has(id) and Combat._num(bonus["likes"][type][id], 1, 100))):
		return "land.bonus: share 0-1 and what each kind of land likes"
	if not data.get("jobs") is Dictionary or data["jobs"].size() < 2:
		return "land.jobs"
	for id in data["jobs"]:
		var job: Variant = data["jobs"][id]
		if not job is Dictionary or not ["icon", "name", "text"].all(func(k): return job.get(k) is String) or not ["faster", "regrow", "cheaper", "beds", "store", "reach", "hit"].all(func(k): return not job.has(k) or (job[k] is float and job[k] > 0.0)) or not job.get("brings") is Dictionary:
			return "land.jobs.%s: icon, name, text, figures and brings" % id
		for row in ["more", "raise"]: # what a level adds, and what the first one costs
			if not job.get(row) is Dictionary or job[row].is_empty() or not job[row].keys().all(func(k): return job.has(k) if row == "more" else goods.has(k)) or not job[row].values().all(func(n): return Combat._num(n, 0.01, 100)):
				return "land.jobs.%s.%s" % [id, row]
		for kinds in job["brings"].values():
			if not kinds is Array or not kinds.all(func(k): return content["buildings"]["buildings"].any(func(b): return b["id"] == k)):
				return "land.jobs.%s: brings unknown buildings" % id
	for a in data["arrivals"]:
		if not a is Dictionary or not _words(a, ["id", "text"]) or not _gift(a, content, goods) or not Combat._num(a.get("coins", 0), 0, 1000) or not Combat._num(a.get("ammo", 0), 0, 30):
			return "land.arrivals: id, text and what it gives"
	return ""
