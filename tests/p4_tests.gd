extends SceneTree
const Build=preload("res://tests/build_helper.gd")
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Config=preload("res://scripts/core/balance_config.gd")
const Save=preload("res://scripts/core/session_save.gd")
const Threats=preload("res://scripts/systems/threats.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Ledger=preload("res://scripts/core/slice_inventory.gd")
var n:=0
var failed:=0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool,caption: String) -> void:
	n+=1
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
	# M1-01: Unassigned people gather, so fixtures start with nothing to gather (targets 0); tests that
	# need production set their own targets.
	for kind in ["wood","scrap","food"]:
		world.faction_command("target",-1,kind,0)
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
func opening(world: World) -> bool:
	return gather(world,"wood",12) and gather(world,"scrap",8) and world.faction_command("assign",0,"wood",1) and fund(world,world.settlement.cost("depot")) and Build.place(world,"depot",Vector2i(8,10)) and claim(world,Vector2i(0,1))
func clear_nest(world: World) -> bool:
	world.place_hero(Vector3(10,0.8,-10))
	if not world.begin_encounter():
		return false
	for walker in world.walkers:
		walker.place(Vector3(10+float(walker.get_index()-1)*0.6,0,-11.5))
	world.player.face(Vector3.FORWARD)
	for i in range(2):
		world.attack_cooldown=0.0
		world.attack_once()
	world.player.reset_position()
	world.deposit_and_recover()
	return world.nest_cleared and world.alive_count()==0
func step_wave(world: World,seconds: float) -> void:
	for i in range(int(seconds*10.0)):
		if not world.risk.is_active():
			return
		world.attack_cooldown=maxf(0.0,world.attack_cooldown-0.1)
		world._tick_risk(0.1)
func workers(world: World,seconds: float) -> void:
	for i in range(int(seconds*10)):
		world._tick_workers(0.1)
