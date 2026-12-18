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
	# Stage 2: a retreat is from a clearing the hero leads at a nest.
	var nest: Dictionary = world.sim.nests.nests[0]
	world.sim.settlement.revealed[nest["section"]] = true
	world.place_hero(nest["center"] + Vector3(0,0.8,3))
	world.combat.lead(int(nest["id"]), 0)
	var origin := world.player.global_position
	check(world.encounter_active and world.start_guided_return() and world.player.global_position == origin and not world.encounter_active, "voluntary retreat does not teleport")
	check(world.guided_return, "retreat walks home on a guided route")
	world.player.manual_intent = Vector2(1,0)
	world._tick_return()
	check(not world.guided_return and world.player.guided_direction == Vector3.ZERO, "manual input cancels guided return")
	world.player.manual_intent = Vector2.ZERO
	world.queue_free()
	await process_frame
	print("P1.1 regression: ", checks-failed, "/", checks)
	quit(0 if failed == 0 else 1)
