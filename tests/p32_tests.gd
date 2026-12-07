extends SceneTree
const Build=preload("res://tests/build_helper.gd")
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Config=preload("res://scripts/core/balance_config.gd")
const Save=preload("res://scripts/core/session_save.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const Economy=preload("res://scripts/systems/faction_economy.gd")
const Recruit=preload("res://scripts/actors/recruit.gd")
const Layout=preload("res://scripts/core/world_layout.gd")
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
	# Use actual gather and deposit methods at valid cluster positions, not stock grants.
	var positions={"wood":Vector3(-9.65,0.8,3.2),"scrap":Vector3(11.35,0.8,0.2),"food":Vector3(-9.65,0.8,-4.8)}
	var start:=int(world.inventory.stock_snapshot()[kind])
	var goal:=start+amount
	for trip in range(20):
		if int(world.inventory.stock_snapshot()[kind])>=goal:
			return true
		if world.inventory.free_storage()<=0:
			return false
		world.place_hero(positions[kind])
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
func fund_cost(world: World,cost: Dictionary) -> bool:
	for kind in ["wood","scrap","food"]:
		var need:=maxi(0,int(cost.get(kind,0))-world.inventory.available(kind))
		if need>0 and not gather(world,kind,need):
			return false
	return true
func opening(world: World,mode: String) -> bool:
	if mode=="recruitment":
		if not fund_cost(world,{"food":6}) or not world.faction_command("recruit",-1,"",1):
			return false
	if not gather(world,"wood",12) or not gather(world,"scrap",8):
		return false
	if not world.faction_command("assign",0,"wood",1):
		return false
	if mode in ["tool","logistics"]:
		if not world.strategy_command("upgrade",mode):
			return false
	if not fund_cost(world,world.settlement.cost("depot")):
		return false
	if not Build.place(world,"depot",Vector2i(8,10),false):
		return false
	return true
func run_workers(world: World,seconds: float) -> void:
	for i in range(int(seconds*10)):
		world._tick_workers(0.1)
## Crafting is a station: feed scrap into the ammo bench and stand at it so the hero operates it.
func craft_at_bench(world: World) -> bool:
	var bench = world.sim.stations[world.sim.station_ids()[0]]
	if not world.inventory.transact({"scrap":2},{}) or bench.accept_input("scrap",2)!=2:
		return false
	world.place_hero(Vector3(bench.point.x,0.8,bench.point.z))
	for i in range(4):
		world._tick_workers(1.0)
	world.player.reset_position()
	return world.strategy.magazine+world.strategy.reserve>0
func _run() -> void:
	var cfg:=Config.load_data()
	if cfg.is_empty():
		quit(1)
		return
	for mode in ["tool","logistics","recruitment"]:
		var world:=make_world()
		check(world.boot_ok and opening(world,mode),"starting stock → "+mode+" → depot, no grants")
		var before_gold:=world.inventory.gold()
		var cost:=world.settlement.cost("claim")
		var recovery:=before_gold<int(cost["gold"])
		if recovery:
			cost=world.faction.recovery_cost(cost)
		check(fund_cost(world,cost),"produce first claim materials: "+mode)
		var action: String="claim_recovery" if recovery else "claim"
		check(world.strategy_command(action,"claim",Vector2i(0,1)),"first claim reachable: "+mode+" · "+world.settlement.last_result)
		check(world.settlement.owned.size()==2 and world.faction.market_stage==1 and world.inventory.gold()==0,"claim spends existing gold only: "+mode)
		check(world.inventory.stock_snapshot()["wood"]>=10 and world.inventory.stock_snapshot()["scrap"]>=6 and world.inventory.stock_snapshot()["food"]>=4,"reserves intact: "+mode)
		print("PROGRESSION ",mode," stock=",world.inventory.stock_snapshot()," gold=",world.inventory.gold()," population=",world.recruits.size()," land=",world.settlement.owned.size())
		world.queue_free()
		await process_frame
	# Bad market sequence with finite stock. Same funded fixture as prior diagnostic, then demonstrate actual recovery and restock.
	var ledger:=Ledger.new(20,500,{"wood":140,"scrap":140,"food":100,"gold":10})
	ledger.reserves=cfg["economy"]["reserve"].duplicate()
	var econ:=Economy.new(ledger,cfg)
	var town:=Settlement.new(ledger,cfg)
	econ.complete_contract()
	for kind in Ledger.KINDS:
		econ.trade(kind,"sell",10)
		econ.trade(kind,"buy",10)
	econ.recruit()
	check(ledger.gold()==0 and econ.sell_left.values().all(func(v):return v==0),"exhaust every ordinary gold source")
	check(econ.recruit(true)>=0 and ledger.gold()==0,"recovery recruitment does not mint gold")
	check(town.place("depot",Vector2i(8,10),false),"recovery fixture depot")
	ledger.gather([{"id":"w","kind":"wood"}],12,1)
	ledger.gather([{"id":"s","kind":"scrap"}],8,1)
	ledger.deposit()
	var payment:=econ.recovery_cost(town.cost("claim"))
	var bad:=payment.duplicate()
	bad["wood"]-=1
	check(not town.claim(Vector2i(0,1),true,bad),"forged recovery rejected")
	check(town.claim(Vector2i(0,1),true,payment) and ledger.gold()==0,"claim recovered after all finite income exhausted")
	econ.on_claim(town.owned.size())
	check(econ.sell_left["wood"]==5,"new territory unlocks finite offers")
	econ.trade("wood","sell",1)
	econ.on_claim(town.owned.size())
	check(econ.sell_left["wood"]==4,"same territory cannot refresh market twice")
	check(town.regional_factor("wood")==0.85 and town.regional_factor("scrap")==1.0,"regional specialization only affects intended work")
	check(not town.place("depot",Vector2i(8,14),false),"second depot in same section blocked")
	# Real dynamic route segments and actor travel, not a vacuous all() on an empty route.
	var from:=Vector3(10,0,-6.5)
	var route:=town.worker_path(from,Vector3(10,0,-16.5))
	var clear:=not route.is_empty()
	for p in route:
		clear=clear and town.segment_clear(from,p,town.worker_nav) and not Layout.inside_arena(p)
		from=p
	check(clear,"nonempty worker route avoids arena along every segment")

	var world:=make_world()
	check(opening(world,"none"),"opening for production and persistence")
	world.faction_command("target",-1,"wood",32)
	world.faction_command("target",-1,"scrap",24)
	world.faction_command("target",-1,"food",10)
	world.faction_command("assign",1,"wood",1)
	world.faction_command("assign",2,"wood",1)
	run_workers(world,150)
	check(world.inventory.stock_snapshot()["wood"]==32 and world.recruits.all(func(r):return r.cargo==0),"three workers respect one shared stock target")
	var before: int=world.inventory.stock_snapshot()["wood"]
	run_workers(world,60)
	check(world.inventory.stock_snapshot()["wood"]==before,"no pointless production after target")
	world.faction_command("sell",-1,"wood",5)
	run_workers(world,100)
	check(world.inventory.stock_snapshot()["wood"]==32,"production resumes after stock falls")
	world.faction_command("target",-1,"wood",0)
	run_workers(world,30)
	check(world.inventory.stock_snapshot()["wood"]==32,"zero target pauses production without consuming resources")
	check(fund_cost(world,world.settlement.cost("guard_post")) and Build.place(world,"guard_post",Vector2i(14,15),false),"guard post built")
	var key:=world.settlement.post_key(Vector2i(14,15))
	check(world.ready_coverage(world.settlement.post_position(key))==0,"empty structure has zero actual protection")
	check(world.faction_command("guard",0,key,1),"assign specific guard")
	check(not world.faction_command("guard",1,key,1),"exclusive post occupancy")
	check(world.ready_guard_count()==0,"traveling guard not ready")
	run_workers(world,40)
	check(world.ready_guard_count()==1 and world.ready_coverage(world.settlement.post_position(key))==1,"arrived guard contributes actual coverage")
	check(world.strategy_command("demolish","",Vector2i(14,15)) and not world.faction.guard_posts.has(0),"demolition clears obsolete assignment")
	run_workers(world,30)
	check(world.recruits[0].state=="idle" and world.ready_guard_count()==0,"removed guard post does not leave phantom protection")
	# Use normal resource acquisition to fund territory and create a representative snapshot.
	check(fund_cost(world,world.settlement.cost("claim")) and world.strategy_command("claim","claim",Vector2i(0,1)),"claim for save fixture")
	check(fund_cost(world,world.settlement.cost("workshop")) and Build.place(world,"workshop",Vector2i(8,14),true),"workshop for save")
	check(fund_cost(world,world.strategy.cost("ranged")) and world.strategy_command("upgrade","ranged"),"ranged unlocked from actual gathered stock")
	check(world.strategy_command("equip","ranged") and fund_cost(world,{"scrap":2}) and craft_at_bench(world),"crafted rounds at the bench")
	world.strategy_command("store_ammo","ammo")
	world.faction_command("target",-1,"wood",50)
	run_workers(world,8)
	var path:="user://p32-regression.dat"
	Save.clear(path)
	var snap:=Save.capture(world)
	check(world.save_checkpoint(path),"atomic snapshot written")
	check(Save.read_raw(path)==snap,"serialized data exact roundtrip")
	var malformed:=snap.duplicate(true)
	malformed["ledger"]["gold"]=-1
	check(Save.decode(malformed,cfg).is_empty() and not Save.write(path,malformed,cfg),"invalid state rejected without replacing save")
	world.faction_command("target",-1,"wood",49)
	var snap2:=Save.capture(world)
	check(world.save_checkpoint(path),"second save retains previous valid backup")
	check(Save.read_raw(path+".bak")==snap and Save.read_raw(path)==snap2,"backup contains previous snapshot")
	var fresh:=make_world()
	check(fresh.load_checkpoint(path) and fresh.paused_game,"restore into new world paused")
	check(fresh.inventory.stock_snapshot()==snap2["ledger"]["stock"] and fresh.inventory.cargo_snapshot()==snap2["ledger"]["cargo"] and fresh.inventory.cache_snapshot()==snap2["ledger"]["cache"],"stock cargo cache exactly restored")
	check(fresh.strategy.ammo_locker==snap2["gear"]["locker"] and fresh.strategy.unlocked==snap2["gear"]["unlocked"] and fresh.settlement.owned.size()==2 and fresh.settlement.buildings.size()==2,"gear, buildings and land restored")
	check(fresh.faction.targets==snap2["faction"]["targets"] and fresh.faction.buy_left==snap2["faction"]["buy"] and fresh.faction.assignments==snap2["faction"]["assignments"],"targets, market and assignments restored")
	var same_cargo:=true
	for i in range(fresh.recruits.size()):
		same_cargo=same_cargo and fresh.recruits[i].cargo==snap2["workers"][i]["cargo"] and fresh.recruits[i].position==snap2["workers"][i]["position"]
	check(same_cargo,"worker cargo and physical positions restored")
	var broken:=FileAccess.open(path,FileAccess.WRITE)
	broken.store_string("torn write")
	broken.close()
	check(fresh.load_checkpoint(path) and fresh.faction.targets==snap["faction"]["targets"] and fresh.save_status.begins_with("Recovered"),"corrupt primary restores backup")
	check(Save.clear(path) and Save.read_best(path,cfg).is_empty(),"confirmed reset clears primary and backup")
	fresh.queue_free()
	await process_frame
	# Practice must never start itself or pay a repeatable reward.
	world.place_hero(Vector3(10,0.8,-10))
	for walker in world.walkers:
		walker.damage(999)
	check(not world.begin_encounter() and world.alive_count()==0,"cleared arena stays cleared until explicit practice")
	check(world.start_practice() and world.encounter_active and world.alive_count()==3,"opt-in practice restores enemies")
	check(not world.start_practice(),"cannot restart active practice")
	world.end_encounter("test")
	check(not world.practice_reward_earned,"no reward without completing unlocked training")
	world.queue_free()
	await process_frame
	print("P3.2 progression and save: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
