extends SceneTree
## Defects found by playing the first minutes like a person (tests/audit/human_play.gd, 2026-12-18):
## - full storage froze the town: every person held a load at the full HQ ("blocked"), so the new Maker
##   never reached the Shelter site and nobody carried its reserved wood (a deadlock);
## - the build sheet stayed on screen, empty ("Nothing here yet"), after a building was placed;
## - a site placed with nobody set to Maker gave no hint.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Save = preload("res://scripts/core/session_save.gd")
const Roles = preload("res://scripts/core/roles.gd")
const SAVE_PATH := "user://play-flow-tests.dat"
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

func make(seed_value: int = 1) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.daynight.enabled = false
	for i in range(3):
		sim.add_resource_node("wood_%d" % i, "wood", Vector3(-11 + i * 1.35, 0, 2))
		sim.add_resource_node("scrap_%d" % i, "scrap", Vector3(10 + i * 1.35, 0, -1))
		sim.add_resource_node("food_%d" % i, "food", Vector3(-11 + i * 1.35, 0, -6))
	return sim

## The hero's opening deliveries, as a player makes them.
func open(sim: SimWorld) -> void:
	var goal: Dictionary = sim.config["objectives"]["first_deposit"]
	for good in ["wood", "scrap"]:
		var left: int = int(goal[good])
		while left > 0:
			var load: int = mini(left, sim.inventory.cargo_capacity - sim.inventory.cargo_total())
			sim.inventory.accept_cargo({good: load})
			left -= sim.inventory.deposit(sim.inventory.HQ_ID)

func goods_total(sim: SimWorld, good: String) -> int:
	var total: int = int(sim.inventory.stock_snapshot().get(good, 0))
	for w in sim.workers:
		if w.cargo_kind == good:
			total += w.cargo
	for sid in sim.site_ids():
		total += int(sim.sites[sid].delivered.get(good, 0))
	return total

func everyone_stuck(sim: SimWorld) -> bool:
	for w in sim.workers:
		if w.health_status == "healthy" and (w.cargo <= 0 or w.state != "blocked"):
			return false
	return true

func _run() -> void:
	_sandbox()
	await _inventory_controls()
	await _hero_sheet()
	await _inside_a_building()
	_full_storage_builds()
	await _warehouse_and_station()
	await _sheet_closes_after_place()
	await _feedback_moments()
	await _blueprints_at_hq()
	await process_frame
	await process_frame
	print("Play flow (human playtest defects): %d/%d" % [n - fail, n])
	quit(1 if fail > 0 else 0)

## Owner request (2026-12-20): gather while moving whenever a node is in range, smoothly.
func _gather_on_the_move() -> void:
	var sim := make(1)
	var radius := float(sim.config["gather"]["radius"])
	var speed := float(sim.config["player"]["move_speed"])
	var interval: float = sim.strategy.gather_interval()
	sim.strategy.sharp = true # one swing; what two do is in round2_core_tests and below
	var lane := Vector3(40, 0.8, -40)
	sim.add_resource_node("lane_tree", "wood", lane)
	# Walk past the node at full speed, 1.2 m off its centre (a glancing pass, shorter than one swing),
	# from well outside reach to well past it. Before the change this gathered nothing.
	var dt := 1.0 / 60.0
	var at := lane + Vector3(-radius - 6.0, 0, 1.2)
	sim.hero.teleport(at)
	sim.hero.direction = Vector3.RIGHT
	sim.hero.velocity = Vector3.RIGHT * speed
	var in_reach := 0.0
	while at.x < lane.x + radius + 2.0:
		at += Vector3.RIGHT * speed * dt
		sim.hero.teleport(at)
		sim.hero.direction = Vector3.RIGHT
		sim.hero.velocity = Vector3.RIGHT * speed
		if sim.hero_work.selected(sim).size() > 0:
			in_reach += dt
		sim.hero_work.update_gather(sim, dt)
	check(in_reach > 0.0 and in_reach < interval, "fixture: a glancing full-speed pass is shorter than one swing (%.2fs)" % in_reach)
	check(int(sim.inventory.cargo_snapshot().get("wood", 0)) >= 1, "walking past a node at full speed still gathers it")
	# Two swings: walking straight through at full speed still takes it.
	sim = make(1)
	sim.add_resource_node("lane_tree", "wood", lane)
	at = lane + Vector3(-radius - 0.1, 0, 0)
	sim.hero_work.swing_charge = interval
	while at.x < lane.x + radius:
		at += Vector3.RIGHT * speed * dt
		sim.hero.teleport(at)
		sim.hero_work.update_gather(sim, dt)
	check(int(sim.inventory.cargo_snapshot().get("wood", 0)) >= 1, "two swings fit into one walk through")
	# Ducking in and out of reach never beats one swing per interval.
	sim = make(1)
	sim.add_resource_node("lane_tree", "wood", lane)
	var t := 0.0
	var inside := false
	while t < interval * 4.0 - dt * 0.5:
		inside = not inside if fmod(t, 0.2) < dt else inside
		sim.hero.teleport(lane if inside else lane + Vector3(radius + 1.0, 0, 0))
		sim.hero_work.update_gather(sim, dt)
		t += dt
	check(sim.inventory.cargo_total() <= 4, "stepping in and out keeps the swing cadence (%d in 4 swings)" % sim.inventory.cargo_total())

