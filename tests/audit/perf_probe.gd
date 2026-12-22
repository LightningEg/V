extends SceneTree
## Audit probe: how long one simulation step, one physics frame, one view frame and one screen refresh take
## in a big town (about 45 buildings, 30 people). Not a gate suite; numbers only compare on the same machine.
## godot --headless --path . --script res://tests/audit/perf_probe.gd [-- --draw]  (--draw needs a display)
const MAIN = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/core/session_save.gd")
const Valley = preload("res://scripts/core/valley.gd")
const PATH := "user://perf-probe.dat"
const KINDS := ["house", "well", "sawmill", "kiln", "farm", "camp", "warehouse", "smelter", "drop_point", "workshop", "herb_garden", "house", "sawmill", "farm", "electronics_lab"]
const TABS := ["faction", "build", "routes", "facts", "chains"]
var world

func _initialize() -> void:
	call_deferred("_run")

func _ms(call: Callable, times: int) -> Array:
	var all: Array = []
	for i in times:
		var t := Time.get_ticks_usec()
		call.call()
		all.append(float(Time.get_ticks_usec() - t) / 1000.0)
	all.sort()
	var sum := 0.0
	for v in all:
		sum += v
	return [sum / all.size(), all[int(all.size() * 0.5)], all[mini(all.size() - 1, int(all.size() * 0.99))], all[-1]]

