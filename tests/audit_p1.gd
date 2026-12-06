extends SceneTree
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const World = preload("res://scripts/world/bootstrap_world.gd")
const MAIN = preload("res://scenes/main.tscn")
var failed := 0
var checks := 0
func _initialize() -> void:
	call_deferred("_run")
func check(value: bool, caption: String) -> void:
	checks += 1
	if value:
		print("PASS: ", caption)
	else:
		failed += 1
		printerr("FAIL: ", caption)
func _run() -> void:
	var bag := Inventory.new(20, 80, {"wood":12,"scrap":8,"food":6})
	bag.reserves = {"wood":10,"scrap":6,"food":4}
	for i in range(3):
		bag.gather([{"id":"f","kind":"food"}],20,1)
		bag.deposit()
	var before := bag.stock_total() + bag.cache_total() + bag.cargo_total()
	check(bag.cache_stock("food",40) == 40, "full HQ can move surplus to bounded cache")
	check(bag.stock_total() + bag.cache_total() + bag.cargo_total() == before, "cache transfer conserves resources")
	check(bag.cache_stock("food",10) == 0, "cache capacity enforced")
	check(bag.discard_surplus("stock","stock",10) == 0, "invalid resource rejected")
	check(bag.discard_surplus("wood","stock",99) == 2, "disposal protects stock reserve")
	bag.discard_surplus("food","cargo",20)
	bag.gather([{"id":"w","kind":"wood"}],12,1)
	bag.gather([{"id":"s","kind":"scrap"}],8,1)
	check(bag.deposit() == 20 and bag.deposited_snapshot()["wood"] == 12 and bag.deposited_snapshot()["scrap"] == 8, "objective recovered without restart")
	var progress := bag.deposited_snapshot()
	bag.recover_cache("food",10)
	check(bag.deposited_snapshot() == progress, "cache recovery cannot farm objective")
	check(not Rules.in_arc(Vector3.ZERO, Vector3.FORWARD, Vector3.ZERO,2.4,110), "zero offset does not bypass arc")
	var world := MAIN.instantiate() as World
	root.add_child(world)
	await process_frame
	if not world.boot_ok:
		quit(1)
		return
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	world.player.global_position = Vector3(10,0.8,-10)
	world.begin_encounter()
	var origin := world.player.global_position
	check(world.start_guided_return() and world.player.global_position == origin and not world.encounter_active, "voluntary retreat does not teleport")
	check(world.guided_return and not world.take_damage(99), "guided return is safe")
	world.player.manual_intent = Vector2(1,0)
	world._tick_return()
	check(not world.guided_return and world.player.guided_direction == Vector3.ZERO, "manual input cancels guided return")
	world.player.manual_intent = Vector2.ZERO
	world.begin_encounter()
	world.walkers[0].position = Vector3(9,0,-10)
	world.walkers[0].damage(20)
	var old: Vector3 = world.walkers[0].position
	world.end_encounter("test")
	check(world.walkers[0].position == old and world.walkers[0].hp == 20 and world.walkers[0].returning(), "enemy returns physically and preserves HP")
	check(not world.begin_encounter(), "cannot reset returning enemy windup by boundary re-entry")
	for walker in world.walkers:
		walker.return_step(10)
	check(world.begin_encounter(), "can deliberately engage after physical enemy return")
	world.walkers[0].position = Vector3(10,0,-11.3)
	world.walkers[1].position = Vector3(10.6,0,-11.3)
	world.player.face(Vector3.BACK)
	world.attack_cooldown = 0
	check(world.auto_attack_once() >= 1 and world.player.facing.z < 0, "stationary auto-melee faces nearby target")
	for walker in world.walkers:
		walker.position = Vector3(6.3,0,-13.7)
	world.attack_cooldown = 0
	check(world.auto_attack_once() == 0 and world.attack_cooldown == 0, "auto-melee waits for reachable target")
	world.queue_free()
	await process_frame
	print("P1.1 regression: ", checks-failed, "/", checks)
	quit(0 if failed == 0 else 1)
