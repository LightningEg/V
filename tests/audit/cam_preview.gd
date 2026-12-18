extends SceneTree
## Audit what-if (logs/14), run after audit_play.gd with the same flags: load the minute-120 audit town and render the follow view with the current
## game camera (now the master 6.11 rig, scripts/world/camera_rig.gd) and with hand-set perspective what-if poses.
const MAIN=preload("res://scenes/main.tscn")
const SAVE:="user://audit-play.dat"
var OUT:=ProjectSettings.globalize_path("res://screenshots/audit/")
var world
func _initialize() -> void:
	call_deferred("_run")
func frames(n: int) -> void:
	for i in range(n):
		await process_frame
	await RenderingServer.frame_post_draw
func shot(label: String) -> void:
	await frames(4)
	root.get_texture().get_image().save_png(OUT+label+".png")
	print("SHOT ",label)
func persp(focus: Vector3, dist: float, pitch_deg: float, fov: float, yaw_deg: float=0.0) -> void:
	var cam: Camera3D=world.camera
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.fov=fov
	var p:=deg_to_rad(pitch_deg)
	var y:=deg_to_rad(yaw_deg)
	var off:=Vector3(sin(y)*cos(p), sin(p), cos(y)*cos(p))*dist
	cam.global_position=focus+off
	cam.look_at(focus, Vector3.UP)
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size=Vector2i(540,960)
	world=MAIN.instantiate()
	world.save_path=SAVE
	root.add_child(world)
	world.autosave_enabled=false
	await frames(5)
	world.load_checkpoint(SAVE)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.hud.toast.clear()
	await frames(10)
	await shot("cam-a-current")
	world.set_process(false)
	var hq:=Vector3(0,0,1.0)
	persp(hq, 22.0, 50.0, 38.0)
	await shot("cam-b-persp-follow")
	persp(Vector3(0,0,4), 44.0, 52.0, 38.0, 20.0)
	await shot("cam-c-persp-town")
	world.hud.visible=false
	world.mobile.visible=false if "visible" in world.mobile else true
	persp(Vector3(0,0,4), 40.0, 42.0, 38.0, 25.0)
	await shot("cam-d-persp-clean")
	quit(0)
