extends SceneTree
## Phase 2.5 work orders (improvement pack 2026-12-08): WO-09 management anywhere, WO-12 farm and smelter
## blueprints from villages (the WO-13 wagon stop was removed in M4-08). Later work orders append their checks here.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Save = preload("res://scripts/core/session_save.gd")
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
	var cfg := Config.load_data()
	_queued_house(cfg)
	_maintain_tools(cfg)
	# --- WO-12 (M4-08): farm and smelter blueprints are not in the starting crate; villages give or sell them.
	var starting: Array = cfg["content"]["buildings"]["starting_blueprints"]
	check(not starting.has("farm") and not starting.has("smelter"), "the starting crate holds neither the farm nor the smelter blueprint")
	var sim := SimWorld.new()
	sim.setup(cfg, 31)
	check(not sim.settlement.blueprints.has("smelter") and not sim.settlement.blueprints.has("farm") and sim.settlement.blueprints.has("workshop"), "a new game starts without them and with the workshop")
	sim.neighbors.add_friendship("greenrow", 150)
	check(sim.settlement.blueprints.has("farm"), "a Friendly Greenrow gives the farm blueprint")
	check(cfg["content"]["neighbors"]["neighbors"].any(func(n): return n["id"] == "ashforge" and n["blueprints"].has("smelter")), "Ashforge sells the smelter blueprint")
	# --- WO-09: Facts / People / Build open away from HQ; gear stays at HQ.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.place_hero(Vector3(-9.65, 0.8, 3.5))
	check(not world.in_safe_zone() and world.manage_available(), "management is available 14 m from HQ")
	world.set_management(true)
	world.hud.management_tab = "facts"
	world._update_hud()
	check(world.management_open and world.facts_panel.panel.visible, "the Facts tab opens and shows away from HQ")
	world.hud.management_tab = "faction"
	world._update_hud()
	check(world.faction_panel.panel.visible, "the People tab shows away from HQ")
	world._open_management_tab("gear")
	world._physics_process(0.016)
	check(world.management_open and world.strategy_panel.gear_panel.visible, "Hero gear can be viewed away from HQ")
	world.set_management(true)
	world.hud.management_tab = "build"
	world._update_hud()
	check(world.management_open and world.strategy_panel.build_panel.visible, "the Build tab shows away from HQ")
	var equip: bool = world.strategy_command("equip", "wood_axe")
	check(not equip, "gear commands are refused away from HQ")
	_wo07()
	_wo08()
	_wo15()
	_wo10()
	_wo11()
	_wo14()
	_wo06()
	_wo16()
	_wo22()
	_wo21()
	print("Phase 2.5 work orders: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _wo07() -> void:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), 77)
	sim.inventory.storage_capacity = 400
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	sim.daynight.enabled = false
	for good in {"wood": 80, "scrap": 60, "planks": 30}:
		sim.inventory.receive_worker(good, {"wood": 80, "scrap": 60, "planks": 30}[good])
	var ids := {}
	for kind in ["sawmill", "well"]:
		var cell := spot(sim, kind)
		sim.settlement.place(kind, cell, false, [])
		sim.sync_stations()
		for sid in sim.station_ids():
			if sid.begins_with(kind):
				ids[kind] = sid
	check(ids.has("sawmill") and ids.has("well"), "WO-07 fixture: a sawmill and a well exist")
	for w in sim.workers:
		sim.apply({"cmd": "faction", "action": "assign", "id": w.recruit_id, "value": "operator"})
	var r: Dictionary = sim.apply({"cmd": "jobs", "action": "workplace", "id": 0, "target": ids["well"]})
	check(r["ok"] and sim.workers[0].workplace == ids["well"], "a person can be pinned to a specific station")
	var wrong := false
	var operated_well := false
	for i in range(3000):
		sim.step()
		var j: Dictionary = sim.workers[0].job
		if j.get("type") == "operate":
			if j.get("station") == ids["well"]:
				operated_well = true
			else:
				wrong = true
	check(operated_well and not wrong, "a pinned operator works only at their station")
	sim.apply({"cmd": "jobs", "action": "workplace", "id": 0, "target": ""})
	check(sim.workers[0].workplace == "", "unpinning returns the person to automatic")
	# Ineligible pin: the kiln-like case. The workshop needs Engineers, the founders are Survivors.
	sim.settlement.tier = "engineers"
	var wcell := spot(sim, "workshop")
	sim.settlement.place("workshop", wcell, false, [])
	sim.sync_stations()
	var shop := ""
	for sid in sim.station_ids():
		if sid.begins_with("workshop"):
			shop = sid
	var pin: Dictionary = sim.apply({"cmd": "jobs", "action": "workplace", "id": 1, "target": shop})
	var problem: String = sim.job_board.pin_problem(sim.workers[1])
	check(pin["ok"] and problem.is_empty(), "a first-tier worker can pin to the Workshop: " + problem)
	# (+)/(-) on the building.
	sim.apply({"cmd": "jobs", "action": "workplace", "id": 1, "target": ""})
	var plus: Dictionary = sim.apply({"cmd": "jobs", "action": "staff", "target": ids["sawmill"], "delta": 1})
	var staffed := 0
	for w in sim.workers:
		if w.workplace == ids["sawmill"]:
			staffed += 1
	check(plus["ok"] and staffed == 1, "(+) pins the nearest suitable person")
	var minus: Dictionary = sim.apply({"cmd": "jobs", "action": "staff", "target": ids["sawmill"], "delta": -1})
	check(minus["ok"] and sim.apply({"cmd": "jobs", "action": "staff", "target": ids["sawmill"], "delta": -1})["ok"] == false, "(-) releases the latest pin; with none pinned it says so")
	# Save/load keeps the pin.
	sim.apply({"cmd": "jobs", "action": "workplace", "id": 2, "target": ids["well"]})
	var packed: Dictionary = {"w": sim.workers[2].workplace}
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.settlement.tier = "engineers"
	var cell2 := spot(world.sim, "well")
	world.settlement.place("well", cell2, false, [])
	world.sim.sync_stations()
	var well2 := ""
	for sid in world.sim.station_ids():
		if sid.begins_with("well"):
			well2 = sid
	world.sim.apply({"cmd": "jobs", "action": "workplace", "id": 0, "target": well2})
	var path := "user://wo07.dat"
	Save.clear(path)
	var saved: bool = world.save_checkpoint(path)
	var restored := MAIN.instantiate() as World
	root.add_child(restored)
	restored.set_physics_process(false)
	restored.player.set_physics_process(false)
	check(saved and restored.load_checkpoint(path) and restored.sim.workers[0].workplace == well2, "the pin survives save and load")

func _wo08() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.sim.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks"]:
		world.sim.inventory.receive_worker(good, 60)
	var cell := spot(world.sim, "sawmill")
	world.settlement.place("sawmill", cell, false, [])
	world.sim.sync_stations()
	world._rebuild_buildings()
	var index := world.settlement.building_at(cell)
	var sid: String = world.sim.station_id("sawmill", cell)
	world.selection = {"type": "building", "id": index}
	world._refresh_selection()
	var st = world.sim.stations[sid]
	var model: Dictionary = world._card_model()
	var bar_in: Dictionary = model["bars"][0]
	var staff: Dictionary = model["steppers"][0]
	check(int(bar_in["value"]) == st.input_total() and int(bar_in["max"]) == st.input_capacity and str(staff["text"]) == "%d/%d" % [world.sim.job_board.spots_taken(sid), st.spots], "the building card shows buffers and operator slots equal to the sim (M2-07 bars and stepper)")
	var ids := []
	for item in model["steppers"]:
		ids.append(item["id"])
	var big := true
	for b in world.selection_card.card.find_children("*", "Button", true, false):
		big = big and b.custom_minimum_size.y >= 48.0
	var button_ids := []
	for b in model["buttons"]:
		button_ids.append(b["id"])
	button_ids.sort()
	# Stage 1 follow-up: an auto limit also offers "Keep planks: no limit" (the player's choice to store all).
	# Stage 3 (rhythm): station cards also carry a "Why?" button (the why chain).
	check(ids == ["staff", "order", "limit"] and button_ids == ["demolish", "limit_none", "upgrade", "why"] and big, "the card has staff, order and limit steppers, Keep: no limit, Why?, Upgrade and Demolish, each at least 48 px tall (%s)" % str(button_ids))
	# (+) issues one staff command and shows its result.
	var before := 0
	for w in world.sim.workers:
		if w.workplace == sid:
			before += 1
	world._card_action("staff_up")
	var after := 0
	for w in world.sim.workers:
		if w.workplace == sid:
			after += 1
	check(after == before + 1 and world.notice.contains("works at"), "(+) pins one person and the card shows the result")
	var limit_before: int = world.sim.job_board.effective_limit("planks")
	world._card_action("limit_up")
	check(int(world.sim.job_board.max_stock.get("planks", -1)) == limit_before + 2, "Limit + raises the stock limit through the max_stock command")
	var count_before: int = world.settlement.buildings.size()
	world._card_action("demolish")
	check(world.settlement.buildings.size() == count_before and world.notice.contains("again"), "Demolish needs a second tap")
	world._card_action("demolish")
	check(world.settlement.buildings.size() == count_before - 1, "the second tap removes the building")

func _wo15() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.set_management(true)
	world.hud.management_tab = "faction"
	world._update_hud()
	var panel = world.faction_panel
	check(panel.role_counts.size() == 6 and panel.role_counts.has("unassigned") and panel.role_counts.has("gatherer") and panel.role_counts.has("trader") and panel.job_rows["guard"]["root"].visible, "the People panel has a row for every job (Unassigned, Gatherer, Hauler, Maker, Trader; Guard available from the start)")
	check(panel.people_labels.size() == world.sim.workers.size() and not panel.people_rows.visible and not "worker_selects" in panel, "one tappable row per person in a collapsed list; no per-person role dropdowns (M1-12)")
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 0, "value": "wood"})
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 1, "value": "wood"})
	world.sim.apply({"cmd": "faction", "action": "assign", "id": 2, "value": "scrap"})
	world._update_hud()
	var gatherers := 0
	for w in world.sim.workers:
		if w.requested_role in ["wood", "scrap", "food", "gatherer"]:
			gatherers += 1
	check(panel.role_counts["gatherer"].text == str(gatherers), "job counts equal the sim (wood and scrap fold into Gatherer)")
	world.faction_command("role_delta", 1, "maker", 1)
	var builders := 0
	var moved_from_largest := false
	for w in world.sim.workers:
		if w.requested_role == "maker":
			builders += 1
			moved_from_largest = w.recruit_id in [0, 1, 2]
	check(builders == 1 and moved_from_largest, "(+) on a job takes one person from the largest other job when nobody is unassigned")
	world.faction_command("role_delta", -1, "maker", 1)
	builders = 0
	for w in world.sim.workers:
		if w.requested_role == "maker":
			builders += 1
	check(builders == 0, "(-) sends one back to Auto")
	world.sim.faction.health[1] = "injured"
	world._update_hud()
	check(panel.injured_line.visible and panel.injured_line.text.contains("injured") and panel.role_counts["unassigned"].text.is_valid_int(), "the injured list and the unassigned count show")
	world.set_management(true)
	world.faction_command("look", 2, "", 1)
	check(world.selection.get("type", "") == "worker" and int(world.selection.get("id", -1)) == 2 and not world.management_open, "tapping a person selects them and jumps the camera")

