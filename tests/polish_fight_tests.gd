extends "res://tests/attack_tests.gd"
## The fight itself (polish round, 2026-12-23): the moment of being knocked out, whom the hero strikes, where people
## lie, what the camera shows, what fades and how things fall. Rules first, then the real scene; desktop / headless.
const MAIN := preload("res://scenes/main.tscn")
const Save := preload("res://scripts/core/session_save.gd")
const FightCamera := preload("res://scripts/world/fight_camera.gd")
const EdgeMarks := preload("res://scripts/world/edge_marks.gd")
const PATH := "user://polish_fight.save"
var world

func _run() -> void:
	_knocked_out()
	_target()
	_people()
	_camera()
	await _marks()
	await _scene()
	print("The fight: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func quiet() -> SimWorld:
	var sim := make(5)
	rich(sim, 600)
	sim.raids.enable()
	sim.raids.band_wait = 99999.0
	sim.raids.wait = 99999.0
	sim.drain_events()
	return sim

func foe(sim, at: Vector3, kind: String = "walker"):
	var u = sim.raids._make(sim.raids.ID_BASE + 100 + sim.raids.units.size(), kind, at)
	u.band = true
	u.left = 600.0
	return u

func _knocked_out() -> void:
	var sim := quiet()
	var at := Vector3(5, 0.8, 9)
	sim.hero.teleport(at)
	sim.inventory._cargo["wood"] = 4
	var u = foe(sim, Vector3(5, 0, 10.2), "brute")
	u.max_hp = 9999
	u.hp = 9999
	for i in 3:
		sim.step()
	var vest: int = sim.gear.add("vest") if sim.gear.has_method("add") else 0
	sim.hero.hp = 1
	sim.combat.hurt_hero(9, u.position)
	sim.hero.direction = Vector3(1, 0, 0)
	sim.hero.route.assign([Vector3(20, 0, 9)])
	check(sim.hero.hp == 0 and sim.hero.position.distance_to(at) < 0.5, "the hero falls where he stood")
	var lay := 0
	var moved := 0.0
	var struck := false
	var chosen := false
	sim.drain_events()
	while sim.hero.position.distance_to(at) < 3.0 and lay < 100:
		sim.step()
		lay += 1
		if sim.combat.hero_down <= 0.0:
			break
		moved = maxf(moved, sim.hero.position.distance_to(at))
		struck = struck or sim.drain_events().any(func(e): return str(e["type"]) in ["hero_swing", "hero_impact", "hero_hit", "hero_gathered"])
		chosen = chosen or (sim.combat._choose(u, false).get("type", "") == "hero")
	check(lay >= 11 and lay <= 13, "he lies there for about 1.2 s (%d steps)" % lay)
	check(moved < 0.05 and not struck and not chosen, "nothing moves him, he strikes nobody and nobody goes for him")
	check(sim.hero.hp == int(sim.combat.cfg["hero"]["wake_hp"]) and sim.hero.position.distance_to(sim.hero.spawn) < 0.01, "then he is at HQ with the same health as before")
	check(int(sim.inventory.cargo_snapshot().get("wood", 0)) == 4, "and the bag still full")
	check(sim.hero.route.is_empty(), "a walk that was going on is over")
	sim.step()
	check(sim.hero.position.distance_to(sim.hero.spawn) < 0.01, "he gets up first")
	for i in 8:
		sim.hero.direction = Vector3(1, 0, 0) # the stick is still held
		sim.step()
	check(sim.hero.position.x > sim.hero.spawn.x + 0.5, "and then goes where the stick says")
	check(vest >= 0 and not sim.hero.down, "and is himself again")
	# Struck down again while getting up: no way to be stuck.
	sim.combat.hurt_hero(500, Vector3.ZERO)
	for i in 13:
		sim.step()
	sim.combat.hurt_hero(500, Vector3.ZERO)
	for i in 25:
		sim.step()
	check(sim.hero.hp > 0 and not sim.hero.down, "struck down again while getting up he still comes back")

func _target() -> void:
	var sim := quiet()
	sim.hero.teleport(Vector3(4, 0.8, 9))
	for side in [-1.0, 1.0]:
		var u = foe(sim, Vector3(4 + side * 1.3, 0, 9))
		u.max_hp = 100000
		u.hp = 100000
	var turns := 0
	var blows := 0
	var last := Vector3.ZERO
	for i in 100:
		sim.hero.hp = 100
		sim.step()
		for e in sim.drain_events():
			if e["type"] == "hero_impact":
				blows += 1
				if last != Vector3.ZERO and sim.hero.facing.dot(last) < 0.0:
					turns += 1
				last = sim.hero.facing
	check(blows >= 12 and turns * 2 <= blows, "between two he does not turn at every blow (%d turns in %d blows)" % [turns, blows])
	var a = sim.raids.units[0]
	var b = sim.raids.units[1]
	a.position = Vector3(4, 0, 7.4)
	b.position = Vector3(4, 0, 10.2)
	sim.combat._collect()
	check(sim.combat._keep_target(a, 2.3) == a, "one a little nearer does not draw him away")
	b.position = Vector3(4, 0, 9.9)
	check(sim.combat._keep_target(a, 2.3) == b, "one clearly nearer does")
	a.position = Vector3(4, 0, 5.0)
	b.position = Vector3(4, 0, 11.4)
	check(sim.combat._keep_target(a, 2.3) == b, "out of reach is out of mind")
	a.hp = 0
	check(sim.combat._keep_target(a, 2.3) == b, "so is a dead one")

func _people() -> void:
	var sim := quiet()
	sim.hero.teleport(Vector3(-23, 0.8, -23))
	var w = sim.workers[1]
	var at: Vector3 = sim.settlement.open_point_near(Vector3(6.2, 0, 6.2))
	w.position = at
	w.cargo = 3
	w.cargo_kind = "wood"
	sim.combat.hurt_person(w, 10, at + Vector3(1, 0, 0))
	check(sim.drain_events().any(func(e): return e["type"] == "person_hit" and e["from"] == at + Vector3(1, 0, 0)), "a hit says from where")
	sim.combat.hurt_person(w, 500, at + Vector3(1, 0, 0))
	check(w.health_status == "injured" and w.position.distance_to(at) < 0.6, "who is struck down lies where they fell (%.1f m off)" % w.position.distance_to(at))
	check(w.cargo == 3 and w.cargo_kind == "wood", "with the load on their back")
	var u = foe(sim, at + Vector3(1.5, 0, 0))
	check(sim.combat._choose(u, false).get("type", "") != "person" or int(sim.combat._choose(u, false)["id"]) != 1, "an attacker leaves them alone")
	sim.raids.units.clear()
	var steps := 0
	while w.health_status == "injured" and steps < 400:
		sim.step()
		steps += 1
		if w.health_status == "injured" and w.position.distance_to(at) > 0.6:
			break
	check(absf(steps * 0.1 - float(sim.combat.cfg["people"]["down_seconds"])) < 0.35, "for the same 20 s (%.1f)" % (steps * 0.1))
	check(w.health_status == "healthy" and w.position.distance_to(at) < 1.0, "and gets up there")
	for i in 200:
		sim.step()
	check(w.cargo == 0 or w.position.distance_to(at) > 1.0, "and goes on")
	# In a place nobody can walk away from they lie beside it.
	var wall := built(sim, "sawmill", Vector3(9, 0, 9))
	if not wall.is_empty():
		var c: Vector2 = wall["rect"].get_center()
		w.position = Vector3(c.x, 0, c.y)
		sim.combat.hurt_person(w, 500)
		check(not sim.settlement.worker_nav.is_point_solid(sim.settlement.nav_id(w.position)), "never inside a building")

class Foe extends RefCounted:
	var position := Vector3.ZERO
	var reach := 1.2
	var radius := 0.35
	func is_alive() -> bool:
		return true

func _camera() -> void:
	var c := FightCamera.new()
	var foes: Array = []
	for i in 6:
		var f := Foe.new()
		f.position = Vector3(0.6 * i - 1.5, 0, 7.0)
		foes.append(f)
	var most := 0.0
	var jump := 0.0
	var before := 0.0
	for i in 300:
		if i % 6 == 0:
			c.look(foes, Vector3.ZERO, 0.1)
		c.step(1.0 / 60.0, 17.5)
		jump = maxf(jump, absf(c.lean.z - before))
		before = c.lean.z
		most = maxf(most, 17.5 + c.pull)
	check(c.lean.z > 2.5 and c.lean.z <= 3.05, "it leans to attackers in the south (%.1f m)" % c.lean.z)
	check(most > 20.0 and most <= 20.55, "and pulls back a little (%.1f)" % most)
	check(jump < 0.1, "softly (at most %.3f m a frame)" % jump)
	# They die and new ones come, over and over: the picture must not sway.
	var way := 0.0
	var last := c.lean
	for i in 900:
		if i % 6 == 0:
			var here: Array = foes.slice(0, 1 + (i / 42) % 6)
			for f in here:
				f.position = Vector3(sin(float(i) * 0.31 + here.size()) * 2.5, 0, 6.2 + sin(float(i) * 0.17) * 0.4)
			c.look(here, Vector3.ZERO, 0.1)
		c.step(1.0 / 60.0, 17.5)
		way += c.lean.distance_to(last)
		last = c.lean
	check(way < 2.0 and c.pull > 2.9, "it stays still while they come and go (%.2f m in 15 s)" % way)
	# The player's pinch wins.
	var had := c.take_over()
	for i in 120:
		if i % 6 == 0:
			c.look(foes, Vector3.ZERO, 0.1)
		c.step(1.0 / 60.0, 14.0)
	check(had > 2.9 and c.pull < 0.01, "after a pinch it does not pull again in this fight")
	for i in 600:
		if i % 6 == 0:
			c.look([], Vector3.ZERO, 0.1)
		c.step(1.0 / 60.0, 14.0)
	check(c.lean == Vector3.ZERO and c.pull == 0.0 and not c.on, "and comes to rest when it is over")
	# A slow phone and a long frame.
	for i in 40:
		c.look(foes, Vector3.ZERO, 0.1)
		c.step(0.4, 17.5)
	check(c.lean.z > 2.0 and c.lean.z < 3.3 and c.pull < 3.1, "also at three pictures a second")

func _marks() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(0, 13, 11), Vector3.ZERO)
	await process_frame
	var size: Vector2 = root.get_visible_rect().size
	var m := EdgeMarks.new()
	m.picture = Rect2(Vector2.ZERO, size)
	m.free = m.picture.grow(-30.0)
	m.avoid = [Rect2(0, size.y - 200.0, size.x, 200.0)]
	var here := Foe.new()
	var off := Foe.new()
	m.say(here, Vector3(0, 0.7, 0), 0.0, false, camera)
	m.say(off, Vector3(0.5, 0.7, 11.5), 1.0, false, camera)
	check(m._rows.size() == 1 and m._rows.has(off), "only who is off the picture gets a mark")
	check(m._rows.has(off) and not m.avoid[0].has_point(m._rows[off]["at"]), "beside whatever stands at the edge")
	for i in 90:
		m.finish(1.0 / 60.0)
	check(m._rows.is_empty(), "and it goes when nobody says so any more")
	camera.queue_free()

