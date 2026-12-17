extends RefCounted
## Card models (M2-07/M2-08): what the selection card shows, built from sim snapshots only. Each function
## returns the model scripts/ui/components/card.gd renders; none of them changes the game.
const ProductionMap = preload("res://scripts/core/production_map.gd")
const Roles = preload("res://scripts/core/roles.gd")
const WAIT_WORDS := {"working": "Working", "walking_loaded": "Carrying", "walking_empty": "Walking", "waiting": "Waiting", "idle": "Resting"}

static func name_of(kind: String) -> String:
	return kind.replace("_", " ").capitalize()

static func _pairs(content: Dictionary, goods: Dictionary) -> Array:
	var out: Array = []
	for g in goods:
		out.append([str(g), int(goods[g])])
	return out

## The building card. `armed` is true while the demolish button waits for its second tap.
static func building(world, index: int, armed: bool) -> Dictionary:
	var town = world.settlement
	var sim = world.sim
	if index < 0 or index >= town.buildings.size():
		return {}
	var b: Dictionary = town.buildings[index]
	var kind: String = b["kind"]
	var level := int(b.get("level", 1))
	var model := {"title": name_of(kind), "badge": "L%d" % level, "lines": [], "bars": [], "steppers": [], "chips": [], "buttons": []}
	var sid: String = sim.station_id(kind, b["anchor"])
	var inv = sim.inventory
	if sim.stations.has(sid):
		_station(world, model, sid, sim.stations[sid])
	elif kind == "camp":
		_camp(world, model, b)
	elif town.HOLDER_KINDS.has(kind):
		var hid: String = town.holder_id(kind, b["anchor"])
		model["bars"].append({"label": "Stored", "value": inv.holder_total(hid), "max": inv.holder_capacity(hid), "text": "%d/%d" % [inv.holder_total(hid), inv.holder_capacity(hid)]})
		var filter: Array = inv.holder_filter(hid)
		model["lines"].append(("Only " + ", ".join(filter)) if not filter.is_empty() else "Accepts everything")
	elif sim.housing.is_house(b):
		_house(world, model, b)
	elif kind == "guard_post":
		model["lines"].append("Post %s" % town.post_key(b["anchor"]))
	var next_level := level + 1
	if next_level <= town.max_level(kind) and town.site_at(b["anchor"]) < 0:
		var cost: Dictionary = town.cost(kind, next_level)
		for g in cost:
			model["chips"].append({"good": str(g), "text": str(int(cost[g]))})
		model["chips_label"] = "Cost"
		model["buttons"].append({"id": "upgrade", "caption": "Upgrade to L%d" % next_level, "primary": true})
	model["buttons"].append({"id": "demolish", "caption": "Tap again to remove" if armed else "Demolish"})
	return model

static func _station(world, model: Dictionary, sid: String, st) -> void:
	var sim = world.sim
	var content: Dictionary = world.config["content"]
	model["recipe"] = {"in": _pairs(content, st.recipe_in), "out": _pairs(content, st.recipe_out), "seconds": float(st.work_seconds)}
	model["bars"].append({"label": "In", "value": st.input_total(), "max": st.input_capacity, "text": "%d/%d" % [st.input_total(), st.input_capacity]})
	model["bars"].append({"label": "Out", "value": st.output_total(), "max": st.output_capacity, "text": "%d/%d" % [st.output_total(), st.output_capacity]})
	var names: PackedStringArray = []
	for w in sim.workers:
		if (w.job.get("type") == "operate" and w.job.get("station") == sid) or w.workplace == sid:
			names.append("%s%s" % [w.person_name if w.person_name != "" else "R%d" % (w.recruit_id + 1), " (pinned)" if w.workplace == sid else ""])
	var taken: int = sim.job_board.spots_taken(sid)
	model["steppers"].append({"id": "staff", "label": "Makers", "text": "%d/%d" % [taken, st.spots], "can_minus": taken > 0, "can_plus": taken < st.spots})
	if not names.is_empty():
		model["lines"].append(", ".join(names))
	if str(st.state) != "working":
		model["lines"].append(ProductionMap.station_reason(sim, st))
	if not st.recipe_out.is_empty():
		var product := str(st.recipe_out.keys()[0])
		var board = sim.job_board
		var limit: int = board.effective_limit(product)
		var auto: bool = board.is_auto(product)
		var shown := "no limit" if limit < 0 else ("auto (%d)" % limit if auto else str(limit))
		# Stage 1: + past the top (the town's storage) is "no limit", the player's choice to store all of it.
		model["steppers"].append({"id": "limit", "label": "Keep %s" % ProductionMap.good_name(content, product), "text": shown, "can_minus": limit != 0, "can_plus": limit >= 0})
		if not auto:
			model["buttons"].append({"id": "limit_auto", "caption": "Keep %s: auto" % ProductionMap.good_name(content, product)})
		if limit >= 0:
			model["buttons"].append({"id": "limit_none", "caption": "Keep %s: no limit" % ProductionMap.good_name(content, product)})
	if not st.yesterday.is_empty():
		model["state"] = {"label": "Yesterday", "shares": st.yesterday.duplicate()}

