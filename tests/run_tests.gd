extends SceneTree
const Config = preload("res://scripts/core/balance_config.gd")
const PlayerScript = preload("res://scripts/actors/bootstrap_player.gd")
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
	if not data.is_empty():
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
	check(PlayerScript.planar_direction(Vector2.ZERO) == Vector3.ZERO, "idle movement is zero")
	check(is_equal_approx(PlayerScript.planar_direction(Vector2(1, 1)).length(), 1.0), "diagonal movement normalized")
	check(PlayerScript.planar_direction(Vector2(0, -1)) == Vector3(0, 0, -1), "forward maps to -Z")

	var world := MAIN.instantiate()
	root.add_child(world)
	await process_frame
	check(world.get("boot_ok") == true, "main scene boots")
	for path in ["Ground", "HQ", "Obstacle", "NorthWall", "SouthWall", "WestWall", "EastWall"]:
		check(world.get_node_or_null(path) is StaticBody3D, path + " solid")
	for path in ["Territory/OwnedSection", "Resources/Wood0", "Resources/Scrap0", "Resources/Food0", "EnemyZone", "HUD"]:
		check(world.has_node(path), path + " generated")
	var player := world.get_node_or_null("Player") as CharacterBody3D
	check(player != null, "player generated")
	if player != null:
		check(player.get_child(0) is CollisionShape3D, "player collider present")
		player.global_position = Vector3(3, 1, 3)
		player.call("reset_position")
		check(player.global_position.is_equal_approx(player.get("spawn_position")), "reset returns to spawn")
		check(player.velocity == Vector3.ZERO, "reset clears velocity")
		for i in range(12):
			await physics_frame
		check(player.global_position.y > 0.6 and player.global_position.y < 1.0, "player remains above ground")
	var camera := world.get_node_or_null("Camera") as Camera3D
	check(camera != null and camera.current, "active camera")
	if camera != null and player != null:
		await process_frame
		check(camera.global_position.is_equal_approx(player.global_position + world.get("camera_offset")), "camera follows player")
	world.queue_free()
	await process_frame
	print("P0 smoke: ", checks - failures, "/", checks, " checks passed")
	quit(0 if failures == 0 else 1)