func _full_storage_builds() -> void:
	var sim := make(1)
	open(sim)
	sim.apply({"cmd": "jobs", "action": "balance"})
	var steps := 0
	while steps < 600:
		sim.step()
		steps += 1
	# As in the playtest: storage is full and everyone came home with a load of wood that no longer fits.
	# (Since the raw goods have shares they cannot fill it alone; something else does here.)
	sim.inventory.receive_worker("water", sim.inventory.free_storage())
	var door: Vector3 = sim.settlement.deposit_goal() if sim.settlement.has_method("deposit_goal") else sim.job_board.holder_point("hq")
	for w in sim.workers:
		if w.cargo <= 0 or w.cargo_kind != "wood":
			w.cargo_kind = "wood"
			w.cargo = 6
		w.position = door
		w.route.clear()
		w.job = {}
		w.state = "blocked"
	for i in range(30):
		sim.step()
	check(sim.inventory.free_storage() <= 0 and door != Vector3.INF and everyone_stuck(sim), "fixture: storage full and every person holds wood at the HQ (%d steps)" % steps)
	var spot := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if spot.x < 0 and sim.settlement.preview("shelter", Vector2i(x, y), false, [])["ok"]:
				spot = Vector2i(x, y)
	var placed: Dictionary = sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": spot, "rotated": false})
	check(bool(placed["ok"]), "fixture: a Shelter site placed on a full town (%s)" % placed["reason"])
	var balanced: Dictionary = sim.apply({"cmd": "jobs", "action": "balance"})
	var makers := 0
	for w in sim.workers:
		if Roles.job_of(w.requested_role) == "maker":
			makers += 1
	check(makers >= 1, "Balance for me names a Maker for the site: %s" % balanced["reason"])
	var wood_before := goods_total(sim, "wood")
	var built := false
	for i in range(60 * 240):
		sim.step()
		for b in sim.settlement.buildings:
			if b["kind"] == "shelter":
				built = true
		if built:
			break
	check(built, "the Shelter gets built although storage was full (no deadlock)")
	check(sim.inventory.site_reserved_total("wood") == 0, "no wood stays promised to a finished site")
	var wood_after := goods_total(sim, "wood")
	var used: int = int(sim.settlement.cost("shelter").get("wood", 0)) if built else 0
	check(wood_after + used >= wood_before and sim.inventory.free_storage() >= 0, "wood is not created or lost on the way (%d before, %d after + %d built)" % [wood_before, wood_after, used])

func _sheet_closes_after_place() -> void:
	Save.clear(SAVE_PATH)
	var world := MAIN.instantiate() as World
	world.save_path = SAVE_PATH
	root.add_child(world)
	world.autosave_enabled = false
	world.close_guide()
	for i in range(5):
		await process_frame
	check(not world.settlement.opening_complete(world.faction.first_assigned), "fresh opening checklist is incomplete")
	world.inventory.receive_worker("wood", 16)
	world.set_management(true, "build")
	world._update_hud()
	for i in range(5):
		await process_frame
	var shelter: Button = world.strategy_panel.cards["shelter"]
	check(not shelter.disabled, "a starter building is available in the Build sheet before the opening goal")
	shelter.pressed.emit()
	check(world.build_mode.active and world.build_mode.valid, "the Shelter opens with a valid placement before the opening goal")
	world._update_hud()
	for i in range(3):
		await process_frame
	var placed: bool = world.confirm_build_mode()
	check(placed, "the Shelter is placed before the opening goal")
	check(world.notice.is_empty() and world.hud.toast.action_button.text == "Undo", "a placed building says one thing, with Undo: %s" % world.notice)
	for i in range(60):
		world._update_hud()
		await process_frame
	check(not world.management_sheet.frame.visible, "the build sheet is gone after placing (no empty 'Nothing here yet' sheet)")
	# The last first step: no Trade button exists until a village is found, so the step says where to look.
	var trade_step: Dictionary = {}
	for step in world.ui_teaching.STEPS:
		if step["id"] == "trade":
			trade_step = step
	var neighbors = world.sim.neighbors
	var any_found: bool = neighbors.order.any(func(id): return neighbors.found(id))
	check(not any_found and world.ui_teaching.text_of(trade_step, world).begins_with("Find a village"), "before a village is found the trade step says to find one: %s" % world.ui_teaching.text_of(trade_step, world))
	var first: String = str(neighbors.order[0])
	world.settlement.revealed[neighbors.places[first]["section"]] = true
	check(neighbors.found(first) and world.ui_teaching.text_of(trade_step, world) == "Trade with a village", "once a village is found the step is the trade itself")
	world.queue_free()
	Save.clear(SAVE_PATH)


