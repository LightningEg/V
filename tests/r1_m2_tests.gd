extends SceneTree
## R1 milestone M2 (UI shell), cards M2-07 to M2-13 on top of the simple management screen. Sections are appended per card.
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const StateBar = preload("res://scripts/ui/components/state_bar.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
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

func spot(sim: SimWorld, kind: String) -> Vector2i:
	for x in range(8, 16):
		for y in range(8, 16):
			if sim.settlement.preview(kind, Vector2i(x, y), false, [])["ok"]:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func world_with(kind: String) -> Array:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.sim.daynight.enabled = false
	world.sim.inventory.storage_capacity = 400
	for good in ["wood", "scrap", "planks", "metal"]:
		world.sim.inventory.receive_worker(good, 60)
	var cell := spot(world.sim, kind)
	world.settlement.place(kind, cell, false, [])
	world.sim.sync_stations()
	world._rebuild_buildings()
	return [world, world.settlement.building_at(cell), cell]

func _run() -> void:
	await process_frame
	_components()
	_building_card()
	_person_house_field()
	await process_frame
	await process_frame
	print("R1 M2 UI shell: %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

func _components() -> void:
	var stepper := Stepper.new()
	var got := []
	stepper.stepped.connect(func(d: int): got.append(d))
	stepper.set_value("4", true, false)
	stepper.minus.pressed.emit()
	stepper.plus.pressed.emit()
	check(got == [-1, 1] and stepper.plus.disabled and not stepper.minus.disabled and stepper.minus.custom_minimum_size.y >= 48.0, "the stepper (U1) emits -1/+1, disables an end and has 48 px buttons")
	var bar := StateBar.new()
	bar.set_shares({"working": 3.0, "no_operator": 1.0})
	var segs: Array = bar.segments()
	check(segs.size() == 2 and absf(float(segs[0]["share"]) - 0.75) < 0.0001 and bar.visible, "the state bar (U2) normalises shares and orders the states")
	bar.set_shares({})
	check(not bar.visible and bar.segments().is_empty(), "an empty state bar is hidden (no empty rows)")
	stepper.free()
	bar.free()

func _building_card() -> void:
	var made := world_with("sawmill")
	var world: World = made[0]
	var index: int = made[1]
	var sid: String = world.sim.station_id("sawmill", made[2])
	world.selection = {"type": "building", "id": index}
	world._refresh_selection()
	var m: Dictionary = world._card_model()
	var st = world.sim.stations[sid]
	check(m["badge"] == "L1" and m["title"] == "Sawmill" and m["recipe"]["in"] == [["wood", 2]] and m["recipe"]["out"] == [["planks", 1]], "the building card shows a level badge and the recipe line")
	check(int(m["bars"][0]["value"]) == st.input_total() and int(m["bars"][1]["max"]) == st.output_capacity, "input and output bars equal the station buffers")
	check(m["steppers"][0]["id"] == "staff" and m["steppers"][1]["id"] == "limit" and not m.has("state"), "Makers and stock-limit steppers are on the card; no yesterday bar until a day has been seen")
	var primaries := 0
	var captions := []
	for b in m["buttons"]:
		captions.append(str(b["caption"]).to_lower())
		if bool(b.get("primary", false)):
			primaries += 1
	check(primaries == 1 and captions.any(func(c): return c.contains("upgrade")) and captions.any(func(c): return c.contains("demolish")), "one primary button (Upgrade) and Demolish")
	var all_text: String = var_to_str(m).to_lower()
	for b in world.selection_card.card.find_children("*", "Button", true, false):
		all_text += (b as Button).text.to_lower()
	check(not all_text.contains("priority") and not "priority_button" in world.selection_card and not world.selection_card.has_signal("priority_cycle"), "no priority control remains on the card")
	# The stock-limit stepper sends jobs/max_stock (+2 per step, as the old Limit buttons did).
	var before: int = int(world.sim.job_board.max_stock.get("planks", -1))
	world._card_action("limit_up")
	check(int(world.sim.job_board.max_stock.get("planks", -1)) == before + 2, "the stock-limit stepper sends jobs/max_stock")
	var step_buttons: Array = world.selection_card.card.find_children("*", "Button", true, false)
	var stepper_plus: Button = null
	for b in step_buttons:
		if b.text == "+":
			stepper_plus = b
	var limit_now: int = int(world.sim.job_board.max_stock.get("planks", -1))
	stepper_plus.pressed.emit()
	check(stepper_plus != null and int(world.sim.job_board.max_stock.get("planks", -1)) == limit_now + 2, "pressing the real (+) on the card changes the limit")
	# Yesterday: empty until a whole day has been seen, then the time shares of that day.
	check(st.yesterday.is_empty(), "the yesterday bar is empty before the first midnight")
	st.on_day()
	st.facts["working"] = float(st.facts["working"]) + 30.0
	st.facts["no_operator"] = float(st.facts["no_operator"]) + 10.0
	st.on_day()
	check(absf(float(st.yesterday["working"]) - 30.0) < 0.001 and absf(float(st.yesterday["no_operator"]) - 10.0) < 0.001, "yesterday is the time per state since the last midnight")
	check(world._card_model()["state"]["label"] == "Yesterday" and world._card_model()["state"]["shares"] == st.yesterday, "the card then shows the yesterday bar")
	# Two-tap demolish.
	var count: int = world.settlement.buildings.size()
	world._card_action("demolish")
	check(world.settlement.buildings.size() == count and world._card_model()["buttons"].back()["caption"].contains("again"), "Demolish needs a second tap")
	world._card_action("demolish")
	check(world.settlement.buildings.size() == count - 1, "the second tap demolishes")
	world.queue_free()
	# A Camp card: slots and what is in reach.
	var camp := world_with("camp")
	var cw: World = camp[0]
	cw.selection = {"type": "building", "id": camp[1]}
	var cm: Dictionary = CardData.building(cw, camp[1], false)
	var reach: Dictionary = cw.sim.camp_reach_contents(cw.settlement.holder_id("camp", camp[2]))
	check(str(cm["lines"][0]).begins_with("Slots 0/") and cm["lines"][1] == "In reach: %d trees, %d bushes" % [int(reach["trees"]), int(reach["bushes"])], "a Camp card shows its slots and In reach: N trees, M bushes")
	cw.queue_free()

func _person_house_field() -> void:
	var made := world_with("sawmill")
	var world: World = made[0]
	world.selection = {"type": "worker", "id": 1}
	var m: Dictionary = world._card_model()
	var w = world.sim.workers[1]
	check(m["title"] == w.person_name and m["badge"] == str(w.tier).capitalize() and str(m["lines"].back()) != "" and m["buttons"][0]["id"] == "pin_person", "the person card shows name, tier, job and activity, and [Pin to building]")
	var trait_line := str(m["lines"][0])
	check(w.survivor_trait == "" or trait_line != "", "a person with a trait shows a trait chip line")
	# Pin: arm, then tap the sawmill.
	world._card_action("pin_person")
	check(world._pin_person == 1 and world._card_model()["buttons"][0]["id"] == "pin_cancel", "[Pin to building] waits for a building tap")
	world._pin_to_building(made[1])
	check(world.sim.workers[1].workplace == world.sim.station_id("sawmill", made[2]) and world._pin_person == -1, "tapping a station pins the person with the jobs/workplace command")
	world.queue_free()
	# House card: one bar per supply and the missing one.
	var house := world_with("house")
	var hw: World = house[0]
	var hm: Dictionary = CardData.building(hw, house[1], false)
	var b: Dictionary = hw.settlement.buildings[house[1]]
	var need: Dictionary = hw.sim.housing.daily_need(b)
	check(hm["bars"].size() == need.size() and need.size() > 0 and str(hm["lines"].back()).begins_with("Missing: "), "a house card shows a bar per supply and which one is missing")
	hw.queue_free()
	# Field card.
	var fw := world_with("sawmill")[0] as World
	var node: Dictionary = fw.sim.resource_nodes[0]
	var fm: Dictionary = CardData.field(fw, str(node["id"]))
	var row: Dictionary = {}
	for r in fw.sim.facts.field_rows():
		if r["kind"] == str(node["id"]).get_slice("_", 0):
			row = r
	check(fm["title"] == "%s field" % str(row["kind"]).capitalize() and str(fm["lines"][0]).begins_with("%d/%d" % [int(row["left"]), int(row["max"])]), "a field card shows kind, left/max and when it is full again")
	fw.queue_free()
