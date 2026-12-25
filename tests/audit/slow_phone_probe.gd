extends "res://tests/audit/raid_perf_probe.gd"
## Audit probe: does the picture twitch on a slow phone? Every frame is made to last as long as asked (with some
## unevenness), in real time, and the way everybody goes in it is held against the time it took: 1.00 is even.
## godot --headless --path . --script res://tests/audit/slow_phone_probe.gd -- [--ms=16,28,45,70] [--people=36] [--seconds=8]
## --slower=8: instead, every frame takes eight times as long as its own work here, plus --draw-ms=6 for the drawing, and
## never less than a 60th of a second: a phone with a slow processor. It tells how long the frames are, and how uneven.
## No --fixed-fps: this needs the real clock.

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
	world.set_free_play(true)
	Engine.physics_jitter_fix = float(_arg("fix", str(Engine.physics_jitter_fix)))
	var sim = world.sim
	_town(sim, 45, int(_arg("people", "36")))
	sim.raids.enabled = false
	world._rebuild_buildings()
	world.ensure_recruit_views()
	for i in 60:
		await process_frame
	if _arg("slower", "") != "":
		await _phone(float(_arg("slower", "8")), float(_arg("draw-ms", "6")), float(_arg("seconds", "25")))
		Save.clear(PATH)
		quit()
		return
	for ms in _arg("ms", "16,28,45,70").split(","):
		await _measure(float(ms), float(_arg("seconds", "8")))
	Save.clear(PATH)
	quit()

func _measure(ms: float, seconds: float) -> void:
	var sim = world.sim
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var began := Time.get_ticks_usec()
	var last := began
	var was := {}
	var speeds := {"hero": [], "camera": [], "people": []}
	var back := {"hero": 0, "camera": 0, "people": 0}
	var way := {}
	var from_tick: int = sim.clock.ticks
	var turn := 0
	var shown_delta := 1.0
	while Time.get_ticks_usec() - began < int(seconds * 1000000.0):
		# A long straight way there and back, so that a change of pace is the picture's fault.
		var leg := int(float(Time.get_ticks_usec() - began) / 3000000.0)
		if leg != turn:
			turn = leg
		var settled := fmod(float(Time.get_ticks_usec() - began) / 1000000.0, 3.0) > 1.3 # the turn and the camera's lead are over
		world.player.touch_intent = (Vector2.RIGHT if turn % 2 == 0 else Vector2.LEFT) * 0.9
		var until := last + int(ms * dice.randf_range(0.8, 1.2) * 1000.0)
		while Time.get_ticks_usec() < until:
			OS.delay_usec(200)
		last = Time.get_ticks_usec()
		await process_frame
		# This signal comes before anybody moves: what stands there was put there in the frame before.
		var delta := shown_delta
		shown_delta = root.get_process_delta_time()
		var now := {"hero": world.player.global_position, "camera": world.camera.global_position}
		for r in world.recruits:
			if r.visible and r._figure.awake and r._start.distance_to(r._end) > 0.08 and r._offset == r._goal:
				now[r] = r._shown
		if not settled:
			now = {}
		for who in now:
			if was.has(who):
				var kind: String = who if who is String else "people"
				var step: Vector3 = now[who] - was[who]
				step.y = 0.0
				if step.length() < 1.5:
					if who is String:
						var along := step.x * (1.0 if turn % 2 == 0 else -1.0)
						speeds[kind].append(along / delta)
						if along < -0.003:
							back[kind] += 1
					else:
						speeds[kind].append(step.length() / delta / (who._start.distance_to(who._end) / sim.fixed_step))
						if way.has(who) and step.length() > 0.01 and way[who].dot(step.normalized()) < -0.5:
							back[kind] += 1
						if step.length() > 0.01:
							way[who] = step.normalized()
		was = now
	var ran: float = float(sim.clock.ticks - from_tick) * sim.fixed_step
	printerr("SLOW %3d ms a frame: the town lived %.2f s in %.2f s" % [ms, ran, float(Time.get_ticks_usec() - began) / 1000000.0])
	for kind in speeds:
		var all: Array = speeds[kind].duplicate()
		all.sort()
		if all.size() < 20:
			continue
		var mid: float = maxf(0.01, all[all.size() / 2])
		printerr("SLOW   %-7s %5d steps: pace %.2f; 1 in 20 under %.2f, 1 in 20 over %.2f of it; %d backward" % [kind, all.size(), mid, all[all.size() / 20] / mid, all[all.size() * 19 / 20] / mid, back[kind]])

