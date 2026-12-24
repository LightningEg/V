extends RefCounted
## READY-MADE MODELS (2026-12-24, owner: "without any dropped frames"). Drawing a model in code takes 5-9 ms on a
## desktop and reading a .glb up to 20, several pictures' worth on a phone. `tools/assets/bake_models.gd` does both once
## when the app is built and keeps the results under assets/baked/; the game only reads them, on a thread of the engine.
## The folder is not in git and the files are used only by a built app (or with OUTPOST_BAKED=1), so what is drawn from
## the project itself is never out of date. A model without a file is drawn as before. View only.
const ROOT := "res://assets/baked/"
static var on: bool = OS.has_feature("template") or OS.get_environment("OUTPOST_BAKED") == "1"
## While the files are being made: path -> what belongs in it.
static var collecting: Variant = null
## Meshes used so far: what stands in several places is read or drawn once.
static var _used: Dictionary = {}

static func path_of(key: String) -> String:
	return ROOT + key.validate_filename().replace(" ", "") + ".res"

## The file's content, null without one.
static func take(key: String) -> Resource:
	if not on:
		return null
	var path := path_of(key)
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return ResourceLoader.load_threaded_get(path)
	return load(path) if ResourceLoader.exists(path) else null

static func keep(key: String, what: Resource) -> void:
	if collecting != null and what != null:
		collecting[path_of(key)] = what

## A mesh that is always the same: read when there is a file, else drawn by `make`.
static func mesh(key: String, make: Callable) -> Mesh:
	if not _used.has(key):
		_used[key] = take(key) as Mesh
		if _used[key] == null:
			_used[key] = make.call()
			keep(key, _used[key])
	return _used[key]

## Several meshes and what belongs to them (no objects in it): a dictionary that is always the same.
static func set_of(key: String, make: Callable) -> Dictionary:
	var ready := take(key)
	if ready != null:
		return ready.get_meta("set")
	var drawn: Dictionary = make.call()
	if collecting != null:
		var box := Resource.new()
		box.set_meta("set", drawn)
		keep(key, box)
	return drawn

## Starts reading a file ahead on a thread. False when there is none.
static func ask(key: String) -> bool:
	if not on:
		return false
	var path := path_of(key)
	return ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK

## A file asked for is still being read.
static func reading(key: String) -> bool:
	return on and ResourceLoader.load_threaded_get_status(path_of(key)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS

## The scene in a .glb, packed: every copy shares its meshes and animations.
static func scene(path: String) -> PackedScene:
	var ready := take(path.trim_prefix("res://assets/models/")) as PackedScene
	if ready != null or not FileAccess.file_exists(path):
		return ready
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		return null
	var made := document.generate_scene(state)
	var packed := PackedScene.new()
	var fine := packed.pack(made) == OK
	made.free()
	if not fine:
		return null
	keep(path.trim_prefix("res://assets/models/"), packed)
	return packed
