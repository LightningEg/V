extends "res://tests/audit/frame_probe.gd"
## Audit probe: the end of a run as the owner plays it (2026-12-27: "I still see some fps drop at end game"). A land
## drawn by lot, about 28 squares of it, 90 buildings, 36 people, 12 Guards, walls and towers, and an attack of danger
## level 8 that never ends and really breaks things. The game saves itself. Says how long frames are and which part of
## the game made the slowest ones. `--early`: the same land at minute 10, to compare with.
## OUTPOST_BAKED=1 godot --headless --fixed-fps 60 --path . --script res://tests/audit/endgame_probe.gd -- [--early]
##   [--calm] [--seconds=20] [--land=7] [--buildings=90] [--people=36]
## With a display and `--draw`: draw calls and triangles instead, the hero in the middle of the town, --shot=file.png.
## OUTPOST_BAKED=1 needs tools/assets/bake_models.gd first. Numbers only compare on the same machine.
const EndSave = preload("res://scripts/core/session_save.gd")
const EndValley = preload("res://scripts/core/valley.gd")
const HOMES := ["house", "warehouse", "house", "sawmill", "farm", "house", "smelter", "well", "lumber_yard", "house", "workshop", "scrap_yard", "warehouse", "herb_garden", "kiln", "drop_point", "ammo_bench", "loom", "flax_field", "quarry"]

func _has(flag: String) -> bool:
	return "--" + flag in OS.get_cmdline_user_args()

func _run() -> void:
	EndSave.clear(PATH)
	world = MAIN.instantiate()
	if DisplayServer.get_name() == "headless" and not _has("profile"):
		world.set_script(timed(WORLD, TIMED))
		world.sim = timed(SIM, ["advance"]).new()
	world.save_path = PATH
	world.start_land = int(_arg("land", "7"))
	root.size = Vector2i(540, 960)
	root.add_child(world)
	world.autosave_enabled = false
	for i in 5:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	world.display_profile.mode = "balanced"
	world.display_profile.apply(world)
	var early := _has("early")
	_grow(int(_arg("squares", "4" if early else "28")), int(_arg("buildings", "20" if early else "90")), int(_arg("people", "12" if early else "36")), 1 if early else 12, 6 if early else 70)
	var sim = world.sim
	if not _has("calm"):
		sim.raids.enable()
		sim.raids.danger = 0.0 if early else 7.0
		sim.raids.clock = 600.0 if early else 3400.0
	else:
		sim.raids.enabled = false
	for i in 40:
		sim.step()
	sim.drain_events()
	world._rebuild_buildings()
	world.ensure_recruit_views()
	world.place_hero(sim.settlement.open_point_near(Vector3(4, 0, 6)))
	sim.hero.max_hp = 1000000
	sim.hero.hp = 1000000
	var foes := 0
	for n in sim.nests.nests:
		foes += n.get("units", []).size()
	printerr("END %s: land %d, %d squares, %d buildings, %d people, %d Guards, %d nests with %d infected" % ["early" if early else "late", world.start_land, sim.settlement.owned.size(), sim.settlement.buildings.size(), sim.workers.size(), sim.guards.units.size(), sim.nests.nests.size(), foes])
	if _has("draw"):
		await _pictures()
	else:
		await _play(float(_arg("seconds", "20")))
	EndSave.clear(PATH)
	quit()

func _grow(squares: int, buildings: int, people: int, guards: int, walls: int) -> void:
	var sim = world.sim
	var town = sim.settlement
	var room: int = sim.inventory.storage_capacity
	sim.inventory.storage_capacity += 6000
	for s in EndValley.all_sections():
		if EndValley.depth(s) <= (0 if squares < 10 else 2):
			town.revealed[s] = true
	while town.owned.size() < squares:
		var next: Array = EndValley.all_sections().filter(func(s): return town.adjacent(s) and not town.nest_sections.has(s) and not town.village_sections.has(s))
		if next.is_empty():
			break
		next.sort_custom(func(a, b): return EndValley.section_center(a).length() < EndValley.section_center(b).length())
		town.owned[next[0]] = true
		if town.land.has_jobs():
			town.give_job(next[0], town.land.best_job(next[0]))
	town.revision += 1
	for kind in HOMES + ["wall", "gate", "guard_tower"]:
		town.grant_blueprint(kind)
	var i := 0
	var misses := 0
	while town.buildings.size() < buildings and misses < HOMES.size():
		for good in ["wood", "scrap", "planks", "metal", "bricks", "tools", "cloth"]:
			sim.inventory.receive_worker(good, 60)
		var kind: String = HOMES[i % HOMES.size()]
		var at := EndValley.section_center(town.owned.keys()[i % town.owned.size()])
		var cell: Vector2i = town.nearest_valid_cell(kind, at)
		misses = 0 if cell.x > -999 and town.place(kind, cell, false) else misses + 1
		i += 1
	var edge: Array = []
	for s in town.owned:
		for x in 8:
			for y in 8:
				var cell: Vector2i = s * 8 + Vector2i(x, y)
				if [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return not town.owned.has(town.section_of(cell + d))):
					edge.append(cell)
	edge.sort()
	var made := 0
	for cell in edge:
		if made >= walls:
			break
		for good in ["wood", "scrap", "planks", "metal", "bricks"]:
			sim.inventory.receive_worker(good, 60)
		if town.place("guard_tower" if made % 12 == 6 else ("gate" if made % 8 == 4 else "wall"), cell, false):
			made += 1
	if squares > 10:
		for b in town.buildings:
			b["level"] = mini(4, town.max_level(b["kind"]) if town.has_method("max_level") else 3)
	sim.sync_stations()
	while sim.workers.size() < people and sim.debug_admit_survivor() >= 0:
		pass
	sim.inventory.storage_capacity = maxi(room, sim.inventory.storage_capacity - 6000)
	for good in sim.inventory.stock_snapshot():
		sim.inventory._take(good, maxi(0, sim.inventory.stock_of(good) - 30))
	var kinds := ["shooter", "tank", "shooter", "medic", "ranger", "breaker"]
	for g in guards:
		sim.guards.add(kinds[g % kinds.size()])
	sim.strategy.ammo_locker = sim.strategy.locker_capacity()
	sim.apply({"cmd": "jobs", "action": "balance"})

