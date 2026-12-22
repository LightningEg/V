extends RefCounted
## SKILLS (owner, 2026-12-22): four branches, Make, Gather, Fight and Trade. Doing the work of a branch raises
## its level, each level gives a star, and a star plus goods (and gifts from the villages in the upper rows)
## teaches a skill. The last row of a branch is a choice of one. There are fewer stars than skills, so towns differ.
## A skill can be taken back: the star returns, what was paid does not.
## Some skills open the same recipes from two branches (twins): owning one counts as owning the other.
## All figures: data/skills.json, checked by scripts/core/skills_check.gd.
const Content = preload("res://scripts/core/content.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const BRANCHES := ["make", "gather", "fight", "trade"]
const MAX_XP := 1000000000
const MAX_BONUS := 6
const BAG_SLOTS := 10
## One cleared nest pays this once with Salvage.
const LOOT := {"metal": 4, "tools": 1}
## Side finds: every FIND_EVERY-th unit a person gathers also brings one of these.
const FINDS := {"wood": "fuel", "scrap": "metal", "food": "medicine"}
const FIND_EVERY := 10
## The old hero training: which skill each branch became.
const OLD_TRAITS := {"packing": "g_bag", "fieldcraft": "g_feet", "craftsmanship": "m_hands"}
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var xp := {"make": 0, "gather": 0, "fight": 0, "trade": 0}
## Learned skills, id -> true (twins are not in here).
var perks: Dictionary = {}
## Extra stars from the hero training of older saves.
var bonus := 0
## Nests already paid for by Salvage.
var looted := 0
## Everything that counts as owned, twins included. Rebuilt when `perks` changes.
var _owned: Dictionary = {}
var _levels := {"make": 0, "gather": 0, "fight": 0, "trade": 0}
var _rules: Dictionary = {}
var _defs: Dictionary = {}
var _recipes: Dictionary = {}
var _values: Dictionary = {}
## Free recipe -> the better one a skill puts in its place.
var _better: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	var content: Dictionary = world.config["content"]
	_rules = content["skills"]
	_defs = {}
	for p in _rules["perks"]:
		_defs[p["id"]] = p
	_recipes = {}
	_better = {}
	for r in content["recipes"]["recipes"]:
		_recipes[r["id"]] = r
		if r.has("replaces"):
			_better[r["replaces"]] = r["id"]
	_values = _ledger_values(content)

static func _ledger_values(content: Dictionary) -> Dictionary:
	var out := {}
	for g in content["goods"]["goods"]:
		if g["ledger"]:
			out[g["id"]] = int(g["value"])
	return out

# --- what is owned --------------------------------------------------------------------------------
func has(id: String) -> bool:
	return _owned.has(id)

func _with_twins(list: Dictionary) -> Dictionary:
	var out := list.duplicate()
	for id in list:
		var twin := str(_defs[id].get("twin", ""))
		if twin != "":
			out[twin] = true
	return out

# --- levels and stars -----------------------------------------------------------------------------
## `n` points of experience. A new level gives a star.
func add_xp(branch: String, n: int) -> void:
	if n <= 0 or not xp.has(branch):
		return
	xp[branch] = mini(int(xp[branch]) + n, MAX_XP)
	refresh_level(branch)

## Values of made goods count for Make; packs and ammo do not (they would be a farm).
func made(good: String, units: int) -> void:
	add_xp("make", units * int(_values.get(good, 0)))

func refresh_level(branch: String) -> void:
	var now := _level_of(branch)
	if now > int(_levels[branch]):
		_levels[branch] = now
		sim.emit_event({"type": "skill_level", "branch": branch, "level": now})

func _level_of(branch: String) -> int:
	var steps: Array = _rules["levels"][branch]
	# The valley has few nests and they stay empty: with all of them cleared there is nothing left to learn.
	if branch == "fight" and _all_cleared():
		return steps.size()
	var out := 0
	for step in steps:
		out += 1 if int(xp[branch]) >= int(step) else 0
	return out

func cleared_nests() -> int:
	return sim.nests.nests.filter(func(nest): return nest["cleared"]).size()

func _all_cleared() -> bool:
	return not sim.nests.nests.is_empty() and cleared_nests() == sim.nests.nests.size()

func level(branch: String) -> int:
	return int(_levels.get(branch, 0))

## Stars that are free now.
func points() -> int:
	var total := bonus - perks.size()
	for branch in _levels:
		total += int(_levels[branch])
	return maxi(0, total)

## The way to the next level, 0..1.
func progress(branch: String) -> float:
	var steps: Array = _rules["levels"][branch]
	var at := level(branch)
	if at >= steps.size():
		return 1.0
	var from := int(steps[at - 1]) if at > 0 else 0
	return clampf(float(int(xp[branch]) - from) / float(int(steps[at]) - from), 0.0, 1.0)

# --- recipes --------------------------------------------------------------------------------------
func recipe_perks(recipe_id: String) -> Array:
	return _recipes.get(recipe_id, {}).get("skill", [])

func recipe_open(recipe_id: String) -> bool:
	return _open_with(_owned, recipe_id)

func _open_with(owned: Dictionary, recipe_id: String) -> bool:
	var need := recipe_perks(recipe_id)
	return need.is_empty() or need.any(func(id): return owned.has(id))

## A better recipe has taken the place of this one, so nobody has to choose it.
func recipe_replaced(recipe_id: String) -> bool:
	return _better.has(recipe_id) and recipe_open(_better[recipe_id])

## The recipes the player can choose here, open or not.
func _offered(station) -> Array:
	return sim.settlement.spec(station.kind).get("recipes", []).filter(func(id): return not recipe_replaced(id))

func recipe_chips(station) -> Array:
	var ids := _offered(station)
	var ways := {}
	for id in ids:
		var good := str(_recipes[id]["outputs"].keys()[0])
		ways[good] = int(ways.get(good, 0)) + 1
	var out: Array = []
	for id in ids:
		var good := str(_recipes[id]["outputs"].keys()[0])
		var is_open := recipe_open(id)
		out.append({"id": id, "good": good, "from": _recipes[id]["inputs"].keys() if int(ways[good]) > 1 else [], "chosen": station.recipe_id == id, "open": is_open, "perk": "" if is_open else _nearest_perk(id)})
	return out

## Of the skills that open a recipe, the one the player can reach first.
func _nearest_perk(recipe_id: String) -> String:
	var ids := recipe_perks(recipe_id)
	for id in ids:
		if _tree_block(id) == "":
			return id
	for id in ids:
		if level(_defs[id]["branch"]) >= int(_defs[id]["tier"]):
			return id
	return str(ids[0]) if not ids.is_empty() else ""

# --- learning -------------------------------------------------------------------------------------
func _name(id: String) -> String:
	return str(_defs[id]["name"])

## The other skill of the last row, when it was taken.
func _rival(id: String) -> String:
	if int(_defs[id]["tier"]) < _rules["levels"][_defs[id]["branch"]].size():
		return ""
	for other in perks:
		if other != id and _defs[other]["branch"] == _defs[id]["branch"] and int(_defs[other]["tier"]) == int(_defs[id]["tier"]):
			return other
	return ""

func _links_ok(owned: Dictionary, id: String) -> bool:
	var needs: Array = _defs[id]["needs"]
	return needs.is_empty() or needs.any(func(need): return owned.has(need))

## What the tree itself says, goods and gifts aside.
func _tree_block(id: String) -> String:
	if level(_defs[id]["branch"]) < int(_defs[id]["tier"]):
		return "level"
	if not _links_ok(_owned, id):
		return "link"
	if points() <= 0:
		return "point"
	return "choice" if _rival(id) != "" else ""

## {goods to pay, coins for the short ones}. Coins only stand in with "Coins will do", never for gifts.
func price_of(id: String) -> Dictionary:
	var goods := {}
	var coins := 0
	for good in _defs[id]["cost"]:
		var need := int(_defs[id]["cost"][good])
		var here := mini(need, sim.inventory.available(good))
		if has("t_coin") and here < need:
			coins += (need - here) * int(_rules["coin_rate"]) * int(_values[good])
			need = here
		if need > 0:
			goods[good] = need
	return {"goods": goods, "coins": coins}

func _gift_price(id: String) -> Dictionary:
	var n := int(_defs[id]["gifts"])
	return {str(_rules["gift"][_defs[id]["branch"]]): n} if n > 0 else {}

func _can_buy(price: Dictionary) -> bool:
	return price["coins"] <= int(sim.neighbors.coins) and price["goods"].keys().all(func(good): return sim.inventory.available(good) >= int(price["goods"][good]))

func problem(id: String) -> String:
	var block := _tree_block(id)
	if block != "":
		return block
	if not _can_buy(price_of(id)):
		return "goods"
	if not sim.village_orders.can_pay(_gift_price(id)):
		return "gifts"
	return "fight" if sim.clearing.active() else ""

func _words(id: String, block: String) -> String:
	match block:
		"level":
			return "%s %d" % [str(_defs[id]["branch"]).capitalize(), int(_defs[id]["tier"])]
		"link":
			return "First: " + " or ".join(PackedStringArray(_defs[id]["needs"].map(_name)))
		"point":
			return "Needs a star"
		"choice":
			return "You chose " + _name(_rival(id))
		"goods":
			return "Not enough goods"
		"gifts":
			return "Not enough gifts"
		"fight":
			return "After the fight"
	return ""

func can_learn_any(branch: String) -> bool:
	return points() > 0 and _defs.keys().any(func(id): return _defs[id]["branch"] == branch and not has(id) and _tree_block(id) == "")

func learn(id: String) -> Dictionary:
	if not _defs.has(id):
		return {"ok": false, "reason": "Unknown skill."}
	if has(id):
		return {"ok": false, "reason": "You know this."}
	var block := problem(id)
	if block != "":
		return {"ok": false, "reason": _words(id, block) + "."}
	var price := price_of(id)
	if not price["goods"].is_empty() and not sim.inventory.transact(price["goods"], {}):
		return {"ok": false, "reason": "Not enough goods."}
	sim.neighbors.coins -= int(price["coins"])
	if not sim.village_orders.pay(_gift_price(id)):
		sim.neighbors.coins += int(price["coins"])
		sim.inventory.transact({}, price["goods"])
		return {"ok": false, "reason": "Not enough gifts."}
	perks[id] = true
	_apply()
	pay_loot()
	return {"ok": true, "reason": "%s learned." % _name(id)}

## Learned skills that would lose their last link when this one goes, looking through twins at every branch.
func holds(id: String) -> Array:
	var left := perks.duplicate()
	left.erase(id)
	var owned := _with_twins(left)
	return left.keys().filter(func(other): return not _links_ok(owned, other))

func forget(id: String) -> Dictionary:
	if not perks.has(id):
		return {"ok": false, "reason": "Learn it first."}
	if sim.clearing.active():
		return {"ok": false, "reason": "After the fight."}
	var held := holds(id)
	if not held.is_empty():
		return {"ok": false, "reason": _name(held[0]) + " needs it."}
	if id == "g_bag" and sim.inventory.cargo_total() > sim.inventory.cargo_capacity - BAG_SLOTS:
		return {"ok": false, "reason": "Empty your bag first."}
	var before := _owned
	var left := perks.duplicate()
	left.erase(id)
	_owned = _with_twins(left)
	# Extra trades and the machines on its recipes have to go first. Nothing has moved until both are fine.
	var reason := ""
	if id == "t_route" and sim.neighbors.trade_routes_used() > sim.neighbors.trade_slots():
		reason = "Stop a trade first."
	else:
		reason = sim.switch_machines(_closed_machines())
	if reason != "":
		_owned = before
		return {"ok": false, "reason": reason}
	perks = left
	_apply()
	return {"ok": true, "reason": "%s taken back." % _name(id)}

## Machines on a recipe that is no longer open, each with its first recipe: station id -> recipe id.
## Those with a recipe that only took the place of another change in place (see replace_recipes).
func _closed_machines() -> Dictionary:
	var out := {}
	for sid in sim.station_ids():
		var station = sim.stations[sid]
		if not recipe_open(station.recipe_id) and not _recipes[station.recipe_id].has("replaces"):
			out[sid] = str(sim.settlement.spec(station.kind)["recipes"][0])
	return out

# --- effects --------------------------------------------------------------------------------------
## Bring the bag, the machines and the people in line with what is owned.
func _apply() -> void:
	_owned = _with_twins(perks)
	sim.strategy.set_skills(BAG_SLOTS if has("g_bag") else 0, has("g_feet"), has("g_hero"))
	for station in sim.stations.values():
		fit(station)
	for worker in sim.workers:
		sim.housing.apply_traits(worker)
	sim.job_board.drop_list()

## One machine as the skills make it. Also called for every newly built one.
func fit(station) -> void:
	station.set_skills(has("m_early"), has("m_mass"), has("m_both"), has("m_fine"))
	var wanted: String = station.recipe_id
	if recipe_replaced(wanted):
		wanted = _better[wanted]
	elif not recipe_open(wanted) and _recipes[wanted].has("replaces"):
		wanted = _recipes[wanted]["replaces"]
	if wanted != station.recipe_id:
		station.replace_recipe(_recipes[wanted])

## Salvage: every cleared nest pays once ever, also those cleared before it was learned.
func pay_loot() -> Dictionary:
	var goods := {}
	while has("f_loot") and looted < cleared_nests():
		looted += 1
		for good in LOOT:
			goods[good] = int(goods.get(good, 0)) + int(LOOT[good])
	return sim.clearing.give(goods) if not goods.is_empty() else {}

## The most goods all nests together can pay, with Salvage (a full town keeps them in the cache).
static func most_from_nests(content: Dictionary, count: int) -> int:
	var each := 0
	for part in [content["nests"]["clearing"]["reward"], LOOT]:
		for good in part:
			each += int(part[good])
	return each * count

## Side finds: a person gathered up to `after` units in total. No room in storage, no find.
func find(kind: String, before: int, after: int) -> void:
	if not FINDS.has(kind):
		return
	for i in range(after / FIND_EVERY - before / FIND_EVERY):
		sim.facts.count_found(FINDS[kind], sim.inventory.receive_worker(FINDS[kind], 1))

# --- for the screen -------------------------------------------------------------------------------
func view(branch: String) -> Dictionary:
	var list: Array = []
	for id in _defs:
		if _defs[id]["branch"] == branch:
			list.append(_perk_view(id))
	return {"level": level(branch), "progress": progress(branch), "points": points(), "perks": list}

func _perk_view(id: String) -> Dictionary:
	var p: Dictionary = _defs[id]
	var learned := perks.has(id)
	var block := "" if has(id) else problem(id)
	var held := holds(id) if learned else []
	var words := _words(id, block)
	if not held.is_empty():
		words = _name(held[0]) + " needs it"
	var cost := {}
	var have := {}
	for good in p["cost"]:
		cost[good] = int(p["cost"][good])
		have[good] = sim.inventory.available(good)
	var recipes: Array = p.get("recipes", []).map(func(r): return {"in": _units(_recipes[r]["inputs"]), "out": _units(_recipes[r]["outputs"])})
	return {"id": id, "name": p["name"], "icon": p["icon"], "tier": int(p["tier"]), "col": float(p["col"]), "text": p["text"], "recipes": recipes,
		"cost": cost, "have": have, "coins": 0 if has(id) else int(price_of(id)["coins"]), "gifts": _gift_price(id), "needs": p["needs"].duplicate(),
		"learned": learned, "twin": has(id) and not learned, "block": block, "words": words, "holds": held}

static func _units(goods: Dictionary) -> Dictionary:
	var out := {}
	for good in goods:
		out[good] = int(goods[good])
	return out

# --- save -----------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if perks.is_empty() and bonus == 0 and looted == 0 and BRANCHES.all(func(branch): return int(xp[branch]) == 0):
		return {}
	var ids := perks.keys()
	ids.sort()
	return {"xp": xp.duplicate(), "perks": ids, "bonus": bonus, "looted": looted}

static func _count(v: Variant, most: int) -> bool:
	return v is int and int(v) >= 0 and int(v) <= most

static func valid_data(data: Variant, content: Dictionary) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	if not data.get("xp") is Dictionary or data["xp"].size() != BRANCHES.size() or not data.get("perks") is Array or not _count(data.get("bonus"), MAX_BONUS) or not _count(data.get("looted"), content["nests"]["names"].size()):
		return false
	for branch in BRANCHES:
		if not _count(data["xp"].get(branch), MAX_XP):
			return false
	var seen := {}
	for id in data["perks"]:
		if not id is String or seen.has(id):
			return false
		seen[id] = true
	return true

## Extra bag slots a saved record gives (the save checks the bag before the world exists).
static func saved_slots(data: Dictionary) -> int:
	return BAG_SLOTS if data.get("perks", []).has("g_bag") else 0

## The record of a save from before skills: old training ranks become skills and stars, and what the town did
## so far counts as experience. Nobody gets weaker. Read from the raw save, after its other migrations.
static func from_old(data: Dictionary, content: Dictionary) -> Dictionary:
	var out := {"xp": {"make": 0, "gather": 0, "fight": 0, "trade": 0}, "perks": [], "bonus": 0, "looted": 0}
	var traits: Variant = data.get("gear", {}).get("traits", {})
	for old in OLD_TRAITS:
		var rank: Variant = traits.get(old, 0) if traits is Dictionary else 0
		if rank is int and int(rank) > 0:
			out["perks"].append(OLD_TRAITS[old])
			out["bonus"] += mini(int(rank), 2)
	out["perks"].sort()
	var values := _ledger_values(content)
	var stations: Variant = data.get("stations", {})
	for id in stations if stations is Dictionary else {}:
		var record: Variant = stations[id]
		if not record is Dictionary:
			continue
		var made_goods: Variant = record.get("produced", {})
		if not made_goods is Dictionary or made_goods.is_empty():
			made_goods = {}
			for good in Content.recipe(content, str(record.get("recipe", ""))).get("outputs", {}):
				made_goods[good] = _saved_int(record.get("cycles")) * int(Content.recipe(content, str(record["recipe"]))["outputs"][good])
		for good in made_goods:
			out["xp"]["make"] += _saved_int(made_goods[good]) * int(values.get(good, 0))
	var facts: Variant = data.get("facts", {})
	for source in [facts.get("gathered", {}) if facts is Dictionary else {}, data["ledger"].get("deposited", {})]:
		for good in Ledger.RAW3 if source is Dictionary else []:
			out["xp"]["gather"] += _saved_int(source.get(good))
	var nests: Variant = data.get("nests", {})
	for nest in nests.get("nests", []) if nests is Dictionary else []:
		out["xp"]["fight"] += 20 * nest["hp"].count(0) + (25 if nest["cleared"] else 0)
	var points_with: Variant = data["neighbors"].get("friendship", {})
	for id in points_with if points_with is Dictionary else {}:
		out["xp"]["trade"] += _saved_int(points_with[id])
	for branch in BRANCHES:
		out["xp"][branch] = mini(out["xp"][branch], MAX_XP)
	return out

static func _saved_int(v: Variant) -> int:
	return clampi(v, 0, MAX_XP) if v is int else 0

func restore(data: Dictionary) -> void:
	xp = {}
	for branch in BRANCHES:
		xp[branch] = int(data.get("xp", {}).get(branch, 0))
	perks = {}
	for id in data.get("perks", []):
		if _defs.has(id): # a skill that is gone gives its star back
			perks[id] = true
	bonus = int(data.get("bonus", 0))
	looted = int(data.get("looted", 0))
	for branch in BRANCHES:
		_levels[branch] = _level_of(branch)
	_apply()
