extends SceneTree
## Free play (owner, 2026-12-20): the game does not tell the player how to progress or hold things back.
## On by default: no goal row, no teaching steps, no how-to hints, every bottom tab and every blueprint
## from the start. Menu → Settings brings the guided start back. View and unlock only: the sim rules
## (costs, storage, reserves) are unchanged.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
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

func _run() -> void:
	root.size = Vector2i(540, 960)
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world._update_hud()
	var hud = world.hud
	check(world.free_play and world.display_profile.free_play, "a new game starts in free play")
	check(not hud.goal_row.visible, "no goal row at the start")
	check(not world.ui_teaching.active(world), "no teaching steps run")
	var tabs_ok := true
	for key in ["faction", "build", "routes", "valley", "facts"]:
		tabs_ok = tabs_ok and hud.tab_buttons.has(key) and hud.tab_buttons[key].visible
	check(tabs_ok, "every bottom tab is there from the start")
	var all_bp := true
	var locked := 0
	for b in world.sim.config["content"]["buildings"]["buildings"]:
		if bool(b.get("requires_blueprint", false)):
			locked += 1
			all_bp = all_bp and world.settlement.has_blueprint(str(b["id"]))
	check(locked > 0 and all_bp, "all %d blueprint buildings are available" % locked)
	world._refresh_gather_view()
	check(not world.interaction.contains("walk past trees") and not world.interaction.contains("Explore wood"), "no how-to hint at HQ (%s)" % world.interaction)
	check(hud.free_play_button.text == "Free play: on", "Settings shows the free play switch")

	# Switching it off brings the guided start back; blueprints already owned stay owned.
	world._toggle_free_play()
	world._update_hud()
	check(not world.free_play and hud.goal_row.visible, "free play off shows the goal row again")
	check(hud.free_play_button.text.begins_with("Free play: off"), "the switch says off")
	check(world.settlement.has_blueprint("smelter"), "blueprints stay owned after switching off")
	world._toggle_free_play()
	world._update_hud()
	check(world.free_play and not hud.goal_row.visible, "switching back on hides the goal row")

	# Costs still apply: free play unlocks, it does not hand out goods.
	var before: Dictionary = world.inventory.stock_snapshot()
	world._update_hud()
	check(world.inventory.stock_snapshot() == before, "free play adds no goods")

	# A save keeps the granted blueprints.
	var path := "user://free-play-test.dat"
	world.save_checkpoint(path)
	world.settlement.blueprints.clear()
	world.load_checkpoint(path)
	check(world.settlement.has_blueprint("smelter"), "a reload keeps every blueprint available")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	print("Free play: %d/%d" % [n - fail, n])
	world.queue_free()
	await process_frame
	quit(1 if fail > 0 else 0)