func saves() -> bool:
	return not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty()

func frames(count: int) -> void:
	for i in count:
		await process_frame

func seconds(s: float) -> void:
	var left := s
	while left > 0.0:
		await process_frame
		left -= root.get_process_delta_time()

func _scene() -> void:
	root.size = Vector2i(540, 960)
	Save.clear(PATH)
	world = MAIN.instantiate()
	world.save_path = PATH
	world.autosave_enabled = false
	root.add_child(world)
	world.autosave_enabled = false
	await frames(5)
	world.close_guide()
	world.set_free_play(true)
	world.set_physics_process(false) # the test takes the steps
	var sim = world.sim
	sim.raids.enabled = true
	sim.raids.wait = 9000.0
	sim.raids.band_wait = 9000.0
	await _down(sim)
	await _falls(sim)
	await _fades(sim)
	await _rest(sim)
	await _together(sim)
	Save.clear(PATH)
	world.queue_free()
	await process_frame

func tick(sim) -> void:
	sim.step()
	world._apply_sim_events()

func _down(sim) -> void:
	var at := Vector3(5, 0.8, 9)
	world.place_hero(at)
	await frames(3)
	var good := true
	var state := [[], []]
	for round in 4:
		world.place_hero(at)
		sim.hero.down = false
		sim.combat.hero_rise = 0.0
		sim.hero.hp = 1
		sim.combat.hurt_hero(50, at + Vector3(1, 0, 0))
		world._apply_sim_events()
		match round:
			1: world.set_management(true, "faction")
			2: world.build_mode_command() if world.has_method("build_mode_command") else world.set_overview(true)
			3: world.player.touch_intent = Vector2(1, 0)
		var where := []
		for i in 26:
			good = good and saves()
			where.append(sim.hero.position)
			tick(sim)
			await process_frame
		good = good and saves() and sim.hero.hp > 0 and not sim.hero.down
		state[0].append(where[5].distance_to(at) < 0.01)
		state[1].append(where[14].distance_to(sim.hero.spawn) < 0.5)
		world.player.touch_intent = Vector2.ZERO
		world.set_management(false)
		world.set_overview(false)
		await frames(2)
	check(good, "a save at every step of it is good, also with a page, the map or the stick in use")
	check(not state[0].has(false) and not state[1].has(false), "and it runs the same way each time")
	# Loaded in the middle of it: awake at HQ.
	world.place_hero(at)
	sim.hero.hp = 1
	sim.combat.hurt_hero(50, at + Vector3(1, 0, 0))
	world._apply_sim_events()
	for i in 4:
		tick(sim)
		await process_frame
	check(world.player._lies >= 0.0, "he is seen lying")
	check(world.save_checkpoint(PATH) and world.load_checkpoint(PATH), "saved and loaded while he lies there")
	await frames(3)
	check(sim.hero.hp == 50 and not sim.hero.down and sim.combat.hero_down == 0.0 and sim.hero.position.distance_to(sim.hero.spawn) < 0.01, "he is awake at HQ")
	check(world.player._lies < 0.0 and world.combat.bars._dark == 0.0, "standing, and the picture is bright")
	if world.paused_game:
		world.toggle_pause()
	world.set_physics_process(false)

