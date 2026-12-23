extends SceneTree
## Messages, "store full", no room at home, Needs and the cards in plain words (2026-12-23).
## Real scene; desktop / headless. Written so that it also runs, and fails, on the version before.
const MAIN = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/core/session_save.gd")
const TownNeeds = preload("res://scripts/ui/town_needs.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
var n := 0
var fail := 0
var world

func check(ok: bool, text: String) -> void:
	n += 1
	if not ok:
		fail += 1
		print("FAIL: ", text)

func _initialize() -> void:
	call_deferred("_run")

func fresh() -> void:
	if world != null:
		world.queue_free()
		await process_frame
	world = MAIN.instantiate()
	world.save_path = "user://polish_words_test.save"
	world.start_land = 3
	world.autosave_enabled = false
	Save.clear(world.save_path)
	root.add_child(world)
	for i in 5:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	world.set_process(false)
	world.set_physics_process(false)
	world.hud.toast.clear()
	world.sim.drain_events()
	world.sim.raids.wait = 9999.0
	world.sim.raids.band_wait = 9999.0

func _run() -> void:
	root.size = Vector2i(540, 960)
	await fresh()
	_urgent()
	_held()
	_words()
	await fresh()
	_one_message()
	await fresh()
	_full()
	await fresh()
	_no_room()
	await fresh()
	await _grid()
	await fresh()
	_ammo()
	await fresh()
	_false_alarms()
	await fresh()
	await _hire()
	await fresh()
	await _cards()
	await fresh()
	await _every_screen()
	_big_town()
	Save.clear(world.save_path)
	print("Messages, needs and cards in plain words: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func shown() -> String:
	return world.hud.toast.line.text if not world.hud.toast.active.is_empty() else ""

func all_toasts() -> Array:
	var out: Array = [] if world.hud.toast.active.is_empty() else [world.hud.toast.active]
	return out + world.hud.toast.queued

func tell(event: Dictionary) -> void:
	world.sim.emit_event(event)
	world._apply_sim_events()

func put(kind: String) -> int:
	var town = world.sim.settlement
	if bool(town.spec(kind).get("requires_blueprint", false)):
		town.blueprints[kind] = true
	for x in range(8, 24):
		for y in range(0, 16):
			var c := Vector2i(x, y)
			if town.preview(kind, c, false, [])["ok"]:
				var cost: Dictionary = town.cost(kind)
				for good in cost:
					world.sim.inventory._take(good, 1000)
					world.sim.inventory.receive_worker(good, int(cost[good]) + int(world.sim.inventory.reserves.get(good, 0)), "hq")
				if town.place(kind, c, false, []):
					world.sim.sync_stations()
					return town.buildings.size() - 1
	return -1

func band(at: Vector3):
	var u = world.sim.raids._make(world.sim.raids.ID_BASE + 100 + world.sim.raids.units.size(), "walker", at)
	u.band = true
	u.left = 60.0
	return u

## Danger and results go first and pile up into one line.
func _urgent() -> void:
	for i in 3:
		world.hud.toast.push("small talk %d" % i)
	tell({"type": "band_came", "sides": {"east": 2, "north": 1}})
	check(shown().contains("2 from the east"), "a group on its way is shown at once, not after the small talk (%s)" % shown())
	for event in [{"type": "guard_died", "name": "Ada"}, {"type": "person_died", "id": 0, "name": "Bo", "position": Vector3.ZERO}, {"type": "hero_retreat"}]:
		tell(event)
	check(all_toasts().filter(func(t): return t.get("urgent", false)).size() == 4, "who died and a knocked out hero are results as well")
	world.hud.toast.clear()
	for i in 3:
		tell({"type": "building_fell", "kind": "shelter", "anchor": Vector2i(10, 10), "rect": Rect2(0, 0, 2, 4)})
	check(all_toasts().size() == 1 and shown().contains("3 buildings destroyed"), "three buildings that fall are one line (%s)" % shown())
	tell({"type": "raid_over", "won": true, "paid": false, "lost": 3, "coins": 12, "boss": "", "goods": {}})
	check(all_toasts().size() == 1 and shown().contains("+12 coins") and shown().contains("3 buildings lost"), "the end of an attack is one line (%s)" % shown())
	world.hud.toast.clear()

## Found and new things wait while a fight is on, the dawn card too; a late dawn card is dropped.
func _held() -> void:
	var u = band(Vector3(20, 0, 0))
	tell({"type": "neighbor_found", "id": str(world.sim.neighbors.order[0])})
	check(shown() == "" , "\"Found ...\" waits for the end of a fight (%s)" % shown())
	var card := {"kind": "dawn", "line": "Yesterday: +2 people", "details": [], "day": 3}
	if world.get("news") == null:
		check(false, "news can wait")
		world.hud.toast.clear()
		world.sim.raids.units.clear()
		return
	world.news.show_dawn(card)
	check(not world.hud.dawn_card.visible, "the dawn card waits as well")
	world.news.tick(5.0)
	world.sim.raids.units.erase(u)
	world.news.tick(0.1)
	check(world.hud.dawn_card.visible and shown().contains("Found"), "both come once it is quiet")
	world.hud.dawn_card.hide()
	world.hud.toast.clear()
	u = band(Vector3(20, 0, 0))
	world.news.show_dawn(card)
	world.news.tick(20.0)
	for i in 6:
		world.news.tell("line %d" % i)
	world.sim.raids.units.erase(u)
	world.news.tick(0.1)
	check(not world.hud.dawn_card.visible, "a dawn card that would come late is not shown")
	check(shown().contains("line 3") and world.news.held.size() == 2, "of a long fight's news only the last three are told (%s)" % shown())
	world.news.clear()
	world.hud.toast.clear()

func _words() -> void:
	world.hud.toast.push("1 newcomer|%d newcomers", "*", "a", 1)
	check(shown().contains("1 newcomer") and not shown().contains("|") and not shown().contains("newcomers"), "one newcomer is one newcomer (%s)" % shown())
	world.hud.toast.push("1 newcomer|%d newcomers", "*", "a", 1)
	check(shown().contains("2 newcomers"), "two are two (%s)" % shown())
	world.hud.toast.clear()

## A building placed: one message, the one with Undo. Finished, stored: the world shows it.
func _one_message() -> void:
	var sim = world.sim
	for good in ["wood", "scrap"]:
		sim.inventory.receive_worker(good, 20)
	check(world.begin_build_mode("depot") and world.confirm_build_mode(), "fixture: a Depot is placed")
	world._update_hud()
	check(all_toasts().size() == 1 and shown().contains("Depot placed") and world.hud.toast.action_button.text == "Undo", "one message for one building (%s)" % str(all_toasts().map(func(t): return t["text"])))
	world.hud.toast.clear()
	var id: String = sim.site_ids()[0]
	sim.finish_site(id)
	world._apply_sim_events()
	world._update_hud()
	check(all_toasts().is_empty(), "no message for a finished building: the world shows it (%s)" % shown())
	world.place_hero(Vector3(0, 0.8, 4))
	sim.inventory.accept_cargo({"wood": 3})
	var stored: bool = world.deposit()
	world._apply_sim_events()
	world._update_hud()
	check(stored and all_toasts().is_empty(), "nor for stored goods (%s)" % shown())
	check(world.save_checkpoint(world.save_path), "and the town saves")

func _full() -> void:
	var sim = world.sim
	var inv = sim.inventory
	var i := put("depot")
	check(i >= 0, "fixture: a Depot stands")
	world._sync_buildings()
	world.place_hero(Vector3(0, 0.8, 4))
	inv.accept_cargo({"wood": 5})
	world._update_hud()
	check(world.mobile.deposit_button.visible and world.mobile.deposit_button.text == "Store", "with room the button says Store")
	inv.receive_worker("scrap", 9999, "hq")
	check(inv.holder_free("hq") == 0 and inv.free_storage() > 0, "fixture: the HQ is full, the Depot is not")
	world._refresh_gather_view()
	world._update_hud()
	check(world.interaction.contains("HQ full") and world.interaction.contains("Depot") and world.interaction.contains(" m"), "a full store names the next one (%s)" % world.interaction)
	check(world.mobile.deposit_button.text == "Full", "the button says Full")
	world._update_dropoff_arrow()
	check(world._dropoff_arrow != null and world._dropoff_arrow.visible, "the arrow points to it")
	check(not world.deposit() and all_toasts().is_empty(), "a tap stores nothing and says nothing more")
	world.place_hero(Vector3(6, 0.8, 9))
	world._update_dropoff_arrow()
	check(world._dropoff_arrow != null and world._dropoff_arrow.visible, "after the tap the arrow leads on with a bag that is not full")
	world.place_hero(sim.settlement.buildings[i]["access"])
	world._update_hud()
	world._update_dropoff_arrow()
	check(world.mobile.deposit_button.text == "Store" and not world._dropoff_arrow.visible and world.deposit() and inv.cargo_total() == 0, "there the goods go in and the arrow is gone")
	for id in inv.holder_ids():
		inv.receive_worker("scrap", 9999, id)
	inv.accept_cargo({"wood": 5})
	world.place_hero(Vector3(0, 0.8, 4))
	world._refresh_gather_view()
	world._update_hud()
	check(world.mobile.return_button.visible and world.mobile.return_button.text.contains("Depot"), "with no room anywhere there is a button for a Depot")
	if world.mobile.return_button.visible:
		world.mobile.return_button.pressed.emit()
	check(world.build_mode.active and world.build_mode.kind == "depot", "it opens placing one")
	if world.build_mode.active:
		world.cancel_build_mode()

func _no_room() -> void:
	var sim = world.sim
	var town = sim.settlement
	for section in town.owned:
		for x in 8:
			for y in 8:
				town.occupied[section * 8 + Vector2i(x, y)] = true
	check(not world.begin_build_mode("trading_post") and not world.build_mode.active, "no ghost where nothing fits")
	check(str(world.selection.get("type", "")) == "no_room" and world.selection_card.visible, "a card says so instead")
	var model: Dictionary = world._card_model()
	var price: Dictionary = town.cost("claim")
	check(str(model.get("title", "")) == "No room here" and model.get("chips", []).size() == price.size(), "with the price of land in pictures (%s)" % str(model.get("chips", [])))
	if world.selection.get("type", "") != "no_room":
		return
	sim.clock.ticks += 10000
	world.toggle_pause()
	world._card_action("land")
	check(world.world_map.map_open(world) and str(world.selection.get("type", "")) == "section", "Claim land opens the Map with a land picked, paused too")
	var s: Vector2i = world.selection.get("id", Vector2i(-9, -9))
	check(town.adjacent(s) and not town.nest_sections.has(s), "one that can be claimed (%s)" % s)
	for good in price:
		sim.inventory._take(good, 1000)
		sim.inventory.receive_worker(good, int(price[good]) + int(sim.inventory.reserves.get(good, 0)))
	sim.neighbors.coins = 500
	world._card_action("claim")
	check(town.owned.has(s), "and the card's own button claims it (%s)" % world.notice)
	world.world_map.toggle(world)
	world.toggle_pause()
	check(world.begin_build_mode("trading_post") and town.section_of(world.build_mode.anchor) == s, "then the building has room there")
	if world.build_mode.active:
		world.cancel_build_mode()

## Green is where the building really fits, and finding that out never holds a frame up.
func _grid() -> void:
	var sim = world.sim
	var town = sim.settlement
	for s in [Vector2i(1, 0), Vector2i(2, 1), Vector2i(0, 1), Vector2i(1, 2), Vector2i(0, 0), Vector2i(2, 2)]:
		town.owned[s] = true
	town.revision += 1
	for good in ["wood", "scrap"]:
		sim.inventory.receive_worker(good, 20)
	check(world.begin_build_mode("sawmill"), "fixture: placing a Sawmill")
	if world.get("fit_grid") == null:
		check(false, "the grid knows where the building fits")
		return
	var grid = world.fit_grid
	var opening := Time.get_ticks_usec()
	grid.start(sim, world.build_grid.multimesh, "sawmill", false, world.build_mode.anchor)
	opening = Time.get_ticks_usec() - opening
	var worst := 0
	var frames := 0
	while not grid.finished and frames < 3000:
		var at := Time.get_ticks_usec()
		grid.advance(world.build_mode.anchor)
		worst = maxi(worst, Time.get_ticks_usec() - at)
		frames += 1
	print("grid: %d cells, first look %.1f ms, then %d frames, worst %.1f ms" % [grid._slot.size(), opening / 1000.0, frames, worst / 1000.0])
	check(grid.finished and opening < 60000 and worst < 30000, "it is ready soon and in small steps")
	var wrong := 0
	var covered := {}
	for c in grid._slot:
		var seen: Dictionary = town.preview("sawmill", c, false)
		if bool(seen["ok"]) != grid.fits.has(c):
			wrong += 1
		if seen["ok"]:
			for under in seen["cells"]:
				covered[under] = true
	check(wrong == 0, "every spot agrees with the placement rules (%d wrong)" % wrong)
	var colours := 0
	for c in grid._slot:
		if grid._painted.has(c) != covered.has(c):
			colours += 1
	check(colours == 0, "and every green cell is one it would stand on (%d wrong)" % colours)
	check(grid._slot.keys().all(func(c): return grid.green(c) == covered.has(c)), "green cells are the cells of those spots")
	# A tap on a green cell always finds a spot.
	var missed := 0
	for c in covered:
		if not grid.fits.has(grid.spot_near(c, c)):
			missed += 1
	check(missed == 0, "a tap on green always gives a good spot (%d missed)" % missed)
	town.revision += 1
	grid.advance(world.build_mode.anchor)
	check(not grid.finished or grid.fits.is_empty(), "a changed town is looked at again")
	world.rotate_build_ghost()
	check(world.build_mode.active, "turning keeps placing")
	world.cancel_build_mode()

func row_of(key: String) -> Dictionary:
	for row in TownNeeds.collect(world.sim):
		if str(row["key"]) == key:
			return row
	return {}

func _ammo() -> void:
	var sim = world.sim
	check(put("guard_tower") >= 0 and put("fire_tower") >= 0, "fixture: a Guard tower and a Fire tower")
	world._sync_buildings()
	sim.strategy.ammo_locker = 40
	sim.inventory.receive_worker("fuel", 5)
	check(row_of("ammo").is_empty() and row_of("tower_fuel").is_empty(), "towers with ammo and fuel need nothing")
	sim.strategy.magazine = 0
	sim.strategy.reserve = 0
	sim.strategy.ammo_locker = 0
	sim.inventory._take("fuel", 1000)
	sim.combat.charge.clear()
	check(str(row_of("ammo").get("text", "")).contains("no ammo"), "a tower without ammo is a need (%s)" % str(row_of("ammo")))
	check(str(row_of("tower_fuel").get("text", "")).contains("no fuel"), "a Fire tower without fuel too")
	sim.clock.ticks += 30
	world._update_hud()
	var marks: Array = world.building_root.find_children("DryMark", "Sprite3D", true, false).filter(func(m): return m.visible)
	check(marks.size() == 2, "both carry an empty mark (%d)" % marks.size())
	if world.get("tower_marks") != null:
		sim.neighbors.coins = 100
		world.set_management(true, "facts")
		world.facts_panel.focus_needs()
		world._update_hud()
		var b: Button = world.facts_panel.needs_box.find_child("BuyAmmo", true, false)
		check(b != null and not b.disabled, "the need has a button that buys ammo")
		if b != null:
			b.pressed.emit()
		check(sim.strategy.ammo_total() == 15 and sim.neighbors.coins < 100, "it does (%d ammo, %d coins)" % [sim.strategy.ammo_total(), sim.neighbors.coins])
		world.set_management(false)
		sim.clock.ticks += 10
		world._update_hud()
		marks = world.building_root.find_children("DryMark", "Sprite3D", true, false).filter(func(m): return m.visible)
		check(marks.size() == 1, "and its mark goes (%d)" % marks.size())
	check(world.save_checkpoint(world.save_path), "a town with towers saves")
	check(sim.apply({"cmd": "strategy", "action": "demolish", "cell": sim.settlement.buildings[0]["anchor"]})["ok"], "fixture: the tower is taken down")
	world._sync_buildings()
	sim.clock.ticks += 10
	world._update_hud()

func _false_alarms() -> void:
	var sim = world.sim
	check(put("sawmill") >= 0, "fixture: a Sawmill")
	var st = sim.stations[sim.station_ids()[0]]
	st.state = "no_operator"
	sim.inventory._take("planks", 1000)
	var lit := func(): return TownNeeds.collect(sim).any(func(r): return str(r["key"]).begins_with("station:"))
	check(lit.call(), "a Sawmill nobody works at, with no planks at all, is a need")
	sim.apply({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": 4})
	sim.inventory.receive_worker("planks", 4)
	check(not lit.call(), "with as many planks as the town keeps it is none")
	st.state = "waiting_input"
	check(not lit.call(), "nor when it waits for wood it does not need")

func _hire() -> void:
	var sim = world.sim
	band(Vector3(20, 0, 0))
	tell({"type": "band_beaten", "coins": 2, "position": Vector3.ZERO})
	check(all_toasts().is_empty(), "nothing while one of the group is left")
	sim.raids.units.clear()
	tell({"type": "band_beaten", "coins": 2, "position": Vector3.ZERO})
	world.news.tick(0.1)
	check(world.hud.toast.action_button.text == "Hire" and shown().contains("Guards"), "the first group beaten alone: a line with a Hire button (%s)" % shown())
	world.hud.toast.action_button.pressed.emit()
	check(world.management_open and world.hud.management_tab == "gear", "it opens the Guards page")
	world.set_management(false)
	world.hud.toast.clear()
	check(world.save_checkpoint(world.save_path) and world.load_checkpoint(world.save_path), "the game saves and loads")
	if world.paused_game:
		world.toggle_pause()
	tell({"type": "band_beaten", "coins": 2, "position": Vector3.ZERO})
	world.news.tick(0.1)
	check(world.hud.toast.action_button.text != "Hire" or not world.hud.toast.action_button.visible, "once in a run, after a load too")

func _cards() -> void:
	var sim = world.sim
	for good in ["wood", "scrap"]:
		sim.inventory.receive_worker(good, 20)
	for w in sim.workers:
		w.health_status = "injured"
	check(world.begin_build_mode("depot") and world.confirm_build_mode(), "fixture: a building site")
	var id: String = sim.site_ids()[0]
	world.selection = {"type": "site", "id": id}
	world._refresh_selection()
	var words := func() -> String:
		var out := ""
		for l in world.selection_card.find_children("*", "Label", true, false):
			out += l.text + " | "
		return out
	check(not words.call().contains("waiting for materials") and not words.call().contains("Builders here"), "a site's card has no percent table (%s)" % words.call())
	check(words.call().contains("0/10") and words.call().contains("Wood"), "it shows its goods as pictures with 0/10")
	for i in 40:
		sim.step()
	world._refresh_selection()
	check(words.call().contains("Nobody is free") and not words.call().contains("Maker"), "stuck, one line says why (%s)" % words.call())
	world.toggle_pause()
	check(world.sim.site_removal_preview(id)["undo"], "fixture: nothing was brought yet")
	world._card_action("site_remove")
	check(sim.site_ids().is_empty(), "Undo takes it away, paused too")
	world.toggle_pause()
	var i := put("sawmill")
	world._sync_buildings()
	var model: Dictionary = CardData.building(world, i, false)
	check(model["steppers"].filter(func(s): return bool(s.get("more", false))).size() == 1, "a machine's More has one Keep row")
	check(model["bars"].is_empty() and not str(model["more_lines"]).contains("Level 2 "), "no In and Out bars, and \"Level 2: ...\" (%s)" % str(model["more_lines"]))
	i = put("trading_post")
	check(str(CardData.building(world, i, false)["more_lines"]).contains("villages (up from"), "a Trading post reaches villages, not routes")

## The review of every screen of the merged round (2026-12-23).
func _every_screen() -> void:
	var sim = world.sim
	# Needs: the number is the one of the Build page.
	sim.inventory.receive_worker("wood", maxi(0, ceili(sim.inventory.storage_capacity * 0.95) - sim.inventory.stock_total()))
	var room := str(int(sim.settlement.level_spec("warehouse", 1)["capacity"]))
	var soon := TownNeeds.collect(sim).filter(func(r): return r["key"] == "storage_soon")
	check(soon.size() == 1 and str(soon[0]["fix"]).contains(room), "a Warehouse adds the room it has, %s (%s)" % [room, str(soon)])
	# A Maker on the way is not nobody.
	var i := put("sawmill")
	world._sync_buildings()
	var st = sim.stations[sim.station_ids()[0]]
	st.state = "no_operator"
	var why := func() -> String: return str(CardData.building(world, i, false)["lines"])
	check(why.call().contains("Nobody works here"), "without a Maker the card says so (%s)" % why.call())
	var w = sim.workers[0]
	w.job = {"type": "operate", "station": st.id}
	w.state = "to_station"
	check(why.call().contains("%s is on the way" % w.person_name) and not why.call().contains("Nobody"), "with one walking there it names them (%s)" % why.call())
	check(not TownNeeds.collect(sim).any(func(r): return str(r["key"]).begins_with("station:sawmill")), "and Needs does not report a stop")
	w.state = "path blocked"
	check(why.call().contains("Nobody works here"), "one who cannot get there does not count (%s)" % why.call())
	w.state = "to_station"
	# The price of a level: what is short is seen before the tap.
	for good in sim.inventory.KINDS:
		sim.inventory._take(good, 1000)
	var chips: Array = CardData.building(world, i, false)["chips"]
	check(not chips.is_empty() and chips.all(func(c): return str(c["text"]).begins_with("0/") and c.get("short", false)), "an upgrade price nobody can pay shows 0/6 (%s)" % str(chips))
	w.workplace = st.id
	check(str(CardData.person(world, 0, false)["more_lines"]).contains("Pinned to the Sawmill"), "a pin names the building, not its cell (%s)" % str(CardData.person(world, 0, false)["more_lines"]))
	check(str(CardData.person(world, 0, false)["badge"]) == "Survivor", "one person is a Survivor, not Survivors")
	# Help and Settings.
	check(world.open_guide(), "fixture: Help opens")
	await process_frame
	var said := ""
	for l in world.guide.find_children("*", "Label", true, false):
		if l.is_visible_in_tree():
			said += l.text + "\n"
	for old in ["NEXT", "OPTIONAL", "Field guide", "Refill up to", "mandatory"]:
		check(not said.contains(old), "Help in free play has no \"%s\"" % old)
	world.close_guide()
	world.set_free_play(false)
	world.open_guide()
	await process_frame
	check(world.guide.progress.is_visible_in_tree() and world.guide.next_action.is_visible_in_tree(), "the guided start keeps its steps")
	world.close_guide()
	world.set_free_play(true)
	check(world.hud.dawn_button.text.begins_with("Morning report") and world.hud.sound_button.text.begins_with("Sound: "), "Settings name a thing and its state (%s, %s)" % [world.hud.dawn_button.text, world.hud.sound_button.text])
	# Sizes, at the largest text.
	world.hud.text_command.emit()
	world.hud.text_command.emit()
	world.set_management(true, "build")
	for k in 6:
		await process_frame
	for b in world.strategy_panel.category_buttons.values():
		check(b.get_minimum_size().x <= b.size.x and b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + b.get_theme_stylebox("normal").get_minimum_size().x <= b.size.x, "the Build tab %s is not cut at %d%%" % [b.text, roundi(world.text_scale() * 100)])
	world.set_management(true, "faction")
	world._update_hud()
	for k in 3:
		await process_frame
	var row: Dictionary = world.faction_panel.job_rows["gatherer"]
	check(row["minus"].size.x >= 60.0 and row["plus"].size.x >= 60.0, "- and + on People are easy to hit (%d)" % int(row["plus"].size.x))
	check(world.faction_panel.hire_hint.text != "" and not world.faction_panel.hire_hint.text.contains("To hire"), "the line does not repeat the button (%s)" % world.faction_panel.hire_hint.text)
	check(world.hud.strip.tiles[0].size.x >= 52.0, "so are the tiles of the strip")
	world.set_management(false)
	world.hud.dawn_card.show_card({"line": "Yesterday: +14 people · 112 fuel made · 110 metal made", "details": []})
	for k in 3:
		await process_frame
	var morning: Label = world.hud.dawn_card.line
	check(not morning.clip_text and morning.get_line_count() <= morning.get_visible_line_count(), "the morning line is whole (%d of %d lines, %s)" % [world.hud.dawn_card.line.get_visible_line_count(), world.hud.dawn_card.line.get_line_count(), str(world.hud.dawn_card.line.size)])
	# A danger message never lies on an open page.
	world.hud.toast.clear()
	world.hud.dawn_card.dismiss()
	world.hud._open_page("attack")
	tell({"type": "raid_started", "side": "east", "count": 3, "points": 5, "position": Vector3.ZERO})
	for k in 6:
		world.hud.position_tabs()
		await process_frame
	var page: Rect2 = world.hud.menu.get_global_rect()
	var note: Rect2 = world.hud.toast.get_global_rect()
	check(world.hud.toast.visible and not page.intersects(note) and note.end.y < 700.0, "a warning stands below the open attack page (%s, page %s)" % [str(note), str(page)])
	world.hud.close_menu()
	for k in 3:
		world.hud.position_tabs()
		await process_frame
	check(world.hud.toast.get_global_rect().position.y < note.position.y, "and goes back up when it closes")
	check(not world._housing_text().contains("population cap") and not world._housing_text().contains("tier"), "the homes are listed in plain words")
	# The line over the stick stays beside the hero (he stands in the middle), with large letters as well.
	world.hud.side_buttons = true
	world.hud.interaction_line.text = "HQ full · no room anywhere"
	world.hud.interaction_line.show()
	world.hud.interaction_pill.show()
	for k in 4:
		world.hud.position_tabs()
		await process_frame
	var pill: Rect2 = world.hud.interaction_pill.get_global_rect()
	check(pill.end.x <= 240.0 and world.hud.interaction_line.get_line_count() == 2 and pill.size.y > 50.0, "\"HQ full\" is two lines beside the hero at 130%% (%s)" % str(pill))

## The icons over the machines and the Needs list read a big town once a second or two: what the town uses a day is
## then worked out once for each good, not again for every machine (25 ms and 11 ms with 46 machines).
class Counting extends "res://scripts/sim/sim_job_board.gd":
	var uses := {}
	var needs := {}
	func _static_use_per_day(good: String) -> float:
		uses[good] = int(uses.get(good, 0)) + 1
		return super(good)
	func station_need(station, saving: Dictionary = {}, demand: Variant = null, counts: Dictionary = {}) -> Array:
		needs[_product_of(station)] = int(needs.get(_product_of(station), 0)) + 1
		return super(station, saving, demand, counts)

func _big_town() -> void:
	var sim = world.sim
	sim.inventory.set_holder_capacity("hq", 5000)
	for i in 16:
		var section := Vector2i(1 + i % 4, 1 + i / 4)
		if sim.settlement.adjacent(section) and not sim.settlement.nest_sections.has(section):
			sim.settlement.owned[section] = true
	for good in ["wood", "scrap", "food", "planks", "metal", "fuel", "tools"]:
		sim.inventory.receive_worker(good, 400, "hq")
	for i in 20:
		var kind: String = ["sawmill", "kiln", "well", "workshop"][i % 4]
		sim.settlement.grant_blueprint(kind)
		sim.settlement.place(kind, sim.settlement.nearest_valid_cell(kind, Vector3(3, 0, 8), sim.actor_points()), false, sim.actor_points())
	sim.sync_stations()
	world._rebuild_buildings()
	for good in sim.inventory.stock_snapshot(): # nobody has made enough of anything, so nothing is settled by that
		sim.inventory._take(good, maxi(0, sim.inventory.stock_of(good) - (2 if good in ["planks", "fuel", "tools", "water"] else 30)))
	for sid in sim.stations:
		sim.stations[sid].state = "no_operator"
	var board := Counting.new()
	board.configure(sim, world.config)
	sim.job_board = board
	world._made_enough_at = -1
	world._refresh_station_icons()
	var most: int = board.uses.values().max() if not board.uses.is_empty() else 0
	check(sim.stations.size() >= 16 and most == 1, "the icons of %d machines work out the use of a good once (%d times)" % [sim.stations.size(), most])
	check(world.building_root.get_node_or_null(sim.station_ids()[0]).get_node("StateIcon").visible, "and they still show")
	board.needs.clear()
	var rows: Array = TownNeeds.collect(sim)
	most = board.needs.values().max() if not board.needs.is_empty() else 0
	check(most == 1, "Needs asks once for all machines that make the same (%d times)" % most)
	var wells: int = sim.stations.values().filter(func(s): return s.kind == "well").size()
	check(wells > 1 and rows.any(func(r): return str(r["text"]).begins_with("%d × Well" % wells)), "and still counts every one of them (%d Wells)" % wells)
