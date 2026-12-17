extends SceneTree
## Stage 0 "Clean the glass" (logs/14_AUDIT_AND_GAMEPLAN.md §5): the menu shows its words (B1),
## the minimap clears the joystick and the interaction pill (B2), the goal row is one line with
## the steps in the goal card (B3), Relaxed puts no gate caption (B4), door discs, floating status
## lines or region names over the world, the stock chips show what can be spent (B6), and a
## Relaxed first launch does not stop on the guide. View-only: no sim changes.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SafeArea = preload("res://scripts/ui/safe_area.gd")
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
	var hud = world.hud
	check(world.sim.difficulty == "relaxed", "a new game is Relaxed (the cases below are about Relaxed)")

	# --- B1: the menu panel keeps a width, so its buttons show their words
	hud.toggle_menu()
	for i in 2:
		await process_frame
	var font: Font = ThemeDB.fallback_font
	var widest_ok := true
	var shown := 0
	for key in hud.menu_buttons:
		var b: Button = hud.menu_buttons[key]
		if b.is_visible_in_tree():
			shown += 1
			var need := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			widest_ok = widest_ok and b.size.x >= need
	check(hud.menu.visible and hud.menu.size.x >= 200.0 and shown >= 4 and widest_ok, "the menu is %.0f px wide and every button fits its caption" % hud.menu.size.x)
	var view_w: float = world.get_viewport().get_visible_rect().size.x
	check(hud.menu.get_global_rect().end.x <= view_w + 0.5 and hud.menu.get_global_rect().position.x >= 0.0, "the menu stays on screen (%s)" % hud.menu.get_global_rect())
	hud._show_menu_page("more")
	await process_frame
	check(hud.menu.size.x >= 200.0 and is_equal_approx(hud.menu.get_global_rect().end.x, view_w - SafeArea.margins(world.get_viewport()).z), "the More page keeps the width and the right edge")
	hud.close_menu()

	# --- B2: the minimap sits above the joystick ring and the interaction pill's slot
	var vh: float = world.get_viewport().get_visible_rect().size.y
	var top: float = world.mini_navigation.place(world.minimap_clearance())
	await process_frame
	var map_rect: Rect2 = world.mini_navigation.get_global_rect()
	var m := SafeArea.margins(world.get_viewport())
	var ring_top: float = vh - 96.0 - m.w - world.mobile.joystick.bottom_inset - world.mobile.joystick.RADIUS
	var pill_top: float = vh + hud.interaction_pill.offset_top
	check(map_rect.end.y <= ring_top and map_rect.end.y <= pill_top, "the minimap (bottom %.0f) clears the joystick ring (%.0f) and the pill (%.0f)" % [map_rect.end.y, ring_top, pill_top])
	check(is_equal_approx(top, map_rect.position.y) and top >= hud.top_panel.offset_top + hud.top_panel.size.y, "the minimap still fits under the top bar on a 540×960 screen (top %.0f)" % top)

	# --- B3: the goal row is one line; the Engineers steps live in the goal card
	world.settlement.tier = "settlers"
	world.sim.housing.settlement_tier = "settlers"
	hud.deposits_complete = true
	world.faction.first_assigned = true
	world._update_goal_ribbon()
	check(hud.objective_line.text.begins_with("Goal · Engineers") and not hud.objective_line.text.contains("\n"), "the Settlers goal row is a single line (%s)" % hud.objective_line.text.c_escape())
	check(world.goal_card_text().contains("1 Upgrade a house to L2"), "the goal card lists the Engineers steps")
	hud.objective_line.text = "Walking to HQ · move to cancel"
	check(not world.goal_card_text().contains("Upgrade a house"), "a walk that replaces the goal row gets no Engineers steps in its card")
	world.settlement.tier = "survivors"
	world.sim.housing.settlement_tier = "survivors"
	world._update_goal_ribbon()
	check(not world.goal_card_text().contains("Upgrade a house"), "the Survivors goal card has no Engineers steps")

	# --- B4 / floating text: nothing written over the world on Relaxed
	world._update_hud()
	world._update_risk_visuals()
	await process_frame
	check(not world.gate_label.visible, "Relaxed shows no NORTH GATE caption")
	check(not hud.nav_line.visible, "Relaxed shows no floating People/HQ line")
	world.set_management(true)
	hud.update_save_status("Saved locally")
	check(not hud.save_line.visible, "a normal save adds no line, even with a panel open")
	world.set_management(false)
	hud.update_save_status("Save failed · previous file retained")
	check(hud.save_line.visible, "a failed save still says so")
	hud.update_save_status("Recovered interrupted save · tap Resume")
	check(hud.save_line.visible, "a save recovered from an interrupted write says so")
	hud.update_save_status("Saved locally")
	var words := _world_text(world)
	check(words.is_empty(), "no text floats over the world on Relaxed: %s" % [words])
	world.sim.set_difficulty("standard")
	world._update_hud()
	world._update_risk_visuals()
	check(world.gate_label.visible and hud.nav_line.visible, "Standard keeps the gate caption and the status line")
	world.sim.set_difficulty("relaxed")
	world._update_hud()
	world._update_risk_visuals()

	# --- door discs only while building
	world.sim.inventory.receive_worker("wood", 24)
	world.sim.inventory.receive_worker("scrap", 16)
	var cell: Vector2i = Placement.starting_spot(world.sim, "depot", false, []).get("cell", Vector2i(-1, -1))
	check(cell.x >= 0 and world.settlement.place("depot", cell, false, []), "a depot stands for the door-disc check (%s)" % world.settlement.last_result)
	world._rebuild_buildings()
	await process_frame
	var discs := get_nodes_in_group("building_entry_discs").filter(func(d): return not d.is_queued_for_deletion())
	check(discs.size() >= 1 and discs.all(func(d): return not d.visible), "building door discs are hidden outside build mode (%d discs)" % discs.size())
	check(world.begin_build_mode("depot"), "build mode opens")
	world._update_hud()
	check(discs.all(func(d): return d.visible), "door discs show while placing a building")
	world.cancel_build_mode()
	world._update_hud()
	check(discs.all(func(d): return not d.visible), "and hide again after")

	# --- B6: the stock chips show what can be spent; the reserve is named in the tooltip
	world._update_hud()
	await create_timer(0.35).timeout  # the chip number eases to its new value over 0.2 s
	var wood_total: int = int(world.inventory.stock_snapshot()["wood"])
	var wood_free: int = world.inventory.available("wood")
	var wood_label := (hud.resource_chips["wood"] as HBoxContainer).get_child(1) as Label
	check(wood_total > wood_free and wood_label.text == str(wood_free), "the wood chip shows the %d spendable, not the %d stored" % [wood_free, wood_total])
	check(hud.resource_chips["wood"].tooltip_text.contains("%d kept as reserve" % (wood_total - wood_free)), "the chip tooltip names the reserve (%s)" % hud.resource_chips["wood"].tooltip_text)

	# --- B7 (no defect): text size scales the HUD's words while the bar keeps its 144 px rows
	var base_font: int = hud.objective_line.get_theme_font_size("font_size")
	world.display_profile.choose_text(130, "", false)
	world.apply_text_size()
	await process_frame
	var big_font: int = hud.objective_line.get_theme_font_size("font_size")
	check(big_font > base_font and hud.top_panel.get_combined_minimum_size().y <= 190.0, "text 130%% grows the goal row %d → %d px and the HUD stays ≤ 190 px" % [base_font, big_font])
	world.display_profile.choose_text(100, "", false)
	world.apply_text_size()

	# B6 review: goods promised to a building site are named as such, not as reserve.
	world.inventory.reserves = {"wood": 0, "scrap": 0, "food": 0}
	check(world.inventory.reserve_for_site("stage0-test", {"wood": 5}), "a site promise holds 5 wood")
	world._update_hud()
	var tip: String = hud.resource_chips["wood"].tooltip_text
	check(tip.contains("5 promised to building sites") and not tip.contains("reserve"), "the tooltip names the site promise (%s)" % tip)
	world.inventory.release_site("stage0-test")
	world.inventory.reserves = world.config["economy"]["reserve"] if world.config.has("economy") and world.config["economy"].has("reserve") else {"wood": 10, "scrap": 6, "food": 4}

	# --- the site button names the site (its caption is hidden on Relaxed)
	world.mobile.refresh(false, false, false, false, false, false, "Stranded survivor")
	var survivor_text: String = world.mobile.site_button.text
	world.mobile.refresh(false, false, false, false, false, false, "Traveling trader")
	check(survivor_text == "Help survivor" and world.mobile.site_button.text == "Meet trader", "the site button says who is there (%s / %s)" % [survivor_text, world.mobile.site_button.text])

	# --- village and nest signs: off the world on Relaxed only
	var bubbles: Node = world.get_node_or_null("LookBubbles")
	var village_sign := world.neighbor_root.get_child(0).get_node_or_null("Sign") as Label3D
	var nest_sign: Label3D = get_nodes_in_group("look_bubble_labels")[0]
	world._update_hud()
	if bubbles != null:
		bubbles._refresh = 0.0
	await process_frame
	await process_frame
	check(village_sign != null and not village_sign.visible and bubbles != null and nest_sign.modulate.a < 0.01, "Relaxed: the village sign waits for the overview and the nest sign is an icon")
	world.sim.set_difficulty("standard")
	world._update_hud()
	bubbles._refresh = 0.0
	await process_frame
	await process_frame
	check(village_sign.visible and nest_sign.modulate.a > 0.99, "Standard keeps the village and nest signs as words")
	world.sim.set_difficulty("relaxed")
	world._update_hud()

	# --- first launch
	check(not world.wants_intro_guide(), "a Relaxed first launch goes straight into the world")
	world.sim.set_difficulty("standard")
	check(world.wants_intro_guide(), "Standard still opens the intro guide")
	world.sim.set_difficulty("relaxed")
	check(not _all_text(world.guide).contains("DEMO"), "the guide no longer says DEMO")

	print("Stage 0 clean glass: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

## Visible, non-empty 3D text in the world (Label3D), with its node path.
func _world_text(world: Node) -> Array:
	var out: Array = []
	for node in world.find_children("*", "Label3D", true, false):
		var l := node as Label3D
		# Words only: a bare marker glyph such as the player locator ▼ is not text.
		var has_letter := RegEx.create_from_string("[A-Za-z]").search(l.text) != null
		if l.is_visible_in_tree() and has_letter and l.modulate.a > 0.01:
			out.append("%s=%s" % [world.get_path_to(l), l.text.c_escape()])
	return out

func _all_text(node: Node) -> String:
	var text := ""
	if node is Label:
		text += (node as Label).text + "\n"
	for child in node.get_children():
		text += _all_text(child)
	return text
