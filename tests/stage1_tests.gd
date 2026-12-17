extends SceneTree
## Stage 1 "The town runs itself" (logs/14_AUDIT_AND_GAMEPLAN.md §5). Starts with the owner-reported
## defect: the move joystick read every touch in the bottom-left zone before the building card's
## buttons, so Upgrade could not be pressed.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Placement = preload("res://scripts/sim/sim_placement.gd")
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
	await _joystick_and_card(world)
	await _jobs_default_and_balance(world)
	print("Stage 1 town runs itself: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func _joystick_and_card(world: World) -> void:
	world.sim.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks"]:
		world.sim.inventory.receive_worker(good, 40)
	var cell: Vector2i = Placement.starting_spot(world.sim, "sawmill", false, []).get("cell", Vector2i(-1, -1))
	check(cell.x >= 0 and world.settlement.place("sawmill", cell, false, []), "a sawmill stands for the card check (%s)" % world.settlement.last_result)
	world.sim.sync_stations()
	world._rebuild_buildings()
	world.selection = {"type": "building", "id": world.settlement.building_at(cell)}
	world._refresh_selection()
	world._update_hud()
	for i in 3:
		await process_frame
	check(world.selection_card.visible, "the building card is open")
	# The lowest enabled button on the card that sits inside the joystick's thumb zone.
	var vh: float = root.get_visible_rect().size.y
	var vw: float = root.get_visible_rect().size.x
	var target: Button = null
	for b in world.selection_card.find_children("*", "Button", true, false):
		var button := b as Button
		if not button.is_visible_in_tree() or button.disabled:
			continue
		var c := button.get_global_rect().get_center()
		if c.y > vh * 0.55 and c.x < vw * 0.53 and (target == null or c.y > target.get_global_rect().get_center().y):
			target = button
	check(target != null, "a card button lies in the thumb zone at 540×960 (%s)" % (target.text if target else "none"))
	if target == null:
		return
	var point := target.get_global_rect().get_center()
	var caption := target.text  # the card rebuilds after an action, freeing the button
	check(world.mobile.joystick.enabled and not world.mobile.joystick.begin_drag(7, point), "the joystick refuses a touch that lands on the card")
	world.mobile.joystick.cancel()
	var pressed := [false]
	target.pressed.connect(func(): pressed[0] = true)
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = point
		ev.global_position = point
		root.push_input(ev)
		await process_frame
	check(pressed[0] and world.mobile.joystick.finger == -1, "a click on \"%s\" presses the card button, not the joystick" % caption)
	# Elsewhere in the thumb zone the joystick still takes the touch.
	var free_point := Vector2(84.0, vh - 160.0)
	check(not world.mobile.joystick.over_ui(free_point) and world.mobile.joystick.begin_drag(8, free_point), "an empty spot in the thumb zone still moves the hero")
	world.mobile.joystick.cancel()
	world.selection = {}
	world._refresh_selection()

## Stage 1 (owner, 2026-12-17): Automatic jobs are OFF for new games; "Balance for me" is the first,
## always-visible, primary control on the People sheet; the Automatic jobs switch is an Advanced
## option inside More.
func _jobs_default_and_balance(world: World) -> void:
	check(not bool(world.config["jobs"]["auto_staff_new_games"]), "config jobs.auto_staff_new_games is false")
	check(not world.sim.autostaff.enabled, "a freshly bootstrapped world has automatic jobs off")
	world.set_management(true)
	world.hud.management_tab = "faction"
	world._update_hud()
	for i in 2:
		await process_frame
	var people = world.faction_panel
	var first: Button = null
	for b in people.content.find_children("*", "Button", true, false):
		first = b as Button
		break
	check(first == people.balance_button and first.text == "Balance for me", "Balance for me is the first control on the People sheet (%s)" % (first.text if first else "none"))
	check(people.balance_button.is_visible_in_tree() and not people.balance_button.disabled, "Balance for me is visible and enabled")
	check(people.balance_button.custom_minimum_size.y >= 48.0 and people.balance_button.size.y >= 48.0, "Balance for me is at least 48 px tall (%.0f)" % people.balance_button.size.y)
	var skin = people.balance_button.get_theme_stylebox("normal")
	check(skin is StyleBoxFlat and (skin as StyleBoxFlat).bg_color == Color("#d6b04a"), "Balance for me has the primary (accent) style")
	check(people.more_box.is_ancestor_of(people.auto_jobs_button) and not people.auto_jobs_button.is_visible_in_tree(), "the Automatic jobs switch lives inside More (hidden until More opens)")
	people.more_toggle.pressed.emit()
	await process_frame
	check(people.auto_jobs_button.is_visible_in_tree() and people.auto_jobs_button.text.contains("OFF"), "opening More shows the switch, reading OFF (%s)" % people.auto_jobs_button.text)
	people.auto_jobs_button.pressed.emit()
	world._update_hud()
	check(world.sim.autostaff.enabled and people.auto_jobs_button.text.contains("ON"), "the switch inside More still turns automatic jobs on (%s)" % people.auto_jobs_button.text)
	check(people.balance_button.is_visible_in_tree(), "Balance for me stays visible while jobs are automatic")
	# Balance while automatic jobs are on runs one balance and leaves automatic jobs on.
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "unassigned"})
	world.sim.autostaff.set_enabled(true)
	world._update_hud()
	people.balance_button.pressed.emit()
	world._update_hud()
	check(world.sim.autostaff.enabled and world.sim.job_counts()["unassigned"] == 0, "Balance for me while automatic: one balance, automatic jobs stay on")
	people.auto_jobs_button.pressed.emit()
	world._update_hud()
	check(not world.sim.autostaff.enabled and people.auto_jobs_button.text.contains("OFF"), "the switch turns automatic jobs off again")
	people.balance_button.pressed.emit()
	world._update_hud()
	check(not world.sim.autostaff.enabled, "Balance for me while manual leaves automatic jobs off")
	people.more_toggle.pressed.emit()
	world.set_management(false)
	world._update_hud()
