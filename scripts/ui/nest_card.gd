extends RefCounted
## Stage 2 (one combat, master 4.10, card M5-03): the nest card. Tapping a nest shows what it is,
## what clearing it opens, the Guards you take, your group's strength and the result before you
## start. Plain model for the selection card (components/card.gd); actions come back through
## world_combat.card_action.
const Settlement = preload("res://scripts/systems/settlement.gd")

## "4 infected" / "1 infected".
static func _infected(n: int) -> String:
	return "%d infected" % n

## The group line: "Your group: you (crowbar 2) + 2 Guards (3 + 3) = MEDIUM (8)".
static func group_line(clearing, guards: int, joins: bool, group: int) -> String:
	var parts: PackedStringArray = []
	if joins:
		parts.append("you (%s %d)" % [clearing.hero_weapon_name(), clearing.hero_strength()])
	if guards > 0:
		var each: PackedStringArray = []
		for i in range(guards):
			each.append(str(clearing.guard_strength()))
		parts.append("%d %s (%s)" % [guards, "Guard" if guards == 1 else "Guards", " + ".join(each)])
	var who := " + ".join(parts) if not parts.is_empty() else "nobody"
	var line := "Your group: %s = %s (%d)" % [who, clearing.word(group), group]
	if not joins:
		line += " · you stand back"
	return line

## world: the bootstrap world; id: nest id; guards: the Guards the card would take;
## road_line: precomputed "road" fact ("" when the difference is under 5 s).
static func model(world, id: int, guards: int, road_line: String = "") -> Dictionary:
	var sim = world.sim
	var clearing = sim.clearing
	if id < 0 or id >= sim.nests.nests.size():
		return {}
	var nest: Dictionary = sim.nests.nests[id]
	var alive: int = sim.nests.alive(nest)
	var points: int = clearing.nest_points(nest)
	var lines: Array = []
	var buttons: Array = []
	var title := "%s · %s · %s (%d)" % [str(nest["name"]).to_upper(), _infected(alive), clearing.word(points), points]
	if nest["cleared"]:
		title = "%s · cleared" % str(nest["name"]).to_upper()
		lines.append("%s can be claimed." % Settlement.region_info(nest["section"])[0])
		return {"title": title, "lines": lines, "bars": [], "steppers": [], "chips": [], "buttons": []}
	lines.append("Clearing it opens %s for claiming." % Settlement.region_info(nest["section"])[0])
	if road_line != "":
		lines.append(road_line)
	if clearing.active() and clearing.nest_id == id:
		# A clearing runs here: the card shows the fight, not the plan.
		lines.append(world.combat.goal_line())
		var running: Dictionary = clearing.plan if not clearing.plan.is_empty() else clearing.predict(id, clearing.chosen.size(), clearing.hero_joins)
		lines.append(group_line(clearing, clearing.chosen.size(), clearing.hero_joins, int(running["group"])))
		lines.append(str(running["text"]))
		buttons.append({"id": "nest_auto", "caption": "Auto ON" if clearing.hero_joins else "Auto OFF"})
		buttons.append({"id": "nest_retreat", "caption": "Retreat"})
		return {"title": title, "lines": lines, "bars": [], "steppers": [], "chips": [], "buttons": buttons}
	var snap: Dictionary = sim.guards_snapshot()
	var most: int = mini(int(clearing.cfg["max_guards"]), int(snap["total"]))
	var take: int = clampi(guards, 0, most)
	lines.append("Guards: %d at home · %d with you" % [int(snap["home"]), int(snap["with_you"])])
	var guess: Dictionary = clearing.predict(id, take, true)
	lines.append(group_line(clearing, take, true, int(guess["group"])))
	lines.append(str(guess["text"]))
	var problem: String = clearing.lead_problem(id, take)
	if problem == "":
		buttons.append({"id": "nest_lead", "caption": "Lead a clearing", "primary": true})
	elif problem == "Walk to the nest to lead.":
		buttons.append({"id": "nest_lead", "caption": "Walk to the nest to lead", "disabled": true})
	else:
		lines.append(problem)
		buttons.append({"id": "nest_lead", "caption": "Lead a clearing", "disabled": true})
	buttons.append({"id": "nest_leave", "caption": "Leave it"})
	var stepper := {"id": "nest_guards", "label": "Guards", "text": str(take), "can_minus": take > 0, "can_plus": take < most}
	return {"title": title, "lines": lines, "bars": [], "steppers": [stepper], "chips": [], "buttons": buttons}
