extends "res://tests/audit/raid_perf_probe.gd"
## Pictures of the movements (needs a screen, xvfb is enough): a strip of frames each for a fight, a falling and a
## rising building, a falling tree and the cheer. --out=folder. Looks only, checks nothing.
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
