extends SceneTree
## Look-check for the master 6.11 camera rig (scripts/world/camera_rig.gd) on a fresh town at
## 540x960: follow view (default, nearest, farthest), half-way into the overview blend, and the
## orthographic overview map. Prints screen->ground picking round-trips for each pose.
## Run: LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x1280x24" godot --path . --audio-driver Dummy
##      --rendering-method gl_compatibility --script res://tests/audit/cam_rig_preview.gd -- --no-autosave
const MAIN=preload("res://scenes/main.tscn")
var OUT:=ProjectSettings.globalize_path("res://screenshots/audit/")
var world
func _initialize() -> void:
	call_deferred("_run")
func frames(n: int) -> void:
	for i in range(n):
		await process_frame
	await RenderingServer.frame_post_draw
func shot(label: String) -> void:
	await frames(3)
	root.get_texture().get_image().save_png(OUT+label+".png")
	var hero: Vector3=world.player.global_position
	var screen: Vector2=world.camera.unproject_position(hero)
	var back: Variant=world._ground_point(screen)
	var err:=-1.0 if back==null else Vector2((back as Vector3).x-hero.x,(back as Vector3).z-hero.z).length()
	print("SHOT %s proj=%d hero_px=%s pick_err=%.4f top_hud=%.0f" % [label,world.camera.projection,str(screen),err,world.hud.top_panel.get_global_rect().end.y])
func pose(blend: float) -> void:
	world.camera_rig.blend=blend
	world.camera_rig.apply(world.camera,world.player.global_position)
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size=Vector2i(540,960)
	world=MAIN.instantiate()
	world.save_path="user://cam-rig-preview-none.dat"
	root.add_child(world)
	world.autosave_enabled=false
	await frames(5)
	if world.has_method("close_guide"):
		world.close_guide()
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.hud.toast.clear()
	world._update_camera()
	await shot("rig-a-follow")
	world.set_process(false)
	world.camera_rig.view_distance=world.camera_rig.distance_min
	pose(0.0)
	await shot("rig-b-follow-near")
	world.camera_rig.view_distance=world.camera_rig.distance_max
	pose(0.0)
	await shot("rig-c-follow-far")
	world.overview.enter(world.sim.hero.position)
	world.camera_rig.ov_focus=world.overview.focus
	world.camera_rig.ov_size=world.overview.size
	pose(0.5)
	await shot("rig-d-blend-half")
	world.set_process(true)
	world.set_overview(true)
	await shot("rig-e-overview")
	quit(0)
