extends RefCounted
## Goal-row teaching for the first 10 minutes (M2-12, master 3.1): one step at a time, no text walls, nothing pauses.
## A step is done when its condition is met, in any order; a step that is skipped (a later one is done) is marked
## done too. One soft highlight at a time on the bottom-bar button the step uses. Saved with the screen state.
const STEPS := [
	{"id": "camp", "text": "Place a Camp by the trees", "button": "build"},
	{"id": "gather", "text": "Set 2 people to gather", "button": "faction"},
	{"id": "shelter", "text": "Build a shelter", "button": "build"},
	{"id": "sawmill", "text": "Build a sawmill", "button": "build"},
	{"id": "house_well", "text": "Build a house and a well", "button": "build"},
	{"id": "explore", "text": "Walk east to explore", "button": ""},
	{"id": "trade", "text": "Trade with a village", "button": "routes"},
]
const EXPLORE_DISTANCE := 20.0
var done: Dictionary = {}
var highlighted: Dictionary = {}
var walked := false

static func _built(town, kind: String) -> bool:
	if town.has_building(kind):
		return true
	for site in town.sites:
		if str(site["kind"]) == kind:
			return true
	return false

func condition(step_id: String, world) -> bool:
	var sim = world.sim
	match step_id:
		"camp":
			return _built(world.settlement, "camp")
		"gather":
			return int(sim.job_counts()["gatherer"]) >= 2
		"shelter":
			return _built(world.settlement, "shelter")
		"sawmill":
			return _built(world.settlement, "sawmill")
		"house_well":
			return _built(world.settlement, "house") and _built(world.settlement, "well")
		"explore":
			return walked
		"trade":
			return sim.neighbors.trades > 0
	return false

## Evaluate every step; returns the ids that became done in this call.
func update(world) -> Array:
	if not walked and sim_hero_distance(world) >= EXPLORE_DISTANCE and world.sim.hero.position.x > world.settlement.HQ.x:
		walked = true
	var fresh: Array = []
	var last_done := -1
	for i in range(STEPS.size()):
		var id: String = STEPS[i]["id"]
		if condition(id, world):
			last_done = i
	for i in range(STEPS.size()):
		var id: String = STEPS[i]["id"]
		if not done.has(id) and i <= last_done:
			done[id] = true
			fresh.append(id)
	return fresh

static func sim_hero_distance(world) -> float:
	return Vector2(world.sim.hero.position.x - world.settlement.HQ.x, world.sim.hero.position.z - world.settlement.HQ.z).length()

## Teaching runs until every step is done, or the town reaches Settlers.
func active(world) -> bool:
	if world.get("free_play") == true or world.sim.settlement.land.city != "": # whoever founds a second town knows how
		return false
	return done.size() < STEPS.size() and str(world.sim.housing.settlement_tier) == "survivors"

func current() -> Dictionary:
	for step in STEPS:
		if not done.has(step["id"]):
			return step
	return {}

func line(world = null) -> String:
	var step := current()
	return "%d/%d · %s" % [done.size() + 1, STEPS.size(), text_of(step, world)] if not step.is_empty() else ""

## A step's words for this town: trading needs a village first, and the Trade button only appears once
## the hero has found one, so until then the step says where to look.
static func text_of(step: Dictionary, world = null) -> String:
	if str(step.get("id", "")) == "trade" and world != null and not world.sim.neighbors.order.any(func(id): return world.sim.neighbors.found(id)):
		return "Find a village (flag on the map) and walk to its stall"
	return str(step.get("text", ""))

func fraction() -> float:
	return float(done.size()) / float(STEPS.size())

## The button to pulse for the current step, once per step ("" when it was highlighted before).
func peek_highlight() -> String:
	var step := current()
	if step.is_empty() or highlighted.has(step["id"]):
		return ""
	return str(step["button"])

func mark_highlighted() -> void:
	var step := current()
	if not step.is_empty():
		highlighted[step["id"]] = true

func snapshot() -> Dictionary:
	var d: Array = done.keys()
	d.sort()
	var h: Array = highlighted.keys()
	h.sort()
	return {"done": d, "highlighted": h, "walked": walked}

func restore(data: Variant) -> void:
	done = {}
	highlighted = {}
	walked = false
	if not data is Dictionary:
		return
	var ids: Array = STEPS.map(func(s): return s["id"])
	for key in data.get("done", []):
		if key is String and ids.has(key):
			done[key] = true
	for key in data.get("highlighted", []):
		if key is String and ids.has(key):
			highlighted[key] = true
	walked = bool(data.get("walked", false))

static func valid_data(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for field in ["done", "highlighted"]:
		if not data.get(field, []) is Array or data.get(field, []).size() > 16:
			return false
		for key in data.get(field, []):
			if not key is String or str(key).length() > 40:
				return false
	return data.get("walked", false) is bool
