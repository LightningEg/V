extends RefCounted
## SKILLS (owner, 2026-12-22): four branches, Make, Gather, Fight and Trade. A skill is bought: with goods, or
## with coins for the goods that are short. The deeper rows cost goods from deeper chains and need a neighbour
## in the row below. There are no levels and no points, and nothing is closed off: what the town spends here it
## cannot spend on walls. Some skills open the same recipes from two branches (twins): owning one counts as
## owning the other. All figures: data/skills.json, checked by scripts/core/skills_check.gd.
const Content = preload("res://scripts/core/content.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Nests = preload("res://scripts/sim/sim_nests.gd")
const BRANCHES := ["make", "gather", "fight", "trade"]
const BAG_SLOTS := 10
## One cleared nest pays this once with Salvage.
const LOOT := {"metal": 4, "tools": 1}
## Side finds: every FIND_EVERY-th unit a person gathers also brings one of these.
const FINDS := {"wood": "fuel", "scrap": "metal", "food": "medicine"}
const FIND_EVERY := 10
## Skills that were replaced: a save that holds the old one gets the new one.
const RENAMED := {"m_both": "m_care", "t_gift": "t_bonus", "f_vets": "f_tower"}
## The old hero training: which skill each branch became.
const OLD_TRAITS := {"packing": "g_bag", "fieldcraft": "g_feet", "craftsmanship": "m_hands"}
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Learned skills, id -> true (twins are not in here).
var perks: Dictionary = {}
## Nests already paid for by Salvage.
var looted := 0
## Everything that counts as owned, twins included. Rebuilt when `perks` changes.
var _owned: Dictionary = {}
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

# --- nests ----------------------------------------------------------------------------------------
func cleared_nests() -> int:
	return sim.nests.nests.filter(func(nest): return nest["cleared"]).size()

# --- recipes --------------------------------------------------------------------------------------
func recipe_perks(recipe_id: String) -> Array:
	return _recipes.get(recipe_id, {}).get("skill", [])

func recipe_open(recipe_id: String) -> bool:
	return _open_with(_owned, recipe_id)

## Is a product line open on a machine of this level? Big enough, or learned (then every one has it).
func line_open(recipe_id: String, level: int) -> bool:
	if not _recipes[recipe_id].has("line"):
		return false
	return level >= int(_recipes[recipe_id]["line"]) or recipe_perks(recipe_id).any(func(id): return _owned.has(id))

func _open_with(owned: Dictionary, recipe_id: String) -> bool:
	var need := recipe_perks(recipe_id)
	if _recipes.get(recipe_id, {}).has("line"):
		return need.any(func(id): return owned.has(id)) or sim.stations.values().any(func(st): return st.line_of != "" and st.recipe_id == recipe_id)
	return need.is_empty() or need.any(func(id): return owned.has(id))

## A better recipe has taken the place of this one, so nobody has to choose it.
func recipe_replaced(recipe_id: String) -> bool:
	return _better.has(recipe_id) and recipe_open(_better[recipe_id])

## The product lines of a machine: [{id, good, line (its station, null while closed), level (that opens it), perk}].
func line_chips(station) -> Array:
	var out: Array = []
	for id in sim.settlement.spec(station.kind).get("recipes", []):
		if _recipes[id].has("replaces"):
			continue
		var line = null
		for st in sim.lines(station.id):
			if st.recipe_id == id or _better.get(id, "") == st.recipe_id:
				line = st
		out.append({"id": id, "good": str(_recipes[id]["outputs"].keys()[0]), "line": line, "level": int(_recipes[id].get("line", 1)), "perk": "" if line != null or recipe_perks(id).is_empty() else _nearest_perk(id)})
	return out

## Of the skills that open a recipe, the one the player can reach first.
func _nearest_perk(recipe_id: String) -> String:
	var ids := recipe_perks(recipe_id)
	for id in ids:
		if _links_ok(_owned, id):
			return id
	return str(ids[0]) if not ids.is_empty() else ""

# --- learning -------------------------------------------------------------------------------------
func _name(id: String) -> String:
	return str(_defs[id]["name"])

func _links_ok(owned: Dictionary, id: String) -> bool:
	var needs: Array = _defs[id]["needs"]
	return needs.is_empty() or needs.any(func(need): return owned.has(need))

## What a unit of a good is worth in coins (the gear bench prices with the same figure).
func value_of(good: String) -> int:
	return int(_values.get(good, 1))

## Coins for one missing unit.
func coin_price(good: String) -> int:
	return maxi(1, value_of(good) * int(_rules["coin_rate_better" if has("t_coin") else "coin_rate"]))

## {goods to pay, coins for the short ones}.
func price_of(id: String) -> Dictionary:
	return price(_defs[id]["cost"])

func price(cost: Dictionary) -> Dictionary:
	var goods := {}
	var coins := 0
	for good in cost:
		var need := int(cost[good])
		var here := mini(need, sim.inventory.available(good))
		coins += (need - here) * coin_price(good)
		if here > 0:
			goods[good] = here
	return {"goods": goods, "coins": coins}

func can_pay(asked: Dictionary) -> bool:
	return int(asked["coins"]) <= int(sim.neighbors.coins) and asked["goods"].keys().all(func(good): return sim.inventory.available(good) >= int(asked["goods"][good]))

## All or nothing.
func pay(asked: Dictionary) -> bool:
	if not can_pay(asked) or (not asked["goods"].is_empty() and not sim.inventory.transact(asked["goods"], {})):
		return false
	sim.neighbors.coins -= int(asked["coins"])
	return true

func problem(id: String) -> String:
	if not _links_ok(_owned, id):
		return "link"
	return "" if can_pay(price_of(id)) else "goods"

func _words(id: String, block: String) -> String:
	match block:
		"link":
			return "First: " + " or ".join(PackedStringArray(_defs[id]["needs"].map(_name)))
		"goods":
			return "Not enough"
	return ""

## A skill of this branch could be bought now.
func can_learn_any(branch: String) -> bool:
	return _defs.keys().any(func(id): return _defs[id]["branch"] == branch and not has(id) and problem(id) == "")

func learn(id: String) -> Dictionary:
	if not _defs.has(id):
		return {"ok": false, "reason": "Unknown skill."}
	if has(id):
		return {"ok": false, "reason": "You know this."}
	var block := problem(id)
	if block != "" or not pay(price_of(id)):
		return {"ok": false, "reason": _words(id, block if block != "" else "goods") + "."}
	perks[id] = true
	_apply()
	sim.sync_lines()
	pay_loot()
	return {"ok": true, "reason": "%s learned." % _name(id)}

# --- effects --------------------------------------------------------------------------------------
## Bring the bag, the machines and the people in line with what is owned.
func _apply() -> void:
	_owned = _with_twins(perks)
	sim.strategy.set_skills(BAG_SLOTS if has("g_bag") else 0, has("g_feet"), has("g_hero"), has("g_axe"))
	for station in sim.stations.values():
		fit(station)
	sim.guards.reshape()
	for worker in sim.workers:
		sim.housing.apply_traits(worker)
	sim.job_board.drop_list()

## One machine as the skills make it. Also called for every newly built one.
func fit(station) -> void:
	station.set_skills(has("m_early"), has("m_mass"), has("m_care"), has("m_fine"))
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
	return sim.nests.give(goods) if not goods.is_empty() else {}

## The most goods all nests together can pay, with Salvage (a full town keeps them in the cache).
static func most_from_nests(content: Dictionary, count: int) -> int:
	var each := 0
	for part in [content["nests"]] + content["nests"]["rim"]["levels"]:
		each = maxi(each, _all_of(part["reward"]))
	return (each + _all_of(LOOT)) * count

static func _all_of(goods: Dictionary) -> int:
	var total := 0
	for good in goods:
		total += int(goods[good])
	return total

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
	return {"coins": int(sim.neighbors.coins), "perks": list}

func _perk_view(id: String) -> Dictionary:
	var p: Dictionary = _defs[id]
	var learned := perks.has(id)
	var block := "" if has(id) else problem(id)
	var cost := {}
	var have := {}
	for good in p["cost"]:
		cost[good] = int(p["cost"][good])
		have[good] = sim.inventory.available(good)
	var recipes: Array = p.get("recipes", []).map(func(r): return {"in": _units(_recipes[r]["inputs"]), "out": _units(_recipes[r]["outputs"])})
	return {"id": id, "name": p["name"], "icon": p["icon"], "tier": int(p["tier"]), "col": float(p["col"]), "text": p["text"], "recipes": recipes,
		"cost": cost, "have": have, "coins": 0 if has(id) else int(price_of(id)["coins"]), "needs": p["needs"].duplicate(),
		"learned": learned, "twin": has(id) and not learned, "block": block, "words": _words(id, block)}

static func _units(goods: Dictionary) -> Dictionary:
	var out := {}
	for good in goods:
		out[good] = int(goods[good])
	return out

# --- save -----------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if perks.is_empty() and looted == 0:
		return {}
	var ids := perks.keys()
	ids.sort()
	return {"perks": ids, "looted": looted}

static func _count(v: Variant, most: int) -> bool:
	return v is int and int(v) >= 0 and int(v) <= most

static func valid_data(data: Variant, content: Dictionary) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	# A save from the days of stars also holds "xp" and "bonus": both are left out.
	if not data.get("perks") is Array or not _count(data.get("looted"), Nests.most(content["nests"])):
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

## The record of a save from before skills: old training ranks become skills. Read from the raw save.
static func from_old(data: Dictionary, _content: Dictionary) -> Dictionary:
	var out := {"perks": [], "looted": 0}
	var traits: Variant = data.get("gear", {}).get("traits", {})
	for old in OLD_TRAITS:
		var rank: Variant = traits.get(old, 0) if traits is Dictionary else 0
		if rank is int and int(rank) > 0:
			out["perks"].append(OLD_TRAITS[old])
	out["perks"].sort()
	return out

func restore(data: Dictionary) -> void:
	perks = {}
	for saved in data.get("perks", []):
		var id := str(RENAMED.get(saved, saved))
		if _defs.has(id):
			perks[id] = true
	looted = int(data.get("looted", 0))
	_apply()
