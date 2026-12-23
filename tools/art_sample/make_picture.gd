extends SceneTree
## ART SAMPLE: draws the same corner of a town as it is today and in the rounded look, and counts what each costs.
##   godot --path . --rendering-method gl_compatibility --script res://tools/art_sample/make_picture.gd -- <folder>
const Stage := preload("res://tools/art_sample/stage.gd")
const FOCUS := Vector3(0, 0, -0.6)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else "user://"
	for look in ["today", "new"]:
		var stage := Stage.new()
		root.add_child(stage)
		stage.setup(look == "new")
		stage.freeze()
		stage.aim(FOCUS)
		await _shot(folder, look + "-1x", Vector2i(540, 960), true)
		await _shot(folder, look + "-2x", Vector2i(1080, 1920))
		stage.aim(Vector3(0.1, 0.3, -2.0), 13.0)
		await _shot(folder, look + "-close", Vector2i(1080, 1350))
		stage.queue_free()
		for i in 3:
			await process_frame
	quit()

func _shot(folder: String, tag: String, size: Vector2i, count := false) -> void:
	root.size = size
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(tag + ".png"))
	if count:
		print("%s: %d triangles, %d draw calls (shadow pass counted in)" % [tag, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
