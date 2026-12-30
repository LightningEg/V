extends Node
## Everything a fight shows (owner, 2026-12-22: "Focus on making combat smooth animation wise"): the figures of
## infected, guards and tower shooters, blades and shots, hits, bars over the hurt, walls that shake and fall, the
## arrow to where an attack comes from. The rules live in scripts/sim/sim_combat.gd; nothing here changes sim state.
const FighterView = preload("res://scripts/actors/fighter_view.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const GearLook = preload("res://scripts/view/look/gear_look.gd")
const PeopleLook = preload("res://scripts/view/look/people_look.gd")
const StrikeFx = preload("res://scripts/view/strike_fx.gd")
const ArmsFx = preload("res://scripts/view/arms_fx.gd")
const WorldBlasts = preload("res://scripts/world/world_blasts.gd")
const WallRuns = preload("res://scripts/view/look/wall_runs.gd")
const MeshKit = preload("res://scripts/view/look/mesh_kit.gd")
const MadeBuildings = preload("res://scripts/view/look/made_buildings.gd")
const Bars = preload("res://scripts/world/combat_bars.gd")
const RaiderCampLook = preload("res://scripts/view/look/raider_camp_look.gd")
const NestCard = preload("res://scripts/ui/nest_card.gd")
const NestLook = preload("res://scripts/view/look/nest_look.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const FoeFx = preload("res://scripts/view/foe_fx.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const FoeLook = preload("res://scripts/view/look/foe_look.gd")
const Crust = preload("res://scripts/sim/sim_crust.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const LOST := Color("#ff9a86")
const TAP_RADIUS := 3.0
const SPLASH := Color("#8f6aa8")
const DUST := Color("#b3a78c")
const WARM := Color("#ffd37a")
## Nobody further from the camera's middle than this is animated every frame.
const NEAR := 34.0
const SIDE_NAMES := {"north": "north", "east": "east", "south": "south", "west": "west"}

var world
var nest_root: Node3D
var fighters_root: Node3D
var fx: StrikeFx
var arms_fx: ArmsFx
var blasts: WorldBlasts
var bars: Bars
## Rings of warning, globs in the air, splashes (foe_fx.gd).
var foe_fx: FoeFx
## Infected of an attack and guards: unit -> view.
var _views: Dictionary = {}
var _nest_views: Array = []
## How many lands were seen when no figure was left to make near them.
var _none_near_at := -1
var _near_nests: Array = [] # those of them near the hero, looked for once a step
var _to_make: Array = [] # [nest root, enemy]: each costs a few ms, so one per frame
var _spare: Dictionary = {}
var _towers: Dictionary = {} # anchor -> {node, figure, level, look, blow}
var _runs: Node3D # one mesh for each square of land with walls on it
var _runs_of := {} # square -> its MeshInstance3D
var _runs_key := {}
var _runs_town: Array = []
var _shakes: Dictionary = {} # building anchor -> seconds left
var _hurt_seen: Dictionary = {} # building anchor -> seconds its bar still shows
var _arrow: MeshInstance3D

var sim:
	get: return world.sim

func setup(owner_world) -> void:
	world = owner_world
	name = "WorldCombat"
	fighters_root = Node3D.new()
	fighters_root.name = "Fighters"
	add_child(fighters_root)
	fx = StrikeFx.new()
	fx.name = "StrikeFx"
	add_child(fx)
	foe_fx = FoeFx.new()
	foe_fx.name = "FoeFx"
	add_child(foe_fx)
	arms_fx = ArmsFx.new()
	add_child(arms_fx)
	blasts = WorldBlasts.new(world, self)
	bars = Bars.new()
	add_child(bars)
	_runs = Node3D.new()
	_runs.name = "WallRuns"
	add_child(_runs)

func reset() -> void:
	blasts.forget()
	_boss = null
	_boss_said = null
	for unit in _views:
		_views[unit].queue_free()
	_views = {}
	for id in _camps:
		_camps[id]["node"].queue_free()
	_camps = {}
	for anchor in _towers:
		_drop_tower(anchor)
	_towers = {}
	_shakes = {}
	_hurt_seen = {}
	for row in _moving:
		if is_instance_valid(row["group"]):
			if row["down"]:
				row["group"].queue_free()
			else:
				row["group"].transform = Transform3D.IDENTITY
	_moving = []
	_ruins = {}
	_fresh = {}
	near_foes = []
	_missing = []
	_seen_tick = -1
	_arrow_tick = -1
	_runs_town = []
	_clearing = 0.0
	bars.marks.clear()
	bars.show_dark(0.0)
	world.camera_rig.fight.clear()
	build_nest_views()

# --- nests ----------------------------------------------------------------------------------
## Each valley nest is its own ruined place (nest_look.gd) with its infected. Hidden under the fog; the marks go when
## it is cleared.
func build_nest_views() -> void:
	if nest_root != null:
		remove_child(nest_root)
		nest_root.queue_free()
	_nest_views = []
	_to_make = []
	_none_near_at = -1
	nest_root = Node3D.new()
	nest_root.name = "ValleyNests"
	add_child(nest_root)
	for nest in sim.nests.nests:
		var root := Node3D.new()
		root.name = "Nest_%d" % int(nest["id"])
		root.set_meta("nest", int(nest["id"]))
		nest_root.add_child(root)
		var marks := Node3D.new()
		marks.name = "Marks"
		root.add_child(marks)
		for e in nest["enemies"]:
			if e.is_alive():
				_to_make.append([root, e])
	refresh_nest_views()

## The ruined place itself, made when its land comes out of the fog: the valley has up to 40 nests, most never seen.
func _make_marks(marks: Node3D, nest: Dictionary) -> void:
	var c: Vector3 = nest["center"]
	if not nest.has("pass"): # that one has a gate (world_pass.gd)
		NestLook.build(marks, int(nest["id"]), c)
	var sign := Label3D.new()
	sign.text = str(nest["name"]).to_upper() + "\nINFECTED"
	sign.position = c + Vector3(0, 2.6 if not nest.has("pass") else 5.4, 0)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.no_depth_test = true
	sign.font_size = 36
	sign.outline_size = 8
	sign.pixel_size = 0.012
	sign.modulate = sim.nests.color_of(nest).lightened(0.35)
	sign.set_meta("tint", sim.nests.color_of(nest))
	# The nest reads as a danger icon bubble (label_bubbles.gd).
	sign.add_to_group("look_bubble_labels")
	marks.add_child(sign)

## One figure of a nest: of this one, or of any beside land you have seen (the rest wait until you come nearer).
func make_next_walker(only: Node = null, all: bool = false) -> bool:
	if only == null and not all and _none_near_at == world.settlement.revealed.size():
		return false
	for i in _to_make.size():
		if all or (only == null and _near_seen(_to_make[i][0])) or _to_make[i][0] == only:
			var row: Array = _to_make.pop_at(i)
			var view := _figure(row[1], false)
			row[0].add_child(view)
			_nest_views.append(view)
			return true
	if only == null and not all:
		_none_near_at = world.settlement.revealed.size()
	return false

func _near_seen(root: Node) -> bool:
	var s: Vector2i = sim.nests.nests[int(root.get_meta("nest"))]["section"]
	for y in range(-1, 2):
		for x in range(-1, 2):
			if world.settlement.is_revealed(s + Vector2i(x, y)):
				return true
	return false

## The figure of one that lives in a nest, null while it has none.
func view_of(unit) -> FighterView:
	for view in _nest_views:
		if is_instance_valid(view) and view.unit == unit:
			return view
	return null

## Every figure of the nests, made now if need be (fixtures).
func nest_figures() -> Array:
	while make_next_walker(null, true):
		pass
	return _nest_views

func _figure(unit, guard: bool) -> FighterView:
	var view := FighterView.new()
	var tall := float(FighterView.GUARD_HEIGHT.get(unit.kind, 1.45)) if guard else float(sim.combat.cfg["enemies"][unit.kind]["height"])
	if not guard and unit.small:
		tall *= sim.raids.SMALL
	view.bind(unit, guard, tall)
	view.thick = not guard and not sim.fits.counts(unit) and not sim.hides.of(unit.kind).is_empty()
	view.lies_for = float(sim.combat.cfg["people"]["down_seconds"])
	view.name = ("Guard%d" if guard else "Infected%d") % unit.id
	return view

func refresh_nest_views() -> void:
	if nest_root == null:
		return
	for root in nest_root.get_children():
		var index := int(root.get_meta("nest"))
		var nest: Dictionary = sim.nests.nests[index] if index < sim.nests.nests.size() else {}
		root.visible = not nest.is_empty() and world.settlement.is_revealed(nest["section"])
		if root.visible:
			while make_next_walker(root):
				pass
		if root.has_node("Marks"):
			if root.visible and not nest["cleared"] and root.get_node("Marks").get_child_count() == 0:
				_make_marks(root.get_node("Marks"), nest)
			root.get_node("Marks").visible = not nest.is_empty() and not nest["cleared"]

## A revealed nest under the tapped point ({} when none).
func select_at(point: Vector3) -> Dictionary:
	for nest in sim.nests.nests:
		if not world.settlement.is_revealed(nest["section"]):
			continue
		var c: Vector3 = nest["center"]
		if Vector2(point.x - c.x, point.z - c.z).length() <= TAP_RADIUS:
			return {"type": "nest", "id": int(nest["id"])}
	return {}

func card_model(id: int) -> Dictionary:
	var model := NestCard.model(world, id)
	if not model.is_empty():
		world.world_squads.add_to(model, sim.nests.nests[id]["section"])
		if not sim.nests.nests[id].has("pass") and not sim.nests.nests[id]["cleared"]:
			world.world_out.add_to(model, sim.nests.nests[id]["section"])
	return model

var _told := false
## A health bar, with the crust of a Stoneback over it (sim_crust.gd).
func _bar(view: FighterView, unit, color: Color, wide: float) -> Array:
	var out := [view.global_position + Vector3(0, view.height + 0.35, 0), float(unit.hp) / float(unit.max_hp), color, wide]
	if unit.crust > 0:
		if unit.active and not _told and view.global_position.distance_to(world.player.global_position) < 9.0: # said once
			_told = true
			if not world.ui_progress.has("stone"):
				world.ui_progress.revealed["stone"] = true
				world.hud.toast.push_urgent("Shots bounce off a Stoneback. Close blows break its stone", "⚔", "stone")
		out.append_array([float(unit.crust) / float(sim.combat.cfg["enemies"][unit.kind]["crust"]), false])
	elif unit.open > 0.0:
		out.append_array([unit.open / Crust.OPEN, true])
	return out

# --- every frame ----------------------------------------------------------------------------
func frame(delta: float) -> void:
	var tick: int = sim.ticks_of(sim.FIGHT_SLOT)
	var part: float = world.view_part(sim.FIGHT_SLOT)
	var middle: Vector3 = world.player.global_position
	# Who fights, and with what, changes only when the sim takes a step.
	var step: bool = tick != _seen_tick or not _missing.is_empty()
	_seen_tick = tick
	if step:
		_sync_fighters()
	var rows: Array = []
	_boss = null
	foe_fx.begin()
	if step and not sim.hero.down:
		world.camera_rig.fight.look(sim.combat.enemies(), sim.hero.position, sim.fixed_step)
	if step:
		_look_for_hidden()
	_frame_edges(step)
	for unit in _views.keys():
		var view: FighterView = _views[unit]
		if unit.away:
			view.hide()
			continue
		view.show()
		var rule: Dictionary = {}
		if view.guard:
			if step or view.weapon_rule.is_empty():
				view.weapon_rule = sim.gear.weapon_of(unit.gun)
				view.hold(str(view.weapon_rule["kind"]))
			rule = view.weapon_rule
		else:
			rule = sim.combat.cfg["enemies"][unit.kind]
		view.frame(tick, part, delta, rule)
		if view.gone():
			_views.erase(unit)
			view.queue_free()
		elif view.leaving >= 0.0:
			pass
		elif not view.guard and view.fallen < 0.0 and _frame_foe(view, rule):
			pass # a boss: its bar is at the top of the screen
		elif view.fallen < 0.0 and (unit.hp < unit.max_hp or unit.state == "down" or unit.crust > 0):
			rows.append(_bar(view, unit, Bars.FRIEND if view.guard else Bars.ENEMY, 46.0 if view.heavy else 34.0))
	if step or _near_nests.any(func(v): return not is_instance_valid(v)):
		_near_nests = []
		for view in _nest_views:
			if not is_instance_valid(view) or not view.is_visible_in_tree():
				continue
			var far: bool = view.global_position.distance_to(middle) > NEAR
			view.process_mode = Node.PROCESS_MODE_DISABLED if far else Node.PROCESS_MODE_INHERIT
			if not far:
				_near_nests.append(view)
	for view in _near_nests:
		if not view.is_visible_in_tree():
			continue
		var unit = view.unit
		view.frame(tick, part, delta, sim.combat.cfg["enemies"][unit.kind])
		if view.fallen < 0.0:
			_frame_foe(view, sim.combat.cfg["enemies"][unit.kind])
		if view.gone():
			view.hide()
		elif view.fallen < 0.0 and (unit.hp < unit.max_hp or unit.crust > 0):
			rows.append(_bar(view, unit, Bars.ENEMY, 34.0))
	var hero = sim.hero
	if hero.hp < hero.max_hp and hero.hp > 0:
		rows.append([middle + Vector3(0, 1.35, 0), float(hero.hp) / float(hero.max_hp), Bars.FRIEND, 44.0])
	for f in sim.combat.fuses: # a Burster that fell goes off in a moment
		foe_fx.ring(f["at"], f["blast"], 1.0 - f["left"] / sim.combat.FUSE)
	for p in sim.combat.pools: # what a spit left on the ground
		foe_fx.pool(p["at"], p["blast"], p["left"])
	blasts.frame(delta)
	_frame_towers(delta)
	_frame_buildings(delta, rows)
	foe_fx.finish(delta)
	bars.show_boss(_boss_row(), delta)
	bars.show_rows(rows, world.camera, bars.marks.finish(delta))
	_frame_people(delta)
	_frame_dark(part, delta)
	_frame_arrow()

## Knocked out: the picture goes dark just before the hero stands at HQ, and comes back there.
const DARKENS := 0.26
const CLEARS := 0.4
var _clearing := 0.0
func _frame_dark(part: float, delta: float) -> void:
	_clearing = maxf(0.0, _clearing - delta)
	var dark := smoothstep(0.0, 1.0, _clearing / CLEARS)
	if sim.combat.hero_down > 0.0:
		dark = smoothstep(0.0, 1.0, 1.0 - (sim.combat.hero_down - part * sim.fixed_step) / DARKENS)
	# Not over the map, nor over HQ falling: the camera looks there, not at the hero.
	bars.show_dark(0.0 if world.overview.active else dark * (1.0 - world.world_hq.look))

## Who is down gets up in the last second of it (recruit.gd plays it).
func _frame_people(delta: float) -> void:
	for id in sim.combat.person_down:
		if id < world.recruits.size():
			var left := float(sim.combat.person_down[id]["left"])
			var recruit = world.recruits[id]
			recruit.down_left = left if absf(recruit.down_left - left) > 0.15 else maxf(0.0, recruit.down_left - delta)

## The attackers nearest to the hero: whatever stands high in front of them fades (see_through.gd, trees too).
const HIDDEN := 3
const HIDDEN_FAR := 11.0
var near_foes: Array = []
func _look_for_hidden() -> void:
	near_foes = []
	var far: Array = []
	for foe in sim.combat.enemies():
		if not foe.is_alive():
			continue
		var d: float = _far(foe.position) - (4.0 if foe.radius > 0.5 else 0.0) # the big ones first
		if d > HIDDEN_FAR:
			continue
		var at := far.bsearch(d)
		if at < HIDDEN:
			far.insert(at, d)
			near_foes.insert(at, foe.position)
			if far.size() > HIDDEN:
				far.pop_back()
				near_foes.pop_back()
	world.resource_view.show_through(near_foes + [sim.hero.position] if not near_foes.is_empty() and not world.overview.active else [])

## What the marks at the edge have to keep clear of, looked up once a step.
func _frame_edges(step: bool) -> void:
	if not step or sim.combat.enemies().is_empty():
		return
	var hud = world.hud
	var size: Vector2 = hud.mini_map.get_viewport_rect().size
	var stack: Control = hud.right_stack
	var top := maxf(hud.hud_bottom(), stack.offset_top + stack.get_combined_minimum_size().y) + (44.0 if bars.boss_shown() else 0.0)
	var low: float = size.y - hud.navigation_height()
	bars.marks.picture = Rect2(0, 0, size.x, low)
	bars.marks.free = Rect2(20, top + 16, size.x - 40, maxf(80.0, low - 18 - top - 16))
	var avoid: Array = []
	var stick = world.mobile.joystick
	if stick.visible:
		avoid.append(Rect2(stick.origin if stick.finger != -1 else stick.rest_center(), Vector2.ZERO).grow(stick.RADIUS + 14.0))
	for part in [hud.interaction_pill, world.selection_card] + world.mobile._buttons.get_children():
		if part != null and part.is_visible_in_tree():
			avoid.append((part as Control).get_global_rect().grow(14.0))
	bars.marks.avoid = avoid

## Off the picture and about to hit the hero (or a boss anywhere near): a mark at the edge.
func _mark_edge(unit, at: Vector3, boss: bool, middle: float) -> void:
	if world.overview.active or world.build_mode.active or sim.hero.down:
		return
	var far := _far(at)
	var hot := 0.0
	var aims_at_hero: bool = unit.focus.get("type", "") == "hero"
	if unit.state == "windup":
		var now: Dictionary = sim.combat._now(unit)
		if not unit.aims.is_empty():
			var blast := float(now["blast"])
			aims_at_hero = unit.aims.any(func(p): return _far(p) <= blast + 1.0)
		if aims_at_hero:
			hot = clampf(1.0 - unit.remaining / float(now["windup"]), 0.0, 1.0)
	if (aims_at_hero and far <= unit.reach + 2.5) or (boss and far <= EDGE_BOSS):
		bars.marks.say(unit, at + Vector3(0, middle, 0), hot, boss, world.camera)

## A boss further away than this has the arrow at the hero's feet instead.
const EDGE_BOSS := 30.0

var _boss = null      # the boss that is here now
var _boss_said = null # the one whose sting was played
const STEP_FELT := 9.0

## What one infected warns of (ring and globs), its heavy steps, and whether it is a boss.
func _frame_foe(view: FighterView, rule: Dictionary) -> bool:
	var unit = view.unit
	var now := view.now_of(rule)
	if not unit.aims.is_empty() and (unit.state == "windup" or (unit.state == "rush" and str(now.get("attack", "")) == "leap")):
		var u := view.wound() if unit.state == "windup" else 1.0
		var i := 0
		for at in unit.aims:
			foe_fx.ring(at, float(now["blast"]), u, float(now.get("hole", 0.0)))
			if str(now["attack"]) == "lob" and u > FighterView.SPAT:
				foe_fx.glob(view.mouth(i), at, (u - FighterView.SPAT) / (1.0 - FighterView.SPAT), 0.2 if unit.aims.size() == 1 else 0.27)
			i += 1
	if sim.combat.furious(unit): # driven on by a howl, or badly hurt and mad
		foe_fx.fury(view.global_position, unit.radius + 0.35)
	_mark_edge(unit, view.global_position, bool(rule.get("boss", false)), view.height * 0.5)
	if view.stepped and view.height > 2.4:
		fx.chips(view.global_position + Vector3(0, 0.1, 0), DUST, 6, 0.12, 1.5, 0.6)
		var near := 1.0 - _far(unit.position) / STEP_FELT
		if near > 0.0:
			world.camera_kick(0.015 + 0.03 * near)
			world.sound.feedback("step", unit.position)
	if not bool(rule.get("boss", false)):
		return false
	_boss = unit
	if _boss_said != unit:
		_boss_said = unit
		world.sound.feedback("boss")
	return true

func _far(p: Vector3) -> float:
	return Vector2(p.x - world.player.global_position.x, p.z - world.player.global_position.z).length()

func _boss_row() -> Dictionary:
	if _boss == null or world.overview.active or world.build_mode.active:
		return {}
	var stack: Control = world.hud.right_stack
	var shell: Dictionary = {}
	if _boss == sim.warden.boss:
		var rule: Dictionary = sim.warden.cfg["shell"]
		shell = {"most": int(rule["blows"]), "left": int(rule["blows"]) - sim.warden.cracks, "open": sim.warden.open / float(rule["open"])}
	return {"shell": shell, "name": str(sim.combat.cfg["enemies"][_boss.kind]["name"]), "left": float(_boss.hp) / float(_boss.max_hp),
		"top": maxf(world.hud.hud_bottom(), stack.offset_top + stack.get_combined_minimum_size().y) + 12.0}

## "10 Steel, 2 Planks": at the most two kinds in words.
func _goods_text(goods: Dictionary) -> String:
	var parts: PackedStringArray = []
	for good in goods:
		if parts.size() < 2:
			parts.append("%d %s" % [int(goods[good]), ProductionMap.good_name(sim.config["content"], str(good))])
	return ", ".join(parts) + (" and more" if goods.size() > 2 else "")

func _show_goods(goods: Dictionary, sign: String, at: Vector3, color: Color) -> void:
	var kinds: Array = goods.keys().slice(0, 3)
	for i in kinds.size(): # side by side
		world.field_feedback.show_picture("%s%d" % [sign, int(goods[kinds[i]])], Kit.good_texture(str(kinds[i])), at + Vector3(0.9 * (float(i) - 0.5 * float(kinds.size() - 1)), 0, 0), color)

## A spit or a stomp came down.
func _burst(event: Dictionary) -> void:
	var at: Vector3 = event["at"]
	var radius := float(event["radius"])
	var near := clampf(1.3 - _far(at) / 12.0, 0.0, 1.0)
	if str(event["look"]) == "hook":
		foe_fx.hook(event["from"], at)
		if near > 0.0:
			world.sound.feedback("hit", at)
	elif str(event["look"]) == "leap":
		foe_fx.stomp(at, radius)
		world.camera_kick(0.05 * near)
		if near > 0.0:
			world.sound.feedback("step", at)
	elif str(event["look"]) in ["slam", "quake"]:
		foe_fx.stomp(at, radius)
		world.camera_kick(0.16 * near)
		if near > 0.0:
			world.sound.feedback("boom", at)
	elif str(event["look"]) == "blast":
		foe_fx.blast(at, radius)
		world.camera_kick(0.12 * near)
		if near > 0.0:
			world.sound.feedback("boom", at)
	elif str(event["look"]) == "howl":
		foe_fx.howl(at, radius)
		if near > 0.0:
			world.sound.feedback("howl", at)
	elif str(event["look"]) == "brood":
		foe_fx.hatch(at, radius)
		if near > 0.0:
			world.sound.feedback("splat", at)
	else:
		foe_fx.splash(at, radius)
		if near > 0.0:
			world.sound.feedback("splat", at)

var _seen_tick := -1
## Fighters without a figure yet: each costs a few ms on a phone, so a big wave gets them over several frames.
var _missing: Array = []
const NEW_A_FRAME := 2

func _sync_fighters() -> void:
	var there := {}
	_missing = []
	for guard in [true, false]:
		for unit in (sim.guards.units if guard else sim.raids.units + _raiders() + sim.warden.brood()):
			there[unit] = true
			if not _views.has(unit) and (guard or unit.is_alive()):
				_missing.append([unit, guard])
	for row in _missing.slice(0, NEW_A_FRAME):
		_views[row[0]] = _figure(row[0], row[1])
		fighters_root.add_child(_views[row[0]])
	_missing = _missing.slice(NEW_A_FRAME)
	for unit in _views.keys():
		var view: FighterView = _views[unit]
		# Dismissed guards go, dead ones lie down first; when an attack is over the rest walk off (view only).
		if view.fallen < 0.0 and view.leaving < 0.0 and unit.is_alive() and not there.has(unit):
			view.walk_off(unit.home - unit.position if not view.guard else unit.position - Settlement.HQ)

## Village -> the camp that stands on its road; made when the fog is off it or people know of it.
var _camps: Dictionary = {}

func _raiders() -> Array:
	var out: Array = []
	for id in _camps.keys():
		if not sim.roads.camps.has(id) or not is_same(sim.roads.camps[id]["enemies"], _camps[id]["of"]):
			_camps[id]["node"].queue_free()
			_camps.erase(id)
	for id in sim.roads.camps:
		var camp: Dictionary = sim.roads.camps[id]
		if not _camps.has(id):
			if not camp["seen"] and _far(camp["center"]) > 26.0:
				continue
			var node := Node3D.new()
			node.name = "Raiders_" + str(id)
			fighters_root.add_child(node)
			RaiderCampLook.build(node, camp["center"], fposmod(camp["center"].x * 0.7, 1.6) - 0.8)
			_camps[id] = {"node": node, "of": camp["enemies"]}
		out += camp["enemies"]
	return out

func view_of_guard(id: int) -> FighterView:
	for unit in _views:
		if _views[unit].guard and unit.id == id:
			return _views[unit]
	return null

# --- towers and walls -------------------------------------------------------------------------
func _frame_towers(delta: float) -> void:
	var town := [world.settlement.get_instance_id(), world.settlement.revision, world.settlement.buildings.size()]
	var key := _runs_key
	var pieces := {}
	if town != _runs_town:
		_runs_town = town
		pieces = WallRuns.pieces(world.settlement.buildings)
		key = WallRuns.keys_of(pieces)
	if key != _runs_key:
		_draw_runs(pieces, key)
		var wanted := {}
		for b in world.settlement.buildings:
			if TOWERS.has(b["kind"]) and int(b.get("level", 1)) > 0:
				wanted[b["anchor"]] = b
		for anchor in _towers.keys():
			if not wanted.has(anchor) or int(wanted[anchor].get("level", 1)) != _towers[anchor]["level"] or int(wanted[anchor].get("base", 0)) != _towers[anchor]["base"] or str(wanted[anchor]["kind"]) != _towers[anchor]["kind"]:
				_drop_tower(anchor)
				_towers.erase(anchor)
		for anchor in wanted:
			if not _towers.has(anchor):
				_towers[anchor] = _shooter(wanted[anchor])
	# Barrels follow whoever comes, so the shot only has to be fired. Each tower looks round three times a second.
	_look_round = (_look_round + 1) % 20
	var turn := 0
	for anchor in _towers:
		var row: Dictionary = _towers[anchor]
		turn += 1
		if row["kind"] == "fire_tower":
			continue
		if turn % 20 == _look_round and not sim.combat.enemies().is_empty():
			_watch(row)
		if row["kind"] == "guard_tower" and absf(angle_difference(row["face"], row["look"])) < 0.001 and absf(angle_difference(row["node"].rotation.y, row["look"])) < 0.001:
			continue
		row["face"] = lerp_angle(row["face"], row["look"], 1.0 - exp(-delta * 7.0))
		if row["kind"] == "guard_tower":
			row["node"].rotation.y = row["face"]
			continue
		row["kick"] = maxf(0.0, row["kick"] - delta * 2.6)
		if not is_instance_valid(row["gun"]) or not (row["gun"] as Node3D).is_inside_tree():
			row["gun"] = _gun_of(anchor)
			if row["gun"] == null:
				continue
		var gun: Node3D = row["gun"]
		gun.rotation.y = row["face"] - gun.get_parent().global_rotation.y
		gun.position = row["at"] - gun.basis.z * row["kick"] * row["kick"] * 0.42

## Only the squares of land where a piece came, went or changed.
func _draw_runs(pieces: Dictionary, key: Dictionary) -> void:
	for square in _runs_of.keys():
		if not key.has(square):
			_runs_of[square].queue_free()
			_runs_of.erase(square)
	for square in key:
		if _runs_key.get(square) == key[square] and _runs_of.has(square):
			continue
		if not _runs_of.has(square):
			_runs_of[square] = MeshInstance3D.new()
			_runs_of[square].material_override = MeshKit.material()
			_runs.add_child(_runs_of[square])
		_runs_of[square].mesh = WallRuns.build(pieces, null, square)
	_runs_key = key

const TOWERS := ["guard_tower", "fire_tower", "cannon_tower", "mortar_tower"]
var _look_round := 0

func _drop_tower(anchor: Vector2i) -> void:
	if _towers[anchor].has("node"):
		_towers[anchor]["node"].queue_free()
	arms_fx.put_out(anchor)

## Turns to the nearest one a little before it is in reach.
func _watch(row: Dictionary) -> void:
	var foe = sim.combat._nearest_enemy(row["middle"], float(row["range"]) + 2.5)
	if foe != null:
		row["look"] = atan2(foe.position.x - row["middle"].x, foe.position.z - row["middle"].z)

## The part of a cannon tower that turns (it belongs to the building's own picture).
func _gun_of(anchor: Vector2i) -> Node3D:
	var group := _building_group(anchor)
	return group.find_child("Gun", true, false) as Node3D if group != null else null

## What a tower needs to be shown at work. A guard tower has its own shooter ("comes with a person inside that does
## not count").
func _shooter(b: Dictionary) -> Dictionary:
	var kind := str(b["kind"])
	var level := int(b.get("level", 1))
	var c: Vector2 = b["rect"].get_center()
	var info: Dictionary = MadeBuildings.made(kind, level, world._building_cells(kind), int(b.get("base", 0)))["info"]
	var out: Vector2 = c - Vector2(0, -2)
	var look := atan2(out.x, out.y)
	var row := {"kind": kind, "level": level, "base": int(b.get("base", 0)), "look": look, "face": look, "middle": Vector3(c.x, 0, c.y), "range": float(world.settlement.level_spec(kind, level)["range"])}
	match kind:
		"fire_tower":
			row["nozzle"] = float(info["nozzle"])
		"cannon_tower", "mortar_tower":
			row.merge({"gun": null, "at": info["gun"]["at"], "long": float(info["gun"]["long"]), "kick": 0.0})
		_:
			var stand: Vector3 = info["stand"]
			var node := Node3D.new()
			node.position = Vector3(c.x, stand.y, c.y)
			node.rotation.y = look
			fighters_root.add_child(node)
			var figure := ActorModel.create(node, "survivor_b", 1.4, 0.0) as ActorModel
			if figure != null:
				GearLook.guard(figure, "tower")
				figure.set_meta("weapon", "rifle")
				PeopleLook.refresh(figure)
			row.merge({"node": node, "figure": figure})
	return row

## A tower fires: flames that flow on, a shell, or the shot of the one who stands on it.
func _tower_shot(event: Dictionary) -> void:
	var row: Dictionary = _towers.get(event["anchor"], {})
	if row.is_empty():
		return
	var way: Vector3 = event["to"] - event["from"]
	var ahead := Vector3(way.x, 0, way.z).normalized()
	match str(event["look"]):
		"fire":
			arms_fx.burn(event["anchor"], event["from"], row["nozzle"], row["range"])
			world.sound.feedback("fire", event["from"])
		"shell":
			row["look"] = atan2(way.x, way.z)
			row["face"] = row["look"]
			row["kick"] = 1.0
			arms_fx.shell(row["middle"] + row["at"] + ahead * float(row["long"]), event["to"], float(event["radius"]), _shell_landed)
			world.sound.feedback("cannon", event["from"])
		"mortar": # world_blasts shows the shell
			row["look"] = atan2(way.x, way.z)
			row["face"] = row["look"]
			row["kick"] = 0.6
		_:
			row["look"] = atan2(way.x, way.z)
			if row["figure"] != null:
				row["figure"].arms().strike("attack_ranged", 0.05, 0.5)
			fx.shot(row["node"].global_position + ahead * 0.7 + Vector3(0, 0.85, 0), _chest(event["to"]))
			world.sound.feedback("shot", event["from"])

## Felt when it comes down close by.
func _shell_landed(at: Vector3) -> void:
	var gap: float = at.distance_to(world.player.global_position)
	if gap < 9.0:
		world.camera_kick(0.14 * (1.0 - gap / 9.0) + 0.02)
	world.sound.feedback("boom", at)

func _frame_buildings(delta: float, rows: Array) -> void:
	for anchor in _hurt_seen.keys():
		_hurt_seen[anchor] -= delta
		if _hurt_seen[anchor] <= 0.0:
			_hurt_seen.erase(anchor)
			continue
		if anchor == Vector2i(-1, -1):
			rows.append([Vector3(0, 3.4, -2), 1.0 - sim.combat.hq_hurt / sim.combat.hq_most(), Bars.WALL, 90.0])
			continue
		var index: int = world.settlement.building_at_anchor(anchor)
		if index >= 0:
			var b: Dictionary = world.settlement.buildings[index]
			var c: Vector2 = b["rect"].get_center()
			rows.append([Vector3(c.x, 2.3, c.y), sim.combat.building_left(b), Bars.WALL, 56.0])
	for anchor in _shakes.keys():
		_shakes[anchor] -= delta
		var group := _building_group(anchor)
		var left: float = _shakes[anchor]
		if group != null:
			group.position = Vector3(sin(left * 90.0), 0, cos(left * 70.0)) * 0.05 * clampf(left / 0.2, 0.0, 1.0)
		if left <= 0.0:
			_shakes.erase(anchor)
			if group != null:
				group.position = Vector3.ZERO

	_frame_moving(delta)
	_frame_landing(delta)

## Buildings on their way up (just finished) or down (just destroyed): {group, middle, time, down, way}.
var _moving: Array = []
var _ruins: Dictionary = {} # anchors that fell, until their picture is taken over
const RISE := 0.45
## A fall: it tips over (or caves in, when it is wide), hits the ground, lies there and goes into it.
const TIPS := 0.7
const LIES := 0.95
const TUMBLE := 1.25
var _fresh: Dictionary = {} # anchors whose fall has just ended: their plan grows out of the ground

## A finished building comes out of the ground with a small overshoot.
func raise(anchor: Vector2i) -> void:
	var group := _building_group(anchor)
	var index: int = world.settlement.building_at_anchor(anchor)
	if group == null or index < 0:
		return
	var c: Vector2 = world.settlement.buildings[index]["rect"].get_center()
	var top := group.find_child("Top", true, false) as Node3D
	if top != null and int(world.settlement.buildings[index].get("base", 0)) > 0:
		_landing.append({"top": top, "foot": top.get_parent().get_node("Foot"), "at": Vector3(c.x, 0, c.y), "anchor": anchor, "time": 0.0, "down": false})
		_frame_landing(0.0)
		return
	_moving.append({"group": group, "middle": Vector3(c.x, 0, c.y), "time": 0.0, "down": false})
	_pose_moving(_moving[-1])

## A tower on a wall: the wall spreads into its bastion, then the tower comes down on it, sinks in a little and is
## there; its shooter climbs up last.
var _landing: Array = []
const SPREADS := 0.22
const DROPS := 0.34
const SETTLES := 0.3
func _frame_landing(delta: float) -> void:
	for row in _landing.duplicate():
		row["time"] += delta
		var t: float = row["time"]
		if not is_instance_valid(row["top"]):
			_landing.erase(row)
			continue
		var top: Node3D = row["top"]
		var wide := clampf(t / SPREADS, 0.0, 1.0)
		var broad := lerpf(0.5, 1.0, 1.0 - pow(1.0 - wide, 3.0)) + 0.1 * sin(wide * PI)
		(row["foot"] as Node3D).scale = Vector3(broad, 1.0, broad)
		var fall := clampf((t - SPREADS) / DROPS, 0.0, 1.0)
		top.visible = fall > 0.0
		top.position.y = 3.6 * (1.0 - fall * fall)
		var press := clampf((t - SPREADS - DROPS) / SETTLES, 0.0, 1.0)
		var squash := 0.16 * sin(press * TAU) * (1.0 - press) if press > 0.0 else 0.0
		top.scale = Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5)
		if fall >= 1.0 and not row["down"]:
			row["down"] = true
			_dust(row["at"] + Vector3(0, 1.2, 0), 0.85, 5)
			arms_fx.ring(row["at"], 1.7, 0.5)
			world.sound.feedback("smash", row["at"])
			if _far(row["at"]) < 12.0:
				world.camera_kick(0.07)
		if press >= 1.0:
			top.transform = Transform3D.IDENTITY
			(row["foot"] as Node3D).scale = Vector3.ONE
			_landing.erase(row)
		var guard: Dictionary = _towers.get(row["anchor"], {})
		if guard.has("node"):
			(guard["node"] as Node3D).visible = press >= 1.0

## The picture of a destroyed building stays for a moment and falls. False: it was only taken down or upgraded.
func take_ruin(item: Dictionary, group: Node3D) -> bool:
	if not _ruins.erase(item["anchor"]):
		return false
	for sign in group.find_children("*", "Label3D", true, false) + group.find_children("*", "Sprite3D", true, false):
		sign.hide()
	fighters_root.add_child(group)
	var anchor: Vector2i = item["anchor"]
	# The plot can be much wider than what stands on it.
	var rect: Rect2 = item["rect"]
	for child in group.get_children():
		if child.has_method("seen_rect") and child.seen_rect().intersection(rect).has_area():
			rect = child.seen_rect().intersection(rect)
	var c := rect.get_center()
	var middle := Vector3(c.x, 0, c.y)
	var thin := str(item["kind"]) in ["wall", "gate"]
	for row in _landing.duplicate():
		if row["anchor"] == item["anchor"]:
			_landing.erase(row)
	# Away from whoever struck it down; a wall never along its own line.
	var turn := float(absi(hash(anchor)) % 628) / 100.0
	var way := Vector3(cos(turn), 0, sin(turn))
	var foe = sim.combat._nearest_enemy(middle, 9.0)
	if foe != null and foe.position.distance_to(middle) > 0.1:
		way = (middle - Vector3(foe.position.x, 0, foe.position.z)).normalized()
	if WallRuns.KINDS.has(item["kind"]):
		# Its stretches to the next pieces go down with it (the mesh of the whole line is made anew without them).
		var runs := MeshInstance3D.new()
		runs.mesh = WallRuns.build(WallRuns.pieces(world.settlement.buildings + [item]), anchor)
		runs.material_override = MeshKit.material()
		group.add_child(runs)
	if thin:
		var line := func(step): return world.settlement.buildings.any(func(b): return WallRuns.KINDS.has(b["kind"]) and (b["anchor"] == anchor + step or b["anchor"] == anchor - step))
		var along_x: bool = line.call(Vector2i(1, 0))
		var along_z: bool = line.call(Vector2i(0, 1))
		if along_x == along_z:
			along_x = absf(way.z) > absf(way.x)
		way = Vector3(0, 0, 1.0 if way.z >= 0.0 else -1.0) if along_x else Vector3(1.0 if way.x >= 0.0 else -1.0, 0, 0)
	if _towers.has(anchor) and _towers[anchor].has("node"): # the one who stands on it goes down with it
		var shooter: Node3D = _towers[anchor]["node"]
		shooter.get_parent().remove_child(shooter)
		group.add_child(shooter)
		_towers.erase(anchor)
	var high: float = group.get_meta("hides")[1] if group.has_meta("hides") else 2.0
	var wide: float = 0.5 if thin else absf(way.x) * rect.size.x + absf(way.z) * rect.size.y
	_moving.append({"group": group, "middle": middle, "time": 0.0, "down": true, "way": way, "tall": high, "wide": wide, "anchor": anchor, "landed": false})
	_dust(middle, wide * 0.5, 2)
	return true

## Clouds of dust round a place.
func _dust(at: Vector3, wide: float, many: int) -> void:
	for i in many:
		var out := Vector3(cos(i * TAU / many + 0.6), 0, sin(i * TAU / many + 0.6)) * wide
		Fx.cloud(fx, at + out + Vector3(0, 0.25, 0), CLOUD, 8, 0.75, 1.6, 1.1)
const Fx := preload("res://scripts/view/look/fx.gd")
const CLOUD := Color(0.72, 0.67, 0.56, 0.5)

func falling(anchor: Vector2i) -> bool:
	return _moving.any(func(row): return row["down"] and row["anchor"] == anchor)

## Something has just fallen here: what comes now rises out of the dust.
func fresh(anchor: Vector2i) -> bool:
	return _fresh.has(anchor)

## A plan or a building site where something is still falling waits until that is over, then it grows.
func hold_back(group: Node3D, anchor: Vector2i, center: Vector2) -> void:
	if falling(anchor):
		group.hide()
	elif _fresh.has(anchor):
		_moving.append({"group": group, "middle": Vector3(center.x, 0, center.y), "time": 0.0, "down": false})
		_pose_moving(_moving[-1])

func _frame_moving(delta: float) -> void:
	for row in _moving.duplicate():
		row["time"] += delta
		if not is_instance_valid(row["group"]):
			_moving.erase(row)
			continue
		_pose_moving(row)
		if row["time"] >= (TUMBLE if row["down"] else RISE):
			_moving.erase(row)
			if row["down"]:
				row["group"].queue_free()
				_fresh[row["anchor"]] = true
			else:
				row["group"].transform = Transform3D.IDENTITY
	if not _fresh.is_empty() and not _moving.any(func(row): return row["down"]):
		world._rebuild_sites()
		_fresh = {}

func _pose_moving(row: Dictionary) -> void:
	var pose := Transform3D.IDENTITY
	if row["down"]:
		var t := float(row["time"])
		var way: Vector3 = row["way"]
		var tall: float = row["tall"]
		var wide: float = row["wide"]
		var slim := tall > wide * 1.2
		var u := clampf(t / TIPS, 0.0, 1.0)
		var u2 := u * u * u
		var over := (1.5 if slim else 0.3) * u2
		if t > TIPS: # a small bounce
			over -= (0.09 if slim else 0.03) * absf(sin((t - TIPS) * 16.0)) * exp(-(t - TIPS) * 9.0)
			if not row["landed"]:
				row["landed"] = true
				_landed(row, slim)
		var flat := 1.0 if slim else 1.0 - 0.62 * u2 # a wide one caves in
		var deep := smoothstep(LIES, TUMBLE, t) * (maxf(0.5, minf(wide, 2.0) * 0.5) if slim else tall * 0.5)
		var shake := sin(t * 60.0) * 0.05 * (1.0 - u)
		var edge := way * wide * (0.42 if slim else 0.3) # it turns over its foot on the far side
		pose = Transform3D(Basis(), edge + Vector3(shake, -deep, shake * 0.6)) * Transform3D(Basis(Vector3.UP.cross(way), over) * Basis.from_scale(Vector3(1.0, flat, 1.0)), Vector3.ZERO) * Transform3D(Basis(), -edge)
	else:
		var u := clampf(float(row["time"]) / RISE, 0.0, 1.0)
		var grown := 1.0 + 2.2 * pow(u - 1.0, 3.0) + 1.2 * pow(u - 1.0, 2.0) # past full height, then back
		pose.basis = Basis.from_scale(Vector3(0.86 + 0.14 * minf(grown, 1.05), maxf(0.02, grown), 0.86 + 0.14 * minf(grown, 1.05)))
	var middle: Vector3 = row["middle"]
	(row["group"] as Node3D).transform = Transform3D(Basis(), middle) * pose * Transform3D(Basis(), -middle)

## It hits the ground: dust along it, and a shake when that is close by.
func _landed(row: Dictionary, slim: bool) -> void:
	var at: Vector3 = row["middle"]
	if slim:
		var long: float = row["tall"]
		for i in 3:
			_dust(at + row["way"] * long * (0.3 + 0.35 * i), 0.5, 2)
	else:
		_dust(at, float(row["wide"]) * 0.45, 5)
		_dust(at, float(row["wide"]) * 0.15, 3)
	arms_fx.ring(at + (row["way"] * float(row["tall"]) * 0.5 if slim else Vector3.ZERO), maxf(1.4, float(row["wide"]) * 0.8), 0.6)
	var near := 1.0 - _far(at) / 14.0
	if near > 0.0:
		world.camera_kick(0.04 + 0.1 * near)

func _building_group(anchor: Vector2i) -> Node3D:
	for key in world._building_views:
		if world._building_views[key]["item"]["anchor"] == anchor:
			return world._building_views[key]["group"]
	return null

## Where they come from, at the hero's feet: from the warning on until they are close.
func _frame_arrow() -> void:
	if _arrow == null:
		_arrow = world._create_placement_arrow()
		_arrow.name = "AttackArrow"
		(_arrow.material_override as StandardMaterial3D).albedo_color = Color("#ef6a52")
		_arrow.scale = Vector3.ONE * 1.5
	if _arrow_tick != sim.clock.ticks:
		_arrow_tick = sim.clock.ticks
		_arrow_goal = _attack_goal()
	var goal := _arrow_goal
	_arrow.visible = goal.is_finite() and not world.overview.active and not world.build_mode.active
	if _arrow.visible:
		var way := Vector3(goal.x - world.player.global_position.x, 0, goal.z - world.player.global_position.z).normalized()
		_arrow.position = Vector3(world.player.global_position.x, 0.13, world.player.global_position.z) + way * 1.9
		_arrow.rotation.y = atan2(way.x, way.z)

var _arrow_tick := -1
var _arrow_goal := Vector3.INF
const LAST_FEW := 2
func _attack_goal() -> Vector3:
	var goal := Vector3.INF
	# Only for the last few, so that nobody has to be searched for: a wave itself is found on the Map.
	if sim.raids.here() and sim.raids.queue.is_empty() and sim.raids.alive() <= LAST_FEW:
		var best := INF
		for unit in sim.raids.units:
			var d: float = unit.position.distance_to(sim.hero.position)
			if unit.is_alive() and d < best:
				best = d
				goal = unit.position
		if best < 9.0:
			goal = Vector3.INF
	return goal

# --- events ---------------------------------------------------------------------------------------
static func side_text(side: String) -> String:
	return str(SIDE_NAMES.get(side, side))

func _chest(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.85, p.z)

## Turn fight facts into figures, sound and a few words. True when the event was handled.
func apply_event(event: Dictionary) -> bool:
	if blasts.apply_event(event):
		return true
	match str(event["type"]):
		"hero_swing":
			var look := str(event["look"])
			# The sim counts in whole steps: the arms take as long, so they arrive with the hit.
			var windup: float = ceilf(float(event["windup"]) / sim.fixed_step - 0.001) * sim.fixed_step
			var back: bool = world.player.strike(look, windup, float(event["recover"]))
			event["back"] = back
			_swing = {"back": back, "reach": float(event["reach"]), "arc": float(event["arc"])}
		"hero_impact":
			_hero_impact(event)
		"hero_move":
			_hero_move(event)
		"infected_hit":
			var at: Vector3 = event["position"]
			if event.get("stopped", false): # sparks off the shield
				fx.chips(_chest(at), Color("#ffe9a8"), 5, 0.05, 3.2, 0.3)
			elif float(event.get("fit", 1.0)) < 1.0: # not made for this one: it hardly bites
				fx.chips(_chest(at), DUST, 3, 0.05, 1.8, 0.3)
			else:
				var right: bool = float(event.get("fit", 1.0)) > 1.0
				fx.chips(_chest(at), SPLASH, 9 if event["killed"] or right else 5, 0.12 if right else 0.08, 2.8 if right else 2.2)
			world.sound.feedback("hit", at)
			if event["killed"]:
				fx.chips(Vector3(at.x, 0.2, at.z), DUST, 8, 0.09, 1.4, 0.6)
				if _boss != null and _boss.id == int(event["enemy"]):
					for i in 5:
						fx.chips(Vector3(at.x + sin(i * 1.26) * 0.8, 0.9, at.z + cos(i * 1.26) * 0.8), SPLASH if i % 2 == 0 else DUST, 12, 0.18, 3.0, 0.9)
					world.camera_kick(0.14)
					world.sound.feedback("boom")
		"crust_broken":
			var there: Vector3 = event["position"]
			for i in 3:
				fx.chips(Vector3(there.x + sin(i * 2.1) * 0.4, 0.8 + 0.3 * i, there.z + cos(i * 2.1) * 0.4), FoeLook.ROCK.lightened(0.1 * i), 9, 0.15, 3.2, 0.8)
			world.camera_kick(0.06)
			world.sound.feedback("boom", there)
		"danger_rose":
			var PlanPage := preload("res://scripts/ui/plan_page.gd")
			var now: Array = PlanPage.news_of(event["now"])
			world.hud.toast.push_urgent("Danger %d. %s" % [event["level"], ". ".join(PackedStringArray(now)) if not now.is_empty() else "Everybody is tougher"], "⚔", "danger")
			world.sound.feedback("call")
			world._save_soon()
		"step_reached":
			world.hud.toast.push("Done: %s%s" % [event["name"], ". Gift: Town, Plan" if event["gift"] else ""], "✓", "step")
			world._save_soon()
		"hide_grown": # said once, in time to get the weapon; those already standing about get their rock too
			for seen in _views.values() + _nest_views:
				if is_instance_valid(seen) and seen.unit != null and not sim.fits.counts(seen.unit):
					seen.grow_hide(str(event["kind"]))
			world.hud.toast.push_urgent(event["text"], "✦", "hide")
		"burst":
			_burst(event)
		"looted":
			fx.chips(_chest(event["position"]), FoeLook.SACK, 10, 0.1, 2.0, 0.6)
			_show_goods(event["goods"], "−", event["position"], LOST)
			world.hud.toast.push_urgent("A looter took %s" % _goods_text(event["goods"]), "✕", "loot")
			world.sound.feedback("hurt")
		"loot_back":
			fx.chips(_chest(event["position"]), FoeLook.SACK, 10, 0.1, 2.0, 0.6)
			_show_goods(event["goods"], "+", event["position"] + Vector3(0, 0.8, 0), Color("#b6e0a2"))
			world.hud.toast.dismiss_key("loot")
			world.hud.toast.push("Got it back: %s" % _goods_text(event["goods"]), "✦")
			world.sound.feedback("deposit")
		"loot_gone":
			world.hud.toast.push_urgent("A looter got away with %s" % _goods_text(event["goods"]), "✕")
		"hero_hit":
			world.player.hurt(event["from"])
			world.sound.feedback("hurt")
		"hero_fell":
			world.sound.feedback("down")
			world.guided_return = false
			world.player.fall(event["from"])
			world.camera_kick(0.12)
		"hero_retreat":
			world.hud.toast.push_urgent("Knocked out. You wake at HQ", "✚")
			world.guided_return = false
			world.player.stand(true)
			_clearing = CLEARS
			world.camera_rig.fight.clear()
			world._update_camera()
		"person_hit":
			world.recruits[int(event["id"])].hurt(event["from"])
			fx.chips(_chest(event["position"]), Color("#c9584a"), 4, 0.06, 1.4)
		"guard_hit":
			fx.chips(_chest(event["position"]), Color("#c9584a"), 4, 0.06, 1.4)
		"guard_shot":
			_guard_shot(event)
		"tower_shot":
			_tower_shot(event)
		"guard_died":
			world.hud.toast.push_urgent("%s died" % str(event["name"]), "✚")
			world.sound.feedback("hurt")
			world._save_soon()
		"person_died":
			world.recruits[int(event["id"])].dies(event["position"])
			world.hud.toast.push_urgent("%s died out there" % str(event["name"]), "✚")
			world.sound.feedback("hurt")
			world._save_soon()
		"worker_injured":
			world.recruits[int(event["id"])].hurt(event["from"])
			world.hud.toast.push("%s is down for a moment" % sim.workers[int(event["id"])].person_name, "✚", "down", 1)
		"guard_joined":
			world.sound.feedback("complete")
		"person_hid", "guard_left", "nest_awake":
			pass
		"building_hit":
			_shakes[event["anchor"]] = 0.2
			_hurt_seen[event["anchor"]] = 4.0
			var where := _middle_of(event["anchor"])
			if where.is_finite():
				fx.chips(where + Vector3(0, 0.6, 0), DUST, 4, 0.08, 1.6)
				world.sound.feedback("hit", where)
		"building_fell":
			var c: Vector2 = event["rect"].get_center()
			for i in 4:
				fx.chips(Vector3(c.x + sin(i * 1.6) * 0.6, 0.5, c.y + cos(i * 1.6) * 0.6), DUST, 12, 0.16, 2.6, 0.9)
			world.hud.toast.push_urgent("%s destroyed|%%d buildings destroyed" % str(world.settlement.spec(event["kind"]).get("name", event["kind"])), "✕", "fell", {}, 1)
			world.sound.feedback("boom")
			world._demolish_armed = -1
			if str(world.selection.get("type", "")) == "building":
				world.selection = {}
			_ruins[event["anchor"]] = true
			world._sync_buildings()
			_ruins.clear()
			world._save_soon()
		"hq_fell":
			world.world_hq.fell(event)
		"item_broken":
			world.sound.feedback("worn")
			world.hud.toast.push("%s is worn out" % str(event["name"]), "✕", "worn:%s" % event["name"])
		"band_came":
			world.sound.feedback("call")
			var parts: PackedStringArray = []
			for side in event["sides"]:
				parts.append("%d from the %s" % [int(event["sides"][side]), side_text(side)])
			world.hud.toast.push_urgent(" · ".join(parts), "⚔")
		"robbed":
			world.recruits[int(event["worker"])].hurt(event["from"])
			_show_goods(event["goods"], "−", event["position"], LOST)
			world.hud.toast.push_urgent("Raiders %s. Road to %s closed" % ["took " + _goods_text(event["goods"]) if not event["goods"].is_empty() else "got nothing", sim.neighbors.stop_name(str(event["id"]))], "⚔", "road:%s" % event["id"])
			world.sound.feedback("hurt")
			world._save_soon()
		"raiders_seen":
			world.hud.toast.push_urgent("Raiders on the road to %s" % sim.neighbors.stop_name(str(event["id"])), "⚔", "road:%s" % event["id"])
			world.sound.feedback("call")
		"road_open":
			world.hud.toast.dismiss_key("road:%s" % event["id"])
			var got: Dictionary = event["back"].duplicate()
			for good in event["goods"]:
				got[good] = int(got.get(good, 0)) + int(event["goods"][good])
			world.hud.toast.push_urgent("%s%s" % ["Your tower drove the raiders off the road to %s" % sim.neighbors.stop_name(str(event["id"])) if event.get("tower", false) else "Road to %s is free" % sim.neighbors.stop_name(str(event["id"])), " · +%d coins" % int(event["coins"]) if int(event["coins"]) > 0 else ""], "✦", "", got)
			world.sound.feedback("complete")
			world._save_soon()
		"band_beaten":
			if int(event["coins"]) > 0:
				world.field_feedback.show_picture("+%d" % int(event["coins"]), Kit.texture("coins"), event["position"], Kit.GOLD)
		"walls_moved":
			world._sync_buildings()
			for m in event["moves"]:
				raise(m["to"])
			world.news.tell("Your wall moved out with the land", "✦")
			world.sound.feedback("complete")
		"raid_started":
			world.hud.toast.push_urgent("Something is happening", "⚔")
			_friends_came()
			world.sound.feedback("alarm")
			if world.autonomy.speed > 1:
				world._stop_observation("Attack.", false)
			world._save_soon()
		"raid_push":
			world.sound.feedback("call")
		"raid_over":
			var lost := int(event["lost"])
			# What fell one by one is in the sum below; the result must not wait behind it.
			world.hud.toast.dismiss_key("fell")
			var fallen := "" if lost == 0 else (" · 1 building lost" if lost == 1 else " · %d buildings lost" % lost)
			if event["won"]:
				var boss := str(event["boss"])
				world.hud.toast.push_urgent("%s · +%d coins%s" % ["%s beaten" % sim.raids.cfg["enemies"][boss]["name"] if boss != "" else "Beaten back", int(event["coins"]), fallen], "✦", "over", event["goods"])
				var things := things_of(event.get("leaves", {}))
				if not things.is_empty():
					world.hud.toast.push("They left %s%s" % [", ".join(PackedStringArray(things.map(func(t): return t[1]))), ". Nothing broken: half as much again" if event["clean"] else ""], "★")
				_better(event.get("better", []))
				_won(event)
				_cheer()
			elif event["paid"]:
				world.hud.toast.push_urgent("Paid. They stay away", "✦", "over")
			elif world.world_hq.news.is_empty(): # HQ fell: its card says it all
				world.hud.toast.push_urgent("They are gone" + fallen, "⚔", "over")
			world._sync_buildings()
			world._save_soon()
		"nest_cleared":
			var nest: Dictionary = sim.nests.nests[int(event["id"])]
			world.hud.toast.push_urgent("%s cleared. %s can be claimed" % [str(event["name"]), world.settlement.region_info(nest["section"])[0]], "✦")
			world.sound.feedback("complete")
			refresh_nest_views()
			world._save_soon()
		"nest_prize":
			var prize: Dictionary = event["prize"]
			world.hud.toast.push("Found: %s" % prize["text"], "★")
			var art: Texture2D = Kit.good_texture(prize["good"]) if prize.has("good") else Kit.texture(str(prize["icon"]))
			world.field_feedback.show_picture(str(prize["text"]), art, Vector3(event["at"].x, 1.5, event["at"].z), Kit.GOLD, Color.WHITE, world.field_feedback.REWARD)
			_better(event["better"])
			if event["power"]:
				world.hud.toast.push_urgent("Pick a power in Gear", "★")
			world._save_soon()
		"first_fine":
			world.hud.toast.push("A fine piece: %s. Sells double, or makes a better weapon" % Kit.words(event["good"]).to_lower(), "✦")
			world._save_soon()
		"skill_learned":
			world.player.move_speed = world.strategy.movement_speed()
			world.hud.toast.push("%s %d learned" % [event["name"], int(event["level"])], "★")
			world.sound.feedback("complete")
			world._save_soon()
		"first_weapon":
			world.hud.toast.push("%s in hand" % event["name"], "★")
			world.sound.feedback("complete")
			world._save_soon()
		"power_picked":
			world.hud.toast.push("%s is yours" % sim.spoils.data["powers"][event["id"]]["name"], "★")
			world.sound.feedback("complete")
			world._save_soon()
		"second_wind":
			world.hud.toast.push_urgent("Second wind", "✦")
		"nest_reward":
			if int(event.get("pace", 0)) > 0:
				world.hud.toast.push("Cleared in %d s: %s" % [int(event["seconds"]), "double goods, land 25% cheaper" if int(event["pace"]) == 2 else "half as many goods again"], "✦")
			var column := -0.5 * float(event["goods"].size() - 1)
			for good in event["goods"]:
				var got: Dictionary = event["goods"][good] # stored, in the bag, or left at the cache
				world.field_feedback.show_picture("+%d" % (int(got["stored"]) + int(got["carried"]) + int(got["cached"])), Kit.good_texture(str(good)), sim.hero.position + Vector3(1.9 * column, 0, 0), Color("#b6e0a2"), Color.WHITE, world.field_feedback.REWARD)
				column += 1.0
		_:
			return false
	return true

## Materials that reached a new level.
func _better(ids: Array) -> void:
	for id in ids:
		var rule: Dictionary = sim.spoils.data["materials"][id]
		world.hud.toast.push("%s %s: %s" % [rule["name"], sim.gear.roman(sim.spoils.level(id)), str(rule["text"]).to_lower()], "✦")

## [picture, "4 Sinew", 4] of materials, machine parts and goods.
func things_of(found: Dictionary) -> Array:
	return found.keys().map(func(id):
		var rule: Dictionary = sim.trips.thing(id)
		return [Kit.good_texture(rule["good"]) if rule.has("good") else Kit.texture(str(rule["icon"])), "%d %s" % [int(found[id]), rule["name"]], int(found[id])])

## Villages that are Friendly send fighters when a wave comes: one line for all of them.
func _friends_came() -> void:
	var villages: PackedStringArray = []
	var many := 0
	for village in sim.raids.rules()["friends"]:
		var sent: int = sim.guards.units.filter(func(g): return g.stay == "friend" and g.kind == sim.raids.rules()["friends"][village]).size()
		if sent > 0:
			many += sent
			villages.append(str(sim.neighbors.def(village)["name"]))
	if many > 0:
		world.hud.toast.push("%s send%s %d fighter%s" % [" and ".join(villages), "s" if villages.size() == 1 else "", many, "" if many == 1 else "s"], "⚑")

## The high point of the run: the large picture on the screen, a warm light at HQ.
func _won(event: Dictionary) -> void:
	var boss := str(event["boss"])
	world.sound.feedback("won_boss" if boss != "" else "won")
	world.hud.won.covered = func() -> bool: return world.management_open or world.hud.menu.visible or sim.hero.down
	world.hud.won.play(int(event["coins"]), boss, event["goods"], things_of(event.get("leaves", {})))
	for i in 6:
		fx.chips(Vector3(sin(i * 1.05) * 2.4, 2.2, -2.0 + cos(i * 1.05) * 1.9), WARM, 8, 0.12, 2.4, 1.1)

## The attack is beaten: guards and whoever stands about throw their arms up.
func _cheer() -> void:
	for unit in _views:
		if _views[unit].guard and unit.hp > 0 and unit.state != "down":
			_views[unit].perform("cheer", 0.95 + 0.02 * float(unit.id % 6))
	for recruit in world.recruits:
		recruit.cheer(3.2 + 0.15 * float(recruit.recruit_id % 5))

var _swing := {"back": false, "reach": 2.3, "arc": 150.0}

func _hero_impact(event: Dictionary) -> void:
	var from: Vector3 = event["from"]
	var to: Vector3 = event["to"]
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	way = way.normalized() if way.length() > 0.05 else sim.hero.facing
	match str(event["look"]):
		"slash":
			var steel: bool = str(sim.gear.weapon()["kind"]) == "machete"
			fx.slash(world.player.global_position + Vector3(0, 0.12, 0), way, float(_swing["reach"]) + 0.1, float(_swing["arc"]), _swing["back"], Color(0.92, 0.97, 1.0, 0.95) if steel else Color(1.0, 0.85, 0.6, 0.5))
			world.sound.feedback("slash")
		"thrust":
			arms_fx.thrust(world.player.global_position + Vector3(0, 0.1, 0), way, float(_swing["reach"]) + 0.2)
			world.sound.feedback("slash")
		"smash":
			# Where the head comes down; everything within reach of the hero feels it.
			var ground := Vector3(world.player.global_position.x, 0, world.player.global_position.z)
			arms_fx.smash(ground + way * 1.15, float(_swing["reach"]))
			world.sound.feedback("smash")
			world.camera_kick(0.15)
		"pierce":
			var barrel: Vector3 = world.player.muzzle()
			arms_fx.pierce(barrel, Vector3(from.x, barrel.y, from.z) + way * (float(_swing["reach"]) + 0.5))
			world.sound.feedback("sniper")
			world.camera_kick(0.13)
		"spread":
			_blast(world.player.muzzle(), way, float(_swing["reach"]), float(_swing["arc"]))
		_:
			for at in event["aims"] if not event["aims"].is_empty() else [to]:
				fx.shot(world.player.muzzle(), _chest(at))
			world.sound.feedback("shot")
	if int(event["hits"]) > 0:
		world.camera_kick(0.05 if str(event["look"]) in ["slash", "thrust"] else 0.09)

## The strong move of a weapon: the same picture, bigger and golden, so it is seen that something else happened.
const MOVE := Color(1.0, 0.82, 0.35, 1.0)
func _hero_move(event: Dictionary) -> void:
	var here: Vector3 = world.player.global_position
	var ground := Vector3(here.x, 0, here.z)
	var way := Vector3(event["to"].x - event["from"].x, 0, event["to"].z - event["from"].z)
	way = way.normalized() if way.length() > 0.05 else sim.hero.facing
	var reach := float(event["reach"])
	var kick := 0.14
	match str(event["look"]):
		"slash":
			fx.slash(here + Vector3(0, 0.12, 0), way, reach + 0.1, 350.0, _swing["back"], MOVE)
			world.sound.feedback("slash")
		"thrust":
			for side in [-0.12, 0.0, 0.12]:
				arms_fx.thrust(here + Vector3(0, 0.1, 0), way.rotated(Vector3.UP, side), reach + 0.2)
			world.sound.feedback("slash")
		"smash":
			arms_fx.smash(ground, reach)
			arms_fx.ring(ground, reach * 1.15, 0.7, MOVE)
			world.sound.feedback("boom")
			kick = 0.24
		"spread":
			_blast(world.player.muzzle(), way, reach, float(event["arc"]))
			arms_fx.ring(ground + way * reach * 0.5, reach * 0.6, 0.45, MOVE)
			kick = 0.2
		"pierce":
			var barrel: Vector3 = world.player.muzzle()
			arms_fx.pierce(barrel, Vector3(event["from"].x, barrel.y, event["from"].z) + way * (reach + 0.5))
			arms_fx.flash(_chest(event["to"]), 0.9, 0.25)
			world.sound.feedback("sniper")
			kick = 0.2
		"shot":
			for at in event["aims"]:
				fx.shot(world.player.muzzle(), _chest(at))
			world.sound.feedback("shot")
		_:
			pass # the grenades show themselves
	fx.chips(here + Vector3(0, 0.9, 0), MOVE, 7, 0.07, 2.4, 0.4)
	if int(event["hits"]) > 0:
		world.camera_kick(kick)

func _blast(from: Vector3, way: Vector3, reach: float, arc: float) -> void:
	fx.spread(Vector3(from.x, 0.8, from.z) - way * 0.4, way, reach, arc)
	fx.muzzle(from)
	for i in 5:
		var turned := way.rotated(Vector3.UP, deg_to_rad(arc) * (float(i) / 4.0 - 0.5) * 0.85)
		fx.shot(from, from + turned * reach * (0.8 + 0.05 * float((i * 3) % 4)), false)
	world.sound.feedback("shot")

func _guard_shot(event: Dictionary) -> void:
	var view := view_of_guard(int(event["id"]))
	if view == null:
		return
	var to: Vector3 = event["to"]
	var way := Vector3(to.x - event["from"].x, 0, to.z - event["from"].z).normalized()
	match str(event["look"]):
		"spread":
			var gun: Dictionary = sim.combat.gun_of(view.unit)
			_blast(view.muzzle(), way, float(gun["reach"]), float(gun["weapon"]["arc"]))
		"slash":
			fx.slash(view.global_position + Vector3(0, 0.8, 0), way, 1.7, 110.0, false, Color(1.0, 0.85, 0.6, 0.5))
		"pierce":
			arms_fx.pierce(view.muzzle(), _chest(event["from"] + way * (float(sim.combat.gun_of(view.unit)["reach"]) + 0.5)))
			world.sound.feedback("sniper")
		_:
			for at in event["aims"] if not event["aims"].is_empty() else [to]:
				fx.shot(view.muzzle(), _chest(at))
			world.sound.feedback("shot")

func _middle_of(anchor: Vector2i) -> Vector3:
	if anchor == Vector2i(-1, -1):
		return Vector3(0, 0.5, -0.3)
	var index: int = world.settlement.building_at_anchor(anchor)
	if index < 0:
		return Vector3.INF
	var c: Vector2 = world.settlement.buildings[index]["rect"].get_center()
	return Vector3(c.x, 0, c.y)
