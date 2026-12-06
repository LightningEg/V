extends SceneTree
## Diagnostic reproducers for P1 review. PASS means a finding was reproduced,
## not that the gameplay behavior is acceptable. Replace with positive
## regression assertions in P1.1 when each finding is corrected.
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const World = preload("res://scripts/world/bootstrap_world.gd")
const MAIN = preload("res://scenes/main.tscn")
var findings := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func reproduce(condition: bool, caption: String) -> void:
	checks += 1
	if condition:
		findings += 1
		print("REPRODUCED: ", caption)
	else:
		print("NOT REPRODUCED: ", caption)

func _run() -> void:
	var bag := Inventory.new(20, 80, {"wood":12,"scrap":8,"food":6})
	var food := [{"id":"food","kind":"food"}]
	for trip in range(3):
		bag.gather(food, 20, 1)
		bag.deposit()
	reproduce(bag.stock_total() == 80 and bag.deposited_snapshot()["wood"] == 0 and bag.deposited_snapshot()["scrap"] == 0, "R01 HQ can fill before either required deposit objective is satisfied")
	# The third trip retains 6 food; fill remainder with scrap, no room to deposit.
	bag.gather([{"id":"scrap","kind":"scrap"}], 20, 1)
	reproduce(bag.cargo_total() == 20 and bag.deposit() == 0 and bag.deposited_snapshot()["scrap"] == 0, "R01 full stock + full mixed bag blocks further objective progress")

	var world := MAIN.instantiate() as World
	root.add_child(world)
	await process_frame
	if not world.boot_ok:
		printerr("Audit could not boot scene")
		quit(1)
		return
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.player.global_position = Vector3(11.35, 0.8, 0)
	for i in range(10):
		world.gather_once()
	var carry_before := world.inventory.cargo_total()
	var stock_before := world.inventory.stock_total()
	world.player.global_position = Vector3(10, 0.8, -10)
	var start := world.player.global_position
	var engaged := world.begin_encounter()
	world.retreat_to_hq("Audit")
	reproduce(engaged and carry_before > 0 and world.in_safe_zone() and world.inventory.stock_total() == stock_before + carry_before and start.distance_to(world.player.global_position) > 15, "R02 engage + instant R teleports cargo over 15m to deposit pad with no fight")

	world.player.global_position = Vector3(10, 0.8, -8.1)
	world.player.facing = Vector3.FORWARD
	world.begin_encounter()
	world.walkers[0].position = Vector3(10, 0, -9.5)
	world.attack_cooldown = 0.0
	world.attack_once()
	var injured_hp: int = world.walkers[0].hp
	world.player.global_position = Vector3(10, 0.8, -7.9)
	world._physics_process(0.02)
	reproduce(not world.encounter_active and world.walkers[0].position == world.walkers[0].home and world.walkers[0].hp == injured_hp and injured_hp == 20, "R03 crossing arena edge resets enemy position and keeps damage")

	world.player.global_position = Vector3(10, 0.8, -10)
	world.begin_encounter()
	world.walkers[0].position = Vector3(10, 0, -10)
	world.walkers[1].position = Vector3(10, 0, -10)
	reproduce(world.walkers[0].global_position == world.walkers[1].global_position and Rules.in_arc(world.player.global_position, Vector3.FORWARD, world.walkers[0].global_position, 2.4, 110), "R04 exact overlap is permitted and zero-offset target always lies in melee arc")

	world.walkers[0].position = Vector3(10, 0, -12)
	world.walkers[1].position = Vector3(10, 0, -12)
	world.walkers[2].position = Vector3(10, 0, -12)
	world.player.facing = Vector3.BACK
	world.attack_cooldown = 0.0
	world.auto_melee = true
	world._physics_process(0.01)
	reproduce(world.attack_cooldown > 0 and world.walkers[1].hp == 40 and world.walkers[2].hp == 40, "R05 auto-melee consumes a swing while every target is behind player")
	world.queue_free()
	await process_frame
	print("P1 diagnostic reproductions: ", findings, "/", checks, " (findings, not quality passes)")
	quit(0)
