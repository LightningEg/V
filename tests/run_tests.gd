extends SceneTree
const Config = preload("res://scripts/core/balance_config.gd")
const PlayerScript = preload("res://scripts/actors/bootstrap_player.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const Inventory = preload("res://scripts/core/slice_inventory.gd")
const World = preload("res://scripts/world/bootstrap_world.gd")
const MAIN = preload("res://scenes/main.tscn")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, message: String) -> void:
	checks += 1
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	var data := Config.load_data()
	check(not data.is_empty(), "balance loads")
	if data.is_empty():
		quit(1)
		return
	var invalid := data.duplicate(true)
	invalid["player"]["move_speed"] = -1
	check(not Config.validate(invalid).is_empty(), "negative movement rejected")
	invalid = data.duplicate(true)
	invalid["schema_version"] = 99
	check(not Config.validate(invalid).is_empty(), "unknown schema rejected")
	invalid = data.duplicate(true)
	invalid["world"]["section_cells"] = 0
	check(not Config.validate(invalid).is_empty(), "invalid section rejected")
	invalid = data.duplicate(true)
	invalid["player"]["spawn"] = [100, 1, 100]
	check(not Config.validate(invalid).is_empty(), "out-of-bounds spawn rejected")
	invalid = data.duplicate(true)
	invalid["economy"]["storage_capacity"] = 5
	check(not Config.validate(invalid).is_empty(), "invalid storage rejected")
	invalid = data.duplicate(true)
	invalid["combat"]["walker_windup"] = 0
	check(not Config.validate(invalid).is_empty(), "zero telegraph rejected")
	check(PlayerScript.planar_direction(Vector2.ZERO) == Vector3.ZERO, "idle movement is zero")
	check(is_equal_approx(PlayerScript.planar_direction(Vector2(1, 1)).length(), 1.0), "diagonal movement normalized")
	check(PlayerScript.planar_direction(Vector2(0, -1)) == Vector3(0, 0, -1), "forward maps to -Z")
	var records := [{"id": "a", "kind": "wood", "position": Vector3(-1, 0, 0)}, {"id": "b", "kind": "wood", "position": Vector3(0, 0, 0)}, {"id": "c", "kind": "wood", "position": Vector3(1, 0, 0)}]
	check(Rules.nearby(Vector3(0, 0.8, 1), records, 2, 3).size() == 3, "three nodes from cluster center")
	check(Rules.nearby(Vector3(-2.8, 0.8, 0), records, 2, 3).size() == 1, "one node at cluster edge")
	check(Rules.nearby(Vector3.ZERO, records + [records[0]], 2, 3).size() == 3, "duplicate targets ignored")
	var bag := Inventory.new(4, 3, {"wood": 1})
	check(bag.gather(records, 1, 3) == 3, "three units from one swing")
	check(bag.gather(records, 1, 3) == 1 and bag.cargo_total() == 4, "carry cap enforced")
	check(bag.gather(records, 1, 3) == 0, "full bag cannot gather")
	check(bag.deposit() == 2 and bag.cargo_total() == 2 and bag.stock_total() == 3, "partial deposit retains remainder")
	check(bag.deposit() == 0 and bag.stock_total() + bag.cargo_total() == 5, "full storage conserves stock and cargo")
	check(bag.deposited_snapshot()["wood"] == 2, "objective counts actual transfer")
	var snap := bag.stock_snapshot()
	snap["wood"] = 999
	check(bag.stock_total() == 3, "snapshot cannot mutate inventory")
	check(bag.gather([{"id":"bad","kind":"gold"}], 1, 3) == 0, "unsupported resource rejected")
	check(Rules.in_arc(Vector3.ZERO, Vector3.FORWARD, Vector3(0.8, 1, -1), 2.4, 110), "front diagonal hit")
	check(not Rules.in_arc(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, 1), 2.4, 110), "rear target excluded")
	check(not Rules.in_arc(Vector3.ZERO, Vector3.FORWARD, Vector3(0, 0, -3), 2.4, 110), "out of range excluded")
	check(not Rules.in_arc(Vector3.ZERO, Vector3.ZERO, Vector3.FORWARD, 2.4, 110), "zero facing excluded")

	var world := MAIN.instantiate() as World
	root.add_child(world)
	await process_frame
	check(world.boot_ok, "main scene boots")
	if not world.boot_ok:
		world.queue_free()
		await process_frame
		quit(1)
		return
	for path in ["Ground", "HQ", "Obstacle", "NorthWall", "SouthWall", "WestWall", "EastWall"]:
		check(world.get_node_or_null(path) is StaticBody3D, path + " solid")
	for path in ["Territory/OwnedSection", "Resources/Wood0", "Resources/Scrap0", "Resources/Food0", "EnemyZone", "HUD", "DepositPad", "Walkers", "MeleeArc"]:
		check(world.has_node(path), path + " generated")
	check(world.player.get_child(0) is CollisionShape3D, "player collider present")
	world.player.global_position = Vector3(3, 1, 3)
	world.player.reset_position()
	check(world.player.global_position.is_equal_approx(world.player.spawn_position), "reset returns to spawn")
	check(world.player.velocity == Vector3.ZERO, "reset clears velocity")
	for i in range(12):
		await physics_frame
	check(world.player.global_position.y > 0.6 and world.player.global_position.y < 1.0, "player remains above ground")
	await process_frame
	check(world.camera.current and world.camera.global_position.distance_to(world.player.global_position + world.camera_offset) < 0.15, "camera follows player")
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	check(world.walkers.size() == 3 and world.alive_count() == 3, "one enemy archetype, three targets")
	check(not world.begin_encounter(), "HQ cannot activate fight")
	check(not world.take_damage(12), "HQ cannot take encounter damage")
	world.player.global_position = Vector3(-12.7, 0.8, 2)
	check(world.selected_resources().size() == 1 and world.gather_once() == 1, "world single target swing")
	world.player.global_position = Vector3(-9.65, 0.8, 3.2)
	check(world.selected_resources().size() == 3 and world.gather_once() == 3, "world triple target swing")
	var interval := float(data["gather"]["swing_seconds"])
	world.gather_elapsed = 0.0
	world.player.velocity = Vector3(2, 0, 0)
	world._update_gather(interval * 2)
	check(world.inventory.cargo_total() == 4, "moving prevents auto-gather")
	world.player.velocity = Vector3.ZERO
	world._update_gather(interval * 0.5)
	check(world.inventory.cargo_total() == 4, "swing requires physical cadence")
	world._update_gather(interval * 0.5)
	check(world.inventory.cargo_total() == 7, "stationary cadence automatically yields three units")
	for i in range(10):
		world.gather_once()
	check(world.inventory.cargo_total() == 20, "world cargo bounded")
	check(world.deposit_and_recover() == 0, "cannot deposit outside HQ")
	world.player.reset_position()
	check(world.deposit_and_recover() == 20 and world.inventory.cargo_total() == 0, "HQ deposit")
	check(world.inventory.stock_snapshot()["wood"] == 32, "starting stock plus deposit conserved")
	check(world.inventory.deposited_snapshot()["wood"] == 20, "scene objective uses actual deposits")
	world.player.global_position = Vector3(10, 0.8, -10)
	check(world.attack_once() == 0 and not world.take_damage(12), "entering arena alone is safe")
	check(world.begin_encounter(), "explicit arena opt-in")
	world.walkers[0].position = Vector3(9.5, 0, -11.4)
	world.walkers[1].position = Vector3(10.5, 0, -11.4)
	world.walkers[2].position = Vector3(10, 0, -8.7)
	world.player.facing = Vector3.FORWARD
	check(world.attack_once() == 2, "one melee hits two front walkers")
	check(world.walkers[0].hp == 20 and world.walkers[1].hp == 20 and world.walkers[2].hp == 40, "damage only within arc")
	check(world.attack_once() == 0 and world.walkers[0].hp == 20, "physical swing cooldown")
	var walker = world.walkers[2]
	walker.state = "chase"
	walker.remaining = 0.0
	check(not walker.step(0.05, world.player.global_position, world.walkers) and walker.state == "windup", "walker telegraphs before strike")
	check(not walker.step(0.1, Vector3(6, 0.8, -8), world.walkers), "no instant telegraph damage")
	check(not walker.step(0.7, Vector3(6, 0.8, -8), world.walkers), "moving out of strike radius dodges")
	walker.state = "chase"
	walker.remaining = 0.0
	check(not walker.step(0.05, world.player.global_position, world.walkers), "new strike windup")
	check(walker.step(0.7, world.player.global_position, world.walkers), "remaining in range triggers one strike")
	check(not walker.step(0.05, world.player.global_position, world.walkers), "strike not repeated in recovery")
	world.auto_melee = true
	world.player.global_position = Vector3(5, 0.8, -10)
	world._physics_process(0.02)
	check(not world.encounter_active and not world.auto_melee and not walker.active, "leaving arena cancels combat and automation")
	check(not world.take_damage(12), "disengaged player cannot be hit")
	world.player.global_position = Vector3(10, 0.8, -10)
	for enemy in world.walkers:
		enemy.return_step(10.0)
	check(world.begin_encounter(), "re-engage deliberate")
	check(world.take_damage(999), "lethal-sized strike intercepted")
	check(not world.encounter_active and world.in_safe_zone() and world.hp == 100, "stop-loss returns to HQ and restores health")
	check(world.inventory.stock_total() == 46, "retreat cannot destroy or create stock")
	world.player.global_position = Vector3(10, 0.8, -10)
	for enemy in world.walkers:
		enemy.return_step(10.0)
	check(world.begin_encounter(), "re-engage after recovery")
	world.walkers[0].position = Vector3(9.5, 0, -11.4)
	world.walkers[1].position = Vector3(10.5, 0, -11.4)
	world.walkers[2].position = Vector3(10, 0, -11.4)
	world.attack_cooldown = 0.0
	check(world.attack_once() == 3 and world.alive_count() == 1, "three-target swing clears two injured walkers")
	world.attack_cooldown = 0.0
	check(world.attack_once() == 1 and world.alive_count() == 0 and not world.encounter_active, "last walker defeat closes encounter")
	check(not world.begin_encounter(), "cleared arena cannot farm respawns")
	world.queue_free()
	await process_frame
	print("P0/P1 suite: ", checks - failures, "/", checks, " checks passed")
	quit(0 if failures == 0 else 1)
