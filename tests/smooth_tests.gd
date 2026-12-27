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
	await _one_picture(sim)
	_even_steps()
	await _hud_in_turn(sim)
	_one_tree(sim)
	_puffs()
	_kept_answers(sim)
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

## One picture after the other until the save on its way is written or given up; how many it took.
func _finish_save(checked_only: bool = false) -> int:
	for i in 600:
		if world._save_copy.is_empty() and world._save_task < 0 or checked_only and world._save_checked != 0:
			return i
		if world._save_task >= 0:
			OS.delay_msec(2)
		world._save_step()
	return 600

func _save_in_parts(sim) -> void:
	Save.clear(PATH)
	world._drop_save()
	world._save_soon()
	check(not world._save_due, "a session without autosave asks for nothing")
	world.autosave_enabled = true
	world.save_elapsed = 0.0
	for i in 4:
		world._save_soon()
	check(not world._save_waits() and not FileAccess.file_exists(PATH), "right after a save the next one waits")
	world.save_elapsed = world.SAVE_GAP
	world._save_step()
	var then: int = sim.clock.ticks
	var copy: PackedByteArray = var_to_bytes(world._save_copy)
	check(not world._save_copy.is_empty() and not FileAccess.file_exists(PATH), "first the game is copied, nothing is written")
	for i in 30:
		sim.step()
	check(var_to_bytes(world._save_copy) == copy, "the game that goes on does not change the copy")
	_finish_save(true)
	check(world._save_checked == 1 and not FileAccess.file_exists(PATH), "then the copy is checked")
	_finish_save()
	check(int(Save.read_raw(PATH).get("sim", {}).get("ticks", -1)) == then and world.save_status == "Saved locally", "then it is written: the game as it was when it was copied")
	check(world._save_copy.is_empty() and not world._save_due, "four requests were one save")
	# A save in the middle of it (pause, leaving the app) wins; the older copy never overwrites it.
	world._save_soon()
	world.save_elapsed = world.SAVE_GAP
	world._save_step()
	sim.step()
	world._save_if_enabled()
	var newest: int = sim.clock.ticks
	_finish_save()
	check(int(Save.read_raw(PATH)["sim"]["ticks"]) == newest, "a save at once replaces the one that was on its way")
	# Something is wrong with the copy: the file stays.
	world._save_soon()
	world.save_elapsed = world.SAVE_GAP
	world._save_step()
	world._save_copy["workers"] = "broken"
	_finish_save()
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
	view.position += Vector3(0.7, 0, 0.3)
	crowd._process(0.0)
	var spot: Vector3 = crowd.spots._at[view.figure._place].origin
	check(Vector2(spot.x - view.position.x, spot.z - view.position.z).length() < 0.2, "and the spot stays under its feet in every frame")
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
	var still: Transform3D = view._where[best][0][2]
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

## Owner, 2026-12-23: "kinda smooth but a little bit laggy from here to here". What is counted here is work, not time.
## People are one mesh each; the spots under their feet and the signs over their heads are one picture for all.
func _one_picture(sim) -> void:
	var crowd = world.get_node("CrowdView")
	var hero: Vector3 = sim.hero.position
	for i in sim.workers.size():
		sim.workers[i].position = Vector3(hero.x + float(i % 5) - 2.0, 0, hero.z + float(i / 5) * 0.8 - 1.5)
		sim.workers[i].sheltered = false
		sim.workers[i].health_status = "healthy"
		world.recruits[i].bind(sim.workers[i])
	for i in 3:
		await process_frame
	crowd.look(true)
	var most := 0
	var most_surfaces := 0
	var signs := 0
	for person in world.recruits:
		var drawn: Array = person._figure.find_children("*_figure", "MeshInstance3D", true, false) + person._figure.find_children("*_shadow", "MeshInstance3D", true, false)
		drawn = drawn.filter(func(m): return m.is_visible_in_tree())
		most = maxi(most, drawn.size())
		most_surfaces = maxi(most_surfaces, drawn[0].mesh.get_surface_count())
		signs += person.find_children("*", "Sprite3D", true, false).size()
	check(most == 1 and most_surfaces == 1, "a person is one mesh with one surface (%d, %d)" % [most, most_surfaces])
	check(signs == 0 and crowd.signs.shown() == world.recruits.filter(func(p): return p._role_icon.visible).size() and crowd.signs.shown() > 10, "all signs over heads are one picture (%d in it)" % crowd.signs.shown())
	check(crowd.spots.shown() >= world.recruits.filter(func(p): return p.visible and p._figure.awake).size(), "and so are the spots under the feet (%d in it)" % crowd.spots.shown())
	var one = world.recruits[0]
	var held: int = crowd.signs.shown()
	one.visible = false
	one._role_icon.visible = false
	one._role_icon.changed()
	one._figure.place_spot()
	check(crowd.signs.shown() == held - 1 and crowd.spots._at[one._figure._place] == crowd.Marks.GONE, "who goes into a house takes both along")
	one._seen_key = []
	one._refresh()
	check(one.visible and crowd.signs.shown() == held, "and brings them out again")
	# Calm figures move their limbs in every second frame, a blow always gets every frame.
	crowd._frame = 1.0 / 60.0
	for person in world.recruits:
		person._figure.play("idle")
	crowd.look(true)
	var half: int = world.recruits.filter(func(p): return p._figure.pace == 2).size()
	check(half >= world.recruits.size() - 1, "people who stand about move at half pace (%d of %d)" % [half, world.recruits.size()])
	one._figure.play("knocked_out")
	crowd.look(true)
	check(one._figure.pace == 1, "somebody who falls does not")
	one._figure.play("idle")
	crowd._frame = 1.0 / 30.0
	crowd.look(true)
	check(world.recruits.all(func(p): return p._figure.pace == 1), "and with few frames a second nobody does")
	crowd._frame = 1.0 / 60.0

