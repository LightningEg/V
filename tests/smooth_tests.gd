extends "res://tests/audit/raid_perf_probe.gd"
## Owner, 2026-12-22: "The game slows down hard at 30 enemies and when winter came", "Do better animations". The
## shortcuts of a big defended town give the answers of the long way round, saving keeps its promises while it is
## spread over frames, and what moves on the screen comes to rest again. Nothing here measures a phone.
const Fx = preload("res://scripts/view/look/fx.gd")
const Pacer = preload("res://scripts/view/frame_pacer.gd")
const Toast = preload("res://scripts/ui/components/toast.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
var n := 0
var fail := 0

func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func _run() -> void:
	root.size = Vector2i(540, 960)
	Save.clear(PATH)
	world = MAIN.instantiate()
	world.save_path = PATH
	root.add_child(world)
	world.autosave_enabled = false
	for i in 5:
		await process_frame
	world.close_guide()
	world.set_physics_process(false)
	var sim = world.sim
	_town(sim, 30, 20)
	_defences(sim, 50)
	for i in 30:
		sim.step()
	sim.drain_events()
	world._rebuild_buildings()
	world.ensure_recruit_views()
	_same_ways(sim)
	_ways_that_hold(sim)
	_save_after_a_ruin(sim)
	_save_in_parts(sim)
	await _fighters(sim)
	await _in_sight(sim)
	await _foes(sim)
	await _movements(sim)
	_puffs()
	_pacer()
	_toast()
	Save.clear(PATH)
	world.queue_free()
	await process_frame
	print("Smooth: %d/%d" % [n - fail, n])
	quit(0 if fail == 0 else 1)

## Lets the pictures run for so many seconds of play, however fast the machine draws.
func _play(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await process_frame
		left -= root.get_process_delta_time()

func _points(town, seed_value: int, count: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = town.all_goals() + town.opportunity_points
	for b in town.buildings:
		out.append(b["access"])
	for i in count:
		out.append(Vector3(rng.randf_range(-49, 73), 0, rng.randf_range(-49, 73)))
	return out

## Points where the flood and a route search disagree.
func _differences(town, points: Array) -> int:
	var wrong := 0
	town._reach(town.nav)
	for p in points:
		if town.joined(p, town.nav) != (not town.path(town.HQ, p, town.nav).is_empty()):
			wrong += 1
		if town.gets_home(p) != (not town.worker_path(p, town.HQ).is_empty()):
			wrong += 1
	return wrong

func _same_ways(sim) -> void:
	var town = sim.settlement
	var points := _points(town, 3, 700)
	var reached: int = points.filter(func(p): return town.joined(p, town.nav)).size()
	check(reached > 100 and reached < points.size() - 50, "fixture: some places can be reached and some cannot (%d of %d)" % [reached, points.size()])
	check(_differences(town, points) == 0, "\"can people walk there\" is answered like a route search does, everywhere")
	var solid: PackedByteArray = town.nav.get_meta("solid")
	var wrong := 0
	for i in solid.size():
		if town.nav.is_point_solid(Vector2i(i % town.NAV_WIDTH, i / town.NAV_WIDTH) + town.nav.region.position) != (solid[i] == 1):
			wrong += 1
	check(wrong == 0, "the byte map and the route grid block the same cells")
	var rim := 0
	for i in range(town.nav.region.position.x, town.nav.region.end.x):
		for c in [Vector2i(i, town.nav.region.position.y), Vector2i(i, town.nav.region.end.y - 1), Vector2i(town.nav.region.position.x, i), Vector2i(town.nav.region.end.x - 1, i)]:
			rim += 0 if town.nav.is_point_solid(c) else 1
	check(rim == 0, "no gate opens the edge of the map")
	# Buildings go one by one: what is carried over from the map before is what a fresh flood finds.
	var bad := 0
	for k in 14:
		var b: Dictionary = town.buildings[(k * 7) % town.buildings.size()]
		town._reach(town.nav)
		sim.combat._ruin(b)
		var carried: Dictionary = town._reach(town.nav)
		town.nav.remove_meta("reach")
		if carried["cells"] != town._reach(town.nav)["cells"]:
			bad += 1
	check(bad == 0, "after a building fell the map of reachable ground is right (%d wrong of 14)" % bad)
	check(_differences(town, _points(town, 4, 300)) == 0, "and so are the answers")
	sim.sync_stations()

func _ways_that_hold(sim) -> void:
	var town = sim.settlement
	var from: Vector3 = town.HQ
	var tried := 0
	var cut := false
	for b in town.buildings:
		var route: Array = town.worker_path(from, b["access"])
		if route.size() < 8:
			continue
		tried += 1
		if not town.way_holds(from, route, b["access"]):
			check(false, "an untouched way holds")
			return
		if town.way_holds(from, route, from):
			check(false, "a way to somewhere else does not count")
			return
		var middle: Vector3 = route[route.size() / 2]
		var real: AStarGrid2D = town.worker_nav
		town.worker_nav = town._new_nav([Rect2(middle.x - 1.0, middle.z - 1.0, 2.0, 2.0)], true, true)
		cut = not town.way_holds(from, route, b["access"])
		town.worker_nav = real
		if not cut:
			break
	check(tried > 5 and cut, "people keep a way that is still open and look for a new one when something stands in it (%d ways)" % tried)

func _save_after_a_ruin(sim) -> void:
	check(world.save_checkpoint(PATH), "fixture: the town can be saved")
	for kind in ["wall", "gate", "guard_tower", "wall", ""]:
		var gone := false
		for b in sim.settlement.buildings:
			if b["kind"] == kind or kind == "":
				sim.combat._ruin(b)
				gone = true
				break
		if not gone:
			continue
		sim.step()
		var saved: bool = world.save_checkpoint(PATH)
		# The quick check of the running game may not let anything through that loading would refuse.
		check(saved and not Save.decode(Save.read_raw(PATH), world.config).is_empty(), "saved after a fallen %s, and the full check of loading takes it" % (kind if kind != "" else "building"))
	world._apply_sim_events()

func _save_in_parts(sim) -> void:
	Save.clear(PATH)
	world._drop_save()
	world._save_soon()
	check(not world._save_due, "a session without autosave asks for nothing")
	world.autosave_enabled = true
	world.save_elapsed = 0.0
	for i in 4:
		world._save_soon()
	world._save_step()
	check(world._save_copy.is_empty() and not FileAccess.file_exists(PATH), "right after a save the next one waits")
	world.save_elapsed = world.SAVE_GAP
	world._save_step()
	var then: int = sim.clock.ticks
	var copy: PackedByteArray = var_to_bytes(world._save_copy)
	check(not world._save_copy.is_empty() and not FileAccess.file_exists(PATH), "first the game is copied, nothing is written")
	for i in 30:
		sim.step()
	check(var_to_bytes(world._save_copy) == copy, "the game that goes on does not change the copy")
	world._save_step()
	check(world._save_checked and not FileAccess.file_exists(PATH), "then the copy is checked")
	world._save_step()
	check(int(Save.read_raw(PATH).get("sim", {}).get("ticks", -1)) == then and world.save_status == "Saved locally", "then it is written: the game as it was when it was copied")
	world._save_step()
	check(world._save_copy.is_empty() and not world._save_due, "four requests were one save")
	# A save in the middle of it (pause, leaving the app) wins; the older copy never overwrites it.
	world._save_soon()
	world.save_elapsed = world.SAVE_GAP
	world._save_step()
	sim.step()
	world._save_if_enabled()
	var newest: int = sim.clock.ticks
	for i in 3:
		world._save_step()
	check(int(Save.read_raw(PATH)["sim"]["ticks"]) == newest, "a save at once replaces the one that was on its way")
	# Something is wrong with the copy: the file stays.
	world._save_soon()
	world.save_elapsed = world.SAVE_GAP
	world._save_step()
	world._save_copy["workers"] = "broken"
	for i in 3:
		world._save_step()
	check(int(Save.read_raw(PATH)["sim"]["ticks"]) == newest and world.save_status.begins_with("Save failed"), "a copy that fails the check is not written")
	world._save_soon()
	world.save_elapsed = world.SAVE_GAP
	world._save_step()
	world.load_checkpoint(PATH)
	check(world._save_copy.is_empty() and not world._save_due, "loading drops a save that was on its way")
	world._save_soon()
	world.save_elapsed = world.SAVE_GAP
	world._save_step()
	check(world._erase_save(), "restart erases the saved game")
	world._save_soon()
	for i in 4:
		world.save_elapsed = world.SAVE_GAP
		world._save_step()
	check(not FileAccess.file_exists(PATH), "and a save that was on its way does not bring it back")
	world.autosave_enabled = false

func _fighters(_sim) -> void:
	var sim = world.sim
	if world.paused_game:
		world.toggle_pause()
	world.set_physics_process(false)
	sim.raids.enabled = true
	sim.raids.raid = {"points": 9, "time": 0.0, "lost": 0, "scale": 1.0}
	for i in 11:
		sim.raids._enter("walker")
	var before: int = world.combat._views.size()
	var most := 0
	for i in 40:
		var had: int = world.combat._views.size()
		await process_frame
		most = maxi(most, world.combat._views.size() - had)
	check(world.combat._views.size() >= before + 11 and most <= world.combat.NEW_A_FRAME, "a wave gets its figures over several frames, all of them (%d at most in one)" % most)
	# One dies: it falls away from the blow and lies still.
	var unit = sim.raids.units[0]
	var view = world.combat._views[unit]
	var at: Vector3 = view.position
	unit.push = Vector3(4, 0, 0)
	unit.damage(99999)
	sim.step()
	await _play(0.8)
	check(is_instance_valid(view) and view.fallen > 0.3 and view.position.x > at.x + 0.15 and view._slide.length() < 0.2, "a dying one is thrown back by the blow and comes to rest (%.2f m)" % (view.position.x - at.x))

func _in_sight(_sim) -> void:
	var sim = world.sim
	var crowd = world.get_node("CrowdView")
	var unit = sim.raids.units.filter(func(u): return u.is_alive())[0]
	var view = world.combat._views[unit]
	for place in [[world.player.global_position + Vector3(1, 0, 1), true], [Vector3(-44, 0, -44), false], [world.player.global_position + Vector3(1, 0, 1), true]]:
		unit.position = place[0]
		view._to = place[0]
		view._from = place[0]
		view.position = place[0]
		crowd.look(true)
		check(view.figure.awake == place[1] and view.figure.player.active == place[1], "a figure %s" % ("on the screen moves" if place[1] else "far off the screen stands still"))
	var person = world.recruits[0]
	person.position = world.player.global_position
	person._figure.position = Vector3.ZERO
	person.visible = false
	crowd.look(true)
	check(not person._figure.awake, "somebody inside a house does not move either")
	person.visible = true
	crowd.look(true)
	check(person._figure.awake, "and does again outside")
	for u in sim.raids.units:
		u.hp = 0

## Fair warning: the ring is there while a spit is drawn, and gone the moment its infected falls. When an attack is
## over, whoever is left walks off instead of vanishing.
func _foes(_sim) -> void:
	var sim = world.sim
	var combat = world.combat
	var on: bool = sim.raids.enabled
	sim.raids.enabled = false
	sim.raids.units.clear()
	var at: Vector3 = world.player.global_position
	var spitter = sim.raids._make(1201, "spitter", at + Vector3(5, 0, 0))
	var looter = sim.raids._make(1202, "looter", at + Vector3(6, 0, 1))
	spitter.state = "windup"
	spitter.remaining = 0.7
	spitter.aims = [at]
	sim.clock.ticks += 1
	for i in 6:
		await process_frame
	spitter.remaining = 0.4
	await process_frame
	check(combat.foe_fx._mark_count == 1 and combat._views[spitter].wound() > 0.0, "a spit that is drawn shows its ring on the ground")
	spitter.damage(9999)
	await process_frame
	await process_frame
	check(combat.foe_fx._mark_count == 0, "and the ring goes with the one that falls")
	looter.loot = {"steel": 3}
	sim.clock.ticks += 1
	await process_frame
	await process_frame
	var view = combat._views[looter]
	check(view._laden, "a looter with goods carries a full sack")
	sim.raids.units.clear()
	sim.clock.ticks += 1
	await process_frame
	await process_frame
	check(is_instance_valid(view) and view.leaving >= 0.0, "when the attack is over it walks off")
	await _play(view.LEAVES + 0.3)
	check(not is_instance_valid(view) and not combat._views.has(looter), "and is gone after that")
	sim.raids.enabled = on

func _movements(_sim) -> void:
	var sim = world.sim
	var town = sim.settlement
	var combat = world.combat
	var b: Dictionary = town.buildings[0]
	combat.raise(b["anchor"])
	var group: Node3D = combat._building_group(b["anchor"])
	check(group != null and group.transform.basis.y.length() < 0.2, "a finished building starts low")
	await _play(0.8)
	check(group.transform == Transform3D.IDENTITY and combat._moving.is_empty(), "and ends exactly in its place")
	var children: int = combat.fighters_root.get_child_count()
	sim.combat._ruin(b)
	world._apply_sim_events()
	check(is_instance_valid(group) and group.get_parent() == combat.fighters_root and combat._building_group(b["anchor"]) == null, "a destroyed one is out of the town at once, its picture falls")
	await _play(1.9) # the fall, then its plan grows there
	check(not is_instance_valid(group) and combat._moving.is_empty() and combat._ruins.is_empty() and combat.fighters_root.get_child_count() <= children, "and is gone after that")
	# The tree nearest to the hero: a blow shakes it, the last piece fells it.
	var hero: Vector3 = sim.hero.position
	var best := ""
	for id in sim.fields.order:
		if str(sim.fields.nodes[id]["kind"]) == "wood" and int(sim.fields.nodes[id]["units"]) > 0 and world.resource_view._where.has(id) and (best == "" or hero.distance_to(sim.fields.nodes[id]["point"]) < hero.distance_to(sim.fields.nodes[best]["point"])):
			best = id
	var view = world.resource_view
	# (Without a screen the engine keeps no instance transforms, so the pose itself is checked.)
	var still: Transform3D = view._where[best][1][2]
	view.hit(best)
	view.animate(0.03)
	check(view._shaking.has(best) and not view.shaken(still, float(view._shaking[best])).is_equal_approx(still), "a hit tree shakes")
	for i in 20:
		view.animate(0.03)
	check(view._shaking.is_empty() and view.shaken(still, 0.0) == still, "and stands still again")
	var camera := Camera3D.new()
	world.add_child(camera)
	var at: Vector3 = sim.fields.nodes[best]["point"]
	camera.look_at_from_position(at + Vector3(0, 8, 8), at)
	camera.make_current()
	sim.fields.take_node(best, 9999)
	view.refresh(sim)
	check(view._falling.size() == 1, "the last piece of wood fells the tree")
	for i in 80:
		view.animate(0.03)
	check(view._falling.is_empty(), "and it does not stay lying about")
	world.camera.make_current()
	camera.queue_free()
	await process_frame

func _puffs() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	for i in 100:
		Fx.puff(holder, Vector3.ZERO, Fx.DUST, 3)
	check(holder.get_node("Puffs").get_child_count() == Fx.MOST, "small puffs stop at %d at a time" % Fx.MOST)
	var first: CPUParticles3D = holder.get_node("Puffs").get_child(0)
	first.finished.emit()
	Fx.puff(holder, Vector3.ONE, Fx.HIT, 9, 0.1)
	check(holder.get_node("Puffs").get_child_count() == Fx.MOST and first.visible and first.amount == 9, "a finished one is used again")
	holder.queue_free()

func _pacer() -> void:
	var pacer := Pacer.new()
	pacer.start(true)
	for i in 20:
		pacer.judge(16.6)
	check(pacer.scale == 1.0 and pacer.goal == 60, "a fast phone keeps the full picture")
	pacer.judge(24.0)
	pacer.judge(20.0)
	check(pacer.scale < 0.85 and pacer.goal == 60, "a slow one draws fewer pixels as long as that helps (%.1f)" % pacer.scale)
	pacer.judge(16.7)
	for i in 14:
		pacer.judge(16.7)
	check(pacer.scale > 0.85, "and more again when it runs well")
	pacer.start(true)
	pacer.judge(30.0)
	pacer.judge(29.8)
	check(pacer.scale == 1.0 and pacer.goal == 30, "when fewer pixels do not help the picture stays sharp at an even 30")
	pacer.free()

func _toast() -> void:
	var toast := Toast.new()
	root.add_child(toast)
	toast.push("House destroyed", "✕", "fell", 1)
	check(toast.line.text.contains("House destroyed"), "a counted line without a number in it shows (%s)" % toast.line.text)
	toast.push("House destroyed", "✕", "fell", 1)
	check(toast.line.text.contains("×2"), "and counts the next ones")
	toast.queue_free()
