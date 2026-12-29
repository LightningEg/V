extends SceneTree
## Owner, 2026-12-22: "when I open the build tab, I have no idea what things does ... what's needed from me".
## Build cards say what a building is for, what goes in, what comes out, how fast and what it costs; the Needs
## list names what is stuck and one way out; a tapped good explains itself; a full bag points to a drop-off.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const GearPanel := preload("res://scripts/ui/gear_panel.gd")
const Info = preload("res://scripts/ui/building_info.gd")
const Needs = preload("res://scripts/ui/town_needs.gd")
const FactsPanel = preload("res://scripts/ui/facts_panel.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const Content = preload("res://scripts/core/content.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
var n := 0
var fail := 0
var world: World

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
	world = MAIN.instantiate() as World
	world.autosave_enabled = false
	world.save_path = "user://friendly-ui-test.dat"
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	_info()
	_arms()
	await _build_cards()
	await _needs()
	_good()
	_full_bag()
	_placing()
	_people()
	await _look_up()
	_order_store()
	world.queue_free()
	await process_frame
	print("Friendly UI: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func put(kind: String, section := Vector2i(1, 1)) -> int:
	var sim = world.sim
	for y in range(preload("res://scripts/core/valley.gd").first_cell(section).y, preload("res://scripts/core/valley.gd").first_cell(section).y + 9):
		for x in range(section.x * 8, section.x * 8 + 8):
			if sim.settlement.preview(kind, Vector2i(x, y), false)["ok"]:
				for good in sim.settlement.cost(kind):
					sim.inventory.receive_worker(good, int(sim.settlement.cost(kind)[good]))
				if sim.settlement.place(kind, Vector2i(x, y), false):
					sim.sync_stations()
					sim.housing.refresh()
					return sim.settlement.buildings.size() - 1
	return -1

func _info() -> void:
	var content: Dictionary = world.config["content"]
	var told := true
	var paced := true
	for b in content["buildings"]["buildings"]:
		var kind := str(b["id"])
		told = told and Info.about(content, kind).length() > 10
		var recipe := Info.recipe(content, kind)
		if recipe.is_empty():
			continue
		var made := 0
		for good in recipe["outputs"]:
			made += int(recipe["outputs"][good])
		paced = paced and absf(Info.per_minute(recipe) * float(recipe["work_seconds"]) / 60.0 - made) < 0.001 and Info.rate_line(content, kind) != ""
	check(told, "every building says what it is for")
	check(paced, "the rate on a card is the recipe's own output and work time")
	check(Info.gives_line(content, "warehouse") == "Holds 140 goods" and Info.gives_line(content, "shelter").begins_with("2 beds"), "stores and homes say what they give")
	var gains := true
	for kind in ["depot", "warehouse", "drop_point", "sawmill", "house", "camp", "trading_post"]:
		for at in range(2, Info.spec(content, kind)["levels"].size() + 1):
			gains = gains and Info.gain_line(content, kind, at) not in ["", "works better"]
	check(gains, "every level of the common buildings says what it adds")

## Weapons and towers: every picture the data names exists, and a tower says how far, whom and what a shot takes.
func _arms() -> void:
	var content: Dictionary = world.config["content"]
	var weapons: Dictionary = content["combat"]["weapons"]
	var drawn := true
	for kind in weapons:
		drawn = drawn and (ResourceLoader.exists("res://assets/ui/icons/color/%s.svg" % str(weapons[kind]["icon"])) or ResourceLoader.exists("res://assets/ui/icons/ui/%s.svg" % str(weapons[kind]["icon"]))) and GearPanel.HITS.has(str(weapons[kind]["look"]))
	for look in GearPanel.HITS:
		drawn = drawn and (ResourceLoader.exists("res://assets/ui/icons/color/%s.svg" % GearPanel.HITS[look][0]) or ResourceLoader.exists("res://assets/ui/icons/ui/%s.svg" % GearPanel.HITS[look][0]))
	check(drawn, "every weapon has a picture and says whom it hits")
	var takes := {"guard_tower": "1 ammo a shot", "cannon_tower": "3 ammo a shot", "fire_tower": "fuel"}
	var told := true
	for kind in takes:
		var facts: Array = Info.tower_facts(content, kind)
		told = told and facts.size() == 4 and str(facts[-1]["text"]).contains(takes[kind])
	check(told and Info.tower_facts(content, "wall").is_empty(), "every tower says what it uses, a wall says nothing of the kind")

func _build_cards() -> void:
	world.set_management(true, "build")
	world._update_hud()
	await process_frame
	var panel = world.strategy_panel
	var content: Dictionary = world.config["content"]
	var said := true
	var named := true
	var thumbs := true
	for kind in panel.card_parts:
		if not world.settlement.spec(kind).is_empty():
			var parts: Dictionary = panel.card_parts[kind]
			said = said and parts["about"].text == Info.about(content, kind) and not parts["about"].text.is_empty() and parts["look"] != null and (parts["gives"].text != "" or parts["recipe"].get_child_count() > 0)
			named = named and parts["title"].text.to_lower().begins_with(Info.name_of(content, kind).to_lower())
			thumbs = thumbs and ResourceLoader.exists("res://assets/ui/thumbs/%s.png" % kind)
	check(panel.card_parts.has("warehouse") and panel.card_parts.has("drop_point"), "Warehouse and Drop point can be built")
	check(said, "every Build card says what the building does and what you get")
	check(named, "cards use the building's own name")
	check(thumbs, "every card has a picture")
	var words := ""
	for child in panel.card_parts["sawmill"]["recipe"].find_children("*", "Label", true, false):
		words += child.text + " "
	check(words.begins_with("3 wood → 2 planks · ") and words.ends_with(" a minute for each Maker · L3 "), "the Sawmill card shows what goes in and what comes out by name (%s)" % words)
	var sawmill: Dictionary = panel.card_parts["sawmill"]
	sawmill["look"].pressed.emit()
	var page := _words(world.guide.look)
	check(world.guide_open and page.contains("3 wood") and page.contains("2 planks") and page.contains("L2"), "its ? opens the page with the recipe and the levels")
	world.close_guide()
	check(not world.build_mode.active, "the ? does not start placing")
	panel._show_view("store")
	await process_frame
	await process_frame
	var inside := true
	for kind in ["warehouse", "drop_point", "depot"]:
		var parts: Dictionary = panel.card_parts[kind]
		var card: Control = parts["look"]
		while not (card is Button and card != parts["look"]):
			card = card.get_parent()
		inside = inside and card.get_global_rect().grow(1.0).encloses(parts["chips"].get_global_rect()) and card.get_global_rect().size.x <= 540.0
	check(inside, "a card is as tall as what it says and fits a 540 px screen")
	world.set_management(false)

func _needs() -> void:
	var sim = world.sim
	for i in range(sim.workers.size()):
		sim.workers[i].house_id = "x"
	check(Needs.collect(sim).is_empty(), "a town with nothing stuck needs nothing")
	for w in sim.workers:
		w.house_id = ""
	var rows: Array = Needs.collect(sim)
	check(rows.size() == 1 and rows[0]["key"] == "beds" and rows[0]["fix"] != "", "people without a bed are named with a way out")
	var mill := put("sawmill")
	sim.inventory._take("planks", 1000)
	check(mill >= 0, "fixture: a sawmill nobody works at, and no planks")
	rows = Needs.collect(sim)
	check(rows.any(func(r): return str(r["key"]).begins_with("station:sawmill") and r["text"].contains("Sawmill stopped")), "a stopped workplace is named")
	world.town_needs.clear()
	check(not world.town_needs.rows(sim).any(func(r): return str(r["key"]).begins_with("station:")), "a workplace that only just paused is not news yet")
	sim.clock.ticks += int(Needs.SETTLE_SECONDS / sim.clock.step_seconds) + 5
	check(world.town_needs.rows(sim).any(func(r): return str(r["key"]).begins_with("station:")), "one that stays stopped is")
	var free: int = sim.inventory.free_storage()
	sim.inventory.receive_worker("scrap", free)
	rows = Needs.collect(sim)
	check(rows[0]["key"] == "storage" and rows[0]["text"].contains("full"), "full storage comes first")
	var before := var_to_str([sim.inventory.stock_snapshot(), sim.inventory.available("wood"), sim.settlement.plans, sim.clock.ticks])
	Needs.collect(sim)
	check(before == var_to_str([sim.inventory.stock_snapshot(), sim.inventory.available("wood"), sim.settlement.plans, sim.clock.ticks]), "reading the needs changes nothing")
	sim.clock.ticks += 10
	world._update_hud()
	await process_frame
	await process_frame
	check(world.hud.needs_chip.visible and world.hud._needs_text.text == str(world.town_needs.rows(sim).size()), "the top bar counts what is stuck")
	check(not world.hud.goal_row.visible and world.hud.top_panel.size.y <= 60.0, "free play still has no goal row, and the top bar is one row (%d)" % int(world.hud.top_panel.size.y))
	world.hud.needs_requested.emit()
	await process_frame
	check(world.management_open and world.hud.management_tab == "facts" and world.facts_panel.mode == FactsPanel.NEEDS_MODE and world.facts_panel.needs_box.get_child_count() == world.town_needs.rows(sim).size() + 1, "tapping it opens Town → Needs with a row for each, and the town at a glance")
	(world.facts_panel.needs_box.get_child(0) as Button).pressed.emit()
	check(world.hud.management_tab == "build", "tapping the full-storage row opens Build on its stores")
	world.set_management(false)
	sim.inventory.discard_surplus("scrap", "stock", 60)

func _good() -> void:
	var text := "\n".join(PackedStringArray(Info.good_lines(world.sim, "planks", {"reserve": 3})))
	check(text.contains("in storage") and text.contains("Sawmill (you have 1)") and text.contains("Used for:") and text.contains("3 kept"), "a tapped good says how much, where from and what for")
	world.sim.inventory.receive_worker("fuel", 2)
	world.hud.open_inventory("stock", "fuel")
	check(world.hud.inventory_title.text.begins_with("Fuel") and world.hud.inventory_fact.text.contains("Kiln (not built yet)") and world.hud.inventory_build.visible, "and names the building you still need, with a button to build it")
	var tile: Button = world.hud.inventory_items["fuel"]
	check(tile.get_child(0).get_children().any(func(c): return c is Label and c.text == "Fuel") and tile.custom_minimum_size.y >= tile.get_child(0).get_combined_minimum_size().y, "a goods tile shows the name under the number and is tall enough for it")
	world.hud.close_menu()

func _full_bag() -> void:
	var sim = world.sim
	world.settlement.owned[Vector2i(2, 1)] = true
	var at := put("drop_point", Vector2i(2, 1))
	check(at >= 0, "fixture: a Drop point on the next section")
	var b: Dictionary = world.settlement.buildings[at]
	var drop: String = world.settlement.holder_id("drop_point", b["anchor"])
	var card: Dictionary = CardData.building(world, at, false)
	check(card["title"] == "Drop point" and str(card["about"]).contains("take goods") and card["bars"].is_empty(), "a Drop point's card says that goods are left and taken there")
	world.place_hero(sim.inventory.holder_position(drop) + Vector3(5, 0, 0))
	sim.inventory.accept_cargo({"wood": sim.inventory.cargo_capacity - sim.inventory.cargo_total()})
	var spot: Dictionary = world.nearest_dropoff()
	check(spot.get("id", "") == drop, "the nearest place that takes cargo is the Drop point")
	check(world._full_bag_line().contains("Drop point") and world._full_bag_line().ends_with(" m"), "a full bag names it and how far it is")
	world._update_dropoff_arrow()
	check(world._dropoff_arrow != null and world._dropoff_arrow.visible, "and an arrow on the ground points there")
	world.place_hero(sim.inventory.holder_position(drop))
	world._update_dropoff_arrow()
	check(not world._dropoff_arrow.visible, "the arrow goes once you are there")
	var wood: int = sim.inventory.stock_of("wood")
	check(world.deposit() and sim.inventory.stock_of("wood") > wood and sim.inventory.holder_total(drop) == 0, "dropping there puts it into storage")
	check(world._fetch_offered(), "and the Take button shows at the Drop point")

## Owner, 2026-12-24: "I have no idea what does a camp really do or how to create bricks".
func _look_up() -> void:
	var content: Dictionary = world.config["content"]
	var guide = world.guide
	var look = guide.look
	world.set_management(false)
	world.look_up("building", "camp")
	check(world.guide_open and look.is_visible_in_tree() and guide.title.text == "Camp", "a building has a page of its own in Help")
	check(_words(look).contains("Gatherers drop") and _words(look).contains("People") and _words(look).contains("L2"), "the Camp's page says what it does, how to use it and what a level brings")
	world.close_guide()
	world.look_up("good", "bricks")
	var said := _words(look)
	check(guide.title.text == "Bricks" and said.contains("3 stone") and not said.contains("fuel") and said.contains("1 brick") and said.contains("Kiln") and said.contains("level 3"), "the page of bricks: 3 stone become 1 brick, in a Kiln of level 3")
	var stone: Array = look.find_children("*", "Button", true, false).filter(func(b): return b.get_meta("page", []) == ["good", "stone"])
	check(not stone.is_empty(), "what goes in can be tapped")
	stone[0].pressed.emit()
	await process_frame
	check(guide.title.text == "Stone" and _words(look).contains("Quarry"), "and leads to its own page")
	guide.back()
	check(guide.title.text == "Bricks", "the arrow goes one page back")
	guide.back()
	check(guide.title.text == "Help" and guide.home_scroll.visible and not look.is_visible_in_tree(), "and then to Help")
	# Every page can be made, says what the thing is for and how one gets it.
	var told := true
	for kind in look.kinds():
		look.show_page("building", kind)
		told = told and _words(look).contains(Info.about(content, kind)) and not Info.how(content, kind).is_empty()
	check(told and look.kinds().size() > 20, "every building says what it does and how to use it (%d)" % look.kinds().size())
	var missing: Array = []
	for good in look.goods():
		look.show_page("good", good)
		if not (_words(look).contains("Make it") or _words(look).contains("Pick it up") or _words(look).contains("Dig it")):
			missing.append(good)
	check(missing.is_empty() and look.goods().size() >= 19, "every good says how one gets it (%d, not: %s)" % [look.goods().size(), str(missing)])
	guide.command.emit("build", "kiln")
	await process_frame
	check(not world.guide_open and world.management_open and world.strategy_panel.build_view == "make", "Show it in Build closes Help and opens Build there")
	# The card on the map, and the Build card.
	world.strategy_panel.look_requested.emit("building", "well")
	check(guide.title.text == "Well" and look.is_visible_in_tree(), "a Build card leads to the page")
	world.close_guide()
	world.set_management(false)
	var at := put("camp")
	if at >= 0:
		world.selection = {"type": "building", "id": at}
		world._refresh_selection()
		check(_words(world.selection_card.card).contains(Info.about(content, "camp")), "a building's card says what it is for without a tap")
		world._card_action("look:building:camp")
		check(guide.title.text == "Camp" and world.guide_open, "its ? opens the page")
		world.close_guide()

func _words(box: Node) -> String:
	var said := ""
	for l in box.find_children("*", "Control", true, false):
		if not l.is_queued_for_deletion() and (l is Label or l is Button):
			said += str(l.text) + "\n"
	return said

func _order_store() -> void:
	# The order's goods lie in another store than the one the hero stands at.
	var sim = world.sim
	sim.settlement.owned[Vector2i(1, 2)] = true # the first land is full by now
	var store := put("warehouse")
	check(store >= 0, "fixture: a second store")
	var there: String = sim.inventory.holder_ids().filter(func(h): return h != "hq")[-1]
	var open_before: Dictionary = sim.village_orders.open.duplicate(true)
	sim.village_orders.open["ashforge"] = {"lines": [{"good": "clothes", "need": 6, "done": 0}], "accepted": true, "gifts": 1, "credit": 0}
	check(world.order_store_hint("camp_1_1").is_empty(), "no hint while no store has the goods")
	check(sim.inventory.receive_worker("clothes", 3, there) == 3, "fixture: clothes in the second store")
	var hint: Dictionary = world.order_store_hint("camp_1_1")
	check(world.HeroWork.hands_out(hint.get("id", "")) and hint.get("good", "") == "clothes", "the hint names the store that has the order's goods (%s)" % str(hint))
	check(world.order_store_hint(there).is_empty() and world.order_store_hint("drop_point_1_1").is_empty(), "and says nothing at a store or Drop point: they are handed out there")
	sim.village_orders.open = open_before

func _placing() -> void:
	check(world.begin_build_mode("warehouse") and world.build_mode.purpose.visible and world.build_mode.purpose.text.contains("Holds 140 goods"), "placing a building still says what it does")
	check(not world._auto_suggest_placement, "nothing drags a Warehouse away from where you want it")
	world.cancel_build_mode()

func _people() -> void:
	world.set_management(true, "faction")
	world._update_hud()
	var shown := true
	for role in world.faction_panel.job_rows:
		shown = shown and (world.faction_panel.job_rows[role]["root"] as Control).tooltip_text.length() > 5
	check(shown, "every job says what it does on a long press")
	world.set_management(false)
