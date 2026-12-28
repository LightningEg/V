extends "res://tests/cities_tests.gd"
## Pictures of what the road to the second city brought: the Warden, squads, tiers, Saltmarsh, powder. Not a gate suite.
##   xvfb-run -a godot --path . --script res://tests/audit/city_tour.gd -- [part=fight|home|city]
## Pictures land in res://screenshots/tour/city-<name>.png.
var world2
var part := ""

func shot(label: String, wait: int = 8) -> void:
	for i in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://screenshots/tour/city-%s.png" % label)
	print("SHOT ", label)

func page(key: String, label: String) -> void:
	world2.set_management(true, key)
	await shot(label, 20)

func pick(selection: Dictionary, label: String) -> void:
	world2.selection = selection
	world2._refresh_selection()
	await shot(label, 12)
	world2.selection = {}
	world2._refresh_selection()

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screenshots/tour"))
	var world = load("res://scenes/main.tscn").instantiate()
	world2 = world
	world.save_path = "user://city_tour_%s.save" % part
	world.start_land = 3
	world.autosave_enabled = false
	Save.clear(world.save_path)
	root.size = Vector2i(540, 960)
	root.add_child(world)
	for i in 10:
		await process_frame
	world.close_guide()
	world.sim.raids.enable()
	world.sim.raids.band_wait = 99999.0
	world.sim.raids.wait = 99999.0
	if part in ["", "fight"]:
		await _fights(world)
	if part in ["", "home"]:
		await _at_home(world)
	if part in ["", "city"]:
		await _in_the_city(world)
	Save.clear(world.save_path)
	quit()

func _fights(world) -> void:
	var sim = world.sim
	sim.hero.max_hp = 9999
	sim.hero.hp = 9999
	for kind in ["stomper", "leaper", "dragger"]:
		world.place_hero(Vector3(20, 0.8, 20))
		for at in [Vector3(26, 0, 17), Vector3(26, 0, 21)]:
			dummy(sim, at, kind)
		for i in 5:
			await shot("foe-%s-%d" % [kind, i], 5)
		sim.raids.units.clear()
	for kind in ["spewer", "crusher", "mother"]:
		foe(sim, Vector3(22, 0, 17), kind)
		await shot("boss-" + kind, 90)
		sim.raids.units.clear()
	sim.settlement.revealed[sim.land.pass_at()] = true
	world.place_hero(Valley.section_center(sim.land.pass_at()) + Vector3(0, 0.8, -6))
	await shot("warden", 60)
	sim.hero.hp = 100
	print("SAVES in the middle of the fight ", not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty())

func _at_home(world) -> void:
	var sim = world.sim
	world.place_hero(Vector3(0, 0.8, 6))
	prepare(sim)
	honest(sim)
	world.ensure_recruit_views()
	for i in 2:
		sim.guards.add("shooter")
	await page("faction", "people")
	await page("skills", "skills")
	await page("gear", "gear")
	world.set_management(false)
	var nest := near_nest(sim)
	sim.settlement.revealed[nest["section"]] = true
	await pick({"type": "nest", "id": int(nest["id"])}, "card-nest")
	world.hud.map_requested.emit()
	await shot("map", 40)
	await pick({"type": "section", "id": sim.land.pass_at()}, "map-pass")
	world.hud.map_requested.emit()
	world.place_hero(Valley.section_center(sim.land.pass_at()) + Vector3(0, 0.8, 0))
	await shot("gate-open", 40)
	world.world_cities.ask()
	await shot("found-card", 10)
	world.world_hq.close()
	print("FOUND ", world.world_cities.found())

func _in_the_city(world) -> void:
	var sim = world.sim
	if not sim.cities.founded():
		prepare(sim)
		honest(sim)
		world.ensure_recruit_views()
		print("FOUND ", world.world_cities.found())
	for i in 2:
		var t := Time.get_ticks_usec()
		print("THROUGH ", world.world_cities.through(), " ms ", (Time.get_ticks_usec() - t) / 1000)
		var slow := 0
		for k in 20:
			t = Time.get_ticks_usec()
			await process_frame
			slow = maxi(slow, (Time.get_ticks_usec() - t) / 1000)
		print("slowest picture after it ", slow)
		if i == 0:
			print("BACK ", world.world_cities.through())
	await shot("salt-gate", 30)
	world.place_hero(Vector3(3, 0.8, 7))
	await shot("salt-town", 40)
	sim.inventory.set_holder_capacity("hq", 20000)
	for good in ["planks", "bricks", "metal", "tools", "steel", "components", "powder", "fuel", "sulphur"]:
		sim.inventory.receive_worker(good, 300, "hq")
	sim.settlement.lenient = true
	for s in Valley.all_sections():
		if Valley.is_home(s) and not sim.settlement.owned.has(s):
			sim.settlement.owned[s] = true
	sim.settlement.revision += 1
	for row in [["powder_mill", Vector3(6, 0, 6)], ["mortar_tower", Vector3(-6, 0, 8)]]:
		if built(sim, row[0], row[1]).is_empty():
			print("NOT BUILT ", row[0], " ", sim.settlement.last_result)
	for s in Valley.all_sections():
		if Valley.is_home(s) and str(sim.settlement.land.trait_of(s).get("tag", "")) == "vents":
			if built(sim, "sulphur_pit", Valley.section_center(s)).is_empty():
				print("NO PIT ", s, " ", sim.settlement.last_result)
			break
	world._rebuild_buildings()
	print(sim.settlement.buildings.map(func(b): return [b["kind"], b["rect"]]))
	world._apply_sim_events()
	await shot("salt-buildings", 40)
	for i in sim.settlement.buildings.size():
		var b: Dictionary = sim.settlement.buildings[i]
		var c: Vector2 = b["rect"].get_center()
		world.place_hero(Vector3(c.x + 1.5, 0.8, c.y + 3.5))
		await shot("salt-" + str(b["kind"]), 30)
		await pick({"type": "building", "id": i}, "card-" + str(b["kind"]))
	print(sim.gear.buy("launcher"))
	for id in sim.gear.items:
		if sim.gear.items[id]["kind"] == "launcher":
			sim.gear.worn["weapon"] = id
	sim.skills.perks["p_mines"] = 2
	sim.skills.perks["p_blast"] = 3
	sim.skills._apply()
	sim.blasts.mines = 8
	world.place_hero(Vector3(20, 0.8, 20))
	for i in 5:
		dummy(sim, Vector3(25 + i % 2, 0, 18 + i))
	for i in 6:
		await shot("grenade-%d" % i, 7)
	sim.raids.units.clear()
	await page("routes", "trade")
	await page("gear", "salt-gear")
	world.set_management(true, "skills")
	world.skills_panel.open_perk("p_blast")
	await shot("salt-skills-powder", 20)
	await page("build", "salt-build")
	for v in ["defend", "make"]:
		world.strategy_panel._show_view(v)
		await shot("salt-build-" + v, 12)
	world.set_management(false)
	world.hud.map_requested.emit()
	await shot("salt-map", 40)
	await pick({"type": "section", "id": sim.settlement.land.pass_at()}, "salt-map-pass")
