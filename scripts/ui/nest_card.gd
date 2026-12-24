extends RefCounted
## The card of a nest: how many infected are in it, which land it holds and what it hides. You
## walk in and fight (sim_combat.gd), or send Guards (world_squads.gd adds that part). Plain model for the selection card (components/card.gd).
const Valley = preload("res://scripts/core/valley.gd")

static func model(world, id: int) -> Dictionary:
	var sim = world.sim
	if id < 0 or id >= sim.nests.nests.size():
		return {}
	var nest: Dictionary = sim.nests.nests[id]
	var land: String = world.settlement.region_info(nest["section"])[0]
	var out := {"title": str(nest["name"]), "lines": [], "bars": [], "steppers": [], "chips": [], "buttons": []}
	if nest["cleared"]:
		out["lines"].append("%s is yours to claim." % land if not nest.has("pass") else "The pass is open")
		return out
	if nest.has("pass"):
		out["badge"] = "Boss"
		out["lines"].append("Break its shell with heavy blows or shots. Somebody on each hole keeps it shut")
		out["facts"] = [{"icon": "skull", "count": 4, "text": "", "tint": Color("#c0392b")}]
		return out
	out["badge"] = "%d infected" % sim.nests.alive(nest)
	out["lines"].append("Beat it to claim %s" % land)
	var skulls := mini(3, Valley.depth(nest["section"]) + int(sim.nests.boss_in(nest)))
	if skulls > 0:
		out["facts"] = [{"icon": "skull", "count": skulls, "text": "", "tint": Color("#c0392b")}]
	var reward: Dictionary = sim.nests.reward_of(nest)
	for good in reward:
		out["chips"].append({"good": good, "text": "+%d" % int(reward[good])})
	return out
