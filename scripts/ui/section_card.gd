extends RefCounted
## M4-11: what the claim card says about a section. Pure data from the sim: rounded contents, a
## nearby nest or village, the claim cost, the far-from-storage flag and the checklist.
## The checklist order (settlement.claim_problems) is: explore / clear the nest, touch your land,
## opening goal, a Warehouse or Guard post, then goods in storage.

## "Pine forest · ~120 wood · regrows" style contents ("" when the land is unexplored).
static func contents(sim, section: Vector2i) -> String:
	if not sim.settlement.is_revealed(section):
		return ""
	var wood := 0
	var scrap := 0
	var food := 0
	for node in sim.resource_nodes:
		if Valley.section_at(node["position"]) != section:
			continue
		var units: int = sim.fields.units_of(str(node["id"]))
		if units <= 0:
			continue
		match str(node["kind"]):
			"wood":
				wood += units
			"scrap":
				scrap += 1
			"food":
				food += 1
	var parts: Array[String] = []
	if wood > 0:
		parts.append("~%d wood" % (int(round(float(wood) / 10.0)) * 10))
	if scrap > 0:
		parts.append("%d scrap pile%s" % [scrap, "" if scrap == 1 else "s"])
	if food > 0:
		parts.append("%d berry bush%s" % [food, "" if food == 1 else "es"])
	if wood > 0 or food > 0:
		parts.append("regrows")
	return " · ".join(parts)

const Valley = preload("res://scripts/core/valley.gd")

## A village or a nest in the section, if any.
static func nearby(sim, section: Vector2i) -> Array[String]:
	var out: Array[String] = []
	if not sim.settlement.is_revealed(section):
		return out
	for id in sim.neighbors.order:
		if sim.neighbors.places[id]["section"] == section:
			out.append("%s lives here" % sim.neighbors.def(id)["name"])
	if sim.settlement.nest_sections.has(section):
		out.append("Infected nest here")
	return out

static func card(sim, section: Vector2i, assigned: bool) -> Dictionary:
	var town = sim.settlement
	var owned: bool = town.owned.has(section)
	var seen: bool = town.is_revealed(section)
	var far := false
	var seconds := -1.0
	if seen and not owned:
		seconds = town.walk_seconds_to_hub(section)
		far = town.is_far(section)
	return {"contents": contents(sim, section), "nearby": nearby(sim, section), "cost": town.cost("claim"),
		"problems": town.claim_problems(section, assigned), "far": far, "seconds": seconds}

## Extra lines for the claim text (after the name and what the land offers).
static func lines(card_data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if str(card_data.get("contents", "")) != "":
		out.append(str(card_data["contents"]))
	for line in card_data.get("nearby", []):
		out.append(str(line))
	if bool(card_data.get("far", false)):
		out.append("Far from storage: goods will be slow")
	return out
