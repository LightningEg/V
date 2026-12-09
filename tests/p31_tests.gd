extends SceneTree
const Build=preload("res://tests/build_helper.gd")
const Config=preload("res://scripts/core/balance_config.gd")
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const Strategy=preload("res://scripts/systems/strategy.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Recruit=preload("res://scripts/actors/recruit.gd")
const Layout=preload("res://scripts/core/world_layout.gd")
const Economy=preload("res://scripts/systems/faction_economy.gd")
const World=preload("res://scripts/world/bootstrap_world.gd")
const MAIN=preload("res://scenes/main.tscn")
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
func _run() -> void:
	var cfg:=Config.load_data()
	var ledger:=Ledger.new(20,500,{"wood":150,"scrap":150,"food":10 })
	ledger.reserves=cfg["economy"]["reserve"].duplicate()
	var gear:=Strategy.new(ledger,cfg)
	check(gear.buy("ranged",true,false) and gear.equip_weapon("ranged"),"ranged available")
	check(gear.buy("hauler",false,false),"hauler available")
	for i in range(8):
		gear.craft_ammo(true)
	check(not gear.equip_bag("hauler"),"full ammo rejects reduced capacity")
	var ammo:=gear.magazine+gear.reserve
	check(gear.store_ammo() and gear.ammo_locker==ammo and gear.magazine+gear.reserve==0,"store all rounds without loss")
	check(gear.equip_bag("hauler") and gear.retrieve_ammo(),"switch and retrieve limited ammo")
	check(gear.magazine==6 and gear.reserve==9 and gear.ammo_locker==9,"locker + carried rounds conserved")
	check(not gear.retrieve_ammo(),"full ammo blocks retrieval")
	check(gear.store_ammo() and gear.equip_bag("standard") and gear.retrieve_ammo() and gear.ammo_locker==0 and gear.magazine+gear.reserve==ammo,"round trip conserves exact ammunition")
	var town:=Settlement.new(ledger,cfg)
	var safe_path:=town.worker_path(Vector3(10,0,-6.5),Vector3(10,0,-16.5))
	check(not safe_path.is_empty() and safe_path.all(func(p):return not Layout.inside_arena(p)),"worker route avoids optional arena")
	check(town.path(Settlement.HQ,Vector3(0,0,-2)).is_empty(),"blocked endpoint cannot silently become arrival")
	check(town.place("depot",Vector2i(8,10),false),"depot fixture: "+town.last_result)
	check(town.buildings.size()==1,"depot present")
	var cap:=ledger.storage_capacity
	var before:=ledger.stock_snapshot()
	check(town.demolish(Vector2i(8,11)),"demolition accepts any footprint cell")
	check(ledger.storage_capacity==cap-40 and town.buildings.is_empty() and town.occupied.is_empty(),"demolition removes occupancy and capacity")
	check(ledger.stock_snapshot()["wood"]==before["wood"]+6 and ledger.stock_snapshot()["scrap"]==before["scrap"]+3,"50% refund exact")
	check(not town.demolish(Vector2i(11,10)),"HQ cannot be demolished")
	check(not town.demolish(Vector2i(8,11)),"no repeated refund")
	check(town.place("depot",Vector2i(8,10),false),"rebuild on same cells")
	var entry: Vector3=town.buildings[0]["access"]
	var worker:=Recruit.new()
	worker.configure(0,cfg["workers"])
	worker.settlement=town
	root.add_child(worker)
	worker.sim.position=entry
	worker.position=entry
	worker.role="wood"
	worker.requested_role="unassigned"
	worker.state="blocked"
	worker.cargo=5
	worker.cargo_kind="wood"
	ledger.receive_worker("food",ledger.free_storage())
	var total:=ledger.stock_total()
	check(not town.demolish(Vector2i(8,10)) and ledger.stock_total()==total,"full depot removal rejected atomically")
	ledger.discard_surplus("food","stock",80)
	check(town.demolish(Vector2i(8,10)),"removal succeeds with capacity")
	before=ledger.stock_snapshot()
	worker.step(0.1,ledger)
	check(worker.cargo==5 and ledger.stock_snapshot()==before and worker.state=="returning","worker cannot remotely deposit at removed depot")
	for i in range(400):
		worker.step(0.1,ledger)
	check(worker.cargo==0 and worker.state in ["idle","waiting"] and worker.position.distance_to(worker.home)<0.25,"worker reroutes, deposits, returns home")
	check(ledger.stock_snapshot()["wood"]==before["wood"]+5,"worker cargo conserved")
	worker.queue_free()
	await process_frame
	# Phase 2 M1: the gold economic hole (and its recovery path) no longer exists;
	# recruiting is a plain goods transaction that never spends protected reserves.
	var poor:=Ledger.new(20,500,{"wood":100,"scrap":100,"food":100})
	poor.reserves=cfg["economy"]["reserve"].duplicate()
	var econ:=Economy.new(poor,cfg)
	var before_food:=int(poor.stock_snapshot()["food"])
	var recruited:=econ.recruit()
	check(recruited>=0 and int(poor.stock_snapshot()["food"])==before_food-int(cfg["workers"]["recruit_cost"]["food"]),"recruiting costs goods exactly")
	var drained:=Ledger.new(20,500,{"wood":5,"scrap":0,"food":5})
	drained.reserves=cfg["economy"]["reserve"].duplicate()
	var broke:=Economy.new(drained,cfg)
	check(broke.recruit()==-1 and drained.stock_snapshot()["food"]==5,"unaffordable recruit changes nothing")
	var world:=MAIN.instantiate() as World
	root.add_child(world)
	await process_frame
	if not world.boot_ok:
		quit(1)
		return
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.inventory.receive_worker("wood",18)
	world.inventory.receive_worker("scrap",10)
	world.inventory.gather([{"id":"w","kind":"wood"}],12,1)
	world.inventory.gather([{"id":"s","kind":"scrap"}],8,1)
	world.deposit_and_recover()
	world.faction_command("assign",0,"wood",1)
	check(Build.place(world,"depot",Vector2i(8,10),false),"scene depot built")
	check(world.strategy_command("demolish","",Vector2i(8,10)) and world.building_root.get_child_count()==0,"scene removes collider/label/entry")
	world.touch_attack=true
	world.end_encounter("test")
	check(not world.touch_attack,"no stuck attack after leaving encounter")
	world.queue_free()
	await process_frame
	print("P3.1 refinement: ",checks-failed,"/",checks)
	quit(0 if failed==0 else 1)
