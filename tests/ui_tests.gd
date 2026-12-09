extends SceneTree
## UI and readability audit (2026-12-08): the top bar shows every stored good as an icon chip
## and warns when storage is full; the clock and the tier goal are always readable; stations
## show their fact state as an icon; workers show their role as an icon and carry the real good
## on their back; the facts tab explains storage and stock limits. View-only: no sim changes.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const Facts = preload("res://scripts/ui/facts_panel.gd")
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
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	var hud = world.hud

	# --- top bar: icon chips for goods
	hud.update_resources({"wood": 12, "scrap": 3, "food": 6, "water": 0, "planks": 5, "fuel": 0}, 26, 80)
	var wood_chip: HBoxContainer = hud.resource_chips["wood"]
	var fuel_chip: HBoxContainer = hud.resource_chips["fuel"]
	var planks_chip: HBoxContainer = hud.resource_chips["planks"]
	check(wood_chip.visible and (wood_chip.get_child(0) as TextureRect).texture != null and (wood_chip.get_child(1) as Label).text == "12", "wood shows as an icon chip with its amount")
	check(hud.resource_chips["water"].visible, "the four basics are always shown, even at zero")
	check(planks_chip.visible and not fuel_chip.visible, "other goods appear only once there are some")
	check(hud.storage_chip.text == "26/80", "storage meter reads used/capacity")
	hud.update_resources({"wood": 80}, 80, 80)
	check(hud.storage_chip.text.begins_with("FULL"), "a full storage says FULL")
	hud.update_clock("winter", 9, true)
	check(hud.clock_label.text.begins_with("Winter 9"), "the clock shows season and day (%s)" % hud.clock_label.text)
	hud.update_goal_progress(0.4)
	check(hud.goal_bar.visible and is_equal_approx(hud.goal_bar.value, 0.4), "the goal ribbon has a progress bar")
	hud.update_goal_progress(-1.0)
	check(not hud.goal_bar.visible, "and hides it when there is no tier goal")
	hud.update_risk_status("Spr D1 · Gate 100/100 · Healthy 3/3 · SAFE")
	check(not hud.risk_line.visible, "the old raid status line stays hidden while all is well")
	hud.update_risk_status("Spr D1 · Gate 80/100 · Healthy 3/3 · RAID")
	check(hud.risk_line.visible, "and comes back when something is wrong")

	# --- stations show their fact state as an icon (only when not working)
	world.sim.inventory.receive_worker("wood", 40)
	world.sim.inventory.receive_worker("scrap", 40)
	var placed := false
	for x in range(8, 16):
		for y in range(8, 16):
			if not placed and world.settlement.preview("kiln", Vector2i(x, y), false, [])["ok"]:
				placed = world.settlement.place("kiln", Vector2i(x, y), false, [])
	world.sim.sync_stations()
	world._rebuild_buildings()
	var sid: String = world.sim.station_ids()[0] if not world.sim.station_ids().is_empty() else ""
	check(placed and sid != "", "fixture: a kiln is built")
	world.sim.stations[sid].state = "no_operator"
	world._refresh_station_icons()
	var icon: Sprite3D = world.building_root.get_node(sid).get_node("StateIcon")
	check(icon.visible and icon.texture != null and str(icon.get_meta("state")) == "no_operator", "a station without an operator shows the no-operator icon")
	world.sim.stations[sid].state = "working"
	world._refresh_station_icons()
	check(not icon.visible, "a working station shows no icon")

	# --- workers: role icon instead of debug text, the real good on their back
	var r = world.recruits[0]
	r.sim.role = "wood"
	r.sim.cargo_kind = "wood"
	r.sim.cargo = 4
	r._refresh()
	check(r._role_icon.visible and r._role_icon.texture != null and r._shown_icon == "goods/wood", "a wood gatherer shows the wood icon")
	check(not r._label.visible, "no debug text over a healthy worker")
	var figure := r.get_node_or_null("Figure") as ActorModel
	if figure != null:
		var socket := figure.find_child("Socket_back", true, false)
		check(socket != null and socket.get_child_count() == 1, "the carried wood hangs on the back socket")
		r.sim.cargo = 0
		r._refresh()
		check(socket.get_child_count() == 0 or socket.get_child(0).is_queued_for_deletion(), "and is gone after the drop-off")
	r.sim.health_status = "injured"
	r._refresh()
	check(r._label.visible and r._shown_icon == "facts/injured", "an injured worker shows the injured icon and a name tag")
	r.sim.health_status = "healthy"
	r._refresh()

	# --- facts: storage line names what fills it and any stock limit reached
	world.sim.inventory.receive_worker("water", 25)
	var text: String = Facts.storage_text(world.sim)
	check(text.begins_with("Storage ") and text.contains("water") and text.contains("limit 20"), "facts explain storage and the water stock limit (%s)" % text)

	# --- simpler management screen (owner, 2026-12-09): picture tabs, a calm top bar, a short People tab
	world.set_management(true)
	world.hud.management_tab = "faction"
	world._update_hud()
	await process_frame
	var pictures := true
	var shown := 0
	for key in hud.tab_buttons:
		var b: Button = hud.tab_buttons[key]
		pictures = pictures and b.icon != null and b.text == "" and b.tooltip_text != ""
		if b.visible:
			shown += 1
	check(pictures and hud.close_button.icon != null, "every management tab and Close is a picture with its name as a tooltip")
	check(hud.tab_grid.columns == shown + 1 and hud.tab_title.text == "People", "Relaxed fits every tab in one row and names the open tab (%d tabs)" % shown)
	check(not hud.bar_row.visible and not hud.nav_line.visible and not hud.save_line.visible, "while managing, the top bar drops HP/bag, directions and the save line")
	var people = world.faction_panel
	check(not people.more_box.visible and people.role_counts["gatherer"].text.is_valid_int() and people.job_rows["gatherer"].has("bar_box") and not people.people_rows.is_visible_in_tree(), "the People tab shows a picture, a number and an activity bar per job; people, pins and targets wait behind More")
	check(not people.injured_line.visible, "no hurt line while nobody is hurt")
	world.set_management(false)
	world._update_hud()
	check(hud.bar_row.visible and hud.nav_line.visible, "closing management brings HP/bag and directions back")
	world.sim.set_difficulty("standard")
	world._update_hud()
	check(hud.tab_grid.columns == 6, "with the extra Standard tabs the icons wrap into two even rows")
	world.sim.set_difficulty("relaxed")

	# --- simpler Build tab: Buildings | Land, cards with cost icons, ready cards first, manual grid behind More
	world.set_management(true)
	world.hud.management_tab = "build"
	world.faction.first_assigned = true
	world.inventory._deposited["wood"] = 40
	world.inventory._deposited["scrap"] = 40
	world.sim.inventory.storage_capacity = 400
	world.sim.inventory.receive_worker("wood", 60)
	world.sim.inventory.receive_worker("scrap", 60)
	world._update_hud()
	var sp = world.strategy_panel
	check(sp.buildings_box.visible and not sp.land_box.visible and not sp.more_box.visible, "Build opens on the building cards; the hand-placed grid waits behind More")
	var shelter_chips: HBoxContainer = sp.card_parts["shelter"]["chips"]
	check(shelter_chips.get_child_count() >= 2 and shelter_chips.get_child(0) is TextureRect and (shelter_chips.get_child(0) as TextureRect).texture != null, "a card shows its cost as good icons with numbers")
	check(sp.card_parts["farm"]["why"].visible and sp.card_parts["farm"]["why"].text == "needs blueprint", "a locked card says why in two words")
	var grouped := 0
	for g in sp.group_grids:
		grouped += g.get_child_count()
	check(grouped == sp.TYPES.size() and sp.group_grids.size() == sp.CHAIN_GROUPS.size(), "every building sits in exactly one production-chain group")
	check(sp.cards["sawmill"].get_parent() == sp.cards["kiln"].get_parent() and sp.cards["smelter"].get_parent() == sp.cards["workshop"].get_parent(), "buildings of one chain share a group (sawmill + kiln, smelter + workshop)")
	check(sp.cards["camp"].get_index() < sp.cards["farm"].get_index() and sp.cards["electronics_lab"].get_index() == 2, "inside a group, ready cards come first and locked ones last")
	sp._show_view("land")
	world._update_hud()
	check(sp.land_box.visible and not sp.buildings_box.visible and sp.claim_button.is_visible_in_tree(), "the Land switch shows the map and the claim button")
	sp._show_view("buildings")

	# --- simpler Guards tab: a count with - / +, order pictures, no help paragraph
	world.hud.management_tab = "groups"
	world._update_hud()
	var gp = world.groups_panel
	var guards_before := 0
	for w in world.sim.workers:
		if w.requested_role == "guard":
			guards_before += 1
	gp._guard_plus()
	var guards_after := 0
	for w in world.sim.workers:
		if w.requested_role == "guard":
			guards_after += 1
	check(guards_after == guards_before + 1 and gp.number_label.text == str(guards_after), "(+) on Guards makes one person a Guard on a free post (%d -> %d)" % [guards_before, guards_after])
	check(gp.more_button.disabled and gp.help_label.visible, "with every post taken, (+) is off and one line says to build a guard post")
	world._update_hud()
	var pictures_ok := true
	var row: HBoxContainer = gp.groups_box.get_child(1)
	for i in range(4):
		var ob: Button = row.get_child(i)
		pictures_ok = pictures_ok and ob.icon != null and ob.tooltip_text != ""
	check(pictures_ok and row.get_child(0).button_pressed, "each group's orders are pictures and the current one is lit")
	gp._guard_minus()
	world._update_hud()
	var guards_end := 0
	for w in world.sim.workers:
		if w.requested_role == "guard":
			guards_end += 1
	check(guards_end == guards_before and not gp.more_button.disabled, "(-) sends a Guard back and frees the post")
	world.set_management(false)

	print("UI and readability: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)
