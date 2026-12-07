extends SceneTree
# Phase 2 M1: barter replaces gold. No currency anywhere in the sim, v7 saves migrate
# (leftover gold dropped, accepted owner-approved loss), recruiting and claiming use goods.
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Save=preload("res://scripts/core/session_save.gd")
const Ledger=preload("res://scripts/core/slice_inventory.gd")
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
func _run() -> void:
	var cfg:=Config.load_data()
	check(not cfg.is_empty(),"balance data loads without gold or market sections")
	check(not cfg.has("market") and not cfg["economy"].has("treasury_capacity") and not cfg["economy"]["initial"].has("gold"),"balance data has no currency keys")
	check(not Ledger.KINDS.has("gold") and Ledger.KINDS.size()==10,"ledger goods are the ten GDD goods (ammo lives in the locker)")
	var l:=Ledger.new(20,80,{"wood":10})
	check(not l.has_method("gold") and not l.transact({},{"gold":1}) and not l.transact({"gold":1},{}),"the ledger has no gold balance and rejects gold transactions")
	var world:=MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	check(world.boot_ok,"world boots")
	for command in [{"cmd":"faction","action":"buy","id":-1,"value":0,"quantity":1},{"cmd":"faction","action":"sell","id":-1,"value":0,"quantity":1},{"cmd":"faction","action":"contract","id":-1,"value":0,"quantity":1},{"cmd":"faction","action":"recruit_recovery","id":-1,"value":0,"quantity":1}]:
		check(not world.sim.apply(command)["ok"],"removed command rejected: "+str(command["action"]))
	var snap:=Save.capture(world)
	check(snap["schema"]==Save.VERSION and not snap["ledger"].has("gold") and not snap["faction"].has("buy") and not snap["faction"].has("contract"),"captured save is schema 8 with no gold or market fields")
	check(Save.decode(snap.duplicate(true),cfg)["data"]["schema"]==Save.VERSION,"schema 8 decodes")
	# Build a faithful v7 save: three goods, gold, market offers, contract.
	var v7:=snap.duplicate(true)
	v7["schema"]=7
	var old_kinds:=["wood","scrap","food"]
	for key in ["stock","cargo","cache","deposited"]:
		for kind in Ledger.KINDS:
			if not old_kinds.has(kind):
				v7["ledger"][key].erase(kind)
	for id in v7["ledger"]["holders"]:
		for kind in Ledger.KINDS:
			if not old_kinds.has(kind):
				v7["ledger"]["holders"][id]["stock"].erase(kind)
	v7["ledger"]["gold"]=37
	v7["faction"]["buy"]={"wood":10,"scrap":10,"food":10}
	v7["faction"]["sell"]={"wood":10,"scrap":10,"food":10}
	v7["faction"]["contract"]=true
	var migrated:=Save.decode(v7,cfg)
	check(not migrated.is_empty() and migrated["data"]["schema"]==Save.VERSION,"a v7 save with gold, offers and a contract migrates")
	if not migrated.is_empty():
		var inv: Ledger=migrated["inventory"]
		check(inv.stock_snapshot()==snap["ledger"]["stock"] and inv.stock_total()==world.inventory.stock_total(),"migration preserves every unit of stock; the new goods start at zero")
		check(not migrated["data"]["ledger"].has("gold") and not migrated["data"]["faction"].has("buy") and not migrated["data"]["faction"].has("sell") and not migrated["data"]["faction"].has("contract"),"leftover gold, offers and the contract are dropped")
	var tampered:=v7.duplicate(true)
	tampered["ledger"]["stock"]["wood"]=-5
	check(Save.decode(tampered,cfg).is_empty(),"a corrupt legacy save is still rejected")
	for version in [1,2,3,4,5,6]:
		check(Save.LEGACY_VERSIONS.has(version),"schema %d still migrates" % version)
	# Goods-only recruiting and claiming, atomically.
	var fresh:=MAIN.instantiate() as World
	root.add_child(fresh)
	fresh.set_physics_process(false)
	fresh.player.set_physics_process(false)
	var cost: Dictionary=cfg["workers"]["recruit_cost"]
	var before:=fresh.inventory.stock_total()
	check(not fresh.faction_command("recruit",-1,"",1) and fresh.inventory.stock_total()==before,"unaffordable recruit changes nothing")
	for kind in cost:
		fresh.inventory.receive_worker(kind,int(cost[kind])+int(fresh.inventory.reserves.get(kind,0)))
	var total:=fresh.inventory.stock_total()
	var paid:=0
	for kind in cost:
		paid+=int(cost[kind])
	check(fresh.faction_command("recruit",-1,"",1) and fresh.inventory.stock_total()==total-paid,"recruiting pays exactly its goods cost")
	# No currency identifier survives in runtime code.
	var offenders:PackedStringArray=[]
	for dir in ["res://scripts/sim","res://scripts/systems","res://scripts/core","res://scripts/ui","res://scripts/world"]:
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".gd"):
				continue
			var text:=FileAccess.get_file_as_string(dir+"/"+file)
			for token in ["gold()","treasury","buy_left","sell_left","complete_contract","recovery_cost","market_stage"]:
				if text.contains(token):
					offenders.append(file+":"+token)
	check(offenders.is_empty(),"no gold/treasury/market identifiers remain in runtime code "+str(offenders))
	world.queue_free()
	fresh.queue_free()
	await process_frame
	print("Barter and v8 migration: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
