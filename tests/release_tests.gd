extends SceneTree
const MAIN=preload("res://scenes/main.tscn")
const World=preload("res://scripts/world/bootstrap_world.gd")
const Ledger=preload("res://scripts/core/slice_inventory.gd")
const Config=preload("res://scripts/core/balance_config.gd")
const Economy=preload("res://scripts/systems/faction_economy.gd")
const Strategy=preload("res://scripts/systems/strategy.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Save=preload("res://scripts/core/session_save.gd")
const Profile=preload("res://scripts/view/display_profile.gd")
var n:=0
var fail:=0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool,label: String) -> void:
	n+=1
	if ok:
		print("PASS: ",label)
	else:
		fail+=1
		printerr("FAIL: ",label)
func model(cfg: Dictionary) -> Ledger:
	var l:=Ledger.new(20,80,cfg["economy"]["initial"])
	l.reserves=cfg["economy"]["reserve"].duplicate()
	return l
func state(l: Ledger) -> Array:
	return [l.stock_snapshot(),l.cargo_snapshot(),l.cache_snapshot(),l.deposited_snapshot()]
func invariant(l: Ledger) -> bool:
	if l.stock_total()>l.storage_capacity or l.cargo_total()>l.cargo_capacity or l.cache_total()>l.cache_capacity:
		return false
	for k in Ledger.KINDS:
		if l.stock_snapshot()[k]<int(l.reserves[k]) or l.cargo_snapshot()[k]<0 or l.cache_snapshot()[k]<0:
			return false
	return true
func fuzz(cfg: Dictionary) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=20261207
	var l:=model(cfg)
	var e:=Economy.new(l,cfg)
	var ok:=true
	var rejected:=0
	for i in range(12000):
		var k: String=Ledger.KINDS[rng.randi_range(0,2)]
		var q:=rng.randi_range(-3,25)
		var before:=state(l)
		var total:=l.stock_total()+l.cargo_total()+l.cache_total()
		match rng.randi_range(0,7):
			0:
				var gained:=l.gather([{"id":"a","kind":k},{"id":"a","kind":k}],q,3)
				ok=ok and l.stock_total()+l.cargo_total()+l.cache_total()==total+gained
			1:
				l.deposit()
				ok=ok and l.stock_total()+l.cargo_total()+l.cache_total()==total
			2:
				l.cache_stock(k,q)
				ok=ok and l.stock_total()+l.cargo_total()+l.cache_total()==total
			3:
				l.recover_cache(k,q)
				ok=ok and l.stock_total()+l.cargo_total()+l.cache_total()==total
			4:
				var discarded:=l.discard_surplus(k,"stock",q)
				ok=ok and l.stock_total()+l.cargo_total()+l.cache_total()==total-discarded
			5:
				# Phase 2 M1: gold and the market are gone; a currency transaction must be rejected untouched.
				if not l.transact({k:q},{"gold":q}):
					rejected+=1
					ok=ok and state(l)==before
				else:
					ok=false
			6:
				if not l.transact({k:q},{"planks":q}):
					rejected+=1
					ok=ok and state(l)==before
			7:
				var moved:=l.receive_worker(k,q)
				ok=ok and l.stock_total()+l.cargo_total()+l.cache_total()==total+moved
		ok=ok and invariant(l)
	check(ok and rejected>0,"12,000 deterministic mixed inventory operations preserve invariants")
	print("FUZZ operations=12000 rejected=",rejected)
	var before:=state(l)
	check(not l.transact({},{"wood":9223372036854775807,"scrap":9223372036854775807}) and state(l)==before,"huge rewards cannot overflow signed arithmetic")
	check(not l.accept_cargo({"wood":9223372036854775807,"scrap":9223372036854775807}) and state(l)==before,"huge cargo reward rejected atomically")
	check(l.bounded_loss(NAN,0.2).is_empty() and state(l)==before,"non-finite loss fraction rejected")
func fund(l: Ledger,cost: Dictionary) -> bool:
	for k in Ledger.KINDS:
		var need:=maxi(0,int(cost.get(k,0))-l.available(k))
		while need>0:
			var gain:=l.gather([{"id":"a","kind":k}],mini(need,l.cargo_capacity),1)
			if gain<=0 or l.deposit()!=gain:
				return false
			need-=gain
	return true
