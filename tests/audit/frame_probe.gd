extends "res://tests/audit/perf_probe.gd"
## Audit probe: what one frame of a big town costs WITHOUT the step of the simulation, how even it is, and which part
## made the slowest frames. 45 buildings, first 36 and then 60 people, the hero walks about, the game saves itself.
## godot --headless --fixed-fps 60 --path . --script res://tests/audit/frame_probe.gd [-- --seconds=20 --people=36,60]
## With a display (xvfb, software drawing is enough) and `-- --draw`: draw calls and triangles instead, for the whole
## town and for its people alone. --shot=file.png keeps the picture. Numbers only compare on the same machine.
const SIM := "res://scripts/sim/sim_world.gd"
const WORLD := "res://scripts/world/bootstrap_world.gd"

## What took how long in this frame: name -> microseconds, own time only (a part inside another is taken out of it).
static var took := {}
static var _open: Array = []
static func begin() -> void:
	_open.append([Time.get_ticks_usec(), 0])
static func done(part: String) -> void:
	var row: Array = _open.pop_back()
	var all: int = Time.get_ticks_usec() - row[0]
	took[part] = int(took.get(part, 0)) + all - int(row[1])
	if not _open.is_empty():
		_open[-1][1] += all

const PROBE := "res://tests/audit/frame_probe.gd"

class Mark extends Node:
	var from := false
	func _process(_delta: float) -> void:
		if from:
			load(PROBE).begin()
		else:
			load(PROBE).done("people")

## A script with a clock round the functions that run by themselves. Made as text, so that a function that is not
## there in an older or newer state of the game is simply left out.
const TIMED := ["_physics_process", "_process", "_apply_sim_events", "_refresh_gather_view", "_update_hud", "_hud_step", "_hud_progress", "_hud_houses", "_hud_machines", "_hud_top", "_hud_sheets", "_hud_land", "_hud_goal", "_hud_goods", "_hud_strip", "_hud_offers", "_hud_places", "_hud_buttons", "_hud_maps", "_update_region_labels", "_animate_buildings",
	"_show_worker_dropoffs", "_sync_buildings", "_save_step", "_warm_next", "_update_dropoff_arrow", "_update_camera", "_refresh_world_labels", "_update_daylight", "_refresh_lamp_pools",
	"_refresh_house_icons", "_refresh_station_icons", "_update_ui_progress", "_apply_touch_sizes", "_refresh_selection", "_update_sites_view", "_update_goal_ribbon", "_offers"]
## More of the world's and the simulation's functions to listen to; another probe fills these before _build.
static var more: Array = []
static var sim_parts: Array = ["advance"]
static func timed(path: String, which: Array) -> GDScript:
	var text := "extends \"%s\"\nconst Probe = preload(\"%s\")\n" % [path, PROBE]
	var seen := {}
	for m in load(path).get_script_method_list():
		if not m["name"] in which or seen.has(m["name"]):
			continue
		seen[m["name"]] = true
		var takes: PackedStringArray = []
		var gives: PackedStringArray = []
		var optional: int = m["args"].size() - m["default_args"].size()
		for i in m["args"].size():
			var name: String = m["args"][i]["name"]
			gives.append(name)
			takes.append(name if i < optional else "%s = %s" % [name, var_to_str(m["default_args"][i - optional])])
		var back: bool = m["return"]["type"] != TYPE_NIL
		text += "func %s(%s)%s:\n\tProbe.begin()\n\t%ssuper(%s)\n\tProbe.done(\"%s\")\n" % [m["name"], ", ".join(takes), " -> " + type_string(m["return"]["type"]) if back else " -> void", "var out = " if back else "", ", ".join(gives), m["name"]]
		if back:
			text += "\treturn out\n"
	var made := GDScript.new()
	made.source_code = text
	made.reload()
	return made

func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return fallback

## Milliseconds this program waited for a free processor so far: other programs' work is not ours.
func _waited() -> int:
	var file := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	return int(file.get_line().get_slice(" ", 1)) / 1000 if file != null else 0

func _build(people: int) -> void:
	world = MAIN.instantiate()
	if DisplayServer.get_name() == "headless":
		world.set_script(timed(WORLD, TIMED + more))
		world.sim = timed(SIM, sim_parts).new()
	world.save_path = PATH
	world.save_by_thread = true # as on a phone
	root.size = Vector2i(540, 960)
	root.add_child(world)
	world.autosave_enabled = false
	for i in 5:
		await process_frame
	world.close_guide()
	world.set_free_play(true)
	var sim = world.sim
	_town(sim, 45, 30)
	while sim.workers.size() < people and sim.debug_admit_survivor() >= 0:
		pass
	sim.raids.enabled = false
	for i in 60:
		sim.step()
	sim.drain_events()
	world._rebuild_buildings()
	world.ensure_recruit_views()

func _run() -> void:
	for people in _arg("people", "36,60").split(","):
		Save.clear(PATH)
		await _build(int(people))
		if "--draw" in OS.get_cmdline_user_args():
			await _drawn()
		else:
			await _timed(float(_arg("seconds", "20")))
		world.queue_free()
		await process_frame
		await process_frame
	Save.clear(PATH)
	quit()

