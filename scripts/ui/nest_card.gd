extends RefCounted
const FitLines = preload("res://scripts/ui/fit_lines.gd")
## The card of a nest: how many infected are in it, which land it holds and what it hides. You
## walk in and fight (sim_combat.gd), or send Guards (world_squads.gd adds that part). Plain model for the selection card (components/card.gd).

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
	var grade: Dictionary = sim.nests.grade(nest)
	out["badge_color"] = sim.nests.color_of(nest)
	out["badge"] = "%s · %d" % [grade["name"], sim.nests.alive(nest)]
	out["lines"].append("Beat it to claim %s" % land)
	out["facts"] = [{"icon": "skull", "count": sim.nests.grade_of(nest) + 1, "text": "Boss" if sim.nests.boss_in(nest) else "", "tint": sim.nests.color_of(nest)}]
	# What it hides, before anybody fights (sim_spoils.gd).
	var prize: Dictionary = sim.spoils.prize_of(nest)
	if not prize.is_empty():
		out["facts"].append({"icon": str(prize["icon"]), "text": str(prize["text"])} if prize.has("icon") else {"good": prize["good"], "text": "%s %s" % [str(prize["n"]), str(prize["good"]).replace("_", " ")]})
		if sim.spoils.has_power(nest):
			out["facts"].append({"icon": "zap", "text": "A power: pick 1 of 3", "tint": Color("#c0392b")})
		var left: Dictionary = sim.spoils.remains(nest)
		for what in left:
			var rule: Dictionary = sim.spoils.data["materials"][what]
			out["facts"].append({"icon": rule["icon"], "text": "%s %d" % [rule["name"], int(left[what])], "tint": Color("#7a5a3a")})
	out["fits"] = FitLines.rows(sim, nest["enemies"])
	var others: String = FitLines.others(sim, nest["enemies"])
	if others != "":
		out["lines"].append(others)
	var said := {}
	for e in nest["enemies"]:
		if e.is_alive() and not sim.fits.counts(e) and not said.has(e.kind) and sim.hides.words(e.kind) != "":
			said[e.kind] = true
			out["lines"].append("%ss have a thick hide: %s" % [sim.config["content"]["combat"]["enemies"][e.kind]["name"], sim.hides.figures(sim.hides.of(e.kind))])
	if nest["enemies"].any(func(e): return e.is_alive() and e.crust > 0):
		out["lines"].append("Stonebacks: shots bounce off, close blows break their stone")
	var reward: Dictionary = sim.nests.reward_of(nest)
	for good in reward:
		out["chips"].append({"good": good, "text": "+%d" % int(reward[good])})
	if sim.settlement.land.number != 0:
		out["lines"].append("Beaten within %d s: double goods, land 25%% cheaper" % roundi(sim.nests.fast_seconds(nest)))
		if nest.has("fought"):
			out["lines"].append("So far: %d s" % ceili(float(nest["fought"])))
	return out