func _wo10() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.sim.inventory.storage_capacity = 400
	world.settlement.tier = "settlers"
	world.sim.housing.settlement_tier = "settlers"
	world.settlement.grant_blueprint("workshop")
	for good in ["wood", "scrap", "planks"]:
		world.sim.inventory.receive_worker(good, 60)
	var cell := spot(world.sim, "workshop")
	world.settlement.place("workshop", cell, false, [])
	world.sim.sync_stations()
	var rows: Array = world.sim.facts.station_rows()
	var why := ""
	for r in rows:
		if str(r["id"]).begins_with("workshop"):
			why = str(r["why"])
	check(why.is_empty() and rows.any(func(r): return str(r["id"]).begins_with("workshop")), "Workshop facts no longer report tier locks: " + why)
	var steps: String = world._engineers_steps()
	check(steps.begins_with("1 Upgrade a house to L2") and steps.contains("2 Tools") and steps.contains("3 Medicine"), "the Engineers sub-steps are listed in order")
	world.settlement.blueprints["smelter"] = true
	check(world._engineers_steps().contains("stand at them"), "with the smelter blueprint the tools step tells you to run the smelter and workshop yourself")

func _wo11() -> void:
	var cfg := Config.load_data()
	check(not cfg["workers"].has("population_max") and int(cfg["content"]["tiers"]["tiers"][2]["reached_when"]["settlers"]) == 8, "WO-11 (M0-03 owner rule change: the population cap of 12 is removed) Engineers still need 8 housed Settlers")
	var sim := SimWorld.new()
	sim.setup(cfg, 88)
	sim.inventory.storage_capacity = 400
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	sim.daynight.enabled = false
	for good in ["wood", "scrap", "planks", "tools", "medicine", "food", "water"]:
		sim.inventory.receive_worker(good, 60)
	var houses: Array = []
	for i in range(2):
		var cell := spot(sim, "house")
		sim.settlement.place("house", cell, false, [])
		sim.housing.refresh()
	houses = sim.housing.house_ids()
	sim.housing.building_of(houses[1])["level"] = 2
	sim.housing.assign_beds()
	for hid in houses:
		var b: Dictionary = sim.housing.building_of(hid)
		for good in sim.housing.daily_need(b):
			sim.housing.accept(hid, good, sim.housing.buffer_cap(b, good))
	sim.housing.settlement_tier = "settlers"
	for i in range(4):
		sim.debug_admit_survivor()
	sim.housing.refresh()
	for hid in houses:
		var b2: Dictionary = sim.housing.building_of(hid)
		for good in sim.housing.daily_need(b2):
			sim.housing.accept(hid, good, sim.housing.buffer_cap(b2, good))
	sim.housing.update_settlement_tier()
	check(sim.housing.housed_count(1) == 7 and sim.housing.settlement_tier == "settlers", "7 housed Settlers with a supplied L2 house are not yet Engineers")
	sim.debug_admit_survivor()
	sim.housing.refresh()
	for hid in houses:
		var b3: Dictionary = sim.housing.building_of(hid)
		for good in sim.housing.daily_need(b3):
			sim.housing.accept(hid, good, sim.housing.buffer_cap(b3, good))
	sim.housing.update_settlement_tier()
	check(sim.housing.housed_count(1) == 8 and sim.housing.settlement_tier == "engineers", "the 8th housed Settler with a supplied L2 house reaches Engineers")

