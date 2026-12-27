extends SceneTree
## Phase 0 of the trading-valley plan (owner approved 2026-12-08): clarity. A production map read
## from content (who makes what from what, what it is used for, the full chain), live made/used
## rates per minute, one plain reason on each station, the Chains tab and the station card flow.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const ChainsPanel = preload("res://scripts/ui/chains_panel.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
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

func make(seed_value: int = 41) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.daynight.enabled = false
	return sim

func run(sim: SimWorld, steps: int) -> void:
	for i in range(steps):
		sim.step()
		sim.drain_events()

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _run() -> void:
	_map()
	_flow()
	_reasons()
	_ui()
	print("Phase 0: %d/%d checks passed" % [n - fail, n])
	quit(0 if fail == 0 else 1)

# --- production map ----------------------------------------------------------------------------
func _map() -> void:
	var content: Dictionary = Config.load_data()["content"]
	var goods: Array = ProductionMap.goods(content)
	var ids: Array = []
	for g in goods:
		ids.append(g["id"])
	check(ids.has("wood") and ids.has("planks") and ids.has("tools") and ids.has("fuel"), "the map lists the ledger goods (%s)" % ", ".join(ids))
	var saw := false
	for m in ProductionMap.makers(content, "planks"):
		if m["type"] == "recipe" and m["building"] == "sawmill" and int(m["inputs"].get("wood", 0)) == 3:
			saw = true
	check(saw, "planks are made at the sawmill from 3 wood")
	check(ProductionMap.makers(content, "wood")[0]["type"] == "gather", "wood is gathered")
	var wood_for: Array = []
	for u in ProductionMap.users(content, "wood"):
		wood_for.append(u["label"])
	var joined := " | ".join(wood_for)
	check(joined.contains("Planks at the Sawmill") and joined.contains("Fuel at the Kiln"), "wood is used for planks and fuel (%s)" % joined)
	var fuel_types: Array = []
	for u in ProductionMap.users(content, "fuel"):
		fuel_types.append(u["type"])
	check(fuel_types.has("heating") and fuel_types.has("lamp") and not fuel_types.has("recipe"), "fuel is for winter heating and lamps, no recipe burns it (2026-12-27) (%s)" % str(fuel_types))
	var steps: Array = ProductionMap.chain_steps(content, "tools")
	check(not steps.is_empty() and str(steps[steps.size() - 1]).begins_with("Tools:"), "the tools chain ends with tools")
	var first_raw := str(steps[0]).contains("gathered")
	var wood_at := -1
	var planks_at := -1
	for i in range(steps.size()):
		if str(steps[i]).begins_with("Scrap:"):
			wood_at = i
		if str(steps[i]).begins_with("Metal:"):
			planks_at = i
	check(first_raw and wood_at >= 0 and planks_at > wood_at, "the chain lists raw goods first: scrap before metal (%s)" % " / ".join(steps))
	# Every good: a chain that ends, and every recipe input can be made or gathered somewhere.
	var orphans: Array = []
	var ends := true
	for g in ids:
		var s: Array = ProductionMap.chain_steps(content, g)
		if s.is_empty() or s.size() > ids.size() + 2:
			ends = false
		for r in content["recipes"]["recipes"]:
			if r.has("skill"):
				continue # these may use what another skill makes
			for input in r.get("inputs", {}):
				if ProductionMap.makers(content, str(input)).is_empty() and not orphans.has(input):
					orphans.append(input)
	check(ends, "every good's chain is finite (no loops)")
	check(orphans.is_empty(), "every recipe input is gathered or made by some building (orphans: %s)" % str(orphans))
	var unexplained: Array = []
	for g in ids:
		if ProductionMap.makers(content, g).is_empty() or ProductionMap.users(content, g).is_empty():
			unexplained.append(g)
	check(unexplained.size() <= 2, "nearly every good says where it comes from and what it is for (missing: %s)" % str(unexplained))

# --- live rates -----------------------------------------------------------------------------------
func _flow() -> void:
	var sim := make()
	check(not sim.flow.ready() and ChainsPanel.rate_text({}, sim.flow.ready()) == "measuring…", "rates read 'measuring…' before the first interval")
	run(sim, sim.flow.EVERY * 2 + 1)
	check(sim.flow.ready(), "after two sample intervals the rates are ready")
	# Exact: a sample one minute old with 10 fewer wood made and 4 fewer used reads +10 / −4.
	var made: Dictionary = sim.facts.totals_made()
	var used: Dictionary = sim.facts.totals_used()
	made["wood"] = int(made["wood"]) - 10
	used["wood"] = int(used["wood"]) - 4
	var minute := int(round(60.0 / sim.fixed_step))
	sim.flow.samples = [{"ticks": sim.clock.ticks - minute, "made": made, "used": used}]
	var r: Dictionary = sim.flow.per_minute("wood", sim)
	check(is_equal_approx(float(r["made"]), 10.0) and is_equal_approx(float(r["used"]), 4.0) and is_equal_approx(float(r["net"]), 6.0), "rates are exact: +10 / −4 wood per minute (%s)" % str(r))
	check(is_equal_approx(float(sim.flow.rates(sim)["wood"]["made"]), 10.0), "the all-goods pass agrees")
	for i in range(30):
		sim.flow.sample(sim)
	check(sim.flow.samples.size() == sim.flow.WINDOW + 1, "the sample window stays bounded")
	# Derived only: two worlds, one with its flow cleared, stay identical.
	var a := make(9)
	var b := make(9)
	run(a, 700)
	run(b, 700)
	b.flow.samples.clear()
	run(a, 300)
	run(b, 300)
	check(a.state_digest() == b.state_digest(), "the flow is derived data: clearing it never changes the game")

