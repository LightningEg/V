extends "res://tests/audit/perf_probe.gd"
## Audit probe: what one frame of a grown town costs in summer and in winter, with and without a big attack.
## Every frame of the real scene is timed; with a fixed frame rate the loop never waits, so wall time = work.
## godot --headless --fixed-fps 60 --path . --script res://tests/audit/raid_perf_probe.gd -- [--enemies=30] [--winter]
##   [--frames=600] [--people=30] [--buildings=45] [--display=detail|balanced|battery]
## With a display (xvfb) it also prints the draw calls. Numbers only compare on the same machine.

func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return fallback

func _spread(all: Array) -> Array:
	var rows := all.duplicate()
	rows.sort()
	var sum := 0.0
	for v in rows:
		sum += v
	return [sum / rows.size(), rows[rows.size() / 2], rows[int(rows.size() * 0.95)], rows[-1]]

## Walls with gates round the land, two towers and six guards: what a town of this age has.
func _defences(sim, walls: int) -> void:
	sim.inventory.storage_capacity += 4000
	var town = sim.settlement
	for kind in ["wall", "gate", "guard_tower"]:
		town.grant_blueprint(kind)
	var edge: Array = []
	for section in town.owned:
		for x in 8:
			for y in 8:
				var cell: Vector2i = preload("res://scripts/core/valley.gd").first_cell(section) + Vector2i(x, y)
				if [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return not town.owned.has(town.section_of(cell + d))):
					edge.append(cell)
	edge.sort()
	var made := 0
	for cell in edge:
		if made >= walls:
			break
		for good in ["wood", "scrap", "planks", "metal"]:
			sim.inventory.receive_worker(good, 60)
		if town.place("guard_tower" if made in [10, 30] else ("gate" if made % 8 == 4 else "wall"), cell, false):
			made += 1
	for good in sim.inventory.stock_snapshot():
		sim.inventory._take(good, maxi(0, sim.inventory.stock_of(good) - 30))
	sim.inventory.storage_capacity -= 4000
	for kind in ["shooter", "tank", "shooter", "medic", "ranger", "breaker"]:
		sim.guards.add(kind)
	sim.strategy.ammo_locker = sim.strategy.locker_capacity()
	sim.sync_stations()

func _run() -> void:
	Save.clear(PATH)
	world = MAIN.instantiate()
	world.save_path = PATH
	root.size = Vector2i(540, 960)
	root.add_child(world)
	world.autosave_enabled = false
	for i in 5:
		await process_frame
	world.close_guide()
	var winter := "--winter" in OS.get_cmdline_user_args()
	var many := int(_arg("enemies", "0"))
	var sim = world.sim
	_town(sim, int(_arg("buildings", "45")), int(_arg("people", "30")))
	_defences(sim, int(_arg("walls", "60")))
	sim.clock.ticks = (18 if winter else 8) * sim.clock.ticks_per_day + 200
	for i in 40:
		sim.step()
	sim.drain_events()
	world._rebuild_buildings()
	world.ensure_recruit_views()
	world.display_profile.mode = _arg("display", "detail")
	world.display_profile.apply(world)
	if many > 0:
		sim.raids.enabled = true
		sim.raids.clock = 2160.0
		sim.raids.raid = {"points": many, "time": 0.0, "lost": 0, "scale": 1.0}
		for i in many:
			sim.raids.queue.append(["walker", "runner", "walker", "runner", "brute"][i % 5])
		while not sim.raids.queue.is_empty():
			sim.raids._enter(str(sim.raids.queue.pop_front()))
		for u in sim.raids.units: # nobody falls while the clock runs
			u.max_hp = 100000
			u.hp = u.max_hp - 1
			u.damage_out = 1
		var from: Vector3 = sim.raids.spawn_point()
		sim.hero.max_hp = 1000000
		sim.hero.hp = 1000000
		world.place_hero(sim.settlement.open_point_near(from * 0.75))
	for i in 90:
		await process_frame
	if "--profile" in OS.get_cmdline_user_args(): # needs -d: prints what every script function took
		EngineDebugger.profiler_enable("scripts", true)
	var frames: Array = []
	var steps: Array = []
	var calm: Array = []
	var tick: int = sim.clock.ticks
	var last := Time.get_ticks_usec()
	for i in int(_arg("frames", "600")):
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := float(now - last) / 1000.0
		last = now
		frames.append(ms)
		(calm if sim.clock.ticks == tick else steps).append(ms)
		tick = sim.clock.ticks
	if "--profile" in OS.get_cmdline_user_args():
		EngineDebugger.profiler_enable("scripts", false)
	var what := "%s, %d enemies (%d alive)" % ["winter" if sim.clock.season() == "winter" else "summer", many, sim.raids.alive()]
	printerr("RAID %s: %d buildings, %d people, %d guards" % [what, sim.settlement.buildings.size(), sim.workers.size(), sim.guards.units.size()])
	for row in [["all frames", frames], ["frames with a sim step", steps], ["other frames", calm]]:
		if not row[1].is_empty():
			var r := _spread(row[1])
			printerr("RAID   %-24s avg %7.3f  p50 %7.3f  p95 %7.3f  max %7.3f ms" % [row[0], r[0], r[1], r[2], r[3]])
	if DisplayServer.get_name() != "headless":
		_draw_report(what)
		if _arg("shot", "") != "":
			root.get_texture().get_image().save_png(_arg("shot", ""))
	Save.clear(PATH)
	quit()
