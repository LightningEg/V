extends SceneTree
## Milestone B: hero stays central; overview map is optional; delegation works without the hero.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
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
	var cfg := Config.load_data()
	check(Config.validate_hero_and_camera(cfg).is_empty(), "hero and camera balance validate")
	var bad: Dictionary = cfg.duplicate(true)
	bad["hero"]["aura_interval_factor"] = 1.4
	check(not Config.validate_hero_and_camera(bad).is_empty(), "aura that slows workers is rejected")
	bad = cfg.duplicate(true)
	bad["camera"]["overview_min_size"] = 60
	check(not Config.validate_hero_and_camera(bad).is_empty(), "inconsistent overview sizes rejected")
	# Master 6.11 follow camera keys: present, in range, and optional for older balance files.
	check(float(cfg["camera"]["fov"]) == 38.0 and absf(float(cfg["camera"]["pitch"]) - 50.0) <= 5.0 and absf(float(cfg["camera"]["distance"]) - 13.0) <= 1.5, "balance carries the 6.11 follow camera (FOV 38, ~50 deg pitch, ~13 m)")
	for broken in [["pitch", 20], ["fov", 120], ["distance_min", 30], ["zoom_ease_seconds", -1], ["fov", "wide"]]:
		bad = cfg.duplicate(true)
		bad["camera"][broken[0]] = broken[1]
		check(not Config.validate_hero_and_camera(bad).is_empty(), "camera.%s = %s is rejected" % [broken[0], str(broken[1])])
	bad = cfg.duplicate(true)
	for key in ["fov", "pitch", "distance", "distance_min", "distance_max", "focus_ahead", "lead", "zoom_ease_seconds", "transition_seconds"]:
		bad["camera"].erase(key)
	check(Config.validate_hero_and_camera(bad).is_empty(), "a balance file without the follow camera keys still validates (rig derives them)")

	# --- Hero aura perk: workers near the hero finish work faster, far ones do not.
	var near := SimWorld.new()
	near.setup(cfg, 3)
	near.hero.teleport(near.workers[0].position)
	var far := SimWorld.new()
	far.setup(cfg, 3)
	far.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	for sim in [near, far]:
		sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "wood", "quantity": 1})
		sim.policy_active = false
	near.hero.direction = Vector3.ZERO
	var gathered_near := 0
	var gathered_far := 0
	for i in range(600):
		near.hero.teleport(near.workers[0].position if i < 40 else near.hero.position)
		near.step()
		far.step()
	for w in near.workers:
		gathered_near += w.produced
	for w in far.workers:
		gathered_far += w.produced
	var aura_world := SimWorld.new()
	aura_world.setup(cfg, 3)
	aura_world.hero.teleport(aura_world.workers[0].position)
	aura_world.tick_workers(0.1)
	var factor_near: float = aura_world.workers[0].work_factor
	aura_world.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	aura_world.tick_workers(0.1)
	check(is_equal_approx(factor_near, aura_world.workers[0].work_factor * float(cfg["hero"]["aura_interval_factor"])), "aura multiplies work interval by the configured factor only inside its radius")

	# --- CC0-derived animated models load (runtime GLTF, importer "keep") with shared materials.
	var look := new_world()
	check(look.player.get_node_or_null("Figure") is ActorModel and look.recruits[0].get_node_or_null("Figure") is ActorModel and look.walkers[0].get_node_or_null("Figure") is ActorModel, "hero, workers and enemies use the animated rig models")
	var figure: ActorModel = look.recruits[0].get_node("Figure")
	check(figure.player != null and figure.player.has_animation("walk") and figure.player.has_animation("carry_walk") and figure.player.has_animation("gather_chop"), "model carries the shared clip set")
	var shared_ok := false
	for mesh in figure.find_children("*", "MeshInstance3D", true, false):
		if (mesh as MeshInstance3D).get_surface_override_material(0) != null:
			shared_ok = shared_ok or (mesh as MeshInstance3D).get_surface_override_material(0).resource_name == "palette_character"
	check(shared_ok, "model surfaces use the shared palette material")
	look.faction_command("assign", 0, "wood", 1)
	for i in range(30):
		look._tick_workers(0.1)
		look.recruits[0]._process(0.1)
	check(figure.clip == "walk", "worker plays the walk clip while travelling (clip %s)" % figure.clip)
	look.queue_free()

	# --- Follow-cam is the default; overview is locked early, optional, and snaps back.
	var world := new_world()
	check(world.boot_ok and not world.overview.active, "follow-cam is the default at start")
	# Master 6.11: the follow view is a perspective camera, FOV 38, ~50 deg pitch, ~13 m out, yaw 0.
	var cam: Camera3D = world.camera
	world._update_camera()
	check(cam.projection == Camera3D.PROJECTION_PERSPECTIVE and is_equal_approx(cam.fov, float(cfg["camera"]["fov"])) and cam.keep_aspect == Camera3D.KEEP_WIDTH, "follow camera is perspective with the configured FOV (%s)" % str(cam.fov))
	var look_dir: Vector3 = -cam.global_transform.basis.z
	var pitch_deg := rad_to_deg(asin(-look_dir.y))
	check(absf(pitch_deg - float(cfg["camera"]["pitch"])) < 0.5 and absf(look_dir.x) < 0.001 and look_dir.z < 0.0, "follow camera pitches ~50 deg down with yaw 0, so screen-up is world -Z (pitch %.1f)" % pitch_deg)
	var hero_view: Vector3 = world.player.global_position
	var to_camera: Vector3 = cam.global_position - hero_view
	check(absf(to_camera.length() - float(cfg["camera"]["distance"])) < 1.5 and to_camera.z > 0.0 and to_camera.y > 0.0, "follow camera sits ~13 m from the hero, behind and above (%.2f m)" % to_camera.length())
	var hero_px: Vector2 = cam.unproject_position(hero_view)
	var view_rect: Rect2 = world.get_viewport().get_visible_rect()
	check(hero_px.y > view_rect.size.y * 0.5 and hero_px.y < view_rect.size.y * 0.72 and absf(hero_px.x - view_rect.size.x * 0.5) < 1.0, "the hero stands a little below screen centre (y %.0f of %.0f)" % [hero_px.y, view_rect.size.y])
	check(cam.far >= 120.0 and cam.near > 0.0 and cam.near <= 0.5, "camera clip planes cover the perspective view (near %.2f, far %.0f)" % [cam.near, cam.far])
	var picks_exact := true
	for ground in [hero_view * Vector3(1, 0, 1), hero_view * Vector3(1, 0, 1) + Vector3(3, 0, -5), hero_view * Vector3(1, 0, 1) + Vector3(-2.5, 0, 2)]:
		var back: Variant = world._ground_point(cam.unproject_position(ground))
		picks_exact = picks_exact and back != null and (back as Vector3).distance_to(ground) < 0.02
	check(picks_exact, "screen -> ground picking round-trips exactly through the perspective follow camera")
	# Wheel / pinch in follow mode changes the follow distance within its bounds, eased (not a cut).
	var rig = world.camera_rig
	var base_distance: float = rig.distance
	world.camera_zoom(1.12)
	check(rig.distance < base_distance and rig.distance >= float(cfg["camera"]["distance_min"]) and not world.overview.active, "zooming in moves the follow camera closer, clamped to distance_min")
	world._update_camera(0.05)
	check(rig.view_distance < base_distance and rig.view_distance > rig.distance, "the follow zoom eases over time instead of cutting")
	world._update_camera(1.0)
	check(absf(rig.view_distance - rig.distance) < 0.01, "the follow zoom settles within the 0.2 s ease")
	for i in range(30):
		world.camera_zoom(10.0)
	check(is_equal_approx(rig.distance, float(cfg["camera"]["distance_min"])) and not world.overview.active, "zooming in stops at distance_min")
	for i in range(30):
		if world.overview.active:
			break
		world.camera_zoom(1.0 / 1.12)
	check(world.overview.active and is_equal_approx(rig.distance, float(cfg["camera"]["distance_max"])), "zooming out past the farthest follow distance opens the overview map")
	world._update_camera(0.01)
	check(cam.projection == Camera3D.PROJECTION_PERSPECTIVE and rig.blend > 0.0 and rig.blend < 1.0, "the switch to the map eases (pitch and height blend before the projection flips)")
	world._update_camera(2.0)
	check(cam.projection == Camera3D.PROJECTION_ORTHOGONAL, "the blend ends on the orthographic map")
	for i in range(40):
		if not world.overview.active:
			break
		world.camera_zoom(1.12)
	check(not world.overview.active and is_equal_approx(rig.distance, float(cfg["camera"]["distance_max"])), "pinching in past the map's minimum returns to the hero at the farthest follow distance")
	world._update_camera()
	check(cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "back in the perspective follow view")
	rig.distance = float(cfg["camera"]["distance"])
	world._update_camera()
	# Walking leads the camera a little in the walking direction (smoothed, at most `lead` metres).
	world.sim.hero.velocity = Vector3(0, 0, -float(cfg["player"]["move_speed"]))
	world._update_camera(0.1)
	var lead_1: Vector3 = rig.lead
	world._update_camera(5.0)
	check(lead_1.z < 0.0 and rig.lead.z < lead_1.z and absf(rig.lead.length() - float(cfg["camera"]["lead"])) < 0.01, "the camera leads slightly in the walking direction, smoothed (%.2f m)" % rig.lead.length())
	world.sim.hero.velocity = Vector3.ZERO
	world._update_camera()
	check(rig.lead.length() < 0.001, "the lead returns to the hero at rest")
	# Owner decision (time is not a resource): the overview used to unlock after 5 minutes; it is available from the start.
	check(world.overview_unlocked() and world.set_overview(true) and world.overview.active, "the overview is available immediately and can be entered (no wait)")
	check(cam.projection == Camera3D.PROJECTION_ORTHOGONAL and is_equal_approx(cam.size, world.overview.size), "the overview is an orthographic map at the overview size")
	check(cam.global_transform.basis.z.dot(Vector3.UP) > 0.999 and cam.global_transform.basis.y.dot(Vector3.FORWARD) > 0.999, "the overview looks straight down with screen-up still world -Z")
	var map_exact := true
	for ground in [world.overview.focus, world.overview.focus + Vector3(9, 0, -7), world.overview.focus + Vector3(-6, 0, 11)]:
		var back: Variant = world._ground_point(cam.unproject_position(ground))
		map_exact = map_exact and back != null and (back as Vector3).distance_to(ground) < 0.02
	check(map_exact, "screen -> ground picking round-trips exactly on the overview map")
	var gated: Dictionary = cfg.duplicate(true)
	gated["camera"]["overview_unlock_seconds"] = 300
	check(not Config.validate(gated).is_empty(), "a time gate on the overview is rejected by validation")
	var focus: Vector3 = world.overview.focus
	world.overview.pan(Vector3(5, 0, -3))
	check(world.overview.focus.distance_to(focus + Vector3(5, 0, -3)) < 0.001, "overview pans freely")
	world.overview.zoom(1.0 / 1.5)
	check(world.overview.size > float(cfg["camera"]["overview_size"]) and world.overview.size <= float(cfg["camera"]["overview_max_size"]), "zooming out is clamped to the maximum size")
	world.overview.zoom(10.0)
	check(world.overview.size >= float(cfg["camera"]["overview_min_size"]), "zooming in is clamped to the minimum size")
	world.overview.zoom(10.0)
	check(not world.overview.active, "zooming in past the minimum snaps back to the hero")
	world.set_overview(true)
	world.player.touch_intent = Vector2(1, 0)
	world._physics_process(0.016)
	check(not world.overview.active, "moving the hero snaps back to the follow-cam")
	world.player.touch_intent = Vector2.ZERO
	world.set_overview(true)
	var path := "user://milestone-b-test.dat"
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	check(world.save_checkpoint(path), "checkpoint saved while in overview")
	var restored := new_world()
	check(restored.load_checkpoint(path) and not restored.overview.active, "follow-cam is the default after load")
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".recover.tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))

	# --- Touch dash button: shown while fighting, drives the same sim dash command.
	var fighter := new_world()
	fighter.place_hero(Vector3(10, 0.8, -10))
	fighter.mobile.refresh(false, true, false, false, false)
	check(not fighter.mobile.dash_button.visible, "dash button is hidden outside fights")
	check(fighter.begin_encounter(), "fight accepted for the dash fixture")
	fighter.mobile.refresh(false, true, true, false, false)
	check(fighter.mobile.dash_button.visible and fighter.mobile.dash_button.get_global_rect().size.y >= 48.0, "dash button appears during a fight with a 48 px touch target")
	var dash_origin: Vector3 = fighter.sim.hero.position
	fighter.mobile.dash_button.pressed.emit()
	check(fighter.sim.hero.dash_time > 0.0 and fighter.sim.hero.invulnerable(), "tapping Dash starts the invulnerable sim dash")
	fighter.sim.advance(0.2)
	check(fighter.sim.hero.position.distance_to(dash_origin) > 2.5, "the dash moves the hero about 3 m")
	fighter.mobile.dash_button.pressed.emit()
	check(fighter.sim.hero.dash_cooldown > 1.5, "a second tap during the cooldown does nothing")
	fighter.queue_free()

	# --- Selection card for workers, buildings and nodes (either camera).
	world.set_overview(false)
	var worker_pos: Vector3 = world.sim.workers[0].position
	var picked: Dictionary = world.select_at_point(worker_pos)
	check(picked.get("type") == "worker" and picked.get("id") == 0, "tapping a worker selects it")
	world.selection = picked
	world.faction_command("assign", 0, "wood", 1)
	var person_card: Dictionary = world._card_model()
	check(str(person_card["title"]) != "" and str(person_card["lines"][0]).contains("Gatherer"), "the person card shows the name and the job (M2-08; the cargo and route lines are gone)")
	check(world.select_at_point(Vector3(-11, 0, 2)).get("type") == "node", "tapping a resource node selects it")
	world.inventory.receive_worker("wood", 20)
	world.inventory.receive_worker("scrap", 20)
	world.settlement.place("depot", Vector2i(8, 10), false, [])
	var building_hit: Dictionary = world.select_at_point(Vector3(world.settlement.buildings[0]["rect"].get_center().x, 0, world.settlement.buildings[0]["rect"].get_center().y))
	world.selection = building_hit
	var storage_card: Dictionary = world._card_model()
	check(building_hit.get("type") == "building" and storage_card["bars"].size() == 1 and int(storage_card["bars"][0]["max"]) > 0, "the building card shows its storage bar (M2-07)")
	world.selection = {}
	check(world.select_at_point(Vector3(0, 0, 20)).is_empty(), "tapping empty ground clears the selection")

	# --- Fast-forward works wherever the hero is (not only at HQ), and stops for accepted combat.
	var away := new_world()
	away.faction_command("assign", 0, "wood", 1)
	away.faction_command("target", -1, "wood", 40)
	away.place_hero(Vector3(-12.7, 0.8, 2.0))
	check(not away.in_safe_zone(), "hero is away from HQ")
	away.cycle_observation_speed()
	check(away.autonomy.speed == 2, "speed can be raised away from HQ")
	away.autonomy.speed = 16
	var stock_before: int = away.inventory.stock_snapshot()["wood"]
	var hero_before: Vector3 = away.sim.hero.position
	for i in range(80):
		away._tick_autonomy(0.1)
	check(away.sim.clock.ticks >= 80 * 16 - 16 and away.inventory.stock_snapshot()["wood"] > stock_before, "16x fast-forward advances workers while the hero is away from HQ")
	check(away.sim.hero.position.distance_to(hero_before) < 0.5, "hero is not flung forward by fast-forward")

	# --- Opening handed over: zero hero input from the end of the opening to the first claim.
	var auto := new_world()
	auto.inventory.receive_worker("wood", 12)
	var d := auto.inventory.deposit()  # nothing carried; opening deposits are the hero's tutorial
	var goal: Dictionary = cfg["objectives"]["first_deposit"]
	auto.inventory.discard_surplus("wood", "stock", 0)
	# Tutorial fixture: the hero's personal deposits are the opening objective.
	auto.sim.inventory._deposited["wood"] = int(goal["wood"])
	auto.sim.inventory._deposited["scrap"] = int(goal["scrap"])
	auto.sim.hero.direction = Vector3.ZERO
	var ok_assign: bool = auto.sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "wood", "quantity": 1})["ok"]
	ok_assign = ok_assign and auto.sim.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "scrap", "quantity": 1})["ok"]
	auto.sim.apply({"cmd": "faction", "action": "target", "value": "wood", "quantity": 60})
	auto.sim.apply({"cmd": "faction", "action": "target", "value": "scrap", "quantity": 40})
	check(ok_assign and auto.sim.faction.first_assigned, "workers are assigned by command only")
	var depot_cost: Dictionary = auto.settlement.cost("depot")
	var placed := false
	var claimed := false
	var fed := false
	for i in range(30000):
		auto.sim.policy_active = false
		auto.sim.step()
		if not placed and int(auto.inventory.available("wood")) >= int(depot_cost["wood"]) and int(auto.inventory.available("scrap")) >= int(depot_cost["scrap"]):
			placed = bool(auto.sim.apply({"cmd": "strategy", "action": "place", "id": "depot", "cell": Vector2i(8, 10), "rotated": false})["ok"])
			if placed:
				# Construction is work: the third recruit (a Maker, who also hauls) builds the depot.
				auto.sim.apply({"cmd": "faction", "action": "assign", "id": 2, "value": "maker", "quantity": 1})
		if placed and not fed and auto.sim.site_ids().is_empty():
			# M1-01: the Maker does not gather; once the depot stands the third recruit fetches the food the claim needs.
			fed = true
			auto.sim.apply({"cmd": "faction", "action": "assign", "id": 2, "value": "food", "quantity": 1})
		if placed and not claimed:
			var result: Dictionary = auto.sim.apply({"cmd": "strategy", "action": "claim", "id": "", "cell": Vector2i(0, 1)})
			claimed = bool(result["ok"])
		if claimed:
			break
	check(placed and claimed and auto.settlement.owned.size() == 2, "opening end to first claim by commands only (depot built by a worker), zero hero input (%d sim-s)" % int(auto.sim.clock.seconds()))
	check(auto.sim.hero.position.distance_to(Vector3(0, 0.8, 4)) < 0.001, "hero never moved during the delegated run")
	for item in [world, restored, away, auto]:
		item.queue_free()
	await process_frame
	print("Milestone B: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
