extends "res://tests/order_loop_tests.gd"
## The end of a run (audit 2026-12-23): "Start over" on the first menu page opens our own card and erases nothing by
## itself; HQ falling is seen, told once and stays a ruin until it is mended, also in a save. Desktop / headless.
const AskCard = preload("res://scripts/ui/ask_card.gd")
const RunCard = preload("res://scripts/ui/run_card.gd")
const HqRuin = preload("res://scripts/view/look/hq_ruin.gd")
const Combat = preload("res://scripts/sim/sim_combat.gd")
const PATH := "user://polish-runs-test.save"
var world: World
var sim
var hq

func _run() -> void:
	root.size = Vector2i(540, 960)
	_rules()
	await open()
	await _menu()
	await _broken()
	await _fall()
	await _waits()
	await _saved()
	await _sizes()
	await _new_run()
	_words()
	Save.clear(PATH)
	print("End of a run: %d/%d" % [n - fail, n])
	quit(1 if fail else 0)

func open() -> void:
	world = MAIN.instantiate() as World
	world.save_path = PATH
	Save.clear(PATH)
	root.add_child(world)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	await frames(3)
	sim = world.sim
	hq = world.world_hq

func frames(many: int) -> void:
	for i in many:
		await process_frame

## Frames of a tenth of a second for what world_hq shows, whatever the real frame rate is.
func watch(seconds: float) -> void:
	for i in int(seconds * 10.0):
		hq.frame(0.1)
	await process_frame

func tap(b: Button) -> void:
	hq.card._since -= 1000 # as if the finger came later
	b.pressed.emit()

func knock() -> void:
	sim.combat.hurt_hq(5000.0)
	world._apply_sim_events()

# --- the sim ----------------------------------------------------------------------------------------
func _rules() -> void:
	var s := town()
	s.raids.enable()
	s.combat.hurt_hq(100.0)
	check(not s.combat.hq_down, "a scratched HQ is no ruin")
	s.combat.hurt_hq(5000.0)
	var told := []
	for e in s.drain_events():
		if e["type"] == "hq_fell":
			told.append(e)
	check(s.combat.hq_down and told.size() == 1 and told[0].has("buildings"), "HQ falls once and is a ruin then")
	var record: Dictionary = s.combat.snapshot()
	var content: Dictionary = s.config["content"]["combat"]
	check(record["hq_down"] and Combat.valid_data(record, content, s.workers.size()), "a save with a ruined HQ passes its check")
	var old := record.duplicate(true)
	old.erase("hq_down")
	check(Combat.valid_data(old, content, s.workers.size()), "a save from before has no such field and is fine")
	s.combat.restore(old)
	check(not s.combat.hq_down, "and shows HQ standing")
	record["hq_down"] = 3
	check(not Combat.valid_data(record, content, s.workers.size()), "nonsense in that field is refused")
	record["hq_down"] = true
	s.combat.restore(record)
	var steps := 0
	while s.combat.hq_down and steps < 1000:
		s.step()
		steps += 1
	check(s.combat.hq_hurt == 0.0 and steps > 50 and steps < 400, "it is a ruin until it is mended (%.1f s)" % (steps * 0.1))

