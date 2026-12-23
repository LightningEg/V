extends RefCounted
## Small talk and the dawn card wait while a fight is on: only danger and results may speak then (toast.push_urgent).
## One held line at a time comes after it, so nothing piles up; a dawn card that would come late is not shown at all.
const MOST := 3
const DAWN_LATE := 15.0
## In the save (ui_progress): the hint about Guards was given in this run.
const HIRE_KEY := "told:guards"
var _world_ref: WeakRef
var held: Array[Dictionary] = []
var card: Dictionary = {}
var _card_age := 0.0
## A small group is beaten and the hint about Guards waits for the hero to put his weapon down.
var _guards_hint := false

func _init(world) -> void:
	_world_ref = weakref(world)

func fighting() -> bool:
	var world = _world_ref.get_ref()
	return world.encounter_active or world.sim.raids.here() or world.sim.raids.units.any(func(u): return u.band and u.is_alive())

func tell(text: String, icon: String = "•", key: String = "", count: int = 0) -> void:
	if not fighting():
		_world_ref.get_ref().hud.toast.push(text, icon, key, count)
		return
	if key == "":
		key = text
	for line in held:
		if line["key"] == key:
			line["count"] += count
			return
	held.append({"text": text, "icon": icon, "key": key, "count": count})
	if held.size() > MOST:
		held.pop_front()

func forget(key: String) -> void:
	held = held.filter(func(line): return line["key"] != key)
	_world_ref.get_ref().hud.toast.dismiss_key(key)

func show_dawn(data: Dictionary) -> void:
	if str(data["line"]).ends_with("a quiet day"):
		return # no news
	card = data
	_card_age = 0.0
	tick(0.0)

func clear() -> void:
	held.clear()
	card = {}
	_guards_hint = false

func tick(delta: float) -> void:
	if held.is_empty() and card.is_empty() and not _guards_hint:
		return
	_card_age += delta
	if fighting():
		if _card_age > DAWN_LATE:
			card = {}
		return
	var hud = _world_ref.get_ref().hud
	if _guards_hint and hud.toast.active.is_empty():
		_guards_hint = false
		_tell_of_guards()
	if not card.is_empty():
		hud.dawn_card.show_card(card)
		card = {}
	if not held.is_empty() and hud.toast.active.is_empty():
		var line: Dictionary = held.pop_front()
		hud.toast.push(line["text"], line["icon"], line["key"], line["count"])

## The first small group is beaten and nobody else can fight: once in a run, who could do it instead. He who struck the
## last blow still counts as fighting for a moment, so it is said in the first calm one.
func after_group() -> void:
	_guards_hint = true

func _tell_of_guards() -> void:
	var world = _world_ref.get_ref()
	if not world.free_play or world.ui_progress.has(HIRE_KEY) or not world.sim.guards.own().is_empty():
		return
	world.ui_progress.revealed[HIRE_KEY] = true
	world.hud.toast.push_action("Guards can do this for you", "Hire", func():
		world.set_management(true, "gear")
		world.gear_panel.show_guards()
		world._update_hud(), func(): return not world.guide_open and world.sim.guards.own().is_empty())
