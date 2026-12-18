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
	Build.stand_by(world.sim, [0, 1, 2])
	world.faction_command("target", -1, "wood", 0)
	world.faction_command("target", -1, "scrap", 0)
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
func workers(world: World,seconds: float) -> void:
	for i in range(int(seconds*10)):
		world._tick_workers(0.1)
## Stage 2 (one combat): raids, the gate, the deaths budget and the Infected patrol are gone. This
## suite keeps the seeded opportunity sites (cache, survivor, trader), their finite one-time rewards,
## the peaceful baseline and the save checks that still apply.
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
	var start_stock:=world.inventory.stock_snapshot()
	workers(world,180)
	check(world.faction.healthy_count()==3 and world.risk.serial==0 and not world.encounter_active and world.inventory.stock_snapshot()==start_stock,"safe observation never starts threat or consumes reserves")
	check(opening(world),"starting resources to first claim without stock grants")
	# Seeded opportunities: exact finite cache, trade and rescue from world visits.
	world.place_hero(world.risk.sites[0]+Vector3(0,0.8,0))
	check(not world.visit_site(1),"cannot collect a different distant site")
	var old_cargo:=world.inventory.cargo_total()
	check(world.visit_site(0) and world.inventory.cargo_total()==old_cargo+10 and not world.visit_site(0),"finite cache collected exactly once")
	world.player.reset_position()
	world.deposit_and_recover()
	check(fund(world,{"food":4}),"food for the rescue from real gathering")
	world.place_hero(world.risk.sites[1]+Vector3(0,0.8,0))
	check(world.visit_site(1),"find survivor in field")
	check(world.visit_site(1) and world.faction.living_count()==4 and not world.visit_site(1),"rescue recruit once (a second tap at the site)")
	world.player.reset_position()
	var scrap_before:=int(world.inventory.stock_snapshot()["scrap"])
	check(fund(world,{"food":5}),"food for the trade from real gathering")
	scrap_before=int(world.inventory.stock_snapshot()["scrap"])
	world.place_hero(world.risk.sites[2]+Vector3(0,0.8,0))
	check(world.visit_site(2),"find trader in field")
	check(world.visit_site(2) and int(world.inventory.stock_snapshot()["scrap"])==scrap_before+4 and not world.visit_site(2),"finite barter offer is atomic and one-time")
	world.place_hero(world.risk.sites[3]+Vector3(0,0.8,0))
	check(not world.visit_site(3) and not world.risk.shown(3) and world.risk.site_state[3]=="done","the retired Infected patrol site offers nothing")
	world.player.reset_position()
	check(claim(world,Vector2i(1,0)),"further claims remain possible from gathered goods")
	# Legacy schema migration, corrupted records rejected.
	var legacy:=base.duplicate(true)
	legacy["schema"]=1
	legacy.erase("threats")
	legacy["faction"].erase("health")
	for worker in legacy["workers"]:
		worker.erase("health")
	var staged:=Save.decode(legacy,cfg)
	check(not staged.is_empty() and staged["data"]["schema"]==Save.VERSION and staged["faction"].healthy_count()==3 and staged["inventory"].stock_snapshot()==base["ledger"]["stock"],"P3.2 save migrates without resource changes")
	var invalid:=base.duplicate(true)
	invalid["threats"]["site_state"][3]="open"
	check(Save.decode(invalid,cfg).is_empty(),"a current save with the retired patrol slot open is rejected")
	invalid=base.duplicate(true)
	invalid["faction"]["health"][0]="dead"
	check(Save.decode(invalid,cfg).is_empty(),"invalid healthy floor rejected")
	world.queue_free()
	await process_frame
	print("P4 risk and coherence: ",n-failed,"/",n)
	quit(0 if failed==0 else 1)