func _warehouse_and_station() -> void:
	Save.clear(SAVE_PATH)
	var world := MAIN.instantiate() as World
	world.save_path=SAVE_PATH
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.autosave_enabled = false
	var sim := world.sim
	var town := world.settlement
	var placed: Array[Vector2i] = []
	# Add two stores in the starting section using normal placement and distinct footprints.
	for i in 2:
		sim.inventory.receive_worker("wood", 20)
		sim.inventory.receive_worker("scrap", 20)
		var cell := town.nearest_valid_cell("depot", Vector3(-6.0 + 12.0 * i, 0, -5.0))
		if town.place("depot", cell, false):
			placed.append(cell)
	check(placed.size() == 2 and town.section_of(placed[0]) == town.section_of(placed[1]), "two Warehouses can stand in the same section")
	if placed.size() < 2:
		world.queue_free()
		return
	var warehouse: Dictionary = town.buildings[1]
	var holder := town.depot_id(placed[1])
	var rear := _far_edge(warehouse["rect"], warehouse["access"])
	world.place_hero(rear)
	sim.inventory.accept_cargo({"wood": 4})
	world._update_hud()
	check(town.holder_id_at(rear) == "" and world.mobile.deposit_button.is_visible_in_tree(), "Warehouse Deposit appears at the side away from its worker entrance")
	await process_frame
	var tap := world.mobile.deposit_button.get_global_rect().get_center()
	world.mobile.touch_action(0, tap, true)
	world.mobile.touch_action(0, tap, false)
	check(sim.inventory.holder_stock(holder)["wood"] == 4 and sim.inventory.holder_stock(town.depot_id(placed[0]))["wood"] == 0, "Deposit credits only the nearby Warehouse")

	var mill_cell := town.nearest_valid_cell("sawmill", Vector3(-6, 0, 6))
	var mill_placed := town.place("sawmill", mill_cell, false)
	check(mill_placed, "fixture: a sawmill is built (%s)" % town.last_result)
	if mill_placed:
		sim.sync_stations()
		var mill = sim.stations[sim.station_ids()[0]]
		world.place_hero(_far_edge(town.buildings[0]["rect"], town.buildings[0]["access"]))
		# Take opens at any store with something in it (owner, 2026-12-25), but only ever offers what lies in that store.
		var near_id := town.depot_id(placed[0])
		var near_goods: Dictionary = sim.inventory.holder_stock(near_id)
		check(int(near_goods.get("wood", 0)) == 0 and world.HeroWork.fetchable_goods(sim, near_id).is_empty() and not world.HeroWork.takeable(sim, near_id).has("wood") and world._fetch_offered() == (sim.inventory.holder_total(near_id) > 0), "a Warehouse without the input cannot offer what is held elsewhere (%s)" % near_goods)
		world.place_hero(rear)
		var fetched: Dictionary = sim.apply({"cmd": "hero", "action": "fetch"})
		check(fetched["ok"] and sim.inventory.cargo_snapshot()["wood"] == 4 and sim.inventory.holder_stock(holder)["wood"] == 0, "the hero can take station inputs from the Warehouse perimeter")
		var prior := sim.inventory.deposited_snapshot()
		sim.inventory.accept_cargo({"wood":1})
		world._update_hud()
		await process_frame
		check(world.mobile.supplies_button.is_visible_in_tree(),"Return supplies appears at a Warehouse")
		tap = world.mobile.supplies_button.get_global_rect().get_center()
		world.mobile.touch_action(0,tap,true)
		world.mobile.touch_action(0,tap,false)
		check(sim.hero_fetch.is_empty() and sim.inventory.holder_stock(holder).wood==4 and sim.inventory.cargo_snapshot().wood==1 and sim.inventory.deposited_snapshot()==prior, "return only reserved goods to the nearby store without counting a new delivery")
		sim.apply({"cmd":"hero","action":"fetch"})
		world.place_hero(_far_edge(mill.footprint, mill.point))
		check(not mill.within_reach(sim.hero.position), "the hero is outside the sawmill's old entrance radius")
		var planks_before: int = sim.inventory.stock_of("planks")
		mill.cycles = 0
		for i in ceili(mill.work_seconds / sim.fixed_step) + 3:
			sim.step()
		check(mill.cycles >= 1 and sim.inventory.stock_of("planks") == planks_before + mill.cycles * int(mill.recipe_out["planks"]) and mill.output_total() == 0, "the hero feeds and operates the sawmill without an assigned Maker; its planks go into storage by themselves")
		world._refresh_gather_view()
		check(world.interaction.begins_with("Sawmill"), "the play HUD identifies the machine in reach")

	world._rebuild_buildings()
	var center: Vector2 = warehouse["rect"].get_center()
	var stored: Dictionary = world.inventory.holder_stock(holder)
	world.place_hero(Vector3(center.x, 0.8, center.y))
	check(world.save_checkpoint(SAVE_PATH) and world.load_checkpoint(SAVE_PATH), "same-section Warehouses and a hero inside one survive a checkpoint")
	check(world.settlement.depot_count() == 2 and world.inventory.holder_stock(holder) == stored, "both Warehouses and their stock remain after loading")
	world.queue_free()
	Save.clear(SAVE_PATH)
	await process_frame

