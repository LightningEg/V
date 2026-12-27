extends SceneTree
## Look & animation wiring: clips follow sim state, feet stay planted, crowds desync,
## world colours stay on the asset palette, roofs follow the brief's category code, labels stay visible.
const MAIN = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/bootstrap_world.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const BuildingModel = preload("res://scripts/view/building_model.gd")
const Content = preload("res://scripts/core/content.gd")
const Pal = preload("res://scripts/view/outpost_palette.gd")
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
func new_world() -> World:
	var world := MAIN.instantiate() as World
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	return world

func _run() -> void:
	var world := new_world()
	var r0: ActorModel = world.recruits[0].get_node("Figure")
	var r1: ActorModel = world.recruits[1].get_node("Figure")

	# --- locomotion keeps feet planted: playback speed = ground speed / clip's natural speed
	var s := r0.scale_factor
	var slow: Array = r0.locomotion(0.8 * s, false)
	var fast: Array = r0.locomotion(3.0 * s, false)
	var laden: Array = r0.locomotion(3.0 * s, true)
	check(slow[0] == "walk" and is_equal_approx(slow[1], 0.8 / ActorModel.WALK_SPEED), "slow movement walks at matched speed (%s %.2f)" % slow)
	check(fast[0] == "run" and is_equal_approx(fast[1], 3.0 / ActorModel.RUN_SPEED), "fast movement runs at matched speed (%s %.2f)" % fast)
	check(laden[0] == ("carry_run" if r0.player.has_animation("carry_run") else "run"), "fast carriers use the carry run when the rig has it (%s)" % laden[0])
	check(r0.locomotion(0.0, true)[0] == "carry_walk" and r0.locomotion(0.0, false)[1] == 1.0, "standing still keeps normal playback")
	check(r0.locomotion(50.0, false)[1] <= 1.6, "playback speed is clamped")

	# --- clips follow sim state
	var rec = world.recruits[0]
	for state_name in ["operating", "building", "gathering"]:
		rec.sim.state = state_name
		rec.sim.cargo = 0
		rec._shown = rec.sim.position
		r0._last_point = rec._shown
		rec._process(0.1)
		var want: String = {"operating": "operate", "building": "build", "gathering": ("gather_chop" if rec.role == "wood" else "gather_pick")}[state_name]
		check(r0.clip == want, "worker in state %s plays %s (got %s)" % [state_name, want, r0.clip])
	rec.sim.state = "idle"
	rec._process(0.1)
	check(r0.clip in ["idle", "idle_2"], "idle worker 0 plays idle")
	var rec1 = world.recruits[1]
	rec1.sim.state = "idle"
	for i in 60: # which way somebody stands about is drawn anew each time
		rec1._idle_left = 0.0
		rec1._calm = false
		rec1._process(0.1)
		if r1.clip == "idle_2":
			break
	check(r1.clip == "idle_2", "whoever stands about looks round now and then (got %s)" % r1.clip)

	# --- crowds desync: two figures entering the same idle start at different phases
	var a: ActorModel = world.recruits[0].get_node("Figure")
	var b: ActorModel = world.recruits[2].get_node("Figure")
	a.clip = ""; b.clip = ""
	a.play("idle"); b.play("idle")
	check(absf(a.player.current_animation_position - b.player.current_animation_position) > 0.01, "idle phases differ between figures")

	# --- infected flinch when struck
	var walker = world.combat.nest_figures()[0]
	walker.unit.damage(5)
	walker.frame(walker._tick + 1, 0.0, 0.016, {})
	check(walker._flash > 0.0, "struck infected flash and flinch")

	# --- world colours stay on the asset palette (palette.json is the art pipeline's source of truth)
	var json := JSON.new()
	check(json.parse(FileAccess.get_file_as_string("res://assets/materials/palette.json")) == OK, "palette.json parses")
	var colors: Dictionary = json.data["colors"]
	var mismatched := []
	var keys: Array = Pal.BASE.keys() + ["olive_dk", "sage_dk2", "concrete_light_dk", "storage_bluegrey_lt", "wood_light_dk"]
	check(Pal.BASE.has("winter_ground"), "winter ground swatch is available to code-drawn terrain")
	for key in keys:
		if not colors.has(key):
			mismatched.append(key)
			continue
		var want := Color(colors[key]["hex"])
		var got := Pal.color(key)
		if maxf(absf(want.r - got.r), maxf(absf(want.g - got.g), absf(want.b - got.b))) > 1.5 / 255.0:
			mismatched.append(key)
	check(mismatched.is_empty(), "code palette matches palette.json (mismatch: %s)" % str(mismatched))
	var g := Pal.snap(Color("#617861"))
	check(g.g > g.r and g.g > g.b, "snapping keeps greens green (%s)" % g.to_html(false))
	var overlay: Node3D = world._box(world, "LookTestOverlay", Vector3.ONE, Vector3(0, -5, 0), Color(0.9, 0.3, 0.2, 0.4))
	var overlay_mat := (overlay.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	check(overlay_mat.albedo_color == Color(0.9, 0.3, 0.2, 0.4), "translucent feedback colours are not snapped")
	var opaque: Node3D = world._box(world, "LookTestOpaque", Vector3.ONE, Vector3(0, -5, 0), Color("#445b4f"))
	check(((opaque.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color == Pal.snap(Color("#445b4f")), "opaque world colours are snapped to the palette")
	check(Pal.snap(Color("#9a9d98")).s < 0.13, "greys snap to greys")

	# --- roofs follow ASSET_BRIEF §2.2 by building role
	check(world._roof_color("sawmill") == Pal.color("rust") and world._roof_color("depot") == Pal.color("storage_bluegrey") and world._roof_color("house") == Pal.color("housing_red") and world._roof_color("barracks") == Pal.color("military_olive"), "roof colours follow building roles")

	# --- art-pipeline building models: sawmill shows its model, keeps collision, spins only while working
	var where: Array = []
	for x in range(0, 24):
		for y in range(0, 24):
			for rotated in [false, true]:
				if where.is_empty() and world.settlement.preview("sawmill", Vector2i(x, y), rotated, [])["ok"]:
					where = [Vector2i(x, y), rotated]
	world.settlement.ledger.transact({}, world.settlement.cost("sawmill"))
	var placed: bool = not where.is_empty() and world.settlement.place("sawmill", where[0], where[1], [])
	check(placed, "fixture places a finished sawmill (%s · %s)" % [str(where), world.settlement.last_result])
	world.sim.sync_stations()
	world._rebuild_buildings()
	var saw_model: BuildingModel = null
	for m in world.building_models:
		if m.kind == "sawmill":
			saw_model = m
	check(saw_model != null and saw_model.level == 1 and saw_model.blade != null, "sawmill uses sawmill_l1.glb with a separate saw_blade node")
	if saw_model != null:
		var group: Node3D = saw_model.get_parent()
		var bodies := group.find_children("*", "StaticBody3D", true, false)
		check(bodies.is_empty() and group.get_node_or_null(str(group.name)) == null, "a building with a model has no placeholder box and no unused collision body")
		# One change redraws one building: the others keep their view, and see-through materials go back first.
		var mesh: MeshInstance3D = saw_model.find_children("*", "MeshInstance3D", true, false)[0]
		var own: Material = mesh.get_active_material(0)
		world.see_through._show([group])
		check(mesh.get_active_material(0) != own, "the building before the hero is see-through")
		world._sync_buildings()
		check(is_instance_valid(saw_model) and group.get_parent() == world.building_root and mesh.get_active_material(0) == own, "an unchanged building keeps its view and gets its own look back")
		var r0q := saw_model.blade.quaternion
		var station = world.sim.stations[world.sim.station_id("sawmill", where[0])]
		station.state = "no_operator"
		world._animate_buildings(0.1)
		check(saw_model.blade.quaternion.is_equal_approx(r0q), "blade is still while the station is not working")
		station.state = "working"
		world._animate_buildings(0.1)
		check(not saw_model.blade.quaternion.is_equal_approx(r0q), "blade spins while the station works")
		var index: int = world.settlement.building_at_anchor(where[0])
		world.settlement.buildings[index]["level"] = 3
		world._animate_buildings(0.1)
		var upgraded := false
		for m in world.building_models:
			upgraded = upgraded or (is_instance_valid(m) and m.kind == "sawmill" and m.level == 3)
		check(upgraded, "finishing an upgrade swaps in the level-3 model")
		check(world.building_root.get_child_count() == world.settlement.buildings.size() and world.building_models.size() == world._building_views.size() and World.Recruit.seen_rects.has(where[0]), "the old view is gone and the new one is known")
	# --- who throws a sun shadow
	var person: ActorModel = world.recruits[0].get_node("Figure")
	var throws := func(view: Node) -> bool:
		return view.find_children("*", "MeshInstance3D", true, false).any(func(m): return m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	world.display_profile.choose("balanced", world, "", false)
	person.attach("res://assets/models/carry/wood.glb")
	check(not throws.call(person) and throws.call(world.player.get_node("Figure")), "balanced: people and what they carry throw no sun shadow, the hero does")
	check(not world.get_node("Sun").shadow_enabled, "balanced: no sun shadows, everything is drawn once (owner: beauty for speed)")
	world.display_profile.choose("detail", world, "", false)
	check(throws.call(person), "detail: people throw one again")
	person.attach("")
	# --- models are read ahead, one a frame
	world._fill_warm_up()
	while not world._to_warm.is_empty() or world.combat.make_next_walker():
		world._warm_next()
	check(BuildingModel._parsed.has(BuildingModel.path_for("warehouse", 2)), "the models of buildings you can build are read ahead")
	check(BuildingModel.create(Node3D.new(), "no_such_building", 1, Rect2(0, 0, 2, 2), Vector3.ZERO, Vector2i.ONE) == null, "kinds without models keep the procedural look")

	# --- every building kind that has an art-pipeline model shows it in-game and stays inside its plot
	var modelled := 0
	# Buildings unlock by settlement tier (M3); this check is about models, so unlock everything but the lab.
	world.settlement.tier = "engineers"
	for spec in world.config["content"]["buildings"]["buildings"]:
		var kind: String = spec["id"]
		if not BuildingModel.has_model(kind, 1):
			continue
		var spot: Array = []
		for x in range(0, 24):
			for y in range(0, 24):
				for rotated in [false, true]:
					if spot.is_empty() and world.settlement.preview(kind, Vector2i(x, y), rotated, [])["ok"]:
						spot = [Vector2i(x, y), rotated]
		if spot.is_empty():
			print("INFO no free spot for ", kind, " in the start territory; skipped")
			continue
		world.settlement.ledger.transact({}, world.settlement.cost(kind))
		if not world.settlement.place(kind, spot[0], spot[1], []):
			print("INFO could not place ", kind, ": ", world.settlement.last_result)
			continue
		world.sim.sync_stations()
		world._rebuild_buildings()
		var shown: BuildingModel = null
		for m in world.building_models:
			if is_instance_valid(m) and m.kind == kind and m.get_meta("anchor") == spot[0]:
				shown = m
		var rect: Rect2 = world.settlement.buildings[world.settlement.building_at_anchor(spot[0])]["rect"]
		var inside := false
		if shown != null:
			var bb := BuildingModel._bounds(shown.get_child(0) as Node3D)
			var corners := []
			for cx in [bb.position.x, bb.end.x]:
				for cz in [bb.position.z, bb.end.z]:
					corners.append(shown.transform * ((shown.get_child(0) as Node3D).transform * Vector3(cx, 0, cz)))
			inside = true
			for c in corners:
				inside = inside and rect.grow(0.05).has_point(Vector2(c.x, c.z))
		check(shown != null and inside, "%s shows its model inside the %s plot" % [kind, str(rect.size)])
		modelled += 1
		world.settlement.demolish(spot[0])			# free the plot so every modelled kind gets checked
		world.sim.sync_stations()
		world._rebuild_buildings()
	check(modelled >= 8, "modelled kinds were checked in real plots of the start territory (%d)" % modelled)

	# --- every model file (L1-L3 + construction frame) fills its plot at full size, facing the access side
	var files := 0
	var file_problems: Array = []
	var holder := Node3D.new()
	world.add_child(holder)
	for spec in world.config["content"]["buildings"]["buildings"]:
		var kind: String = spec["id"]
		var size: Array = spec.get("size", [1, 1])
		for lvl in [0, 1, 2, 3]:
			if not BuildingModel.has_model(kind, lvl):
				continue
			for rotated in [false, true]:
				var cells := Vector2i(int(size[0]), int(size[1])) if not rotated else Vector2i(int(size[1]), int(size[0]))
				var rect := Rect2(0.15, 0.15, cells.x * 2.0 - 0.3, cells.y * 2.0 - 0.3)
				var view := BuildingModel.create(holder, kind, lvl, rect, Vector3(rect.get_center().x, 0, rect.end.y + 0.5), Vector2i(int(size[0]), int(size[1])))
				if view == null:
					file_problems.append("%s L%d did not load" % [kind, lvl])
					continue
				var scene := view.get_child(0) as Node3D
				var bb := BuildingModel._bounds(scene)
				var ok_inside := true
				for cx in [bb.position.x, bb.end.x]:
					for cz in [bb.position.z, bb.end.z]:
						var w: Vector3 = view.transform * (scene.transform * Vector3(cx, 0, cz))
						ok_inside = ok_inside and rect.grow(0.05).has_point(Vector2(w.x, w.z))
				if not ok_inside or scene.scale.x < 0.85:
					file_problems.append("%s L%d%s scale %.2f inside %s" % [kind, lvl, " rot" if rotated else "", scene.scale.x, str(ok_inside)])
				files += 1
				view.free()
	holder.queue_free()
	check(files >= 60 and file_problems.is_empty(), "every building model fills its plot at full size (%d placements) %s" % [files, str(file_problems)])

	# --- M4 light pool matches the lamp's gameplay radius (6 m at L1; scale by radius / 6 above)
	var pool_doc := GLTFDocument.new()
	var pool_state := GLTFState.new()
	var pool_ok := pool_doc.append_from_file("res://assets/models/props/light_pool.glb", pool_state) == OK
	var pool := pool_doc.generate_scene(pool_state) as Node3D if pool_ok else null
	var pool_r := 0.0
	if pool != null:
		pool_r = BuildingModel._bounds(pool).size.x / 2.0
		pool.free()
	var lamp_r := float(Content.building(world.config["content"], "lamp_post")["levels"][0]["radius"])
	check(absf(pool_r - lamp_r) < 0.15, "light pool radius %.2f m matches lamp_post L1 radius %.1f m" % [pool_r, lamp_r])

	# --- M5 carried goods attach to the rig's back socket and sit behind the figure
	var carrier: ActorModel = world.recruits[0].get_node("Figure")
	var prop := carrier.attach("res://assets/models/carry/wood.glb", "back")
	check(prop != null and prop.get_parent() is BoneAttachment3D, "carried good attaches to the back socket")
	if prop != null:
		await process_frame
		var local := carrier.global_transform.affine_inverse() * prop.global_position
		check(local.z < 0.0 and local.y > 0.5, "carried good sits on the figure's back (local %s)" % str(local))
	check(carrier.attach("res://assets/models/carry/backpack_24.glb", "back") != null, "a backpack replaces the load on the same socket")
	var socket := carrier.find_children("Socket_back", "BoneAttachment3D", true, false)
	check(socket.size() == 1 and socket[0].get_child_count() == 1, "one prop per socket")
	check(carrier.attach("", "back") == null, "clearing a socket works")
	var tiles := ["dirt", "worn", "paved"]
	var tiles_ok := true
	for t in tiles:
		tiles_ok = tiles_ok and FileAccess.file_exists("res://assets/models/paths/path_%s.glb" % t)
	check(tiles_ok, "path tiles dirt/worn/paved exist")

	var trader_parent := Node3D.new()
	world.add_child(trader_parent)
	var trader: ActorModel = ActorModel.create(trader_parent, "trader", 1.5, 0.0)
	check(trader != null and trader.player.has_animation("walk") and trader.player.has_animation("idle_2"), "trader loads on the shared rig with walk/idle_2")
	trader_parent.queue_free()
	var icon_sets := {"goods": ["wood", "scrap", "food", "water", "planks", "fuel", "metal", "tools", "medicine", "components", "ammo"],
		"roles": ["gatherer", "transporter", "operator", "builder", "fighter", "scout", "medic", "generalist"],
		"facts": ["working", "waiting_for_input", "output_full", "no_operator", "night", "idle", "walking", "injured", "missing_supplies"],
		"tiers": ["settlers", "engineers", "pioneers"]}
	var missing_icons := []
	for set_name in icon_sets:
		for icon in icon_sets[set_name]:
			if not ResourceLoader.exists("res://assets/ui/icons/%s/%s.svg" % [set_name, icon]):
				missing_icons.append("%s/%s" % [set_name, icon])
	check(missing_icons.is_empty(), "icon set complete and importable (missing: %s)" % str(missing_icons))

	# --- asset patch: distinct hero, infected without rim light, carry_run clip
	var hero_fig = world.player.get_node_or_null("Figure")
	var hero_mesh_names := []
	if hero_fig != null:
		for m in hero_fig.find_children("*", "MeshInstance3D", true, false):
			hero_mesh_names.append(String(m.name))
	check(hero_mesh_names.has("hero_scavenger_figure"), "hero uses the Scavenger preset (%s)" % str(hero_mesh_names.slice(0, 3)))
	var infected_rim := false
	var walker_fig: ActorModel = world.combat.nest_figures()[0].figure
	for m in walker_fig.find_children("*", "MeshInstance3D", true, false):
		var mat := (m as MeshInstance3D).get_surface_override_material(0)
		infected_rim = infected_rim or (mat != null and mat.resource_name == "palette_character")
	check(not infected_rim, "infected use the rim-less palette material")
	check(r0.player.has_animation("carry_run") and r0.locomotion(3.0 * s, true)[0] == "carry_run", "fast carriers play carry_run")

	# --- billboard labels are never hidden behind geometry
	var hidden := 0
	for label in world.find_children("*", "Label3D", true, false):
		var l := label as Label3D
		if l.billboard == BaseMaterial3D.BILLBOARD_ENABLED and not l.no_depth_test:
			hidden += 1
	check(hidden == 0, "billboard labels draw over geometry (%d without no_depth_test)" % hidden)

	world.queue_free()
	await process_frame
	print("Look and animation wiring: ", n - fail, "/", n)
	quit(0 if fail == 0 else 1)