# --- the card of the run ----------------------------------------------------------------------------
func _menu() -> void:
	sim.raids.beaten = 3
	sim.neighbors.coins = 137
	sim.gear.add("rifle")
	sim.clock.ticks = 25030
	var ticks: int = sim.clock.ticks
	check(world.save_checkpoint(PATH), "fixture: this run is saved")
	world.hud.toggle_menu()
	await frames(3)
	var opener: Button = world.hud.menu_buttons["start_over"]
	check(opener.is_visible_in_tree() and opener.text == "Start over", "Start over is on the first menu page")
	var under := opener.get_global_rect()
	opener.pressed.emit()
	check(hq.card != null and hq.card.name == "RunCard" and world.paused_game and not world.hud.menu.visible, "it opens the card, and the game waits")
	hq.card.yes.pressed.emit()
	check(FileAccess.file_exists(PATH) and hq.card != null, "a second tap of the same finger does nothing")
	await frames(3)
	check(not hq.card.yes.get_global_rect().intersects(under) and not hq.card.yes.get_global_rect().grow(20).has_point(under.get_center()), "New run is not under the finger that opened it (%s, %s)" % [hq.card.yes.get_global_rect(), under])
	var shown := {}
	for f in RunCard.facts(sim):
		shown[f["id"]] = f["value"]
		var label = hq.card.find_child("Fact_" + str(f["id"]), true, false).find_child("Value", true, false)
		check(label.text == f["value"], "the card shows %s: %s" % [f["name"], f["value"]])
	check(shown["time"] == RunCard.clock_text(sim.clock.seconds()) and shown["people"] == str(sim.workers.size()) and shown["waves"] == "3" and shown["land"] == "1" and shown["coins"] == "137" and shown["weapon"] == "Rifle", "the numbers are those of the run (%s)" % str(shown))
	check(RunCard.clock_text(59.0) == "0 min" and RunCard.clock_text(3599.0) == "59 min" and RunCard.clock_text(4320.0) == "1 h 12", "minutes, then hours")
	check(world.mobile._button_at(world.hud.strip.tiles[0].get_global_rect().get_center()) == null, "no button behind the card can be pressed")
	var back := InputEventKey.new()
	back.keycode = KEY_ESCAPE
	back.pressed = true
	world._unhandled_key_input(back)
	await process_frame
	check(hq.card == null and not world.paused_game and world.hud.visible and sim.clock.ticks >= ticks and FileAccess.file_exists(PATH), "back leaves everything as it was")
	world.toggle_pause()
	hq.ask_restart()
	tap(hq.card.no)
	check(world.paused_game and hq.card == null, "who had paused is still paused after Keep playing")
	world.toggle_pause()

func _broken() -> void:
	hq.ask_broken()
	check(hq.card != null and hq.card.title.text.contains("does not open"), "a save that does not open is said on a card")
	hq.card.back()
	check(hq.card == null and not world.paused_game, "and the game can go on")

# --- the fall ---------------------------------------------------------------------------------------
func _fall() -> void:
	sim.raids.enable()
	sim.inventory.receive_worker("planks", 9)
	world.place_hero(Vector3(4, 0.8, 6))
	world.autonomy.speed = 2
	var before: Dictionary = sim.inventory.stock_snapshot()
	var bodies := [world.get_node("HQRoof").transform, world.get_node("HQLevels/L1").transform]
	hq.update_view()
	knock()
	check(hq.moment == 0.0 and hq.card == null and world.autonomy.speed == 1 and world.player.input_locked, "HQ falls: the camera looks there first, at normal speed")
	check(str(world.hud.toast.active.get("text", "")) == "HQ was overrun" and world.hud.toast.queued.is_empty(), "one message, nothing old in the way")
	await watch(1.0)
	check(hq.look == 1.0 and hq.ruin.state == HqRuin.FALLING, "it caves in while the camera is there")
	var kept: Vector3 = world.camera.position
	world.place_hero(Vector3(14, 0.8, 14))
	world._update_camera(0.0)
	check(world.camera.position.distance_to(kept) < 0.3, "the camera stays at HQ whatever the hero does")
	world.place_hero(Vector3(4, 0.8, 6))
	await watch(1.3)
	check(hq.card != null and hq.card.name == "FallCard" and world.paused_game and not world.player.input_locked, "then the card tells it and the game waits")
	var gone: Control = hq.card.find_child("Lost", true, false)
	var lost := {}
	for kind in before:
		if int(before[kind]) > sim.inventory.stock_of(kind):
			lost[kind] = int(before[kind]) - sim.inventory.stock_of(kind)
	check(lost.has("planks") and gone.get_child_count() == lost.size(), "every good that was lost is on it (%s)" % str(lost))
	check(hq.ruin.state == HqRuin.DOWN and not world.get_node("HQRoof").visible and hq.ruin._ruins["camp"].visible and hq.ruin._smoke.emitting, "HQ is a smoking ruin")
	tap(hq.card.yes)
	await watch(1.0)
	check(hq.card == null and not world.paused_game and hq.look == 0.0, "Go on: the camera is back with the hero")
	while sim.combat.hq_down:
		sim.step()
	world._update_hud()
	check(hq.ruin.state == HqRuin.RISING, "mended, it stands up again")
	await watch(1.0)
	check(hq.ruin.state == HqRuin.WHOLE and world.get_node("HQLevels/L1").visible and not hq.ruin._smoke.emitting and bodies == [world.get_node("HQRoof").transform, world.get_node("HQLevels/L1").transform], "whole, and every part is where it was")
	# A later HQ falls as a later HQ, and grows meanwhile.
	sim.housing.settlement_tier = "engineers"
	hq.update_view()
	knock()
	knock()
	await watch(2.4)
	check(hq.ruin._ruins["post"].visible and not hq.ruin._ruins["camp"].visible, "the concrete HQ has a ruin of its own")
	tap(hq.card.no)
	check(hq.card != null and hq.card.name == "RunCard", "Start over on that card opens the card of the run")
	tap(hq.card.no)
	check(hq.card == null and hq.news.is_empty() and not world.paused_game, "and falling twice in one moment is told once")
	var triangles := 0
	for mesh in hq.ruin.find_children("*Ruin", "MeshInstance3D", true, false):
		triangles = maxi(triangles, mesh.mesh.surface_get_array_len(0) / 3)
	check(triangles > 100 and triangles < 1000, "a ruin has few triangles (%d)" % triangles)
	sim.combat.hq_hurt = 0.0
	sim.combat.hq_down = false
	hq.reset()
	sim.housing.settlement_tier = "survivors"
	hq.update_view()

