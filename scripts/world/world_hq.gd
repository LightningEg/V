extends RefCounted
## HQ falling is a moment, and a run has an end (audit 2026-12-23). When HQ is overrun the camera looks at it cave in,
## then a card says what is gone and what is left; the run goes on. "Start over" opens the card of this run.
## Rules live in scripts/sim/sim_combat.gd; nothing here changes sim state.
const FirstWeapon = preload("res://scripts/ui/first_weapon.gd")
const RunCard = preload("res://scripts/ui/run_card.gd")
const AskCard = preload("res://scripts/ui/ask_card.gd")
const HqRuin = preload("res://scripts/view/look/hq_ruin.gd")
const HqLook = preload("res://scripts/view/look/hq_look.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
## Seconds from the fall to the card.
const SHOWN := 2.1
## The camera needs this long for 20 m, longer for more.
const EASE := 0.45
## This near the hero sees HQ anyway, so the camera may turn to it in the middle of a fight too.
const NEAR := 12.0
## How the camera looks at HQ: what stands in the middle of the screen, and from how far.
const LOOK_AT := Vector3(0, 0, 0.4)
const LOOK_FROM := 13.0
const OVERRUN := "HQ was overrun"
const CURTAIN := Color("#0d1a14")
## Set on the tree when a new run starts, for the world that is made next.
const FRESH := "new_run"
var world
var ruin: HqRuin
## The open card, null when none.
var card
## Seconds since HQ fell while the camera watches it, -1 = it does not.
var moment := -1.0
## What the card will say, {} = nothing: {lost, buildings}.
var news: Dictionary = {}
## 0 = the camera is with the hero, 1 = at HQ.
var look := 0.0
var _was_paused := false

func _init(owner_world) -> void:
	world = owner_world

func setup() -> void:
	ruin = HqRuin.new()
	ruin.setup(world)
	world.add_child(ruin)
	if world.get_tree().has_meta(FRESH):
		_open_curtain(world.get_tree().get_meta(FRESH))

## After a load, and never with a card or a moment of the game before.
func reset() -> void:
	_end_moment()
	news = {}
	look = 0.0
	if card != null:
		card.queue_free()
		card = null
		world.hud.show()
	ruin.show_as(world.sim.combat.hq_down, _level(), true)

func _level() -> int:
	return HqLook.level_for_tier(str(world.sim.housing.settlement_tier))

func update_view() -> void:
	ruin.show_as(world.sim.combat.hq_down, _level())

func fell(event: Dictionary) -> void:
	var lost: Dictionary = news.get("lost", {})
	for good in event["lost"]:
		lost[good] = int(lost.get(good, 0)) + int(event["lost"][good])
	news = {"lost": lost, "buildings": int(news.get("buildings", 0)) + int(event["buildings"])}
	world.hud.toast.clear()
	world.hud.toast.push_urgent(OVERRUN, "✕")
	if world.autonomy.speed > 1 or not str(world.autonomy.goal).is_empty():
		world._stop_observation(OVERRUN, false)
	if ruin.state == HqRuin.DOWN:
		ruin.struck()
	ruin.show_as(true, _level())
	world._save_soon()
	if _calm() and (not world.encounter_active or _far() < NEAR):
		moment = 0.0
		world.player.input_locked = true # nobody walks where he cannot see

func _far() -> float:
	return Rules.planar_delta(world.sim.hero.position, world.settlement.HQ).length()

## Nothing else is open and the game runs: only then the camera or a card may come by itself.
func _calm() -> bool:
	return not world.paused_game and not world.guide_open and not world.management_open and not world.hud.menu.visible and not world.build_mode.active and not world.overview.active and not AskCard.front(world.get_tree())

## Every frame, also while the game is paused.
func frame(delta: float) -> void:
	ruin.tick(delta)
	if moment >= 0.0:
		if _calm():
			moment += delta
		else:
			_end_moment() # somebody opened something: the card waits until it is closed
		if moment >= SHOWN:
			_end_moment()
			_tell()
	elif world.asks_first and world.sim.gear.picking and world.title_page == null and _calm():
		_first_weapon()
	elif not news.is_empty() and _calm() and not world.encounter_active:
		_tell()
	var there: bool = moment >= 0.0 or (card != null and card.name == "FallCard")
	look = move_toward(look, 1.0 if there else 0.0, delta / (EASE * clampf(_far() / 20.0, 1.0, 2.2)))

func _end_moment() -> void:
	if moment >= 0.0:
		moment = -1.0
		world.player.input_locked = world.management_open or world.build_mode.active

## A new run begins with the first weapon (sim_gear.gd, pick_first). Never in a land a test or a tool asked for.
func _first_weapon() -> void:
	_open(FirstWeapon.of(world.sim))
	card.picked.connect(func(kind: String):
		close()
		world.sim.apply({"cmd": "first_weapon", "id": kind}))

## Called after the camera took its place with the hero.
func aim(camera: Camera3D) -> void:
	if look <= 0.0 or world.overview.active or world.camera_rig.blend > 0.0:
		return
	var there := LOOK_AT + camera.global_transform.basis.z * LOOK_FROM
	camera.position = camera.position.lerp(there, smoothstep(0.0, 1.0, look))

# --- the cards ------------------------------------------------------------------------------------
func _tell() -> void:
	world.hud.toast.dismiss_key(OVERRUN)
	_open(RunCard.of_fall(world.sim, news["lost"], int(news["buildings"])))
	news = {}
	card.confirmed.connect(close)
	card.canceled.connect(func():
		close()
		ask_restart())

## The card of this run. Nothing is erased before its gold button.
func ask_restart() -> void:
	if card != null:
		return
	_end_moment()
	_open(RunCard.of_run(world.sim))
	card.confirmed.connect(new_run)
	card.canceled.connect(close)

## The saved run is broken: what is played now is not saved, so say it once and plainly.
func ask_broken() -> void:
	_open(AskCard.new("Your saved run does not open", Kit.texture("triangle-alert"), Kit.WARN, "New run", "Not now"))
	card.about({}, "Nothing is saved until you start a new run")
	card.confirmed.connect(new_run)
	card.canceled.connect(close)

func _open(made) -> void:
	_was_paused = world.paused_game
	if not world.paused_game:
		world.toggle_pause()
	card = made
	world.add_child(card)
	card.text_size(world.text_scale())
	world.hud.hide() # its buttons would shine through and do nothing

func close() -> void:
	if card == null:
		return
	card.hide()
	card.queue_free()
	card = null
	world.hud.visible = world.title_page == null
	if not _was_paused and world.paused_game:
		world.toggle_pause()

func new_run() -> void:
	if not world._erase_save():
		close()
		world.hud.toast.push_urgent("The old run could not be erased. Try again", "✕")
		return
	var tree: SceneTree = world.get_tree()
	tree.set_meta(FRESH, {"sound": world.sound.enabled})
	tree.set_meta("title_off", true)
	card.canceled.disconnect(close) # no way back from here
	# The new land takes a moment to make: a dark screen that says so is drawn first.
	card.frame.hide()
	card.shade.color = CURTAIN
	var line := Kit.title(card.shade, "A new land", 30, Kit.CREAM)
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tree.create_timer(0.08).timeout.connect(func():
		if tree.current_scene != null: # not in tests
			tree.reload_current_scene())

## A run that follows another one in the same sitting: the dark goes away over the new land and catches the taps
## that were meant for the old one. The sound stays as the player had it.
func _open_curtain(was: Dictionary) -> void:
	world.get_tree().remove_meta(FRESH)
	world.sound.enabled = was["sound"]
	world.hud.set_sound_state(world.sound.enabled)
	var curtain := CanvasLayer.new()
	curtain.name = "Curtain"
	curtain.layer = 7
	var dark := ColorRect.new()
	dark.color = CURTAIN
	dark.add_to_group("blocks_joystick")
	curtain.add_child(dark)
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	world.add_child(curtain)
	var fade := curtain.create_tween()
	fade.tween_interval(0.2)
	fade.tween_property(dark, "color:a", 0.0, 0.5)
	fade.tween_callback(curtain.queue_free)
