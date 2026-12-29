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
	out["fits"] = FitLines.rows(sim, row["camp"])
	if not row["more"] and int(row["guards"]) == 0:
		out["buttons"].append({"id": "hire", "caption": "Guards", "primary": true})
	return out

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