func _wo14() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world._update_hud()
	check(world.sim.difficulty == "relaxed" and world.hud.tab_buttons.keys() == ["faction", "build", "routes", "valley", "facts"], "Relaxed has exactly five bottom bar buttons")
	world.place_hero(Vector3(-9.65, 0.8, 3.5))
	var panels := {"faction": world.faction_panel.panel, "build": world.strategy_panel.build_panel, "routes": world.routes_panel.panel, "facts": world.facts_panel.panel}
	for key in panels:
		world.hud.tab_buttons[key].pressed.emit()
		check(world.management_open and panels[key].visible, "%s opens away from HQ" % key)
	# Stage 2: Map (key "valley") is the overview, not a sheet; it closes the open sheet.
	world.hud.tab_buttons["valley"].pressed.emit()
	check(world.overview.active and not world.management_open, "Map opens away from HQ (the overview) and closes the sheet")
	world.hud.tab_buttons["valley"].pressed.emit()
	check(not world.overview.active, "tapping Map again returns to the hero")
	world.hud.menu_button.pressed.emit()
	check(not world.hud.menu_buttons["more"].visible and world.hud.menu_buttons["start_over"].visible, "Relaxed has no More page: Start over sits on Home")
	world.hud.menu_buttons["more"].pressed.emit()
	for key in ["cache", "auto"]:
		check(not world.hud.more_buttons[key].visible, "%s stays out of Relaxed navigation" % key)
	check(not world.hud.more_buttons.has("risk"), "Risk is not a menu entry (Stage 2)")
	world.sim.set_difficulty("standard")
	world._update_hud()
	for key in ["cache", "auto"]:
		check(world.hud.more_buttons[key].is_visible_in_tree() and not world.hud.tab_buttons.has(key), "%s is in Standard's More menu" % key)
	check(world.hud.menu_buttons["more"].visible and not world.hud.menu_buttons["start_over"].visible, "Standard keeps the More page with its restart")
	world.hud.more_buttons["auto"].pressed.emit()
	check(world.autonomy_panel.panel.visible, "More opens the Auto panel")
	world.queue_free()


