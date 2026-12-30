extends RefCounted
## The card of a trade road (a tap on its line on the Map) and the same lines on a village's card: how dangerous it is,
## what the town at its end pays, who sits on it, and the one thing to decide: how many Guards walk it up and down.
const Kit = preload("res://scripts/ui/kit.gd")
const FitLines = preload("res://scripts/ui/fit_lines.gd")
const SKULL := Color("#c0392b")

static func model(world, id: String) -> Dictionary:
	var sim = world.sim
	if not sim.roads.villages().has(id):
		return {}
	var row: Dictionary = sim.roads.row(id)
	var out := {"title": "Road to %s" % row["name"], "lines": [], "bars": [], "steppers": [], "chips": [], "buttons": []}
	add_to(out, row)
	out["gives"] = [watch(row), home(sim)]
	out["fits"] = FitLines.rows(sim, row["camp"])
	if not row["more"] and int(row["guards"]) == 0:
		out["buttons"].append({"id": "hire", "caption": "Guards", "primary": true})
	return out

## What your towers do for this road (sim_roads.watched).
static func watch(row: Dictionary) -> Dictionary:
	var part := percent(row)
	var text := "Watch none of this road"
	if row["short"]:
		return {"icon": "footprints", "who": "The way", "text": "Too short for raiders to settle on"}
	if part >= 100:
		text = "Watch all of it: no raiders settle here"
	elif part > 0:
		text = "Watch %d%%: raiders settle on the rest, and come %d%% less often" % [part, part]
	return {"icon": "tower", "who": "Towers", "text": text}

## 100 only when nothing is left open.
static func percent(row: Dictionary) -> int:
	return 100 if float(row["watched"]) >= 1.0 else mini(99, roundi(float(row["watched"]) * 100.0))

## How many Guards stand at home and how many the next attack takes beside walls and towers (sim_home.gd).
static func home(sim) -> Dictionary:
	var v: Dictionary = sim.home.view()
	var here := "%d Guard%s, " % [v["here"], "" if v["here"] == 1 else "s"] if v["here"] > 0 else "No Guard, "
	var text := here
	if v["needs"] == 0:
		text += "all to spare: walls and towers hold the next attack" if v["here"] > 0 else "walls and towers hold the next attack"
	else:
		text += "%d to spare. The next attack takes about %d beside walls and towers" % [v["spare"], v["needs"]] if v["here"] > 0 else "the next attack takes about %d beside walls and towers" % v["needs"]
	return {"icon": "brick-wall", "who": "At home", "text": text}

static func add_to(out: Dictionary, row: Dictionary) -> void:
	var facts: Array = out.get("facts", [])
	facts.append({"icon": "skull", "count": int(row["danger"]), "text": "", "tint": SKULL})
	if float(row["pay"]) > 1.0:
		facts.append({"icon": "coins", "text": "×%s" % str(row["pay"]), "tint": Kit.COIN})
	if row["closed"]:
		facts.append({"icon": "swords", "text": "%d raiders" % int(row["raiders"]), "tint": Kit.WARN})
		for good in row["loot"]:
			out["chips"].append({"good": good, "text": str(int(row["loot"][good]))})
	out["facts"] = facts
	out["steppers"].append({"id": "road", "label": "Guards on this road", "text": str(int(row["guards"])), "can_minus": int(row["guards"]) > 0, "can_plus": row["more"]})
