extends SceneTree
const Config = preload("res://scripts/core/balance_config.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Economy = preload("res://scripts/systems/faction_economy.gd")
const Recruit = preload("res://scripts/actors/recruit.gd")
const World = preload("res://scripts/world/bootstrap_world.gd")
const MAIN = preload("res://scenes/main.tscn")
var checks := 0
var failed := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	checks += 1
	if ok:
		print("PASS: ",caption)
	else:
		failed += 1
		printerr("FAIL: ",caption)
func _run() -> void:
	var settings := Config.load_data()
	if settings.is_empty():
		quit(1)
		return
	var ledger := Ledger.new(20,80,settings["economy"]["initial"])
	ledger.reserves = settings["economy"]["reserve"].duplicate()
	var econ := Economy.new(ledger,settings)
	check(ledger.gold() == 10 and ledger.stock_total() == 26,"initial four-resource ledger")
	check(econ.recruited == 3 and econ.assignments.size() == 3,"three initial recruits")
	check(not econ.trade("wood","sell",3),"reserve blocks excessive sale")
	check(ledger.stock_snapshot()["wood"] == 12 and ledger.gold() == 10,"rejected transaction unchanged")
	check(econ.trade("wood","buy",2),"buy wood for gold")
	check(ledger.stock_snapshot()["wood"] == 14 and ledger.gold() == 4 and econ.buy_left["wood"] == 8,"purchase atomic and offer consumed")
	check(econ.trade("wood","sell",2),"sell same two units")
	check(ledger.stock_snapshot()["wood"] == 12 and ledger.gold() == 8,"buy/sell spread prevents profit")
	check(not econ.trade("scrap","buy",11),"finite offers enforced")
	check(not econ.trade("food","buy",0),"zero quantity rejected")
	check(not ledger.transact({"gold":-1},{}),"negative cost rejected")
	check(not ledger.transact({"gold":1.5},{}),"fractional amount rejected")
	check(not ledger.transact({},{"unknown":1}),"unknown resource rejected")
	check(econ.recruit() == -1,"recruitment cannot spend protected food")
	check(ledger.receive_worker("food",4) == 4,"worker production accepted")
	check(econ.recruit() == 3 and ledger.gold() == 0 and ledger.stock_snapshot()["food"] == 4,"recruitment atomic and reserves retained")
	check(econ.assign(0,"wood") and econ.first_assigned,"first gathering assignment recorded")
	check(not econ.assign(999,"guard"),"unknown worker rejected")
	check(not econ.complete_contract(),"contract requires surplus resources")
	ledger.receive_worker("wood",8)
	ledger.receive_worker("scrap",5)
	check(econ.complete_contract() and ledger.gold() == 28,"one-time contract pays gold")
	check(not econ.complete_contract() and ledger.gold() == 28,"contract cannot repeat")
	var full := Ledger.new(20,5,{"wood":5,"gold":100})
	check(not full.transact({"gold":3},{"wood":1}),"full storage blocks buy")
	check(not full.transact({"wood":1},{"gold":2}),"full treasury blocks sale")
	check(full.receive_worker("food",3) == 0,"worker retains cargo when full")

	var worker := Recruit.new()
	worker.configure(0,settings["workers"])
	root.add_child(worker)
	var flow := Ledger.new(20,80,{})
	worker.request_role("wood")
	check(worker.state == "outbound" and worker.cargo == 0,"worker starts physical travel")
	for i in range(400):
		worker.step(0.1,flow)
	check(flow.stock_snapshot()["wood"] >= 8,"worker automatically gathers and deposits repeatedly")
	check(flow.stock_snapshot()["food"] == 0,"worker produces assigned resource only")
	for i in range(600):
		worker.step(0.1,flow)
		if worker.cargo > 0:
			break
	var carried := worker.cargo
	check(carried > 0,"worker cargo exists before reassignment")
	var total := flow.stock_total() + worker.cargo
	worker.request_role("guard")
	check(worker.cargo == carried and worker.state == "returning","reassignment preserves cargo and returns")
	for i in range(600):
		worker.step(0.1,flow)
	check(worker.role == "guard" and worker.state == "guarding" and worker.cargo == 0,"guard role begins after deposit")
	check(flow.stock_total() == total,"no production or deletion during guard transition")
	var guard_stock := flow.stock_total()
	for i in range(100):
		worker.step(0.1,flow)
	check(flow.stock_total() == guard_stock,"guard never gathers")
	worker.queue_free()
	await process_frame
	var blocked_worker := Recruit.new()
	blocked_worker.configure(1,settings["workers"])
	root.add_child(blocked_worker)
	var small := Ledger.new(20,3,{"food":2})
	blocked_worker.request_role("wood")
	for i in range(450):
		blocked_worker.step(0.1,small)
	check(blocked_worker.state == "blocked" and blocked_worker.cargo == 7 and small.stock_total() == 3,"full stock blocks worker with conserved remainder")
	blocked_worker.request_role("guard")
	check(blocked_worker.cargo == 7 and blocked_worker.state == "blocked","blocked worker role change preserves cargo")
	small.discard_surplus("food","stock",2)
	small.discard_surplus("wood","stock",1)
	for i in range(30):
		blocked_worker.step(0.1,small)
	check(blocked_worker.cargo == 4 and small.stock_total() == 3,"free capacity resumes blocked deposit")
	# Use repeated explicit cache space creation (no cargo discarded).
	for i in range(3):
		small.cache_stock("wood",3)
		blocked_worker.step(0.1,small)
	for i in range(180):
		blocked_worker.step(0.1,small)
	check(blocked_worker.state == "guarding" and blocked_worker.cargo == 0 and small.stock_total()+small.cache_total() == 8,"blocked recruit recovers and becomes guard without cargo loss")
	blocked_worker.queue_free()
	await process_frame

	var world := MAIN.instantiate() as World
	root.add_child(world)
	await process_frame
	if not world.boot_ok:
		quit(1)
		return
	check(world.recruits.size() == 3 and world.faction_panel != null,"faction world and interface generated")
	check(world.faction_command("assign",0,"scrap",1),"HQ assignment command works")
	check(world.recruits[0].requested_role == "scrap","scene worker receives role")
	world.player.global_position = Vector3(10,0.8,-10)
	check(not world.faction_command("buy",-1,"wood",1),"market cannot be used in arena")
	world.player.reset_position()
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in range(500):
		for recruit in world.recruits:
			recruit.step(0.1,world.inventory)
	check(world.inventory.stock_snapshot()["scrap"] > 8,"scene worker increases shared HQ stock")
	check(world.inventory.deposited_snapshot()["scrap"] == 0,"worker deposits do not spoof player goal")
	world.queue_free()
	await process_frame
	print("P2 suite: ",checks-failed,"/",checks)
	quit(0 if failed == 0 else 1)
