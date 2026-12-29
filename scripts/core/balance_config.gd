extends RefCounted
const Layout = preload("res://scripts/core/world_layout.gd")
const Content = preload("res://scripts/core/content.gd")
const LedgerGoods = preload("res://scripts/core/slice_inventory.gd")
## Validate fields consumed by P0/P1. Later systems validate their own fields.
const PATH := "res://data/balance.json"

static func load_data(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Missing balance data: " + path)
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		push_error("Invalid balance JSON: " + parser.get_error_message())
		return {}
	if not parser.data is Dictionary:
		push_error("Balance root must be a dictionary")
		return {}
	var data: Dictionary = parser.data
	var content := Content.load_all()
	if content.is_empty():
		return {}
	merge_content(data, content)
	var problem := validate(data)
	if not problem.is_empty():
		push_error(problem)
		return {}
	return data

## Attach the validated content tables and expose the three classic buildings in the
## flat shape older code reads: goods costs of level 1, build_work, depot extra_storage.
static func merge_content(data: Dictionary, content: Dictionary) -> void:
	data["content"] = content
	var flat := {}
	for id in ["depot", "workshop"]:
		var spec := Content.building(content, id)
		var level: Dictionary = spec["levels"][0]
		var entry := {}
		for good in level["cost"]:
			entry[good] = int(level["cost"][good])
		entry["build_work"] = int(level["build_work"])
		if level.has("capacity"):
			entry["extra_storage"] = int(level["capacity"])
		flat[id] = entry
	data["buildings"] = flat

static func _positive(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) > 0.0

static func validate(data: Dictionary) -> String:
	if data.get("schema_version") != 1:
		return "Unsupported balance schema"
	for key in ["world", "player", "camera"]:
		if not data.get(key) is Dictionary:
			return "Missing section: " + key
	var world: Dictionary = data["world"]
	var player: Dictionary = data["player"]
	var camera: Dictionary = data["camera"]
	for key in ["size", "cell_size", "section_cells"]:
		if not _positive(world.get(key)):
			return "Invalid world." + key
	if float(world["size"]) < 32.0 or float(world["size"]) > 96.0:
		return "P1 test ground must be 32–96m"
	if fmod(float(world["section_cells"]), 1.0) != 0.0:
		return "section_cells must be a positive integer"
	if float(world["cell_size"]) * float(world["section_cells"]) > float(world["size"]):
		return "Section must fit in test ground"
	if not _positive(player.get("move_speed")):
		return "Invalid player.move_speed"
	var spawn: Variant = player.get("spawn")
	if not spawn is Array or spawn.size() != 3:
		return "Invalid spawn vector"
	for coordinate in spawn:
		if not (coordinate is int or coordinate is float) or not is_finite(float(coordinate)):
			return "Non-numeric spawn"
	if absf(float(spawn[0])) >= float(world["size"]) / 2.0 - 1.0 or absf(float(spawn[2])) >= float(world["size"]) / 2.0 - 1.0 or float(spawn[1]) < 0.75:
		return "Spawn outside playable ground"
	for key in ["size", "height", "offset_z"]:
		if not _positive(camera.get(key)):
			return "Invalid camera." + key
	for key in ["gather", "economy", "combat", "objectives"]:
		if not data.get(key) is Dictionary:
			return "Missing section: " + key
	var gather: Dictionary = data["gather"]
	var economy: Dictionary = data["economy"]
	var combat: Dictionary = data["combat"]
	for key in ["radius", "targets_per_swing", "swings", "swing_seconds", "stationary_speed"]:
		if not _positive(gather.get(key)):
			return "Invalid gather." + key
	if not gather.get("nodes") is Dictionary or not _positive(gather["nodes"].get("reach")):
		return "Invalid gather.nodes"
	for kind in ["wood", "scrap", "food"]:
		var node: Variant = gather["nodes"].get(kind)
		if not node is Dictionary or not _positive(node.get("units")) or float(node["units"]) > 200.0:
			return "Invalid gather.nodes." + kind
	if gather["nodes"]["scrap"].has("regrow_days"):
		return "Scrap never regrows (new piles turn up instead)"
	if not _positive(gather["nodes"]["wood"].get("regrow_days")) or not _positive(gather["nodes"]["food"].get("regrow_days")):
		return "Invalid gather.nodes regrow_days"
	for key in ["max_hp", "retreat_hp", "backpack_capacity"]:
		if not _positive(player.get(key)):
			return "Invalid player." + key
	if float(player["retreat_hp"]) >= float(player["max_hp"]):
		return "Retreat threshold must be below max HP"
	for key in ["melee_range", "melee_arc_degrees", "melee_damage", "swing_seconds", "walker_hp", "walker_speed", "walker_range", "walker_damage", "walker_windup", "walker_recovery", "walker_count"]:
		if not _positive(combat.get(key)):
			return "Invalid combat." + key
	if float(combat["melee_arc_degrees"]) > 360 or float(combat["walker_count"]) > 3:
		return "Invalid melee arc or walker count"
	if not _positive(world.get("deposit_radius")) or float(world["deposit_radius"]) > 2.5:
		return "Invalid deposit radius"
	var spawn_pos := Vector3(float(spawn[0]),float(spawn[1]),float(spawn[2]))
	if Vector2(spawn_pos.x-Layout.HQ_PAD.x,spawn_pos.z-Layout.HQ_PAD.z).length() > float(world["deposit_radius"]) or spawn_pos.y > 1.0:
		return "Spawn must be within unobstructed HQ pad"
	if not _positive(economy.get("storage_capacity")) or not economy.get("initial") is Dictionary:
		return "Invalid storage capacity or starting stock"
	var total := 0
	for key in ["wood", "scrap", "food"]:
		var amount: Variant = economy["initial"].get(key)
		if not (amount is int or amount is float) or not is_finite(float(amount)) or float(amount) < 0 or fmod(float(amount), 1.0) != 0.0:
			return "Invalid initial stock: " + key
		total += int(amount)
	if total > int(economy["storage_capacity"]):
		return "Initial stock exceeds capacity"
	for pair in [[player, "max_hp"], [player, "retreat_hp"], [player, "backpack_capacity"], [gather, "targets_per_swing"], [economy, "storage_capacity"], [combat, "melee_damage"], [combat, "walker_hp"], [combat, "walker_damage"], [combat, "walker_count"]]:
		if fmod(float(pair[0][pair[1]]), 1.0) != 0.0:
			return "Expected integer: " + str(pair[1])
	var objectives: Dictionary = data["objectives"]
	if not objectives.get("first_deposit") is Dictionary:
		return "Missing first deposit objective"
	for key in ["wood", "scrap"]:
		var target: Variant = objectives["first_deposit"].get(key)
		if not _positive(target) or fmod(float(target), 1.0) != 0.0:
			return "Invalid deposit objective: " + key
	if int(objectives["first_deposit"]["wood"]) + int(objectives["first_deposit"]["scrap"]) > int(economy["storage_capacity"]) - total:
		return "Opening objective does not fit initial storage"
	if not _positive(economy.get("cache_capacity")) or fmod(float(economy["cache_capacity"]),1.0) != 0.0:
		return "Invalid economy.cache_capacity"
	if economy["initial"].has("gold") or data.has("market"):
		return "There is no currency or market: barter only"
	if not economy.get("reserve") is Dictionary:
		return "Missing reserve"
	for kind in ["wood","scrap","food"]:
		var floor_amount: Variant = economy["reserve"].get(kind)
		if not (floor_amount is float or floor_amount is int) or float(floor_amount) < 0.0 or float(floor_amount) > float(economy["initial"][kind]) or fmod(float(floor_amount),1.0) != 0.0:
			return "Invalid protected reserve"
	for key in ["workers"]:
		if not data.get(key) is Dictionary:
			return "Missing section: " + key
	var workers: Dictionary = data["workers"]
	for key in ["initial","max","speed","cargo","work_seconds"]:
		if not _positive(workers.get(key)):
			return "Invalid workers." + key
	for key in ["initial","max","cargo"]:
		if fmod(float(workers[key]),1.0) != 0.0:
			return "Invalid integer workers." + key
	# R1 M0-03 (owner, 2026-12-08): no population cap; beds in supplied houses are the only limit.
	if workers.has("population_max"):
		return "workers.population_max was removed: beds in supplied houses are the only limit"
	# How fast a new town is, as a share: people who gather, machines, and yards that need nobody (these stay the quickest).
	var pace: Variant = data.get("start_pace")
	if not pace is Dictionary:
		return "Missing start_pace"
	for key in ["people", "machines", "alone"]:
		if not _positive(pace.get(key)) or float(pace[key]) > 1.0 or float(pace[key]) < (0.85 if key == "alone" else 0.5):
			return "Invalid start_pace." + key
	if int(workers["initial"]) > int(workers["max"]) or int(workers["max"]) > 6:
		return "Unsupported recruit capacity"
	if not workers.get("recruit_cost") is Dictionary:
		return "Missing recruitment costs"
	for key in ["food","wood"]:
		if not _positive(workers["recruit_cost"].get(key)) or fmod(float(workers["recruit_cost"][key]),1.0) != 0.0:
			return "Invalid recruitment costs"
	if float(world["size"])!=48.0 or float(world["cell_size"])!=2.0 or int(world["section_cells"])!=8:
		return "P3 layout requires 48m, 2m cells and eight cells per section"
	for key in ["strategy","buildings","expansion"]:
		if not data.get(key) is Dictionary:
			return "Missing P3 section: "+key
	var strategy: Dictionary=data["strategy"]
	if not _positive(strategy.get("regional_work_factor")) or float(strategy["regional_work_factor"])>1.0:
		return "Invalid regional balance"
	if not _positive(strategy.get("demolition_refund")) or float(strategy["demolition_refund"])>1.0:
		return "Invalid demolition refund"
	for key in ["hauler_capacity","hauler_ammo","hauler_speed_factor","tool_factor","logistics_factor","armor_factor","ranged_range","ranged_arc","ranged_damage","ranged_cooldown","guard_radius","guard_bonus"]:
		if not _positive(strategy.get(key)):
			return "Invalid strategy."+key
	for key in ["hauler_speed_factor","tool_factor","logistics_factor","armor_factor"]:
		if float(strategy[key])>=1.0:
			return "Expected improvement factor below one"
	if int(strategy["hauler_capacity"])<=int(player["backpack_capacity"]) or int(strategy["hauler_ammo"])>=int(combat.get("ammo_reserve",0)) or float(strategy["ranged_arc"])>360.0:
		return "Invalid backpack or ranged tradeoff"
	for key in ["magazine","ammo_reserve","ammo_per_attack"]:
		if not _positive(combat.get(key)) or fmod(float(combat[key]),1.0)!=0.0:
			return "Invalid ammo value"
	if int(combat["ammo_per_attack"])!=1 or not combat.get("ammo_recipe") is Dictionary:
		return "Invalid ammo recipe"
	# Legacy hand-loading recipe: its inputs and the rounds it makes.
	if combat["ammo_recipe"].size()<2:
		return "Invalid ammo recipe"
	for key in combat["ammo_recipe"]:
		if not _positive(combat["ammo_recipe"][key]) or fmod(float(combat["ammo_recipe"][key]),1.0)!=0.0:
			return "Invalid ammo recipe"
	if not combat["ammo_recipe"].has("rounds"):
		return "Invalid ammo recipe"
	if not strategy.get("upgrades") is Dictionary:
		return "Missing upgrades"
	for id in ["tool","logistics","hauler","ranged","armor"]:
		if not strategy["upgrades"].get(id) is Dictionary:
			return "Missing upgrade "+id
		for kind in ["wood","scrap"]:
			if not _positive(strategy["upgrades"][id].get(kind)) or fmod(float(strategy["upgrades"][id][kind]),1.0)!=0.0:
				return "Invalid upgrade cost"
	for id in ["depot","workshop"]:
		if not data["buildings"].get(id) is Dictionary:
			return "Missing building "+id
		for kind in ["wood","scrap"]:
			if not _positive(data["buildings"][id].get(kind)) or fmod(float(data["buildings"][id][kind]),1.0)!=0.0:
				return "Invalid building cost"
	if not _positive(data["buildings"]["depot"].get("extra_storage")):
		return "Invalid depot capacity"
	for kind in ["wood","scrap","food"]:
		if not _positive(data["expansion"].get(kind)) or fmod(float(data["expansion"][kind]),1.0)!=0.0:
			return "Invalid expansion cost"
	var recovery: Dictionary=data.get("recovery",{})
	if int(recovery.get("healthy_floor",0))!=2 or int(recovery.get("max_deaths_per_encounter",0))!=1 or int(recovery.get("max_deaths_until_recovery",0))!=2 or int(recovery.get("gate_max_hp",0))!=100 or int(recovery.get("max_gate_damage",0))!=25 or float(recovery.get("max_exposed_loss_fraction",0.0))!=0.2:
		return "P4 recovery limits must match approved stop-loss"
	if not data.get("threats") is Dictionary:
		return "Missing threats"
	var threats: Dictionary=data["threats"]
	# Stage 2: raids, the gate and the deaths budget are gone; the opportunity sites and treatment stay.
	for key in ["heal_food","heal_wood","rescue_food"]:
		if not _positive(threats.get(key)):
			return "Invalid threats."+key
	for key in ["cache_reward","trade_cost","trade_reward"]:
		if not threats.get(key) is Dictionary:
			return "Missing opportunity terms"
		for kind in threats[key]:
			if not ["wood","scrap","food"].has(kind) or not _positive(threats[key][kind]) or fmod(float(threats[key][kind]),1.0)!=0.0:
				return "Invalid opportunity terms"
	# The trader site is barter: it must return less value than it takes (no arbitrage).
	var goods := {}
	for good in data["content"]["goods"]["goods"]:
		goods[good["id"]] = good
	var give_value := Content.side_value(threats["trade_cost"], goods, {})
	var get_value := Content.side_value(threats["trade_reward"], goods, {})
	if float(get_value) > float(give_value) * 0.85:
		return "Trader barter must return at most 85% of the value it takes"
	var construction_problem := validate_construction(data)
	if not construction_problem.is_empty():
		return construction_problem
	var station_problem := validate_stations_and_jobs(data)
	if not station_problem.is_empty():
		return station_problem
	var hero_problem := validate_hero_and_camera(data)
	if not hero_problem.is_empty():
		return hero_problem
	var combat_problem := validate_combat_timing(data.get("combat"))
	if not combat_problem.is_empty():
		return combat_problem
	var paths: Variant = data.get("paths")
	if not paths is Dictionary or not _positive(paths.get("dirt_walks")) or not _positive(paths.get("worn_walks")) or int(paths["worn_walks"]) <= int(paths["dirt_walks"]) or not paths.get("bonus") is Array or paths["bonus"].size() != 3:
		return "Invalid paths section (dirt < worn walk counts, three bonuses)"
	var last_bonus := 0.0
	for bonus in paths["bonus"]:
		if not _positive(bonus) or float(bonus) < last_bonus or float(bonus) > 0.5:
			return "paths.bonus must grow with the tier and stay at or below +50%"
		last_bonus = float(bonus)
	var clock_problem := validate_clock(data.get("clock"))
	if not clock_problem.is_empty():
		return clock_problem
	var ambitions_problem := validate_ambitions(data.get("ambitions"))
	if not ambitions_problem.is_empty():
		return ambitions_problem
	var land_problem := validate_land_and_growth(data)
	if not land_problem.is_empty():
		return land_problem
	return ""

## Stage 3 (M4-11, M4-12, M5-02): the growing claim cost, the hub ring and the daily newcomer limit.
## The numbers are the cards' (approved); this only checks their shape and order.
static func validate_land_and_growth(data: Dictionary) -> String:
	var by_kind: Variant = data.get("by_kind")
	if not by_kind is Dictionary or not by_kind.get("raise") is Array or by_kind["raise"].is_empty() or not by_kind["raise"].all(_positive) or not by_kind.get("copy") is Dictionary or not by_kind["copy"].values().all(func(v): return _positive(v) and float(v) >= 1.0):
		return "Invalid by_kind: what a level for all and one more of a kind cost"
	var expansion: Dictionary = data["expansion"]
	if not _positive(expansion.get("step_sections")) or fmod(float(expansion["step_sections"]), 1.0) != 0.0:
		return "expansion.step_sections must be a whole number above zero"
	if not _positive(expansion.get("most_steps")) or fmod(float(expansion["most_steps"]), 1.0) != 0.0:
		return "expansion.most_steps must be a whole number above zero"
	if not expansion.get("step") is Dictionary:
		return "Missing expansion.step"
	for kind in expansion["step"]:
		if not kind in ["wood", "scrap", "food"] or not (expansion["step"][kind] is int or expansion["step"][kind] is float) or float(expansion["step"][kind]) < 0.0 or fmod(float(expansion["step"][kind]), 1.0) != 0.0:
			return "Invalid expansion.step." + str(kind)
	if not expansion.get("rim") is Array or expansion["rim"].size() != 2:
		return "expansion.rim: the rim and the far side of it"
	for row in expansion["rim"]:
		if not row is Dictionary or not _positive(row.get("times")) or float(row["times"]) < 1.0 or float(row["times"]) > 5.0 or not row.get("goods") is Dictionary or not row["goods"].keys().all(func(good): return LedgerGoods.KINDS.has(good) and _positive(row["goods"][good]) and fmod(float(row["goods"][good]), 1.0) == 0.0):
			return "expansion.rim: times 1-5 and whole goods"
	if not _positive(expansion.get("hub_ring_seconds")) or float(expansion["hub_ring_seconds"]) > 120.0:
		return "expansion.hub_ring_seconds must be above 0 and at most 120"
	var growth: Variant = data.get("growth")
	if not growth is Dictionary:
		return "Missing section: growth"
	for key in ["per_day", "per_day_engineers"]:
		if not _positive(growth.get(key)) or fmod(float(growth[key]), 1.0) != 0.0 or float(growth[key]) > 4.0:
			return "growth.%s must be a whole number 1-4" % key
	if int(growth["per_day_engineers"]) < int(growth["per_day"]):
		return "growth.per_day_engineers must not be below growth.per_day"
	var every: Variant = growth.get("migrant_every_days")
	if not every is Dictionary:
		return "Missing growth.migrant_every_days"
	for key in ["friendly", "trusted"]:
		if not _positive(every.get(key)) or fmod(float(every[key]), 1.0) != 0.0:
			return "growth.migrant_every_days.%s must be a whole number of days" % key
	if int(every["trusted"]) > int(every["friendly"]):
		return "Trusted villages send migrants at least as often as Friendly ones"
	return ""

static func validate_clock(clock: Variant) -> String:
	if not clock is Dictionary:
		return "Missing section: clock"
	for key in ["fixed_step", "day_seconds", "days_per_season", "max_steps_per_frame"]:
		if not _positive(clock.get(key)):
			return "Invalid clock." + key
	var per_day := float(clock["day_seconds"]) / float(clock["fixed_step"])
	if float(clock["fixed_step"]) > 0.25 or absf(per_day - roundf(per_day)) > 0.0001:
		return "clock.fixed_step must be <= 0.25 and divide day_seconds"
	for key in ["days_per_season", "max_steps_per_frame"]:
		if fmod(float(clock[key]), 1.0) != 0.0:
			return "clock.%s must be an integer" % key
	if not clock.get("seasons") is Array or clock["seasons"].is_empty():
		return "Invalid clock.seasons"
	if not _positive(clock.get("daylight_seconds")) or float(clock["daylight_seconds"]) >= float(clock["day_seconds"]) or absf(float(clock["daylight_seconds"]) / float(clock["fixed_step"]) - roundf(float(clock["daylight_seconds"]) / float(clock["fixed_step"]))) > 0.0001:
		return "clock.daylight_seconds must be shorter than the day and a whole number of steps"
	if not clock.get("season_days") is Array or clock["season_days"].size() != clock["seasons"].size():
		return "clock.season_days needs one length per season"
	for count in clock["season_days"]:
		if not _positive(count) or fmod(float(count), 1.0) != 0.0 or int(count) > 30:
			return "clock.season_days must be whole days"
	if clock.has("night_sleep") and not clock["night_sleep"] is bool:
		return "clock.night_sleep must be true or false"
	if not ["relaxed", "standard", "challenge"].has(str(clock.get("default_difficulty"))):
		return "Invalid clock.default_difficulty"
	var speeds: Variant = clock.get("speeds")
	if not speeds is Array or speeds.is_empty() or int(speeds[0]) != 1:
		return "clock.speeds must start at 1"
	for speed in speeds:
		if not _positive(speed) or fmod(float(speed), 1.0) != 0.0 or int(speed) > 64:
			return "Invalid clock speed"
	return ""

static func validate_combat_timing(combat: Variant) -> String:
	if not combat is Dictionary:
		return "Missing section: combat"
	for key in ["hero_melee_windup", "hero_melee_recovery", "hero_ranged_windup", "attack_move_factor", "dash_distance", "dash_seconds", "dash_cooldown"]:
		if not _positive(combat.get(key)):
			return "Invalid combat." + key
	if float(combat["attack_move_factor"]) > 1.0:
		return "combat.attack_move_factor must be <= 1"
	if float(combat["dash_seconds"]) > float(combat["dash_cooldown"]):
		return "combat.dash_seconds must not exceed dash_cooldown"
	return ""

static func validate_hero_and_camera(data: Dictionary) -> String:
	var hero: Variant = data.get("hero")
	if not hero is Dictionary or not _positive(hero.get("aura_radius")) or not _positive(hero.get("aura_interval_factor")) or float(hero["aura_interval_factor"]) > 1.0:
		return "Invalid hero aura (radius > 0, interval factor in (0,1])"
	var cam: Dictionary = data["camera"]
	# The overview is never locked behind a wait (owner: time is not a resource), so 0 is valid.
	if not (cam.get("overview_unlock_seconds") is int or cam.get("overview_unlock_seconds") is float) or float(cam["overview_unlock_seconds"]) < 0.0 or float(cam["overview_unlock_seconds"]) > 0.0:
		return "camera.overview_unlock_seconds must be 0: no time gates"
	for key in ["overview_size", "overview_min_size", "overview_max_size", "overview_pan_speed"]:
		if not _positive(cam.get(key)):
			return "Invalid camera." + key
	if float(cam["overview_min_size"]) >= float(cam["overview_max_size"]) or float(cam["overview_size"]) < float(cam["overview_min_size"]) or float(cam["overview_size"]) > float(cam["overview_max_size"]):
		return "camera overview sizes must satisfy min <= size <= max"
	return validate_follow_camera(cam)

## Master 6.11 follow camera (perspective). The keys are optional so older balance files that only
## carry height/offset_z keep working (the rig derives pitch and distance from them); when present
## they must make a sane rig: FOV 20-70 deg, pitch 45-85 deg (lower shows the horizon on tall phones), min <= distance <= max, small lead.
static func validate_follow_camera(cam: Dictionary) -> String:
	var limits := {"fov": [20.0, 70.0], "pitch": [45.0, 85.0], "distance": [4.0, 40.0], "distance_min": [4.0, 40.0], "distance_max": [4.0, 40.0], "focus_ahead": [0.0, 6.0], "lead": [0.0, 4.0], "zoom_ease_seconds": [0.0, 1.0], "transition_seconds": [0.0, 2.0]}
	for key in limits:
		if not cam.has(key):
			continue
		var value: Variant = cam[key]
		if not (value is int or value is float) or not is_finite(float(value)) or float(value) < float(limits[key][0]) or float(value) > float(limits[key][1]):
			return "Invalid camera.%s (%s..%s)" % [key, str(limits[key][0]), str(limits[key][1])]
	var dist := float(cam.get("distance", Vector2(float(cam.get("offset_z", 14.0)), float(cam.get("height", 14.0))).length()))
	if float(cam.get("distance_min", dist)) > dist or float(cam.get("distance_max", dist)) < dist:
		return "camera follow distances must satisfy distance_min <= distance <= distance_max"
	return ""

const JOB_CATEGORIES := ["supply", "build", "food", "wood", "scrap", "storage"]
static func validate_stations_and_jobs(data: Dictionary) -> String:
	var hauler: Variant = data["workers"].get("hauler") if data.get("workers") is Dictionary else null
	if not hauler is Dictionary or not _positive(hauler.get("speed")) or float(hauler["speed"]) < 1.0 or float(hauler["speed"]) > 2.0 or not _positive(hauler.get("carry")) or float(hauler["carry"]) > 40.0 or not _positive(hauler.get("stops")) or float(hauler["stops"]) > 12.0:
		return "Invalid workers.hauler (carry, speed 1-2, stops)"
	var stations: Variant = data.get("stations")
	if not stations is Dictionary or not _positive(stations.get("reach")) or float(stations["reach"]) > 3.0:
		return "Invalid stations.reach"
	# V2: the ammo bench makes ammo from metal and fuel (data/recipes.json). combat.ammo_recipe is the
	# legacy v0.20 hand-loading craft (Strategy.craft_ammo, no longer reachable from the game UI); it
	# only has to be a valid recipe of its own and make rounds of the same single ammo type.
	var ammo: Dictionary = Content.recipe(data["content"], "ammo")
	if ammo.is_empty() or not ammo["outputs"].has("ammo"):
		return "data/recipes.json needs the ammo recipe"
	var jobs: Variant = data.get("jobs")
	if not jobs is Dictionary or not jobs.get("category_order") is Array or not jobs.get("building_weights") is Dictionary:
		return "Missing jobs section"
	var order: Array = jobs["category_order"]
	if order.size() != JOB_CATEGORIES.size():
		return "jobs.category_order must list every category once"
	for category in JOB_CATEGORIES:
		if order.count(category) != 1:
			return "jobs.category_order must list every category once"
	for key in ["low", "normal", "high"]:
		if not _positive(jobs["building_weights"].get(key)):
			return "Invalid jobs.building_weights." + key
	if not _positive(jobs.get("request_fraction")) or float(jobs["request_fraction"]) > 1.0:
		return "Invalid jobs.request_fraction"
	# Stage 1 (G1): stock limits are days of use with a floor; the player's overrides live in the save.
	if not _positive(jobs.get("stock_days")) or float(jobs["stock_days"]) > 30.0:
		return "Invalid jobs.stock_days (0 < days <= 30)"
	var floors: Variant = jobs.get("min_stock")
	if not floors is Dictionary:
		return "Invalid jobs.min_stock"
	for good in floors:
		if not good in ["water", "planks", "fuel", "metal", "tools", "medicine", "components", "stone", "flax", "cloth", "bread", "gun_parts", "bricks", "clothes", "steel", "furniture", "sulphur", "powder", "slugs", "salt", "salted_fish"] or not (floors[good] is int or floors[good] is float) or float(floors[good]) < 0.0 or float(floors[good]) != floor(float(floors[good])):
			return "Invalid jobs.min_stock." + str(good)
	for good in jobs.get("stock_share", {}):
		if not floors.has(good) or not _positive(jobs["stock_share"][good]) or float(jobs["stock_share"][good]) > 0.5:
			return "Invalid jobs.stock_share." + str(good)
	return ""

static func validate_construction(data: Dictionary) -> String:
	var construction: Variant = data.get("construction")
	if not construction is Dictionary:
		return "Missing section: construction"
	for key in ["work_unit_seconds", "max_builders", "reach"]:
		if not _positive(construction.get(key)):
			return "Invalid construction." + key
	if int(construction["max_builders"]) > 3 or fmod(float(construction["max_builders"]), 1.0) != 0.0:
		return "construction.max_builders must be 1-3"
	if float(construction["work_unit_seconds"]) < 1.0 or float(construction["work_unit_seconds"]) > 5.0:
		return "construction.work_unit_seconds must be 1-5 s (short work actions)"
	for kind in ["depot", "workshop"]:
		var work: Variant = data["buildings"][kind].get("build_work")
		if not (work is int or work is float) or fmod(float(work), 1.0) != 0.0 or float(work) < 1.0 or float(work) > 40.0:
			return "Invalid buildings.%s.build_work (1-40 work units)" % kind
	if not _positive(data["hero"].get("site_work_factor")) or float(data["hero"]["site_work_factor"]) < 1.0:
		return "Invalid hero.site_work_factor"
	return ""

## Stage 3 (M5-01, master 4.13): the R1 ambitions are templates #1, 3-10 and 17 with their approved targets
## and rewards (coins, or friendship with a village). Three cards are open at a time.
const AMBITION_IDS := [1, 3, 4, 5, 6, 7, 8, 9, 10, 17]
const AMBITION_GOALS := ["sawmill_near_trees", "make", "find_village", "stall_sell", "claim_forest", "tier", "route", "houses_supplied_days", "winter_fuel"]
const AMBITION_REQUIRES := ["start", "sawmill", "village", "claimed", "settlers", "trading_post", "houses_2", "autumn"]
static func validate_ambitions(section: Variant) -> String:
	if not section is Dictionary:
		return "Missing section: ambitions"
	if not (section.get("open") is int or section.get("open") is float) or int(section["open"]) != 3:
		return "ambitions.open must be 3 (master 4.13)"
	var templates: Variant = section.get("templates")
	if not templates is Array or templates.size() != AMBITION_IDS.size():
		return "ambitions.templates must hold the 10 R1 templates"
	var seen := {}
	for t in templates:
		if not t is Dictionary or not (t.get("id") is int or t.get("id") is float) or not AMBITION_IDS.has(int(t["id"])) or seen.has(int(t["id"])):
			return "Invalid ambitions template id"
		seen[int(t["id"])] = true
		if not t.get("text") is String or str(t["text"]).is_empty():
			return "Invalid ambitions text (#%d)" % int(t["id"])
		if not AMBITION_GOALS.has(str(t.get("goal", ""))) or not AMBITION_REQUIRES.has(str(t.get("requires", ""))):
			return "Invalid ambitions goal or requirement (#%d)" % int(t["id"])
		if not _positive(t.get("target")) or fmod(float(t["target"]), 1.0) != 0.0:
			return "Invalid ambitions target (#%d)" % int(t["id"])
		var reward: Variant = t.get("reward")
		if not reward is Dictionary or reward.size() != 1 or not (reward.has("coins") or reward.has("friendship")):
			return "Ambition rewards are coins or friendship only (#%d)" % int(t["id"])
		var amount: Variant = reward.values()[0]
		if not _positive(amount) or fmod(float(amount), 1.0) != 0.0 or float(amount) > 100.0:
			return "Invalid ambitions reward (#%d)" % int(t["id"])
		match str(t["goal"]):
			"make":
				if not t.get("good") is String or str(t["good"]).is_empty():
					return "ambitions make needs a good (#%d)" % int(t["id"])
			"tier":
				if not str(t.get("tier", "")) in ["settlers", "engineers"]:
					return "ambitions tier must be settlers or engineers (#%d)" % int(t["id"])
			"sawmill_near_trees":
				if not _positive(t.get("walk_seconds")):
					return "ambitions sawmill walk must be positive (#%d)" % int(t["id"])
	return ""