func _timed(seconds: float) -> void:
	var sim = world.sim
	world.autosave_enabled = true
	# All the buildings came at once: looking at every one of them for the first time is not what a frame costs.
	world.save_checkpoint(PATH)
	for i in 120: # models are read ahead first
		world.player.touch_intent = Vector2.RIGHT.rotated(float(i) * 0.02) * 0.8
		await process_frame
	var first := Mark.new()
	var last := Mark.new()
	first.from = true
	world.recruit_root.add_child(first)
	world.recruit_root.move_child(first, 0)
	world.recruit_root.add_child(last)
	var frames: Array = []
	await process_frame
	var then := Time.get_ticks_usec()
	var idle := _waited()
	took = {}
	for i in int(seconds * 60.0):
		world.player.touch_intent = Vector2.RIGHT.rotated(float(i) * 0.02) * 0.8
		if world.paused_game:
			world.toggle_pause()
		await process_frame
		var now := Time.get_ticks_usec()
		var idle_now := _waited()
		var parts := took
		took = {}
		var step: float = float(parts.get("advance", 0)) / 1000.0
		var ms := maxf(0.0, float(now - then - (idle_now - idle)) / 1000.0 - step)
		var rest := ms
		for part in parts:
			if part != "advance":
				rest -= float(parts[part]) / 1000.0
		parts["engine"] = rest * 1000.0
		frames.append([ms, parts, step])
		then = Time.get_ticks_usec()
		idle = _waited()
	if OS.has_environment("SPIKES"):
		for i in frames.size():
			if frames[i][0] > 4.0: print(i, " ", snappedf(frames[i][0], 0.1), " ", frames[i][1])
	first.free()
	last.free()
	var sum := {}
	for f in frames:
		for part in f[1]:
			sum[part] = float(sum.get(part, 0.0)) + float(f[1][part]) / 1000.0
	frames.sort_custom(func(a, b): return a[0] < b[0])
	printerr("FRAME %d people, %d buildings, %d frames without the sim step: p50 %.2f  p95 %.2f  p99 %.2f  max %.2f ms" % [sim.workers.size(), sim.settlement.buildings.size(), frames.size(), frames[frames.size() / 2][0], frames[int(frames.size() * 0.95)][0], frames[int(frames.size() * 0.99)][0], frames[-1][0]])
	var names: Array = sum.keys()
	names.sort_custom(func(a, b): return sum[a] > sum[b])
	printerr("FRAME   mean ms a frame: " + ", ".join(names.slice(0, 10).map(func(p): return "%s %.2f" % [p, sum[p] / frames.size()])))
	for f in frames.slice(-14):
		var parts: Array = f[1].keys().filter(func(p): return p != "advance")
		parts.sort_custom(func(a, b): return f[1][a] > f[1][b])
		printerr("FRAME   %6.2f ms: %s" % [f[0], ", ".join(parts.slice(0, 4).map(func(p): return "%s %.1f" % [p, float(f[1][p]) / 1000.0]))])

func _calls() -> Array:
	var vp := root.get_viewport_rid()
	var out: Array = []
	for type in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS]:
		out.append(RenderingServer.viewport_get_render_info(vp, type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	out.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	return out

## Everybody stands in the picture, in both display modes.
func _drawn() -> void:
	world.set_physics_process(false)
	var sim = world.sim
	for i in sim.workers.size():
		sim.workers[i].position = sim.hero.position + Vector3(float(i % 8) * 1.1 - 3.8, -sim.hero.position.y, float(i / 8) * 1.3 - 5.0)
		sim.workers[i].sheltered = false
		world.recruits[i].bind(sim.workers[i])
		world.recruits[i].set_process(false)
		world.recruits[i]._figure.position = Vector3.ZERO
		if world.recruits[i].has_method("_stand"):
			world.recruits[i]._stand(world.recruits[i]._figure)
	# What the crowd draws for all of them together is counted with the people.
	var shared: Array = world.get_node_or_null("CrowdView").get_children() if world.get_node_or_null("CrowdView") != null else []
	for mode in ["balanced", "detail"]:
		world.display_profile.mode = mode
		world.display_profile.apply(world)
		await _still()
		var all := _calls()
		var kinds := {}
		for n in world.recruit_root.find_children("*", "GeometryInstance3D", true, false):
			if n.is_visible_in_tree():
				kinds[n.get_class()] = int(kinds.get(n.get_class(), 0)) + 1
		for n in shared + [world.recruit_root]:
			n.hide()
		await _still()
		var without := _calls()
		for n in shared + [world.recruit_root]:
			n.show()
		printerr("DRAWN %s, %d people: world %d, shadows %d, screen %d calls, %d triangles; the people alone %d + %d calls, %d triangles, %s" % [mode, sim.workers.size(), all[0], all[1], all[2], all[3], all[0] - without[0], all[1] - without[1], all[3] - without[3], kinds])
	if _arg("shot", "") != "":
		await _still()
		root.get_texture().get_image().save_png(_arg("shot", ""))

func _still() -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
