extends SceneTree
## Look & animation wiring: clips follow sim state, feet stay planted, crowds desync,
## world colours stay on the asset palette, roofs follow the brief's category code, labels stay visible.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const Pal = preload("res://scripts/view/outpost_palette.gd")
var n := 0
var fail := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)
func new_world() -> World:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	return world

func _run() -> void:
	var world := new_world()
	var r0: ActorModel = world.recruits[0].get_node("Figure")
	var r1: ActorModel = world.recruits[1].get_node("Figure")

	# --- locomotion keeps feet planted: playback speed = ground speed / clip's natural speed
	var s := r0.scale_factor
	var slow: Array = r0.locomotion(0.8 * s, false)
	var fast: Array = r0.locomotion(3.0 * s, false)
	var laden: Array = r0.locomotion(3.0 * s, true)
	check(slow[0] == "walk" and is_equal_approx(slow[1], 0.8 / ActorModel.WALK_SPEED), "slow movement walks at matched speed (%s %.2f)" % slow)
	check(fast[0] == "run" and is_equal_approx(fast[1], 3.0 / ActorModel.RUN_SPEED), "fast movement runs at matched speed (%s %.2f)" % fast)
	check(laden[0] == ("carry_run" if r0.player.has_animation("carry_run") else "run"), "fast carriers use the carry run when the rig has it (%s)" % laden[0])
	check(r0.locomotion(0.0, true)[0] == "carry_walk" and r0.locomotion(0.0, false)[1] == 1.0, "standing still keeps normal playback")
	check(r0.locomotion(50.0, false)[1] <= 1.6, "playback speed is clamped")

	# --- clips follow sim state
	var rec = world.recruits[0]
	for state_name in ["operating", "building", "gathering"]:
		rec.sim.state = state_name
		rec.sim.cargo = 0
		rec._shown = rec.sim.position
		r0._last_point = rec._shown
		rec._process(0.1)
		var want: String = {"operating": "operate", "building": "build", "gathering": ("gather_chop" if rec.role == "wood" else "gather_pick")}[state_name]
		check(r0.clip == want, "worker in state %s plays %s (got %s)" % [state_name, want, r0.clip])
	rec.sim.state = "idle"
	rec._process(0.1)
	check(r0.clip == "idle", "idle worker 0 plays idle")
	var rec1 = world.recruits[1]
	rec1.sim.state = "idle"
	rec1._process(0.1)
	check(r1.clip == "idle_2", "every third worker uses the look-around idle variant (got %s)" % r1.clip)

	# --- crowds desync: two figures entering the same idle start at different phases
	var a: ActorModel = world.recruits[0].get_node("Figure")
	var b: ActorModel = world.recruits[2].get_node("Figure")
	a.clip = ""; b.clip = ""
	a.play("idle"); b.play("idle")
	check(absf(a.player.current_animation_position - b.player.current_animation_position) > 0.01, "idle phases differ between figures")

	# --- infected flinch when struck
	var walker = world.walkers[0]
	var wf: ActorModel = walker.get_node("Figure")
	walker.sim.flash = 0.2
	walker._pose_figure()
	check(wf.clip == "hit", "struck infected plays the hit flinch (got %s)" % wf.clip)

	# --- world colours stay on the asset palette (palette.json is the art pipeline's source of truth)
	var json := JSON.new()
	check(json.parse(FileAccess.get_file_as_string("res://assets/materials/palette.json")) == OK, "palette.json parses")
	var colors: Dictionary = json.data["colors"]
	var mismatched := []
	var keys: Array = Pal.BASE.keys() + ["olive_dk", "sage_dk2", "concrete_light_dk", "storage_bluegrey_lt", "wood_light_dk"]
	for key in keys:
		if not colors.has(key):
			mismatched.append(key)
			continue
		var want := Color(colors[key]["hex"])
		var got := Pal.color(key)
		if maxf(absf(want.r - got.r), maxf(absf(want.g - got.g), absf(want.b - got.b))) > 1.5 / 255.0:
			mismatched.append(key)
	check(mismatched.is_empty(), "code palette matches palette.json (mismatch: %s)" % str(mismatched))
	var g := Pal.snap(Color("#617861"))
	check(g.g > g.r and g.g > g.b, "snapping keeps greens green (%s)" % g.to_html(false))
	var overlay: Node3D = world._box(world, "LookTestOverlay", Vector3.ONE, Vector3(0, -5, 0), Color(0.9, 0.3, 0.2, 0.4))
	var overlay_mat := (overlay.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	check(overlay_mat.albedo_color == Color(0.9, 0.3, 0.2, 0.4), "translucent feedback colours are not snapped")
	var opaque: Node3D = world._box(world, "LookTestOpaque", Vector3.ONE, Vector3(0, -5, 0), Color("#445b4f"))
	check(((opaque.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color == Pal.snap(Color("#445b4f")), "opaque world colours are snapped to the palette")
	check(Pal.snap(Color("#9a9d98")).s < 0.13, "greys snap to greys")

	# --- roofs follow ASSET_BRIEF §2.2 by building role
	check(world._roof_color("sawmill") == Pal.color("rust") and world._roof_color("depot") == Pal.color("storage_bluegrey") and world._roof_color("house") == Pal.color("housing_red") and world._roof_color("guard_post") == Pal.color("military_olive"), "roof colours follow building roles")

	# --- billboard labels are never hidden behind geometry
	var hidden := 0
	for label in world.find_children("*", "Label3D", true, false):
		var l := label as Label3D
		if l.billboard == BaseMaterial3D.BILLBOARD_ENABLED and not l.no_depth_test:
			hidden += 1
	check(hidden == 0, "billboard labels draw over geometry (%d without no_depth_test)" % hidden)

	world.queue_free()
	await process_frame
	print("Look and animation wiring: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
