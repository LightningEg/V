extends RefCounted
## The card for a building that has no free spot at home: what the next piece of land costs, and the way to it.
## Selection: {"type": "no_room", "kind": building}. Claiming itself stays with the land's own card on the Map.
const Valley = preload("res://scripts/core/valley.gd")
const Commands = preload("res://scripts/sim/sim_commands.gd")
const BuildingInfo = preload("res://scripts/ui/building_info.gd")
const Placement = preload("res://scripts/sim/sim_placement.gd")

## Where the ghost starts: {cell, preview, rotated}. Turned when it only fits so, and past people who will walk on.
static func spot(sim, kind: String, actors: Array) -> Dictionary:
	var turns := [false, true] if sim.settlement.kind_size(kind).x != sim.settlement.kind_size(kind).y else [false]
	for who in [actors, []]:
		for turned in turns:
			var found: Dictionary = Placement.starting_spot(sim, kind, turned, who)
			if not found.is_empty():
				found["rotated"] = turned
				return found
	return {}

## The land to claim for it: next to yours, seen, free of nests, the cheapest one; {} when there is none yet.
static func land_for(sim, kind: String) -> Dictionary:
	var town = sim.settlement
	var tags: Array = town.spec(kind).get("regions", [])
	var best := {}
	for own in town.owned:
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var s: Vector2i = own + d
			if not town.adjacent(s) or town.nest_sections.has(s):
				continue
			var right: bool = tags.is_empty() or tags.any(func(t): return town.region_sections(t).has(s))
			# The rim (Valley.depth) last: dear and dangerous. The outer land asks for coins on top. Then the nearest to HQ.
			var rank := [0 if right else 1, Valley.depth(s) if Valley.is_rim(s) else 0, Commands.claim_coins(sim, s), (town.cell_center(s * 8 + Vector2i(4, 4)) - town.HQ).length_squared()]
			if best.is_empty() or rank < best["rank"]:
				best = {"section": s, "coins": rank[2], "right": right, "rank": rank}
	return best

static func model(world, kind: String) -> Dictionary:
	var sim = world.sim
	var town = sim.settlement
	var most := int(town.spec(kind).get("max_count", 0))
	var out := {"title": "No room here", "lines": [], "chips": [], "bars": [], "steppers": [], "buttons": []}
	if most > 0 and town.planned_count(kind) >= most:
		out["title"] = "%s %d/%d" % [BuildingInfo.name_of(world.config["content"], kind), most, most]
	else:
		var tags: Array = town.spec(kind).get("regions", [])
		if not tags.is_empty() and not town.owned.keys().any(func(s): return tags.any(func(t): return town.region_sections(t).has(s))):
			out["title"] = "Needs %s" % str(tags[0]).replace("_", " ")
		var land := land_for(sim, kind)
		if not land.is_empty():
			var price: Dictionary = town.claim_cost(land["section"])
			for good in price:
				out["chips"].append({"good": good, "text": "%d/%d" % [sim.inventory.available(good), int(price[good])], "short": sim.inventory.available(good) < int(price[good])})
			if int(land["coins"]) > 0:
				out["facts"] = [{"icon": "coins", "text": "%d/%d" % [int(sim.neighbors.coins), int(land["coins"])], "tint": Color("#f0cd6a")}]
		out["buttons"].append({"id": "land", "caption": "Claim land" if not land.is_empty() else "Map", "primary": true})
	out["buttons"].append({"id": "close", "caption": "Close"})
	return out

## "Claim land": the Map with that land picked. Without one to claim yet, just the Map.
static func press(world, id: String) -> void:
	var land := land_for(world.sim, str(world.selection.get("kind", "")))
	world.selection = {}
	if id == "land":
		if not world.world_map.map_open(world):
			world.world_map.toggle(world)
		if not land.is_empty():
			var s: Vector2i = land["section"]
			world.selection = {"type": "section", "id": s, "round_trip": -1.0}
			if world.overview.active:
				# The card lies over the middle of the map: the land shows above it.
				var screen: Vector2 = world.get_viewport().get_visible_rect().size
				world.overview.focus = world.settlement.cell_center(s * 8 + Vector2i(4, 4)) + Vector3(0, 0, world.overview.size * screen.y / screen.x * 0.27)
	world._refresh_selection()
	world._update_hud()
