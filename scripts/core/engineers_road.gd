extends RefCounted
## Stage 3 (logs/14 §3 G2, §5 Stage 3): two roads to Engineers. Engineers needs a supplied L2 house, and the
## L2 house needs tools (one to upgrade, one in its daily supplies). There are two ways to get them:
##   * buy:     buy tools at the village that sells them (Ashforge), from its stall or with a Trader route;
##   * smelter: become Friendly with the village that sells the smelter blueprint (Ashforge), buy the
##              blueprint (half price when Friendly), build a smelter, a kiln and a workshop, make metal
##              and then tools.
## The goal row and the goal card point at the SHORTER road for the town as it is now. Pure derived logic:
## facts(sim) reads the sim (never writes it); choose(facts) is a pure function of that dictionary.
##
## The estimate counts the steps still missing on each road. A coin or friendship shortfall counts one step
## per COINS_PER_STEP coins (friendship points are coins traded). COINS_PER_STEP is a derived weight for
## comparing the roads, not a game number. A tie goes to the buy road.
const COINS_PER_STEP := 40
## Steps of a road that cannot be taken at all (no village sells what it needs).
const NO_ROAD := 999

## The facts the choice reads. Every value is plain data, so tests can build one by hand.
static func facts(sim) -> Dictionary:
	var nb = sim.neighbors
	var town = sim.settlement
	var tools_village := ""
	var smelter_village := ""
	for id in nb.order:
		if not nb.is_valley(id):
			continue
		var d: Dictionary = nb.def(id)
		if tools_village == "" and d["sells"].has("tools"):
			tools_village = str(id)
		if smelter_village == "" and d.get("blueprints", {}).has("smelter"):
			smelter_village = str(id)
	var f := {
		"tools_village": tools_village, "tools_name": str(nb.def(tools_village)["name"]) if tools_village != "" else "",
		"smelter_village": smelter_village, "smelter_name": str(nb.def(smelter_village)["name"]) if smelter_village != "" else "",
		"coins": int(nb.coins),
		"post": town.has_building("trading_post"),
		"post_site": false,
		"route_tools": false,
		"tools": int(sim.inventory.stock_snapshot().get("tools", 0)),
		"medicine": int(sim.inventory.stock_snapshot().get("medicine", 0)),
		"herb_garden": town.has_building("herb_garden"),
		"smelter_bp": town.blueprints.has("smelter"),
		"smelter": town.has_building("smelter"),
		"kiln": town.has_building("kiln"),
		"workshop": town.has_building("workshop"),
		"l2_house": false,
		"l2_supplied": sim.housing.has_supplied_house(2),
		"tools_needed": 0,
	}
	for site in town.sites:
		if str(site["kind"]) == "trading_post":
			f["post_site"] = true
	for id in sim.housing.house_ids():
		var b: Dictionary = sim.housing.building_of(id)
		if str(b["kind"]) == "house" and sim.housing.level_of(b) >= 2:
			f["l2_house"] = true
	for site in town.sites:
		if str(site["kind"]) == "house" and bool(site.get("upgrade", false)) and int(site.get("level_to", 1)) >= 2:
			f["l2_house"] = true
	# Tools the L2 house still needs: the upgrade (unless done or under way) and one day of its supplies.
	var upgrade_tools := int(town.cost("house", 2).get("tools", 1))
	var supply_tools := int(sim.config["content"]["tiers"].get("house_daily_supplies", {}).get("house_2", {}).get("tools", 1))
	f["tools_needed"] = (0 if f["l2_house"] else upgrade_tools) + (0 if f["l2_supplied"] else supply_tools)
	if tools_village != "":
		f["found"] = nb.found(tools_village)
		f["opened"] = nb.opened(tools_village)
		f["tool_price"] = nb.buy_price(tools_village, "tools")
		for r in nb.routes:
			if int(r["trader_id"]) < 0:
				continue
			for st in r["stops"]:
				if str(st["village"]) == tools_village and (st["load"] as Array).any(func(e): return str(e["good"]) == "tools"):
					f["route_tools"] = true
	else:
		f["found"] = false
		f["opened"] = false
		f["tool_price"] = 0
	if smelter_village != "":
		f["smelter_found"] = nb.found(smelter_village)
		f["smelter_opened"] = nb.opened(smelter_village)
		f["friend_points"] = nb.friend_points(smelter_village)
		f["friendly_at"] = int(nb.friend_cfg().get("friendly", 150))
		var full := int(nb.def(smelter_village)["blueprints"]["smelter"])
		f["bp_price_friendly"] = int(floor(float(full) * float(nb.friend_cfg().get("smelter_discount", 0.5))))
	else:
		f["smelter_found"] = false
		f["smelter_opened"] = false
		f["friend_points"] = 0
		f["friendly_at"] = 0
		f["bp_price_friendly"] = 0
	return f

static func _coin_steps(short: int) -> int:
	return ceili(float(maxi(0, short)) / float(COINS_PER_STEP))