## Position half a metre from the edge opposite the worker entrance.
func _far_edge(rect: Rect2, entrance: Vector3) -> Vector3:
	var center := rect.get_center()
	var toward_door := Vector2(entrance.x, entrance.z) - center
	var point := center
	if absf(toward_door.x) > absf(toward_door.y):
		point.x = rect.position.x - 0.5 if toward_door.x > 0 else rect.end.x + 0.5
	else:
		point.y = rect.position.y - 0.5 if toward_door.y > 0 else rect.end.y + 0.5
	return Vector3(point.x, 0.8, point.y)

func _sandbox() -> void:
	var queue := make(1)
	for kind in ["house","sawmill","shelter"]:
		var spot := queue.settlement.nearest_valid_cell(kind,Vector3(-6,0,6))
		check(queue.settlement.place_or_plan(kind,spot,false,[])=="plan_changed","queue unfunded "+kind)
	queue.inventory.receive_worker("wood",12)
	queue.inventory.receive_worker("scrap",8)
	queue._start_planned_build()
	check(queue.site_ids().size()==1 and queue.sites[queue.site_ids()[0]].kind=="sawmill" and queue.job_counts().get("maker",0)==0,"without a Maker, the first affordable plan starts")
	check(queue.settlement.plans.map(func(plan):return plan.kind)==["house","shelter"], "the unstarted plans keep their order")
	var house: Dictionary = queue.settlement.plans[0]
	queue.inventory.receive_worker("planks",4)
	check(queue.job_board.plan_room()==2,"six stored planks release six gathering slots")
	queue.inventory.receive_worker("wood",queue.inventory.free_storage())
	check(queue.settlement.plan_status(house).contains("2 planks") and queue.settlement.plan_status(house).contains("Storage full"),"queued House reports both missing planks and full storage")
	var sim := make(1)
	sim.hero.teleport(Vector3(-9.65,0.8,3.2))
	for i in 3:
		sim.add_resource_node("extra_%d" % i, "wood", sim.hero.position + Vector3(0.1*i,0,0))
	sim.hero.direction = Vector3.LEFT
	sim.hero.velocity = Vector3.LEFT * 5
	sim.hero_work.update_gather(sim, sim.strategy.gather_interval())
	check(sim.inventory.cargo_total()==6, "moving swing gathers all six live targets")
	sim.hero.route.assign([Vector3.ZERO])
	check(sim.hero_work.gather_once(sim)==0, "no harvesting on automatic travel")
	sim.hero.route.clear()
	sim.inventory.accept_cargo({"wood":13})
	check(sim.hero_work.gather_once(sim)==1 and sim.inventory.cargo_total()==20, "dense swing respects the last free slot")
	_gather_on_the_move()
	sim = make(1)
	sim.inventory.receive_worker("wood",30)
	sim.inventory.receive_worker("scrap",20)
	sim.inventory.receive_worker("food",4)
	check(sim.apply({"cmd":"strategy","action":"claim","cell":Vector2i(1,0)}).ok, "claim with materials before Warehouse, assignment or deposits")
	sim = make(1)
	sim.inventory.receive_worker("wood",30)
	check(sim.place_site("shelter",Vector2i(8,10),false) and sim.place_site("shelter",Vector2i(8,14),false), "overlapping site fixture")
	sim.hero.teleport(Vector3(-7,0.8,3))
	sim.inventory.accept_cargo({"wood":10})
	sim.hero_fetch={"wood":10}
	sim.hero_work.serve_buildings(sim)
	var credit := 0.0
	for site in sim.sites.values():
		credit += sim.builders_at(site)
	check(is_equal_approx(credit,1.5) and sim.inventory.cargo_total()==10, "one builder contribution and no station cargo diverted")
	sim.inventory.accept_cargo({"wood":2})
	check(sim.hero_work.depositable(sim)==2, "fresh goods stay depositable")