func balance(cfg: Dictionary) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=19770315
	var wins: Dictionary={"tool":0,"logistics":0,"recruitment":0,"hauler":0}
	var totals: Dictionary={"tool":0,"logistics":0,"recruitment":0,"hauler":0}
	# Model-level first-claim simulations, not 240 physical playthroughs.
	# Each case uses actual ledger, upgrades, claim payments in goods.
	var order:=["tool","logistics","recruitment","hauler"]
	for i in range(240):
		var mode: String=order[i%4]
		var l:=model(cfg)
		var e:=Economy.new(l,cfg)
		var gear:=Strategy.new(l,cfg)
		var town:=Settlement.new(l,cfg)
		l.gather([{"id":"wood","kind":"wood"}],12,1)
		l.gather([{"id":"scrap","kind":"scrap"}],8,1)
		l.deposit()
		e.assign(0,"wood")
		var success:=true
		if mode=="recruitment":
			success=fund(l,{"food":6,"wood":4}) and e.recruit()>=0
		else:
			success=fund(l,gear.cost(mode)) and gear.buy(mode,false,false)
		if success:
			success=fund(l,town.cost("depot")) and town.place("depot",Vector2i(8,10),false)
		var payment:=town.cost("claim")
		if success:
			success=fund(l,payment) and town.claim(Vector2i(0,1),true)
		totals[mode]+=1
		if success and invariant(l):
			wins[mode]+=1
	for k in order:
		print("BALANCE ",k," first_claim=",wins[k],"/",totals[k])
		check(wins[k]==totals[k],k+" reaches first claim in every one of 60 seeded model runs")
func endurance(w: World) -> void:
	var path:="user://release-endurance-test.dat"
	Save.clear(path)
	for id in range(3):
		w.faction_command("assign",id,Ledger.KINDS[id],1)
	w.faction_command("target",-1,"wood",28)
	w.faction_command("target",-1,"scrap",22)
	w.faction_command("target",-1,"food",10)
	w.autonomy_command("enabled","",1)
	w.autonomy_command("mode","wood",2)
	w.autonomy_command("keep","wood",20)
	var last: Dictionary={}
	var stable:=true
	# 20 minutes of simulated settlement activity at ordinary fixed physics
	# steps. Take 12 real validated checkpoints, no offline credit.
	for minute in range(20):
		for tick in range(3600):
			w._tick_autonomy(1.0/60.0)
		stable=stable and invariant(w.inventory) and w.risk.serial==0
		if minute%2==0 or minute==19:
			var snapshot:=Save.capture(w)
			stable=stable and Save.write(path,snapshot,w.config) and Save.read_raw(path)==snapshot
			last=snapshot
	check(stable and not last.is_empty(),"20 simulated minutes with real worker/policy steps and repeated valid checkpoints")
	check(w.risk.serial==0 and w.faction.healthy_count()==3,"long peaceful session cannot create threats")
	check(invariant(w.inventory),"long simulation keeps every ledger invariant (no market left to exhaust)")
	check(w.inventory.stock_snapshot()["wood"]==28 and w.inventory.stock_snapshot()["scrap"]==22 and w.inventory.stock_snapshot()["food"]==10,"worker targets stabilize after production reaches target")
	var staged:=Save.read_best(path,w.config)
	check(not staged.is_empty() and staged["data"]==last,"last valid session decodes exactly")
	# Simulate failure at first rename, with valid completed temp snapshot.
	Save.clear(path+".interrupted")
	var interrupted:=path+".interrupted"
	check(Save.write(interrupted+".tmp",last,w.config) and Save.has_checkpoint_files(interrupted),"interrupted first-write fixture")
	var recovered:=Save.read_best(interrupted,w.config)
	check(not recovered.is_empty() and recovered.get("recovered_temp",false) and recovered["data"]==last,"validated temp recovered when no committed save exists")
	var previous:=last.duplicate(true)
	previous["sound"]=not bool(previous["sound"])
	check(Save.write(interrupted,previous,w.config) and Save.read_best(interrupted,w.config)["data"]==previous,"temp cannot override committed primary")
	check(Save.read_raw(interrupted+".bak")==last,"recovered orphan preserved as backup on next commit")
	Save.clear(interrupted)
	Save.clear(path)

