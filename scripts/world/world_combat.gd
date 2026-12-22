extends Node
## Everything a fight shows (owner, 2026-12-22: "Focus on making combat smooth animation wise"): the figures of
## infected, guards and tower shooters, blades and shots, hits, bars over the hurt, walls that shake and fall, the
## arrow to where an attack comes from. The rules live in scripts/sim/sim_combat.gd; nothing here changes sim state.
const FighterView = preload("res://scripts/actors/fighter_view.gd")
const ActorModel = preload("res://scripts/view/actor_model.gd")
const GearLook = preload("res://scripts/view/look/gear_look.gd")
const PeopleLook = preload("res://scripts/view/look/people_look.gd")
const StrikeFx = preload("res://scripts/view/strike_fx.gd")
const WallRuns = preload("res://scripts/view/look/wall_runs.gd")
const MeshKit = preload("res://scripts/view/look/mesh_kit.gd")
const MadeBuildings = preload("res://scripts/view/look/made_buildings.gd")
const Bars = preload("res://scripts/world/combat_bars.gd")
const NestCard = preload("res://scripts/ui/nest_card.gd")
const NestLook = preload("res://scripts/view/look/nest_look.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const FoeFx = preload("res://scripts/view/foe_fx.gd")
const FoeLook = preload("res://scripts/view/look/foe_look.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const LOST := Color("#ff9a86")
const TAP_RADIUS := 3.0
const SPLASH := Color("#8f6aa8")
const DUST := Color("#b3a78c")
## Nobody further from the camera's middle than this is animated every frame.
const NEAR := 34.0
const SIDE_NAMES := {"north": "north", "east": "east", "south": "south", "west": "west"}

var world
var nest_root: Node3D
var fighters_root: Node3D
var fx: StrikeFx
var bars: Bars
## Rings of warning, globs in the air, splashes (foe_fx.gd).
var foe_fx: FoeFx
## Infected of an attack and guards: unit -> view.
var _views: Dictionary = {}
var _nest_views: Array = []
var _to_make: Array = [] # [nest root, enemy]: each costs a few ms, so one per frame
var _spare: Dictionary = {}
var _towers: Dictionary = {} # anchor -> {node, figure, level, look, blow}
var _runs: MeshInstance3D
var _runs_key := "-"
var _runs_town: Array = []
var _shakes: Dictionary = {} # building anchor -> seconds left
var _hurt_seen: Dictionary = {} # building anchor -> seconds its bar still shows
var _arrow: MeshInstance3D
var _raid_at := Vector3.INF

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
	bars = Bars.new()
	add_child(bars)
	_runs = MeshInstance3D.new()
	_runs.name = "WallRuns"
	_runs.material_override = MeshKit.material()
	add_child(_runs)

func reset() -> void:
	_boss = null
	_boss_said = null
	for unit in _views:
		_views[unit].queue_free()
	_views = {}
	for anchor in _towers:
		_towers[anchor]["node"].queue_free()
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
	_raid_at = Vector3.INF
	_missing = []
	_seen_tick = -1
	_arrow_tick = -1
	_runs_town = []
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
		var c: Vector3 = nest["center"]
		NestLook.build(marks, int(nest["id"]), c)
		var sign := Label3D.new()
		sign.text = str(nest["name"]).to_upper() + "\nINFECTED"
		sign.position = c + Vector3(0, 2.6, 0)
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.no_depth_test = true
		sign.font_size = 36
		sign.outline_size = 8
		sign.pixel_size = 0.012
		sign.modulate = Color("#ffb59a")
		# The nest reads as a danger icon bubble (label_bubbles.gd).
		sign.add_to_group("look_bubble_labels")
		marks.add_child(sign)
		for e in nest["enemies"]:
			if e.is_alive():
				_to_make.append([root, e])
	refresh_nest_views()

func make_next_walker(only: Node = null) -> bool:
	for i in _to_make.size():
		if only == null or _to_make[i][0] == only:
			var row: Array = _to_make.pop_at(i)
			var view := _figure(row[1], false)
			row[0].add_child(view)
			_nest_views.append(view)
			return true
	return false

## Every figure of the nests, made now if need be (fixtures).
func nest_figures() -> Array:
	while make_next_walker():
		pass
	return _nest_views

func _figure(unit, guard: bool) -> FighterView:
	var view := FighterView.new()
	var tall := float(FighterView.GUARD_HEIGHT.get(unit.kind, 1.45)) if guard else float(sim.combat.cfg["enemies"][unit.kind]["height"])
	view.bind(unit, guard, tall)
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
	return NestCard.model(world, id)

# --- every frame ----------------------------------------------------------------------------
func frame(delta: float) -> void:
	var tick: int = sim.clock.ticks
	var part: float = sim.step_progress_seconds() / sim.fixed_step
	var middle: Vector3 = world.player.global_position
	# Who fights, and with what, changes only when the sim takes a step.
	var step: bool = tick != _seen_tick or not _missing.is_empty()
	_seen_tick = tick
	if step:
		_sync_fighters()
	var rows: Array = []
	_boss = null
	foe_fx.begin()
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
		elif view.fallen < 0.0 and (unit.hp < unit.max_hp or unit.state == "down"):
			rows.append([view.global_position + Vector3(0, view.height + 0.35, 0), float(unit.hp) / float(unit.max_hp), Bars.FRIEND if view.guard else Bars.ENEMY, 46.0 if view.heavy else 34.0])
	for view in _nest_views:
		if not is_instance_valid(view) or not view.is_visible_in_tree():
			continue
		var far: bool = view.global_position.distance_to(middle) > NEAR
		view.process_mode = Node.PROCESS_MODE_DISABLED if far else Node.PROCESS_MODE_INHERIT
		if far:
			continue
		var unit = view.unit
		view.frame(tick, part, delta, sim.combat.cfg["enemies"][unit.kind])
		if view.fallen < 0.0:
			_frame_foe(view, sim.combat.cfg["enemies"][unit.kind])
		if view.gone():
			view.hide()
		elif view.fallen < 0.0 and unit.hp < unit.max_hp:
			rows.append([view.global_position + Vector3(0, view.height + 0.35, 0), float(unit.hp) / float(unit.max_hp), Bars.ENEMY, 34.0])
	var hero = sim.hero
	if hero.hp < hero.max_hp:
		rows.append([middle + Vector3(0, 1.35, 0), float(hero.hp) / float(hero.max_hp), Bars.FRIEND, 44.0])
	_frame_towers(delta)
	_frame_buildings(delta, rows)
	foe_fx.finish(delta)
	bars.show_boss(_boss_row(), delta)
	bars.show_rows(rows, world.camera)
	_frame_arrow()

var _boss = null      # the boss that is here now
var _boss_said = null # the one whose sting was played
const STEP_FELT := 9.0

## What one infected warns of (ring and globs), its heavy steps, and whether it is a boss.
func _frame_foe(view: FighterView, rule: Dictionary) -> bool:
	var unit = view.unit
	if unit.state == "windup" and not unit.aims.is_empty():
		var u := view.wound()
		var i := 0
		for at in unit.aims:
			foe_fx.ring(at, float(rule["blast"]), u)
			if str(rule["attack"]) == "lob" and u > FighterView.SPAT:
				foe_fx.glob(view.mouth(i), at, (u - FighterView.SPAT) / (1.0 - FighterView.SPAT), 0.2 if unit.aims.size() == 1 else 0.27)
			i += 1
	if view.stepped and view.height > 2.4:
		fx.chips(view.global_position + Vector3(0, 0.1, 0), DUST, 6, 0.12, 1.5, 0.6)
		var near := 1.0 - _far(unit.position) / STEP_FELT
		if near > 0.0:
			world.camera_kick(0.015 + 0.03 * near)
			world.sound.feedback("step")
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
	return {"name": str(sim.combat.cfg["enemies"][_boss.kind]["name"]), "left": float(_boss.hp) / float(_boss.max_hp),
		"top": maxf(world.hud.hud_bottom(), stack.offset_top + stack.get_combined_minimum_size().y) + 12.0}

## "10 Steel, 2 Planks": at the most two kinds in words.
func _goods_text(goods: Dictionary) -> String:
	var parts: PackedStringArray = []
	for good in goods:
		if parts.size() < 2:
			parts.append("%d %s" % [int(goods[good]), ProductionMap.good_name(sim.config["content"], str(good))])
	return ", ".join(parts) + (" and more" if goods.size() > 2 else "")

func _show_goods(goods: Dictionary, sign: String, at: Vector3, color: Color) -> void:
	for good in goods.keys().slice(0, 3):
		world.field_feedback.show_picture("%s%d" % [sign, int(goods[good])], Kit.good_texture(str(good)), at, color)

## A spit or a stomp came down.
func _burst(event: Dictionary) -> void:
	var at: Vector3 = event["at"]
	var radius := float(event["radius"])
	var near := clampf(1.3 - _far(at) / 12.0, 0.0, 1.0)
	if str(event["look"]) == "slam":
		foe_fx.stomp(at, radius)
		world.camera_kick(0.16 * near)
		if near > 0.0:
			world.sound.feedback("boom")
	else:
		foe_fx.splash(at, radius)
		if near > 0.0:
			world.sound.feedback("splat")

var _seen_tick := -1
## Fighters without a figure yet: each costs a few ms on a phone, so a big wave gets them over several frames.
var _missing: Array = []
const NEW_A_FRAME := 2

func _sync_fighters() -> void:
	var there := {}
	_missing = []
	for guard in [true, false]:
		for unit in (sim.guards.units if guard else sim.raids.units):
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

func view_of_guard(id: int) -> FighterView:
	for unit in _views:
		if _views[unit].guard and unit.id == id:
			return _views[unit]
	return null

# --- towers and walls -------------------------------------------------------------------------
func _frame_towers(delta: float) -> void:
	var town := [world.settlement.get_instance_id(), world.settlement.revision, world.settlement.buildings.size()]
	var key := _runs_key
	if town != _runs_town:
		_runs_town = town
		key = WallRuns.key_of(world.settlement.buildings)
	if key != _runs_key:
		_runs_key = key
		_runs.mesh = WallRuns.build(world.settlement.buildings)
		var wanted := {}
		for b in world.settlement.buildings:
			if b["kind"] == "guard_tower":
				wanted[b["anchor"]] = b
		for anchor in _towers.keys():
			if not wanted.has(anchor) or int(wanted[anchor].get("level", 1)) != _towers[anchor]["level"]:
				_towers[anchor]["node"].queue_free()
				_towers.erase(anchor)
		for anchor in wanted:
			if not _towers.has(anchor):
				_towers[anchor] = _shooter(wanted[anchor])
	for anchor in _towers:
		var row: Dictionary = _towers[anchor]
		row["node"].rotation.y = lerp_angle(row["node"].rotation.y, row["look"], 1.0 - exp(-delta * 9.0))

## The tower's own shooter ("comes with a person inside that does not count").
func _shooter(b: Dictionary) -> Dictionary:
	var level := int(b.get("level", 1))
	var c: Vector2 = b["rect"].get_center()
	var stand: Vector3 = MadeBuildings.made("guard_tower", level, Vector2i.ONE)["info"]["stand"]
	var node := Node3D.new()
	node.position = Vector3(c.x, stand.y, c.y)
	fighters_root.add_child(node)
	var figure := ActorModel.create(node, "survivor_b", 1.4, 0.0) as ActorModel
	if figure != null:
		GearLook.guard(figure, "tower")
		figure.set_meta("weapon", "rifle")
		PeopleLook.refresh(figure)
	var out: Vector2 = c - Vector2(0, -2)
	return {"node": node, "figure": figure, "level": level, "look": atan2(out.x, out.y)}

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

## Buildings on their way up (just finished) or down (just destroyed): {group, middle, time, down, way}.
var _moving: Array = []
var _ruins: Dictionary = {} # anchors that fell, until their picture is taken over
const RISE := 0.45
const TUMBLE := 0.9

## A finished building comes out of the ground with a small overshoot.
func raise(anchor: Vector2i) -> void:
	var group := _building_group(anchor)
	var index: int = world.settlement.building_at_anchor(anchor)
	if group == null or index < 0:
		return
	var c: Vector2 = world.settlement.buildings[index]["rect"].get_center()
	_moving.append({"group": group, "middle": Vector3(c.x, 0, c.y), "time": 0.0, "down": false})
	_pose_moving(_moving[-1])

## The picture of a destroyed building stays for a moment and falls. False: it was only taken down or upgraded.
func take_ruin(item: Dictionary, group: Node3D) -> bool:
	if not _ruins.erase(item["anchor"]):
		return false
	for sign in group.find_children("*", "Label3D", true, false) + group.find_children("*", "Sprite3D", true, false):
		sign.hide()
	fighters_root.add_child(group)
	var c: Vector2 = item["rect"].get_center()
	var turn := float(absi(hash(item["anchor"])) % 628) / 100.0
	_moving.append({"group": group, "middle": Vector3(c.x, 0, c.y), "time": 0.0, "down": true, "way": Vector3(cos(turn), 0, sin(turn)), "tall": 1.0 + minf(item["rect"].size.x, 4.0) * 0.45})
	return true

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
			else:
				row["group"].transform = Transform3D.IDENTITY

func _pose_moving(row: Dictionary) -> void:
	var pose := Transform3D.IDENTITY
	if row["down"]:
		var u := clampf(float(row["time"]) / TUMBLE, 0.0, 1.0)
		var shake := sin(float(row["time"]) * 60.0) * 0.05 * (1.0 - u)
		pose = Transform3D(Basis(row["way"], u * u * 0.32).scaled(Vector3(1.0, 1.0 - 0.45 * u * u, 1.0)), Vector3(shake, -float(row["tall"]) * u * u * 1.6, shake * 0.6))
	else:
		var u := clampf(float(row["time"]) / RISE, 0.0, 1.0)
		var grown := 1.0 + 2.2 * pow(u - 1.0, 3.0) + 1.2 * pow(u - 1.0, 2.0) # past full height, then back
		pose.basis = Basis.from_scale(Vector3(0.86 + 0.14 * minf(grown, 1.05), maxf(0.02, grown), 0.86 + 0.14 * minf(grown, 1.05)))
	var middle: Vector3 = row["middle"]
	(row["group"] as Node3D).transform = Transform3D(Basis(), middle) * pose * Transform3D(Basis(), -middle)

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
func _attack_goal() -> Vector3:
	var goal := Vector3.INF
	if sim.raids.here():
		var best := INF
		for unit in sim.raids.units:
			var d: float = unit.position.distance_to(sim.hero.position)
			if unit.is_alive() and d < best:
				best = d
				goal = unit.position
		if goal == Vector3.INF:
			goal = _raid_at
		elif best < 9.0:
			goal = Vector3.INF
	elif sim.raids.enabled and sim.raids.wait < 25.0:
		goal = sim.raids.spawn_point()
	return goal

# --- events ---------------------------------------------------------------------------------------
static func side_text(side: String) -> String:
	return str(SIDE_NAMES.get(side, side))

func _chest(p: Vector3) -> Vector3:
	return Vector3(p.x, 0.85, p.z)

## Turn fight facts into figures, sound and a few words. True when the event was handled.
func apply_event(event: Dictionary) -> bool:
	match str(event["type"]):
		"hero_swing":
			var look := str(event["look"])
			var back: bool = world.player.strike(look, float(event["windup"]), float(event["recover"]))
			event["back"] = back
			_swing = {"back": back, "reach": float(event["reach"]), "arc": float(event["arc"])}
		"hero_impact":
			_hero_impact(event)
		"infected_hit":
			var at: Vector3 = event["position"]
			fx.chips(_chest(at), SPLASH, 9 if event["killed"] else 5, 0.08, 2.2)
			world.sound.feedback("hit")
			if event["killed"]:
				fx.chips(Vector3(at.x, 0.2, at.z), DUST, 8, 0.09, 1.4, 0.6)
				if _boss != null and _boss.id == int(event["enemy"]):
					for i in 5:
						fx.chips(Vector3(at.x + sin(i * 1.26) * 0.8, 0.9, at.z + cos(i * 1.26) * 0.8), SPLASH if i % 2 == 0 else DUST, 12, 0.18, 3.0, 0.9)
					world.camera_kick(0.14)
					world.sound.feedback("boom")
		"burst":
			_burst(event)
		"looted":
			fx.chips(_chest(event["position"]), FoeLook.SACK, 10, 0.1, 2.0, 0.6)
			_show_goods(event["goods"], "−", event["position"], LOST)
			world.hud.toast.push("Looter took %s" % _goods_text(event["goods"]), "✕")
			world.sound.feedback("hurt")
		"loot_back":
			fx.chips(_chest(event["position"]), FoeLook.SACK, 10, 0.1, 2.0, 0.6)
			_show_goods(event["goods"], "+", event["position"] + Vector3(0, 0.8, 0), Color("#b6e0a2"))
			world.hud.toast.push("Got it back: %s" % _goods_text(event["goods"]), "✦")
			world.sound.feedback("deposit")
		"loot_gone":
			world.hud.toast.push("A looter got away with %s" % _goods_text(event["goods"]), "✕")
		"hero_hit":
			world.player.hurt(event["from"])
			world.sound.feedback("hurt")
		"hero_retreat":
			world.hud.toast.push("Knocked out. You wake at HQ", "✚")
			world.guided_return = false
			world.player.reset_position()
			world.player.place(sim.hero.position)
			world._update_camera()
		"guard_hit", "person_hit":
			fx.chips(_chest(event["position"]), Color("#c9584a"), 4, 0.06, 1.4)
		"guard_shot":
			_guard_shot(event)
		"tower_shot":
			var row: Dictionary = _towers.get(event["anchor"], {})
			if not row.is_empty():
				var way: Vector3 = event["to"] - event["from"]
				row["look"] = atan2(way.x, way.z)
				if row["figure"] != null:
					row["figure"].arms().strike("attack_ranged", 0.05, 0.5)
				var muzzle: Vector3 = row["node"].global_position + Vector3(way.x, 0, way.z).normalized() * 0.7 + Vector3(0, 0.85, 0)
				fx.shot(muzzle, _chest(event["to"]))
				world.sound.feedback("shot")
		"guard_died":
			world.hud.toast.push("%s died" % str(event["name"]), "✚")
			world.sound.feedback("hurt")
			world._save_soon()
		"person_died":
			world.hud.toast.push("%s died out there" % str(event["name"]), "✚")
			world.sound.feedback("hurt")
			world._save_soon()
		"worker_injured":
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
			world.sound.feedback("hit")
		"building_fell":
			var c: Vector2 = event["rect"].get_center()
			for i in 4:
				fx.chips(Vector3(c.x + sin(i * 1.6) * 0.6, 0.5, c.y + cos(i * 1.6) * 0.6), DUST, 12, 0.16, 2.6, 0.9)
			world.hud.toast.push("%s destroyed" % str(world.settlement.spec(event["kind"]).get("name", event["kind"])), "✕", "fell", 1)
			world.sound.feedback("boom")
			world._demolish_armed = -1
			if str(world.selection.get("type", "")) == "building":
				world.selection = {}
			_ruins[event["anchor"]] = true
			world._sync_buildings()
			_ruins.clear()
			world._save_soon()
		"hq_fell":
			world.hud.toast.push("HQ was overrun. What it held is gone", "✕")
			world.sound.feedback("boom")
			for i in 6:
				fx.chips(Vector3(sin(i) * 1.8, 1.2, -2 + cos(i) * 1.4), DUST, 14, 0.2, 2.8, 1.0)
			world._save_soon()
		"item_broken":
			world.hud.toast.push("%s is worn out: repair it" % str(event["name"]), "✕", "worn:%s" % event["name"])
		"band_came":
			var parts: PackedStringArray = []
			for side in event["sides"]:
				parts.append("%d from the %s" % [int(event["sides"][side]), side_text(side)])
			world.hud.toast.push(" · ".join(parts), "⚔")
		"band_beaten":
			if int(event["coins"]) > 0:
				world.field_feedback.show_picture("+%d" % int(event["coins"]), Kit.texture("coins"), event["position"], Kit.COIN, Kit.COIN)
		"walls_moved":
			world._sync_buildings()
			for m in event["moves"]:
				raise(m["to"])
			world.hud.toast.push("Your wall moved out with the land", "✦")
			world.sound.feedback("complete")
		"raid_warning":
			var leader: String = sim.raids.view()["boss"]
			world.hud.toast.push("%s from the %s soon" % ["Boss: %s" % sim.raids.cfg["enemies"][leader]["name"] if leader != "" else "Attack", side_text(event["side"])], "⚔")
			world.sound.feedback("alarm")
		"raid_started":
			_raid_at = event["position"]
			world.hud.toast.push("They are here: %d from the %s" % [int(event["count"]), side_text(event["side"])], "⚔")
			_friends_came()
			world.sound.feedback("alarm")
			if world.autonomy.speed > 1:
				world._stop_observation("Attack.", false)
			world._save_soon()
		"raid_over":
			_raid_at = Vector3.INF
			var lost := int(event["lost"])
			# What fell one by one is in the sum below; the result must not wait behind it.
			world.hud.toast.dismiss_key("fell")
			if event["won"]:
				var boss := str(event["boss"])
				world.hud.toast.push("%s · +%d coins" % ["%s beaten" % sim.raids.cfg["enemies"][boss]["name"] if boss != "" else "Beaten back", int(event["coins"])], "✦", "", 0, event["goods"])
				world.sound.feedback("complete")
				_cheer()
			elif event["paid"]:
				world.hud.toast.push("Paid. They stay away", "✦")
			else:
				world.hud.toast.push("They are gone", "⚔")
			if lost > 0:
				world.hud.toast.push("%s lost. The next attack comes later" % ("1 building" if lost == 1 else "%d buildings" % lost), "⚔")
			world._sync_buildings()
			world._save_soon()
		"nest_cleared":
			var nest: Dictionary = sim.nests.nests[int(event["id"])]
			world.hud.toast.push("%s cleared. %s can be claimed" % [str(event["name"]), world.settlement.region_info(nest["section"])[0]], "✦")
			world.sound.feedback("complete")
			refresh_nest_views()
			world._save_soon()
		"nest_reward":
			for good in event["goods"]:
				world.field_feedback.show_picture("+%d" % int(event["goods"][good]), Kit.good_texture(str(good)), sim.hero.position, Color("#b6e0a2"))
		_:
			return false
	return true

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
		"spread":
			_blast(world.player.muzzle(), way, float(_swing["reach"]), float(_swing["arc"]))
		_:
			fx.shot(world.player.muzzle(), _chest(to))
			world.sound.feedback("shot")
	if int(event["hits"]) > 0:
		world.camera_kick(0.05 if str(event["look"]) == "slash" else 0.09)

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
		_:
			fx.shot(view.muzzle(), _chest(to))
			world.sound.feedback("shot")

func _middle_of(anchor: Vector2i) -> Vector3:
	if anchor == Vector2i(-1, -1):
		return Vector3(0, 0.5, -0.3)
	var index: int = world.settlement.building_at_anchor(anchor)
	if index < 0:
		return Vector3.INF
	var c: Vector2 = world.settlement.buildings[index]["rect"].get_center()
	return Vector3(c.x, 0, c.y)