func _wo06() -> void:
	# Phase 3: the WO-06 cluster pools became individual resource nodes; same intent (finite,
	# conserved, regrowing wood/food, scrap that never regrows, saved), now per node.
	var cfg := Config.load_data()
	check(Config.validate(cfg).is_empty(), "balance with gather.nodes validates")
	var bad: Dictionary = cfg.duplicate(true)
	bad["gather"]["nodes"]["scrap"]["regrow_days"] = 2
	check(not Config.validate(bad).is_empty(), "scrap that regrows is rejected (scrap never regrows; new piles turn up)")
	var sim := SimWorld.new()
	sim.setup(cfg, 66)
	var f = sim.fields
	check(f.units_of("wood_0") == int(cfg["gather"]["nodes"]["wood"]["start_units"]) and f.has_any("wood"), "a new game starts with full nodes")
	var initial: int = f.units_of("scrap_0")
	var taken := 0
	for i in range(initial + 5):
		taken += f.take_node("scrap_0", 1)
	check(taken == initial and f.units_of("scrap_0") == 0 and f.take_node("scrap_0", 5) == 0, "a node empties exactly and then gives nothing (conservation: taken = initial)")
	var wood_taken: int = f.take_node("wood_0", 999)
	check(wood_taken == initial and f.units_of("wood_0") == 0 and int(f.nodes["wood_0"]["regrow"]) == int(cfg["gather"]["nodes"]["wood"]["regrow_days"]), "a cut tree becomes a stump that waits to grow back")
	for d in range(int(cfg["gather"]["nodes"]["wood"]["regrow_days"])):
		sim.clock.ticks = (d + 1) * 1200 - 1
		sim.step()
	check(f.units_of("wood_0") == int(f.nodes["wood_0"]["max"]), "the stump grows back to a full tree on the day tick, never past its maximum")
	check(not f.nodes.has("scrap_0"), "an empty scrap pile is cleared (scrap never regrows)")
	# With no scrap anywhere, scrap gatherers have no work and the facts show it.
	for id in f.order.duplicate():
		if f.nodes[id]["kind"] == "scrap":
			f.take_node(id, 999)
	check(not sim.job_board.gather_open("scrap") and f.rows().filter(func(r): return r["kind"] == "scrap")[0]["left"] == 0, "no gather work is offered with every pile empty and the facts row shows 0")
	# Save and load keep every node; an old save (WO-06 amounts) still loads with a fresh map.
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.fields.take_node("wood_1", 7)
	var path := "user://wo06.dat"
	Save.clear(path)
	var restored := MAIN.instantiate() as World
	root.add_child(restored)
	restored.set_physics_process(false)
	restored.player.set_physics_process(false)
	check(world.save_checkpoint(path) and restored.load_checkpoint(path) and restored.sim.fields.units_of("wood_1") == world.sim.fields.units_of("wood_1") and restored.sim.fields.snapshot() == world.sim.fields.snapshot(), "node amounts survive save and load")
	var snap: Dictionary = Save.capture(world)
	snap["fields"] = {"wood": 120, "scrap": 40}
	var decoded: Dictionary = Save.decode(snap, cfg)
	check(not decoded.is_empty(), "an older save with WO-06 field amounts still loads (the map starts fresh)")