func _hero_sheet() -> void:
	var w := MAIN.instantiate() as World
	w.save_path=SAVE_PATH
	root.add_child(w)
	w.autosave_enabled=false
	w.set_physics_process(false)
	w.player.set_physics_process(false)
	w.close_guide()
	w.place_hero(Vector3(0,0.8,4))
	# Skills: learned on their sheet with the one button of the card, and part of the save.
	w.set_management(true,"skills")
	var skills = w.skills_panel
	var act := func() -> Button: return skills.card.find_child("Act",true,false)
	skills.open_perk("g_bag")
	check(skills.branch=="gather" and act.call().text=="Learn" and act.call().disabled, "short of goods it cannot be learned yet (%s)" % act.call().text)
	check(w.hud.management_tab=="skills" and skills.is_visible_in_tree(), "the Skills sheet is open")
	w.inventory.storage_capacity=400
	for good in {"planks":20,"fuel":3,"medicine":2,"wood":24}:
		w.inventory.receive_worker(good,{"planks":20,"fuel":3,"medicine":2,"wood":24}[good])
	w._update_hud()
	var base := w.strategy.gather_interval()
	var walk := w.player.move_speed
	for id in ["g_bag","g_feet"]:
		skills.nodes[id].pressed.emit()
		check(act.call().text=="Learn" and not act.call().disabled, "%s can be learned" % id)
		act.call().pressed.emit()
		check(w.sim.skills.has(id) and act.call().text=="You know this" and act.call().disabled, "%s is learned with one tap" % id)
	check(w.inventory.cargo_capacity==30 and w.strategy.gather_interval()<base and w.player.move_speed>walk, "ten more slots, faster hands and faster feet at once")
	for good in w.inventory.KINDS: # back to a store that a save can hold
		w.inventory._take(good,9999)
	w.inventory.storage_capacity=90
	w.inventory.accept_cargo({"wood":23})
	w.sim.hero_fetch={"wood":2}
	var data:=Save.capture(w)
	var staged:=Save.decode(data.duplicate(true),w.config)
	check(not staged.is_empty() and staged.data.skills.perks.size()==2 and staged.inventory.cargo_capacity==30 and staged.data.gear.fetch.wood==2, "skills, the bigger bag and station goods survive decode")
	var bad:=data.duplicate(true)
	bad.gear.fetch.wood=24
	check(Save.decode(bad,w.config).is_empty(), "fetched amount cannot exceed carried goods")
	w.set_management(false)
	var filler := w.inventory.receive_worker("scrap",w.inventory.free_storage()-1)
	w._update_hud()
	w.mobile.supplies_button.pressed.emit()
	check(w.inventory.cargo_snapshot().wood==22 and w.sim.hero_fetch.wood==1, "return only what fits at HQ")
	check(not w.sim.apply({"cmd":"hero","action":"return_supplies"}).ok and w.sim.hero_fetch.wood==1, "full HQ keeps the rest reserved")
	w.inventory.take_from_holder(w.inventory.HQ_ID,"scrap",filler)
	w.inventory.remove_cargo("wood",22)
	w.sim.hero_fetch.clear()
	_words_for_every_block(skills)
	w.set_management(false)
	for good in ["wood","planks","fuel","medicine"]: # room for the workshop's goods
		w.inventory._take(good,9999)
	for good in w.settlement.cost("workshop"):
		w.inventory.receive_worker(good,int(w.settlement.cost("workshop")[good])+int(w.inventory.reserves.get(good,0)))
	var cell := w.settlement.nearest_valid_cell("workshop",Vector3(-6,0,6))
	if w.settlement.place("workshop",cell,false):
		w.sim.sync_stations()
		w.selection={"type":"building","id":0}
		w._card_action("recipe:hero_pack_3")
		var station = w.sim.stations[w.sim.station_ids()[0]]
		check(station.recipe_id=="hero_pack_3","Workshop card can select crafted pack recipes")
		w._card_action("recipe:tools")
		w._card_action("order_up")
		data=Save.capture(w)
		staged=Save.decode(data.duplicate(true),w.config)
		check(not staged.is_empty() and staged.data.jobs.orders=={"tools":1},"Workshop card creates a persistent town order")
		data.jobs.orders.tools=-1
		check(Save.decode(data,w.config).is_empty(),"negative order rejected")
		data.jobs.erase("orders")
		staged=Save.decode(data,w.config)
		check(not staged.is_empty() and staged.data.jobs.orders.is_empty(),"old saves start without orders")
		w._card_action("order_cancel")
		check(w.sim.job_board.orders.is_empty(),"order cancellation restores the previous policy")
		w.place_hero(station.point)
		station.accept_input("planks",1)
		station.accept_input("metal",1)
		w.sim.tick_stations(1.0)
		check(is_equal_approx(station.progress,1.0),"the hero works alone at a single-spot station")
	else:
		check(false,"Workshop fixture (%s)" % w.settlement.last_result)
	w.set_management(true,"faction")
	w._update_hud()
	check(w.faction_panel.hire_button.text=="Build a House" and w.faction_panel.hire_hint.visible,"People says a bed is missing (%s)" % w.faction_panel.hire_hint.text)
	w.faction_panel.hire_button.pressed.emit()
	check(w.hud.management_tab=="build" and w.strategy_panel.build_view=="homes","and the Hire button goes to the homes")
	w.set_management(true,"faction")
	for good in ["wood","planks","food"]:
		w.inventory.receive_worker(good,15)
	var home := w.settlement.nearest_valid_cell("house",Vector3(6,0,6))
	check(w.settlement.place("house",home,false),"hire fixture has a house")
	var housing = w.sim.housing
	for id in housing.house_ids():
		var house: Dictionary = housing.building_of(id)
		for good in housing.daily_need(house):
			housing.accept(id,good,housing.buffer_cap(house,good))
	housing.refresh()
	w._update_hud()
	var people := w.sim.workers.size()
	check(w.faction_panel.hire_button.text=="Hire · 4 food" and not w.faction_panel.hire_button.disabled,"People enables hiring for a supplied bed")
	w.faction_panel.hire_button.pressed.emit()
	check(w.sim.workers.size()==people+1 and w.recruits.size()==people+1,"People adds a visible recruit")
	w.queue_free()
	await process_frame

