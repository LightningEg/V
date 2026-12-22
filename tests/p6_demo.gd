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
## Owner, 2026-12-17: nothing walks the hero to a place outside a fight. The journey walks like a
## player: the thumbstick (touch_intent) steers along a path, one waypoint at a time.
func target_of(world: World,kind: String) -> Vector3:
	if kind=="hq":
		return Layout.HQ_PAD
	var at: Vector3=world.settlement.destination(kind,world.sim.hero.position)
	return Vector3(at.x,at.y,at.z-0.3)
func path_to(world: World,target: Vector3) -> Array:
	return world.settlement.worker_path(world.sim.hero.position,target)
func steer(world: World,target: Vector3,frames_left: int) -> int:
	var route: Array=path_to(world,target)
	while frames_left>0 and not route.is_empty():
		var d: Vector3=route[0]-world.sim.hero.position
		d.y=0.0
		# Pass a corner loosely; ease into the last waypoint like a thumb slowing down.
		var last: bool=route.size()==1
		if d.length()<(0.2 if last else 0.45):
			route.pop_front()
			continue
		world.player.touch_intent=Vector2(d.x,d.z).normalized()*(clampf(d.length(),0.05,1.0) if last else 1.0)
		await physics_frame
		frames_left-=1
	world.player.touch_intent=Vector2.ZERO
	await frames(2)
	return frames_left
func walk(world: World,kind: String,max_frames: int=650) -> bool:
	var target:=target_of(world,kind)
	if path_to(world,target).is_empty():
		return false
	await steer(world,target,max_frames)
	return world.in_safe_zone() if kind=="hq" else world.player.position.distance_to(Settlement.GOALS.get(kind,Vector3(10,0,-6.5))+Vector3(0,world.player.position.y,0))<0.6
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
	# Owner, 2026-12-17: cargo is stored only by tapping Deposit on the pad.
	world._update_hud()
	if int(world.inventory.deposited_snapshot()[kind])!=before or not world.mobile.deposit_button.visible:
		return false
	world.mobile.deposit_button.pressed.emit()
	return int(world.inventory.deposited_snapshot()[kind])>=before+amount
func _run() -> void:
	var world:=MAIN.instantiate() as World
	root.add_child(world)
	await frames(5)
	check(world.boot_ok and world.player.get_node_or_null("Figure")!=null and world.has_node("HQDetails") and world.has_node("TerrainDetails/GroundFlecks"),"original demo art loads")
	var start:=world.inventory.stock_snapshot()
	check(start["wood"]==14 and start["scrap"]==10 and start["food"]==10 and world.inventory.stock_total()==38,"unmodified starting economy")
	var original:=Save.capture(world)
	check(world.open_guide(true) and world.paused_game and world.guide.visible,"first-session guide pauses world")
	await frames(15)
	check(Save.capture(world)==original and not world.mobile.joystick.enabled,"guide does not mutate gameplay state or allow motion")
	world.close_guide()
	check(not world.paused_game and world.mobile.joystick.enabled,"guide closes into playable world")
	check(not world.has_method("guide_to") and not world.guided_return,"no walk-to-a-place command outside a fight")
	await steer(world,target_of(world,"wood"),12)
	check(not world.encounter_active and world.player.position.distance_to(original["player"]["position"])<2.0 and world.player.position.distance_to(original["player"]["position"])>0.3,"the thumbstick moves the hero physically, no teleport or combat")
	var parked:=world.sim.hero.position # the figure eases into place behind it
	await frames(20)
	check(not world.guided_return and world.sim.hero.position==parked and world.player.position.distance_to(parked)<0.05,"releasing the thumbstick stops the hero: nothing walks it on")
	check(await walk(world,"hq"),"safe field return without combat")
	check(await acquire(world,"wood",12),"actual walk / gather / walk / deposit wood")
	check(await acquire(world,"scrap",8),"actual walk / gather / walk / deposit scrap")
	check(world.inventory.cargo_total()==0 and world.settlement.opening_complete(true),"opening deliveries physically achieved")
	# Finish any current trips and stand by before placing the depot.
	Build.stand_by(world.sim, [0, 1, 2])
	world.faction_command("target",-1,"wood",0)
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
	world._update_hud()
	await process_frame
	var stick=world.mobile.joystick
	# Above the bottom bar (the old point sat inside it; it only worked while a raid hid the bar).
	var left:=Vector2(70,stick.size.y-stick.bottom_inset-60)
	check(stick.begin_drag(4,left),"first finger starts joystick")
	stick.update_drag(4,left+Vector2(40,0))
	check(world.player.touch_intent.x>0.2,"joystick drag moves the hero's intent")
	stick.end_drag(4)
	check(world.player.touch_intent==Vector2.ZERO,"release movement clears intent")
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
