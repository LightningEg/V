extends RefCounted
## FIVE STEPS TO THE WARDEN (owner, 2026-12-27: "enhance the milestones", "the first milestone is get stronger to defeat
## the warden", "fix all"). One after the other; each of the first four gives one gift of three, and the three are drawn
## by lot: one for work, one that helps, one for the fight. A gift works for the rest of the run and adds to the skill
## of the same kind (sim_skills.gift). No coins, no prizes, no list of past runs. Nothing in land 0.
## Words and figures: data/steps.json.
const SkillsCheck = preload("res://scripts/core/skills_check.gd")
const GROUPS := ["work", "help", "fight"]
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## Steps reached, and the gifts taken: step -> gift.
var reached: Array = []
var taken: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["steps"]
	reached = []
	taken = {}

func on() -> bool:
	return sim.settlement.land.number != 0 and sim.settlement.land.city == ""

## The step the town works on, {} when all are done.
func now() -> Dictionary:
	return cfg["steps"][reached.size()] if on() and reached.size() < cfg["steps"].size() else {}

func _done(rule: Dictionary) -> bool:
	match str(rule["id"]):
		"first":
			return sim.raids.beaten >= 1 or sim.warden.beaten
		"weapon":
			return sim.warden.beaten or sim.gear.items.values().any(func(item): return breaks(str(item["kind"])))
		"big":
			return sim.warden.beaten or sim.skills.cleared_nests() >= int(rule["nests"]) or sim.stations.values().any(func(s): return s.level_now >= int(rule["machine"])) or sim.neighbors.order.any(func(id): return sim.neighbors.friend_level(id) >= int(rule["friend"]))
		"team":
			return sim.warden.beaten or sim.guards.own().size() >= int(rule["guards"])
	return sim.warden.is_open()

## Does this weapon break his shell?
func breaks(kind: String) -> bool:
	var weapon: Dictionary = sim.config["content"]["combat"]["weapons"].get(kind, {})
	return not weapon.is_empty() and (sim.warden.cfg["guns"].has(kind) or float(weapon["push"]) >= 2.0 or weapon.get("cracks", false) or str(weapon["look"]) == "blast")

## How far the step is: "2/6", "" when there is nothing to count.
func count(rule: Dictionary) -> String:
	match str(rule.get("id", "")):
		"big":
			return "%d/%d nests" % [mini(sim.skills.cleared_nests(), int(rule["nests"])), int(rule["nests"])]
		"team":
			return "%d/%d" % [mini(sim.guards.own().size(), int(rule["guards"])), int(rule["guards"])]
	return ""

func step() -> void:
	if not on():
		return
	var rule := now()
	if rule.is_empty() or not _done(rule):
		return
	reached.append(str(rule["id"]))
	sim.emit_event({"type": "step_reached", "id": rule["id"], "name": rule["name"], "gift": not offer().is_empty()})

# --- gifts ------------------------------------------------------------------------------------------------
## The step whose gift still waits, "" = none. The last step gives none: the open pass is what it brings.
func waiting() -> String:
	for id in reached:
		if not taken.has(id) and id != str(cfg["steps"].back()["id"]):
			return id
	return ""

## Three gifts to choose from ([] = none waits). The same ones however often one looks.
func offer() -> Array:
	var id := waiting()
	if id == "":
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.settlement.land.number, "gift", id])
	var out: Array = []
	for group in GROUPS:
		var pool: Array = cfg["gifts"].keys().filter(func(g): return str(cfg["gifts"][g]["group"]) == group and not g in taken.values() and (not cfg["gifts"][g].has("swap") or sim.neighbors.swap_to_come() != ""))
		if not pool.is_empty():
			out.append(pool[rng.randi() % pool.size()])
	return out

func take(gift: String) -> Dictionary:
	if not gift in offer():
		return {"ok": false, "reason": "This gift is not here now."}
	taken[waiting()] = gift
	var rule: Dictionary = cfg["gifts"][gift]
	if rule.has("swap"):
		sim.neighbors.add_swap()
	sim.skills.gifts_changed()
	return {"ok": true, "reason": "%s: %s" % [rule["name"], rule["text"]]}

## What the gifts add to a skill: skill -> figures.
func gives() -> Dictionary:
	var out := {}
	for gift in taken.values():
		var row: Dictionary = cfg["gifts"][gift].get("gives", {})
		for id in row:
			out[id] = row[id]
	return out

# --- data and save (optional field) -------------------------------------------------------------------------
static func problem_in(content: Dictionary) -> String:
	var data: Variant = content.get("steps")
	if not data is Dictionary or not data.get("steps") is Array or data["steps"].size() < 2 or not data["steps"].all(func(s): return s is Dictionary and ["id", "name", "how"].all(func(k): return s.get(k) is String)):
		return "steps: id, name and how of each step"
	var skills: Dictionary = SkillsCheck.EFFECTS
	if not data.get("gifts") is Dictionary:
		return "steps.gifts"
	for id in data["gifts"]:
		var g: Variant = data["gifts"][id]
		if not g is Dictionary or not g.get("group") in GROUPS or not ["icon", "name", "text"].all(func(k): return g.get(k) is String) or g.has("gives") == g.has("swap"):
			return "steps.gifts.%s: group, icon, name, text, and what it gives" % id
		for s in g.get("gives", {}):
			# The bag and the stores are worked out from the skills alone when a save is checked.
			if not skills.has(s) or s in ["g_bag", "w_store", "w_more", "w_beds"] or not g["gives"][s] is Array or g["gives"][s].size() != skills[s] or not g["gives"][s].all(func(n): return n is float and n > 0.0):
				return "steps.gifts.%s: %s" % [id, s]
	for group in GROUPS:
		if data["gifts"].values().filter(func(g): return g["group"] == group).size() < 3:
			return "steps.gifts: three and more of each group"
	return ""

func snapshot() -> Dictionary:
	return {"reached": reached.duplicate(), "taken": taken.duplicate()} if not reached.is_empty() else {}

static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary:
		return false
	if record.is_empty():
		return true
	var ids: Array = content["steps"]["steps"].map(func(s): return s["id"])
	if not record.get("reached") is Array or record["reached"].size() > ids.size() or record["reached"] != ids.slice(0, record["reached"].size()) or not record.get("taken") is Dictionary:
		return false
	var seen := {}
	for id in record["taken"]:
		var gift: Variant = record["taken"][id]
		if not id in record["reached"] or not content["steps"]["gifts"].has(gift) or seen.has(gift):
			return false
		seen[gift] = true
	return true

func restore(record: Dictionary) -> void:
	reached = record.get("reached", []).duplicate()
	taken = record.get("taken", {}).duplicate()
