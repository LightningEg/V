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