# --- station reasons ----------------------------------------------------------------------------
func _reasons() -> void:
	var sim := make()
	sim.inventory.receive_worker("wood", 30)
	sim.inventory.receive_worker("scrap", 30)
	var cell := spot(sim, "sawmill")
	check(sim.settlement.place("sawmill", cell, false, []), "fixture: a sawmill is placed")
	sim.sync_stations()
	var sid: String = sim.station_id("sawmill", cell)
	var st = sim.stations[sid]
	st.state = "no_operator"
	check(ProductionMap.station_reason(sim, st).contains("Maker"), "no operator: the reason says to give someone the Maker job (%s)" % ProductionMap.station_reason(sim, st))
	st.state = "waiting_input"
	sim.inventory.receive_worker("wood", 5)
	var text: String = ProductionMap.station_reason(sim, st)
	check(text.contains("Wood") and text.contains("Hauler"), "waiting with wood in storage: add a Hauler (%s)" % text)
	sim.inventory._take("wood", 1000)
	text = ProductionMap.station_reason(sim, st)
	check(text.contains("storage has none") and text.contains("Gatherer"), "waiting with no wood anywhere: it names the Gatherer source (%s)" % text)
	st.state = "output_full"
	sim.job_board.max_stock["planks"] = 0
	text = ProductionMap.station_reason(sim, st)
	check(text.contains("your limit of 0") and text.contains("Keep +"), "output full at the stock limit: the reason names the limit and points at Keep + (%s)" % text)
	# Stage 1: without an override the limit is automatic; below it, output full means haul it or add storage.
	sim.job_board.max_stock.erase("planks")
	sim.inventory._take("planks", 1000)
	text = ProductionMap.station_reason(sim, st)
	check(text.contains("room in storage") and not text.contains("Hauler"), "output full below the auto limit: it waits for room, not for a Hauler (%s)" % text)
	sim.inventory.receive_worker("planks", sim.job_board.effective_limit("planks"))
	text = ProductionMap.station_reason(sim, st)
	check(text.contains("auto limit of %d" % sim.job_board.effective_limit("planks")) and text.contains("Keep +"), "output full at the auto limit: the reason says auto and points at Keep + (%s)" % text)
	sim.inventory._take("planks", 1000)
	st.state = "working"
	check(ProductionMap.station_reason(sim, st) == "Working: Sawmill turns 3 Wood into 2 Planks", "working: the recipe in plain words")
	# Tier gate: a Settlers recipe when everyone is a Survivor says which tier it needs.
	st.state = "no_operator"
	st.min_tier = "settlers"
	for w in sim.workers:
		w.tier = "survivors"
	var why: String = ProductionMap.station_reason(sim, st)
	check(why.contains("Needs a Maker") and not why.contains("tier"), "a machine asks for a Maker at any tier (%s)" % why)

# --- UI ---------------------------------------------------------------------------------------------
func _ui() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	# Stage 2 (owner Q2): Chains waits for a later release; its code stays, so the panel checks below
	# drive it directly. In R1 it is not in the menu.
	check(world.hud.more_buttons.has("chains") and not world.hud.more_buttons["chains"].visible, "Chains is not offered in R1's menu (code kept for a later release)")
	world.set_management(true)
	world.hud.management_tab = "chains"
	world._update_hud()
	check(world.chains_panel.panel.visible and not world.facts_panel.panel.visible, "the Chains tab shows the chains panel only")
	check(world.chains_panel._good_buttons.size() == ProductionMap.goods(world.sim.config["content"]).size(), "one row per good")
	world.chains_panel.select("tools")
	world._update_hud()
	var detail: String = world.chains_panel.detail_label.text
	check(detail.contains("MADE BY") and detail.contains("USED FOR") and detail.contains("FULL CHAIN") and detail.contains("Workshop"), "tapping tools shows makers, uses and the full chain")
	world.inventory.receive_worker("wood", 30)
	world.inventory.receive_worker("scrap", 30)
	var cell := spot(world.sim, "sawmill")
	check(world.settlement.place("sawmill", cell, false, []), "fixture: a sawmill is placed in the world")
	world.sim.sync_stations()
	world.chains_panel.select("planks")
	world._update_hud()
	var rows := 0
	for child in world.chains_panel.stations_box.get_children():
		if child is Button and not child.is_queued_for_deletion():
			rows += 1
			check(child.text.contains("Sawmill (makes it)"), "the station row names the building and its reason (%s)" % child.text.replace("\n", " / "))
	check(rows == 1, "the sawmill appears under 'making it now' for planks")
	world.set_management(false)
	var index := -1
	for i in range(world.settlement.buildings.size()):
		if world.settlement.buildings[i]["kind"] == "sawmill":
			index = i
	world.selection = {"type": "building", "id": index}
	var card: Dictionary = world._card_model()
	var recipe: Dictionary = card["recipe"]
	check(recipe["in"] == [["wood", 2]] and recipe["out"] == [["planks", 1]] and card["buttons"].size() >= 1, "the sawmill card shows its recipe as icons: 2 wood to 1 planks (M2-07 replaces the Phase 0 text flow and 'used for' line)")
	world.queue_free()
