extends RefCounted
## Checks data/combat.json (items, enemies, guards, attacks) and the guard tower's levels when the game loads.
const Moves = preload("res://scripts/sim/sim_moves.gd")
const LOOKS := ["slash", "thrust", "smash", "spread", "shot", "pierce", "blast"]
const ATTACKS := ["", "lob", "slam", "quake", "leap", "hook", "grab", "burst", "howl", "charge"]
## Those that come down on a place that is shown before.
const ON_PLACE := ["lob", "slam", "quake", "leap", "hook", "burst", "howl", "charge"]
const TOWER_LOOKS := ["shot", "shell", "fire", "mortar"]
const TOWER := {"range": [2.0, 30.0], "damage": [1.0, 500.0], "every": [0.1, 10.0]}

static func _num(v: Variant, lo: float, hi: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi

static func _cost(v: Variant, goods: Dictionary) -> bool:
	return v is Dictionary and not v.is_empty() and v.keys().all(func(good): return goods.has(good) and goods[good]["ledger"] and _num(v[good], 1, 200) and fmod(float(v[good]), 1.0) == 0.0)

static func _figures(row: Variant, ranges: Dictionary) -> String:
	if not row is Dictionary:
		return "a record"
	for key in ranges:
		if not _num(row.get(key), ranges[key][0], ranges[key][1]):
			return key
	return ""

static func problem(content: Dictionary, goods: Dictionary) -> String:
	var data: Dictionary = content["combat"]
	var bad := ""
	for part in ["hero", "people", "weapons", "armour", "shoes", "enemies", "guards", "structures", "raids"]:
		if not data.get(part) is Dictionary:
			return "combat: missing " + part
	for id in data["weapons"]:
		var w: Dictionary = data["weapons"][id]
		bad = _figures(w, {"damage": [1, 500], "reach": [0.5, 20], "arc": [0, 360], "windup": [0.02, 2], "recover": [0.05, 5], "ammo": [0, 5], "push": [0, 6], "wear": [1, 5000]})
		if bad != "" or not LOOKS.has(w.get("look")) or not w.get("name") is String or not w.get("icon") is String or not w.get("guard") is bool or not _cost(w.get("cost"), goods):
			return "combat.weapons.%s: %s" % [id, bad if bad != "" else "look, name, icon, guard and cost"]
		if w["look"] == "blast" and (not _num(w.get("splash"), 0.3, 6) or not _num(w.get("powder"), 1, 5) or w["guard"]):
			return "combat.weapons.%s: a blast has splash and powder, and is not for guards" % id
		bad = Moves.problem(w)
		if bad != "":
			return "combat.weapons.%s.%s" % [id, bad]
		if not w.get("forms") is Dictionary or w["forms"].size() != 2 or not w["forms"].has("big") or not w["forms"].has("crowd"):
			return "combat.weapons.%s.forms: big and crowd" % id
		for form in w["forms"]:
			var f: Dictionary = w["forms"][form]
			bad = _figures(f.merged({"damage": 1}), {"damage": [0.2, 4]})
			if bad != "" or not f.get("name") is String or not f.get("text") is String or not f.get("cost") is Dictionary or f["cost"].is_empty() or not f["cost"].keys().all(func(m): return content["nests"]["materials"].has(m) and _num(f["cost"][m], 1, 99)) or (f.has("look") and not LOOKS.has(f["look"])) or (f.has("ammo") and not _num(f["ammo"], 1, 5)):
				return "combat.weapons.%s.forms.%s: name, text, cost in materials and its figures" % [id, form]
		if w.has("marks") and (not w["marks"] is Array or w["marks"].size() != 2 or not w["marks"].all(func(c): return _cost(c, goods))):
			return "combat.weapons.%s.marks: what its two marks cost" % id
		if w.has("gathers") and (not w["gathers"] is Dictionary or not w["gathers"].keys().all(func(good): return good in ["wood", "scrap", "food"] and _num(w["gathers"][good], 0.01, 1))):
			return "combat.weapons.%s.gathers: a raw good and how much faster at each mark" % id
	bad = _figures(data.get("powder"), {"speed": [4, 40], "least": [0.1, 1], "most": [0.3, 2], "beat": [0.1, 2], "burn": [1, 100], "most_fires": [1, 20]})
	if bad == "":
		bad = _figures(data["powder"].get("mine"), {"damage": [1, 1000], "wide": [0.5, 6], "out": [1, 12], "apart": [0, 12], "lay": [0.5, 60], "leaves": [0, 100]})
	if bad != "":
		return "combat.powder: " + bad
	for part in ["armour", "shoes"]:
		for id in data[part]:
			var item: Dictionary = data[part][id]
			bad = _figures(item, {"wear": [1, 5000], "block" if part == "armour" else "speed": [0.01, 0.9] if part == "armour" else [1.0, 1.6]})
			if bad != "" or not item.get("name") is String or not item.get("icon") is String or not _cost(item.get("cost"), goods):
				return "combat.%s.%s: %s" % [part, id, bad if bad != "" else "name, icon and cost"]
	var marks: Variant = data.get("marks")
	if not marks is Array or marks.size() != 2 or not marks.all(func(m): return _figures(m, {"damage": [1.01, 10], "wear": [1, 10]}) == "" and _cost(m.get("cost"), goods)) or marks[1]["damage"] <= marks[0]["damage"]:
		return "combat.marks: two, each with damage, wear and cost"
	if not data.get("forms") is Dictionary or _figures(data["forms"], {"mark": [2, 3], "coins": [1, 1000]}) != "":
		return "combat.forms: from which mark, and the coins for one missing material"
	bad = _figures(data.get("marks_on"), {"damage": [0.01, 2], "wear": [0, 2], "dearer": [1.01, 3]})
	if bad != "" or not data["marks_on"].get("weapons") is Array or not data["marks_on"]["weapons"].all(func(id): return data["weapons"].has(id)) or not _cost(data["marks_on"].get("cost"), goods):
		return "combat.marks_on: weapons, cost and " + bad
	if not data["enemies"].has("walker") or float(data["enemies"]["walker"].get("from", 1)) != 0.0:
		return "combat.enemies: walkers come from the start"
	for id in data["enemies"]:
		bad = _figures(data["enemies"][id], {"hp": [1, 20000], "speed": [0.2, 8], "damage": [1, 500], "reach": [0.5, 12], "windup": [0.05, 5], "recover": [0.05, 5], "radius": [0.1, 2], "height": [0.5, 5], "points": [1, 50], "from": [0, 600]})
		if bad != "":
			return "combat.enemies.%s: %s" % [id, bad]
		var e: Dictionary = data["enemies"][id]
		var attack: Variant = e.get("attack", "")
		if not e.get("name") is String or not attack is String or not ATTACKS.has(attack) or (attack in ON_PLACE and not _num(e.get("blast"), 0.3, 6)) or (attack == "grab" and not _num(e.get("grabs"), 1, 100)) or not _num(e.get("shots", 1), 1, 3) or not _num(e.get("front", 1.0), 0, 1):
			return "combat.enemies.%s: name, attack, blast, grabs, shots and front" % id
		if not _num(e.get("lunge", 0), 0, 3) or not _num(e.get("lead", 0), 0, 1.5) or not _num(e.get("stays", 0), 0, 10) or (e.has("stays") and not _num(e.get("burn"), 1, 100)):
			return "combat.enemies.%s: lunge, lead, stays and burn" % id
		if not _num(e.get("crust", 0), 0, 20) or e.has("crust") and (bool(e.get("boss", false)) or data["hides"]["kinds"].has(id)):
			return "combat.enemies.%s: crust, 0 to 20 close blows, not for a boss and not with a thick hide" % id
		var turns: Variant = e.get("turns", [])
		if not turns is Array or turns.size() > 3 or not turns.all(func(t): return _figures(t, {"blast": [0.3, 8], "reach": [0.5, 12], "windup": [0.3, 5], "recover": [0.05, 5]}) == "" and t.get("attack") in ["lob", "slam", "quake", "charge", "hook"] and _num(t.get("near", 1), 0.5, 12) and _num(t.get("shots", 1), 1, 3) and _num(t.get("lead", 0), 0, 1.5) and (t["attack"] != "quake" or (_num(t.get("hole"), 0.5, 7) and float(t["hole"]) < float(t["blast"]) - 0.5))):
			return "combat.enemies.%s: turns" % id
		var brood: Variant = e.get("brood")
		if brood != null and (not brood is Dictionary or not data["enemies"].has(brood.get("kind")) or not _num(brood.get("each"), 1, 6) or not brood.get("at") is Array or brood["at"].size() > 5 or not brood["at"].all(func(part): return _num(part, 0.05, 0.95))):
			return "combat.enemies.%s: brood" % id
	if not data["enemies"].values().any(func(e): return bool(e.get("boss", false)) and not e.has("only")):
		return "combat.enemies: at least one boss"
	bad = load("res://scripts/sim/sim_hides.gd").problem(data.get("hides"), data)
	if bad != "":
		return bad
	bad = load("res://scripts/sim/sim_fits.gd").problem(data.get("fits"), data)
	if bad != "":
		return bad
	for id in data["weapons"]:
		bad = load("res://scripts/sim/sim_habits.gd").problem(data["weapons"][id])
		if bad != "":
			return "combat.weapons.%s.%s" % [id, bad]
	var villages: Array = content["neighbors"]["neighbors"].map(func(n): return n["id"])
	for id in data["guards"]:
		var g: Dictionary = data["guards"][id]
		bad = _figures(g, {"hp": [1, 5000], "speed": [0.5, 8], "reach": [0.1, 4], "damage": [0.05, 5], "strength": [1, 50]})
		if bad != "" or not g.get("name") is String or not g.get("text") is String or not g.get("icon") is String or not _cost(g.get("cost"), goods) or (g.has("first_cost") and not _cost(g["first_cost"], goods)) or not _num(g.get("coins", 0), 0, 10000):
			return "combat.guards.%s: %s" % [id, bad if bad != "" else "name, text, icon, cost and coins"]
		if not bool(data["weapons"].get(g.get("gun"), {}).get("guard", false)) or (g.has("from") and not villages.has(g["from"])):
			return "combat.guards.%s: a gun guards may carry, from a known village" % id
	for id in data["structures"]:
		if not _num(data["structures"][id], 0, 100000):
			return "combat.structures.%s" % id
	bad = _figures(data["structures"], {"default": [1, 100000], "hq": [1, 100000], "level": [0, 5], "mend": [0.001, 1]})
	if bad != "":
		return "combat.structures: " + bad
	bad = _figures(data["raids"], {"first": [30, 36000], "every": [30, 36000], "every_luck": [0, 3600], "luck": [0, 0.9], "base": [1, 1000], "per_minute": [0, 100], "per_land": [0, 100], "per_land_2": [0, 10], "fresh_land": [0, 100], "fresh_seconds": [1, 36000], "most_units": [1, 100], "spawn_gap": [0.05, 10], "sight": [0.5, 30], "distance": [4, 40], "patience": [30, 3600], "bored": [20, 3600], "bored_per_point": [0, 100], "pushes": [1, 10], "push_units": [1, 100], "push_gap": [0, 120], "push_soon": [0, 120], "coins_per_point": [0, 100], "early_coins": [0, 1000], "start_ammo": [0, 500], "boss_every": [2, 100], "boss_escort": [0, 3], "boss_growth": [0, 1], "breather": [0, 600], "breather_most": [0, 3600], "pay_per_point": [0.1, 100], "pay_boss": [1, 10], "pay_again": [0, 5], "pay_here": [1, 10], "help_coins": [1, 10000], "help_per_point": [0, 100], "help_most": [0, 10], "ammo_lot": [1, 200], "ammo_coins": [1, 1000]})
	if bad != "":
		return "combat.raids: " + bad
	var crowd: Variant = data["raids"].get("crowd")
	if not crowd is Dictionary or _figures(crowd, {"most": [1, 80], "hp": [0.1, 2], "damage": [0.1, 2]}) != "" or not crowd.get("of") is Array or not crowd["of"].all(func(k): return data["enemies"].has(k) and not bool(data["enemies"][k].get("boss", false))) or not crowd.get("from") is Array or crowd["from"].size() > 5 or not crowd["from"].all(func(at): return _num(at, 1, 100)):
		return "combat.raids: crowd"
	var danger: Variant = data["raids"].get("danger")
	if not danger is Dictionary:
		return "combat.raids: danger"
	bad = _figures(danger, {"every": [30, 36000], "top": [2, 100], "tougher": [0, 2], "more": [0, 2], "hurts": [0, 1], "bands": [0, 1], "relief": [0, 100], "slower": [0.01, 1], "old_save": [1, 100], "two_sides": [1, 100], "two_bosses": [1, 100], "always_boss": [1, 100]})
	if bad != "":
		return "combat.raids.danger: " + bad
	if not danger.get("kinds") is Dictionary or not danger["kinds"].keys().all(func(k): return data["enemies"].has(k) and _num(danger["kinds"][k], 1, float(danger["top"]))):
		return "combat.raids.danger: kinds"
	var packs: Variant = data["raids"].get("packs")
	if not packs is Array or not packs.all(func(p): return p is Dictionary and _num(p.get("weight"), 0.01, 10) and p.get("kinds") is Array and not p["kinds"].is_empty() and p["kinds"].all(func(k): return data["enemies"].has(k) and not bool(data["enemies"][k].get("boss", false)))) or not packs.any(func(p): return p["kinds"].size() == 1 and float(data["enemies"][p["kinds"][0]]["points"]) == 1.0 and float(data["enemies"][p["kinds"][0]]["from"]) == 0.0):
		return "combat.raids.packs: known enemies and a weight, one of them alone for one point from the start"
	var bands: Variant = data["raids"].get("bands")
	if not bands is Dictionary:
		return "combat.raids: bands"
	bad = _figures(bands, {"after_claim": [5, 600], "lands_per_more": [1, 36], "more_most": [0, 3], "sooner_per_land": [0, 1], "first": [30, 36000], "least": [20, 36000], "most": [20, 36000], "rest": [0, 3600], "stay": [10, 3600], "breaks": [0, 5], "coins": [0, 100]})
	if bad != "" or float(bands["most"]) < float(bands["least"]):
		return "combat.raids.bands: " + bad
	if not bands.get("sizes") is Array or bands["sizes"].is_empty() or not bands["sizes"].all(func(row): return row is Array and row.size() in [1, 2] and row.all(func(n): return _num(n, 1, 4))):
		return "combat.raids.bands: sizes"
	if not bands.get("kinds") is Array or bands["kinds"].is_empty() or not bands["kinds"].all(func(k): return data["enemies"].has(k)) or not bands["kinds"].any(func(k): return float(data["enemies"][k]["from"]) == 0.0):
		return "combat.raids.bands: kinds"
	var strays: Variant = data["raids"].get("strays")
	bad = _figures(strays, {"least": [5, 3600], "most": [5, 3600], "stay": [5, 600], "distance": [8, 30], "lose": [8, 60]})
	if bad != "" or float(strays["most"]) < float(strays["least"]):
		return "combat.raids.strays: " + bad
	for pair in [data["raids"].get("rim_land"), data["raids"].get("rim_fresh")]:
		if not pair is Array or pair.size() != 2 or not pair.all(func(n): return _num(n, 1, 6)):
			return "combat.raids: rim_land and rim_fresh, for the rim and the far side of it"
	if not strays.get("sizes") is Array or strays["sizes"].size() != 2 or not strays["sizes"].all(func(row): return row is Array and row.size() == 2 and row.all(func(n): return _num(n, 1, 4)) and row[0] <= row[1]):
		return "combat.raids.strays: sizes, for the rim and the far side of it"
	if not strays.get("kinds") is Array or strays["kinds"].is_empty() or not strays["kinds"].all(func(k): return data["enemies"].has(k) and not bool(data["enemies"][k].get("boss", false))) or not strays["kinds"].any(func(k): return float(data["enemies"][k]["from"]) == 0.0):
		return "combat.raids.strays: kinds"
	var leaves: Variant = data["raids"].get("leaves")
	bad = _figures(leaves, {"clean": [1, 5], "gun_parts": [1, 100], "per_points": [1, 1000], "part_every": [1, 10]})
	if bad != "" or not leaves.get("lot") is Dictionary or leaves["lot"].is_empty() or not leaves["lot"].keys().all(func(id): return id in ["gun_parts", "part", "nothing"] and _num(leaves["lot"][id], 0.01, 1000)):
		return "combat.raids.leaves: " + (bad if bad != "" else "lot")
	if not data["raids"].get("help") is Array or not data["raids"]["help"].all(func(k): return data["guards"].has(k)) or not data["raids"].get("friends") is Dictionary or not data["raids"]["friends"].keys().all(func(v): return villages.has(v) and data["guards"].has(data["raids"]["friends"][v])) or not _cost(data["raids"].get("boss_reward"), goods):
		return "combat.raids: help, friends and boss_reward"
	bad = _figures(data["hero"], {"push": [0, 6], "stagger": [0, 3], "heal_inside": [0, 500], "heal_calm": [0, 500], "calm_seconds": [0, 60], "wake_hp": [1, 1000], "wake_wear": [0, 1], "down_seconds": [0.1, 60], "cleave": [0.1, 1], "move_every": [2, 10]})
	if bad == "":
		bad = _figures(data["people"], {"hp": [1, 1000], "down_seconds": [1, 600], "keep_alive": [0, 50], "fear": [1, 50], "calm": [1, 60]})
	if bad == "":
		bad = _figures(data, {"repair_share": [0.05, 1], "guard_cap": [1, 40], "guard_sight": [1, 40]})
	if bad != "":
		return "combat: " + bad
	for b in content["buildings"]["buildings"]:
		if not str(b["id"]).ends_with("_tower"):
			continue
		for level in b["levels"]:
			bad = _figures(level, TOWER)
			var look := str(level.get("look", "shot"))
			if bad == "" and (not TOWER_LOOKS.has(look) or (look in ["shell", "mortar"] and not _num(level.get("splash"), 0.3, 6)) or (look in ["fire", "mortar"] and not _num(level.get("bursts"), 1, 1000)) or not goods.has(level.get("loads", "fuel")) or not _num(level.get("near", 0), 0, 10)):
				bad = "look, splash, bursts, loads and near"
			if bad != "":
				return "buildings.%s: %s" % [b["id"], bad]
	return ""
