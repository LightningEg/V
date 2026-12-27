extends SceneTree
## Stage 3 package B "day rhythm and looks" (logs/14 §5 Stage 3): the dawn card and winter warning (M5-06),
## "Why?" on anything that waits (M5-07), autosave at dawn and on close with Continue on the dawn card (M5-08),
## the "what's new" moments, and the L2/L3 house and paving looks.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Placement = preload("res://scripts/sim/sim_placement.gd")
const Save = preload("res://scripts/core/session_save.gd")
const WhyChain = preload("res://scripts/ui/why_chain.gd")
const DayRhythm = preload("res://scripts/ui/day_rhythm.gd")
const TownLook = preload("res://scripts/view/look/town_look.gd")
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
	# The autosave runs on the unmodified opening town: the sawmill fixture widens storage past what a
	# save accepts (a save of that impossible state is rightly refused).
	_autosave(world)
	var sid := _sawmill(world)
	if sid != "":
		_why_station(world, sid)
		_why_card(world, sid)
	_why_people_and_houses(world)
	_dawn_card(world, sid)
	await _dawn_card_view(world)
	_winter_warning(world)
	_whats_new(world)
	_house_looks(world)
	_paving_look(world)
	print("Stage 3 day rhythm and looks: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

## A sawmill for the fixtures; returns its station id ("" if it could not be placed).
func _sawmill(world: World) -> String:
	world.sim.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks"]:
		world.sim.inventory.receive_worker(good, 30)
	var cell: Vector2i = Placement.starting_spot(world.sim, "sawmill", false, []).get("cell", Vector2i(-1, -1))
	check(cell.x >= 0 and world.settlement.place("sawmill", cell, false, []), "fixture: a sawmill stands (%s)" % world.settlement.last_result)
	if cell.x < 0:
		return ""
	world.sim.sync_stations()
	world._rebuild_buildings()
	var sid: String = world.sim.station_id("sawmill", cell)
	check(world.sim.stations.has(sid), "fixture: the sawmill is a station")
	return sid if world.sim.stations.has(sid) else ""

# --- M5-07 "Why?" ---------------------------------------------------------------------------------
func _why_station(world: World, sid: String) -> void:
	var sim = world.sim
	var st = sim.stations[sid]
	var saved_state: String = st.state
	var saved_input: Dictionary = st.input.duplicate()
	# Fixture "no input": the station waits for wood.
	st.state = "waiting_input"
	st.input = {}
	var chain := WhyChain.station(sim, st)
	check(chain.get("links", []).size() >= 2 and str(chain["links"][0]) == "Sawmill waiting" and str(chain["links"][1]) == "no wood", "no input: the chain starts Sawmill waiting → no wood (%s)" % WhyChain.chain_text(chain))
	check(not chain.get("levers", []).is_empty(), "no input: at least one lever (%s)" % str(chain.get("levers", [])))
	check(chain["links"].size() <= WhyChain.MAX_LINKS, "no input: at most 4 links")
	# Fixture "no Maker": an eligible person exists but nobody operates it.
	st.state = "no_operator"
	chain = WhyChain.station(sim, st)
	check(chain.get("links", []).size() >= 2 and str(chain["links"][0]) == "Sawmill waiting" and str(chain["links"][1]).begins_with("no Maker"), "no Maker: the chain starts Sawmill waiting → no Maker (%s)" % WhyChain.chain_text(chain))
	check(not chain.get("levers", []).is_empty() and chain["links"].size() <= WhyChain.MAX_LINKS, "no Maker: at least one lever, at most 4 links (%s)" % str(chain.get("levers", [])))
	# Fixture "storage full": no limit on planks and every holder full.
	world._run_command({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": sim.job_board.NO_LIMIT})
	var added := {}
	for hid in sim.inventory.holder_ids():
		for good in ["scrap", "wood", "food", "planks"]:
			var room: int = sim.inventory.holder_free(hid)
			if room > 0:
				var put: int = sim.inventory.receive_worker(good, room, hid)
				added[good] = int(added.get(good, 0)) + put
	st.state = "output_full"
	chain = WhyChain.station(sim, st)
	check(sim.inventory.free_storage() <= 0, "fixture: storage is full")
	check(chain.get("links", []).size() >= 2 and str(chain["links"][0]) == "Sawmill waiting" and str(chain["links"][1]) == "storage full", "storage full: the chain starts Sawmill waiting → storage full (%s)" % WhyChain.chain_text(chain))
	check(not chain.get("levers", []).is_empty() and chain["links"].size() <= WhyChain.MAX_LINKS, "storage full: at least one lever (%s)" % str(chain.get("levers", [])))
	# Facts only: reading a chain changes nothing.
	var stock_before: Dictionary = sim.inventory.stock_snapshot()
	WhyChain.station(sim, st)
	check(sim.inventory.stock_snapshot() == stock_before, "a chain changes no stock")
	for good in added:
		sim.inventory.transact({good: int(added[good])}, {})
	world._run_command({"cmd": "jobs", "action": "max_stock", "good": "planks", "amount": -1})
	st.state = "working"
	check(WhyChain.station(sim, st).is_empty(), "a working station has no chain")
	st.state = saved_state
	st.input = saved_input

func _why_card(world: World, sid: String) -> void:
	var st = world.sim.stations[sid]
	var index: int = world.settlement.building_at(st.anchor)
	world.selection = {"type": "building", "id": index}
	st.state = "waiting_input"
	st.input = {}
	var model: Dictionary = world._card_model()
	var has_why := false
	for b in model.get("buttons", []):
		has_why = has_why or b["id"] == "why"
	check(has_why, "a waiting station's card has a Why? button")
	world._card_action("why")
	check(world.why_open(), "tapping Why? opens the chain on the card")
	model = world._card_model()
	var why_line := ""
	var lever_line := ""
	for line in model.get("lines", []):
		if str(line).begins_with("Why: "):
			why_line = str(line)
		if str(line).begins_with("You could: "):
			lever_line = str(line)
	check(why_line.begins_with("Why: Sawmill waiting → no wood"), "the card shows the chain inside it (%s)" % why_line)
	check(lever_line == "", "and never says what to do about it (owner, 2026-12-27)")
	world._card_action("why")
	check(not world.why_open(), "a second tap hides the chain")
	world.selection = {"type": "building", "id": index + 1000}
	check(not world.why_open(), "another selection does not inherit the open chain")
	st.state = "working"
	world.selection = {"type": "building", "id": index}
	model = world._card_model()
	has_why = false
	for b in model.get("buttons", []):
		has_why = has_why or b["id"] == "why"
	check(not has_why, "a working station's card has no Why? button")
	world.selection = {}
	world._refresh_selection()

func _why_people_and_houses(world: World) -> void:
	var sim = world.sim
	if sim.workers.is_empty():
		check(false, "fixture: there are workers")
		return
	var w = sim.workers[0]
	var saved: String = w.state
	w.state = "waiting"
	var chain := WhyChain.person(sim, w)
	check(chain.get("links", []).size() >= 2 and str(chain["links"][0]).ends_with(" waiting") and not chain.get("levers", []).is_empty(), "a waiting person has a chain and a lever (%s)" % WhyChain.chain_text(chain))
	w.state = saved
	var ok := true
	for b in world.settlement.buildings:
		if sim.housing.is_house(b):
			var hc := WhyChain.house(sim, b)
			if not hc.is_empty() and (hc["links"].size() < 2 or not str(hc["links"][0]).ends_with(" waiting") or not str(hc["links"][1]).begins_with("no ") or hc["links"].size() > WhyChain.MAX_LINKS):
				ok = false
	check(ok, "every house that waits names the missing good second")

# --- M5-06 dawn card ------------------------------------------------------------------------------
## Step the sim over the next dawn and hand the events to the world.
func _to_dawn(world: World) -> void:
	var clock = world.sim.clock
	clock.ticks = (clock.day_index() + 1) * clock.ticks_per_day - 1
	world.sim.step()
	world._apply_sim_events()

func _dawn_card(world: World, sid: String) -> void:
	var sim = world.sim
	world.display_profile.dawn_card = true
	world.rhythm.reset(world)
	_to_dawn(world)  # close a day so the next one starts from a clean base
	world.hud.dawn_card.dismiss()
	world.rhythm.reset(world)
	if sid != "":
		var st = sim.stations[sid]
		st.produced["planks"] = int(st.produced.get("planks", 0)) + 7
	world.rhythm.base_people = int(sim.faction.living_count()) - 2
	var village: String = str(sim.neighbors.order[0])
	var vname: String = str(sim.neighbors.def(village)["name"])
	sim.neighbors.trips_done[village] = int(sim.neighbors.trips_done.get(village, 0)) + 1
	world.rhythm.on_event(world, {"type": "neighbor_trade", "id": village, "good": "scrap", "qty": -5, "coins": 18})
	_to_dawn(world)
	var made: int = int(sim.facts.days[sim.facts.days.size() - 1]["made"]["planks"])
	var card: Dictionary = world.rhythm.last_card
	var line := str(card.get("line", ""))
	check(world.hud.dawn_card.visible and line.begins_with("Yesterday: "), "a dawn shows the one-line card (%s)" % line)
	check(sid == "" or (made >= 7 and line.contains("%d planks made" % made)), "the planks number is the facts counter for the day (%d; %s)" % [made, line])
	check(line.contains("+2 people"), "the people number is the change since the last dawn (%s)" % line)
	check(line.contains("1 trip to %s +18 coins" % vname), "the trip line counts finished trips and the day's coins (%s)" % line)
	var details: Array = card.get("details", [])
	var season := false
	for d in details:
		season = season or str(d).begins_with(str(sim.clock.season()).capitalize())
	check(season, "the details end on the season line")
	# The next dawn starts from the new base: no double counting.
	_to_dawn(world)
	line = str(world.rhythm.last_card.get("line", ""))
	check(not line.contains("+2 people") and not line.contains("trip to"), "the next dawn counts only its own day (%s)" % line)
	# Settings: off means no card.
	world.hud.dawn_card.dismiss()
	world._toggle_dawn_card()
	check(not world.display_profile.dawn_card and world.hud.dawn_button.text == "Morning report: off", "Settings turns the dawn card off")
	_to_dawn(world)
	check(not world.hud.dawn_card.visible, "with the setting off no card shows at dawn")
	world._toggle_dawn_card()
	check(world.display_profile.dawn_card, "and on again")

func _dawn_card_view(world: World) -> void:
	var card = world.hud.dawn_card
	card.show_card({"line": "Yesterday: a quiet day", "details": ["People: 5", "Spring · 2 days left, then summer"]})
	world.hud.position_tabs()
	check(card.visible and not card.details_box.visible, "the card opens as one line")
	# Regression (Stage 3 test pass): the tap button must not make the one-line card 48 px+ tall.
	await process_frame
	await process_frame
	check(card.get_combined_minimum_size().y < 48.0, "the one-line card is one line tall (%d px)" % int(card.get_combined_minimum_size().y))
	check(card.get_global_rect().position.y >= world.hud.top_panel.get_global_rect().end.y, "the card sits under the chips")
	check(world.hud.toast.get_index() > card.get_index() and world.hud.toast.get_parent() == card.get_parent(), "toasts stack below the card")
	card.tick(5.0)
	check(card.visible, "still there after 5 s")
	card.tick(1.1)
	check(not card.visible, "it hides itself after 6 s")
	card.show_card({"line": "Yesterday: a quiet day", "details": ["People: 5"]})
	card.toggle()
	check(card.expanded and card.details_box.visible and card.details_box.get_child_count() == 1, "a tap opens the details")
	await process_frame
	await process_frame
	# Regression (Stage 3 test pass): opening kept the card's width and its first line (reset_size() had
	# shrunk the top-wide card and the trimmed label to nothing).
	check(card.line.size.y >= 16.0 and card.line.size.y < 60.0 and is_equal_approx(card.size.x, world.hud.right_stack.size.x), "the opened card keeps its first line and its width (line %d px)" % int(card.line.size.y))
	card.tick(30.0)
	check(card.visible, "the open card stays until tapped")
	card.toggle()
	check(not card.visible, "a second tap closes it")

func _winter_warning(world: World) -> void:
	var sim = world.sim
	var clock = sim.clock
	var saved: int = clock.ticks
	var rhythm := DayRhythm.new()
	var fired: Array = []
	var year_days: int = clock.days_per_year()
	for day in range(0, 2 * year_days):
		clock.ticks = day * clock.ticks_per_day
		var w := rhythm.season_warning(sim)
		if w != "":
			fired.append(day)
			check(w.begins_with("Winter in 2 days"), "the warning reads calmly (%s)" % w)
			check(rhythm.season_warning(sim) == "", "it fires once that day")
	check(fired.size() == 2, "the winter warning fires once per year (days %s)" % str(fired))
	var right := not fired.is_empty()
	for day in fired:
		right = right and clock.season_at(int(day) + 2) == "winter" and clock.season_at(int(day) + 1) != "winter" and clock.season_at(int(day)) != "winter"
	check(right, "on the dawn two days before winter")
	clock.ticks = saved

# --- what's new -----------------------------------------------------------------------------------
func _whats_new(world: World) -> void:
	var sim = world.sim
	var town = world.settlement
	var saved_tier: String = town.tier
	world.rhythm.reset(world)
	town.tier = "settlers"
	var toasts: Array = world.rhythm.on_event(world, {"type": "tier_reached", "tier": "settlers"})
	var text := str(toasts[0][0]) if not toasts.is_empty() else ""
	check(text.is_empty(), "population promotion does not announce retired or unlocked buildings (%s)" % text)
	check(not text.contains("Barracks") and not text.contains("Gunsmith"), "R2 buildings stay hidden (ReleaseGate)")
	check(world.rhythm.on_event(world, {"type": "tier_reached", "tier": "settlers"}).is_empty(), "nothing new twice")
	var had: bool = town.blueprints.has("smelter")
	town.grant_blueprint("smelter")
	toasts = world.rhythm.on_event(world, {"type": "neighbor_trade", "id": str(sim.neighbors.order[0]), "blueprint": "smelter"})
	text = str(toasts[0][0]) if not toasts.is_empty() else ""
	check(had or text.contains("Smelter"), "bought plans are news (%s)" % text)
	if not had:
		town.blueprints.erase("smelter")
	town.tier = saved_tier
	var vid := str(sim.neighbors.order[0])
	toasts = world.rhythm.on_event(world, {"type": "neighbor_opened", "id": vid})
	check(not toasts.is_empty() and str(toasts[0][0]).contains("trades with you now"), "an opened village is news")
	check(world.rhythm.news.size() >= 2, "news is kept for the dawn card's details")
	# A clearing that shortens a road to a found village.
	town.revealed[sim.neighbors.places[vid]["section"]] = true
	var now := DayRhythm.roads(world)
	if now.has(vid):
		world.rhythm.road_seconds[vid] = float(now[vid]) + 10.0
		world.rhythm.on_event(world, {"type": "nest_cleared", "name": "Test nest", "id": 0})
		var out: Dictionary = world.rhythm.flush(world)
		var found := false
		for t in out["toasts"]:
			found = found or str(t[0]).contains("is 10 s shorter now")
		check(found, "a shorter road after a clearing is news (%s)" % str(out["toasts"]))
	else:
		check(true, "no walkable road to %s in this layout (road news not exercised)" % vid)
	world.rhythm.reset(world)

# --- M5-08 autosave ---------------------------------------------------------------------------------
func _autosave(world: World) -> void:
	var path := "user://stage3-rhythm.dat"
	world.save_path = path
	Save.clear(path)
	world.autosave_enabled = true
	world.save_blocked = false
	if world.paused_game:
		world.toggle_pause()
	_to_dawn(world)
	# The dawn save is spread over the next frames (copy, check, write), see tests/smooth_tests.gd.
	world.save_elapsed = world.SAVE_GAP
	for i in 600:
		if i > 0 and world._save_copy.is_empty() and world._save_task < 0:
			break
		OS.delay_msec(1 if world._save_task >= 0 else 0)
		world._save_step()
	check(FileAccess.file_exists(path), "a dawn writes a save")
	Save.clear(path)
	world.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(FileAccess.file_exists(path), "closing the app writes a save")
	check(world.paused_game, "closing pauses the game")
	world.display_profile.dawn_card = true
	world.hud.dawn_card.dismiss()
	check(world.load_checkpoint(path), "the save loads")
	check(world.paused_game, "Continue restores paused")
	check(world.hud.dawn_card.visible and str(world.hud.dawn_card.card.get("kind", "")) == "welcome" and str(world.hud.dawn_card.line.text).contains("Welcome back"), "Continue opens on the dawn card (%s)" % world.hud.dawn_card.line.text)
	check(str(world.notice).is_empty() and str(world.hud.dawn_card.line.text).contains("tap Resume"), "one restore message: the Welcome card says tap Resume, no floating notice (%s)" % world.notice)
	world.toggle_pause()
	check(not world.hud.dawn_card.visible and not world.save_status.contains("tap Resume"), "resuming retires the welcome instructions")
	world.hud.toast.clear()
	world.hud.toast.push("Saved")
	world.hud.toast.push(World.RESTORE_PROMPT)
	world.hud.toast.push("House built")
	world.toggle_pause()
	world.toggle_pause()
	check(world.hud.toast.active.text=="Saved" and world.hud.toast.queued.size()==1 and world.hud.toast.queued[0].text=="House built", "resuming removes only the queued restore prompt")
	# A corrupt main save falls back to the backup.
	world.save_checkpoint(path)
	world.save_checkpoint(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("not a save")
	f.close()
	var staged := Save.read_best(path, world.config)
	check(not staged.is_empty() and bool(staged.get("backup", false)), "a corrupt main save falls back to the backup")
	world.autosave_enabled = false
	Save.clear(path)
	world.hud.dawn_card.dismiss()

# --- looks ----------------------------------------------------------------------------------------
func _house_looks(world: World) -> void:
	check(TownLook.accent_mesh(1) == null and TownLook.window_mesh(1) == null, "an L1 house keeps the plain model")
	var a2 := TownLook.accent_mesh(2)
	var a3 := TownLook.accent_mesh(3)
	check(a2 != null and a3 != null and a3.surface_get_array_len(0) > a2.surface_get_array_len(0), "L3 adds more than L2")
	check(TownLook.accent_mesh(2) == a2, "accent meshes are shared per level")
	var view := Node3D.new()
	var scene := Node3D.new()
	scene.scale = Vector3.ONE * 0.9
	view.add_child(scene)
	check(TownLook.decorate(view, "house", 1) == 0 and TownLook.decorate(view, "sawmill", 2) == 0, "only L2+ houses get accents")
	check(TownLook.decorate(view, "house", 2) == 2, "an L2 house gets two meshes (accents + windows)")
	var acc := view.get_node_or_null(TownLook.ACCENT_NAME) as MeshInstance3D
	check(acc != null and is_equal_approx(acc.scale.x, 0.9) and acc.material_override == TownLook.accent_material(), "accents follow the model's fit scale and share one material")
	view.free()
	TownLook.set_night(1.0)
	check(TownLook.window_material().emission_energy_multiplier > 1.0, "windows glow at night")
	TownLook.set_night(0.0)
	check(is_zero_approx(TownLook.window_material().emission_energy_multiplier), "and are dark by day")
	# In the world: an L2 house carries the accents, an L1 house does not.
	var cell: Vector2i = Placement.starting_spot(world.sim, "house", false, []).get("cell", Vector2i(-1, -1))
	if cell.x < 0 or not world.settlement.place("house", cell, false, []):
		check(false, "fixture: a house stands (%s)" % world.settlement.last_result)
		return
	var index: int = world.settlement.building_at(cell)
	var b: Dictionary = world.settlement.buildings[index]
	world._rebuild_buildings()
	var group: Node = world.building_root.get_node_or_null("house_%d_%d" % [b["anchor"].x, b["anchor"].y])
	check(group != null and group.find_child(TownLook.ACCENT_NAME, true, false) == null, "an L1 house in the world has no accents")
	b["level"] = 2
	world._rebuild_buildings()
	group = world.building_root.get_node_or_null("house_%d_%d" % [b["anchor"].x, b["anchor"].y])
	check(group != null and group.find_child(TownLook.ACCENT_NAME, true, false) != null and group.find_child(TownLook.WINDOW_NAME, true, false) != null, "an L2 house in the world shows accents and windows")

func _paving_look(world: World) -> void:
	var tile := TownLook.cobble_tile()
	check(tile != null and tile.get_aabb().size.y >= 0.06 and tile.surface_get_array_len(0) >= 36 * 17, "the cobble tile is a bed with raised stones")
	var cell: Vector2i = Vector2i(-1, -1)
	for c in world.sim.paths.walks:
		cell = c
		break
	if cell.x < 0:
		cell = world.settlement.buildings[0]["anchor"] + Vector2i(0, -2)
	var had: bool = world.settlement.paved.has(cell)
	world.settlement.paved[cell] = true
	world._refresh_path_tiles()
	var layer: MultiMeshInstance3D = world._path_layers[2]
	check(layer.multimesh.mesh == tile and layer.multimesh.instance_count >= 1, "paved cells use the cobble tile (one MultiMesh)")
	check(world._path_layers[1].multimesh.mesh != tile, "worn paths keep their own tile")
	# Owner, 2026-12-26: "the screen flashes ... when the road covers it and snow as well". Two flat things at one height
	# flicker, and what lies higher than 0.05 hides shadows, rings and danger marks.
	var land := 0.025
	for tier in 2:
		check(world.PATH_HEIGHTS[tier] >= land + 0.005 and world.PATH_HEIGHTS[tier] < 0.05, "trail %d lies clearly above claimed land and below the marks" % tier)
	check(world.PATH_HEIGHTS[0] != world.PATH_HEIGHTS[1], "and the two trails not at one height")
	var top: float = world.PATH_HEIGHTS[2] + tile.get_aabb().end.y * world.PAVED_THICK
	check(top > land + 0.01 and top < 0.05, "paving stones stand out and still hide no mark (%.3f)" % top)
	var arrays := tile.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][0]
	check((v[1] - v[0]).cross(v[2] - v[0]).dot(normal) < 0.0, "the stones show their outside")
	var clock = world.sim.clock
	var ticks: int = clock.ticks
	var day := 1
	while clock.season_at(day) != "winter" or clock.season_at(day - 1) == "winter":
		day += 1
	var snow: Array = []
	for t in [0, 50, 100]:
		clock.ticks = day * clock.ticks_per_day + t
		world._update_daylight()
		snow.append(float(world.get_meta("snow_amount")))
	clock.ticks = ticks
	world._update_daylight()
	check(snow[0] < 0.05 and snow[1] > 0.4 and snow[1] < 0.6 and snow[2] == 1.0, "snow comes over ten seconds, not at once (%s)" % str(snow))
	if not had:
		world.settlement.paved.erase(cell)
	world._refresh_path_tiles()
