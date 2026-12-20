extends SceneTree
## Look capture (2026-12-20, logs/17 §9): the follow camera at the start, the HQ at each level (L1 camp, L2 post,
## L3 lookout and mast) at day and dusk, and each village style up close. Not a gate suite. Run (needs xvfb):
##   LIBGL_ALWAYS_SOFTWARE=1 xvfb-run -a -s "-screen 0 1280x1280x24" "$GODOT" --path . --audio-driver Dummy \
##     --rendering-method gl_compatibility --script res://tests/audit/look_levels.gd -- --no-autosave [--out=DIR]
const MAIN=preload("res://scenes/main.tscn")
var OUT:=ProjectSettings.globalize_path("res://screenshots/look/")
var world
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			OUT=a.substr(6).trim_suffix("/")+"/"
	call_deferred("_run")
func frames(n: int) -> void:
	for i in range(n):
		await process_frame
	await RenderingServer.frame_post_draw
func shot(label: String) -> void:
	await frames(4)
	root.get_texture().get_image().save_png(OUT+label+".png")
	print("SHOT ",label)
func persp(focus: Vector3, dist: float, pitch_deg: float, yaw_deg: float=0.0) -> void:
	var cam: Camera3D=world.camera
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.fov=38.0
	var p:=deg_to_rad(pitch_deg)
	var y:=deg_to_rad(yaw_deg)
	cam.global_position=focus+Vector3(sin(y)*cos(p), sin(p), cos(y)*cos(p))*dist
	cam.look_at(focus, Vector3.UP)
func set_tier(tier: String) -> void:
	world.sim.housing.settlement_tier=tier
	world._update_hud()
func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	root.size=Vector2i(540,960)
	world=MAIN.instantiate()
	root.add_child(world)
	world.autosave_enabled=false
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await frames(8)
	world.hud.toast.clear()
	await shot("01-follow-start")
	# HQ levels, clean view (no UI), the same pose each time.
	world.set_process(false)
	world.hud.visible=false
	world.mobile.visible=false
	for t in [["survivors","02-hq-l1"],["settlers","03-hq-l2"],["engineers","04-hq-l3"]]:
		set_tier(t[0])
		world.hud.visible=false
		persp(Vector3(0,1.2,-1.5), 15.0, 32.0, 25.0)
		await shot(t[1])
	# Dusk: the L3 windows and the beacon glow.
	var TownLook=load("res://scripts/view/look/town_look.gd")
	TownLook.set_night(1.0)
	var sun:=world.get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_energy=0.25
	persp(Vector3(0,1.2,-1.5), 15.0, 32.0, 25.0)
	await shot("05-hq-l3-dusk")
	TownLook.set_night(0.0)
	if sun:
		sun.light_energy=1.35
	# Villages: reveal each section and frame it.
	var sim=world.sim
	for id in sim.neighbors.order:
		if not sim.neighbors.places.has(id):
			continue
		sim.settlement.revealed[sim.neighbors.places[id]["section"]]=true
	world._refresh_fog()
	world._refresh_neighbor_views()
	var n:=6
	for id in sim.neighbors.order:
		if not sim.neighbors.places.has(id):
			continue
		var r: Rect2=sim.neighbors.footprint(sim.neighbors.data, sim.neighbors.places[id]["section"])
		var c:=Vector3(r.get_center().x,0.8,r.get_center().y+0.8)
		persp(c, 17.0, 36.0, 20.0)
		await shot("%02d-village-%s" % [n,id])
		n+=1
	quit(0)