func _wo16() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.sim.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks", "food"]:
		world.sim.inventory.receive_worker(good, 80)
	var panel = world.strategy_panel
	for kind in ["shelter", "house", "sawmill", "well"]:
		check(panel.TYPES.has(kind), "the build menu lists %s" % kind)
	check(not panel.TYPES.has("lamp_post"), "PD-20: the build menu no longer lists the retired lamp post")
	world.settlement.tier = "settlers"
	var spot_cell: Vector2i = world.settlement.nearest_valid_cell("shelter", world.settlement.HQ)
	check(spot_cell.x >= 0 and world.settlement.preview("shelter", spot_cell, false, [])["ok"], "nearest_valid_cell finds a valid free spot near HQ")
	var d_near := (world.settlement.cell_center(spot_cell) - world.settlement.HQ).length()
	var farther := true
	for x in range(8, 16):
		for y in range(8, 16):
			var c := Vector2i(x, y)
			if world.settlement.preview("shelter", c, false, [])["ok"] and (world.settlement.cell_center(c) - world.settlement.HQ).length() < d_near - 0.001:
				farther = false
	check(farther, "no valid spot is nearer to HQ than the one chosen")
	# The one-tap card places a real construction site on that spot.
	world.inventory._deposited["wood"] = 40
	world.inventory._deposited["scrap"] = 40
	world.faction.first_assigned = true
	var sites_before: int = world.settlement.sites.size()
	var placed: bool = world.strategy_command("place_near", "shelter")
	check(placed and world.settlement.sites.size() == sites_before + 1, "tapping a build card places a construction site near HQ through the place command")
	var cards_ok: bool = panel.cards.size() == panel.TYPES.size()
	check(cards_ok, "one build card per building kind")

