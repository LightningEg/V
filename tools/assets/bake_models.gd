extends SceneTree
## Makes every model that is always the same ready in advance (see scripts/view/baked.gd): drawn or read here once,
## written to assets/baked/, only loaded by the built app. Run after the import and before the export:
##   godot --headless --path . --script res://tools/assets/bake_models.gd
## The folder is not in git. Models of changed code are simply made again by the next build.
const Baked := preload("res://scripts/view/baked.gd")
const Lighter := preload("res://tools/assets/lighter.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	Baked.on = false
	Baked.collecting = {}
	# A world of its own draws the villages, plants, rocks and stumps.
	var world: Node = load("res://scenes/main.tscn").instantiate()
	world.autosave_enabled = false
	world.save_path = "user://bake_models_unused.json"
	root.add_child(world)
	world.autosave_enabled = false
	for i in 4:
		await process_frame
	var Made: GDScript = load("res://scripts/view/look/made_buildings.gd")
	for spec in world.config["content"]["buildings"]["buildings"]:
		var kind := str(spec["id"])
		if Made.has(kind):
			for level in 4:
				for base in ([1, 2, 3] if Made.ON_BASTION.has(kind) else [0]):
					Made.made(kind, level, world._building_cells(kind), base)
	for folder in ["buildings", "carry", "characters/presets", "paths", "props"]:
		for file in DirAccess.get_files_at("res://assets/models/" + folder):
			if file.ends_with(".glb"):
				Baked.scene("res://assets/models/%s/%s" % [folder, file])
	var ground := Node3D.new()
	root.add_child(ground)
	for i in 4:
		load("res://scripts/view/look/nest_look.gd").build(ground, i, Vector3.ZERO)
	load("res://scripts/view/look/raider_camp_look.gd").build(ground, Vector3.ZERO, 0.0)
	var Places: GDScript = load("res://scripts/view/look/landmarks.gd")
	for kind in Places.LOOKS:
		Baked.mesh("place_" + kind, Places.draw.bind(kind))
	var Dress: GDScript = load("res://scripts/view/look/land_dress.gd")
	for land in Dress.THINGS:
		for thing in Dress.THINGS[land]:
			Baked.mesh("dress_" + thing, Dress._draw.bind(thing))
	Baked.mesh("trip_camp", load("res://scripts/view/look/trip_look.gd").draw_camp)
	# What people and attackers wear and hold.
	var Actor: GDScript = load("res://scripts/view/actor_model.gd")
	var Tools: GDScript = load("res://scripts/view/look/hand_tools.gd")
	var figure = Actor.create(ground, "survivor_b", 1.5, 0.0)
	var Foe: GDScript = load("res://scripts/view/look/foe_look.gd")
	for kind in ["spitter", "looter", "crusher", "spewer", "bearer", "burster", "howler", "rammer", "mother", "stomper", "leaper", "dragger", "stoneback", "warden"]:
		Foe.dress(figure, kind)
	Foe.sack(figure, true)
	var Gear: GDScript = load("res://scripts/view/look/gear_look.gd")
	for kind in Gear.GUARD:
		Gear.guard(figure, kind)
	for row in [["vest", "boots"], ["plates", "runners"], ["hard", "runners"]]:
		Gear.hero(figure, row[0], row[1])
	for kind in ["axe", "pick", "hammer", "wrench", "crowbar", "war_hammer", "machete", "club", "rifle", "shotgun", "sniper"]:
		Tools.make(kind).free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Baked.ROOT))
	var failed := 0
	var seen := {}
	for path in Baked.collecting:
		Lighter.everything(Baked.collecting[path], seen)
	print("Triangles near %d, far away %d, for the shadow %d" % [Lighter.before, Lighter.after, Lighter.shadows])
	for path in Baked.collecting:
		if ResourceSaver.save(Baked.collecting[path], path, ResourceSaver.FLAG_COMPRESS) != OK:
			failed += 1
			printerr("ERROR: could not write ", path)
	print("Ready-made models: %d written, %d failed" % [Baked.collecting.size() - failed, failed])
	Baked.collecting = null
	world.free()
	ground.free()
	quit(1 if failed > 0 else 0)
