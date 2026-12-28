extends RefCounted
## SKILLS (owner, 2026-12-22): a skill is bought with goods; coins may stand in for the goods that are short, for half of
## what the price is worth at most.
## FEWER AND BIGGER (owner, 2026-12-28: picked "Fewer, bigger skills", "The last level does something new", "Pick a list,
## the town buys" and "Two skills that work together"; asked about taking one back: "No, what I pick stays"): 43 skills in
## eight trees instead of 74. Each has three levels; the third one also does something new ("new" in the data). The top
## one of every tree goes on after that without an end.
## EFFECTS: what a level gives has names of its own ("gives": effect -> figures), and one skill may give several. The rest of
## the game asks only for effects: has(effect), power(effect). "x_..." are the new things, "o_..." opens a recipe, "d_..."
## belongs to two skills together ("pairs": both have to be learned, one level each is enough).
## A BUDGET (owner, 2026-12-23: "make sure that I cannot just buy every skill, I have to budget"): every level makes all
## others dearer ("dearer").
## FORKS (owner, 2026-12-28): in every tree two skills stand side by side and only one can be had in a run.
## THE LIST: what the player wants next, in order. The town saves up for the first one (sim_chores.wish) and buys it as soon
## as there is enough to spare; never with coins, nor with what is kept safe. Not in the practice land 0.
## LATER TREES (owner, 2026-12-24): Command opens with Settlers, Engineer with Engineers, Powder with the second city.
## Saves from before 2026-12-28 ("before" in the data): each old skill counts for the new one it went into, and whatever it
## gave that the new levels do not give yet stays ("kept"), so nobody loses anything.
## Every figure stands in data/skills.json, checked by scripts/core/skills_check.gd.
const Spoils = preload("res://scripts/sim/sim_spoils.gd")
const Content = preload("res://scripts/core/content.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Nests = preload("res://scripts/sim/sim_nests.gd")
const Check = preload("res://scripts/core/skills_check.gd")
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
## Learned skills, id -> level.
var perks: Dictionary = {}
## Nests already paid for by Salvage.
var looted := 0
## What the player wants next, in order: a skill stands in it once for each level.
var queue: Array = []
const QUEUE_MOST := 12
## Effects of old skills that are more than what the new levels give.
var kept: Dictionary = {}
## Effect -> true, for everything learned (gifts of the steps are not in it). Rebuilt when `perks` changes.
var _owned: Dictionary = {}
## Effect -> its figures now, kept because people and machines ask every step.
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
## Is this effect there? Every skill gives one with its own name from its first level on.
func has(id: String) -> bool:
	return _owned.has(id)

## 0 = not learned.
func level(id: String) -> int:
	return int(perks.get(id, 0))

## The last level of a skill, 0 = there is none.
func last_level(id: String) -> int:
	return _last(_defs[id])

static func _last(def: Dictionary) -> int:
	return 0 if def.has("endless") else def["levels"].size()

## Nothing more to buy here.
func finished(id: String) -> bool:
	return last_level(id) > 0 and level(id) >= last_level(id)

## What an effect amounts to now, 0.0 while it is not there. `which`: some have two figures (Light feet: walking and
## gathering). What a figure means stands beside each skill in the data ("gains").
func power(id: String, which: int = 0) -> float:
	return _now[id][which] if _now.has(id) else 0.0

## Everything a skill gives at a level: effect -> figures.
static func _gives(def: Dictionary, at: int) -> Dictionary:
	if at <= 0:
		return {}
	var levels: Array = def["levels"]
	var out: Dictionary = levels[mini(at, levels.size()) - 1]["gives"].duplicate()
	if at > levels.size() and def.has("endless"):
		for effect in def["endless"]["step"]:
			var step: Array = def["endless"]["step"][effect]
			out[effect] = range(step.size()).map(func(i): return float(out[effect][i]) + float(step[i]) * (at - levels.size()))
	return out

## The better one of two: for "every so many" the smaller figure.
static func _better_of(effect: String, a: Array, b: Array) -> Array:
	return range(a.size()).map(func(i): return minf(float(a[i]), float(b[i])) if effect in Check.FEWER else maxf(float(a[i]), float(b[i])))

## All effects of these skills together, with what was kept from before.
static func effects_of(levels: Dictionary, keeps: Dictionary, defs: Dictionary, pairs: Dictionary) -> Dictionary:
	var out := {}
	for id in levels:
		var gives := _gives(defs[id], int(levels[id]))
		for effect in gives:
			out[effect] = gives[effect].map(func(n): return float(n))
	for effect in keeps:
		out[effect] = _better_of(effect, out[effect], keeps[effect]) if out.has(effect) else keeps[effect].duplicate()
	for pair in pairs:
		if pairs[pair]["of"].all(func(id): return levels.has(id)):
			out[pair] = [1.0]
	return out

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

# --- nests ----------------------------------------------------------------------------------------
func cleared_nests() -> int:
	return sim.nests.nests.filter(func(nest): return nest["cleared"]).size()

# --- recipes --------------------------------------------------------------------------------------
func recipe_perks(recipe_id: String) -> Array:
	return _recipes.get(recipe_id, {}).get("skill", [])

## The third level of a skill opens recipes. A line of a machine is also open once a machine is big enough.
func recipe_open(recipe_id: String) -> bool:
	if recipe_perks(recipe_id).is_empty() or _owned.has("o_" + recipe_id):
		return true
	return _recipes[recipe_id].has("line") and sim.stations.values().any(func(st): return st.line_of != "" and st.recipe_id == recipe_id)

## Is a product line open on a machine of this level? Big enough, or learned (then every one has it).
func line_open(recipe_id: String, level: int) -> bool:
	return _recipes[recipe_id].has("line") and (level >= int(_recipes[recipe_id]["line"]) or _owned.has("o_" + recipe_id))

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

## The skill that opens a recipe, and how its button calls it: "Well oiled 3".
func _nearest_perk(recipe_id: String) -> String:
	var ids := recipe_perks(recipe_id)
	return str(ids[0]) if not ids.is_empty() else ""

func asks(id: String) -> String:
	return "%s %d" % [_name(id), _defs[id]["levels"].size()]

# --- learning -------------------------------------------------------------------------------------
func _name(id: String) -> String:
	return str(_defs[id]["name"])

## `owned`: skills, id -> level. Any one of those in the row below will do.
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
	return _asked(id, level(id) + 1) if not finished(id) else {}

func _asked(id: String, at: int) -> Dictionary:
	var out := _cost_at(_defs[id], at)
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
	var known: int = def["levels"].size()
	var row: Dictionary = def["levels"][at - 1]["cost"] if at <= known else def["endless"]["cost"]
	var dearer := pow(float(def["endless"]["rate"]), at - known - 1) if at > known else 1.0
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
	if not _links_ok(perks, id):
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
		if _links_ok(perks, id) and not finished(id) and problem(id) == "":
			return true
	return false

## How much of a branch is learned, 0..1 (of the endless one its three plain levels).
func progress(branch: String) -> float:
	var got := 0
	var all := 0
	for id in _defs:
		if _defs[id]["branch"] == branch and not _on_people(id) and closed_by(id) == "":
			all += _defs[id]["levels"].size()
			got += mini(level(id), _defs[id]["levels"].size())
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
	var beds := power("w_beds")
	perks[id] = level(id) + 1
	queue.erase(id)
	_tidy()
	_apply()
	sim.sync_lines()
	pay_loot()
	if power("w_beds") != beds:
		sim.housing.assign_beds()
	return {"ok": true, "reason": "%s %d learned." % [_name(id), level(id)]}

# --- the list -------------------------------------------------------------------------------------
func list_open() -> bool:
	return sim.settlement.land.number != 0

## What would be learned once everything on the list is.
func _ahead() -> Dictionary:
	var out := perks.duplicate()
	for id in queue:
		out[id] = int(out.get(id, 0)) + 1
	return out

## "" = its next level can go on the list.
func list_problem(id: String) -> String:
	if not list_open() or not _defs.has(id) or not branch_open(_defs[id]["branch"]):
		return "Not here."
	var ahead := _ahead()
	var fork := str(_defs[id].get("fork", ""))
	if fork != "" and ahead.has(fork) and not ahead.has(id):
		return "You chose %s." % _name(fork)
	if last_level(id) > 0 and int(ahead.get(id, 0)) >= last_level(id):
		return "All of it is on the list."
	if not _links_ok(ahead, id):
		return _words(id, "link") + "."
	return "The list is full." if queue.size() >= QUEUE_MOST else ""

func list_add(id: String) -> Dictionary:
	var why := list_problem(id)
	if why == "":
		queue.append(id)
	return {"ok": why == "", "reason": why}

## Its last level comes off the list, and what hung on it goes with it.
func list_drop(id: String) -> Dictionary:
	var at := queue.rfind(id)
	if at < 0:
		return {"ok": false, "reason": "It is not on the list."}
	queue.remove_at(at)
	_tidy()
	return {"ok": true, "reason": ""}

## What can never be bought any more leaves the list.
func _tidy() -> void:
	var before := queue
	queue = []
	for id in before:
		if list_problem(id) == "":
			queue.append(id)

## What the town saves up for ({} = nothing).
func saves_for() -> Dictionary:
	return cost_of(queue[0]) if not queue.is_empty() and list_open() else {}

## With the chores (sim_chores.step): the first one of the list, as soon as there is enough to spare.
func buy_next() -> void:
	if queue.is_empty() or not list_open():
		return
	if problem(queue[0]) not in ["", "goods"] or finished(queue[0]):
		_tidy()
		return
	var cost := saves_for()
	if cost.is_empty() or not sim.chores.spare(cost, true):
		return
	var id: String = queue[0]
	if learn(id)["ok"]:
		sim.emit_event({"type": "skill_learned", "id": id, "name": _name(id), "level": level(id)})

## [{id, name, icon, level}] in order, and what the first one still waits for: {good: how many are short}.
func list_view() -> Dictionary:
	var rows: Array = []
	var at := perks.duplicate()
	for id in queue:
		at[id] = int(at.get(id, 0)) + 1
		rows.append({"id": id, "name": _name(id), "icon": _defs[id]["icon"], "branch": _defs[id]["branch"], "level": at[id]})
	return {"open": list_open(), "rows": rows, "waits": sim.chores.short_of(saves_for())}

# --- effects --------------------------------------------------------------------------------------
## Bring the bag, the machines and the people in line with what is owned.
func _apply() -> void:
	_now = effects_of(perks, kept, _defs, _rules["pairs"])
	_owned = {}
	for effect in _now:
		_owned[effect] = true
	# The gifts of the steps to the Warden (sim_steps.gd) come on top; they never count as a learned skill.
	var gifts: Dictionary = sim.steps.gives()
	for id in gifts:
		var had: Array = _now.get(id, gifts[id].map(func(_n): return 0.0))
		_now[id] = range(had.size()).map(func(i): return float(had[i]) + float(gifts[id][i]))
	sim.strategy.set_skills(int(power("g_bag")), power("g_feet"), power("g_feet", 1), maxi(1, int(power("g_hero"))), power("g_hero", 1), has("g_axe"))
	sim.settlement.set_skills(1.0 + power("w_store") + power("w_more"), 1.0 - power("w_land"))
	sim.settlement.raise_share = 1.0 - power("x_cheap")
	sim.settlement.first_level = 2 if has("x_ahead") else 1
	sim.settlement.land.sooner = 2.0 if has("x_regrow") else 1.0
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
	station.double_every = 5 if has("x_fifth") else 0
	station.one_more = 1 if station.kind == "powder_mill" and has("x_grain") else 0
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
		for good in _rules["loot"]:
			goods[good] = int(goods.get(good, 0)) + int(_rules["loot"][good])
	return sim.nests.give(goods) if not goods.is_empty() else {}

## The most goods all nests together can pay, with Salvage (a full town keeps them in the cache).
static func most_from_nests(content: Dictionary, count: int) -> int:
	var each := 0
	for part in content["nests"]["grades"]:
		each = maxi(each, _all_of(part["reward"]))
	return (each * int(content["nests"]["fast"]["goods"]) + Spoils.most_goods(content) + _all_of(content["skills"]["loot"])) * count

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

## Cheap land: a square that was just claimed brings some of its own good.
func land_claimed(section: Vector2i) -> void:
	var many := int(power("x_gift"))
	if many > 0:
		var good := str({"forest": "wood", "scrap": "scrap", "farm": "food"}.get(sim.settlement.land.type_of(section), "stone"))
		sim.nests.give({good: many}) # what finds no room waits in the cache

# --- for the screen -------------------------------------------------------------------------------
func view(branch: String) -> Dictionary:
	var list: Array = []
	for id in _defs:
		if _defs[id]["branch"] == branch and not _on_people(id):
			list.append(_perk_view(id))
	return {"coins": int(sim.neighbors.coins), "perks": list, "dearer": dearer()}

func _perk_view(id: String) -> Dictionary:
	var p: Dictionary = _defs[id]
	var done := finished(id)
	var at := level(id)
	var block := "" if done else problem(id)
	var cost := cost_of(id)
	var have := {}
	for good in cost:
		have[good] = sim.inventory.available(good)
	var asked := {"coins": 0, "short": false} if done else price_of(id)
	var now := _gives(p, at)
	var next := {} if done else _gives(p, at + 1)
	var gains: Array = []
	for g in p["gains"]:
		var start := float(g.get("from", 0.0))
		var here: Array = now.get(g["of"], [])
		var then: Array = next.get(g["of"], [])
		gains.append({"icon": g["icon"], "form": g["form"], "now": float(here[g["at"]]) if not here.is_empty() else start, "next": 0.0 if done else float(then[g["at"]]) if not then.is_empty() else start})
	var recipes: Array = p.get("recipes", []).map(func(r): return {"in": _units(_recipes[r]["inputs"]), "out": _units(_recipes[r]["outputs"])})
	var pairs: Array = []
	for pair in _rules["pairs"]:
		var both: Array = _rules["pairs"][pair]["of"]
		if id in both:
			var other := str(both[1] if both[0] == id else both[0])
			pairs.append({"with": _name(other), "icon": _defs[other]["icon"], "text": _rules["pairs"][pair]["text"], "on": has(pair)})
	return {"id": id, "name": p["name"], "icon": p["icon"], "tier": int(p["tier"]), "col": float(p["col"]), "text": p["text"], "recipes": recipes,
		"new": p["new"], "new_at": p["levels"].size(), "pairs": pairs, "listed": queue.count(id), "place": queue.find(id) + 1, "can_list": list_problem(id) == "",
		"cost": cost, "have": have, "coins": int(asked["coins"]), "short": asked["short"], "needs": p["needs"].duplicate(), "fork": str(p.get("fork", "")), "fork_name": _name(p["fork"]) if p.has("fork") else "",
		"paid": 1.0 - float(_missing_worth(cost)) / maxi(1, worth(cost)), "coin_share": coin_share(id),
		"level": at, "last": last_level(id), "done": done, "gains": gains,
		"learned": at > 0, "block": block, "words": _words(id, block)}

static func _units(goods: Dictionary) -> Dictionary:
	var out := {}
	for good in goods:
		out[good] = int(goods[good])
	return out

# --- save -----------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if perks.is_empty() and looted == 0 and queue.is_empty() and kept.is_empty():
		return {}
	var ids := perks.keys()
	ids.sort()
	var levels := {}
	for id in ids:
		levels[id] = int(perks[id])
	var out := {"set": SET, "perks": ids, "looted": looted, "levels": levels}
	if not queue.is_empty():
		out["queue"] = queue.duplicate()
	if not kept.is_empty():
		out["kept"] = kept.duplicate(true)
	return out

## Which skills a save speaks of: 2 = those since 2026-12-28.
const SET := 2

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
	if not data.get("set", 1) is int or not int(data.get("set", 1)) in [1, SET]:
		return false
	var wants: Variant = data.get("queue", [])
	if not wants is Array or wants.size() > QUEUE_MOST or not wants.all(func(id): return id is String):
		return false
	var keeps: Variant = data.get("kept", {})
	if not keeps is Dictionary:
		return false
	for effect in keeps:
		if not Check.EFFECTS.has(effect) or not keeps[effect] is Array or keeps[effect].size() != int(Check.EFFECTS[effect]) or not keeps[effect].all(func(n): return n is float and is_finite(n) and n >= 0.0 and n <= 100.0):
			return false
	return true

static func _def_in(content: Dictionary, id: String) -> Dictionary:
	for p in content["skills"]["perks"]:
		if p["id"] == id:
			return p
	return {}

## The skills of a saved record, id -> level.
static func levels_in(data: Dictionary, content: Dictionary) -> Dictionary:
	var out := {}
	var levels: Dictionary = data.get("levels", {})
	if int(data.get("set", 1)) == SET:
		for id in data.get("perks", []):
			var def := _def_in(content, id)
			if not def.is_empty():
				out[id] = clampi(int(levels.get(id, 1)), 1, _last(def) if _last(def) > 0 else MOST_LEVELS)
		return out
	# From before 2026-12-28: of five levels the first counts as the first of three, the third as the second, the last as the
	# third; a skill that had only one is worth one.
	var had := _had(data, content)
	for id in had:
		var row: Dictionary = content["skills"]["before"][id]
		var steps: int = row.get("gives", [0]).size()
		var at := int(had[id]) if row.has("step") else 1 if steps == 1 else ceili(float(had[id]) * 3.0 / steps)
		out[row["now"]] = maxi(int(out.get(row["now"], 0)), at)
	# The other side of a fork may have been there too: both stay (older rule).
	return out

## The old skills of a save from before, id -> level. One from before levels has none: it gets the first level that is as good
## ("was").
static func _had(data: Dictionary, content: Dictionary) -> Dictionary:
	var out := {}
	var before: Dictionary = content["skills"]["before"]
	var levels: Dictionary = data.get("levels", {})
	for saved in data.get("perks", []):
		var id := str(RENAMED.get(saved, saved))
		if not before.has(id):
			continue
		var at := int(levels.get(saved, 1)) if data.has("levels") else int(before[id].get("was", 1))
		out[id] = maxi(int(out.get(id, 0)), at if before[id].has("step") else mini(at, before[id].get("gives", [0]).size()))
	return out

## What the old skills gave and the new levels do not: effect -> figures.
static func kept_in(data: Dictionary, content: Dictionary) -> Dictionary:
	if int(data.get("set", 1)) == SET:
		return data.get("kept", {}).duplicate(true)
	var rules: Dictionary = content["skills"]
	var defs := {}
	for p in rules["perks"]:
		defs[p["id"]] = p
	var here := effects_of(levels_in(data, content), {}, defs, {})
	var out := {}
	var had := _had(data, content)
	for id in had:
		var row: Dictionary = rules["before"][id]
		var gave := {}
		for recipe in row.get("opens", []):
			gave["o_" + str(recipe)] = [1.0]
		if row.has("step"):
			gave[id] = [float(row["step"]) * int(had[id])]
		elif row.has("gives"):
			gave[id] = row["gives"][int(had[id]) - 1].map(func(n): return float(n))
		for effect in gave:
			if not here.has(effect) or _better_of(effect, here[effect], gave[effect]) != here[effect]:
				out[effect] = gave[effect]
	return out

## Coins for the levels of skills there are no more (Fit Guards went into Drill): what the goods were worth.
static func paid_back(data: Dictionary, content: Dictionary) -> int:
	var out := 0
	for id in content["skills"]["gone"]:
		if id in data.get("perks", []):
			for worth_of_one in content["skills"]["gone"][id].slice(0, int(data.get("levels", {}).get(id, 1))):
				out += int(worth_of_one)
	return out

static func _saved_power(data: Dictionary, content: Dictionary, effect: String) -> float:
	var levels := levels_in(data, content)
	var defs := {}
	for p in content["skills"]["perks"]:
		if levels.has(p["id"]):
			defs[p["id"]] = p
	return float(effects_of(levels, kept_in(data, content), defs, {}).get(effect, [0.0])[0])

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
	kept = kept_in(data, sim.config["content"])
	queue = data.get("queue", []).filter(func(id): return _defs.has(id))
	sim.neighbors.coins += paid_back(data, sim.config["content"])
	looted = int(data.get("looted", 0))
	_apply()
