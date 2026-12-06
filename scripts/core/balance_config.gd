extends RefCounted
## Validate only settings consumed by P0. Future systems must validate their own fields.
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
		return "P0 test ground must be 32–96m"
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
	return ""