## The buy road: {steps, next} (steps = NO_ROAD when no village sells tools).
static func buy_road(f: Dictionary) -> Dictionary:
	var village := str(f.get("tools_village", ""))
	if village == "":
		return {"steps": NO_ROAD, "next": ""}
	var name := str(f.get("tools_name", village))
	var short := maxi(0, int(f["tools_needed"]) - int(f["tools"]))
	var steps := 0
	var next := ""
	if not bool(f["found"]):
		steps += 1
		next = "find %s (walk the valley)" % name
	if not bool(f["opened"]):
		steps += 1
		if next == "":
			next = "visit %s's stall" % name
	var coin_short := short * int(f.get("tool_price", 0)) - int(f["coins"])
	var coin_steps := _coin_steps(coin_short)
	steps += coin_steps
	if bool(f["route_tools"]):
		if next == "":
			next = "earn %d coins for tools (sell what piles up)" % coin_short if coin_steps > 0 else "tools on the way from %s (route)" % name
	elif bool(f["post"]):
		steps += 1
		if next == "":
			next = "buy tools at %s (set a Trader route)" % name
	else:
		steps += 2
		if next == "":
			next = "buy tools at %s (%s → route)" % [name, "Trading post site" if bool(f.get("post_site", false)) else "Trading post"]
	return {"steps": steps, "next": next}

## The smelter road: {steps, next} (steps = NO_ROAD when no village sells the smelter blueprint).
static func smelter_road(f: Dictionary) -> Dictionary:
	var village := str(f.get("smelter_village", ""))
	if village == "":
		return {"steps": NO_ROAD, "next": ""}
	var name := str(f.get("smelter_name", village))
	var steps := 0
	var next := ""
	if not bool(f["smelter_bp"]):
		if not bool(f["smelter_found"]):
			steps += 1
			next = "find %s (walk the valley)" % name
		if not bool(f["smelter_opened"]):
			steps += 1
			if next == "":
				next = "visit %s's stall" % name
		var friend_short := int(f["friendly_at"]) - int(f["friend_points"])
		if friend_short > 0:
			steps += 1 + _coin_steps(friend_short)
			if next == "":
				next = "Friendly with %s (%d/%d) → smelter blueprint" % [name, int(f["friend_points"]), int(f["friendly_at"])]
		steps += 1 + _coin_steps(int(f["bp_price_friendly"]) - int(f["coins"]))
		if next == "":
			next = "smelter blueprint at %s (%d coins)" % [name, int(f["bp_price_friendly"])]
	for part in [["smelter", "build a smelter"], ["kiln", "build a kiln (fuel for the smelter)"], ["workshop", "build a workshop"]]:
		if not bool(f[part[0]]):
			steps += 1
			if next == "":
				next = str(part[1])
	steps += 1
	if next == "":
		next = "make metal, then tools (smelter → workshop)"
	return {"steps": steps, "next": next}

## The road to take now: {road: "buy"|"smelter"|"house"|"done", next, buy_steps, smelter_steps}.
## "house": the tools are there; the L2 house itself (upgrade, medicine, supplies) is next.
static func choose(f: Dictionary) -> Dictionary:
	if bool(f["l2_supplied"]):
		return {"road": "done", "next": "", "buy_steps": 0, "smelter_steps": 0}
	if int(f["tools"]) >= int(f["tools_needed"]):
		var next := "supply the L2 house (tools and medicine)"
		if not bool(f["l2_house"]):
			next = "upgrade a house to L2 (tools ready)"
		elif int(f.get("medicine", 0)) < 1:
			next = "medicine for the L2 house (%s)" % ("Herb garden" if bool(f.get("herb_garden", false)) else "build a Herb garden")
		return {"road": "house", "next": next, "buy_steps": 0, "smelter_steps": 0}
	var buy := buy_road(f)
	var smelt := smelter_road(f)
	var take_buy: bool = int(buy["steps"]) <= int(smelt["steps"])
	if int(buy["steps"]) >= NO_ROAD and int(smelt["steps"]) >= NO_ROAD:
		return {"road": "none", "next": "a village that sells tools", "buy_steps": NO_ROAD, "smelter_steps": NO_ROAD}
	var chosen: Dictionary = buy if take_buy else smelt
	return {"road": "buy" if take_buy else "smelter", "next": str(chosen["next"]), "buy_steps": int(buy["steps"]), "smelter_steps": int(smelt["steps"])}

## One line for the HUD goal row: "Goal · Engineers · next: buy tools at Ashforge (Trading post → route)".
static func goal_line(choice: Dictionary, settlers: int, wanted: int) -> String:
	if str(choice["road"]) == "done":
		return "Goal · Engineers: %d/%d Settlers in supplied houses · L2 house ✓" % [mini(settlers, wanted), wanted]
	return "Goal · Engineers · next: %s" % str(choice["next"])

## The goal card's road line: which road and the estimate for both.
static func card_line(choice: Dictionary) -> String:
	match str(choice["road"]):
		"buy":
			return "Road: buy tools · ≈%d steps (smelter road ≈%s)" % [int(choice["buy_steps"]), _steps_text(int(choice["smelter_steps"]))]
		"smelter":
			return "Road: smelter · ≈%d steps (buying tools ≈%s)" % [int(choice["smelter_steps"]), _steps_text(int(choice["buy_steps"]))]
		"house":
			return "Tools ready · next: %s" % str(choice["next"])
	return ""

static func _steps_text(steps: int) -> String:
	return "—" if steps >= NO_ROAD else str(steps)