func _run() -> void:
	var cfg:=Config.load_data()
	var world:=make_world()
	if not world.boot_ok:
		quit(1)
		return
	var base:=Save.capture(world)
	check(world.risk.sites.size()==4,"four finite physical opportunities")
	var other:=Threats.new(cfg)
	var layout:=Settlement.new(world.inventory,cfg)
	check(other.initialize_sites(layout,world.risk.seed_value) and other.sites==world.risk.sites,"same seed reproduces site positions")
	var variant:=Threats.new(cfg)
	check(variant.initialize_sites(layout,world.risk.seed_value+1) and variant.sites!=world.risk.sites,"different seed changes sites")
	check(not world.start_raid(0) and world.risk.serial==0,"raid unavailable before opening and nest")
	var start_stock:=world.inventory.stock_snapshot()
	workers(world,180)
	check(world.risk.gate_hp==100 and world.faction.healthy_count()==3 and world.risk.serial==0 and world.inventory.stock_snapshot()==start_stock,"safe observation never starts threat or consumes reserves")
	check(opening(world),"starting resources to first claim without stock grants")
	check(not world.start_raid(0),"first claim alone does not trigger retaliation")
	check(clear_nest(world),"clear nest using actual melee")
	check(world.risk.raid_available(0,world.settlement.owned.size(),world.faction.healthy_count()),"counterattack explicitly available")
	# Weak defense: leave all recruits at home; loss caps use exposed stock.
	world.faction_command("assign",0,"idle",1)
	workers(world,30)
	check(fund(world,{"wood":30,"scrap":20,"food":15}),"prepare exposed stock from real gathering")
	var before:=world.inventory.stock_snapshot()
	var cargo:=world.inventory.cargo_snapshot()
	var cache:=world.inventory.cache_snapshot()
	check(world.start_raid(0) and world.risk.is_active() and world.risk.serial==1,"explicit raid acceptance")
	check(not world.start_raid(0) and not world.faction_command("assign",0,"wood",1) and not world.strategy_command("upgrade","tool"),"no parallel risk or mid-raid management")
	check(world.risk.gate_hp==100,"warning itself applies no loss")
	# Suspend active threat, save, then restore into a new scene paused.
	step_wave(world,6)
	var wave:=world.risk.snapshot()
	var path:="user://p4-regression.dat"
	Save.clear(path)
	check(world.save_checkpoint(path),"active raid snapshot valid")
	var restored:=make_world()
	check(restored.load_checkpoint(path) and restored.paused_game and restored.risk.snapshot()==wave,"active raid restored paused with identical wave")
	var before_pause:=restored.risk.snapshot()
	restored._physics_process(20.0)
	check(restored.risk.snapshot()==before_pause,"paused restoration cannot advance raid")
	restored.queue_free()
	await process_frame
	step_wave(world,40)
	check(not world.risk.is_active() and world.risk.raids[0]=="lost" and world.risk.last_resolved==1,"weak unstaffed raid resolves exactly once")
	check(world.risk.gate_hp==75 and world.risk.last_loss["gate"]==25,"max gate damage 25")
	var bounded:=true
	for kind in Ledger.KINDS:
		bounded=bounded and int(before[kind])-int(world.inventory.stock_snapshot()[kind])<=floori((int(before[kind])-int(world.inventory.reserves[kind]))*0.2) and int(world.inventory.stock_snapshot()[kind])>=int(world.inventory.reserves[kind])
	check(bounded,"exposed loss bounded by per-kind 20%; reserves intact")
	check(world.inventory.cargo_snapshot()==cargo and world.inventory.cache_snapshot()==cache,"raid leaves cargo and cache untouched (no treasury exists any more)")
	check(world.faction.healthy_count()==2 and world.faction.living_count()==2 and world.risk.deaths_cycle==1 and world.risk.deaths_total==1,"one death, healthy floor two")
	var dead_id: int=world.risk.last_loss["casualty"]
	check(world.recruits[dead_id].health_status=="dead" and not world.recruits[dead_id].visible and not world.faction_command("assign",dead_id,"wood",1),"dead cannot work or defend")
	var resolved:=world.risk.snapshot()
	check(not world._finish_risk(false) and world.risk.snapshot()==resolved,"duplicate resolution cannot apply losses")
	workers(world,120)
	check(world.risk.snapshot()==resolved,"no follow-up loss after resolution")
	check(not world.start_raid(1) and not world.risk_command("recover"),"recovery lock prevents re-engagement")
	check(world.risk.repair_cost("wood")=={"wood":10} and world.risk.repair_cost("scrap")=={"scrap":10},"two independent instant repair routes")
	check(fund(world,world.risk.repair_cost("wood")) and world.risk_command("repair_wood") and world.risk.gate_hp==100,"repair using gathered wood")
	check(world.risk_command("recover") and world.risk.deaths_cycle==1,"incomplete replacement does not reset death budget")
	# Save completed loss. Verify stable slot replacement and no duplicate casualty on load.
	check(world.save_checkpoint(path),"resolved loss saved atomically")
	var loss_snap:=Save.capture(world)
	var resumed:=make_world()
	check(resumed.load_checkpoint(path) and resumed.faction.health==world.faction.health and resumed.risk.snapshot()==world.risk.snapshot(),"resolved loss persists across reload")
	check(not resumed._finish_risk(false),"restored resolved encounter cannot resolve again")
	resumed.queue_free()
	await process_frame
	check(world.debug_admit_survivor()==dead_id,"a new survivor takes the empty slot after a loss (no goods recruit any more)")
	check(world.faction.recruited==3 and world.faction.living_count()==3 and world.recruits[dead_id].health_status=="healthy","replacement reuses stable slot, no phantom worker")
	check(world.risk_command("recover") and world.risk.deaths_cycle==0,"full replacement restores casualty budget explicitly")
	# Seeded opportunities: exact finite cache, trade and rescue from world visits.
	world.place_hero(world.risk.sites[0]+Vector3(0,0.8,0))
	check(not world.visit_site(1),"cannot collect a different distant site")
	var old_cargo:=world.inventory.cargo_total()
	check(world.visit_site(0) and world.inventory.cargo_total()==old_cargo+10 and not world.visit_site(0),"finite cache collected exactly once")
	world.player.reset_position()
	world.deposit_and_recover()
	world.place_hero(world.risk.sites[1]+Vector3(0,0.8,0))
	check(world.visit_site(1),"find survivor in field")
	world.player.reset_position()
	check(fund(world,{"food":4}) and world.risk_command("site_reward",1) and world.faction.living_count()==4 and not world.risk_command("site_reward",1),"rescue recruit once")
	world.place_hero(world.risk.sites[2]+Vector3(0,0.8,0))
	check(world.visit_site(2),"find trader in field")
	world.player.reset_position()
	var scrap_before:=int(world.inventory.stock_snapshot()["scrap"])
	check(fund(world,{"food":5}) and world.risk_command("site_reward",2) and int(world.inventory.stock_snapshot()["scrap"])==scrap_before+4 and not world.risk_command("site_reward",2),"finite barter offer is atomic and one-time")
	world.place_hero(world.risk.sites[3]+Vector3(0,0.8,0))
	check(not world.visit_site(3) and world.visit_site(3,true),"patrol requires explicit acceptance")
	var before_patrol:=world.inventory.stock_snapshot()
	var before_gate:=world.risk.gate_hp
	world.place_hero(world.risk.sites[3]+Vector3(5.9,0.8,0))
	step_wave(world,1)
	check(not world.risk.is_active() and world.risk.site_state[3]=="spent" and world.risk.gate_hp==before_gate and world.inventory.stock_snapshot()==before_patrol,"patrol retreat cannot harm settlement")
	world.player.reset_position()
	# Additional claims remain possible from gathered goods.
	check(claim(world,Vector2i(1,0)) and claim(world,Vector2i(2,1)),"expand to second raid using existing recovery economy")
	# Build a real staffed north guard; only actual line-of-sight coverage contributes.
	var guard_cell:=Vector2i(13,7)
	check(fund(world,world.settlement.cost("guard_post")) and Build.place(world,"guard_post",guard_cell),"north guard post construction")
	var post:=world.settlement.post_key(guard_cell)
	check(world.faction_command("guard",0,post,1),"assign north post")
	check(world.ready_guard_count()==0,"traveling guard not ready")
	workers(world,40)
	check(world.ready_guard_count()==1 and world._risk_guards().size()==1,"staffed guard ready")
	check(world.start_raid(1),"second raid after recovery")
	world.auto_melee=false
	step_wave(world,10)
	var remaining:=world.risk.remaining_fraction() if world.risk.is_active() else 0.0
	check(remaining<1.0,"actual staffed guard damages approaching infected")
	if world.risk.is_active():
		# Finish via attacks in reach, not a free treasury grant.
		for unit in world.risk.active["units"]:
			if unit["hp"]>0:
				world.place_hero(unit["position"]+Vector3(0,0.8,1.2))
				world.player.face(Vector3.FORWARD)
				for j in range(2):
					world.attack_cooldown=0.0
					world._risk_attack(false)
		step_wave(world,0.5)
	check(not world.risk.is_active() and world.risk.raids[1]=="won","guard plus player wins actual wave")
	world.player.reset_position()
	var reward_before:=world.inventory.stock_total()
	var reward:Dictionary=world.risk.cfg["raid_rewards"][1]
	var reward_total:=0
	for kind in reward:
		reward_total+=int(reward[kind])
	check(world.risk_command("raid_reward",1) and world.inventory.stock_total()==reward_before+reward_total and not world.risk_command("raid_reward",1),"victory reward (goods) paid once")
	# Legacy schema migration, corrupted risk record rejection.
	var legacy:=base.duplicate(true)
	legacy["schema"]=1
	legacy.erase("threats")
	legacy.erase("nest_cleared")
	legacy["faction"].erase("health")
	for worker in legacy["workers"]:
		worker.erase("health")
	var staged:=Save.decode(legacy,cfg)
	check(not staged.is_empty() and staged["data"]["schema"]==Save.VERSION and staged["faction"].healthy_count()==3 and staged["risk"].gate_hp==100,"P3.2 save migrates without resource changes")
	var invalid:=loss_snap.duplicate(true)
	invalid["threats"]["gate"]=101
	check(Save.decode(invalid,cfg).is_empty(),"invalid gate cannot restore")
	invalid=loss_snap.duplicate(true)
	invalid["threats"]["deaths_cycle"]=3
	check(Save.decode(invalid,cfg).is_empty(),"invalid death budget rejected")
	invalid=loss_snap.duplicate(true)
	invalid["faction"]["health"][0]="dead"
	check(Save.decode(invalid,cfg).is_empty(),"invalid healthy floor rejected")
	Save.clear(path)
	world.queue_free()
	await process_frame
	print("P4 risk and coherence: ",n-failed,"/",n)
	quit(0 if failed==0 else 1)