## Whatever holds a skill back, the button says it.
func _words_for_every_block(panel) -> void:
	var row := {"tier":3,"learned":false,"twin":false,"holds":[],"words":"First: Steel","block":""}
	var said := {}
	for block in ["","link","goods"]:
		row.block=block
		var say: Array = panel.button_text(row)
		said[block]=say
		check(say[0]!="" and say[1]==(block==""), "block '%s' reads '%s'" % [block,say[0]])
	check(said.link[0]=="First: Steel", "and in plain words")

## The hero walks through buildings, which turn see-through; a save made inside one loads in place.
func _inside_a_building() -> void:
	Save.clear(SAVE_PATH)
	var w := MAIN.instantiate() as World
	w.save_path=SAVE_PATH
	root.add_child(w)
	w.autosave_enabled=false
	w.set_physics_process(false)
	w.player.set_physics_process(false)
	w.close_guide()
	for good in w.settlement.cost("shelter"):
		w.inventory.receive_worker(good,int(w.settlement.cost("shelter")[good]))
	check(w.settlement.place("shelter",w.settlement.nearest_valid_cell("shelter",Vector3(8,0,6)),false),"fixture: a building")
	w._rebuild_buildings()
	w.sim.sync_stations()
	w.sim.housing.refresh()
	var inside: Vector2 = w.settlement.buildings[0].rect.get_center()
	w.place_hero(Vector3(inside.x,0.8,inside.y))
	var mesh: MeshInstance3D = w.building_root.get_child(0).find_children("*","MeshInstance3D",true,false)[-1]
	var before := [mesh.material_override,mesh.get_active_material(0)]
	w.see_through.follow(w.player.global_position,false)
	check([mesh.material_override,mesh.get_active_material(0)]!=before,"the building around the hero is see-through")
	w.see_through.follow(w.player.global_position,true)
	check([mesh.material_override,mesh.get_active_material(0)]==before,"and solid again on the Map")
	check(w.save_checkpoint(SAVE_PATH) and w.load_checkpoint(SAVE_PATH),"a save inside a building loads")
	check(Vector2(w.sim.hero.position.x,w.sim.hero.position.z).distance_to(inside)<0.01,"with the hero where he stood")
	w.queue_free()
	Save.clear(SAVE_PATH)
	await process_frame