## Nothing jumps up over what the player has open.
func _waits() -> void:
	var cases := {
		"a sheet": [func(): world.set_management(true, "faction"), func(): world.set_management(false)],
		"a pop-up": [func(): world.hud._open_page("clock"), func(): world.hud.close_menu()],
		"the map": [func(): world.set_overview(true), func(): world.set_overview(false)],
		"the guide": [func(): world.open_guide(), func(): world.close_guide()],
		"building": [func(): world.begin_build_mode("house"), func(): world.cancel_build_mode()],
	}
	for what in cases:
		cases[what][0].call()
		knock()
		await watch(4.0)
		check(hq.card == null and hq.look == 0.0 and not hq.news.is_empty(), "with %s open the card waits" % what)
		cases[what][1].call()
		await watch(0.3)
		check(hq.card != null and hq.card.name == "FallCard", "and comes when %s is closed" % what)
		if hq.card != null:
			tap(hq.card.yes)
		await watch(1.0)
	knock()
	await watch(1.0)
	world.set_management(true, "faction")
	await watch(3.0)
	check(hq.moment < 0.0 and hq.card == null and world.player.input_locked, "a sheet opened while it falls ends the look at it")
	world.set_management(false)
	await watch(0.3)
	check(hq.card != null and not world.player.input_locked, "and the card comes after it")
	tap(hq.card.yes)
	# Far away in a fight of his own.
	world.place_hero(Vector3(30, 0.8, 30))
	var foe = sim.raids._make(sim.raids.ID_BASE + 100, "brute", Vector3(31, 0, 30))
	foe.band = true
	foe.left = 60.0
	for i in 3:
		sim.step()
	world._apply_sim_events()
	check(world.encounter_active, "fixture: the hero fights far from home")
	hq.fell({"lost": {"wood": 2}, "buildings": 1})
	await watch(3.0)
	check(hq.moment < 0.0 and hq.look == 0.0 and hq.card == null and not world.player.input_locked, "a fight far away is not interrupted")
	sim.raids.units.clear()
	for i in 80:
		sim.step()
	world._apply_sim_events()
	await watch(0.3)
	check(hq.card != null and hq.card.find_child("Lost", true, false).get_child_count() == 2, "the card comes after the fight")
	if hq.card != null:
		tap(hq.card.yes)
	world.place_hero(Vector3(4, 0.8, 6))

