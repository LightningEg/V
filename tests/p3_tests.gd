extends SceneTree
const Build=preload("res://tests/build_helper.gd")
const Config=preload("res://scripts/core/balance_config.gd")
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const Strategy=preload("res://scripts/systems/strategy.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const World=preload("res://scripts/world/bootstrap_world.gd")
const MAIN=preload("res://scenes/main.tscn")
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
func funded(cfg: Dictionary) -> Ledger:
	var stock:=Ledger.new(20,1000,{"wood":180,"scrap":180,"food":20,"gold":50})
	stock.reserves=cfg["economy"]["reserve"].duplicate()
	return stock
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
	var ledger:=funded(cfg)
	var gear:=Strategy.new(ledger,cfg)
	var initial:=ledger.stock_total()
	check(not gear.buy("ranged",false,false) and ledger.stock_total()==initial,"workshop required before ranged; no debit")
	check(gear.buy("tool",false,false) and gear.gather_interval()<0.75 and gear.work_interval()==1.0,"personal upgrade benefits player not faction")
	check(gear.buy("logistics",false,false) and gear.work_interval()==0.75,"faction investment improves work cadence")
	check(not gear.buy("tool",false,false),"upgrade cannot repeat")
	check(gear.buy("hauler",false,false) and gear.equip_bag("hauler") and ledger.cargo_capacity==32 and gear.movement_speed()<5,"hauler trades speed and ammo for cargo")
	ledger.gather([{"id":"w","kind":"wood"}],25,1)
	check(not gear.equip_bag("standard") and ledger.cargo_total()==25,"cannot shrink bag below cargo")
	ledger.deposit()
	check(gear.equip_bag("standard"),"standard bag restored once cargo fits")
	check(gear.buy("ranged",true,false) and gear.equip_weapon("ranged"),"ranged unlock with workshop")
	check(gear.effective_weapon()=="melee","empty ranged weapon falls back to melee")
	for i in range(8):
		check(gear.craft_ammo(true),"craft whole recipe "+str(i))
	check(gear.magazine==6 and gear.reserve==18,"finite ammo capacities")
	var before:=ledger.stock_total()
	check(not gear.craft_ammo(true) and ledger.stock_total()==before,"overflow recipe rejected atomically")
	check(not gear.equip_bag("hauler"),"cannot switch to lower ammo reserve with excess")
	for i in range(24):
		check(gear.consume_attack(),"single round spent "+str(i))
	check(gear.magazine==0 and gear.reserve==0 and not gear.consume_attack(),"reload conserves rounds and fallback cannot spend negative ammo")
	check(gear.buy("armor",true,false) and gear.equip_armor(true) and gear.damage_taken(12)==9,"armor reduces damage")
	var town:=Settlement.new(ledger,cfg)
	check(town.owned.size()==1 and town.owned.has(Vector2i(1,1)),"start one section")
	check(town.footprint("depot",Vector2i(8,8),true).has(Vector2i(9,8)),"rotated footprint")
	before=ledger.stock_total()
	check(not town.place("depot",Vector2i(0,0),false) and ledger.stock_total()==before,"unowned placement rejected without debit")
	check(not town.place("guard_post",Vector2i(11,10),false),"HQ protected")
	check(not town.claim(Vector2i(2,2),true),"diagonal claim rejected")
	check(not town.claim(Vector2i(2,1),true),"achievement gate")
	check(not town.place("depot",Vector2i(8,8),false),"food cluster protected")
	var site:=Vector2i(8,10)
	var cap:=ledger.storage_capacity
	check(town.place("depot",site,false),"valid depot placement: "+town.last_result)
	check(ledger.storage_capacity==cap+40 and town.occupied.size()==2,"depot capacity and occupancy")
	check(not town.place("guard_post",site,false),"overlap rejected")
	var from:=Vector3(-9.65,0,3.5)
	check(town.route_length(from,town.deposit_route(from))<=town.route_length(from,town.path(from,Settlement.HQ)),"nearest reachable depot route")
	ledger.gather([{"id":"w2","kind":"wood"}],12,1)
	ledger.gather([{"id":"s2","kind":"scrap"}],8,1)
	ledger.deposit()
	check(town.claim(Vector2i(0,1),true),"adjacent claim after objective and depot: "+town.last_result)
	check(town.owned.has(Vector2i(0,1)) and town.owned.size()==2,"claimed section persists in session")
	check(not town.claim(Vector2i(0,1),true),"cannot claim twice")
	check(town.place("guard_post",Vector2i(5,8),false),"build within newly claimed section: "+town.last_result)
	if town.has_building("guard_post"):
		var guard_access: Vector3=town.buildings.back()["access"]
		check(town.coverage(guard_access,gear.guard_radius())==1,"guard post coverage follows position")
	else:
		check(false,"guard post coverage unavailable")
	check(not town.place("depot",Vector2i(6,14),false),"placement cannot obstruct the wood gathering approach")
	check(town.place("depot",Vector2i(5,14),false),"western depot for wood routing: "+town.last_result)
	check(town.route_length(from,town.deposit_route(from))<town.route_length(from,town.path(from,Settlement.HQ)),"well-placed depot strictly reduces transport distance")
	check(gear.buy("guard_training",true,true) and gear.guard_radius()==9,"military investment extends radius")
	check(not town.path(Settlement.HQ,Settlement.GOALS["scrap"]).is_empty(),"resource route remains connected")
	# Two equally priced first investments cannot both be bought with the same budget.
	var limited:=Ledger.new(20,80,{"wood":20,"scrap":14,"food":4,"gold":10})
	limited.reserves=cfg["economy"]["reserve"].duplicate()
	var personal:=Strategy.new(limited,cfg)
	check(personal.buy("tool",false,false) and not personal.buy("logistics",false,false),"personal opening spends shared budget")
	var limited2:=Ledger.new(20,80,{"wood":20,"scrap":14,"food":4,"gold":10})
	limited2.reserves=cfg["economy"]["reserve"].duplicate()
	var economy:=Strategy.new(limited2,cfg)
	check(economy.buy("logistics",false,false) and not economy.buy("tool",false,false),"faction opening spends same budget")

	var world:=MAIN.instantiate() as World
	root.add_child(world)
	await process_frame
	if not world.boot_ok:
		quit(1)
		return
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.inventory.storage_capacity=500
	world.inventory.receive_worker("wood",120)
	world.inventory.receive_worker("scrap",120)
	world.inventory.gather([{"id":"w","kind":"wood"}],12,1)
	world.inventory.gather([{"id":"s","kind":"scrap"}],8,1)
	world.deposit_and_recover()
	world.faction_command("assign",0,"wood",1)
	check(Build.place(world,"depot",Vector2i(8,10),false),"scene builds physical depot: "+world.settlement.last_result)
	check(world.building_root.get_child_count()>0,"building rendered with collider")
	check(Build.place(world,"workshop",Vector2i(8,14),true),"scene builds workshop: "+world.settlement.last_result)
	check(world.strategy_command("upgrade","ranged"),"scene unlocks ranged")
	check(world.strategy_command("equip","ranged") and craft_at_bench(world),"scene equips and crafts ammo at the bench")
	world.place_hero(Vector3(10,0.8,-10))
	world.begin_encounter()
	world.walkers[0].place(Vector3(9.6,0,-13))
	world.walkers[1].place(Vector3(10.4,0,-13))
	world.walkers[2].place(Vector3(13,0,-8.4))
	world.player.face(Vector3.FORWARD)
	var rounds:=world.strategy.magazine+world.strategy.reserve
	check(world.attack_once()==2 and world.strategy.magazine+world.strategy.reserve==rounds-1,"ranged multi-hit costs exactly one round")
	check(not world.strategy_command("craft","ammo"),"cannot craft during combat")
	world.end_encounter("test")
	world.player.reset_position()
	world.set_management(true)
	world.hud.management_tab="build"
	world._update_hud()
	check(world.strategy_panel.build_panel.visible,"mobile build tab visible at HQ")
	world.hud.management_tab="gear"
	world._update_hud()
	check(world.strategy_panel.gear_panel.visible and not world.strategy_panel.build_panel.visible,"mobile gear tab separates controls")
	world.set_management(false)
	var before_wood: int=world.inventory.stock_snapshot()["wood"]
	world.faction_command("target",-1,"wood",before_wood+8)
	for i in range(400):
		world._tick_workers(0.1)
	check(world.inventory.stock_snapshot()["wood"]>before_wood,"worker completes path around new buildings")
	world.queue_free()
	await process_frame
	print("P3 suite: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
