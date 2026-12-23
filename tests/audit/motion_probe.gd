extends "res://tests/audit/raid_perf_probe.gd"
## Pictures of the movements (needs a screen, xvfb is enough): a strip of frames each for a fight, a falling and a
## rising building, a falling tree and the cheer. --out=folder. Looks only, checks nothing.
## --only=steps (no screen needed, with --fixed-fps 60): how even people, Guards, infected and the hero move, in numbers.
const CELL := Vector2i(360, 360)
var _camera: Camera3D

func _strip(name: String, at: Vector3, frames: int, every: int, size: float = 6.0) -> void:
	var out := Image.create(CELL.x * frames, CELL.y, false, Image.FORMAT_RGB8)
	for k in frames:
		for i in every:
			await process_frame
			_camera.look_at_from_position(at + Vector3(0.0, 0.75, 1.0) * size, at + Vector3(0, 0.6, 0))
			_camera.make_current()
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		out.blit_rect(image, Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * k, 0))
	out.save_png("%s/%s.png" % [_arg("out", "/tmp"), name])
	printerr("MOTION ", name)

## How far each one on the way moves in every frame, against its own middle value: 1.00 is even.
func _steps(sim) -> void:
	_town(sim, 24, 12)
	world._rebuild_buildings()
	world.ensure_recruit_views()
	sim.raids.enabled = true
	sim.raids.raid = {"points": 9, "time": 0.0, "lost": 0, "scale": 1.0}
	for kind in ["walker", "runner", "brute"]:
		sim.raids._enter(kind)
	sim.hero.hp = 9999
	var ways := {"people": [], "infected": [], "hero": []}
	var was := {}
	var runs := {}
	for i in 1500:
		world.player.touch_intent = Vector2.RIGHT.rotated(floorf(float(i) / 120.0) * 1.7) * 0.9
		await process_frame
		var now := {world.player: ["hero", world.player.global_position]}
		for r in world.recruits:
			if r.visible:
				now[r] = ["people", r._shown]
		for unit in world.combat._views:
			var view = world.combat._views[unit]
			if view.fallen < 0.0 and not view.guard:
				now[view] = ["infected", view.position]
		for who in now:
			var step: float = now[who][1].distance_to(was[who][1]) if was.has(who) else 0.0
			if step > 0.004 and step < 1.0:
				runs.get_or_add(who, []).append(step)
			elif runs.has(who):
				_run_done(runs[who], ways[now[who][0]])
				runs.erase(who)
		was = now
	for who in runs:
		if is_instance_valid(who) and was.has(who):
			_run_done(runs[who], ways[was[who][0]])
	for kind in ways:
		var all: Array = ways[kind]
		all.sort()
		if all.size() > 50:
			printerr("STEPS %s, %d frames on the way: a step is %.2f to %.2f of the usual one (1 of 20 shorter, 1 of 20 longer)" % [kind, all.size(), all[all.size() / 20], all[all.size() * 19 / 20]])

## A way of half a second and more, without its first and last bit; every step against the middle one round it.
func _run_done(steps: Array, out: Array) -> void:
	if steps.size() < 30:
		return
	for i in range(8, steps.size() - 8):
		var near: Array = steps.slice(i - 6, i + 7)
		near.sort()
		out.append(steps[i] / near[6])

func _run() -> void:
	Save.clear(PATH)
	world = MAIN.instantiate()
	world.save_path = PATH
	root.size = CELL
	root.add_child(world)
	world.autosave_enabled = false
	for i in 5:
		await process_frame
	world.close_guide()
	world.hud.hide()
	_camera = Camera3D.new()
	_camera.fov = 45.0
	world.add_child(_camera)
	var sim = world.sim
	if _arg("only", "") == "steps":
		await _steps(sim)
		Save.clear(PATH)
		quit()
		return
	_town(sim, 24, 12)
	sim.guards.hire("shooter") if sim.guards.has_method("hire") else null
	world._rebuild_buildings()
	world.ensure_recruit_views()
	sim.raids.enabled = true
	sim.raids.raid = {"points": 9, "time": 0.0, "lost": 0, "scale": 1.0}
	var which := _arg("only", "fight,ruin,rise,tree,cheer").split(",")
	if "fight" in which:
		for kind in ["walker", "runner", "brute"]:
			sim.raids._enter(kind)
		var hero: Vector3 = sim.hero.position + Vector3(0, 0, 14)
		world.place_hero(hero)
		sim.hero.hp = 9999
		for i in sim.raids.units.size():
			sim.raids.units[i].position = hero + Vector3(-2.6 + 2.2 * i, 0, 2.2)
		await _strip("fight", hero, 12, 7, 5.0)
	for e in sim.raids.units:
		e.hp = 0
	if "ruin" in which:
		var b: Dictionary = sim.settlement.buildings[4]
		var c: Vector2 = b["rect"].get_center()
		sim.combat._ruin(b)
		await _strip("ruin", Vector3(c.x, 0, c.y), 10, 6, 8.0)
	if "rise" in which:
		var b: Dictionary = sim.settlement.buildings[4]
		var c: Vector2 = b["rect"].get_center()
		world.celebrate_built({"kind": b["kind"], "point": b["access"]})
		await _strip("rise", Vector3(c.x, 0, c.y), 10, 3, 8.0)
	if "tree" in which:
		var hero: Vector3 = sim.hero.position
		var best := ""
		for id in sim.fields.order:
			var node: Dictionary = sim.fields.nodes[id]
			if str(node["kind"]) == "wood" and int(node["units"]) > 0 and sim.settlement.is_revealed(sim.settlement.section_of(sim.settlement.cell_at(node["point"]))) and (best == "" or hero.distance_to(node["point"]) < hero.distance_to(sim.fields.nodes[best]["point"])):
				best = id
		var at: Vector3 = sim.fields.nodes[best]["point"]
		_camera.look_at_from_position(at + Vector3(0, 6, 8), at)
		_camera.make_current()
		world.resource_view.hit(best)
		sim.fields.take_node(best, 999)
		await _strip("tree", at, 10, 6, 8.0)
	if "cheer" in which:
		world.combat._cheer()
		await _strip("cheer", world.recruits[0].global_position, 6, 8, 4.0)
	Save.clear(PATH)
	quit()