func _saved() -> void:
	knock()
	await watch(0.5)
	check(world.save_checkpoint(PATH), "a save in the middle of the fall passes")
	check(world.load_checkpoint(PATH), "and loads")
	check(sim.combat.hq_down and hq.ruin.state == HqRuin.DOWN and hq.moment < 0.0 and hq.look == 0.0 and hq.card == null and hq.news.is_empty() and not world.player.input_locked, "loaded: HQ is a ruin at once, without the moment or its card")
	world.toggle_pause()
	knock()
	await watch(3.0)
	check(hq.card != null, "fixture: the card is open")
	check(world.load_checkpoint(PATH) and hq.card == null and world.hud.visible, "loading puts an open card away")
	world.toggle_pause()
	sim.combat.hq_hurt = 0.0
	sim.combat.hq_down = false
	hq.reset()

## Every kind of goods lost, the largest text, a short and a tall phone: all of it stays on the screen.
func _sizes() -> void:
	var all := {}
	for good in sim.inventory.KINDS:
		all[good] = 88
	for size in [Vector2i(540, 960), Vector2i(540, 1200)]:
		root.size = size
		for scale in [1.0, 1.3]:
			for card in [RunCard.of_run(sim), RunCard.of_fall(sim, all, 3)]:
				world.add_child(card)
				card.text_size(scale)
				await frames(3)
				var rect: Rect2 = card.frame.get_global_rect()
				var screen := Rect2(Vector2.ZERO, Vector2(size))
				check(screen.encloses(rect) and screen.encloses(card.yes.get_global_rect()) and rect.encloses(card.yes.get_global_rect()) and card.body.size.x <= card.scroll.size.x + 0.5, "%s fits %s at %d %% (%s)" % [card.name, size, scale * 100, rect])
				check(card.name == "FallCard" or card.body.size.y <= card.scroll.size.y + 0.5, "%s needs no scrolling" % card.name)
				card.free()
	root.size = Vector2i(540, 960)

func _new_run() -> void:
	world.save_checkpoint(PATH)
	world.sound.enabled = false
	hq.ask_restart()
	tap(hq.card.yes)
	check(not FileAccess.file_exists(PATH) and not world.autosave_enabled, "New run erases the old one")
	check(not hq.card.frame.is_visible_in_tree(), "and cannot be tapped twice")
	world._save_soon()
	world._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(hq.card != null and hq.card.is_inside_tree(), "there is no way back into the old run")
	check(not FileAccess.file_exists(PATH), "nor is it saved again")
	var second := MAIN.instantiate() as World
	world.queue_free()
	await frames(3)
	second.save_path = PATH
	root.add_child(second)
	await process_frame
	check(second.get_node_or_null("Curtain") != null and not second.sound.enabled and not has_meta("new_run"), "the new land comes up from the dark, muted as before")
	check(second.selection.is_empty() and not second.paused_game and second.world_hq.card == null and not second.sim.combat.hq_down and second.sim.raids.beaten == 0 and second.sim.neighbors.coins == 0, "and starts clean")
	second.queue_free()
	await frames(3)

## A player never meets the engine's grey window or our own shop talk.
func _words() -> void:
	var bad := []
	var folders := ["res://scripts"]
	while not folders.is_empty():
		var at: String = folders.pop_back()
		for f in DirAccess.get_directories_at(at):
			folders.append(at + "/" + f)
		for f in DirAccess.get_files_at(at):
			if not f.ends_with(".gd"):
				continue
			var text := FileAccess.get_file_as_string(at + "/" + f)
			for word in ["ConfirmationDialog.new", "AcceptDialog.new", "sandbox?"]:
				if text.contains(word):
					bad.append("%s: %s" % [f, word])
	check(bad.is_empty(), "no grey engine windows (%s)" % str(bad))