func _phone(slower: float, draw_ms: float, seconds: float) -> void:
	world.autosave_enabled = true
	world.sim.autostaff.set_enabled(true)
	if int(_arg("enemies", "0")) > 0:
		_attack(int(_arg("enemies", "0")))
	# The game starts with things to read ahead; that is over after a while.
	var warm := Time.get_ticks_msec()
	while Time.get_ticks_msec() - warm < 12000 and (world._warm_wait > 0 or not world._first_work.is_empty() or not world._to_warm.is_empty()):
		await process_frame
	var frames: Array = []
	var work: Array = []
	var from_tick: int = world.sim.clock.ticks
	var began := Time.get_ticks_usec()
	await process_frame
	var last := Time.get_ticks_usec()
	var idle := _waited_usec()
	while Time.get_ticks_usec() - began < int(seconds * 1000000.0):
		world.player.touch_intent = Vector2.RIGHT.rotated(floorf(float(Time.get_ticks_usec() - began) / 2000000.0) * 1.7) * 0.9
		if world.paused_game:
			world.toggle_pause()
		await process_frame
		var own := maxi(0, Time.get_ticks_usec() - last - (_waited_usec() - idle))
		var wanted := maxf(1000.0 / 60.0, float(own) / 1000.0 * slower + draw_ms)
		work.append(float(own) / 1000.0)
		frames.append(wanted)
		while Time.get_ticks_usec() - last < int(wanted * 1000.0):
			OS.delay_usec(100)
		last = Time.get_ticks_usec()
		idle = _waited_usec()
	var lived: float = float(world.sim.clock.ticks - from_tick) * world.sim.fixed_step
	var jumps := 0
	for i in range(1, frames.size()):
		if frames[i] > frames[i - 1] * 1.8 and frames[i] > 30.0:
			jumps += 1
	var r := _spread(frames)
	var w := _spread(work)
	var sorted := frames.duplicate()
	sorted.sort()
	printerr("PHONE x%.0f, %d people, %s enemies: %.0f pictures a second; a frame p50 %.1f  p95 %.1f  p99 %.1f  max %.1f ms; %.1f sudden long ones a second; the town lived %.2f of the time" % [slower, world.sim.workers.size(), _arg("enemies", "0"), 1000.0 / r[0], r[1], r[2], sorted[int(sorted.size() * 0.99)], r[3], float(jumps) / seconds, lived / seconds])
	printerr("PHONE   own work here avg %.2f  p50 %.2f  p95 %.2f  max %.2f ms" % w)

static func _waited_usec() -> int:
	var file := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	return int(file.get_line().get_slice(" ", 1)) / 1000 if file != null else 0

func _attack(many: int) -> void:
	var sim = world.sim
	_defences(sim, 60)
	world._rebuild_buildings()
	sim.raids.enabled = true
	sim.raids.clock = 2160.0
	sim.raids.raid = {"points": many, "time": 0.0, "lost": 0, "scale": 1.0}
	for i in many:
		sim.raids._enter(["walker", "runner", "walker", "runner", "brute"][i % 5])
	for u in sim.raids.units:
		u.max_hp = 100000
		u.hp = u.max_hp - 1
		u.damage_out = 1
	sim.hero.max_hp = 1000000
	sim.hero.hp = 1000000
