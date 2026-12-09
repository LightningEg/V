extends SceneTree
const Build=preload("res://tests/build_helper.gd")
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Save=preload("res://scripts/core/session_save.gd")
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const Threats=preload("res://scripts/systems/threats.gd")
var checks:=0
var failed:=0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool,caption: String) -> void:
	checks+=1
	if ok:
		print("PASS: ",caption)
	else:
		failed+=1
		printerr("FAIL: ",caption)
func make_world() -> World:
	var world:=MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	return world
## Physical overflow: carry leftover cargo to each depot entry (the HQ pad only feeds the HQ).
func drop_overflow(world: World) -> void:
	for b in world.settlement.buildings:
		if world.inventory.cargo_total()==0:
			break
		if b["kind"]=="depot":
			world.place_hero(Vector3(b["access"].x,0.8,b["access"].z))
			world.deposit_and_recover()
	world.player.reset_position()
func gather(world: World,kind: String,amount: int) -> bool:
	var positions={"wood":Vector3(-9.65,0.8,3.2),"scrap":Vector3(11.35,0.8,0.2),"food":Vector3(-9.65,0.8,-4.8)}
	var goal:=int(world.inventory.stock_snapshot()[kind])+amount
	for trip in range(20):
		if int(world.inventory.stock_snapshot()[kind])>=goal:
			return true
		if world.inventory.free_storage()<=0:
			return false
		world.place_hero(world.gather_spot(kind))
		var desired:=mini(goal-int(world.inventory.stock_snapshot()[kind]),world.inventory.free_storage())
		for swing in range(20):
			if world.inventory.cargo_total()>=desired:
				break
			if world.gather_once()<=0:
				break
		world.player.reset_position()
		world.deposit_and_recover()
		drop_overflow(world)
		if world.inventory.cargo_total()>0:
			return false
	return int(world.inventory.stock_snapshot()[kind])>=goal
func fund(world: World,cost: Dictionary) -> bool:
	for kind in Ledger.KINDS:
		var need:=maxi(0,int(cost.get(kind,0))-world.inventory.available(kind))
		if need>0 and not gather(world,kind,need):
			return false
	return true
func claim(world: World,cell: Vector2i) -> bool:
	var cost:=world.settlement.cost("claim")
	return fund(world,cost) and world.strategy_command("claim","claim",cell)
func open_map(world: World) -> bool:
	if not (gather(world,"wood",12) and gather(world,"scrap",8) and world.faction_command("assign",0,"wood",1) and fund(world,world.settlement.cost("depot")) and Build.place(world,"depot",Vector2i(8,10))):
		return false
	world.faction_command("assign",0,"idle",1)
	return true
func clear_nest(world: World) -> bool:
	world.place_hero(Vector3(10,0.8,-10))
	if not world.begin_encounter():
		return false
	for walker in world.walkers:
		walker.place(Vector3(10+float(walker.get_index()-1)*0.6,0,-11.5))
	world.player.face(Vector3.FORWARD)
	for i in range(2):
		world.attack_cooldown=0
		world.attack_once()
	world.player.reset_position()
	world.deposit_and_recover()
	return world.nest_cleared
func workers(world: World,seconds: float) -> void:
	for i in range(int(seconds*10)):
		world._tick_workers(0.1)
func wave(world: World,seconds: float) -> void:
	for i in range(int(seconds*10)):
		if not world.risk.is_active() or world.paused_game:
			return
		world._tick_risk(0.1)
