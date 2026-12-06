extends RefCounted
const Layout = preload("res://scripts/core/world_layout.gd")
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
	var problem := validate(data)
	if not problem.is_empty():
		push_error(problem)
		return {}
	return data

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
	for key in ["radius", "max_targets", "units_per_target", "swing_seconds", "stationary_speed"]:
		if not _positive(gather.get(key)):
			return "Invalid gather." + key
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
	for pair in [[player, "max_hp"], [player, "retreat_hp"], [player, "backpack_capacity"], [gather, "max_targets"], [gather, "units_per_target"], [economy, "storage_capacity"], [combat, "melee_damage"], [combat, "walker_hp"], [combat, "walker_damage"], [combat, "walker_count"]]:
		if fmod(float(pair[0][pair[1]]), 1.0) != 0.0:
			return "Expected integer: " + str(pair[1])
	if int(gather["max_targets"]) > 3:
		return "P1 supports at most three gathering targets"
	var objectives: Dictionary = data["objectives"]
	if not objectives.get("first_deposit") is Dictionary:
		return "Missing first deposit objective"
	for key in ["wood", "scrap"]:
		var target: Variant = objectives["first_deposit"].get(key)
		if not _positive(target) or fmod(float(target), 1.0) != 0.0:
			return "Invalid deposit objective: " + key
	if int(objectives["first_deposit"]["wood"]) + int(objectives["first_deposit"]["scrap"]) > int(economy["storage_capacity"]) - total:
		return "Opening objective does not fit initial storage"
	for key in ["cache_capacity","treasury_capacity"]:
		if not _positive(economy.get(key)) or fmod(float(economy[key]),1.0) != 0.0:
			return "Invalid economy." + key
	var initial_gold: Variant = economy["initial"].get("gold")
	if not (initial_gold is float or initial_gold is int) or float(initial_gold) < 0.0 or float(initial_gold) > float(economy["treasury_capacity"]) or fmod(float(initial_gold),1.0) != 0.0:
		return "Invalid initial gold"
	if not economy.get("reserve") is Dictionary:
		return "Missing reserve"
	for kind in ["wood","scrap","food"]:
		var floor_amount: Variant = economy["reserve"].get(kind)
		if not (floor_amount is float or floor_amount is int) or float(floor_amount) < 0.0 or float(floor_amount) > float(economy["initial"][kind]) or fmod(float(floor_amount),1.0) != 0.0:
			return "Invalid protected reserve"
	for key in ["workers","market"]:
		if not data.get(key) is Dictionary:
			return "Missing section: " + key
	var workers: Dictionary = data["workers"]
	for key in ["initial","max","speed","cargo","work_seconds"]:
		if not _positive(workers.get(key)):
			return "Invalid workers." + key
	for key in ["initial","max","cargo"]:
		if fmod(float(workers[key]),1.0) != 0.0:
			return "Invalid integer workers." + key
	if int(workers["initial"]) > int(workers["max"]) or int(workers["max"]) > 6:
		return "Unsupported recruit capacity"
	if not workers.get("recruit_cost") is Dictionary:
		return "Missing recruitment costs"
	for key in ["food","gold"]:
		if not _positive(workers["recruit_cost"].get(key)) or fmod(float(workers["recruit_cost"][key]),1.0) != 0.0:
			return "Invalid recruitment costs"
	var market: Dictionary = data["market"]
	if not _positive(market.get("offer_units")) or fmod(float(market["offer_units"]),1.0) != 0.0:
		return "Invalid market quantity"
	for kind in ["wood","scrap","food"]:
		if not market.get(kind) is Dictionary:
			return "Missing market offer"
		for side in ["buy","sell"]:
			if not _positive(market[kind].get(side)) or fmod(float(market[kind][side]),1.0) != 0.0:
				return "Invalid market price"
		if int(market[kind]["buy"]) <= int(market[kind]["sell"]):
			return "Market spread must be positive"
	if not market.get("contract") is Dictionary:
		return "Missing contract"
	for key in ["wood","scrap","gold"]:
		if not _positive(market["contract"].get(key)) or fmod(float(market["contract"][key]),1.0) != 0.0:
			return "Invalid contract"
	if int(market["contract"]["gold"]) > int(market["contract"]["wood"])*int(market["wood"]["buy"]) + int(market["contract"]["scrap"])*int(market["scrap"]["buy"]):
		return "Contract may not profit from pure buy/resell"
	return ""
