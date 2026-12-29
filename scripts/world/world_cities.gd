extends RefCounted
## The second city on the screen (owner, 2026-12-24: "I kinda wish the second city to be close to the base"): the card
## that founds it, the walk through the pass, and the convoy on the road. The Convoy page is a part of Trade
## (convoy_view.gd). No rule lives here (scripts/sim/sim_cities.gd). Design: logs/18 §7 and §11.
## THE WALK: the hero goes out by the gate, the picture is dark for a moment, and the hero comes in by the gate of the
## other town. In that moment this town is saved into a few bytes and the other one is read from them, the same way as a
## save file. When it cannot be read nobody goes, and this town plays on.
const Save = preload("res://scripts/core/session_save.gd")
const Cities = preload("res://scripts/sim/sim_cities.gd")
const Far = preload("res://scripts/sim/sim_far_town.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const AskCard = preload("res://scripts/ui/ask_card.gd")
const CartView = preload("res://scripts/view/cart_view.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const WorldHq = preload("res://scripts/world/world_hq.gd")
## Metres from the middle of the pass toward the way out: here the hero leaves, back here it counts again, and here
## they come in on the other side.
const LEAVES := 5.2
const AGAIN := 4.0
const COMES_IN := 2.4
## Seconds until it is dark, and until it is light again.
const DARK := 0.22
const LIGHT := 0.45
## A long picture counts as this much, or the light would be back at once.
const ONE_PICTURE := 0.05
var world
var cart := CartView.new()
var curtain: CanvasLayer
var shade: ColorRect
## "" nothing, "darker", "dark" (one picture is drawn so), "lighter".
var _part := ""
var _time := 0.0
## The hero was away from the edge since the last walk or question.
var _armed := true
var _said := false

func _init(owner_world) -> void:
	world = owner_world

func setup() -> void:
	cart.name = "Convoy"
	world.add_child(cart)

## Every picture, also in a pause (it must not stay dark).
func frame(delta: float) -> void:
	if _part != "":
		_step_curtain(delta)
	if world.paused_game:
		return
	_show_cart(delta)
	if _part != "":
		return
	var deep := _deep()
	if deep < AGAIN:
		_armed = true
		_said = false
	elif deep > LEAVES and _armed:
		_at_the_edge()

## How far out of the middle of the pass the hero is; far below zero when they are somewhere else.
func _deep() -> float:
	var middle := Valley.section_center(world.settlement.land.pass_at())
	var at: Vector3 = world.sim.hero.position
	if absf(at.x - middle.x) > Valley.SECTION_SIZE.x * 0.5:
		return -INF
	return (at.z - middle.z) * _out(middle)

## The way out lies at the edge of the land.
static func _out(middle: Vector3) -> float:
	return 1.0 if middle.z > 0.0 else -1.0

func _at_the_edge() -> void:
	if not world.sim.warden.is_open() or world.guide_open or world.management_open or world.overview.active or world.build_mode.active or world.hud.menu.visible or AskCard.front(world.get_tree()) != null:
		return
	if not world.sim.cities.founded():
		_armed = false
		ask()
		return
	var problem: String = world.sim.cities.cross_problem()
	if problem != "":
		if not _said:
			world.hud.toast.push(problem, "⚔")
		_said = true
		return
	_armed = false
	_part = "darker"
	_time = 0.0
	world.player.input_locked = true # nobody walks where they cannot see
	_hang_curtain(world.sim.cities.name_of(world.sim.cities.other()))

# --- founding -------------------------------------------------------------------------------------------------
## What it takes, as pictures with numbers, and one button. The game waits meanwhile.
func ask() -> void:
	var cities = world.sim.cities
	if world.world_hq.card != null or cities.founded():
		return
	var problem: String = cities.found_problem()
	var card := AskCard.new("Found %s" % cities.name_of(cities.other()), Kit.texture("flag"), Kit.TITLE, "Go", "Not now")
	card.name = "FoundCard"
	var row := Kit.flow(card.body, 16)
	row.name = "Needs"
	for need in cities.needs():
		var there: bool = int(need["have"]) >= int(need["need"])
		if need.get("icon", "") == "skull" and there: # that one is behind us
			continue
		var text := "%d/%d" % [mini(int(need["have"]), int(need["need"])), int(need["need"])]
		if need.has("good"):
			Kit.good_amount(row, str(need["good"]), text, Kit.TEXT if there else Kit.WARN, 18, 28)
		else:
			Kit.amount(row, Kit.texture(str(need["icon"])), "%s %s" % [need["text"], text], Kit.TEXT if there else Kit.WARN, 18, 28)
	Kit.label(card.body, "They go for good. There lies sulphur: powder for new weapons. The sea gives salted fish: one feeds as many as three breads", 16, Kit.QUIET, true)
	if problem != "":
		Kit.label(card.body, problem, 16, Kit.WARN, true).name = "Problem"
		card.yes.disabled = true
	world.world_hq._open(card)
	card.confirmed.connect(func():
		world.world_hq.close()
		found())
	card.canceled.connect(world.world_hq.close)

func found() -> bool:
	var done: Dictionary = world._run_command({"cmd": "city", "action": "found"})
	world._apply_sim_events()
	if not bool(done["ok"]):
		world.hud.toast.push(str(done["reason"]))
		return false
	_armed = true # who stands at the gate goes with them at once
	world._save_soon()
	world._refresh_selection()
	return true

## The card of the pass on the Map.
func add_to(model: Dictionary, s: Vector2i) -> void:
	var sim = world.sim
	if model.is_empty() or s != sim.settlement.land.pass_at() or not sim.warden.is_open():
		return
	var name: String = sim.cities.name_of(sim.cities.other())
	if not sim.cities.founded():
		model["lines"].append("Three Pioneers can found a town beyond it")
		model["buttons"].append({"id": "city_found", "caption": "Found %s" % name, "primary": true})
		return
	model["lines"].append("Walk out by the gate to go %s" % ("home" if sim.cities.other() == Cities.HOME else "to " + name))
	var facts: Array = model.get("facts", [])
	facts.append({"icon": "truck", "text": sim.cities.convoy_line(), "tint": Kit.TITLE})
	if sim.cities.far_line() != "":
		model["lines"].append(sim.cities.far_line())
	model["facts"] = facts
	model["buttons"].append({"id": "city_convoy", "caption": "Convoy", "primary": true})

## True when it was a button of that card.
func card_action(id: String) -> bool:
	match id:
		"city_found":
			ask()
		"city_convoy":
			world.set_management(true, "routes")
		_:
			return false
	return true

# --- through the pass ------------------------------------------------------------------------------------------
## Both towns change places. False when it cannot be done: then nothing has changed.
func through() -> bool:
	world.sim.advance(0.0, 1, 0) # a step that has begun is done first
	world._apply_sim_events()
	for recruit in world.recruits:
		recruit._sync()
	var cities = world.sim.cities
	if cities.cross_problem() != "":
		return false
	var left: Dictionary = Save.capture(world).duplicate(true)
	left.erase("cities")
	var next: Dictionary = Cities.unpack(cities.away)
	if next.is_empty():
		return false
	Cities.carry(left, next)
	var middle := _pass_of(cities.other())
	next["player"] = {"position": middle + Vector3(0, 0, COMES_IN * _out(middle)), "hp": left["player"]["hp"], "facing": Vector3(0, 0, -_out(middle))}
	var staged: Dictionary = Save.decode(next, world.config)
	# What goes to sleep must be able to wake up again.
	if staged.is_empty() or Save.decode(left, world.config, true).is_empty():
		return false
	var both: Dictionary = cities.crossed(left)
	Cities.close_books(cities.books, staged["inventory"])
	var grown: Dictionary = Far.done(cities.books)
	for kind in grown.get("levels", {}):
		staged["settlement"]._lift(kind, grown["levels"][kind])
	staged["data"]["cities"] = both
	world.sim.drain_events() # news of the town that sleeps now
	world._restore_session(staged, true)
	if not grown.is_empty():
		_tell(grown, Far.woken(world.sim, int(grown.get("people", 0))))
		world._apply_sim_events() # who came gets a figure before anything is saved
	_armed = false
	_said = false
	world._save_soon()
	return true

## What happened there meanwhile, in one line.
func _tell(grown: Dictionary, people: int) -> void:
	var parts: PackedStringArray = []
	if people > 0:
		parts.append("%d new %s" % [people, "person" if people == 1 else "people"])
	for kind in grown.get("levels", {}):
		parts.append("%s level %d" % ["Houses" if kind == "house" else str(world.settlement.spec(kind).get("name", kind)), grown["levels"][kind]])
	if parts.size() > 4:
		parts = parts.slice(0, 3) + PackedStringArray(["%d more" % (parts.size() - 3)])
	if not parts.is_empty():
		world.hud.toast.push("While you were away: " + ", ".join(parts), "✦")

func _pass_of(city: String) -> Vector3:
	if city == Cities.HOME:
		return Valley.section_center(Valley.PASS)
	var at: Array = world.sim.cities.cfg["cities"][city]["pass"]
	return Valley.section_center(Vector2i(int(at[0]), int(at[1])))

## The dark, with the name of the town one goes to. It also catches the taps.
func _hang_curtain(town: String) -> void:
	curtain = CanvasLayer.new()
	curtain.name = "PassCurtain"
	curtain.layer = 7
	shade = ColorRect.new()
	shade.color = WorldHq.CURTAIN
	shade.modulate.a = 0.0
	shade.add_to_group("blocks_joystick")
	curtain.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var line := Kit.title(shade, town, 34, Kit.CREAM)
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	line.grow_horizontal = Control.GROW_DIRECTION_BOTH
	world.add_child(curtain)

func _step_curtain(delta: float) -> void:
	_time += minf(delta, ONE_PICTURE)
	match _part:
		"darker":
			shade.modulate.a = clampf(_time / DARK, 0.0, 1.0)
			if world.paused_game: # somebody left the app: nobody goes
				_lift()
			elif _time >= DARK:
				_part = "dark"
		"dark":
			if world.paused_game or not through():
				if not world.paused_game:
					world.hud.toast.push_urgent("There is no way through now", "✕")
			_lift()
		"lighter":
			shade.modulate.a = 1.0 - clampf(_time / LIGHT, 0.0, 1.0)
			if _time >= LIGHT:
				curtain.queue_free()
				curtain = null
				shade = null
				_part = ""

func _lift() -> void:
	_part = "lighter"
	_time = LIGHT * (1.0 - shade.modulate.a)
	world.player.input_locked = world.management_open or world.build_mode.active

# --- the convoy ------------------------------------------------------------------------------------------------
func _show_cart(delta: float) -> void:
	var cities = world.sim.cities
	var seen: bool = cities.founded() and str(cities.convoy["state"]) != "gorge"
	cart.follow({"position": cities.convoy["position"], "load": cities.convoy["goods"]} if seen else {}, world.sim.clock.ticks, delta, world.view_part())

func apply_event(event: Dictionary) -> bool:
	match str(event["type"]):
		"city_founded":
			world.hud.toast.push_urgent("%s is founded" % event["name"], "★")
			world.sound.feedback("won_boss")
			world._save_soon()
		"person_left":
			if int(event["id"]) < world.recruits.size():
				world.recruits[int(event["id"])]._sync()
		"convoy_in":
			if Rules.planar_delta(world.sim.hero.position, event["position"]).length() <= world.AUTO_STORED_SEEN:
				var column := 0
				for good in event["goods"]:
					if column < 4:
						world.field_feedback.show_picture("+%d" % int(event["goods"][good]), Kit.good_texture(str(good)), event["position"] + Vector3(0.9 * column, 0.6, 0), Color("#b6e0a2"))
					column += 1
				world.sound.feedback("deposit", event["position"])
		_:
			return false
	return true