func _falls(sim) -> void:
	sim.settlement.grant_blueprint("wall")
	for section in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(2, 1)]:
		sim.settlement.owned[section] = true
	sim.inventory.receive_worker("planks", 30)
	sim.inventory.receive_worker("scrap", 30)
	check(not built(sim, "house", Vector3(8, 0, 8)).is_empty(), "fixture: a house")
	for x in range(9, 13):
		sim.inventory.receive_worker("wood", 10)
		sim.settlement.place("wall", Vector2i(x, _edge_row(sim)), false)
	while not sim.settlement.sites.is_empty():
		sim.sync_sites()
		sim.finish_site(sim.site_ids()[0])
	sim.sync_stations()
	world._rebuild_buildings()
	world._rebuild_sites()
	await frames(3)
	var anchor := Vector2i(11, _edge_row(sim))
	check(sim.settlement.building_at_anchor(anchor) >= 0, "fixture: a wall")
	world.place_hero(Vector3(-6, 0.8, -8))
	sim.combat.hurt_building(anchor, 9999.0)
	tick(sim)
	tick(sim)
	world._rebuild_sites()
	var new_one := func(): return world.site_root.get_children().filter(func(g): return g.visible and not g.is_queued_for_deletion() and Vector2(sim.settlement.cell_center(anchor).x, sim.settlement.cell_center(anchor).z).distance_to(_middle(g)) < 1.0)
	check(world.combat.falling(anchor) and new_one.call().is_empty(), "while a wall falls nothing new stands there")
	await seconds(world.combat.TUMBLE + 0.6)
	check(not world.combat.falling(anchor) and world.combat._fresh.is_empty(), "the fall ends")
	check(new_one.call().size() == 1, "then its plan is there")

