extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const Save=preload("res://scripts/core/session_save.gd")
const Look=preload("res://scripts/view/look/look_pass.gd")
var apply_look:=true
func _initialize() -> void:
	apply_look=not OS.get_cmdline_user_args().has("--before")
	call_deferred("_run")
func shot(name: String) -> void:
	for i in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/look2-"+("after-" if apply_look else "before-")+name+".png")
func _run() -> void:
	Save.clear("user://look-probe.dat")
	var world=MAIN.instantiate()
	world.save_path="user://look-probe.dat"
	root.add_child(world)
	world.autosave_enabled=false
	world.close_guide()
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	root.size=Vector2i(540,960)
	world.set_management(false)
	world._update_hud()
	await shot("hq")
	world.place_hero(Vector3(-9.65,0.8,3.2)); world._update_camera(); world._update_hud()
	await shot("forest")
	world.place_hero(Vector3(10,0.8,-10)); world._update_camera(); world._update_hud()
	await shot("nest")
	quit(0)