func _inventory_controls() -> void:
	Save.clear(SAVE_PATH)
	var w := MAIN.instantiate() as World
	w.save_path=SAVE_PATH
	root.add_child(w)
	w.autosave_enabled=false
	w.set_physics_process(false)
	w.player.set_physics_process(false)
	w.close_guide()
	w.inventory.receive_worker("wood",20)
	w.inventory.accept_cargo({"planks":7})
	w.sim.hero_fetch={"planks":4}
	var h=w.hud
	h.open_inventory("stock","wood")
	check(h.inventory_open() and h.inventory_good=="wood","the stock pop-up opens on a good")
	check(w._station_status({"state":"waiting_input","recipe_in":{"wood":2,"scrap":1},"input":{"wood":1,"scrap":1}}) == "needs 1 wood", "machine hint shows just the remaining ingredients")
	var near: Array = [["wood", "wood_0"], ["wood", "wood_1"], ["food", "food_0"], ["scrap", "scrap_0"]].map(func(row): return {"kind": row[0], "id": row[1]})
	var preview := w._gather_preview(near,3)
	check(preview.contains("+2 wood") and preview.contains("+1 food") and not preview.contains("scrap"), "the harvest preview respects bag space and harvest order")
	w.strategy.long_arms = true
	preview = w._gather_preview(near,5)
	check(preview.contains("+4 wood") and preview.contains("+1 food"), "with Long arms it says two from each (%s)" % preview)
	w.strategy.long_arms = false
	w.inventory.receive_worker("scrap",6)
	w._update_hud()
	h.inventory_max.pressed.emit()
	h.inventory_items.scrap.pressed.emit()
	check(h.inventory_good=="scrap" and h.inventory_amount.value==1 and h.inventory_items.scrap.button_pressed,"tapping a good resets Max and selects that good")
	h.inventory_items.wood.pressed.emit()
	check(h.inventory_meter.value==w.inventory.stock_total() and h.inventory_meter.max_value==w.inventory.storage_capacity,"inventory meter reflects physical stock")
	var before:=w.inventory.stock_of("wood")
	h.inventory_amount.value=2
	h.inventory_delete.pressed.emit()
	var dialog=w.get_node("ConfirmDiscard")
	check(dialog.visible and w.inventory.stock_of("wood")==before,"deletion requires confirmation")
	dialog.canceled.emit()
	await process_frame
	await process_frame
	check(w.inventory.stock_of("wood")==before,"cancel keeps the stock")
	h.inventory_delete.pressed.emit()
	w.get_node("ConfirmDiscard").confirmed.emit()
	await process_frame
	await process_frame
	check(w.inventory.stock_of("wood")==before-2,"delete takes exactly the selected quantity")
	h.inventory_tabs.cargo.pressed.emit()
	h.inventory_items.planks.pressed.emit()
	h.inventory_max.pressed.emit()
	check(h.inventory_good=="planks" and h.inventory_amount.value==3,"Max excludes reserved supplies")
	for frame in 3:
		await process_frame
	check(h.inventory_detail.size.y >= 15 and h.inventory_detail.text.contains("4 kept"), "the protected amount has a readable row (%s, %s)" % [h.inventory_detail.text, h.inventory_detail.size])
	h.inventory_delete.pressed.emit()
	w.get_node("ConfirmDiscard").confirmed.emit()
	h.inventory_requested.emit()
	check(w.inventory.cargo_snapshot().planks==4 and h.inventory_delete.disabled,"reserved station planks remain in the bag (%s, %s)" % [w.inventory.cargo_snapshot().planks,h.inventory_good])
	check(w.sim.apply({"cmd":"cache","action":"discard","source":"cargo","kind":"planks","amount":99}).moved==0,"direct discard also respects fetched goods")
	w.place_hero(Vector3(0,0.8,4))
	w.inventory.receive_worker("wood",w.inventory.free_storage())
	w._refresh_gather_view()
	w._update_hud()
	check(w.interaction.contains("no room anywhere"),"a full town says so (%s)" % w.interaction)
	w.inventory.storage_capacity = 400
	for good in w.inventory.KINDS:
		w.inventory.receive_worker(good, 5)
	h.inventory_tabs.stock.pressed.emit()
	w.display_profile.text_scale = 130
	w.apply_text_size()
	for frame in 4:
		await process_frame
	check(h.menu.get_global_rect().end.y < w.mobile.joystick.rest_center().y - w.mobile.joystick.RADIUS, "a full inventory stays above the joystick at 130%% text (%s, %s, joystick %s)" % [h.menu.get_global_rect(),h.inventory_scroll.size,w.mobile.joystick.rest_center()])
	h.close_menu()
	w.selection_card.show_card({"title":"Long card","lines":Array(range(50))})
	for frame in 4:
		await process_frame
	var card := w.selection_card
	check(card.scroll.get_v_scroll_bar().visible and card.get_global_rect().position.y >= h.top_panel.get_global_rect().end.y and card.get_global_rect().end.y <= h.tabs.get_global_rect().position.y, "tall cards scroll within the space between HUD and navigation")
	w.queue_free()
	await process_frame
	Save.clear(SAVE_PATH)

## Presentation pass (2026-12-20): a finished building, a worker's drop-off and a full store give feedback,
## and none of it changes the sim.
func shown(world, text: String) -> bool:
	for i in range(world.field_feedback.labels.size()):
		if world.field_feedback.remaining[i] > 0.0 and str(world.field_feedback.labels[i].text).contains(text):
			return true
	return false

func _feedback_moments() -> void:
	Save.clear(SAVE_PATH)
	var world := MAIN.instantiate() as World
	world.save_path = SAVE_PATH
	root.add_child(world)
	world.autosave_enabled = false
	world.close_guide()
	for i in range(5):
		await process_frame
	var sim: SimWorld = world.sim
	# A finished site: the event names where it stood, and its name floats up there.
	open(sim)
	var spot := Vector2i(-1, -1)
	for x in range(8, 16):
		for y in range(8, 16):
			if spot.x < 0 and sim.settlement.preview("shelter", Vector2i(x, y), false, [])["ok"]:
				spot = Vector2i(x, y)
	sim.apply({"cmd": "strategy", "action": "place", "id": "shelter", "cell": spot, "rotated": false})
	var sid: String = sim.site_ids()[0]
	var site = sim.sites[sid]
	for good in site.needs:
		site.delivered[good] = int(site.needs[good])
	site.work_done = site.work_total
	var stock_before: Dictionary = sim.inventory.stock_snapshot()
	sim.step()
	var event: Dictionary = {}
	for e in sim.events:
		if str(e.get("type")) == "site_completed":
			event = e
	check(event.get("point") is Vector3, "site_completed says where the building stood")
	world._apply_sim_events()
	check(shown(world, "Shelter built"), "a finished building's name floats up")
	# A worker storing a load: "+N wood" over them; the sim is only read.
	var w = sim.workers[0]
	world._show_worker_dropoffs()
	w.cargo_kind = "wood"
	w.cargo = 4
	world._show_worker_dropoffs()
	w.position = world.settlement.HQ
	check(world.settlement.holder_id_at(w.position) != "", "fixture: the worker stands at the HQ store")
	w.cargo = 0
	world._show_worker_dropoffs()
	check(shown(world, "+4 wood"), "a worker's drop-off shows +4 wood")
	# Full storage: the Storage view offers "Build more storage", which opens Build on the Store buildings.
	world.set_management(false)
	sim.inventory.storage_capacity = sim.inventory.stock_total()
	world.set_management(true, "facts")
	world.facts_panel.focus_storage()
	world._update_hud()
	await process_frame
	var more: Button = world.facts_panel.storage_box.find_child("BuildStorage", true, false)
	check(world.hud.management_tab == "facts" and more != null and more.is_visible_in_tree(), "full storage: the Storage view offers Build more storage")
	if more != null:
		more.pressed.emit()
	await process_frame
	check(world.management_open and world.hud.management_tab == "build" and world.strategy_panel.build_view == "store", "Build more storage opens Build on Store (%s %s)" % [world.hud.management_tab, world.strategy_panel.build_view])
	world.queue_free()
	Save.clear(SAVE_PATH)

