extends SceneTree
## Run with an X11 display or Xvfb in GL Compatibility. Writes transparent 128 px card images.
const World = preload("res://scripts/world/bootstrap_world.gd")
const Models = preload("res://scripts/view/building_model.gd")
const Runs = preload("res://scripts/view/look/wall_runs.gd")
const Art = preload("res://scripts/view/field_art.gd")

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	var directory := "res://assets/ui/thumbs"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 128)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var world := World.new()
	world.config = World.Config.load_data()
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("#ece1cf")
	environment.environment.ambient_light_energy = 0.8
	viewport.add_child(environment)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, -36, 0)
	key.light_energy = 1.2
	viewport.add_child(key)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	viewport.add_child(camera)
	camera.make_current()
	var only := OS.get_cmdline_user_args() # names after "--": just these
	for kind in World.StrategyPanel.TYPES:
		if not only.is_empty() and not only.has(kind):
			continue
		var subject := Node3D.new()
		viewport.add_child(subject)
		var cells := world._building_cells(kind)
		var metres := Vector2(cells) * Models.CELL_METRES
		var rect := Rect2(-metres * 0.5, metres)
		if Models.create(subject, kind, 1, rect, Vector3(0, 0, metres.y), cells) == null:
			var look: Dictionary = World.BUILDING_LOOK.get(kind, World.BUILDING_LOOK["_default"])
			var height := float(look["height"])
			Art.box(subject, "Building", Vector3(metres.x, height, metres.y), Vector3(0, height * 0.5, 0), look["color"])
			Art.box(subject, "Roof", Vector3(metres.x + 0.1, 0.17, metres.y + 0.1), Vector3(0, height + 0.085, 0), world._roof_color(kind))
			Art.building(subject, kind, rect, height)
		if kind in ["wall", "gate"]: # a stretch of wall says more than one post
			var row := []
			for i in [-1, 0, 1]:
				var part: String = kind if i == 0 else "wall"
				var spot := Rect2(Vector2(i * 2.0 - 1.0, -1.0), Vector2(2, 2))
				row.append({"kind": part, "anchor": Vector2i(i, 0), "level": 1, "rect": spot})
				if i != 0:
					var side := Node3D.new()
					subject.add_child(side)
					side.position.x = i * 2.0
					Models.create(side, "wall", 1, Rect2(-1, -1, 2, 2), Vector3(0, 0, 2), Vector2i(1, 1))
			var line := MeshInstance3D.new()
			line.mesh = Runs.build(Runs.pieces(row))
			line.material_override = preload("res://scripts/view/look/mesh_kit.gd").material()
			subject.add_child(line)
		var bounds := Models._bounds(subject)
		var center := bounds.get_center()
		camera.position = center + Vector3(7, 6, 10)
		camera.look_at(center)
		camera.size = maxf(Vector2(bounds.size.x, bounds.size.z).length(), bounds.size.y * 1.1) * 1.14
		await RenderingServer.frame_post_draw
		var file := "%s/%s.png" % [directory, kind]
		if viewport.get_texture().get_image().save_png(file) != OK:
			push_error("Could not write " + file)
			world.free()
			quit(1)
			return
		subject.free()
	world.free()
	quit()