## Walls stand at the edge of the land only.
func _edge_row(sim) -> int:
	for y in range(0, 24):
		if sim.settlement.owned.has(sim.settlement.section_of(Vector2i(11, y))) and sim.settlement.is_edge(Vector2i(11, y)):
			return y
	return 0

func _middle(group: Node3D) -> Vector2:
	for mesh in group.find_children("*", "MeshInstance3D", true, false):
		var c: Vector3 = mesh.global_transform * mesh.get_aabb().get_center()
		return Vector2(c.x, c.z)
	return Vector2.INF

func _fades(sim) -> void:
	var view = world.resource_view
	view.refresh(sim)
	var id := str(view._alive.keys()[0])
	var still: Transform3D = view._where[id][0][2]
	# Without a screen the engine keeps no places of a MultiMesh; then only the copies are looked at.
	var draws := DisplayServer.get_name() != "headless"
	var gone := func() -> bool: return not draws or view._parts[view._where[id][0][0]].multimesh.get_instance_transform(view._where[id][0][1]).basis.get_scale().x < 0.01
	view.show_through([still.origin + Vector3(0, 0, -1.2)])
	check(view._ghosts.has(id) and view._ghosts.size() <= view.GHOSTS and gone.call(), "a tree over an attacker fades")
	view.hit(id)
	view.animate(0.05)
	check(gone.call(), "and does not come back when it is struck")
	view._shown_revision = -1
	view.refresh(sim)
	check(gone.call() and view._ghosts.size() >= 1, "or when the wood is drawn anew")
	OS.delay_msec(750)
	view.show_through([])
	check(view._ghosts.is_empty() and (not draws or not gone.call()), "then it stands there as before")
	# A building over an attacker, not over the hero.
	var group: Node3D = world.building_root.get_children().filter(func(g): return g.has_meta("hides"))[0]
	var ground: Rect2 = group.get_meta("hides")[0]
	var mesh: MeshInstance3D = group.find_children("*", "MeshInstance3D", true, false)[0]
	var own := [mesh.material_override, mesh.get_active_material(0)]
	var c := ground.get_center()
	world.see_through.follow(Vector3(-20, 0.8, -20), false, [Vector3(c.x, 0, c.y)])
	check([mesh.material_override, mesh.get_active_material(0)] != own, "so does a building in front of one")
	world.see_through.follow(Vector3(-20, 0.8, -20), false, [])
	OS.delay_msec(750)
	world.see_through.follow(Vector3(-20, 0.8, -20), false, [])
	check([mesh.material_override, mesh.get_active_material(0)] == own, "and gets its own look back")

