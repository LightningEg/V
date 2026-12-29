extends "res://tests/audit/frame_probe.gd"
## Audit probe: what a lot of walls cost (owner, 2026-12-29: "it got laggy ... mostly because when I drop the wall, it
## drops like a lot of things to build"). A town of 45 buildings on 14 lands: quiet; the walls of every open side
## ordered, one tap for each; while they wait for goods; while they are built; when they stand. Whole frames, the step
## of the simulation in them. No drawing. Numbers only compare on the same machine.
## godot --headless --fixed-fps 60 --path . --script res://tests/audit/wall_probe.gd [-- --people=36 --seconds=20 --all]
## --all: one order for all sides instead of one for each. --parts: which part took the slowest frames.
## With a display (xvfb): `-- --draw --no-autosave`: draw calls of the waiting and of the standing walls instead
## (without --no-autosave every run is another valley); --screen: what of them the parts of the screen take.
const Walls = preload("res://scripts/sim/sim_walls.gd")

func _run() -> void:
	Save.clear(PATH)
	if "--parts" in OS.get_cmdline_user_args():
		more = ["_rebuild_sites", "_run_command", "celebrate_built", "_save_soon", "_refresh_path_tiles", "_refresh_see_through", "_spawn_building", "_check_copy"]
		sim_parts = ["advance", "_start_planned_build", "tick_workers", "tick_sites", "tick_stations", "_open_step", "sync_sites", "finish_site"]
	await _build(int(_arg("people", "36")))
	var sim = world.sim
	var town = sim.settlement
	if "--draw" in OS.get_cmdline_user_args():
		await _draws(sim, town)
		Save.clear(PATH)
		quit()
		return
	world.autosave_enabled = true
	world.save_checkpoint(PATH)
	for i in 120:
		await process_frame
	var seconds := float(_arg("seconds", "20"))
	await _frames("quiet", seconds)
	_goods(sim, 0)
	var open: Array = Walls.list(town).filter(func(one): return Walls.states(town)[one["id"]] == "")
	var t := Time.get_ticks_usec()
	world.sides.begin()
	printerr("WALL open the bar: %.1f ms" % (float(Time.get_ticks_usec() - t) / 1000.0))
	var taps: Array = []
	if "--all" in OS.get_cmdline_user_args():
		t = Time.get_ticks_usec()
		world.sides.command("all")
		taps.append(float(Time.get_ticks_usec() - t) / 1000.0)
		await _frames("after the tap", 1.0)
	else:
		for one in open:
			t = Time.get_ticks_usec()
			world.sides.pick(one["id"])
			world.sides.command("place")
			taps.append(float(Time.get_ticks_usec() - t) / 1000.0)
			await process_frame
			await process_frame
	taps.sort()
	printerr("WALL %d sides, a tap: p50 %.1f  max %.1f, all %.0f ms; %d sites, %d plans" % [open.size(), taps[taps.size() / 2], taps[-1], taps.reduce(func(a, b): return a + b, 0.0), town.sites.size(), town.plans.size()])
	await _frames("bar open, waiting", seconds * 0.5)
	world.cancel_build_mode()
	await _frames("waiting for goods", seconds)
	_goods(sim, 400)
	var left := int(_arg("rounds", "8"))
	while (not town.plans.is_empty() or not town.sites.is_empty()) and left > 0:
		await _frames("being built (%d sites, %d plans)" % [town.sites.size(), town.plans.size()], seconds, true)
		left -= 1
	await _frames("standing (%d sites, %d plans)" % [town.sites.size(), town.plans.size()], seconds)
	Save.clear(PATH)
	quit()

## The same town drawn: without walls, with all of them waiting, with all of them standing. The hero stands at the edge.
func _draws(sim, town) -> void:
	world.set_physics_process(false)
	RenderingServer.render_loop_enabled = false
	var open: Array = Walls.list(town).filter(func(one): return Walls.states(town)[one["id"]] == "")
	await _count("no walls")
	_goods(sim, 0)
	for one in open:
		sim.apply({"cmd": "strategy", "action": "wall_side", "id": one["id"], "cell": one["way"], "rotated": false, "tower": ""})
	world._rebuild_sites()
	await _count("%d plans, %d sites" % [town.plans.size(), town.sites.size()])
	if "--waiting" in OS.get_cmdline_user_args():
		return
	var steps := 0
	while (not town.plans.is_empty() or not town.sites.is_empty()) and steps < 9000:
		if steps % 10 == 0:
			_goods(sim, 200)
		sim.step()
		steps += 1
	sim.drain_events()
	world._rebuild_sites()
	world._rebuild_buildings()
	await _count("standing: %d buildings, %d plans" % [town.buildings.size(), town.plans.size()])