## Owner (2026-12-20): "no limits ... outside of resource shortage or blueprints", "easier way to get blueprints
## and clearer". Any blueprint can be bought from its Build card with goods from storage; one-per-town caps are gone.
func _blueprints_at_hq() -> void:
	var sim := make(1)
	var town = sim.settlement
	check(not town.has_blueprint("farm") and town.blueprint_cost("farm") == {"wood": 20, "scrap": 10}, "the Farm blueprint has a storage price")
	var stock_before: Dictionary = sim.inventory.stock_snapshot()
	var poor := sim.apply({"cmd": "strategy", "action": "buy_blueprint", "id": "farm"})
	check(not poor.ok and str(poor.reason).contains("more in storage") and sim.inventory.stock_snapshot() == stock_before and not town.has_blueprint("farm"), "short of goods: no blueprint and nothing spent (%s)" % poor.reason)
	sim.inventory.receive_worker("wood", 30)
	sim.inventory.receive_worker("scrap", 30)
	sim.inventory.reserves["wood"] = int(sim.inventory.stock_of("wood")) - 10
	var guarded := sim.apply({"cmd": "strategy", "action": "buy_blueprint", "id": "farm"})
	check(not guarded.ok and not town.has_blueprint("farm"), "the protected reserve is never spent on a blueprint")
	sim.inventory.reserves["wood"] = 0
	var wood: int = sim.inventory.stock_of("wood")
	var scrap: int = sim.inventory.stock_of("scrap")
	var bought := sim.apply({"cmd": "strategy", "action": "buy_blueprint", "id": "farm"})
	check(bought.ok and town.has_blueprint("farm") and sim.inventory.stock_of("wood") == wood - 20 and sim.inventory.stock_of("scrap") == scrap - 10, "buying spends exactly the price and grants the blueprint")
	check(bought.events.any(func(e): return e.type == "blueprint_bought" and e.kind == "farm"), "the sim reports the purchase")
	var again := sim.apply({"cmd": "strategy", "action": "buy_blueprint", "id": "farm"})
	check(not again.ok and sim.inventory.stock_of("wood") == wood - 20, "a blueprint is bought once")
	check(not sim.apply({"cmd": "strategy", "action": "buy_blueprint", "id": "shelter"}).ok, "buildings without blueprints cannot be bought")
	for b in sim.config["content"]["buildings"]["buildings"]:
		check(int(b.get("max_count", 0)) == 0, "no one-per-town cap on %s" % b.id)
	# In the game (guided start, so blueprints are not handed out): tapping the locked card buys it.
	Save.clear(SAVE_PATH)
	var world := MAIN.instantiate() as World
	world.save_path = SAVE_PATH
	world.free_play = false
	root.add_child(world)
	world.autosave_enabled = false
	world.close_guide()
	for i in range(5):
		await process_frame
	world.sim.inventory.storage_capacity = 400
	world.sim.inventory.receive_worker("planks", 18)
	world.sim.inventory.receive_worker("scrap", 30)
	world.set_management(true, "build")
	world._update_hud()
	var sp = world.strategy_panel
	check(not world.settlement.has_blueprint("smelter") and sp.card_parts.smelter.why.text == "Buy the blueprint first:" and str(sp.card_parts.smelter.chips.get_meta("key", "")).contains("\"planks\": 12") and not sp.cards.smelter.disabled, "the Smelter card shows its blueprint price (%s)" % sp.card_parts.smelter.why.text)
	check(sp.card_parts.loom.why.text.begins_with("Buy the blueprint") and sp.card_parts.loom.chips.get_children().any(func(c): return (c.get_child(1) as Label).text.contains("/")) and sp.cards.loom.disabled, "an unaffordable blueprint says what is missing")
	sp.cards.smelter.pressed.emit()
	world._update_hud()
	check(world.settlement.has_blueprint("smelter") and world.inventory.stock_snapshot().get("planks", 0) == 8, "tapping the card buys the blueprint")
	check(not sp.card_parts.smelter.why.text.contains("lueprint") and str(sp.card_parts.smelter.chips.get_meta("key", "")).contains("\"planks\": 8"), "after buying, the card shows the building's own cost (%s)" % sp.card_parts.smelter.why.text)
	world.queue_free()
	Save.clear(SAVE_PATH)