## What the step of the simulation is made of (sim_world._mark), taken out of "advance".
static var _marked := 0
static func _part(name: String) -> void:
	var open: Array = load(PROBE)._open
	if open.is_empty():
		return
	var now := Time.get_ticks_usec()
	var ms: int = now - maxi(_marked, open[-1][0])
	_marked = now
	open[-1][1] += ms
	var list: Dictionary = load(PROBE).took
	list["sim: " + name] = int(list.get("sim: " + name, 0)) + ms

## Keeps a big attack going: who falls is followed by the next.
func _feed() -> void:
	var sim = world.sim
	if not sim.raids.enabled:
		return
	sim.strategy.ammo_locker = sim.strategy.locker_capacity()
	var most := 5 if _has("early") else 20
	if sim.raids.raid.is_empty():
		sim.raids.raid = {"points": most, "time": 0.0, "lost": 0, "scale": 1.0}
	var list := ["walker", "runner", "walker"] if _has("early") else ["walker", "runner", "bearer", "leaper", "stomper", "spitter", "runner", "brute", "burster", "howler"]
	var tries := 0
	while sim.raids.alive() < most and tries < 3:
		sim.raids._enter(list[(sim.clock.ticks + tries) % list.size()])
		tries += 1

func _play(seconds: float) -> void:
	var sim = world.sim
	world.autosave_enabled = true
	for i in 240:
		if i % 10 == 0:
			_feed()
		await process_frame
	if _has("profile"): # needs -d: prints what every script function took
		EngineDebugger.profiler_enable("scripts", true)
	var frames: Array = []
	var stood: int = sim.settlement.buildings.size()
	var then := Time.get_ticks_usec()
	var idle := _waited()
	sim.part_done = _part
	took = {}
	for i in int(seconds * 60.0):
		world.player.touch_intent = Vector2.RIGHT.rotated(floorf(float(i) / 120.0) * 1.7) * 0.8
		if world.paused_game:
			world.toggle_pause()
		if i % 10 == 0:
			_feed()
		then = Time.get_ticks_usec()
		idle = _waited()
		took = {}
		await process_frame
		var ms := maxf(0.0, float(Time.get_ticks_usec() - then) / 1000.0 - float(_waited() - idle))
		var parts := took
		var rest := ms
		for part in parts:
			rest -= float(parts[part]) / 1000.0
		parts["engine"] = rest * 1000.0
		frames.append([ms, parts])
	if _has("profile"):
		EngineDebugger.profiler_enable("scripts", false)
	var sum := {}
	for f in frames:
		for part in f[1]:
			sum[part] = float(sum.get(part, 0.0)) + float(f[1][part]) / 1000.0
	frames.sort_custom(func(a, b): return a[0] < b[0])
	printerr("END frames p50 %.2f  p95 %.2f  p99 %.2f  max %.2f ms, mean %.2f; %d foes, %d buildings fell or came" % [frames[frames.size() / 2][0], frames[int(frames.size() * 0.95)][0], frames[int(frames.size() * 0.99)][0], frames[-1][0], sum.values().reduce(func(a, b): return a + b, 0.0) / frames.size(), sim.raids.alive(), absi(stood - sim.settlement.buildings.size())])
	var names: Array = sum.keys()
	names.sort_custom(func(a, b): return sum[a] > sum[b])
	printerr("END   mean ms a frame: " + ", ".join(names.slice(0, 14).map(func(p): return "%s %.2f" % [p, sum[p] / frames.size()])))
	for f in frames.slice(-14):
		var parts: Array = f[1].keys()
		parts.sort_custom(func(a, b): return f[1][a] > f[1][b])
		printerr("END   %6.2f ms: %s" % [f[0], ", ".join(parts.slice(0, 4).map(func(p): return "%s %.1f" % [p, float(f[1][p]) / 1000.0]))])

func _pictures() -> void:
	# Needs --fixed-fps 60. Nothing is drawn while the attack comes in; the game has no particles of the graphics chip.
	RenderingServer.render_loop_enabled = false
	for i in 300:
		if i % 10 == 0:
			_feed()
		await process_frame
	RenderingServer.render_loop_enabled = true
	await _still()
	var all := _calls()
	printerr("DRAWN world %d, shadows %d, screen %d calls, %d triangles" % all)
	for part in world.get_children():
		if part is Node3D and part.visible and not part is Camera3D and not part is Light3D:
			part.hide()
			await _still()
			var less := _calls()
			part.show()
			if all[0] - less[0] >= 3 or all[3] - less[3] > 2000:
				printerr("DRAWN   %-24s %4d calls, %7d triangles" % [part.name, all[0] - less[0], all[3] - less[3]])
	if _arg("shot", "") != "":
		await _still()
		root.get_texture().get_image().save_png(_arg("shot", ""))
