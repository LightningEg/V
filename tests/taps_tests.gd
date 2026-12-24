extends SceneTree
## Owner, 2026-12-23: "the 9s point when i am building distracts me and i cannot even pick blocks because of it,
## sometimes the moving thing snaps out of position", "trying to click something and i move instead".
## Fingers go through the real screen (push_input), as on a phone.
const MAIN := preload("res://scenes/main.tscn")
const World := preload("res://scripts/world/bootstrap_world.gd")
const PATH := "user://taps_test.save"
var checks := 0
var fails := 0
var world: World

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL: ", what)

func press(at: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = at
	ev.global_position = at
	root.push_input(ev)

func slide(from: Vector2, to: Vector2, steps: int = 6) -> void:
	for i in steps:
		var ev := InputEventMouseMotion.new()
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		ev.position = from.lerp(to, float(i + 1) / steps)
		ev.global_position = ev.position
		ev.relative = (to - from) / steps
		root.push_input(ev)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func on_screen(cell: Vector2i) -> Vector2:
	return world.camera.unproject_position(world.settlement.cell_center(cell))

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(540, 960)
	world = MAIN.instantiate() as World
	world.save_path = PATH
	world.start_land = 5
	root.add_child(world)
	world.autosave_enabled = false
	await frames(3)
	world.close_guide()
	world.set_free_play(true)
	world.sim.inventory.set_holder_capacity("hq", 5000)
	for good in ["wood", "scrap", "planks", "metal"]:
		world.sim.inventory.receive_worker(good, 100, "hq")
	world.sim.clock.ticks = maxi(world.sim.clock.ticks, 40000)
	await frames(5)
	await _stick()
	await _closing()
	await _build()
	await _sides()
	print("Taps and squares: %d/%d" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)

func _stick() -> void:
	var stick = world.mobile.joystick
	var pad: Rect2 = stick.pad()
	check(pad.position.x >= stick.HALF * 0.5 and pad.end.x < stick.size.x * 0.5, "there is room left of the stick's square, and it stays in the left half (%s)" % pad)
	check(stick.enabled and pad.position.x >= 0.0 and pad.end.y <= stick.size.y - stick.bottom_inset + 1.0, "the square lies on the screen, above the bottom bar (%s)" % pad)
	var still := true
	for at in [pad.end + Vector2(12, -30), Vector2(pad.get_center().x, pad.position.y - 12), Vector2(250, 640)]:
		press(at, true)
		slide(at, at + Vector2(8, 0), 2)
		still = still and stick.finger == -1 and world.player.touch_intent == Vector2.ZERO
		press(at, false)
	check(still, "a tap beside the square never walks")
	var from: Vector2 = pad.get_center() + Vector2(20, 10)
	press(from, true)
	check(stick.finger != -1 and stick.origin == pad.get_center(), "in the square it does, and the stick stays where it is")
	slide(from, from + Vector2(200, 0))
	check(world.player.touch_intent.x > 0.9, "the thumb may slide out of it")
	press(from + Vector2(200, 0), false)
	check(world.player.touch_intent == Vector2.ZERO and stick.finger == -1, "let go: he stands")

func tap(at: Vector2) -> void:
	press(at, true)
	press(at, false)

func middle(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func big_enough(b: Control) -> bool:
	return b.is_visible_in_tree() and minf(b.size.x, b.size.y) >= 48.0 and Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(b.get_global_rect())

## Owner, 2026-12-24: "when I click on a land or a popup it is hard to make it go away", "if I open the map I need to
## press x on top left which is also hard".
func _closing() -> void:
	var hud = world.hud
	var card = world.selection_card
	world.world_map.toggle(world)
	world._update_camera()
	await frames(4)
	check(big_enough(hud.map_back) and hud.map_back.get_global_rect().position.y > root.get_visible_rect().size.y * 0.6, "the Map has a big way back in the lower part of the screen, under the thumb (%s)" % hud.map_back.get_global_rect())
	var lands: Array = []
	for s in world.world_map.Valley.all_sections():
		var spot: Vector3 = world.world_map.Valley.section_center(s) + Vector3(5, 0, 5)
		var at: Vector2 = world.camera.unproject_position(spot)
		if at.x > 20.0 and at.x < 520.0 and at.y > 150.0 and at.y < 330.0 and str(world.world_map.map_pick(world, spot).get("type", "")) == "section":
			lands.append(at)
	check(lands.size() >= 2, "lands to tap (%d)" % lands.size())
	tap(lands[0])
	await frames(3)
	check(card.visible and world.selection["type"] == "section" and big_enough(card.close), "a tap on a land opens its card, with a big red button to close it")
	check(not card.get_global_rect().intersects(hud.map_back.get_global_rect()), "the card leaves the way back free")
	tap(lands[1])
	await frames(2)
	check(not card.visible and world.selection.is_empty() and world.world_map.map_open(world), "a tap beside the card puts it away, the Map stays")
	tap(lands[1])
	await frames(3)
	check(card.visible, "the next tap opens the next land")
	tap(middle(card.close))
	await frames(2)
	check(not card.visible and world.world_map.map_open(world), "the red button closes the card")
	tap(middle(hud.map_back))
	await frames(4)
	check(not world.world_map.map_open(world) and not hud.map_back.visible, "Back to town closes the Map")
	# In the village: the button, the back key, and walking off.
	world._update_camera()
	world.selection = {"type": "building", "id": 0}
	if world.settlement.buildings.is_empty():
		world.selection = {"type": "goal"}
	for way in 2:
		var picked: Dictionary = world.selection.duplicate()
		world._refresh_selection()
		await frames(3)
		check(big_enough(card.close), "every card has the button (%s)" % picked["type"])
		if way == 0:
			tap(middle(card.close))
		else:
			world._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await frames(2)
		check(not card.visible and not world.paused_game, "the card is gone, the game goes on")
		world.selection = picked
	world.selection = {"type": "section", "id": Vector2i(1, 1)}
	world._refresh_selection()
	var stood: Vector3 = world.sim.hero.position
	world.sim.hero.position = stood + Vector3(world.CARD_REACH + 1.0, 0, 0)
	world._leave_card()
	check(card.visible, "being moved does not close a card")
	world.player.touch_intent = Vector2.RIGHT
	world._leave_card()
	check(not card.visible and world.selection.is_empty(), "walking off closes it")
	world.player.touch_intent = Vector2.ZERO
	world.sim.hero.position = stood
	# A sheet: a tap on the world above it closes it, and so does its red button. The menu too.
	world.set_management(true, "build")
	await frames(20)
	check(world.management_open and hud.goods.visible, "a sheet is open and the goods of the town stay in sight")
	tap(Vector2(300, 200))
	await frames(2)
	check(not world.management_open, "a tap above the sheet closes it")
	for key in ["map", "gear", "storage"]:
		hud.toggle_menu()
		await frames(2)
		check(big_enough(hud.menu_buttons[key]), "the menu has a picture button for %s" % key)
		tap(middle(hud.menu_buttons[key]))
		await frames(3)
		check({"map": world.world_map.map_open(world), "gear": world.management_open and hud.management_tab == "gear", "storage": hud.inventory_open()}[key], "it opens %s" % key)
		if key == "map":
			world.world_map.toggle(world)
		elif key == "gear":
			world.set_management(false)
		else:
			hud.close_menu()
		await frames(3)

func _build() -> void:
	world.selection = {"type": "section", "id": Vector2i(1, 0)}
	world._refresh_selection()
	check(world.begin_build_mode("sawmill"), "build mode opens")
	await frames(3)
	check(not world.selection_card.visible, "an open card does not stay over the squares")
	check(world.overview.active, "from above")
	var start: Vector2i = world.build_mode.anchor
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 5000 and not (world._placement.finished and world.fit_grid.finished):
		await process_frame
	await frames(20)
	check(world._placement.finished and world.build_mode.anchor == start, "the outline does not jump to another place by itself")
	check(world.build_mode.trip_row.visible and world.build_mode.trip.text.ends_with("s walk"), "the walking time is a line in the bar (%s)" % world.build_mode.trip.text)
	var loose: Array = world.build_mode.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not world.build_mode.panel.is_ancestor_of(b))
	check(loose.is_empty(), "no button lies on the squares")
	# Every green place in the free room can be picked, and the ground stays still meanwhile.
	var room: Rect2 = world._free_room().grow(-24.0)
	var looked: Vector3 = world.overview.focus
	var tried := 0
	var hit := 0
	for cell in world.fit_grid._cover.keys():
		var at := on_screen(cell)
		if not world.fit_grid.green(cell) or not room.has_point(at) or tried >= 40:
			continue
		tried += 1
		press(at, true)
		slide(at, at + Vector2(9, -9), 2) # no finger is quite still
		press(at + Vector2(9, -9), false)
		if world.settlement.footprint("sawmill", world.build_mode.anchor, world.build_mode.rotated).has(cell):
			hit += 1
	check(tried >= 8 and hit == tried, "a trembling tap picks the square under it (%d of %d)" % [hit, tried])
	check(world.overview.focus == looked, "and the ground does not move")
	# Drag the outline by its corner: whole squares, from where it was.
	var held: Vector2i = world.build_mode.anchor
	var step := on_screen(held + Vector2i(1, 0)) - on_screen(held)
	var grip := on_screen(held) + Vector2(-step.x, -step.x) * 0.2
	var far := grip + Vector2(step.x, step.x) * 2.0
	press(grip, true)
	slide(grip, far, 12)
	press(far, false)
	check(world.build_mode.anchor == held + Vector2i(2, 2) and world.overview.focus == looked, "two squares of drag are two squares (%s to %s)" % [held, world.build_mode.anchor])
	# Drag the ground beside it: the view moves, the outline stays on its square.
	held = world.build_mode.anchor
	var away := on_screen(held) + Vector2(-step.x * 4.0, 0)
	if away.x < 30.0:
		away = on_screen(held) + Vector2(step.x * 5.0, 0)
	press(away, true)
	slide(away, away + Vector2(0, 90), 8)
	press(away + Vector2(0, 90), false)
	check(world.build_mode.anchor == held and world.overview.focus.distance_to(looked) > 1.0, "a drag on the ground moves the view only")
	world.cancel_build_mode()

func _sides() -> void:
	check(world.sides.begin(), "walls by side open")
	await frames(3)
	var looked: Vector3 = world.overview.focus
	var size: float = world.overview.size
	var first: String = world.sides.side
	for one in world.sides._list:
		if one["id"] != first:
			var e: Array = world.sides._ends(one)
			var at: Vector2 = world.camera.unproject_position(Vector3((e[0].x + e[1].x) * 0.5, 0, (e[0].y + e[1].y) * 0.5))
			if world._free_room().grow(-24.0).has_point(at):
				press(at, true)
				press(at, false)
				check(world.sides.side == one["id"] and world.overview.focus == looked and world.overview.size == size, "a side that is on the screen is picked without moving the view (%s)" % one["id"])
	world.cancel_build_mode()
