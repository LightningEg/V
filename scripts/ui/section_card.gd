extends RefCounted
## Stage 3, M4-11 (master 3i, 4.8, U11): the section card on the Map. A view model only (the Card renders
## it, world_map.gd routes the [Claim this land] button through the strategy command); nothing here
## changes the game.
##  - contents as pictures with a number (the words wait behind More), plus a find, the road toward a
##    village, or a nest in or next to it;
##  - the claim cost, which grows with the land you own and how far out it lies (settlement.claim_cost) and, outside the home
##    valley, the coins (SimCommands.claim_coins);
##  - a checklist (U11): every step not met, the first blocker on top, then one ✓ line for the rest;
##  - "Far from storage (N s): goods will be slow" when the round trip to the nearest hub is past the ring
##    (sim_hubs.gd, from the workers' own walk times).
const Valley = preload("res://scripts/core/valley.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const Commands = preload("res://scripts/sim/sim_commands.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const WorldOut = preload("res://scripts/world/world_out.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const FitLines = preload("res://scripts/ui/fit_lines.gd")
## Checklist step ids in the order they are checked and shown.
const STEPS := ["explored", "no_nest", "touches", "coins", "goods"]

static func cost_words(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for g in cost:
		parts.append("%d %s" % [int(cost[g]), str(g)])
	return " ".join(parts)

## Units rounded the way the card shows them: ~10s above 20, exact below.
static func rounded(units: int) -> String:
	return ("~%d" % (roundi(units / 10.0) * 10)) if units > 20 else str(units)

## What lives in a section (counted from the field nodes): {"wood": units, "trees": n, "scrap": units,
## "piles": n, "food": units, "bushes": n}.
static func contents(sim, s: Vector2i) -> Dictionary:
	var out := {"wood": 0, "trees": 0, "scrap": 0, "piles": 0, "food": 0, "bushes": 0}
	var fields = sim.fields
	for id in fields.order:
		var node: Dictionary = fields.nodes[id]
		if int(node["units"]) <= 0 or Valley.section_at(node["point"]) != s:
			continue
		var kind := str(node["kind"])
		out[kind] = int(out[kind]) + int(node["units"])
		var shape: String = {"wood": "trees", "scrap": "piles", "food": "bushes"}[kind]
		out[shape] = int(out[shape]) + 1
	return out

## "~120 wood · 6 scrap piles · 3 bushes · regrows", or "Open land" when nothing grows there.
static func contents_line(sim, s: Vector2i) -> String:
	var c := contents(sim, s)
	var parts: PackedStringArray = []
	if int(c["trees"]) > 0:
		parts.append("%s wood" % rounded(int(c["wood"])))
	if int(c["piles"]) > 0:
		parts.append("%d scrap pile%s" % [int(c["piles"]), "" if int(c["piles"]) == 1 else "s"])
	if int(c["bushes"]) > 0:
		parts.append("%d bush%s" % [int(c["bushes"]), "" if int(c["bushes"]) == 1 else "es"])
	if parts.is_empty():
		return "Open land"
	if int(c["trees"]) > 0 or int(c["bushes"]) > 0:
		parts.append("regrows")
	return " · ".join(parts)

## The same as pictures with a number for the first page of the card.
static func facts(sim, s: Vector2i) -> Array:
	var c := contents(sim, s)
	var out: Array = []
	for entry in [["wood", int(c["wood"])], ["scrap", int(c["piles"])], ["food", int(c["bushes"])]]:
		if entry[1] > 0:
			out.append({"good": entry[0], "text": rounded(entry[1]) if entry[0] == "wood" else "×%d" % entry[1]})
	out.append_array(danger(sim, s))
	var p: Dictionary = sim.land.place_at(s)
	if not p.is_empty() and sim.land.on_map(sim.settlement, p):
		out.append({"icon": sim.land.rule(p)["icon"], "text": sim.land.rule(p)["name"], "tint": Color("#17403a")})
	return out

## What owning it gives (owner, 2026-12-27: "I dont undersyand the bonuses"). All of it counts for the whole town and adds
## up with your other lands: "now" is what all of them give together.
static func gives(sim, s: Vector2i, job: String) -> Array:
	var land = sim.settlement.land
	var type: String = land.type_of(s)
	var out: Array = []
	if s == land.HQ or s == land.pass_at() or not land.HOME_OF.has(type):
		return out
	if land.LAND_GOOD.has(type):
		var good: String = land.LAND_GOOD[type]
		out.append({"icon": "people", "who": "Whole town", "text": "%s gathered +%d%% (now +%d%%)" % [good.capitalize(), roundi(land.LAND_STEP * 100.0), roundi((land.gather_bonus(good, sim.settlement.owned) - 1.0) * 100.0)]})
		if not sim.settlement.owned.has(s) and land.has_jobs() and (type != "scrap" or not Valley.is_home(s)): # home scrap turns up by itself, day by day
			out.append({"icon": "sprout", "who": "On this land", "text": "%s come back twice as fast once it is yours" % {"forest": "Trees", "scrap": "Piles", "farm": "Bushes"}[type]})
	var groups := {}
	for kind in land.HOME_OF[type]:
		if ReleaseGate.building_shown(sim, kind):
			var more := roundi(land.home_step(kind) * 100.0)
			groups[more] = groups.get(more, []) + [str(sim.settlement.spec(kind).get("name", kind))]
	if not groups.is_empty():
		out.append({"icon": "cog", "who": "Whole town", "text": " · ".join(PackedStringArray(groups.keys().map(func(more): return "%s +%d%%" % [", ".join(groups[more]), more])))})
	var own: Dictionary = land.trait_of(s)
	if not own.is_empty():
		out.append({"icon": own["icon"], "who": "Whole town", "text": str(own["text"])})
	var work: Dictionary = land.data.get("jobs", {}).get(job, {})
	if not work.is_empty():
		out.append({"icon": work["icon"], "who": "Bonus: %s" % work["name"], "text": str(work["text"]) if land.level_of(s) == 0 else "%s (level %d)" % [WorldOut.gain_words(land, job, land.level_of(s)).capitalize(), land.level_of(s) + 1]})
	return out

## One to three skulls for land that is not yours, and how many more of them owning it draws. Before you have seen
## it the skulls are all you know.
static func danger(sim, s: Vector2i) -> Array:
	var skulls := Valley.depth(s)
	if s == sim.settlement.land.pass_at():
		return [] if sim.warden.is_open() else [{"icon": "skull", "count": 4, "text": "", "tint": Color("#c0392b")}]
	if sim.settlement.owned.has(s):
		return []
	var seen: bool = sim.settlement.is_revealed(s) and sim.raids.enabled
	if skulls == 0 and not seen:
		return []
	return [{"icon": "skull", "count": maxi(skulls, 1), "text": "+%d" % sim.raids.price_of_land(s) if seen else "", "tint": Color("#c0392b")}]

## A find, the road toward a village, or a nest in or next to the section (one line each, nearest first).
static func nearby_lines(world, s: Vector2i) -> Array:
	var sim = world.sim
	var town = world.settlement
	var out: Array = []
	var risk = world.get("risk")
	if risk == null:
		risk = sim.get("risk")
	if risk != null and "sites" in risk:
		for i in range(risk.sites.size()):
			if risk.shown(i) and Valley.section_at(risk.sites[i]) == s:
				out.append("? A find here")
				break
	var nb = sim.neighbors
	for id in nb.order:
		if not nb.places.has(id) or not nb.found(id):
			continue
		var at: Vector2i = nb.places[id]["section"]
		if at == s:
			out.append("⚑ %s is here" % str(nb.def(id)["name"]))
		elif absi(at.x - s.x) + absi(at.y - s.y) == 1:
			out.append("Road toward %s" % str(nb.def(id)["name"]))
	if town.nest_in(s) != "":
		out.append("☠ %s in this land" % town.nest_in(s))
	else:
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if town.nest_sections.has(s + d) and town.is_revealed(s + d):
				out.append("☠ %s next to it" % str(town.nest_sections[s + d]))
				break
	return out

## The claim cost: goods (growing with the land you own) and, outside the home valley, coins.
static func cost_line(world, s: Vector2i) -> String:
	var line := "Claim cost: " + cost_words(world.settlement.claim_cost(s))
	var coins: int = Commands.claim_coins(world.sim, s)
	if coins > 0:
		line += " %d coins" % coins
	return line

## The checklist (U11): [{id, ok, text}] in STEPS order. `text` says what to do when the step is not met.
static func checklist(world, s: Vector2i) -> Array:
	var town = world.settlement
	var sim = world.sim
	var rows: Array = []
	var seen: bool = town.is_revealed(s)
	rows.append({"id": "explored", "ok": seen, "text": "Explore it first: walk there to lift the fog." if not seen else "Explored"})
	var nest: bool = seen and town.nest_in(s) != ""
	rows.append({"id": "no_nest", "ok": not nest, "text": ("Clear the %s first." % town.nest_in(s)) if nest else "No nest"})
	var touches: bool = town.touches(s)
	rows.append({"id": "touches", "ok": touches, "text": "Touches your land" if touches else "It must touch land you own."})
	var coins: int = Commands.claim_coins(sim, s)
	if coins > 0:
		var have := int(sim.neighbors.coins)
		rows.append({"id": "coins", "ok": have >= coins, "text": ("Coins %d/%d" % [mini(have, coins), coins]) if have < coins else "Coins"})
	var goods: Array = town.claim_goods_lines(s)
	rows.append({"id": "goods", "ok": goods.is_empty(), "text": "Goods" if goods.is_empty() else " · ".join(goods)})
	return rows

## The first step not met ("" when the land can be claimed).
static func first_blocker(world, s: Vector2i) -> String:
	for row in checklist(world, s):
		if not bool(row["ok"]):
			return str(row["id"])
	return ""

## The card's checklist lines: ✗ rows in order (first blocker on top), then one ✓ line for the rest.
static func checklist_lines(world, s: Vector2i) -> Array:
	var bad: Array = []
	var good: PackedStringArray = []
	for row in checklist(world, s):
		if bool(row["ok"]):
			good.append(str(row["text"]))
		else:
			bad.append("✗ " + str(row["text"]))
	if not good.is_empty():
		bad.append("✓ " + " · ".join(good))
	return bad

## The section card model. `round_trip`: seconds to the nearest hub and back (< 0 = work it out here).
static func model(world, s: Vector2i, round_trip: float = -1.0) -> Dictionary:
	var town = world.settlement
	var sim = world.sim
	var seen: bool = town.is_revealed(s)
	var info: Array = town.region_info(s) if seen else ["Unexplored land", "Walk there to lift the fog"]
	var lines: Array = []
	var more: Array = []
	if seen:
		more.append(contents_line(sim, s))
		var p: Dictionary = town.land.place_at(s)
		if not p.is_empty() and town.land.on_map(town, p):
			lines.append(str(town.land.rule(p)["text"]))
		lines.append_array(nearby_lines(world, s))
	if round_trip < 0.0 and seen:
		round_trip = Hubs.round_trip(sim, Valley.section_center(s))
	var far: bool = round_trip > Hubs.ring_seconds(world.config)
	var model := {"title": str(info[0]).to_upper() if seen and not town.land.trait_of(s).is_empty() else "%s · %s" % [str(info[0]).to_upper(), str(info[1])], "facts": facts(sim, s) if seen else danger(sim, s), "lines": lines, "more_lines": more, "bars": [], "steppers": [], "chips": [], "buttons": []}
	model["gives"] = gives(sim, s, town.land.bonus_of(s)) if seen else []
	if seen and town.nest_in(s) != "":
		var nest: Dictionary = sim.nests.nest_at(s)
		if not nest.is_empty() and not nest.has("pass"):
			model["fits"] = FitLines.rows(sim, nest["enemies"])
	if town.owned.has(s):
		model["badge"] = "Yours"
		if far:
			lines.append("Far from storage: %d s there and back" % roundi(round_trip))
		return model
	if not Valley.valid_section(s):
		return model
	if s == town.land.pass_at(): # nobody's land, ever: there is no price to it
		model["more_lines"] = []
		model["badge"] = "Open" if sim.warden.is_open() else "Shut"
		return model
	more.append(cost_line(world, s))
	if first_blocker(world, s) == "":
		more.append("✓ Ready: tap Claim this land.")
	else:
		# The first page names the next step only.
		var steps := checklist_lines(world, s)
		if first_blocker(world, s) == "goods":
			# What is short as pictures; the reserves behind it are explained on the second page.
			var price: Dictionary = town.claim_cost(s)
			for good in price:
				var have: int = sim.inventory.available(good)
				if have < int(price[good]):
					model["chips"].append({"good": good, "text": "%d/%d" % [have, int(price[good])], "short": true})
			more.append(steps[0])
		else:
			lines.append(steps[0])
		more.append_array(steps.slice(1))
		# Only goods (or coins) are missing: what the town saves for, or "Saving after houses are stocked".
		if town.claim_gates_clear(s, world.faction.first_assigned):
			var saving: String = ProductionMap.claim_saving_line(sim)
			if saving != "":
				more.append(saving)
	if far:
		lines.append("Far from storage (%d s): goods will be slow" % roundi(round_trip))
	if seen and town.adjacent(s) and town.land.bonus_of(s) != "":
		var comes: Array = town.land.brings(town.land.bonus_of(s), s).filter(town.has_blueprint)
		if not comes.is_empty():
			lines.append("Comes with a %s" % str(town.spec(comes[0])["name"]))
	if seen and town.adjacent(s) and town.land.has_jobs() and town.land.next_step() > 0:
		lines.append("Your land number %d. At %d everybody works %d%% faster" % [town.land.bought() + 1, town.land.next_step(), roundi(town.land.steps_work(town.land.steps_reached() + 1) * 100.0)])
	if seen and town.adjacent(s):
		var caption := "Claim this land · " + cost_words(town.claim_cost(s))
		var coins: int = Commands.claim_coins(sim, s)
		if coins > 0:
			caption += " %d coins" % coins
		model["buttons"].append({"id": "claim", "caption": caption, "primary": true, "disabled": first_blocker(world, s) != ""})
	return model