## The simulation takes ten steps a second; on the screen a person on the way moves the same bit in every frame.
func _even_steps() -> void:
	var person: Node3D = world.Recruit.new()
	root.add_child(person)
	person.sim.position = Vector3(40, 0, 40)
	person.bind(person.sim)
	person.sim.state = "outbound"
	var ticks: int = world.Recruit.ticks[0]
	var least := INF
	var most := 0.0
	var turned := 0.0
	var before: Vector3 = person._shown
	var yaw := 0.0
	for frame in 180:
		var time := float(frame) / 60.0
		if frame % 6 == 0:
			world.Recruit.ticks[0] += 1
			person.sim.position += Vector3(0.25, 0, 0) if frame < 90 else Vector3(0, 0, 0.25)
		world.Recruit.parts[0] = fposmod(time, 0.1) / 0.1 if frame % 6 != 0 else 0.0
		person._process(1.0 / 60.0)
		var way: float = person._shown.distance_to(before)
		if frame > 7 and absi(frame - 92) > 8:
			least = minf(least, way)
			most = maxf(most, way)
		if frame > 20:
			turned = maxf(turned, absf(angle_difference(yaw, person._yaw)))
		yaw = person._yaw
		before = person._shown
	check(least > 0.0 and most <= least * 1.05, "a person walks the same distance in every frame (%.4f to %.4f m)" % [least, most])
	check(turned > 0.05 and turned < 0.5, "and turns a corner bit by bit (at most %.2f of it in one frame)" % turned)
	# What somebody does off the screen shows as soon as he is back in the picture, in a pause too.
	person._figure.set_awake(false)
	person.sim.state = "sleeping"
	person._process(1.0 / 60.0)
	person._process(1.0 / 60.0)
	var clip_unseen: String = person._figure.clip
	person._figure.set_awake(true)
	person._process(1.0 / 60.0)
	check(clip_unseen != "sleep" and person._figure.clip == "sleep", "who fell asleep off the screen lies there when the map shows him (%s)" % person._figure.clip)
	world.Recruit.ticks[0] = ticks
	person.free()
	# The hero runs ahead of the last step; a new one that brings nothing unexpected may not hold him back.
	var hero = world.sim.hero
	var stood: Vector3 = hero.position
	hero.velocity = Vector3(4.4, 0, 0)
	world.player.sync_view(0.0)
	least = INF
	most = 0.0
	before = world.player.global_position
	for frame in range(1, 60):
		if frame % 6 == 0:
			hero.position += hero.velocity * 0.1
		world.player.sync_view(float(frame % 6) / 60.0, 1.0 / 60.0)
		var way: float = world.player.global_position.distance_to(before)
		least = minf(least, way)
		most = maxf(most, way)
		before = world.player.global_position
	check(least > 0.0 and most <= least * 1.05, "and so does the hero (%.4f to %.4f m)" % [least, most])
	hero.velocity = Vector3.ZERO
	world.place_hero(stood)

