extends SceneTree
const World = preload("res://scripts/world/bootstrap_world.gd")
const MAIN = preload("res://scenes/main.tscn")
var failed := 0
var checks := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	checks += 1
	if ok:
		print("PASS: ",caption)
	else:
		failed += 1
		printerr("FAIL: ",caption)
func frames(n: int) -> void:
	for i in range(n):
		await physics_frame
func move(action: String, n: int) -> void:
	Input.action_press(action)
	await frames(n)
	Input.action_release(action)
	await frames(2)
func _run() -> void:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	await frames(5)
	if not world.boot_ok:
		quit(1)
		return
	var origin := world.player.global_position
	await move("move_left",116)
	check(world.player.global_position.x < origin.x-8.5,"action input drives real physics movement")
	await move("move_up",10)
	check(world.selected_resources().size() == 3,"real walking reaches triple gathering position")
	await frames(95)
	check(world.inventory.cargo_total() >= 3,"real stationary physics automatically gathers")
	var carry := world.inventory.cargo_total()
	await move("move_right",116)
	await move("move_down",10)
	await frames(10)
	world._update_hud()
	check(world.in_safe_zone() and world.inventory.cargo_total() == carry and world.mobile.deposit_button.visible,"actual walking to the pad keeps the cargo and offers Deposit")
	world.mobile.deposit_button.pressed.emit()
	check(world.inventory.cargo_total() == 0 and world.inventory.deposited_snapshot()["wood"] >= carry,"tapping Deposit after actual walking stores the gathered stock")
	# Walk into HQ collider from the south; never enter solid footprint.
	await move("move_up",100)
	check(world.player.global_position.z > -0.3,"real collision blocks movement through HQ")
	world.player.reset_position()
	await frames(2)
	world.faction_command("assign",0,"wood",1)
	var worker_pos: Vector3 = world.recruits[0].position
	world.toggle_pause()
	await frames(30)
	check(world.recruits[0].position == worker_pos,"pause stops worker simulation")
	world.toggle_pause()
	await frames(20)
	check(world.recruits[0].position.distance_to(worker_pos) > 0.4,"resume restarts physical worker movement")
	world.place_hero(Vector3(10,0.8,-10))
	world.begin_encounter()
	world.walkers[0].place(Vector3(10,0,-11))
	world.walkers[1].place(Vector3(10,0,-11))
	for i in range(30):
		world._separate_walkers(1.0/60)
	check(world.walkers[0].position.distance_to(world.walkers[1].position) > 0.65,"coincident walkers separated deterministically")
	var before := world.player.global_position
	world.inventory.accept_cargo({"scrap": 2})
	check(world.start_guided_return(),"guided return accepted")
	await frames(10)
	check(world.player.global_position.distance_to(before) < 2.0 and not world.in_safe_zone(),"guided return is physical not instant")
	await frames(430)
	check(world.in_safe_zone() and not world.guided_return and not world.encounter_active,"guided return navigates real colliders to HQ")
	world._update_hud()
	check(world.inventory.cargo_total() == 2 and world.mobile.deposit_button.visible,"guided return ends at the actual deposit pad, cargo kept for the Deposit tap")
	world.queue_free()
	await process_frame
	print("Live physics integration: ",checks-failed,"/",checks)
	quit(0 if failed == 0 else 1)