static func _camp(world, model: Dictionary, b: Dictionary) -> void:
	var sim = world.sim
	var town = world.settlement
	var hid: String = town.holder_id("camp", b["anchor"])
	var spec: Dictionary = town.level_spec("camp", int(b.get("level", 1)))
	var slots := int(spec.get("slots", 1))
	var members: int = sim.job_board.camp_members(hid)
	model["lines"].append("Slots %d/%d" % [members, slots])
	var reach: Dictionary = sim.camp_reach_contents(hid)
	model["lines"].append("In reach: %d trees, %d bushes" % [int(reach.get("trees", 0)), int(reach.get("bushes", 0))])
	var inv = sim.inventory
	model["bars"].append({"label": "Stored", "value": inv.holder_total(hid), "max": inv.holder_capacity(hid), "text": "%d/%d" % [inv.holder_total(hid), inv.holder_capacity(hid)]})

## House card: the buffer of each supply the house uses and which one is missing.
static func _house(world, model: Dictionary, b: Dictionary) -> void:
	var sim = world.sim
	var housing = sim.housing
	var id: String = housing.house_id(b)
	var need: Dictionary = housing.daily_need(b)
	var missing: PackedStringArray = []
	for good in need:
		var have: int = housing.supply_count(id, str(good))
		var cap: int = maxi(int(need[good]), housing.buffer_cap(b, str(good)))
		model["bars"].append({"label": str(good).capitalize(), "value": have, "max": cap, "text": "%d/%d" % [have, cap]})
		if have < int(need[good]):
			missing.append(str(good))
	var residents: int = housing.residents_of(id).size()
	model["lines"].append("%d of %d beds" % [residents, housing.beds_of(b)])
	if not missing.is_empty():
		model["lines"].append("Missing: " + ", ".join(missing))

## Person card: name, trait, tier, job, what they are doing, and a pin.
static func person(world, id: int, pin_pending: bool) -> Dictionary:
	var sim = world.sim
	if id < 0 or id >= sim.workers.size():
		return {}
	var w = sim.workers[id]
	var trait_name := ""
	for t in world.config["content"]["roles"].get("traits", []):
		if str(t.get("id", "")) == str(w.survivor_trait):
			trait_name = str(t.get("name", ""))
	var job: String = Roles.job_of(w.requested_role)
	var doing := str(w.state).capitalize()
	if str(w.wait_reason) != "":
		doing = "Waiting: %s" % str(w.wait_reason)
	elif w.task != "":
		doing = "%s · %s" % [doing, str(w.task)]
	var lines: Array = ["%s · %s" % [name_of(job), doing]]
	if w.workplace != "":
		lines.append("Pinned to %s" % str(w.workplace).replace("_", " "))
	if w.health_status != "healthy":
		lines.append(name_of(str(w.health_status)))
	var model := {"title": w.person_name if w.person_name != "" else "Worker R%d" % (id + 1), "badge": str(w.tier).capitalize(), "lines": lines, "bars": [], "steppers": [], "chips": [], "buttons": []}
	if trait_name != "":
		model["lines"].insert(0, trait_name)
	model["buttons"].append({"id": "pin_cancel" if pin_pending else "pin_person", "caption": "Tap a building…" if pin_pending else "Pin to building", "primary": false})
	return model

## Field card: "Wood field · 64/120 · full again in ~2 days".
static func field(world, node_id: String) -> Dictionary:
	var kind := node_id.get_slice("_", 0)
	for row in world.sim.facts.field_rows():
		if str(row["kind"]) == kind:
			var left := int(row["left"])
			var most := int(row["max"])
			var again := "full" if left >= most else ("never regrows" if int(row["regrow"]) <= 0 else "full again in ~%d days" % int(row["regrow"]))
			return {"title": "%s field" % kind.capitalize(), "lines": ["%d/%d · %s" % [left, most, again]], "bars": [{"label": "Left", "value": left, "max": most, "text": "%d/%d" % [left, most]}], "steppers": [], "chips": [], "buttons": []}
	return {}
