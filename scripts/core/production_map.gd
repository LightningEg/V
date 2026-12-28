extends RefCounted
## Phase 0 (clarity): what makes each good, from what, and what uses it, read straight from the
## content files (recipes, buildings, tiers). Pure functions: no sim state, so the Chains screen,
## building cards and tests all read the same answer. Live rates come from SimFlow.
const Content = preload("res://scripts/core/content.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
## Raw goods people and the hero gather from the map.
## Owner decision "Houses first": the claim card's line while a built house still waits on goods.
const HOUSES_FIRST_LINE := "Saving after houses are stocked"
## What comes from what (owner, 2026-12-23: "group the production chain together, here is what planks evolve, here is
## the scrap"): each raw good, what it becomes, and the buildings on that way, first step first.
const CHAINS := [
	{"raw": "wood", "goods": ["planks", "furniture", "fuel"], "buildings": ["lumber_yard", "sawmill", "kiln"]},
	{"raw": "scrap", "goods": ["ammo", "metal", "tools", "steel", "slugs", "components", "gun_parts"], "buildings": ["scrap_yard", "ammo_bench", "smelter", "workshop", "electronics_lab"]},
	{"raw": "food", "goods": ["bread"], "buildings": ["farm"]},
	{"raw": "water", "goods": ["medicine"], "buildings": ["well", "herb_garden"]},
	{"raw": "stone", "goods": ["bricks"], "buildings": ["quarry"]},
	{"raw": "flax", "goods": ["cloth", "clothes"], "buildings": ["flax_field", "loom"]},
	{"raw": "sulphur", "goods": ["powder"], "buildings": ["sulphur_pit", "powder_mill"]},
	{"raw": "salt", "goods": ["salted_fish"], "buildings": ["salt_pan", "fish_house"]},
]
## What each chain pays for (owner, 2026-12-27: "more revising for how it is all connected"), read from the prices
## themselves: a building with most of what its levels cost in goods of the chain, a weapon or armour that is made of
## them, a branch of skills. [{raw, goods, buildings, gear, skills}], names; what is paid half and half is in none.
const MOST := 0.6
static func pays(content: Dictionary) -> Array:
	var worth := {}
	for g in content["goods"]["goods"]:
		worth[str(g["id"])] = float(g.get("value", 1))
	var out: Array = []
	for i in CHAINS.size():
		var here := {"raw": str(CHAINS[i]["raw"]), "goods": CHAINS[i]["goods"].duplicate(), "buildings": [], "gear": [], "skills": [], "homes": []}
		for good in [here["raw"]] + here["goods"]:
			var daily: Dictionary = content["tiers"].get("house_daily_supplies", {})
			if daily.keys().any(func(k): return daily[k].has(good)) or content["tiers"].get("house_comforts", {}).has(good):
				here["homes"].append(good)
		for b in content["buildings"]["buildings"]:
			var costs: Array = b.get("levels", []).map(func(l): return l.get("cost", {}))
			if _mostly(costs.slice(1) if costs.size() > 1 else costs, i, worth):
				here["buildings"].append(str(b.get("name", b["id"])))
		for table in ["weapons", "armour", "shoes"]:
			for id in content["combat"][table]:
				var item: Dictionary = content["combat"][table][id]
				var marks: Array = [] if table != "weapons" else item.get("marks", content["combat"]["marks"].map(func(m): return m["cost"]))
				if _mostly([item["cost"]] + marks, i, worth):
					here["gear"].append(str(item["name"]))
		var branches := {}
		for p in content["skills"]["perks"]:
			if not branches.has(p["branch"]):
				branches[p["branch"]] = []
			branches[p["branch"]] += p["levels"].map(func(l): return l["cost"])
		for branch in branches:
			if _mostly(branches[branch], i, worth):
				here["skills"].append(str(branch))
		out.append(here)
	return out

static func _mostly(costs: Array, chain: int, worth: Dictionary) -> bool:
	var all := 0.0
	var mine := 0.0
	for cost in costs:
		for good in cost:
			var much := float(cost[good]) * float(worth.get(good, 1.0))
			all += much
			if chain_of(str(good)) == chain:
				mine += much
	return all > 0.0 and mine / all >= MOST

static var _in_order: Array = []

## The stored goods, chain by chain: every list of goods shows them in this order.
static func by_chain() -> Array:
	if _in_order.is_empty():
		for chain in CHAINS:
			_in_order += ([chain["raw"]] + chain["goods"]).filter(func(good): return Ledger.KINDS.has(good))
		_in_order += Ledger.KINDS.filter(func(good): return not _in_order.has(good))
	return _in_order

## Which chain a good belongs to, by its place in CHAINS.
static func chain_of(good: String) -> int:
	for i in CHAINS.size():
		if CHAINS[i]["raw"] == good or CHAINS[i]["goods"].has(good):
			return i
	return CHAINS.size()

## A yard rests although its own good is not at its amount: raw goods together take no more of the store.
static func crowded(sim, st) -> bool:
	return not st.paused and not st.alone.is_empty() and sim.job_board.stock_room(str(st.recipe_out.keys()[0])) > 0 and sim.job_board.limit_reached(st)

## The building that brings in a good by itself, with no goods and nobody there ("" = none does).
static func yard_for(content: Dictionary, good: String) -> String:
	for r in content["recipes"]["recipes"]:
		if r.has("alone") and r["outputs"].has(good):
			return building_for_station(content, str(r["station"]))
	return ""

const GATHERED := {"wood": "trees", "scrap": "scrap piles", "food": "berry bushes"}

## Ledger goods in content order: [{id, name, kind}].
static func goods(content: Dictionary) -> Array:
	var out: Array = []
	for g in content["goods"]["goods"]:
		if bool(g.get("ledger", false)):
			out.append({"id": str(g["id"]), "name": str(g.get("name", str(g["id"]).capitalize())), "kind": str(g.get("kind", ""))})
	return out

static func good_name(content: Dictionary, id: String) -> String:
	for g in content["goods"]["goods"]:
		if str(g["id"]) == id:
			return str(g.get("name", id.capitalize()))
	return id.replace("_", " ").capitalize()

## Stage 1: a stock limit in words: "your limit of 12 planks" (override) or
## "the auto limit of 10 planks (2 days of use)".
static func limit_words(sim, good: String, content: Dictionary = {}) -> String:
	var board = sim.job_board
	var name := good_name(content if not content.is_empty() else sim.config["content"], good).to_lower()
	var limit: int = board.effective_limit(good)
	if board.orders.has(good):
		return "the stock order target of %d %s" % [limit,name]
	if limit < 0:
		return "no limit of %s" % name
	if not board.is_auto(good):
		return "your limit of %d %s" % [limit, name]
	if board.RAW.has(good):
		return "%d %s, its share of storage" % [limit, name]
	return "the auto limit of %d %s (%s days of use)" % [limit, name, str(snappedf(board.stock_days, 0.1)).trim_suffix(".0")]

## The building that hosts a station kind ("" if none).
static func building_for_station(content: Dictionary, station: String) -> String:
	for b in content["buildings"]["buildings"]:
		if str(b.get("station", "")) == station:
			return str(b["id"])
	return ""

static func building_name(content: Dictionary, id: String) -> String:
	var b: Dictionary = Content.building(content, id)
	return str(b.get("name", id.replace("_", " ").capitalize())) if not b.is_empty() else id.replace("_", " ").capitalize()

## Recipes a skill opens count only once it is learned (needs `sim`), and one it replaced no longer counts.
static func in_use(r: Dictionary, sim = null) -> bool:
	if sim == null:
		return not r.has("skill") or r.has("line")
	return sim.skills.recipe_open(str(r["id"])) and not sim.skills.recipe_replaced(str(r["id"]))

## Who makes a good: [{type:"gather", from} | {type:"recipe", building, recipe, inputs, outputs, min_tier, seconds}].
static func makers(content: Dictionary, good: String, sim = null) -> Array:
	var out: Array = []
	if GATHERED.has(good):
		out.append({"type": "gather", "from": GATHERED[good]})
	for r in content["recipes"]["recipes"]:
		if (r.get("outputs", {}) as Dictionary).has(good) and in_use(r, sim):
			out.append({"type": "recipe", "building": building_for_station(content, str(r["station"])), "recipe": str(r["id"]), "inputs": r.get("inputs", {}), "outputs": r["outputs"], "min_tier": str(r.get("min_tier", "survivors")), "seconds": float(r.get("work_seconds", 2.0))})
	return out

## What uses a good: recipes that consume it, buildings that cost it, houses that need it daily,
## lamps and winter heating (fuel). [{type, label, ...}] with a short label for each.
static func users(content: Dictionary, good: String, sim = null) -> Array:
	var out: Array = []
	var ledger := {}
	for g in goods(content):
		ledger[g["id"]] = true
	var gear := {}
	for r in content["recipes"]["recipes"]:
		if (r.get("inputs", {}) as Dictionary).has(good) and in_use(r, sim):
			var made: Array = (r["outputs"] as Dictionary).keys()
			var product := str(made[0]) if not made.is_empty() else ""
			var where := building_for_station(content, str(r["station"]))
			if not ledger.has(product):
				# Hero and worker gear (backpacks, hero packs): one line per building, not one per item.
				if not gear.has(where):
					gear[where] = []
				gear[where].append(product.replace("_", " ").capitalize())
				continue
			out.append({"type": "recipe", "building": where, "recipe": str(r["id"]), "product": product, "gear": false, "label": "%s at the %s" % [good_name(content, product), building_name(content, where)]})
	for where in gear:
		out.append({"type": "recipe", "building": where, "gear": true, "items": gear[where], "label": "Gear at the %s (%s)" % [building_name(content, where), ", ".join(gear[where]) if gear[where].size() <= 2 else "%d kinds" % gear[where].size()]})
	# Building costs: each building once (new or upgrade), the list capped so a card stays short.
	var built: Array = []
	for b in content["buildings"]["buildings"]:
		var levels: Array = b.get("levels", [])
		for i in range(levels.size()):
			if (levels[i].get("cost", {}) as Dictionary).has(good):
				built.append(str(b.get("name", b["id"])))
				break
	if not built.is_empty():
		var shown: Array = built.slice(0, 5)
		out.append({"type": "build", "buildings": built, "label": "Building and upgrading: %s%s" % [", ".join(shown), "" if built.size() <= 5 else " and %d more" % (built.size() - 5)]})
	var homes: Array = []
	var daily: Dictionary = content["tiers"].get("house_daily_supplies", {})
	for key in daily:
		if key != "winter_heating" and (daily[key] as Dictionary).has(good):
			homes.append(str(key).replace("_", " L").replace("shelter", "Shelter").replace("house", "House"))
	if not homes.is_empty():
		out.append({"type": "house", "homes": homes, "label": "Daily supplies: " + ", ".join(homes)})
	var enjoyed: Dictionary = content["tiers"].get("house_comforts", {})
	if enjoyed.has(good):
		out.append({"type": "comfort", "label": "Homes enjoy it: House L%d and up" % int(enjoyed[good]["level"])})
	if (daily.get("winter_heating", {}) as Dictionary).has(good):
		out.append({"type": "heating", "label": "Winter heating for houses"})
	if good == "fuel":
		out.append({"type": "lamp", "label": "Lamp posts at night"})
	# V2: training fighters at the Barracks (fighter kit and armour).
	var army: Dictionary = content.get("army", {})
	var trains: Array = []
	for f in army.get("fighters", {}):
		if (army["fighters"][f].get("cost", {}) as Dictionary).has(good):
			trains.append(str(army["fighters"][f].get("name", f)))
	for a in army.get("armour", {}):
		if (army["armour"][a].get("cost", {}) as Dictionary).has(good):
			trains.append("%s armour" % str(army["armour"][a].get("name", a)))
	if not trains.is_empty():
		out.append({"type": "army", "label": "Training fighters: " + ", ".join(trains)})
	# V2: village types that want it now or as they grow (their want ladder).
	var buyers: Array = []
	var types: Dictionary = content.get("trade", {}).get("types", {})
	for t in types:
		if (types[t].get("wants", {}) as Dictionary).has(good) or (types[t].get("ladder", []) as Array).has(good):
			buyers.append(str(types[t].get("name", t)))
	if not buyers.is_empty():
		out.append({"type": "trade", "label": "Villages buy it: " + ", ".join(buyers)})
	return out

## The whole chain behind a good, raw goods first: one line per step, e.g.
## ["Wood: gathered from trees", "Planks: Sawmill turns 2 Wood into 1 Planks", ...].
static func chain_steps(content: Dictionary, good: String, sim = null) -> Array:
	var steps: Array = []
	_walk(content, good, {}, steps, sim)
	return steps

static func _walk(content: Dictionary, good: String, seen: Dictionary, steps: Array, sim = null) -> void:
	if seen.has(good):
		return
	seen[good] = true
	var parts: Array = []
	for m in makers(content, good, sim):
		if m["type"] == "gather":
			parts.append("gathered from " + str(m["from"]))
			continue
		for input in m["inputs"]:
			_walk(content, str(input), seen, steps, sim)
		parts.append(recipe_text(content, m))
	steps.append("%s: %s" % [good_name(content, good), " or ".join(parts) if not parts.is_empty() else "found or traded only"])

## "Sawmill turns 2 Wood into 1 Planks" (or "Well makes 1 Water" with no inputs).
static func recipe_text(content: Dictionary, m: Dictionary) -> String:
	var ins: Array = []
	for g in m["inputs"]:
		ins.append("%d %s" % [int(m["inputs"][g]), good_name(content, str(g))])
	var outs: Array = []
	for g in m["outputs"]:
		outs.append("%d %s" % [int(m["outputs"][g]), good_name(content, str(g))])
	var where := building_name(content, str(m["building"]))
	if ins.is_empty():
		return "%s makes %s" % [where, " + ".join(outs)]
	return "%s turns %s into %s" % [where, " + ".join(ins), " + ".join(outs)]

## Stage 1: what the town saves up for, in words: "the land claim (needs 16 wood, 8 scrap)" or "the next
## plan (...)"; the list is the raw shortfall still missing. "" when nothing is pending.
static func saving_words(sim, content: Dictionary = {}) -> String:
	var board = sim.job_board
	var need: Dictionary = board.pending_need()
	if need.is_empty():
		return ""
	var what := "the land claim" if board.claim_pending() else "the next plan"
	var parts: PackedStringArray = []
	for good in board.RAW:
		var short: int = board.raw_shortfall(str(good), need, true)
		if short > 0:
			parts.append("%d %s" % [short, good_name(content if not content.is_empty() else sim.config["content"], str(good)).to_lower()])
	return what + (" (needs %s)" % ", ".join(parts) if not parts.is_empty() else "")

## The claim card's saving line (derived): "Saving for the land claim (needs ...)" while the town saves for
## it; "Saving after houses are stocked" in its place while a built house waits on goods (owner decision
## "Houses first"); "" when no claim waits only for goods.
static func claim_saving_line(sim, content: Dictionary = {}) -> String:
	var board = sim.job_board
	if board.claim_held_for_houses():
		return HOUSES_FIRST_LINE
	if board.claim_pending():
		return "Saving for " + saving_words(sim, content)
	return ""

## One plain-language line saying what a station is doing and, when idle, the single most
## useful fix. Reads live sim state but changes nothing.
static func station_reason(sim, st) -> String:
	var content: Dictionary = sim.config["content"]
	var bname := building_name(content, str(st.kind))
	var m := {"building": str(st.kind), "inputs": st.recipe_in, "outputs": st.recipe_out}
	match str(st.state):
		"working":
			return "Working: " + recipe_text(content, m)
		"no_operator":
			return "Needs a Maker, or stand here yourself."
		"waiting_input":
			var stock: Dictionary = sim.inventory.stock_snapshot()
			for good in st.recipe_in:
				if int(st.input.get(good, 0)) >= int(st.recipe_in[good]):
					continue
				var gname := good_name(content, str(good))
				var have := int(stock.get(good, 0))
				if have > 0 and sim.job_board.saved_draw(st, str(good), sim.job_board.pending_need()) <= 0 and int(sim.job_board.pending_need().get(good, 0)) > 0:
					return "Needs %s: the %d stored are kept for %s" % [gname, have, saving_words(sim, content)]
				var kept: String = sim.job_board.held_back(st, str(good))
				if kept != "":
					return "Needs %s: the %d stored go to %s" % [gname, have, str(sim.neighbors.def(kept)["name"])]
				if have > 0:
					return "Needs %s: storage has %d but nobody brings it — add a Hauler" % [gname, have]
				var sources: Array = []
				for src in makers(content, str(good), sim):
					if src["type"] == "gather":
						sources.append("a Gatherer (%s)" % src["from"])
					else:
						sources.append("the " + building_name(content, str(src["building"])))
				return "Needs %s and storage has none: it comes from %s" % [gname, " or ".join(sources) if not sources.is_empty() else "trade"]
			return "Waiting for inputs"
		"stock_reached":
			var limit_product := str(st.recipe_out.keys()[0]) if not st.recipe_out.is_empty() else ""
			if crowded(sim, st):
				return "Resting: the rest of storage is kept for other goods"
			return "Resting: %d %s stored. For more: Keep + under More" % [sim.inventory.stock_of(limit_product), good_name(content, limit_product).to_lower()]
		"output_full":
			var product := str(st.recipe_out.keys()[0]) if not st.recipe_out.is_empty() else ""
			if product != "" and sim.job_board.has_limit(product) and sim.job_board.stock_room(product) <= 0:
				return "Paused: storage reached %s (Keep + under More)" % limit_words(sim, product, content)
			if sim.inventory.free_storage() <= 0:
				return "Output full: storage has no room for %s — build or upgrade a Warehouse" % good_name(content, product)
			# Stage 1: processed goods may not take the storage room the pending claim or plan still needs.
			if not sim.job_board.RAW.has(product) and sim.job_board.processed_room(sim.job_board.pending_need()) <= 0:
				return "%s wait at the %s: storage room is kept for %s" % [good_name(content, product), bname.to_lower(), saving_words(sim, content)]
			return "%s wait for room in storage" % good_name(content, product)
	return bname