func _wo22() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.set_management(true)
	for tab in ["faction", "build", "facts", "gear"]:
		world.hud.management_tab = tab
		world._touch_pass_tick = -1000
		world._update_hud()
	var small := [0, 0]
	for ui_root in [world.hud, world.faction_panel, world.strategy_panel, world.facts_panel]:
		var counts: Array = world.TouchSizes.audit(ui_root)
		small[0] += int(counts[0])
		small[1] += int(counts[1])
	check(small[0] == 0 and small[1] == 0, "every button is at least 48 px tall and every text at least 15 px (small buttons %d, small labels %d)" % [small[0], small[1]])

func _wo21() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks"]:
		world.sim.inventory.receive_worker(good, 60)
	var cell := spot(world.sim, "sawmill")
	world.settlement.place("sawmill", cell, false, [])
	world.sim.sync_stations()
	world._rebuild_buildings()
	world._update_hud()
	var names: Array = world.get_tree().get_nodes_in_group("world_name_labels")
	var visible_names := 0
	for n in names:
		if n.visible:
			visible_names += 1
	check(names.size() > 0 and visible_names == 0, "at follow-cam zoom no building name label shows")
	world.selection = {"type": "building", "id": world.settlement.building_at(cell)}
	world._update_hud()
	visible_names = 0
	for n in names:
		if n.visible:
			visible_names += 1
	check(visible_names == 1, "only the selected building shows its name")
	var region_visible := 0
	for n in world.get_tree().get_nodes_in_group("world_overview_labels"):
		if n.visible:
			region_visible += 1
	check(region_visible == 0, "region names show only in overview")
	world.overview.active = true
	world._update_hud()
	var all_names := true
	for n in world.get_tree().get_nodes_in_group("world_name_labels"):
		all_names = all_names and n.visible
	check(all_names, "overview shows every building name")

