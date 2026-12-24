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

## Owner, 2026-12-22 "beautify the plain buildings": no building is a plain box any more. Every level fits its plot
## both ways round, stays light enough for a phone, and smoke and work happen inside it.
func _made_buildings(world) -> void:
	var Models = load("res://scripts/view/building_model.gd")
	var Made = load("res://scripts/view/look/made_buildings.gd")
	var problems: Array = []
	var seen := 0
	var holder := Node3D.new()
	world.add_child(holder)
	# The rounded kinds (round_kit.gd) may have more triangles. They are checked before they are in the data, too.
	var rounded := ["lumber_yard", "scrap_yard"]
	var specs: Array = world.config["content"]["buildings"]["buildings"].duplicate()
	for kind in rounded:
		if not specs.any(func(spec): return spec["id"] == kind):
			specs.append({"id": kind, "role": "station", "size": [2, 2]})
	for spec in specs:
		var kind: String = spec["id"]
		if spec["role"] == "path" or Models.has_model(kind, 1):
			continue
		if not Made.has(kind):
			problems.append(kind + " is still a plain box")
			continue
		var cells: Vector2i = Vector2i(2, 2) if kind in rounded else world._building_cells(kind)
		for level in range(0, 4):
			for turned in [false, true]:
				var plot := Rect2(3, 5, cells.x * 2.0, cells.y * 2.0) if not turned else Rect2(3, 5, cells.y * 2.0, cells.x * 2.0)
				plot = plot.grow(-0.15)
				var view = Models.create(holder, kind, level, plot, Vector3(plot.get_center().x, 0, plot.end.y + 0.5), cells)
				var triangles := 0
				var box := AABB()
				for mi in view.get_child(0).find_children("*", "MeshInstance3D", true, false): # a tower and its bastion
					for surface in mi.mesh.get_surface_count():
						var shared: int = mi.mesh.surface_get_array_index_len(surface) # rounded parts share their corners
						triangles += (shared if shared > 0 else mi.mesh.surface_get_array_len(surface)) / 3
					var part: AABB = (view.transform * mi.transform) * mi.mesh.get_aabb()
					box = part if box.size == Vector3.ZERO else box.merge(part)
				if not plot.grow(0.35 if kind in ["cannon_tower", "mortar_tower"] else 0.12).encloses(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
					problems.append("%s L%d%s leaves its plot" % [kind, level, " turned" if turned else ""])
				# A guard tower is the tallest thing in the town; a wall stands a little in the ground.
				# Towers stand on a bastion of the wall.
				if triangles > (6000 if kind in rounded else (1600 if kind.ends_with("tower") else 1100)) or box.end.y > (6.2 if kind == "guard_tower" else (5.2 if kind.ends_with("tower") else 4.7)) or box.position.y < (-0.12 if kind in ["wall", "gate"] else -0.01):
					problems.append("%s L%d: %d triangles, %.1f to %.1f m" % [kind, level, triangles, box.position.y, box.end.y])
				for name in ["smoke", "work"]:
					var at: Vector3 = view.spot(name)
					if at.is_finite() and not plot.grow(0.3).has_point(Vector2(at.x, at.z)):
						problems.append("%s L%d: %s outside" % [kind, level, name])
				seen += 1
				view.free()
	holder.free()
	check(problems.is_empty() and seen >= 15 * 8, "all buildings drawn in code fit their plots at every level (%d views) %s" % [seen, str(problems)])
	var a: Node3D = Made.scene("loom", 2, Vector2i(2, 2))
	var b: Node3D = Made.scene("loom", 2, Vector2i(2, 2))
	check(a.get_node("Body").mesh == b.get_node("Body").mesh, "two buildings of a kind share one mesh")
	a.free()
	b.free()
	_rounded_life(world, Models)

## The two yards work by themselves, and one sees it: blade and crane move with the work and stand still without it.
func _rounded_life(world, Models) -> void:
	var Life = load("res://scripts/view/look/machine_life.gd")
	var plot := Rect2(3, 5, 3.7, 3.7)
	for kind in ["lumber_yard", "scrap_yard"]:
		var ok := true
		for level in [1, 2, 3, 5]:
			var view = Models.create(world, kind, level, plot, Vector3(5, 0, 9), Vector2i(2, 2))
			var rest: Basis = view.spin.basis
			view.animate(0.4, false)
			ok = ok and view.spin.basis.is_equal_approx(rest)
			view.animate(0.4, true)
			ok = ok and not view.spin.basis.is_equal_approx(rest)
			ok = ok and view.has_node("Pennants") == (level > 3)
			# Wherever the crane has swung to, its arm and magnet stay over the plot.
			var wide := Rect2(view.position.x, view.position.z, 0, 0)
			var arm: PackedVector3Array = view.spin.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for step in 40:
				view.animate(0.25, true)
				var at: Transform3D = view.transform * view.spin.transform
				for i in range(0, arm.size(), 7):
					var p := at * arm[i]
					wide = wide.expand(Vector2(p.x, p.z))
			if not plot.grow(0.12).encloses(wide):
				ok = false
				printerr("%s L%d sweeps %s" % [kind, level, wide])
			if kind == "scrap_yard" and level < 5 and _crane_hits(view):
				ok = false
				printerr("%s L%d: the crane swings through the scrap" % [kind, level])
			view.free()
		var group := Node3D.new()
		world.add_child(group)
		Life.update(group, kind, plot, Vector3(5, 0, 9), 2.0, true, Vector3(5, 0, 9))
		var on: bool = group.get_node("Life").emitting
		Life.update(group, kind, plot, Vector3(5, 0, 9), 2.0, false, Vector3(5, 0, 9))
		check(ok and on and not group.get_node("Life").emitting, "%s moves and throws chips or sparks only while it works" % kind)
		group.free()

## Does the swinging crane cut through what stands still (heap, car, bin)? Its own foot is left out.
func _crane_hits(view) -> bool:
	var still := _faces(view.get_node("Made/Body").mesh)
	var arm := _faces(view.spin.mesh)
	for step in 9:
		var at := Transform3D(Basis(view.spin_axis, view.spin_swing * (step / 4.0 - 1.0)), view.spin.position)
		for f in arm:
			var a: Vector3 = at * f[0]
			var b: Vector3 = at * f[1]
			var c: Vector3 = at * f[2]
			var box := AABB(a, Vector3.ZERO).expand(b).expand(c)
			var mid: Vector3 = box.get_center() - at.origin
			if Vector2(mid.x, mid.z).length() < 0.45:
				continue
			for g in still:
				if not (g[3] as AABB).intersects(box):
					continue
				for edge in [[a, b, g], [b, c, g], [c, a, g], [g[0], g[1], [a, b, c]], [g[1], g[2], [a, b, c]], [g[2], g[0], [a, b, c]]]:
					if Geometry3D.segment_intersects_triangle(edge[0], edge[1], edge[2][0], edge[2][1], edge[2][2]) != null:
						return true
	return false

## The faces of a mesh with shared corners: [corner, corner, corner, box round it].
func _faces(mesh: Mesh) -> Array:
	var all := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = all[Mesh.ARRAY_VERTEX]
	var corners: PackedInt32Array = all[Mesh.ARRAY_INDEX]
	var out: Array = []
	for i in range(0, corners.size(), 3):
		var a := points[corners[i]]
		var b := points[corners[i + 1]]
		var c := points[corners[i + 2]]
		out.append([a, b, c, AABB(a, Vector3.ZERO).expand(b).expand(c).grow(0.001)])
	return out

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

	_made_buildings(world)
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
	var placed: bool = world.strategy_command("place", "depot", Vector2i(9, 10), false)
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
