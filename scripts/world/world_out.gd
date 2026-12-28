extends RefCounted
## The world side of people out on the land (sim_out.gd): what the card of a land says about Settlers who live there,
## Engineers who raise it and Pioneers who go ahead, their buttons, and what is told when something came of it.
const Kit = preload("res://scripts/ui/kit.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
var world

func _init(owner_world) -> void:
	world = owner_world

func _cost(cost: Dictionary) -> String:
	var out: PackedStringArray = []
	for good in cost:
		out.append("%d %s" % [int(cost[good]), ProductionMap.good_name(world.sim.config["content"], str(good)).to_lower()])
	return " · ".join(out)

## Added to the card of a land or a nest.
func add_to(model: Dictionary, s: Vector2i) -> void:
	var out = world.sim.out
	if model.is_empty() or not out.on() or s == world.settlement.land.HQ:
		return
	var v: Dictionary = out.view(s)
	if world.settlement.owned.has(s):
		_mine(model, s, v)
	else:
		_ahead(model, v)

func _mine(model: Dictionary, s: Vector2i, v: Dictionary) -> void:
	var land = world.settlement.land
	var lines: Array = model["lines"]
	var job: String = land.job_of(s)
	if job != "" and int(v["level"]) > 0:
		model["badge"] = "Level %d" % (int(v["level"]) + 1)
	if int(v["room"]) > 0:
		var good: String = world.sim.out.type_good(s)
		model["steppers"].append({"id": "settle", "label": "Settlers live here", "text": "%d/%d" % [int(v["settlers"]), int(v["room"])], "can_minus": int(v["settlers"]) > 0, "can_plus": v["settle"] == ""})
		lines.append("Who lives here gathers only here: %s, 4 loads at once" % good if v["settle"] == "" or int(v["settlers"]) > 0 else "To live here: %s" % _small(str(v["settle"])))
	var beside: int = land.beside_same(s, world.settlement.owned)
	if beside > 0 and int(v["room"]) > 0:
		lines.append("%d land%s of the same kind beside it: %s +%d%%" % [beside, "" if beside == 1 else "s", world.sim.out.type_good(s), roundi(land.NEXT_STEP * 100.0) * beside])
	if job == "":
		return
	if not v["working"].is_empty():
		lines.append("An Engineer raises it: %d s" % int(v["working"]["left"]) if v["working"]["there"] else "An Engineer is on the way here")
		return
	var next := gain_words(land, job, int(v["level"]) + 1)
	lines.append("Next level: %s" % next)
	if v["raise"] != "":
		lines.append(str(v["raise"]))
		return
	var short := false
	for good in v["cost"]:
		var have: int = world.sim.inventory.available(good)
		if have < int(v["cost"][good]):
			short = true
			model["chips"].append({"good": good, "text": "%d/%d" % [have, int(v["cost"][good])], "short": true})
	model["buttons"].append({"id": "raise_land", "caption": "Send an Engineer · " + _cost(v["cost"]), "primary": true, "disabled": short})

static func _small(words: String) -> String:
	words = words.trim_suffix(".")
	return words.trim_prefix("First: ") if words.begins_with("First: ") else words.left(1).to_lower() + words.substr(1)

## What a land with this job does at that level, in a few words.
static func gain_words(land, job: String, level: int) -> String:
	var row: Dictionary = land.data["jobs"][job]
	var more: Dictionary = row["more"]
	match job:
		"work":
			return "machines +%d%%" % roundi((float(row["faster"]) + float(more["faster"]) * level - 1.0) * 100.0)
		"homes":
			var beds := int(float(row["beds"]) + float(more["beds"]) * level)
			return "%d bed%s more in each house" % [beds, "" if beds == 1 else "s"]
		"stores":
			return "room +%d%%" % roundi((float(row["store"]) + float(more["store"]) * level) * 100.0)
	return "towers reach +%d%%, hit +%d%%" % [roundi((minf(land.MOST_REACH, float(row["reach"]) + float(more["reach"]) * level) - 1.0) * 100.0), roundi(float(more["hit"]) * level * 100.0)]

## The same for the small tile of a job.
static func short_words(land, job: String, level: int) -> String:
	match job:
		"homes":
			return "%d beds more" % int(float(land.data["jobs"][job]["beds"]) + float(land.data["jobs"][job]["more"]["beds"]) * level)
		"guard":
			return "hit +%d%%" % roundi(float(land.data["jobs"][job]["more"]["hit"]) * level * 100.0)
	return gain_words(land, job, level)

func _ahead(model: Dictionary, v: Dictionary) -> void:
	if v["been"]:
		model["lines"].append("A Pioneer was here: 30% cheaper, its nest is weaker")
	elif not v["scout"].is_empty():
		model["lines"].append("A Pioneer looks round there: %d s" % int(v["scout"]["left"]) if v["scout"]["away"] else "A Pioneer is on the way")
	elif v["ahead"] == "":
		model["lines"].append("With a Pioneer ahead: 30% cheaper, its nest a quarter weaker")
		model["buttons"].append({"id": "go_ahead", "caption": "Send a Pioneer ahead"})

func _land() -> Vector2i:
	return world.world_squads._land()

## A button of these cards. True when it was one of them.
func card_action(id: String) -> bool:
	var s := _land()
	match id:
		"settle_up", "settle_down":
			_run({"cmd": "land", "action": "settle", "section": s, "delta": 1 if id == "settle_up" else -1})
		"raise_land":
			_run({"cmd": "land", "action": "raise", "section": s})
		"go_ahead":
			_run({"cmd": "land", "action": "ahead", "section": s})
		_:
			return false
	world._refresh_selection()
	return true

func _run(command: Dictionary) -> void:
	if world.guide_open:
		return
	var done: Dictionary = world._run_command(command)
	if bool(done.get("ok", false)):
		world.sound.feedback("deposit")
		world._save_if_enabled()
	if str(done.get("reason", "")) != "":
		world.hud.toast.push(str(done["reason"]))

func _name(s: Vector2i) -> String:
	return str(world.settlement.region_info(s)[0])

func apply_event(event: Dictionary) -> bool:
	match str(event["type"]):
		"land_raised":
			var job: String = world.settlement.land.job_of(event["section"])
			if job != "":
				world.hud.toast.push("%s is level %d: %s" % [_name(event["section"]), int(event["level"]) + 1, gain_words(world.settlement.land, job, int(event["level"]))], "✦")
				world.sound.feedback("complete")
			world._save_soon()
		"went_ahead":
			world.hud.toast.push("A Pioneer was at %s: 30%% cheaper%s" % [_name(event["section"]), ", its nest is weaker" if event["nest"] else ""], "⚑")
			world._save_soon()
		"part_fitted":
			var trips = world.sim.trips
			world.hud.toast.push("%s fitted: %s" % [trips.part_rules()[event["part"]]["name"], spot_name(world.sim, str(event["spot"]))], "✦")
			world._save_soon()
		_:
			return false
	return true

static func spot_name(sim, spot: String) -> String:
	if spot == "wagon":
		return "Trade wagons"
	if spot == "gun":
		return "your weapon"
	if spot.begins_with("tower:"):
		var at := spot.trim_prefix("tower:").split(",")
		var i: int = sim.settlement.building_at_anchor(Vector2i(int(at[0]), int(at[1])))
		return str(sim.settlement.spec(sim.settlement.buildings[i]["kind"])["name"]) if i >= 0 else "Tower"
	return str(sim.settlement.spec(sim.stations[spot].kind)["name"]) if sim.stations.has(spot) else "Machine"