func _count(caption: String) -> void:
	for i in 10:
		await process_frame
	RenderingServer.render_loop_enabled = true
	world.display_profile.mode = "balanced"
	world.display_profile.apply(world)
	var side: Array = world.sides._ends(Walls.list(world.sim.settlement)[0])
	var middle: Vector2 = (side[0] + side[1]) * 0.5
	for where in ["street", "map"]:
		if where == "map":
			if world.paused_game:
				world.toggle_pause()
			world.set_overview(true)
			world.overview.focus = Vector3(middle.x, 0, middle.y)
		else:
			world.player.global_position = Vector3(middle.x, world.player.global_position.y, middle.y)
			world.sim.hero.position = world.player.global_position
		world._process(0.016)
		for i in 40:
			world._update_camera()
		await _still()
		world._update_hud() # what the map draws over the land comes with it
		await _still()
		var c := _calls()
		printerr("WALL draw %-7s %-34s world %4d  shadows %4d  screen %4d calls  %7d triangles" % [where if where == "street" or world.map_layer.visible else "no map", caption, c[0], c[1], c[2], c[3]])
		if "--screen" in OS.get_cmdline_user_args():
			await _by_part(c[2])
	if _arg("shot", "") != "":
		root.get_texture().get_image().save_png(_arg("shot", "").replace(".png", "_%s.png" % caption.left(3).strip_edges()))
	world.set_overview(false)
	RenderingServer.render_loop_enabled = false

## Every part of the screen is hidden once: the calls that are gone then are its own.
func _by_part(all: int) -> void:
	var parts: Array = []
	for layer in world.find_children("*", "CanvasLayer", true, false) + [world.map_layer]:
		parts.append(layer)
		for child in layer.get_children():
			if child is Control:
				parts.append(child)
	for part in parts:
		if not is_instance_valid(part) or not part.visible:
			continue
		part.hide()
		await _still()
		var less: int = all - int(_calls()[2])
		part.show()
		if less > 5:
			printerr("WALL      %4d calls: %s (%s)" % [less, part.name, part.get_parent().name])

func _goods(sim, many: int) -> void:
	for good in ["wood", "scrap", "planks", "metal", "tools", "bricks"]:
		sim.inventory._take(good, maxi(0, sim.inventory.stock_of(good) - many))
		if sim.inventory.available(good) < many:
			sim.inventory.receive_worker(good, many - sim.inventory.available(good))

func _frames(caption: String, seconds: float, feed: bool = false) -> void:
	var all: Array = []
	took = {}
	var then := Time.get_ticks_usec()
	var idle := _waited()
	for i in int(seconds * 60.0):
		world.player.touch_intent = Vector2.RIGHT.rotated(float(i) * 0.02) * 0.8
		if world.paused_game:
			world.toggle_pause()
		if feed and i % 60 == 0:
			_goods(world.sim, 200)
			then = Time.get_ticks_usec()
			idle = _waited()
		await process_frame
		var now := Time.get_ticks_usec()
		var idle_now := _waited()
		all.append([maxf(0.0, float(now - then - (idle_now - idle)) / 1000.0), took])
		took = {}
		then = Time.get_ticks_usec()
		idle = _waited()
	var sum := 0.0
	for f in all:
		sum += f[0]
	all.sort_custom(func(a, b): return a[0] < b[0])
	printerr("WALL %-38s avg %5.2f  p95 %5.2f  p99 %5.2f  max %6.2f ms" % [caption, sum / all.size(), all[int(all.size() * 0.95)][0], all[int(all.size() * 0.99)][0], all[-1][0]])
	if "--parts" in OS.get_cmdline_user_args():
		for f in all.slice(-4):
			var parts: Array = f[1].keys()
			parts.sort_custom(func(a, b): return f[1][a] > f[1][b])
			printerr("WALL   %6.2f ms: %s" % [f[0], ", ".join(parts.slice(0, 5).map(func(p): return "%s %.1f" % [p, float(f[1][p]) / 1000.0]))])
