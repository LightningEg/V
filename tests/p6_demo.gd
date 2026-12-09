extends SceneTree
const Build=preload("res://tests/build_helper.gd")
const World=preload("res://scripts/world/bootstrap_world.gd")
const MAIN=preload("res://scenes/main.tscn")
const Save=preload("res://scripts/core/session_save.gd")
const Layout=preload("res://scripts/core/world_layout.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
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
func frames(count: int) -> void:
	for i in range(count):
		await physics_frame
func walk(world: World,kind: String,max_frames: int=650) -> bool:
	if not world.guide_to(kind):
		return false
	for i in range(max_frames):
		await physics_frame
		if not world.guided_return:
			return world.in_safe_zone() if kind=="hq" else world.player.position.distance_to(Settlement.GOALS.get(kind,Vector3(10,0,-6.5))+Vector3(0,world.player.position.y,0))<0.6
	return false
func acquire(world: World,kind: String,amount: int) -> bool:
	var before:=int(world.inventory.deposited_snapshot()[kind])
	if not await walk(world,kind):
		return false
	for i in range(420):
		await physics_frame
		if int(world.inventory.cargo_snapshot()[kind])>=amount:
			break
	if int(world.inventory.cargo_snapshot()[kind])<amount:
		return false
	if not await walk(world,"hq"):
		return false
	await frames(6)
	return int(world.inventory.deposited_snapshot()[kind])>=before+amount
func _run() -> void:
	var world:=MAIN.instantiate() as World
	root.add_child(world)
	await frames(5)
	check(world.boot_ok and world.player.get_node_or_null("Figure")!=null and world.has_node("HQDetails") and world.has_node("TerrainDetails/GroundFlecks"),"original demo art loads")
	var start:=world.inventory.stock_snapshot()
	check(start["wood"]==12 and start["scrap"]==8 and start["food"]==6 and world.inventory.stock_total()==26,"unmodified starting economy")
	var original:=Save.capture(world)
	check(world.open_guide(true) and world.paused_game and world.guide.visible,"first-session guide pauses world")
	await frames(15)
	check(Save.capture(world)==original and not world.mobile.joystick.enabled,"guide does not mutate gameplay state or allow motion")
	world.close_guide()
	check(not world.paused_game and world.mobile.joystick.enabled,"guide closes into playable world")
	check(world.guide_to("wood") and world.guided_return,"start physical wood route")
	await frames(12)
	check(not world.in_arena(world.player.position) and world.player.position.distance_to(original["player"]["position"])<2.0,"guide does not teleport or enter combat")
	await frames(40)
	world.player.touch_intent=Vector2(0,1)
	await frames(3)
	world.player.touch_intent=Vector2.ZERO
	await frames(3)
	check(not world.guided_return,"manual touch cancels route")
	check(await walk(world,"hq"),"safe field return without combat")
	check(await acquire(world,"wood",12),"actual walk / gather / walk / deposit wood")
	check(await acquire(world,"scrap",8),"actual walk / gather / walk / deposit scrap")
	check(world.inventory.cargo_total()==0 and world.settlement.opening_complete(true),"opening deliveries physically achieved")
	# M1-05: Unassigned people gather by days of cover. Nothing is wanted until the journey sets its targets
	# below, so they finish their trips and stay home instead of standing on the depot's footprint.
	for kind in ["wood","scrap","food"]:
		world.faction_command("target",-1,kind,0)
	await frames(1200)
	world.set_management(true)
	check(world.faction_command("assign",0,"wood",1),"assign first worker from management")
	check(Build.place(world,"depot",Vector2i(8,10)),"first depot from actual earned materials")
	# M0-05: gathering takes 6 s per unit now and the advance mode stops after 45 s without progress
	# (STATUS "Found while working"); this journey tests the opening flow, so its workers keep the
	# old 1 s gather interval.
	for w in world.sim.workers:
		w.interval = 1.0
	world.faction_command("assign",1,"scrap",1)
	world.faction_command("assign",2,"food",1)
	world.faction_command("target",-1,"wood",46)
	world.faction_command("target",-1,"scrap",30)
	world.faction_command("target",-1,"food",10)
	check(world.autonomy_command("advance","targets",0),"choose autonomous material objective")
	for i in range(2100):
		await physics_frame
		if world.paused_game:
			break
	check(world.paused_game and world.autonomy.stop_reason=="Objective reached.","real simulation reaches worker targets and pauses")
	if world.paused_game:
		world.toggle_pause()
	check(world.inventory.stock_snapshot()["wood"]>=46 and world.inventory.stock_snapshot()["scrap"]>=30,"production from actual worker trips")
	check(world.inventory.available("wood")>=30 and world.inventory.available("scrap")>=20 and world.inventory.available("food")>=6,"worker production alone funds the goods claim cost (Phase 2 M1: barter replaces the gold contract)")
	check(world.strategy_command("claim","claim",Vector2i(0,1)),"first claim from starting resources without grants")
	check(world.settlement.owned.size()==2 and world.risk.serial==0,"expansion never requires combat")
	check(world.autonomy_command("enabled","",1) and world.autonomy_command("keep","wood",10),"enable chosen policy")
	check(await walk(world,"nest"),"walk to safe nest approach")
	check(not Layout.inside_arena(world.player.position) and not world.encounter_active,"optional nest never auto-engages")
	Input.action_press("move_up")
	await frames(35)
	Input.action_release("move_up")
	await frames(2)
	check(Layout.inside_arena(world.player.position),"manual step into arena")
	check(world.begin_encounter(),"explicitly engage nest")
	check(not world.open_guide(),"guide does not interrupt combat")
	world.auto_melee=true
	# Actual pursuit, strike cooldown and hit logic; allow auto attack on nearby targets.
	for i in range(900):
		await physics_frame
		if not world.encounter_active:
			break
	check(world.nest_cleared,"first encounter cleared by actual automatic combat")
	if world.encounter_active:
		world.start_guided_return()
	if not world.in_safe_zone():
		check(await walk(world,"hq"),"physical return after optional nest")
	else:
		check(true,"returned safely after nest")
	check(world.start_raid(0),"explicit accepted raid after progression")
	check(world.risk.is_active(),"raid active")
	world._mobile_command("auto")
	check(not world.auto_melee,"mobile manual toggle also works during raid")
	world._update_hud()
	await process_frame
	var stick=world.mobile.joystick
	var left:=Vector2(70,stick.size.y-100)
	check(stick.begin_drag(4,left),"first finger starts joystick")
	stick.update_drag(4,left+Vector2(40,0))
	var button:=world.mobile.attack_button
	var right:=button.get_global_rect().get_center()
	check(world.mobile.touch_action(5,right,true) and world.touch_attack and world.player.touch_intent.x>0.2,"second finger attacks while joystick held")
	check(world.mobile.touch_action(5,right,false) and not world.touch_attack and world.player.touch_intent.x>0.2,"release attack leaves movement active")
	stick.end_drag(4)
	check(world.player.touch_intent==Vector2.ZERO,"release movement clears intent")
	# Retreat before contact: challenge resolves once, no auto-repeat.
	world.start_guided_return()
	await frames(4)
	check(not world.risk.is_active() and world.risk.raids[0]=="retreated" and world.risk.serial==1,"retreat closes accepted risk once")
	check(world.risk.gate_hp>=75 and world.faction.healthy_count()>=2,"loss safeguards still hold")
	for i in range(650):
		await physics_frame
		if not world.guided_return:
			break
	var path:="user://p6-demo-regression.dat"
	Save.clear(path)
	check(world.save_checkpoint(path),"complete demo progression saves")
	var state:=Save.capture(world)
	var fresh:=MAIN.instantiate() as World
	root.add_child(fresh)
	check(fresh.load_checkpoint(path) and fresh.paused_game,"complete demo restores paused")
	check(fresh.inventory.stock_snapshot()==state["ledger"]["stock"] and fresh.settlement.owned.size()==2 and fresh.risk.snapshot()==state["threats"] and fresh.autonomy.snapshot()==state["autonomy"],"progress, risk and policies conserved after restore")
	Save.clear(path)
	fresh.queue_free()
	world.queue_free()
	await process_frame
	print("P6 demo journey: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
