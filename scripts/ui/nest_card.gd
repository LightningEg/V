extends RefCounted
## The card of a nest: how many infected are in it, which land it holds and what it hides. Nothing to press: you
## walk in and fight (sim_combat.gd). Plain model for the selection card (components/card.gd).
const Settlement = preload("res://scripts/systems/settlement.gd")

static func model(world, id: int) -> Dictionary:
	var sim = world.sim
	if id < 0 or id >= sim.nests.nests.size():
		return {}
	var nest: Dictionary = sim.nests.nests[id]
	var land: String = Settlement.region_info(nest["section"])[0]
	var out := {"title": str(nest["name"]), "lines": [], "bars": [], "steppers": [], "chips": [], "buttons": []}
	if nest["cleared"]:
		out["lines"].append("%s is yours to claim." % land)
		return out
	out["badge"] = "%d infected" % sim.nests.alive(nest)
	out["lines"].append("Walk in to fight. Beaten, %s is yours to claim." % land)
	for good in sim.nests.data["reward"]:
		out["chips"].append({"good": good, "text": "+%d" % int(sim.nests.data["reward"][good])})
	return out
