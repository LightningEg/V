extends SceneTree
## HQ levels and village styles (owner request 2026-12-20, logs/17 §9). View only: the HQ collider and the
## village ground blocks are unchanged.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const HqLook = preload("res://scripts/view/look/hq_look.gd")
var n := 0
var fail := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func _hq_mesh_visible(world) -> bool:
	for child in world.get_node("HQ").get_children():
		if child is MeshInstance3D:
			return (child as MeshInstance3D).visible
	return false

func _run() -> void:
	root.size = Vector2i(540, 960)
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	for i in 3:
		await process_frame
	var levels := world.get_node_or_null("HQLevels")
	check(levels != null and levels.get_node_or_null("L1") != null and levels.get_node_or_null("L3") != null, "the HQ has level views")
	check(HqLook.level_for_tier("survivors") == 1 and HqLook.level_for_tier("settlers") == 2 and HqLook.level_for_tier("engineers") == 3 and HqLook.level_for_tier("pioneers") == 3, "tiers map to HQ levels 1, 2, 3, 3")

	world.sim.housing.settlement_tier = "survivors"
	world._update_hud()
	check(levels.get_node("L1").visible and not _hq_mesh_visible(world) and not world.get_node("HQDetails").visible and not levels.get_node("L3").visible, "Survivors: the camp shows, the concrete post is hidden")
	world.sim.housing.settlement_tier = "settlers"
	world._update_hud()
	check(not levels.get_node("L1").visible and _hq_mesh_visible(world) and world.get_node("HQDetails").visible and not levels.get_node("L3").visible, "Settlers: the concrete post shows")
	world.sim.housing.settlement_tier = "engineers"
	world._update_hud()
	check(_hq_mesh_visible(world) and levels.get_node("L3").visible, "Engineers: the lookout and mast are added")
	var body := world.get_node("HQ")
	var has_collider := false
	for child in body.get_children():
		has_collider = has_collider or child is CollisionShape3D
	check(body is StaticBody3D and has_collider, "the HQ keeps its collider at every level")

	# Villages: each has its own merged mesh with many parts, Ashforge glows, and they differ.
	var counts := {}
	for village in world.world_trade.neighbor_root.get_children():
		var id := str(village.get_meta("neighbor"))
		var mesh := village.get_node_or_null("VillageMesh") as MeshInstance3D
		check(mesh != null and int(mesh.get_meta("parts", 0)) >= 25 and village.get_node_or_null("Sign") != null, "%s is a styled village with a sign (%d parts)" % [id, int(mesh.get_meta("parts", 0)) if mesh else 0])
		if mesh != null:
			counts[id] = mesh.mesh.surface_get_array_len(0)
	check(world.world_trade.neighbor_root.get_node_or_null("Village_ashforge/VillageGlow") != null, "Ashforge has glowing embers")
	check(counts.size() == 3 and counts.values()[0] != counts.values()[1] and counts.values()[1] != counts.values()[2], "the three villages are built differently (%s)" % str(counts))

	# Clean glass: a construction site's progress words float only while it is selected (or in build mode / map).
	world.inventory.receive_worker("wood", 30)
	world.inventory.receive_worker("scrap", 30)
	world.inventory.reserves = {"wood": 0, "scrap": 0, "food": 0}
	var placed: bool = world.strategy_command("place", "depot", Vector2i(8, 10), false)
	world._apply_sim_events()
	world._rebuild_sites()
	world.selection = {}
	world._update_hud()
	var site_id = world.settlement.sites[0]["id"] if not world.settlement.sites.is_empty() else -1
	var label: Label3D = world._site_views[site_id]["label"] if world._site_views.has(site_id) else null
	check(placed and label != null and not label.visible, "an unselected site shows no floating words")
	world.selection = {"type": "site", "id": site_id}
	world._update_hud()
	check(label != null and label.visible and label.text.contains("%"), "a selected site shows its progress (%s)" % (label.text.c_escape() if label else "none"))
	world.selection = {}
	world._update_hud()

	var cfg: Dictionary = world.sim.config["camera"] if world.sim.config.has("camera") else world.config["camera"]
	check(float(cfg["distance"]) >= 16.0 and float(cfg["focus_ahead"]) >= 2.5, "the follow camera sits farther back and looks ahead of the hero")

	print("HQ levels and villages: %d/%d" % [n - fail, n])
	world.queue_free()
	await process_frame
	quit(1 if fail > 0 else 0)