func _rest(sim) -> void:
	# Two goods a looter took stand side by side.
	world.field_feedback.clear()
	world.combat._show_goods({"wood": 2, "scrap": 1}, "-", Vector3(3, 0, 3), Color.WHITE)
	var places: Array = []
	for i in world.field_feedback.labels.size():
		if world.field_feedback.remaining[i] > 0.0:
			places.append(world.field_feedback.bases[i])
	check(places.size() == 2 and absf(places[0].x - places[1].x) > 0.6, "two goods are shown side by side")
	# A Guard who is down gets up in place before he is well again.
	var g = sim.guards.add("tank")
	g.position = Vector3(4, 0, 6)
	tick(sim)
	await frames(4)
	sim.combat.hurt_guard(g, 9999)
	for i in 3:
		tick(sim)
		await process_frame
	var view = world.combat._views[g]
	check(view.figure.clip == "knocked_out", "a Guard who is struck down lies there")
	g.remaining = 0.85
	tick(sim)
	await frames(2)
	check(view.figure.clip == "get_up" and g.state == "down", "and is getting up in the last second")
	# A person who dies is still seen for a moment.
	sim.combat.cfg["people"]["keep_alive"] = 0
	var w = sim.workers[0]
	w.position = Vector3(5, 0, 30)
	world.ensure_recruit_views()
	await frames(3)
	sim.combat.hurt_person(w, 9999, Vector3(6, 0, 30))
	world._apply_sim_events()
	world.recruits[0]._sync()
	check(w.health_status == "dead" and world.recruits[0].visible, "a person who dies out there does not vanish at once")
	await seconds(3.0)
	check(not world.recruits[0].visible, "but is gone a little later")
	check(saves(), "and all that saves")