## The screen's numbers are refreshed in turn: one part in a frame, and a round goes through all of them.
func _hud_in_turn(sim) -> void:
	var seen := {}
	var most := 0
	world._hud_next = 0
	for i in world.HUD_PARTS.size():
		seen[world.HUD_PARTS[world._hud_next]] = true
		world._hud_step(1.0 / 60.0)
		most = maxi(most, world.hud_done)
	check(most == 1 and seen.size() == world.HUD_PARTS.size(), "one part of the HUD in a frame, all %d in a round" % seen.size())
	world._hud_step(1.0 / 20.0)
	check(world.hud_done == 3, "with few frames a second up to three")
	world.town_needs.clear()
	var parts := 0
	world.town_needs.look(sim)
	while not world.town_needs._round.is_empty() and parts < 500:
		parts += 1
		world.town_needs.look(sim)
	var keys: Array = world.town_needs._since.keys()
	var whole: Array = world.TownNeeds.collect(sim).map(func(r): return r["key"])
	keys.sort()
	whole.sort()
	check(parts > 5 and keys == whole and not whole.is_empty(), "what is stuck in the town is read in small parts and comes out the same (%d parts, %d rows)" % [parts, whole.size()])
	# A slow phone has no short parts: a list that got old goes on in every one of them.
	world.town_needs.look(sim)
	world.town_needs._tick = sim.clock.ticks - 15
	world.town_needs.look(sim)
	world.town_needs._tick = sim.clock.ticks - 25
	var waited := 0
	for i in world.HUD_PARTS.size():
		var left: int = world.town_needs._round.size()
		world._hud_step(1.0 / 60.0)
		waited += 1 if left > 0 and world.town_needs._round.size() >= left and world.town_needs.late(sim) else 0
	check(parts > world.HUD_PARTS.size() and waited <= 1, "a list that is late is read on in every frame (waited in %d)" % waited)
	# Nothing over the land blinks while the parts take turns.
	world.set_overview(true)
	world._update_hud()
	var names := func():
		return world.find_children("*", "Label3D", true, false).filter(func(l): return l.visible).map(func(l): return l.get_instance_id())
	for i in world.HUD_PARTS.size():
		world._hud_step(1.0 / 60.0)
	var seen_names: Array = names.call()
	var blinks := 0
	for i in world.HUD_PARTS.size():
		world._hud_step(1.0 / 60.0)
		blinks += 1 if names.call() != seen_names else 0
	check(blinks == 0, "the names over the land do not blink in the overview (%d of %d frames)" % [blinks, world.HUD_PARTS.size()])
	world.set_overview(false)
	# A finger that rests on a list holds the numbers back for two seconds, not for longer.
	world.TouchScroll.touched = true
	world._hud_elapsed = 1.0
	world._hud_next = 5
	world._process(1.0 / 60.0)
	check(world._hud_next == 5, "no number changes under a finger on a list")
	world._hud_elapsed = 2.0
	world._process(1.0 / 60.0)
	check(world._hud_next == 0 and world._hud_elapsed == 0.0, "after two seconds all of them come at once")
	world.TouchScroll.touched = false
	await process_frame

## A tree that is used up is taken out of the picture alone; the others are not drawn anew.
func _one_tree(sim) -> void:
	var view = world.resource_view
	view.refresh(sim)
	var trees: Array = view._alive.keys()
	var gone: String = trees[3]
	var rows := {}
	for id in trees:
		rows[id] = view._where[id]
	sim.fields.nodes[gone]["units"] = 0
	sim.fields._emptied(gone)
	view.refresh(sim)
	var kept: int = trees.filter(func(id): return id != gone and is_same(view._where.get(id), rows[id])).size()
	check(not view._where.has(gone) and kept == trees.size() - 1, "one tree goes, %d stay as they are" % kept)
	var fresh = view.get_script().new()
	root.add_child(fresh)
	fresh.refresh(sim)
	var pieces := func(v): # what stands where, whatever its place in the list
		var out: Array = []
		for id in v._drawn:
			for row in v._drawn[id][3] if not v._drawn[id].is_empty() else []:
				out.append("%s %s %s" % [id, row[0], row[2]])
		out.sort()
		return out
	check(pieces.call(fresh) == pieces.call(view), "and the picture is the same as one drawn anew")
	fresh.free()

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