func _draw_report(caption: String) -> void:
	var vp := root.get_viewport_rid()
	var out: Array = []
	for type in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS]:
		out.append(RenderingServer.viewport_get_render_info(vp, type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	printerr("PERF draw calls %-28s world %d, shadows %d, screen %d, triangles %d" % [caption, out[0], out[1], out[2], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])

func _say(caption: String, r: Array) -> void:
	printerr("PERF %-34s avg %7.3f  p50 %7.3f  p99 %7.3f  max %7.3f ms" % [caption, r[0], r[1], r[2], r[3]])

func _town(sim, buildings: int, people: int) -> void:
	sim.inventory.storage_capacity += 4000
	for turn in 6:
		for x in range(1, 5):
			for y in range(1, 5):
				var section := Vector2i(x, y)
				if not Valley.is_home(section):
					sim.settlement.revealed[section] = true
				if sim.settlement.adjacent(section) and not sim.settlement.nest_sections.has(section):
					sim.settlement.owned[section] = true
	for good in ["wood", "scrap", "food", "planks", "metal", "fuel", "water", "tools"]:
		sim.inventory.receive_worker(good, 300)
	for kind in ["smelter", "workshop", "electronics_lab", "herb_garden"]:
		sim.settlement.grant_blueprint(kind)
	var i := 0
	var misses := 0
	while sim.settlement.buildings.size() < buildings and misses < KINDS.size():
		var kind: String = KINDS[i % KINDS.size()]
		var cell: Vector2i = sim.settlement.nearest_valid_cell(kind, Vector3((i % 5) * 7 - 14, 0, (i / 5 % 5) * 7 - 14))
		misses = 0 if cell.x >= 0 and sim.settlement.place(kind, cell, false) else misses + 1
		i += 1
		for good in ["wood", "scrap", "planks", "metal"]:
			sim.inventory.receive_worker(good, 60)
	sim.sync_stations()
	while sim.workers.size() < people and sim.debug_admit_survivor() >= 0:
		pass
	# Back to the real room, so the town is one a player could have (and its save is accepted).
	sim.inventory.storage_capacity -= 4000
	# The main store only holds what fits: a town with more could not exist, nor be saved.
	var hq: String = sim.inventory.HQ_ID
	for good in sim.inventory.KINDS:
		var over: int = sim.inventory.holder_total(hq) - sim.inventory.holder_capacity(hq)
		if over > 0:
			sim.inventory._change_holder_stock(hq, good, -mini(over, sim.inventory.held(hq, good)))
	for good in sim.inventory.stock_snapshot():
		sim.inventory._take(good, maxi(0, sim.inventory.stock_of(good) - 30))
	sim.apply({"cmd": "jobs", "action": "balance"})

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
	var sim = world.sim
	var t0 := Time.get_ticks_msec()
	_town(sim, 45, 30)
	printerr("PERF town built in %d ms" % (Time.get_ticks_msec() - t0))
	for i in 60:
		sim.step()
	sim.drain_events()
	world._rebuild_buildings()
	printerr("PERF town: %d buildings, %d people, %d stations" % [sim.settlement.buildings.size(), sim.workers.size(), sim.stations.size()])
	world.set_physics_process(false)
	world.set_process(false)
	_say("sim.step", _ms(func(): sim.step(); sim.drain_events(), 100))
	var parts := {"tick_stations": func(): sim.tick_stations(0.1), "autostore": func(): load("res://scripts/sim/sim_autostore.gd").tick(sim), "tick_sites": func(): sim.tick_sites(0.1), "tick_workers": func(): sim.tick_workers(0.1), "carts": func(): sim.carts.step(0.1), "nests": func(): sim.nests.step(0.1), "army": func(): sim.army.step(0.1), "trade_post": func(): sim.trade_post.step(0.1), "hero_work": func(): sim.hero_work.tick(sim, 0.1), "ambitions": func(): sim.ambitions.tick(), "flow.sample": func(): sim.flow.sample(sim), "best_operator": func(): sim.job_board.best_operator_station(sim.workers[0]), "order_needs": func(): sim.job_board.order_needs(), "transport_jobs": func(): sim.job_board.transport_jobs()}
	for part in parts:
		_say("  " + part, _ms(func(): sim.job_board.begin_step(); parts[part].call(); sim.job_board.end_step(), 60))
	world.apply_text_scale(1.0) if world.has_method("apply_text_scale") else null
	_say("world._physics_process", _ms(func(): world._physics_process(1.0 / 60.0), 60))
	_say("world._process (no hud)", _ms(func(): world._hud_elapsed = -9.0; world._process(1.0 / 60.0), 60))
	_say("_update_hud closed", _ms(func(): world._update_hud(), 20))
	for tab in TABS:
		_say("open " + tab, _ms(func(): world.set_management(true, tab), 1))
		_say("  first refresh " + tab, _ms(func(): world._update_hud(), 1))
		world.set_management(true, tab)
		world._update_hud()
		await process_frame
		_say("_update_hud " + tab, _ms(func(): world._update_hud(), 10))
	world.set_management(false)
	_say("rebuild buildings", _ms(func(): world._rebuild_buildings(), 3))
	world.autosave_enabled = true
	_say("autosave", _ms(func(): world._save_if_enabled(); printerr("PERF save: ", world.save_status), 5))
	world.autosave_enabled = false
	_say("place a building", _ms(func(): sim.settlement.place("shelter", sim.settlement.nearest_valid_cell("shelter", Vector3.ZERO), false), 2))
	_say("the step after it", _ms(func(): sim.step(), 1))
	if "--draw" in OS.get_cmdline_user_args():
		world.set_physics_process(true)
		world.set_process(true)
		for i in 30:
			await process_frame
		_draw_report("town")
		var by := {}
		for n in world.find_children("*", "GeometryInstance3D", true, false):
			if n.is_visible_in_tree():
				var top: Node = n
				while top.get_parent() != world:
					top = top.get_parent()
				var key := "%s (%s)" % [str(top.name).rstrip("0123456789@"), n.get_class()]
				by[key] = int(by.get(key, 0)) + 1
		var keys: Array = by.keys()
		keys.sort_custom(func(a, b): return by[a] > by[b])
		for k in keys.slice(0, 16):
			printerr("PERF   %4d visible in %s" % [by[k], k])
		for part in world.get_children():
			if part is Node3D and part.visible and not part is Camera3D and not part is Light3D:
				part.visible = false
				await process_frame
				await process_frame
				_draw_report("without " + str(part.name))
				part.visible = true
	Save.clear(PATH)
	quit()