## Knocked out while HQ falls, a pause in the dark moment, a win while he lies: each alone is fine, so must they be together.
func _together(sim) -> void:
	world.world_hq.reset()
	world.place_hero(Vector3(4, 0.8, 5))
	sim.hero.hp = 1
	await frames(2)
	sim.combat.hurt_hq(99999.0)
	world._apply_sim_events()
	await seconds(1.05)
	check(world.world_hq.moment > 0.0 and world.world_hq.look == 1.0, "fixture: the camera watches HQ fall")
	sim.combat.hurt_hero(50, Vector3(5, 0, 5))
	world._apply_sim_events()
	var darkest := 0.0
	for i in 10:
		tick(sim)
		await seconds(0.1)
		darkest = maxf(darkest, world.combat.bars._dark)
	for i in 20:
		await seconds(0.05)
		if world.world_hq.card != null:
			break
	await frames(3)
	check(world.world_hq.card != null and world.paused_game, "the card comes")
	check(darkest < 0.05 and world.combat.bars._dark == 0.0, "HQ falling and its card are not in the dark (%.2f, %.2f)" % [darkest, world.combat.bars._dark])
	world.world_hq.card.back()
	check(world.world_hq.card == null and not world.paused_game, "the back key on it means go on, not a new run")
	if world.world_hq.card != null:
		world.world_hq.close()
	for i in 12:
		tick(sim)
		await process_frame
	await seconds(1.2)
	check(world.world_hq.look == 0.0 and not world.player.input_locked and not sim.hero.down and sim.hero.hp > 0, "then all goes on")
	world.place_hero(Vector3(10, 0.8, 12))
	sim.hero.hp = 1
	sim.combat.hurt_hero(50, Vector3(11, 0, 12))
	world._apply_sim_events()
	for i in 11:
		tick(sim)
		await process_frame
	check(world.combat.bars._dark > 0.5, "fixture: the dark moment")
	sim.emit_event({"type": "raid_over", "won": true, "lost": 0, "boss": "", "coins": 9, "goods": {}})
	world._apply_sim_events()
	world.toggle_pause()
	await frames(3)
	check(world.combat.bars._dark == 0.0, "a pause then does not leave the screen black")
	world.toggle_pause()
	await frames(2)
	check(world.hud.won.playing() and world.hud.won._age == 0.0, "the picture of a win waits until he is up")
	for i in 8:
		tick(sim)
		await process_frame
	await frames(3)
	check(world.hud.won._age > 0.0 and world.combat.bars._dark < 1.0, "and comes then")
	world.hud.won.stop()