## What is kept instead of worked out again says the same as working it out, also after what it follows from changed.
func _kept_answers(sim) -> void:
	var homes = sim.housing
	var ticks: int = sim.clock.ticks
	var wrong := 0
	var seasons := {}
	for day in sim.clock.days_per_year() + 1:
		sim.clock.ticks = day * sim.clock.ticks_per_day
		seasons[sim.clock.season()] = true
		var today: bool = sim.clock.season_at(day) == "winter"
		if homes.heating_today() != today or homes.heating_soon() != (today or sim.clock.season_at(day + 1) == "winter"):
			wrong += 1
		for id in homes.house_ids():
			var home: Dictionary = homes.building_of(id)
			if homes.daily_need(home) != homes._daily_need(home) or homes.takes(home) != homes._takes(home) or homes.wanted_goods(home) != homes._wanted_goods(home):
				wrong += 1
			for good in homes.takes(home):
				wrong += 1 if homes.buffer_cap(home, good) != homes._buffer_cap(home, good) else 0
	sim.clock.ticks = ticks
	check(wrong == 0 and seasons.size() == 4 and not homes.house_ids().is_empty(), "what a House takes is right on every day of a year (%d wrong)" % wrong)
	var skills = sim.skills
	var coins: int = sim.neighbors.coins
	wrong = 0
	var could := 0
	for purse in [0, 40, 100000]:
		sim.neighbors.coins = purse
		for branch in skills.BRANCHES:
			var long: bool = skills._defs.keys().any(func(id): return skills._defs[id]["branch"] == branch and not skills._on_people(id) and not skills.finished(id) and skills.problem(id) == "")
			wrong += 1 if long != skills.can_learn_any(branch) else 0
			could += 1 if long else 0
	sim.neighbors.coins = coins
	check(wrong == 0 and could > 0, "the badge on Skills is right for an empty and a full purse (%d wrong)" % wrong)
	wrong = 0
	for row in sim.fields.rows():
		var mine: Array = sim.fields.order.map(func(id): return sim.fields.nodes[id]).filter(func(node): return node["kind"] == row["kind"])
		var live: Array = mine.filter(func(node): return int(node["units"]) > 0)
		if row["total"] != mine.size() or row["live"] != live.size() or row["left"] != live.reduce(func(sum, node): return sum + int(node["units"]), 0):
			wrong += 1
	check(wrong == 0, "the trees and piles are counted right")
	var paths = sim.paths
	var from := Vector3(9.0, 0, 9.0)
	var cell: Vector2i = sim.settlement.cell_at(from)
	var walked := func(): return int(paths.walks.get(cell, 0))
	paths.count_step(9999, from + Vector3(6, 0, 0))
	var before: int = walked.call()
	for i in 5:
		paths.count_step(9999, from)
	var stood: int = walked.call()
	paths.count_step(9999, from + Vector3(6, 0, 0))
	paths.count_step(9999, from)
	check(stood == before + 1 and walked.call() == before + 2, "standing still wears no path, coming back does")
	paths._last.erase(9999)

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
	check(pacer.scale == 1.0 and pacer.plain and pacer.goal == 60, "when fewer pixels do not help the picture stays sharp and gets plainer before the pace drops")
	pacer.judge(16.7)
	for i in 100: # two and a half minutes
		pacer.judge(16.7)
	check(pacer.plain and pacer.goal == 60, "and stays so when that helps")
	pacer.start(true)
	for ms in [30.0, 29.8, 29.8]:
		pacer.judge(ms)
	check(pacer.scale == 1.0 and not pacer.plain and pacer.goal == 30, "when that does not help either: the full picture at an even 30")
	# A town that takes 19-20 ms a picture, or 30, whatever the resolution: the picture must not keep changing.
	for row in [[19.8, 60], [30.0, 30]]:
		pacer.start(true)
		var changes := 0
		for i in 400: # ten minutes
			var was := [pacer.scale, pacer.goal, pacer.plain]
			pacer.judge(maxf(float(row[0]), 1000.0 / pacer.goal))
			changes += 1 if was != [pacer.scale, pacer.goal, pacer.plain] else 0
		check(pacer.scale == 1.0 and pacer.goal == int(row[1]) and changes <= 10, "at %.1f ms a picture it settles instead of twitching (%d changes in ten minutes)" % [row[0], changes])
	pacer.start(true)
	for ms in [30.0, 29.8, 29.8]:
		pacer.judge(ms)
	for i in 40: # a minute at an even 30, then 60 is tried
		pacer.judge(33.3)
	var tried: int = pacer.goal
	pacer.judge(30.0)
	check(tried == 60 and pacer.goal == 60 and pacer.scale == 1.0, "one late moment does not end the try")
	pacer.judge(30.0)
	check(pacer.goal == 30 and pacer.scale == 1.0, "two do, without another try of fewer pixels")
	pacer.free()

func _toast() -> void:
	var toast := Toast.new()
	root.add_child(toast)
	toast.push("House destroyed", "✕", "fell", 1)
	check(toast.line.text.contains("House destroyed"), "a counted line without a number in it shows (%s)" % toast.line.text)
	toast.push("House destroyed", "✕", "fell", 1)
	check(toast.line.text.contains("×2"), "and counts the next ones")
	toast.queue_free()
