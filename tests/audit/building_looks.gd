extends SceneTree
## Pictures of the buildings drawn in code: levels 1-3 side by side, seen like the follow camera, by day (or dusk).
## Not a gate suite. Run (needs xvfb), about 15 s:
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x1280x24" godot --path . --audio-driver Dummy \
##     --rendering-method gl_compatibility --script res://tests/audit/building_looks.gd -- --no-autosave --kinds=bakery,loom --out=/abs/dir
## Writes <kind>.png (three levels from the front), <kind>-back.png (turned round) and <kind>-dusk.png; prints triangles.
const MAIN = preload("res://scenes/main.tscn")
const BuildingModel = preload("res://scripts/view/building_model.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const MadeBuildings = preload("res://scripts/view/look/made_buildings.gd")
const TownLook = preload("res://scripts/view/look/town_look.gd")
var world
var out_dir := ""

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var kinds: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kinds="):
			kinds = a.substr(8).split(",")
		if a.begins_with("--out="):
			out_dir = a.substr(6).trim_suffix("/") + "/"
	if kinds.is_empty():
		kinds = PackedStringArray(MadeBuildings.SCRIPTS.keys())
	if out_dir == "":
		out_dir = ProjectSettings.globalize_path("res://screenshots/look/")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1200, 560)
	world = MAIN.instantiate()
	root.add_child(world)
	world.autosave_enabled = false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 5:
		await process_frame
	world.set_process(false)
	world.hud.visible = false
	world.mobile.visible = false
	for child in world.building_root.get_children():
		child.visible = false
	var stage := Vector3(300, 0, 300) # far from the town: a clean lawn
	var lawn := MeshInstance3D.new()
	lawn.mesh = PlaneMesh.new()
	lawn.mesh.size = Vector2(120, 120)
	lawn.material_override = StandardMaterial3D.new()
	lawn.material_override.albedo_color = Color("#7e9a4e")
	lawn.position = stage
	world.add_child(lawn)
	for kind in kinds:
		var cells: Vector2i = world._building_cells(kind)
		var step := cells.x * 2.0 + 1.6
		var made: Array = []
		for level in [1, 2, 3]:
			var at := stage + Vector3((level - 2) * step, 0, 0)
			var size := MadeBuildings.plot(cells)
			var rect := Rect2(at.x - size.x * 0.5, at.z - size.y * 0.5, size.x, size.y)
			var model = BuildingModel.create(world, kind, level, rect, at + Vector3(0, 0, size.y), cells)
			made.append(model)
			var person: Node3D = ActorModel.create(model, "survivor_a", 1.35, 0.0)
			if person != null:
				person.position = Vector3(size.x * 0.5 + 0.35, 0, size.y * 0.5 + 0.2)
			if model.has_meta("anchor") == false and model.get_node_or_null("Made") != null:
				var triangles := 0
				var bounds := AABB()
				for mi in model.get_node("Made").get_children():
					var mesh := (mi as MeshInstance3D).mesh
					var shared: int = mesh.surface_get_array_index_len(0) # rounded parts share their corners
					triangles += (shared if shared > 0 else mesh.surface_get_array_len(0)) / 3
					bounds = bounds.merge((mi as MeshInstance3D).mesh.get_aabb())
				print("LOOK %s L%d triangles %d height %.2f box x %.2f..%.2f z %.2f..%.2f (plot %.1f x %.1f)" % [kind, level, triangles, model.height, bounds.position.x, bounds.end.x, bounds.position.z, bounds.end.z, size.x, size.y])
		await _shot(kind, stage, step)
		for model in made:
			model.rotation.y += PI
		await _shot(kind + "-back", stage, step)
		for model in made:
			model.rotation.y -= PI
		var sun = world.get_node_or_null("Sun")
		var energy: float = sun.light_energy if sun != null else 0.0
		TownLook.set_night(1.0)
		if sun != null:
			sun.light_energy = 0.3
		await _shot(kind + "-dusk", stage, step)
		TownLook.set_night(0.0)
		if sun != null:
			sun.light_energy = energy
		for model in made:
			model.queue_free()
	quit(0)

func _shot(name: String, at: Vector3, step: float) -> void:
	var cam: Camera3D = world.camera
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 38.0
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	var focus := at + Vector3(0, 1.0, 0)
	var distance := step * 4.1 + 2.0
	cam.global_position = focus + Vector3(0.22, sin(deg_to_rad(38.0)), cos(deg_to_rad(38.0))).normalized() * distance
	cam.look_at(focus, Vector3.UP)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir + name + ".png")
	print("SHOT ", out_dir + name + ".png")
