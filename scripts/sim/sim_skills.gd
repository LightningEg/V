extends RefCounted
## SKILLS (owner, 2026-12-22): five branches, Make, Gather, Fight, Trade and Town. A skill is bought with goods;
## coins may stand in for the goods that are short, for half of what the price is worth at most. The deeper rows
## cost goods from deeper chains and need a neighbour in the row below. Nothing is closed off: what the town spends
## here it cannot spend on walls. Some skills open the same recipes from two branches (twins): owning one counts as
## owning the other.
## LEVELS (owner, 2026-12-23: "I need a bigger skill tree. Like even with levels"): most skills have up to five, each
## dearer than the one before; one skill in every branch has no last level. A town starts slower (balance.json
## "start_pace") and the skills win that back and more.
## A BUDGET (owner, 2026-12-23: "make sure that I cannot just buy every skill, I have to budget"): every level a town
## owns, of any skill, makes all other levels dearer ("dearer" in the data). Nothing is ever closed off, but the first
## skills are cheap and the thirtieth is not, so what is bought first is the way this run is played.
## FORKS (owner, 2026-12-28, on a plan with "forks where you pick one side and the other closes": "Yes, you can rework the
## traits for something more distinctive and better"): in every branch two skills stand side by side ("fork" in the data) and
## only one of them can be had in a run. Whoever has both from an older save keeps both.
## LATER BRANCHES (owner, 2026-12-24: "maybe they give me something or access to something like a skill branch"): Command
## opens with Settlers, Engineer with Engineers, Powder with the second city ("branches" in the data). What is learned stays.
## has(id) = learned at all, level(id) = how far, power(id) = what it gives now. Every figure stands in
## data/skills.json, checked by scripts/core/skills_check.gd; none stands in the code that asks.
const Spoils = preload("res://scripts/sim/sim_spoils.gd")
const Content = preload("res://scripts/core/content.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Nests = preload("res://scripts/sim/sim_nests.gd")
const BRANCHES := ["make", "gather", "fight", "trade", "town", "command", "engineer", "powder"]
## Side finds: every so many units a person gathers also bring one of these.
const FINDS := {"wood": "fuel", "scrap": "metal", "food": "medicine"}
## No save holds a higher level than this (only the endless skills could ever come near it).
const MOST_LEVELS := 99
## Skills that were replaced: a save that holds the old one gets the new one.
const RENAMED := {"m_both": "m_care", "t_gift": "t_bonus", "f_vets": "f_tower", "f_fit": "f_drill"}
## The old hero training: which skill each branch became.
const OLD_TRAITS := {"packing": "g_bag", "fieldcraft": "g_feet", "craftsmanship": "m_hands"}
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Learned skills, id -> level (twins are not in here).
var perks: Dictionary = {}
## Nests already paid for by Salvage.
var looted := 0
## Everything that counts as owned, twins included. Rebuilt when `perks` changes.
var _owned: Dictionary = {}
## Owned skill -> what it gives now, kept because people and machines ask every step.
var _now: Dictionary = {}
var _rules: Dictionary = {}
var _defs: Dictionary = {}
var _branch_ids: Dictionary = {} # branch -> its skills, without those of the People page
var _recipes: Dictionary = {}
var _values: Dictionary = {}
## Free recipe -> the better one a skill puts in its place.
var _better: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	var content: Dictionary = world.config["content"]
	_rules = content["skills"]
	_defs = {}
	_branch_ids = {}
	for p in _rules["perks"]:
		_defs[p["id"]] = p
		if not _on_people(p["id"]):
			_branch_ids.get_or_add(p["branch"], []).append(p["id"])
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

## 0 = not learned. A twin learned in the other branch counts as one level.
func level(id: String) -> int:
	return maxi(int(perks.get(id, 0)), 1 if _owned.has(id) else 0)

## The last level of a skill, 0 = there is none.
func last_level(id: String) -> int:
	return _last(_defs[id])

static func _last(def: Dictionary) -> int:
	return 0 if def.has("endless") else maxi(1, def.get("levels", []).size())

## Nothing more to buy here.
func finished(id: String) -> bool:
	return has(id) and last_level(id) > 0 and level(id) >= last_level(id)

## What a skill gives at its level now, 0.0 while it is not learned. `which`: some give two things (Light feet: walking
## and gathering). What the figure means stands beside each skill in the data ("gains").
func power(id: String, which: int = 0) -> float:
	return _now[id][which] if _now.has(id) else 0.0

static func _gives(def: Dictionary, at: int, which: int = 0) -> float:
	if at <= 0:
		return 0.0
	if def.has("endless"):
		return float(def["endless"]["step"]) * at
	var levels: Array = def.get("levels", [])
	return float(levels[mini(at, levels.size()) - 1]["gives"][which]) if not levels.is_empty() else 1.0

## How fast machines run: slower at the start, faster with the Make skills. Yards that need nobody go by Gather.
func machine_pace(alone: bool = false) -> float:
	var start: Dictionary = sim.config["start_pace"]
	if alone:
		return float(start["alone"]) * (1.0 + power("g_more"))
	return float(start["machines"]) * (1.0 + power("m_pace") + power("m_more")) * (1.0 + sim.spoils.power("know"))

## How fast people gather, without their job (Strong crew).
func gather_pace() -> float:
	return float(sim.config["start_pace"]["people"]) * (1.0 + power("g_quick") + power("g_more"))

## The hero at a machine counts as this many Makers. He is as quick as he ever was, also while machines are slow.
func hero_hands() -> float:
	return maxf(1.0, power("m_hands")) / float(sim.config["start_pace"]["machines"])

## Building sites: everything goes faster, and raising what stands faster still.
func build_pace(upgrade: bool) -> float:
	return 1.0 + power("w_build") + (power("w_raise") if upgrade else 0.0)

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
	return maxi(1, roundi(value_of(good) * float(_rules["coin_rate"]) * (1.0 - power("t_coin", 1))))

## The part of a price, by its worth, that coins may stand in for.
func coin_share(id: String = "") -> float:
	return maxf(float(_rules.get("coin_share_of", {}).get(_defs[id]["branch"] if _defs.has(id) else "", _rules["coin_share"])), power("t_coin"))

## What the next level of a skill costs ({} when there is none).
func cost_of(id: String) -> Dictionary:
	if finished(id):
		return {}
	var out := _cost_at(_defs[id], level(id) + 1)
	for good in out:
		out[good] = ceili(float(out[good]) * dearer() - 0.0001)
	return out

## Levels bought so far, of all skills together.
func levels_owned() -> int:
	var total := 0
	for id in perks:
		total += int(perks[id])
	return total

## How many times the first price everything costs now.
func dearer() -> float:
	return minf(float(_rules["dearer_most"]), pow(float(_rules["dearer"]), levels_owned()))

static func _cost_at(def: Dictionary, at: int) -> Dictionary:
	var row: Dictionary = def["levels"][at - 1]["cost"] if def.has("levels") else def["cost"]
	var dearer := pow(float(def["endless"]["rate"]), at - 1) if def.has("endless") else 1.0
	var out := {}
	for good in row:
		out[good] = ceili(float(row[good]) * dearer - 0.0001)
	return out

## {goods to pay, coins for the short ones, "short": more is missing than coins may stand in for}.
func price_of(id: String) -> Dictionary:
	var cost := cost_of(id)
	var asked := price(cost)
	asked["short"] = _missing_worth(cost) > coin_share(id) * worth(cost) + 0.0001
	return asked

## What goods are worth together.
func worth(goods: Dictionary) -> int:
	var total := 0
	for good in goods:
		total += int(goods[good]) * value_of(good)
	return total

func _missing_worth(cost: Dictionary) -> int:
	var total := 0
	for good in cost:
		total += maxi(0, int(cost[good]) - sim.inventory.available(good)) * value_of(good)
	return total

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
	return not asked.get("short", false) and int(asked["coins"]) <= int(sim.neighbors.coins) and asked["goods"].keys().all(func(good): return sim.inventory.available(good) >= int(asked["goods"][good]))

## All or nothing.
func pay(asked: Dictionary) -> bool:
	if not can_pay(asked) or (not asked["goods"].is_empty() and not sim.inventory.transact(asked["goods"], {})):
		return false
	sim.neighbors.coins -= int(asked["coins"])
	return true

func branch_open(branch: String) -> bool:
	var by := str(_rules["branches"].get(branch, ""))
	if by != "" and Content.tier_rank(by) < 0: # a city, not a tier
		return sim.cities.founded()
	return by == "" or Content.tier_rank(str(sim.housing.settlement_tier)) >= Content.tier_rank(str(_rules["branches"][branch]))

## The other side of a fork, once it is learned ("" = this one can still be had).
func closed_by(id: String) -> String:
	var other := str(_defs[id].get("fork", ""))
	return other if other != "" and perks.has(other) and not perks.has(id) else ""

func problem(id: String) -> String:
	if closed_by(id) != "":
		return "fork"
	if not branch_open(_defs[id]["branch"]):
		return "tier"
	if not _links_ok(_owned, id):
		return "link"
	return "" if can_pay(price_of(id)) else "goods"

func _words(id: String, block: String) -> String:
	match block:
		"fork":
			return "You chose %s" % _name(closed_by(id))
		"tier":
			return "First: %s" % str(_rules["branches"][_defs[id]["branch"]]).capitalize()
		"link":
			return "First: " + " or ".join(PackedStringArray(_defs[id]["needs"].map(_name)))
		"goods":
			return "Not enough"
	return ""

## JOB LEVELS (owner, 2026-12-24: "instead of 10 people with 10 items we make them 2 with 50"): one skill for each job
## counts for everybody who does it. They are bought on the People page; the tree shows only the Traders' one, because
## other skills hang on it.
const JOBS := {"gatherer": "g_crew", "hauler": "w_haul", "maker": "m_crew", "trader": "t_pack"}
func _on_people(id: String) -> bool:
	return _defs[id].has("job") and id != "t_pack"

func job_levels() -> Dictionary:
	var out := {}
	for job in JOBS:
		out[job] = _perk_view(JOBS[job])
	return out

## A skill of this branch, or a level of one, could be bought now.
func can_learn_any(branch: String) -> bool:
	if not branch_open(branch):
		return false
	for id in _branch_ids.get(branch, []): # the screen asks in every round: the goods are looked at last
		if _links_ok(_owned, id) and not finished(id) and problem(id) == "":
			return true
	return false

## How much of a branch is learned, 0..1 (the endless one counts as a skill with one level).
func progress(branch: String) -> float:
	var got := 0
	var all := 0
	for id in _defs:
		if _defs[id]["branch"] == branch and not _on_people(id) and closed_by(id) == "":
			all += maxi(1, last_level(id))
			got += mini(level(id), maxi(1, last_level(id)))
	return float(got) / maxi(1, all)

## `buy_missing`: coins may stand in for short goods (the coin button). Without it only goods are taken.
func learn(id: String, buy_missing: bool = false) -> Dictionary:
	if not _defs.has(id):
		return {"ok": false, "reason": "Unknown skill."}
	if finished(id):
		return {"ok": false, "reason": "You know this."}
	var block := problem(id)
	var asked := price_of(id)
	if block == "" and not buy_missing and int(asked["coins"]) > 0:
		block = "goods"
	if block != "" or not pay(asked):
		return {"ok": false, "reason": _words(id, block if block != "" else "goods") + "."}
	perks[id] = level(id) + 1
	_apply()
	sim.sync_lines()
	pay_loot()
	if id == "w_beds":
		sim.housing.assign_beds()
	return {"ok": true, "reason": "%s learned." % _name(id) if last_level(id) == 1 else "%s %d learned." % [_name(id), level(id)]}

# --- effects --------------------------------------------------------------------------------------
## Bring the bag, the machines and the people in line with what is owned.
func _apply() -> void:
	_owned = _with_twins(perks)
	_now = {}
	for id in _owned:
		_now[id] = range(maxi(1, _defs[id].get("gains", []).size())).map(func(i): return _gives(_defs[id], level(id), i))
	# The gifts of the steps to the Warden (sim_steps.gd) come on top; they never count as a learned skill.
	var gifts: Dictionary = sim.steps.gives()
	for id in gifts:
		var had: Array = _now.get(id, gifts[id].map(func(_n): return 0.0))
		_now[id] = range(had.size()).map(func(i): return float(had[i]) + float(gifts[id][i]))
	sim.strategy.set_skills(int(power("g_bag")), power("g_feet"), power("g_feet", 1), maxi(1, int(power("g_hero"))), power("g_hero", 1), has("g_axe"))
	sim.settlement.set_skills(1.0 + power("w_store") + power("w_more"), 1.0 - power("w_land"))
	sim.housing.apply_hq_storage()
	for station in sim.stations.values():
		fit(station)
	sim.guards.reshape()
	for worker in sim.workers:
		sim.housing.apply_traits(worker)
	sim.job_board.drop_list()

func gifts_changed() -> void:
	_apply()
	sim.sync_lines()

## One machine as the skills make it. Also called for every newly built one.
func fit(station) -> void:
	station.set_skills(power("m_early"), power("m_mass"), int(power("m_care")), int(power("m_fine")), machine_pace(not station.alone.is_empty()) * sim.masters.pace(station.kind) * sim.styles.pace(station) * (1.0 + (power("p_mill") if station.kind == "powder_mill" else 0.0)))
	station.hands = maxf(1.0, power("m_crew"))
	station.fine_every = sim.styles.every(station)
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
		for good in _defs["f_loot"]["loot"]:
			goods[good] = int(goods.get(good, 0)) + int(_defs["f_loot"]["loot"][good])
	return sim.nests.give(goods) if not goods.is_empty() else {}

## The most goods all nests together can pay, with Salvage (a full town keeps them in the cache).
static func most_from_nests(content: Dictionary, count: int) -> int:
	var each := 0
	for part in content["nests"]["grades"]:
		each = maxi(each, _all_of(part["reward"]))
	return (each * int(content["nests"]["fast"]["goods"]) + Spoils.most_goods(content) + _all_of(_def_in(content, "f_loot")["loot"])) * count

static func _all_of(goods: Dictionary) -> int:
	var total := 0
	for good in goods:
		total += int(goods[good])
	return total

## Side finds: a person gathered up to `after` units in total. No room in storage, no find.
func find(kind: String, before: int, after: int) -> void:
	var every := int(power("g_finds"))
	if not FINDS.has(kind) or every <= 0:
		return
	for i in range(after / every - before / every):
		sim.facts.count_found(FINDS[kind], sim.inventory.receive_worker(FINDS[kind], 1))

# --- for the screen -------------------------------------------------------------------------------
func view(branch: String) -> Dictionary:
	var list: Array = []
	for id in _defs:
		if _defs[id]["branch"] == branch and not _on_people(id):
			list.append(_perk_view(id))
	return {"coins": int(sim.neighbors.coins), "perks": list, "dearer": dearer()}

func _perk_view(id: String) -> Dictionary:
	var p: Dictionary = _defs[id]
	var learned := perks.has(id)
	var done := finished(id)
	var at := level(id)
	var block := "" if done else problem(id)
	var cost := cost_of(id)
	var have := {}
	for good in cost:
		have[good] = sim.inventory.available(good)
	var asked := {"coins": 0, "short": false} if done else price_of(id)
	var gains: Array = []
	for i in p.get("gains", []).size():
		var g: Dictionary = p["gains"][i]
		var start := float(g.get("from", 0.0))
		gains.append({"icon": g["icon"], "form": g["form"], "now": _gives(p, at, i) if at > 0 else start, "next": 0.0 if done else _gives(p, at + 1, i)})
	var recipes: Array = p.get("recipes", []).map(func(r): return {"in": _units(_recipes[r]["inputs"]), "out": _units(_recipes[r]["outputs"])})
	return {"id": id, "name": p["name"], "icon": p["icon"], "tier": int(p["tier"]), "col": float(p["col"]), "text": p["text"], "recipes": recipes,
		"cost": cost, "have": have, "coins": int(asked["coins"]), "short": asked["short"], "needs": p["needs"].duplicate(), "fork": str(p.get("fork", "")), "fork_name": _name(p["fork"]) if p.has("fork") else "",
		"paid": 1.0 - float(_missing_worth(cost)) / maxi(1, worth(cost)), "coin_share": coin_share(id),
		"level": at, "last": last_level(id), "done": done, "gains": gains,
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
	var levels := {}
	for id in ids:
		levels[id] = int(perks[id])
	return {"perks": ids, "looted": looted, "levels": levels}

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
	# Optional: a save from before levels has none.
	var levels: Variant = data.get("levels", {})
	if not levels is Dictionary:
		return false
	for id in levels:
		if not id is String or not seen.has(id) or not _count(levels[id], MOST_LEVELS) or int(levels[id]) < 1:
			return false
	return true

static func _def_in(content: Dictionary, id: String) -> Dictionary:
	for p in content["skills"]["perks"]:
		if p["id"] == id:
			return p
	return {}

## The skills of a saved record, id -> level. In a save from before levels a skill had one strength: it gets the first
## level that is as good ("was" in the data), so nobody loses anything.
static func levels_in(data: Dictionary, content: Dictionary) -> Dictionary:
	var out := {}
	var levels: Dictionary = data.get("levels", {})
	for saved in data.get("perks", []):
		var def := _def_in(content, str(RENAMED.get(saved, saved)))
		if def.is_empty():
			continue
		var at := int(levels.get(saved, 1)) if data.has("levels") else int(def.get("was", 1))
		out[def["id"]] = maxi(int(out.get(def["id"], 0)), mini(at, _last(def) if _last(def) > 0 else MOST_LEVELS))
	return out

## Coins for the levels of skills there are no more (Fit Guards went into Drill): what the goods were worth.
static func paid_back(data: Dictionary, content: Dictionary) -> int:
	var out := 0
	for id in content["skills"]["gone"]:
		if id in data.get("perks", []):
			for worth_of_one in content["skills"]["gone"][id].slice(0, int(data.get("levels", {}).get(id, 1))):
				out += int(worth_of_one)
	return out

static func _saved_power(data: Dictionary, content: Dictionary, id: String) -> float:
	return _gives(_def_in(content, id), int(levels_in(data, content).get(id, 0)))

## Extra bag slots a saved record gives (the save checks the bag before the world exists).
static func saved_slots(data: Dictionary, content: Dictionary) -> int:
	return int(_saved_power(data, content, "g_bag"))

## How much more every store holds with a saved record (the stores are checked before the world exists too).
static func saved_store(data: Dictionary, content: Dictionary) -> float:
	return 1.0 + _saved_power(data, content, "w_store") + _saved_power(data, content, "w_more")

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
	perks = levels_in(data, sim.config["content"])
	sim.neighbors.coins += paid_back(data, sim.config["content"])
	looted = int(data.get("looted", 0))
	_apply()
