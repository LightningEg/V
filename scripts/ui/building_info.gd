extends RefCounted
## Owner, 2026-12-22: "when I open the build tab, I have no idea what things does ... what is the input, what
## is the output". What a building is for, what goes in, what comes out and how fast, in plain words, read
## straight from the content files, so the Build tab, the placing bar and the tapped building all agree with
## the game. Pure functions: nothing here changes the game.
const Content = preload("res://scripts/core/content.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const Comforts = preload("res://scripts/sim/sim_comforts.gd")
const STORES := ["depot", "warehouse"]

## How fast this town's machines and yards run (world_skills.gd keeps it): slower at the start, faster with skills.
static var pace := {"machines": 1.0, "alone": 1.0}

static func spec(content: Dictionary, kind: String) -> Dictionary:
	return Content.building(content, kind)

static func name_of(content: Dictionary, kind: String) -> String:
	return ProductionMap.building_name(content, kind)

## One sentence: what it is for.
static func about(content: Dictionary, kind: String) -> String:
	return str(spec(content, kind).get("about", ""))

## How to use it, step by step: [[picture, a few words]].
static func how(content: Dictionary, kind: String) -> Array:
	if spec(content, kind).has("how"):
		return spec(content, kind)["how"]
	var record := recipe(content, kind)
	if record.is_empty():
		return []
	if record.has("alone"):
		return [["cog", "Works by itself, nobody needed"], ["package", "Goods go into storage"]]
	return [["hauler", "Haulers bring what it needs"], ["cog", "Runs slowly by itself"], ["maker", "Faster with Makers, or you beside it"]]

## What a level has, as pictures with a number: [{icon | good, text}]. On the Build card and in the list of levels.
static func level_facts(content: Dictionary, kind: String, at: int) -> Array:
	var l := level(content, kind, at)
	var out: Array = []
	for id in spec(content, kind).get("recipes", []):
		var r := Content.recipe(content, str(id))
		if int(r.get("line", 0)) == at:
			out.append({"good": str(r["outputs"].keys()[0]), "text": "new"})
	var first := recipe(content, kind)
	if first.has("alone"):
		out.append({"good": str(first["outputs"].keys()[0]), "text": "%s a minute" % _number(alone_per_minute(first, at, level_speed(content, kind, at) * float(pace["alone"])))})
	elif float(l.get("auto", 0.0)) > 0.0:
		out.append({"icon": "cog", "text": "×%s" % _number(float(l["auto"]) * level_speed(content, kind, at))})
	for row in [["beds", "bed"], ["slots", "gatherer"], ["spots", "maker"], ["routes", "trader"], ["capacity", "package"]]:
		if int(l.get(row[0], 0)) > 0 and not (row[0] == "spots" and first.has("alone")):
			out.append({"icon": row[1], "text": str(int(l[row[0]]))})
	if l.has("range"):
		out.append({"icon": "target", "text": "%s m" % _number(float(l["range"]))})
		out.append({"icon": "swords", "text": str(int(l["damage"]))})
	if int(l.get("hp", 0)) > 0:
		out.append({"icon": "shield", "text": str(int(l["hp"]))})
	for good in supplies(content, kind, at) if str(spec(content, kind).get("role", "")) == "house" else {}:
		out.append({"good": str(good), "text": "−%d" % int(supplies(content, kind, at)[good])})
	return out

static func level(content: Dictionary, kind: String, at: int) -> Dictionary:
	var levels: Array = spec(content, kind).get("levels", [])
	return levels[at - 1] if at >= 1 and at <= levels.size() else {}

## The recipe a new building of this kind starts with ({} when it makes nothing).
static func recipe(content: Dictionary, kind: String) -> Dictionary:
	var recipes: Array = spec(content, kind).get("recipes", [])
	return Content.recipe(content, str(recipes[0])) if not recipes.is_empty() else {}

static func _number(value: float) -> String:
	return str(snappedf(value, 0.1)).trim_suffix(".0")

## How many units one Maker makes in a minute at normal speed.
static func per_minute(record: Dictionary) -> float:
	var out := 0
	for good in record.get("outputs", {}):
		out += int(record["outputs"][good])
	return 60.0 * float(out) / maxf(0.1, float(record.get("work_seconds", 1.0)))

## How much faster than usual everything in a building of this level runs (levels past the fifth).
static func level_speed(content: Dictionary, kind: String, at: int) -> float:
	return float(level(content, kind, at).get("speed", 1.0))

## What a building that needs nobody brings in a minute at a level; `faster` = the ground it stands on and its level's
## speed, `extra` = the Makers it is worth on top of its level (a skill, a part).
static func alone_per_minute(record: Dictionary, at: int, faster: float = 1.0, extra: float = 0.0) -> float:
	return per_minute(record) * (float(record["alone"][clampi(at, 1, record["alone"].size()) - 1]) + extra) * faster

## "6 wood a minute, on its own".
static func alone_words(content: Dictionary, good: String, amount: float) -> String:
	return "%s %s a minute, on its own" % [_number(amount), ProductionMap.good_name(content, good).to_lower()]

static func rate_line(content: Dictionary, kind: String, faster: float = 1.0) -> String:
	var record := recipe(content, kind)
	if record.is_empty():
		return ""
	var good := str(record["outputs"].keys()[0])
	if record.has("alone"):
		return alone_words(content, good, alone_per_minute(record, 1, faster * float(pace["alone"])))
	return "About %s %s a minute for each Maker" % [_number(per_minute(record) * float(pace["machines"])), ProductionMap.good_name(content, good).to_lower()]

## What a building without a recipe gives, for the Build card: "Holds 200 goods", "Beds for 4", ...
static func gives_line(content: Dictionary, kind: String, at: int = 1) -> String:
	var l := level(content, kind, at)
	match str(spec(content, kind).get("role", "")):
		"holder":
			return "Leave and take goods" if kind == "drop_point" else "Holds %d goods" % int(l["capacity"])
		"house":
			return "%d beds · %s" % [int(l["beds"]), _daily_words(content, kind, at)]
		"camp":
			return "%d Gatherer%s work%s around it" % [int(l["slots"]), "" if int(l["slots"]) == 1 else "s", "s" if int(l["slots"]) == 1 else ""]
		"market":
			return "%d Trader%s to the villages" % [int(l["routes"]), "" if int(l["routes"]) == 1 else "s"]
		"defence":
			if l.has("range"):
				var far := _number(float(l["range"]))
				match str(l.get("look", "shot")):
					"fire":
						return "Burns all within %s m · uses fuel" % far
					"shell":
						return "Hits a group %s m away · %d ammo a shot" % [far, int(l["rounds"])]
					"mortar":
						return "Blows up a group %s m away · uses powder" % far
				return "Shoots %s m far · uses ammo" % far
			return "Blocks attackers" if kind == "wall" else "Opens for your people only"
		"station":
			if recipe(content, kind).has("alone"):
				return alone_words(content, str(recipe(content, kind)["outputs"].keys()[0]), alone_per_minute(recipe(content, kind), at, level_speed(content, kind, at) * float(pace["alone"])))
			return "Work for %d Maker%s" % [int(l["spots"]), "" if int(l["spots"]) == 1 else "s"]
	return ""

## A tower in pictures and numbers: how far, how hard, whom it hits and what one shot takes. [] for a wall.
static func tower_facts(content: Dictionary, kind: String, at: int = 1) -> Array:
	var l := level(content, kind, at)
	if not l.has("range"):
		return []
	var out: Array = [{"icon": "target", "text": "%s m" % _number(float(l["range"]))}, {"icon": "swords", "text": str(int(l["damage"]))}]
	match str(l.get("look", "shot")):
		"fire":
			out.append({"icon": "hit-around", "text": "everybody"})
			out.append({"good": "fuel", "text": "1 fuel / %s s" % _number(float(l["bursts"]) * float(l["every"]))})
		"shell":
			out.append({"icon": "hit-around", "text": "a group"})
			out.append({"good": "ammo", "text": "%d ammo a shot" % int(l["rounds"])})
		"mortar":
			out.append({"icon": "hit-around", "text": "a group"})
			out.append({"good": "powder", "text": "1 powder / %d shots" % int(l["bursts"])})
		_:
			out.append({"icon": "crosshair", "text": "one"})
			out.append({"good": "ammo", "text": "%d ammo a shot" % int(l.get("rounds", 1))})
	return out

## What a house uses each day at a level.
static func supplies(content: Dictionary, kind: String, at: int = 1) -> Dictionary:
	var daily: Dictionary = content["tiers"].get("house_daily_supplies", {})
	return daily.get("shelter" if kind == "shelter" else "house_%d" % at, {})

## "4 food, 2 water a day", with goods used less often named with their days.
static func _daily_words(content: Dictionary, kind: String, at: int) -> String:
	var every: Dictionary = content["tiers"].get("house_supply_every_days", {})
	var daily: PackedStringArray = []
	var rare: PackedStringArray = []
	var goods := supplies(content, kind, at)
	for good in goods:
		var words := "%d %s" % [int(goods[good]), ProductionMap.good_name(content, str(good)).to_lower()]
		if int(every.get(good, 1)) > 1:
			rare.append("%s every %d days" % [words, int(every[good])])
		else:
			daily.append(words)
	return ", ".join(PackedStringArray([", ".join(daily) + " a day"]) + rare)

## "Who works here", so nobody builds a Sawmill and waits for it to run by itself.
static func worker_line(content: Dictionary, kind: String) -> String:
	match str(spec(content, kind).get("role", "")):
		"station":
			if recipe(content, kind).has("alone"):
				return "Needs no goods and nobody there"
			if float(level(content, kind, 1).get("auto", 0.0)) > 0.0:
				return "Slow by itself, faster with Makers"
			return "Level 1 needs a Maker, or you, to run it"
		"camp":
			return "Needs a Gatherer (People)"
		"market":
			return "Needs a Trader (People)"
		"defence":
			if not level(content, kind, 1).has("range"):
				return ""
			return "Its shooter comes with it" if kind == "guard_tower" else "Works by itself"
	return "Runs by itself" if kind == "drop_point" else ""

## Where a good comes from: "trees", "Sawmill", "berry bushes or Farm".
static func source_words(content: Dictionary, good: String, sim = null) -> String:
	var from: PackedStringArray = []
	for maker in ProductionMap.makers(content, good, sim):
		var place := str(maker["from"]) if maker["type"] == "gather" else name_of(content, str(maker["building"]))
		if not from.has(place): # two recipes of one machine
			from.append(place)
	return " or ".join(from) if not from.is_empty() else _other_source(content, good)

## A good no open recipe makes: "trade or Smelter with a skill".
static func _other_source(content: Dictionary, good: String) -> String:
	for r in content["recipes"]["recipes"]:
		if r.has("line") and r["outputs"].has(good):
			return "trade or a level %d %s" % [int(r["line"]), name_of(content, ProductionMap.building_for_station(content, str(r["station"])))]
		if r.has("skill") and r["outputs"].has(good):
			return "trade or %s with a skill" % name_of(content, ProductionMap.building_for_station(content, str(r["station"])))
	return "trade"

## What a good is for, short: "tools, metal · building and upgrades · houses" (`most` recipes at the most).
static func use_words(content: Dictionary, good: String, most: int = 3, sim = null) -> String:
	var made: PackedStringArray = []
	var parts: PackedStringArray = []
	for user in ProductionMap.users(content, good, sim):
		match str(user["type"]):
			"recipe":
				var word := "packs" if bool(user.get("gear", false)) else ProductionMap.good_name(content, str(user["product"])).to_lower()
				if made.size() < most and not made.has(word):
					made.append(word)
			"build":
				parts.append("building")
			"house":
				parts.append("houses, every day")
			"comfort":
				parts.append("homes that enjoy it")
			"heating":
				parts.append("winter heating")
			"trade":
				parts.append("selling")
	if not made.is_empty():
		parts.insert(0, "making " + ", ".join(made))
	if good == "slugs":
		parts.append("shots through shells and thick hides")
	return " · ".join(parts) if not parts.is_empty() else "keeping"

## What a level brings over the one before: "holds 350 (+150)", "2 Makers at once", ...
## For one that stands somewhere `faster` is its ground, season and part, `extra` what it is worth on top of its level.
static func gain_line(content: Dictionary, kind: String, at: int, faster: float = 1.0, extra: float = 0.0) -> String:
	var l := level(content, kind, at)
	var before := level(content, kind, at - 1)
	if l.is_empty() or before.is_empty():
		return ""
	var parts: PackedStringArray = []
	var first := recipe(content, kind)
	if first.has("alone"):
		parts.append("%s %s a minute (up from %s)" % [_number(alone_per_minute(first, at, faster * level_speed(content, kind, at), extra)), ProductionMap.good_name(content, str(first["outputs"].keys()[0])).to_lower(), _number(alone_per_minute(first, at - 1, faster * level_speed(content, kind, at - 1), extra))])
	for row in [["capacity", "holds %d goods (up from %d)"], ["beds", "beds for %d (up from %d)"], ["slots", "%d Gatherers (up from %d)"], ["spots", "%d Makers at once (up from %d)"], ["routes", "%d villages (up from %d)"], ["reach", "reaches %d m (up from %d m)"]]:
		if l.has(row[0]) and before.has(row[0]) and float(l[row[0]]) > float(before[row[0]]) and not (row[0] == "slots" and before.has("spots")):
			parts.append(str(row[1]) % [int(l[row[0]]), int(before[row[0]])])
	var own := float(l.get("auto", 0.0))
	var had_own := float(before.get("auto", 0.0))
	if own > had_own and not first.has("alone"):
		parts.insert(0, "runs by itself" if had_own <= 0.0 else "runs %s× as fast by itself" % _number(own / minf(1.0, had_own)))
	var pace := level_speed(content, kind, at)
	if pace > level_speed(content, kind, at - 1) and not first.has("alone"):
		parts.insert(0, "%d%% faster" % roundi((pace / level_speed(content, kind, at - 1) - 1.0) * 100.0))
	for id in spec(content, kind).get("recipes", []):
		var opened := Content.recipe(content, str(id))
		if int(opened.get("line", 0)) == at:
			parts.insert(1 if first.has("alone") else 0, "also makes " + ProductionMap.good_name(content, str(opened["outputs"].keys()[0])).to_lower())
	if str(spec(content, kind).get("role", "")) == "defence":
		if float(l.get("range", 0)) > float(before.get("range", 0)):
			parts.append(("burns %s m around, hotter" if str(l.get("look", "")) == "fire" else "shoots %s m far, harder and faster") % _number(float(l["range"])))
		parts.append("much stronger")
	if str(spec(content, kind).get("role", "")) == "house":
		var more: PackedStringArray = []
		var had := supplies(content, kind, at - 1)
		for good in supplies(content, kind, at):
			if not had.has(good):
				more.append(ProductionMap.good_name(content, str(good)).to_lower())
		if l.get("tier", "") != before.get("tier", ""):
			parts.append("its people become %s" % str(l["tier"]).capitalize())
		if not more.is_empty():
			parts.append("also needs " + ", ".join(more))
		var nice: PackedStringArray = []
		var before_nice := Comforts.goods_at(content, kind, at - 1)
		for good in Comforts.goods_at(content, kind, at):
			if not before_nice.has(good):
				nice.append(ProductionMap.good_name(content, str(good)).to_lower())
		if not nice.is_empty():
			parts.append("enjoys " + ", ".join(nice))
	return " · ".join(parts) if not parts.is_empty() else "works better"

## Tapping a good on the top bar: how much, what is held back, made and used, where it comes from, what it is for.
static func good_lines(sim, good: String, held: Dictionary) -> Array:
	var content: Dictionary = sim.config["content"]
	var stock := int(sim.inventory.stock_snapshot().get(good, 0))
	var spend: int = sim.inventory.available(good)
	var out: Array = []
	var kept: PackedStringArray = []
	if int(held.get("reserve", 0)) > 0:
		kept.append("%d kept as the town's reserve" % int(held["reserve"]))
	if int(held.get("sites", 0)) > 0:
		kept.append("%d promised to building sites" % int(held["sites"]))
	out.append("%d in storage" % stock + (" · %d free to spend" % spend if spend != stock else ""))
	if not kept.is_empty():
		out.append(" · ".join(kept))
	var row: Dictionary = sim.facts.good_row(good)
	if float(row["made_per_day"]) > 0.0 or float(row["used_per_day"]) > 0.0:
		var pace := "Each day: %s made, %s used" % [_number(float(row["made_per_day"])), _number(float(row["used_per_day"]))]
		if float(row["used_per_day"]) > float(row["made_per_day"]):
			pace += " · lasts %s days" % _number(maxf(0.0, sim.facts.food_days() if good == "food" else float(row["cover_days"])))
		out.append(pace)
	var from: PackedStringArray = []
	for maker in ProductionMap.makers(content, good, sim):
		var place := str(maker.get("from", ""))
		if maker["type"] != "gather":
			var standing: int = sim.settlement.building_count(str(maker["building"]))
			place = "%s (%s)" % [name_of(content, str(maker["building"])), "you have %d" % standing if standing > 0 else "not built yet"]
		if not from.has(place):
			from.append(place)
	out.append("Get it from: " + (" or ".join(from) if not from.is_empty() else _other_source(content, good)))
	out.append("Used for: " + use_words(content, good, 3, sim))
	return out
