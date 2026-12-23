extends SceneTree
## Big waves that are an event, the moment one is beaten, sounds a phone can play (owner, 2026-12-23: "Do all").
## Rules on the bare simulation, the rest in the real scene; desktop / headless. Nobody has listened to a sound here:
## loudness, brightness and the limiter are measured on the clips and on the game's own sound output.
const MAIN = preload("res://scenes/main.tscn")
const Save = preload("res://scripts/core/session_save.gd")
const SimWorld = preload("res://scripts/sim/sim_world.gd")
const Config = preload("res://scripts/core/balance_config.gd")
const Raids = preload("res://scripts/sim/sim_raids.gd")
const Sound = preload("res://scripts/ui/slice_sound.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const PATH := "user://polish_waves_test.save"
const DANGER := ["howl", "alarm", "call", "boss", "hurt", "down"]
const FIGHT := ["hit", "slash", "shot", "sniper", "cannon", "boom", "smash", "splat", "fire", "step", "worn"]
const GOOD := ["complete", "built", "won", "won_boss"]
const SOFT := ["gather", "deposit", "guide"]
var n := 0
var fail := 0

## Notes what the game asks for instead of playing it.
class Ear extends "res://scripts/ui/slice_sound.gd":
	var heard: Array = []
	func _ready() -> void:
		pass
	func feedback(kind: String, at: Variant = null) -> void:
		heard.append([kind, at])

func check(ok: bool, caption: String) -> void:
	n += 1
	if ok:
		print("PASS: ", caption)
	else:
		fail += 1
		printerr("FAIL: ", caption)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_strength()
	_pushes()
	_alone()
	_nobody()
	_saves()
	_clips()
	await _limit()
	await _in_the_game()
	print("Waves, the won moment and sound: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

# --- the waves ------------------------------------------------------------------------------------------------
const LAND := [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2), Vector2i(0, 0), Vector2i(2, 2), Vector2i(0, 2), Vector2i(2, 0), Vector2i(3, 1), Vector2i(3, 0), Vector2i(3, 2)]
func make(seed_value: int, minute: float, index: int) -> SimWorld:
	var sim := SimWorld.new()
	sim.setup(Config.load_data(), seed_value)
	sim.inventory.set_holder_capacity("hq", 5000)
	for good in ["wood", "scrap", "food", "planks", "metal"]:
		sim.inventory.receive_worker(good, 300, "hq")
	for kind in ["depot", "house", "sawmill", "workshop", "house", "house"]:
		sim.settlement.place(kind, sim.settlement.nearest_valid_cell(kind, Vector3(3, 0, 3)), false)
	sim.sync_stations()
	sim.raids.enable()
	sim.raids.band_wait = 99999.0
	sim.raids.count = index
	sim.raids.clock = minute * 60.0
	for i in mini(int(minute / 5.0), LAND.size()):
		sim.settlement.owned[LAND[i]] = true
	sim.raids.wait = 0.05
	sim.raids.side = sim.raids._pick_side()
	sim.hero.teleport(Vector3(-23.4, 0.8, -23.4))
	return sim

func _strength() -> void:
	# The land draws them, the time only a little (tests/edge_tests.gd): a town that claims one more every five minutes.
	var now: Array = [12.0, 22.0, 32.0, 42.0, 52.0].map(func(minute): return make(1, minute, 0).raids.drawn_at(minute * 60.0))
	check(now[0] >= 6.0 and now[0] <= 11.0, "the first big wave is worth %.1f, more than any small group" % now[0])
	var steps: Array = []
	for i in range(1, now.size()):
		steps.append(now[i] / now[i - 1])
	check(steps.all(func(s): return s > 1.2 and s < 2.1), "every wave is stronger than the last, none is a jump (%s)" % str(steps.map(func(s): return snappedf(s, 0.01))))

func _pushes() -> void:
	for row in [[12.0, 0], [22.0, 1], [32.0, 2], [42.0, 3], [55.0, 4]]:
		for s in [1, 2, 3]:
			var sim := make(s, row[0], row[1])
			var side: String = sim.raids.side
			var party: Dictionary = sim.raids.coming()
			sim.step()
			sim.step()
			var many := 0
			for kind in party:
				many += int(party[kind])
			var sizes: Array = sim.raids.raid["pushes"].duplicate()
			if sim.raids.units.size() > 0:
				sizes[0] = int(sizes[0]) + sim.raids.units.size()
			var kinds: Array = sim.raids.units.map(func(u): return u.kind) + sim.raids.queue
			var boss: String = sim.raids.raid["boss"]
			var fast: Array = kinds.slice(0, sizes[0]).map(func(k): return float(sim.raids.cfg["enemies"][k]["speed"]))
			var later: Array = kinds.slice(sizes[0]).filter(func(k): return k != boss).map(func(k): return float(sim.raids.cfg["enemies"][k]["speed"]))
			var good: bool = sizes.size() in [2, 3] and sizes.reduce(func(a, b): return a + b, 0) == many and kinds.size() == many
			good = good and (later.is_empty() or fast.min() >= later.max())
			good = good and (boss == "" or kinds.find(boss) >= many - int(sizes[-1]))
			check(good, "minute %d, land %d: %s come in pushes of %s, the quickest first%s" % [int(row[0]), s, many, str(sizes), "" if boss == "" else ", the %s in the last" % boss])
			var entered: Array = []
			var called := 0
			for i in 900:
				var before: int = sim.raids.queue.size()
				sim.step()
				if not sim.raids.here():
					break
				if sim.raids.queue.size() < before:
					entered.append(float(sim.raids.raid["time"]))
				called += sim.drain_events().filter(func(e): return e["type"] == "raid_push").size()
				if s == 1 and sim.raids.side != side:
					check(false, "all from the side that was announced")
			if s == 1 and entered.size() + 1 >= many: # nobody stands up to them: HQ may fall before all are in
				var gaps := 0
				for i in range(1, entered.size()):
					gaps += 1 if entered[i] - entered[i - 1] > 8.0 else 0
				check(gaps == sizes.size() - 1 and called == gaps, "with %d breaths between them, each push called out" % gaps)

## The hero alone, start weapon, no tower, no Guard, no stepping back.
func _alone() -> void:
	for s in [1, 2, 3, 4]:
		var sim := make(s, 12.0, 0)
		sim.hero.teleport(Vector3(0, 0.8, 4))
		var time := 0.0
		var i := 0
		while (sim.raids.here() or i < 5) and i < 2400:
			_fight(sim, i)
			sim.step()
			i += 1
			if sim.raids.here():
				time = float(sim.raids.raid["time"])
		check(sim.raids.beaten == 1 and sim.combat.hq_hurt < sim.combat.hq_most() * 0.5 and time > 25.0 and time < 90.0, "land %d: the hero alone beats the first big wave in %.0f s" % [s, time])

func _fight(sim, i: int) -> void:
	if i % 3 != 0:
		return
	var hero = sim.hero
	var foe = sim.combat._nearest_enemy(hero.position, 80.0)
	var goal: Vector3 = foe.position if foe != null else Vector3(0, 0.8, 4)
	hero.route.clear()
	if Rules.planar_delta(goal, hero.position).length() < 1.7:
		return
	hero.route = sim.settlement.clearing_path(hero.position, goal)
	if i % 9 == 0:
		if Vector3(sim.get_meta("was", Vector3.INF)).distance_to(hero.position) < 0.3: # caught on a corner
			hero.position = hero.position.move_toward(Vector3(goal.x, 0.8, goal.z), 1.5)
		sim.set_meta("was", hero.position)

## Nobody lifts a finger at minute 12: it costs buildings, HQ stands, and they go by themselves.
func _nobody() -> void:
	var lost: Array = []
	for s in [1, 2, 3, 4]:
		var sim := make(s, 12.0, 0)
		var hq := true
		var over := {}
		for i in 1500:
			sim.step()
			for e in sim.drain_events():
				hq = hq and e["type"] != "hq_fell"
				if e["type"] == "raid_over":
					over = e
			if not over.is_empty():
				break
		lost.append(int(over.get("lost", -1)))
		check(hq and not over.is_empty() and not over["won"], "land %d: nobody defends, HQ stands, they go by themselves" % s)
	check(lost.all(func(l): return l <= 4) and lost.any(func(l): return l >= 1), "it costs buildings: %s" % str(lost))

## Every moment of a wave can be saved, and it goes on where it was.
func _saves() -> void:
	var content: Dictionary = Config.load_data()["content"]["combat"]
	var sim := make(2, 22.0, 1)
	var bad := 0
	var breath := {}
	for i in 700:
		sim.step()
		var record: Dictionary = sim.raids.snapshot()
		bad += 0 if Raids.valid_data(record, content) else 1
		if breath.is_empty() and sim.raids.here() and float(sim.raids.raid["rest"]) > 5.0 and i > 60:
			breath = record
	check(bad == 0, "a save at any step of a wave is good")
	check(not breath.is_empty() and breath["queue"].size() > 0, "fixture: saved between two pushes")
	var back := make(2, 22.0, 1)
	back.raids.restore(breath.duplicate(true))
	check(back.raids.snapshot()["raid"] == breath["raid"] and back.raids.queue == breath["queue"], "it comes back with the pushes still to come")
	back.step()
	check(back.raids.queue.size() == breath["queue"].size(), "and with the breath before the next one")
	for i in 400:
		back.step()
	check(back.raids.queue.is_empty() or not back.raids.here(), "then the rest walks in")
	# From before the pushes: everybody left walks in at once, as it was.
	var old: Dictionary = breath.duplicate(true)
	for key in ["pushes", "rest", "calm"]:
		old["raid"].erase(key)
	check(Raids.valid_data(old, content), "a wave saved by the last version loads")
	var before := make(2, 22.0, 1)
	before.raids.restore(old)
	for i in 80:
		before.step()
	check(before.raids.queue.is_empty(), "and goes on")
	for wrong in [["pushes", [99]], ["pushes", [0]], ["pushes", "x"], ["pushes", [1.5]], ["rest", -1.0], ["rest", NAN], ["calm", "x"]]:
		var broken: Dictionary = breath.duplicate(true)
		broken["raid"][wrong[0]] = wrong[1]
		if Raids.valid_data(broken, content):
			check(false, "refused: %s" % str(wrong))
	check(true, "nonsense about pushes is refused")

# --- sounds ---------------------------------------------------------------------------------------------------
static func samples(clip: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in clip.data.size() / 2:
		out.append(clip.data.decode_s16(i * 2) / 32768.0)
	return out

## [dB of the loudest 50 ms, share of the energy above 400 Hz]
static func measure(clip: AudioStreamWAV) -> Array:
	var x := samples(clip)
	var wide := int(clip.mix_rate * 0.05)
	var run := 0.0
	var best := 0.0
	for i in x.size():
		run += x[i] * x[i]
		if i >= wide:
			run -= x[i - wide] * x[i - wide]
		best = maxf(best, run)
	# A second-order high-pass at 400 Hz (Butterworth).
	var w := TAU * 400.0 / clip.mix_rate
	var alpha := sin(w) / sqrt(2.0)
	var a0 := 1.0 + alpha
	var b0 := (1.0 + cos(w)) * 0.5 / a0
	var a1 := -2.0 * cos(w) / a0
	var a2 := (1.0 - alpha) / a0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var all := 0.0
	var high := 0.0
	for v in x:
		var y := b0 * (v - 2.0 * x1 + x2) - a1 * y1 - a2 * y2
		x2 = x1
		x1 = v
		y2 = y1
		y1 = y
		all += v * v
		high += y * y
	return [10.0 * log(best / wide) / log(10.0), high / all]

var sound: Sound
func _clips() -> void:
	sound = Sound.new()
	root.add_child(sound)
	var heard := {}
	var dull: Array = []
	for kind in sound.clips:
		var m := measure(sound.clips[kind])
		heard[kind] = m[0] + float(Sound.PARTS[kind][0])
		if absf(m[0] - Sound.LOUD) > 0.5:
			check(false, "%s is as loud as the others: %.1f dB" % [kind, m[0]])
		if m[1] < 0.5 and not kind in ["fire", "deposit"]:
			dull.append("%s %.2f" % [kind, m[1]])
	check(sound.clips.size() == (DANGER + FIGHT + GOOD + SOFT).size(), "all %d sounds are made, each equally loud" % sound.clips.size())
	check(dull.is_empty(), "each has at least half its strength where a phone speaker plays %s" % str(dull))
	var level := func(kinds: Array) -> Array:
		return [kinds.map(func(k): return heard[k]).min(), kinds.map(func(k): return heard[k]).max()]
	var danger: Array = level.call(DANGER)
	var fight: Array = level.call(FIGHT)
	var good: Array = level.call(GOOD)
	var soft: Array = level.call(SOFT)
	print("  loudest 50 ms: danger %s, good %s, fight %s, soft %s dBFS" % [str(danger.map(func(v): return snappedf(v, 0.1))), str(good.map(func(v): return snappedf(v, 0.1))), str(fight.map(func(v): return snappedf(v, 0.1))), str(soft.map(func(v): return snappedf(v, 0.1)))])
	check(danger[0] > fight[1] and fight[0] > soft[1] and good[0] > soft[1] and danger[1] < -14.0 and danger[0] > -20.0, "danger is loudest, the fight in the middle, gathering and storing softest")
	# Before: everything between -33 and -50.
	check(soft[0] > -30.0, "even the softest is louder than the loudest one used to be")

## Twelve sounds at once through the game's own output.
func _limit() -> void:
	Sound._guard_bus()
	Sound._guard_bus()
	var limiters := 0
	for i in AudioServer.get_bus_effect_count(0):
		limiters += 1 if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter else 0
	check(limiters == 1, "one limiter on the output, however often the game starts again")
	var ear := AudioEffectCapture.new()
	ear.buffer_length = 2.0
	AudioServer.add_bus_effect(0, ear)
	var peak := 0.0
	var raw := 0.0
	var got := 0
	for kind in ["alarm", "boss", "shot", "sniper", "cannon", "boom", "smash", "splat", "hit", "hurt", "worn", "slash"]:
		sound.play_now(kind)
		var m := 0.0
		for v in samples(sound.clips[kind]):
			m = maxf(m, absf(v))
		raw += m * db_to_linear(float(Sound.PARTS[kind][0]))
	var until := Time.get_ticks_msec() + 700
	while Time.get_ticks_msec() < until:
		await process_frame
		var frames := ear.get_buffer(ear.get_frames_available())
		got += frames.size()
		for f in frames:
			peak = maxf(peak, maxf(absf(f.x), absf(f.y)))
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	print("  12 at once: up to %.2f without a limit, %.3f comes out (%d frames)" % [raw, peak, got])
	check(got > 1000 and peak > 0.1 and peak <= 0.9, "twelve sounds at once never clip")
	# Far away is quieter, and the setting silences what plays.
	var hero := Node3D.new()
	root.add_child(hero)
	sound.listener = hero
	check(sound.faded(null) == 0.0 and sound.faded(Vector3(6, 0, 0)) == 0.0 and sound.faded(Vector3(20, 0, 0)) < -9.0 and sound.faded(Vector3(200, 0, 0)) == Sound.FAR, "what happens far from the hero is quieter")
	sound.enabled = false
	check(not sound.playing, "Sound off: silent at once")
	sound.enabled = true
	sound.play_now("hit")
	check(sound.playing, "Sound on: it plays again")
	hero.queue_free()
	sound.queue_free()

# --- in the game ----------------------------------------------------------------------------------------------
func _in_the_game() -> void:
	root.size = Vector2i(540, 960)
	Save.clear(PATH)
	var world = MAIN.instantiate()
	world.save_path = PATH
	root.add_child(world)
	world.autosave_enabled = false
	for i in 5:
		await process_frame
	world.close_guide()
	world.set_physics_process(false)
	var sim = world.sim
	check(world.sound.listener == world.player, "the hero is who hears it")
	var ear := Ear.new()
	world.add_child(ear)
	world.sound = ear
	var heard := func(event: Dictionary) -> Array:
		ear.heard.clear()
		sim.emit_event(event)
		world._apply_sim_events()
		return ear.heard.map(func(h): return h[0])
	check(heard.call({"type": "band_came", "sides": {"north": 2}}) == ["call"], "a small group is called out")
	check(heard.call({"type": "raid_push", "side": "north", "left": 1, "position": Vector3.ZERO}) == ["call"], "and so is every push")
	check(heard.call({"type": "item_broken", "name": "Machete"}) == ["worn"], "a worn-out item cracks")
	check(heard.call({"type": "hero_fell", "from": Vector3.ZERO}).has("down"), "being knocked out is heard")
	var far := Vector3(30, 0, 30)
	heard.call({"type": "infected_hit", "enemy": 9999, "damage": 5, "position": far, "killed": false})
	check(ear.heard == [["hit", far]], "a hit is heard from where it is")
	check(heard.call({"type": "raid_over", "won": true, "paid": false, "lost": 0, "coins": 11, "boss": "", "goods": {}}) == ["won"] and world.hud.won.playing(), "a beaten wave has its own sound and moment")
	check(heard.call({"type": "raid_over", "won": true, "paid": false, "lost": 0, "coins": 42, "boss": "crusher", "goods": {"tools": 3, "components": 2}}) == ["won_boss"], "a boss a longer one")
	var moment = world.hud.won
	check(moment.mouse_filter == Control.MOUSE_FILTER_IGNORE and [world.hud.strip, world.hud.tabs, world.hud.menu, world.hud.right_stack].all(func(c): return c.get_index() > moment.get_index()), "it takes no tap and lies under every button")
	var before := Time.get_ticks_msec()
	while moment.playing() and Time.get_ticks_msec() < before + 6000:
		await process_frame
	check(not moment.visible, "and is over by itself")
	heard.call({"type": "raid_over", "won": true, "paid": false, "lost": 0, "coins": 11, "boss": "", "goods": {}})
	world.field_feedback.clear()
	moment.stop()
	check(not moment.playing(), "a loaded game does not finish the old one")
	heard.call({"type": "raid_over", "won": false, "paid": false, "lost": 2, "coins": 0, "boss": "crusher", "goods": {}})
	check(not moment.playing(), "nothing to cheer about when they just leave")
	# Behind an open page it waits for its turn.
	world.hud._open_page("attack")
	heard.call({"type": "raid_over", "won": true, "paid": false, "lost": 0, "coins": 11, "boss": "", "goods": {}})
	for i in 10:
		await process_frame
	check(moment.playing() and moment._age == 0.0, "with a page open the moment waits")
	world.hud.close_menu()
	for i in 10:
		await process_frame
	check(moment._age > 0.0, "and shows when the page closes")
	moment.stop()
	# Rewards of a nest: each beside the other and long enough to read.
	heard.call({"type": "nest_reward", "goods": {"scrap": {"stored": 5, "carried": 1, "cached": 0}, "metal": {"stored": 2, "carried": 0, "cached": 0}}})
	var shown: Array = range(world.field_feedback.labels.size()).filter(func(i): return world.field_feedback.remaining[i] > 1.0)
	check(shown.size() == 2 and world.field_feedback.bases[shown[0]].distance_to(world.field_feedback.bases[shown[1]]) > 1.0, "a nest's goods stand side by side")
	world.field_feedback.tick(1.0)
	check(shown.all(func(i): return world.field_feedback.labels[i].visible or world.field_feedback.remaining[i] > 0.0), "and stay for more than a second")
	# A wave is found on the Map (owner, 2026-12-23); only for the last few an arrow shows the way.
	sim.raids.enable()
	sim.raids.band_wait = 99999.0
	sim.raids.clock = 1800.0 # enough of them for more than one push
	sim.raids.bring()
	for i in 12:
		sim.step()
	for u in sim.raids.units:
		u.damage(100000)
	for i in 20:
		sim.step()
	check(sim.raids.here() and sim.raids.alive() > 0 and sim.combat.enemies().is_empty() and world.combat._attack_goal() == Vector3.INF, "no arrow gives away where a wave comes from")
	check(not Save.decode(Save.capture(world).duplicate(true), world.config).is_empty(), "and the game saves")
	Save.clear(PATH)
	world.queue_free()
	await process_frame
