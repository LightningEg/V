extends SceneTree
const Build = preload("res://tests/build_helper.gd")
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Save=preload("res://scripts/core/session_save.gd")
const Autonomy=preload("res://scripts/systems/autonomy.gd")
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const Economy=preload("res://scripts/systems/faction_economy.gd")
const Config=preload("res://scripts/core/balance_config.gd")
var n:=0
var fail:=0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool,caption: String) -> void:
	n+=1
	if ok:
		print("PASS: ",caption)
	else:
		fail+=1
		printerr("FAIL: ",caption)
func world_new() -> World:
	var world:=MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	return world
func tick(world: World,count: int,delta: float=0.1) -> void:
	for i in range(count):
		world._tick_autonomy(delta)
func configure_producer(world: World) -> void:
	# M0-05: gathering takes 6 s per unit now, so a first load lands after the 45 s stall window of
	# the advance mode (see STATUS "Found while working"). This suite tests the autonomy rules, not
	# pace, so its workers keep the old 1 s gather interval.
	for w in world.sim.workers:
		w.interval = 1.0
	Build.stand_by(world.sim, [1, 2])
	world.faction_command("assign",0,"wood",1)
	world.faction_command("target",-1,"wood",24)
## Stage 2: a save's old repair / retreat fields are ignored, not trusted.
func malformed_repair(model: Autonomy,stock: Ledger) -> void:
	var old_fields:=model.snapshot()
	old_fields["repair"]="wood"
	old_fields["retreat"]=30
	var fresh:=Autonomy.new()
	check(fresh.restore(old_fields,stock) and not fresh.snapshot().has("repair") and not fresh.snapshot().has("retreat"),"old repair and withdrawal fields are ignored on restore")