func _run() -> void:
	var cfg:=Config.load_data()
	fuzz(cfg)
	balance(cfg)
	var w:=MAIN.instantiate() as World
	root.add_child(w)
	w.set_physics_process(false)
	w.player.set_physics_process(false)
	check(w.boot_ok and w.baked_draw_reduction>0,"static geometry batches created")
	var original:=Save.capture(w)
	var path:="user://release-display-test.cfg"
	check(w.display_profile.choose("battery",w,path) and not w.get_node("Sun").shadow_enabled,"battery profile reduces shadow cost")
	check(w.display_profile.choose("detail",w,path) and w.get_node("Sun").shadow_enabled,"detail profile restores shadows")
	check(w.display_profile.choose("balanced",w,path) and not w.get_node("Sun").shadow_enabled and is_equal_approx(w._sun.light_energy,w.LookPass.SUN_ENERGY*w.LookPass.SUN_WITHOUT_SHADOWS),"balanced draws everything once: no sun shadows, a stronger sun")
	w.display_profile.plainer(w,true)
	check(not w.get_node("LookScatter").visible,"a slow phone gets the picture without grass")
	w.display_profile.plainer(w,false)
	w.hud.speed_line_command.emit()
	check(w.hud.speed_line.visible and w.hud.speed_line.line(41.6,20.0,9.0,12.0,w.get_node("FramePacer"),90,36).begins_with("42 FPS, lowest 20"),"the speed line can be turned on")
	w.hud.speed_line_command.emit()
	check(not w.hud.speed_line.visible,"and off")
	w.display_profile.choose("detail",w,path)
	var saved:=Profile.new()
	saved.load_setting(path)
	check(saved.mode=="detail" and not saved.choose("bad",w,path),"display profile persists and rejects unknown modes")
	check(Save.capture(w)==original,"display profiles do not mutate simulation snapshot")
	w.player.set_equipment("hauler","rifle","vest","boots")
	check(w.player._large_pack.visible and w.player._weapon=="rifle","loadout shows on the hero")
	w.player.set_equipment("standard","machete","","")
	check(not w.player._large_pack.visible and w.player._weapon=="machete","and comes off again")
	check(Save.capture(w)==original,"presentation cannot grant equipment")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var town:=w.settlement
	var exact:=true
	for grid in [town.nav,town.worker_nav]:
		# Phase A: the grid spans the valley (-16..79); its walls are the valley's edge.
		for x in range(-16,80):
			for y in range(-16,80):
				var p:=Vector2(x-23.5,y-23.5)
				var blocked:=x==-16 or x==79 or y==-16 or y==79
				for rect in grid.get_meta("blocks"):
					blocked=blocked or rect.grow(0.7).has_point(p)
				# M4-01 (63dabb5): on Relaxed the worker grid also avoids calm-nest
				# rings, radius + 0.5 m buffer, recorded in meta "calm_nests".
				var ring:=town.calm_nest_radius+0.5
				for center in grid.get_meta("calm_nests",[]):
					blocked=blocked or center.distance_squared_to(p)<=ring*ring
				exact=exact and grid.is_point_solid(Vector2i(x,y))==blocked
	check(exact,"optimized raster equals original for every grid cell")
	check(town.nav.get_meta("calm_nests",[]).is_empty() and not town.worker_nav.get_meta("calm_nests",[]).is_empty(),"calm-nest rings rasterised only into the worker grid")
	var route:=town.worker_path(Settlement.HQ,Settlement.GOALS["wood"])
	var repeat:=town.worker_path(Settlement.HQ,Settlement.GOALS["wood"])
	check(not route.is_empty() and route==repeat and town.worker_nav.get_meta("routes").size()>0,"bounded route cache deterministic")
	var old_grid:=town.worker_nav
	w.inventory.receive_worker("wood",25)
	w.inventory.receive_worker("scrap",15)
	check(town.place("depot",Vector2i(8,10),false) and town.worker_nav!=old_grid,"placement invalidates cached topology")
	var after:=town.worker_path(Settlement.HQ,Settlement.GOALS["wood"])
	var clear:=not after.is_empty()
	var prev:=Settlement.HQ
	for point in after:
		clear=clear and town.segment_clear(prev,point,town.worker_nav)
		prev=point
	check(clear,"post-construction cached route remains collision clear")
	var snapshot:=Save.capture(w)
	var save_path:="user://release-corruption-test.dat"
	Save.clear(save_path)
	# Restore layout fixture is legitimate: no direct edits to a saved ledger.
	check(Save.write(save_path,snapshot,w.config),"checkpoint valid after optimized topology")
	var corruptions:=0
	for field in ["stock","cargo","cache"]:
		var broken:=snapshot.duplicate(true)
		broken["ledger"][field]=-1
		if Save.decode(broken,w.config).is_empty() and not Save.write(save_path,broken,w.config):
			corruptions+=1
	check(corruptions==3 and Save.read_raw(save_path)==snapshot,"malformed saves cannot overwrite checkpoint")
	Save.clear(save_path)
	w.queue_free()
	await process_frame
	var session:=MAIN.instantiate() as World
	root.add_child(session)
	session.set_physics_process(false)
	session.player.set_physics_process(false)
	endurance(session)
	session.queue_free()
	await process_frame
	print("Release adversarial and balance: ",n-fail,"/",n)
	quit(0 if fail==0 else 1)