func _queued_house(cfg: Dictionary) -> void:
	# Seed 2 used to fill the HQ with 4/8 planks and freeze for 30 minutes.
	var town := SimWorld.new()
	town.setup(cfg,2)
	for i in 3:
		town.add_resource_node("wood_%d" % i,"wood",Vector3(-11+i*1.35,0,2))
		town.add_resource_node("scrap_%d" % i,"scrap",Vector3(10+i*1.35,0,-1))
		town.add_resource_node("food_%d" % i,"food",Vector3(-11+i*1.35,0,-6))
	town.hero.teleport(Vector3(-23,0,-23))
	for kind in ["house","sawmill"]:
		var spot := town.settlement.nearest_valid_cell(kind,Vector3(-6,0,6))
		check(town.settlement.place_or_plan(kind,spot,false,town.actor_points())=="plan_changed","queue "+kind)
	check(town.job_board.plan_room()==8,"leave space for eight planks")
	town.apply({"cmd":"jobs","action":"auto","value":true})
	for i in 6000:
		town.step()
		town.drain_events()
		if town.settlement.has_building("house"):
			break
	check(town.settlement.has_building("house") and town.settlement.has_building("sawmill"),"Auto jobs supplies and builds a House queued before the mill")
	check(town.job_board.plan_room()==0,"finished plan releases gathering space")

func _maintain_tools(cfg: Dictionary) -> void:
	var town := SimWorld.new()
	town.setup(cfg,41)
	town.inventory.storage_capacity=500
	town.hero.teleport(Vector3(-23,0,-23))
	town.settlement.grant_blueprint("smelter")
	for good in ["wood","scrap","planks","metal","tools"]:
		town.inventory.receive_worker(good,70)
	for kind in ["sawmill","kiln","smelter","workshop"]:
		var spot := town.settlement.nearest_valid_cell(kind,Vector3(-6,0,6))
		check(town.settlement.place(kind,spot,false),"supply chain fixture "+kind)
	for good in ["planks","metal","tools"]:
		town.inventory.discard_surplus(good,"stock",999)
	town.sync_stations()
	for id in 3:
		town.apply({"cmd":"faction","action":"assign","id":id,"value":"operator" if id==0 else "transporter"})
	var order := {"cmd":"jobs","action":"stock_order","amount":1,"good":"tools"}
	check(town.apply(order).ok and town.job_board.order_needs()=={"tools":1,"metal":1,"planks":1,"fuel":1},"tool order expands through active recipes with raw goods in stock")
	for cycle in 2:
		for i in 3600:
			town.step()
			town.drain_events()
			if town.inventory.stock_of("tools")>0:
				break
		check(town.inventory.stock_of("tools")==1 and town.job_board.order_needs().is_empty(),"maintain one tool, delivery %d" % (cycle+1))
		if cycle==0:
			check(town.inventory.transact({"tools":1},{}),"spending reopens the order")
	town.apply({"cmd":"jobs","action":"max_stock","good":"tools","amount":0})
	check(town.job_board.effective_limit("tools")==0,"manual cap wins")
	order.amount=0
	check(town.apply(order).ok and town.job_board.orders.is_empty() and town.job_board.effective_limit("tools")==0,"cancelling preserves the cap")