func _run() -> void:
	var cfg:=Config.load_data()
	var stock:=Ledger.new(20,120,{"wood":32,"scrap":12,"food":8})
	stock.reserves=cfg["economy"]["reserve"].duplicate()
	var econ:=Economy.new(stock,cfg)
	var model:=Autonomy.new()
	var orig:=stock.stock_snapshot()
	check(not model.step(10.0,econ,[]) and stock.stock_snapshot()==orig,"default disabled: no automatic spending")
	model.enabled=true
	check(not model.step(1.0,econ,[]) and stock.stock_snapshot()==orig and model.actions==0,"enabled with nothing to do changes nothing (Phase 2 M1: no market, so no buy/sell policies exist)")
	model.keep["wood"]=20
	malformed_repair(model,stock)
	var malformed:=model.snapshot()
	malformed["keep"]["wood"]=-1
	check(not Autonomy.new().restore(malformed,stock),"reject negative keep level")
	malformed=model.snapshot()
	malformed["modes"]={"wood":"sell"}
	malformed["spend_budget"]=3
	check(Autonomy.new().restore(malformed,stock),"legacy market fields are ignored, not trusted")
	malformed=model.snapshot()
	malformed["elapsed"]=INF
	check(not Autonomy.new().restore(malformed,stock),"reject nonfinite policy clock")

	var world:=world_new()
	check(world.boot_ok and not world.autonomy.enabled and world.autonomy.speed==1,"scene starts safe at 1x")
	check(world.autonomy_command("enabled","",1) and world.autonomy_command("keep","wood",10),"HQ policy controls")
	check(not world.autonomy_command("keep","wood",-1) and not world.autonomy_command("budget","",101) and not world.autonomy_command("mode","wood",2) and not world.autonomy_command("gold_floor","",5),"reject out-of-range settings and the removed market controls")
	# Stage 2: the repair and withdrawal policies are gone (no gate, no raids).
	check(not world.autonomy_command("repair","",1) and not world.autonomy_command("retreat","",1),"the removed repair and withdrawal policies are refused")
	world.place_hero(Vector3(0,0.8,12))
	check(not world.autonomy_command("keep","wood",30),"policy configuration only at safe HQ")
	world.player.reset_position()
	world.autonomy_command("enabled","",0)
	world.autonomy_command("keep","scrap",20)
	var path:="user://p5-regression.dat"
	Save.clear(path)
	check(world.save_checkpoint(path),"current-schema save with configured policies")
	var data:=Save.capture(world)
	var staged:=Save.decode(data,cfg)
	check(not staged.is_empty() and staged["autonomy"].snapshot()==world.autonomy.snapshot(),"policy settings and counters roundtrip")
	var old:=data.duplicate(true)
	old["schema"]=2
	old.erase("autonomy")
	var migration:=Save.decode(old,cfg)
	check(not migration.is_empty() and migration["data"]["schema"]==Save.VERSION and not migration["autonomy"].enabled and migration["inventory"].stock_snapshot()==data["ledger"]["stock"] and migration["risk"].snapshot()==data["threats"],"schema 2 migration keeps ledger and risk; new policies off")
	var invalid:=data.duplicate(true)
	invalid["autonomy"]["keep"]["wood"]=999999
	check(Save.decode(invalid,cfg).is_empty(),"invalid policy cannot replace valid save")

	var normal:=world_new()
	var accelerated:=world_new()
	configure_producer(normal)
	configure_producer(accelerated)
	accelerated.cycle_observation_speed()
	check(accelerated.autonomy.speed==2,"cycle to 2x")
	accelerated.cycle_observation_speed()
	check(accelerated.autonomy.speed==4,"cycle to 4x")
	tick(normal,400)
	tick(accelerated,100)
	check(normal.inventory.stock_snapshot()==accelerated.inventory.stock_snapshot() and normal.recruits[0].position.is_equal_approx(accelerated.recruits[0].position) and normal.recruits[0].cargo==accelerated.recruits[0].cargo,"4x equals repeated identical worker steps")
	check(normal.risk.serial==0 and accelerated.risk.serial==0 and accelerated.hp==100,"accelerating safe settlement cannot create threats")
	accelerated.set_management(true)
	check(accelerated.autonomy.speed==1,"opening management cancels acceleration")
	accelerated.set_management(false)
	accelerated.cycle_observation_speed()
	accelerated.player.touch_intent=Vector2.RIGHT
	accelerated._physics_process(0.1)
	check(accelerated.autonomy.speed==1,"manual touch intent cancels acceleration")
	accelerated.player.touch_intent=Vector2.ZERO
	accelerated.cycle_observation_speed()
	accelerated.toggle_pause()
	check(accelerated.autonomy.speed==1,"pause cancels acceleration")
	accelerated.toggle_pause()
	accelerated.place_hero(Vector3(10,0.8,-10))
	# Stage 2: combat is a running clearing (fixture state; not stepped here).
	accelerated.sim.clearing.state="fighting"
	check(accelerated.encounter_active,"a running clearing counts as accepted combat")
	accelerated.cycle_observation_speed()
	check(accelerated.autonomy.speed==1,"no speed increase during accepted combat")
	accelerated.cycle_observation_speed()
	check(accelerated.autonomy.speed==1,"combat remains 1x")
	accelerated.sim.clearing.state=""
	accelerated.player.reset_position()

	var goal_world:=world_new()
	configure_producer(goal_world)
	goal_world.set_management(true)
	check(goal_world.autonomy_command("advance","wood",20) and not goal_world.management_open and goal_world.autonomy.speed==4,"advance starts and closes menu")
	tick(goal_world,300)
	check(goal_world.paused_game and goal_world.autonomy.speed==1 and goal_world.autonomy.goal.is_empty() and goal_world.inventory.stock_snapshot()["wood"]>=20 and goal_world.autonomy.stop_reason=="Objective reached.","advance stops and pauses at stock goal")
	var frozen:=goal_world.inventory.stock_snapshot()
	tick(goal_world,100)
	check(goal_world.inventory.stock_snapshot()==frozen,"goal remains stable while paused")
	goal_world.toggle_pause()
	check(not goal_world.autonomy_command("advance","food",30) and goal_world.autonomy.stop_reason.contains("No available"),"advance declines impossible unstaffed stock goal")
	check(not goal_world.autonomy_command("advance","gold",50),"advance refuses the removed gold objective")
	check(not goal_world.autonomy_command("advance","wood",1) and goal_world.autonomy.stop_reason.contains("already"),"already met goal is not a run")
	check(not goal_world.autonomy_command("advance","gate",100),"the removed gate goal is refused")
	goal_world.faction_command("target",-1,"wood",80)
	goal_world.faction_command("target",-1,"scrap",80)
	check(not goal_world.autonomy_command("advance","targets",0) and goal_world.autonomy.stop_reason.contains("exceed"),"infeasible combined targets stop immediately")
	goal_world.faction_command("target",-1,"wood",60)
	goal_world.faction_command("target",-1,"scrap",22)
	check(goal_world.autonomy_command("advance","wood",60),"valid longer stock goal starts")
	goal_world.autonomy.run_elapsed=119.95
	goal_world._tick_autonomy(0.1)
	check(goal_world.paused_game and goal_world.autonomy.stop_reason.contains("limit"),"hard simulation budget enforced")
	goal_world.toggle_pause()
	check(goal_world.autonomy_command("advance","wood",60),"new run after explicit resume")
	goal_world.autonomy.stall_elapsed=44.99
	goal_world._tick_autonomy(0.1)
	check(goal_world.paused_game and goal_world.autonomy.stop_reason.contains("No objective progress"),"stall limit stops lack of progress")
	goal_world.toggle_pause()
	check(goal_world.autonomy_command("advance","wood",60),"run for save test")
	check(goal_world.save_checkpoint(path),"save while observation active")
	var restored:=world_new()
	check(restored.load_checkpoint(path) and restored.paused_game and restored.autonomy.speed==1 and restored.autonomy.goal.is_empty(),"load never resumes acceleration or elapsed offline production")
	Save.clear(path)

	var goals:=world_new()
	goals.autonomy_command("enabled","",1)
	goals.autonomy_command("keep","wood",10)
	goals.faction_command("target",-1,"wood",18)
	goals.faction_command("target",-1,"scrap",8)
	goals.faction_command("target",-1,"food",6)
	goals.faction_command("assign",0,"wood",1)
	check(goals.autonomy_command("advance","targets",0),"combined targets start with actual producer")
	tick(goals,300)
	check(goals.paused_game and goals.inventory.stock_snapshot()["wood"]>=18 and goals.inventory.stock_snapshot()["scrap"]>=8 and goals.inventory.stock_snapshot()["food"]>=6,"all production targets reached and paused")
	goals.toggle_pause()
	goals.faction_command("target",-1,"scrap",14)
	goals.faction_command("assign",1,"scrap",1)
	check(goals.autonomy_command("advance","scrap",11),"scrap objective starts with an actual scrap producer")
	tick(goals,120)
	check(goals.paused_game and int(goals.inventory.stock_snapshot()["scrap"])>=11,"scrap objective is met by gathering, never by purchase")

	for item in [world,normal,accelerated,goal_world,restored,goals]:
		item.queue_free()
	await process_frame
	print("P5 autonomy: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
