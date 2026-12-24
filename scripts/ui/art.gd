extends RefCounted
## The game's pictures, each read once and kept (2026-12-24, owner: "without any dropped frames"). The engine forgets a
## picture nobody shows any more, so a page that was built anew read all its icons from the storage again.
## `read_ahead` has a thread read every one of them during the first moments of a game.
const FOLDERS := ["icons/color", "icons/ui", "icons/goods", "icons/enemies", "icons/facts", "icons/gifts", "icons/orders", "icons/roles", "icons/skills", "icons/tabs", "icons/tiers", "thumbs"]
static var _kept: Dictionary = {}
static var _asked: Dictionary = {}

## The picture, null when there is no such file.
static func of(path: String) -> Texture2D:
	if not _kept.has(path):
		if _asked.has(path):
			_kept[path] = ResourceLoader.load_threaded_get(path)
			_asked.erase(path)
		else:
			_kept[path] = load(path) if ResourceLoader.exists(path) else null
	return _kept[path]

static func read_ahead(folder: String) -> void:
	for file in ResourceLoader.list_directory("res://assets/ui/" + folder):
		var path := "res://assets/ui/%s/%s" % [folder, file]
		if file.get_extension() in ["svg", "png"] and not _kept.has(path) and not _asked.has(path) and ResourceLoader.load_threaded_request(path) == OK:
			_asked[path] = true