func _run() -> void:
	var world:=make_world()
	if not world.boot_ok:
		quit(1)
		return
	var target_sum:=0
	for kind in world.faction.targets:
		target_sum+=int(world.faction.targets[kind])
	check(world.inventory.storage_capacity-target_sum>=world.inventory.cargo_capacity,"default worker targets leave one standard backpack of headroom")
	check(open_map(world),"initial gather/assign/build without grants")
	var cells: Array[Vector2i]=[Vector2i(0,1),Vector2i(1,0),Vector2i(2,1),Vector2i(1,2),Vector2i(0,0),Vector2i(2,0),Vector2i(0,2),Vector2i(2,2)]
	for i in range(cells.size()):
		check(claim(world,cells[i]),"claim %d paid in gathered goods" % (i+1))
		check(world.settlement.owned.size()==i+2,"one milestone per owned section %d" % (i+1))
	check(world.settlement.owned.size()==9 and world.risk.serial==0 and world.faction.healthy_count()==3,"all land reachable without accepting any threat")
	check(world.resource_nodes.size()==9 and world.sim.resource_nodes.size()==world.sim.fields.order.size(),"claiming spawns no extra nodes (Phase 3: every node is generated once in sim.fields)")
	check(world.inventory.stock_snapshot()["wood"]>=10 and world.inventory.stock_snapshot()["scrap"]>=6 and world.inventory.stock_snapshot()["food"]>=4,"all claims preserve protected reserves")
	check(not world.settlement.preview("depot",Vector2i(7,12),true)["ok"],"cross-section footprint cannot bypass per-section limits")
	for i in range(3):
		check(world.debug_admit_survivor()>=0,"population expansion %d" % (i+1))
	check(world.faction.living_count()==6 and world.recruits.size()==6,"six survivors")
	# A worker changing resource must read the destination's production target,
	# not reuse the previous role's satisfied target.
	var scrap_goal:=int(world.inventory.stock_snapshot()["scrap"])+6
	world.faction_command("target",-1,"wood",0)
	world.faction_command("target",-1,"scrap",scrap_goal)
	world.faction_command("assign",0,"wood",1)
	workers(world,2)
	world.faction_command("assign",0,"scrap",1)
	workers(world,80)
	check(world.inventory.stock_snapshot()["scrap"]==scrap_goal,"role change honors new target")
	world.faction_command("assign",0,"idle",1)
	workers(world,30)
	check(clear_nest(world),"nest prerequisite cleared")
	for i in range(3):
		check(fund(world,{"wood":20,"scrap":15,"food":8}),"fund safe recovery supplies before raid %d" % (i+1))
		var exposure: Dictionary={}
		for kind in Ledger.RAW3:
			exposure[kind]=world.inventory.available(kind)
		if i==2:
			# Controlled cargo fixture: injured workers retain their actual carried units.
			world.recruits[3].cargo_kind="scrap"
			world.recruits[3].cargo=3
		check(world.start_raid(i,exposure),"accept finite raid %d" % (i+1))
		check(world.risk.active.get("exposure")==exposure,"accepted exposure recorded in wave %d" % (i+1))
		if i==0:
			var active_before:=world.risk.snapshot()
			world.toggle_pause()
			world._physics_process(10)
			check(world.risk.snapshot()==active_before,"pausing accepted raid has no hidden time or damage")
			world.toggle_pause()
			# Controlled late delivery after the displayed/accepted exposure.
			world.inventory.receive_worker("wood",12)
		var before:=world.inventory.stock_snapshot()
		wave(world,40)
		check(not world.risk.is_active() and world.risk.raids[i]=="lost","weak defense resolves wave %d" % (i+1))
		var bounded:=true
		for kind in Ledger.KINDS:
			var cap:=floori(float(exposure[kind])*0.2) if exposure.has(kind) else 0
			bounded=bounded and int(before[kind])-int(world.inventory.stock_snapshot()[kind])<=cap
		check(bounded and world.risk.last_loss.get("gate")==25,"loss cannot exceed accepted forecast %d" % (i+1))
		check(world.risk.deaths_cycle==mini(i+1,2) and world.faction.healthy_count()==5-i,"cumulative death budget and healthy count %d" % (i+1))
		var repair_kind: String="wood" if i==0 else "scrap"
		check(fund(world,world.risk.repair_cost(repair_kind)) and world.risk_command("repair_"+repair_kind),"independent repair route %d" % (i+1))
		if i==2:
			var injured: int=world.risk.last_loss["casualty"]
			check(world.risk.last_loss["status"]=="injured" and world.risk.deaths_total==2 and world.faction.injured_count()==1,"third failed raid injures rather than kills")
			check(injured==3 and world.recruits[injured].cargo==3 and not world.faction_command("assign",injured,"wood",1),"injured worker keeps cargo but cannot work")
			check(not world.risk_command("recover"),"untreated injury keeps recovery locked")
			check(fund(world,{"wood":5}) and world.risk_command("heal_wood",injured),"alternative injury treatment")
			var previous: int=world.inventory.stock_snapshot()["scrap"]
			# M1-01: Unassigned people gather, so nobody may gather scrap while the deposit is counted.
			for kind in ["wood","scrap","food"]:
				world.faction_command("target",-1,kind,0)
			workers(world,30)
			check(world.recruits[injured].cargo==0 and world.inventory.stock_snapshot()["scrap"]==previous+3,"treated worker deposits exactly conserved cargo")
		check(world.risk_command("recover"),"explicit recovery release %d" % (i+1))
	check(world.risk.deaths_total==2 and world.faction.living_count()==4 and world.faction.healthy_count()==4,"two deaths total without full replacement")
	check(not world.start_raid(0) and not world.start_raid(1) and not world.start_raid(2),"finite raid opportunities cannot repeat")
	var path:="user://coherence-test.dat"
	Save.clear(path)
	check(world.save_checkpoint(path),"full map, casualty history and recovery state save")
	var fresh:=make_world()
	check(fresh.load_checkpoint(path) and fresh.paused_game and fresh.settlement.owned.size()==9 and fresh.faction.health==world.faction.health and fresh.risk.snapshot()==world.risk.snapshot(),"full-map save restores all interdependent state")
	check(fresh.resource_nodes.size()==9 and fresh.sim.resource_nodes.size()==fresh.sim.fields.order.size() and fresh.sim.fields.snapshot()==world.sim.fields.snapshot() and fresh.recruits.size()==6,"restore spawns no duplicate nodes or recruits")
	Save.clear(path)
	fresh.queue_free()
	world.queue_free()
	await process_frame
	# Independent healthy-floor fixture; this is a controlled state, not a progression playthrough.
	var floor_world:=make_world()
	floor_world.settlement.owned[Vector2i(0,1)]=true
	floor_world.settlement.owned[Vector2i(1,0)]=true
	floor_world.settlement.owned[Vector2i(2,1)]=true
	floor_world.nest_cleared=true
	check(floor_world.start_raid(0),"floor fixture accepts first raid")
	wave(floor_world,40)
	check(floor_world.faction.healthy_count()==2,"first loss reaches floor")
	check(fund(floor_world,floor_world.risk.repair_cost("wood")) and floor_world.risk_command("repair_wood") and floor_world.risk_command("recover"),"floor recovery with safe gathering")
	check(floor_world.start_raid(1),"two survivors may still accept a voluntary raid")
	wave(floor_world,40)
	check(floor_world.faction.healthy_count()==2 and floor_world.risk.deaths_total==1 and floor_world.risk.last_loss["casualty"]==-1,"healthy floor blocks death and injury")
	floor_world.queue_free()
	await process_frame
	print("P0-P4 coherence audit: ",checks-failed,"/",checks)
	quit(0 if failed==0 else 1)
