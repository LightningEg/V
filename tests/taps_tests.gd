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
	await _amounts()
	await _held()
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

## Owner, 2026-12-25: "I have like 5 metal in my inventory, but it would show me something else".
func _amounts() -> void:
	var ledger = world.sim.inventory
	var strip = world.hud.goods
	ledger.reserves = {"wood": 10}
	check(ledger.reserve_for_site("amounts-test", {"metal": 7}), "fixture: 7 metal promised to a site")
	world._hud_goods()
	for good in ["metal", "wood", "planks"]:
		check(strip.shown(good)[0] == ledger.available(good), "the strip shows the %s a price can use (%s)" % [good, strip.shown(good)])
	check(strip._cells["metal"]["kept"].visible and strip._cells["metal"]["kept"].text == "+%d" % (ledger.stock_of("metal") - ledger.available("metal")) and not strip._cells["planks"]["kept"].visible, "what is kept stands beside it")
	world.hud.open_inventory("stock", "metal")
	world._refresh_inventory()
	check(world.hud.item_label("metal").text == str(ledger.available("metal")) and world.hud.inventory_detail.text.contains("7 kept for building sites"), "the stock page says the same number and where the rest is (%s)" % world.hud.inventory_detail.text)
	ledger.accept_cargo({"metal": 3})
	world._refresh_inventory()
	check(world.hud.inventory_detail.text.contains("3 in your backpack"), "what the backpack holds is said at once (%s)" % world.hud.inventory_detail.text)
	world.hud.close_menu()
	var words: String = world.settlement.short_words({"metal": ledger.available("metal") + 1, "planks": 1})
	check(words.begins_with("Short: metal") and words.contains("7 kept for building sites") and not words.contains("planks"), "a refusal names what is short and why (%s)" % words)
	ledger.release_site("amounts-test")

## Owner, 2026-12-25: "I have to press upgrade like multiple times for it to work even though the resources are there".
func _held() -> void:
	var sim = world.sim
	var ledger = sim.inventory
	for good in ledger.KINDS:
		ledger.receive_worker(good, 200, "hq")
	sim.neighbors.coins = 5000
	# A skill: the stock changes between finger down and finger up.
	var skill := ""
	for id in sim.skills._defs:
		if skill == "" and sim.skills.problem(id) == "" and not sim.skills.finished(id):
			skill = id
	check(skill != "", "fixture: a skill to learn")
	world.set_management(true, "skills")
	world.skills_panel.open_perk(skill)
	world._update_hud()
	await create_timer(0.8).timeout # the sheet slides in
	var act: Button = world.skills_panel.card.find_child("Act", true, false)
	var at := middle(act)
	var had: int = sim.skills.level(skill)
	press(at, true)
	ledger.receive_worker(str(sim.skills.cost_of(skill).keys()[0]), 1, "hq")
	world._update_hud()
	await frames(3)
	check(is_instance_valid(act) and act.is_inside_tree(), "the button under the finger stays")
	press(at, false)
	await frames(2)
	check(sim.skills.level(skill) == had + 1, "a skill is learned with one tap while the stock changes (%s)" % skill)
	world.set_management(false)
	await create_timer(0.8).timeout
	# A building: its card changes meanwhile.
	var cell: Vector2i = world.settlement.nearest_valid_cell("depot", Vector3(-6, 0, 6))
	world.settlement.grant_blueprint("depot")
	check(world.settlement.place("depot", cell, false), "fixture: a Depot (%s)" % world.settlement.last_result)
	sim.sync_stations()
	world._sync_buildings()
	var index: int = world.settlement.building_at(cell)
	var holder: String = world.settlement.holder_id("depot", world.settlement.buildings[index]["anchor"])
	for way in ["finger", "second finger"]:
		world.selection = {"type": "building", "id": index}
		world._refresh_selection()
		await frames(4)
		var up := _upgrade_button()
		check(up != null, "the card has Upgrade")
		if up == null:
			return
		at = middle(up)
		var sites: int = world.settlement.sites.size()
		if way == "finger":
			press(at, true)
		else:
			world.mobile.joystick.finger = 0
			check(world.mobile.touch_action(1, at, true), "the card takes a second finger while the first walks")
		ledger.receive_worker("food", 1, holder)
		world._refresh_selection()
		await frames(2)
		if way == "finger":
			press(at, false)
		else:
			world.mobile.touch_action(1, at, false)
			world.mobile.joystick.cancel()
		await frames(2)
		check(world.settlement.sites.size() == sites + 1, "one tap starts the upgrade while the card changes (%s)" % way)
		if world.settlement.sites.size() > sites:
			world._run_command({"cmd": "strategy", "action": "cancel_site", "cell": cell})
	check(not world.mobile.TouchScroll.touched and world.mobile.TouchScroll.second == null, "nothing is held any more")
	# No goods: it waits in line and says for what (owner, 2026-12-26); pressed again it says that it waits.
	for good in ledger.KINDS:
		ledger.transact({good: ledger.available(good)}, {})
	world.selection = {"type": "building", "id": index}
	for i in 2:
		world.hud.toast.active = {}
		world._card_action("upgrade")
		check(str(world.hud.toast.active.get("text", "")).begins_with(["Upgrade in line. Needs ", "The upgrade is waiting already."][i]), "press %d without goods is answered (%s)" % [i + 1, world.hud.toast.active.get("text", "")])

func _upgrade_button() -> Button:
	for b in world.selection_card.card.find_children("*", "Button", true, false):
		if b.text.begins_with("Upgrade"):
			return b
	return null
