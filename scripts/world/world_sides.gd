extends RefCounted
## Walls by side on the screen: one side of one square of land at a time, picked on the ground or in the bar; the line as see-through pieces on the ground (green: its
## goods are here, amber: it waits for them), the camera over that side. The model is sim_walls.gd; nothing is placed
## or set aside before the button is tapped.
const Walls = preload("res://scripts/sim/sim_walls.gd")
const Valley = preload("res://scripts/core/valley.gd")
const BuildingModel = preload("res://scripts/view/building_model.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const READY := Color(0.55, 1.0, 0.65, 0.8)
const LATER := Color(1.0, 0.78, 0.3, 0.8)
var world
## Id of the picked side (sim_walls.list).
var side := ""
## The towers a side comes with ("" = none).
var tower := "guard_tower"
## What the last tap on Build started, for one Undo.
var last: Array = []
var _root: Node3D
var _view: Dictionary = {}
var _list: Array = []
var _states: Dictionary = {}
var _made_of: Array = []
var _ghost_of: Array = []
var _own_size := 0.0
## What every open side together takes (sim_walls.all), or what raising all of them takes; looked at a moment after
## the picked side, so that a tap is answered first.
var _all: Dictionary = {}
var _all_of: Array = []
var _undo_at := [-1, false]

func _init(owner) -> void:
	world = owner

func on() -> bool:
	return world.build_mode != null and world.build_mode.siding

func begin() -> bool:
	if not world.manage_available() or world.guide_open:
		world.notice = "Build mode is unavailable here."
		return false
	world.set_management(false)
	world.selection = {}
	world._refresh_selection()
	world.build_mode.active = true
	world.build_mode.siding = true
	world.build_mode.kind = "wall"
	world.build_mode.panel.hide()
	world.build_mode.side_bar.show()
	world._auto_suggest_placement = false
	world.player.input_locked = true
	world.mobile.cancel()
	world.notice = ""
	world.Backdrop.set_grid_visible(world, true)
	if world.overview_unlocked() and not world.overview.active:
		world.overview.enter(world.sim.hero.position)
	if world.overview.active and world._overview_size_before <= 0.0:
		world._overview_size_before = world.overview.size
	_made_of = []
	_all_of = []
	tower = world.sim.chores.tower
	_known_of = []
	side = ""
	_look()
	# The nearest one that is still open; without any, the nearest.
	var near: Array = _list.filter(func(one): return _states[one["id"]] == "")
	side = _nearest(near if not near.is_empty() else _list, world.sim.hero.position)
	if side == "":
		world.cancel_build_mode()
		world.notice = "No open side"
		return false
	refresh()
	_frame()
	world._update_camera()
	world._update_hud()
	return true

func end() -> void:
	if _root != null:
		_root.queue_free()
		_root = null
	_ghost_of = []
	if on():
		world.build_mode.siding = false
		world.build_mode.side_bar.hide()

func pick(one: String) -> void:
	side = one
	refresh()
	# The ground stays still under the finger; only a side that is off the screen is brought in.
	if not picked().is_empty():
		var e := _ends(picked())
		var middle: Vector2 = (e[0] + e[1]) * 0.5
		world._look_there(Vector3(middle.x, 0.0, middle.y))

func picked() -> Dictionary:
	for one in _list:
		if one["id"] == side:
			return one
	return {}

## Both ends of a side on the ground.
func _ends(one: Dictionary) -> Array:
	var land := Valley.section_rect(one["section"])
	var at := land.get_center() + Vector2(one["way"]) * land.size * 0.5
	var along := Vector2(absf(one["way"].y), absf(one["way"].x)) * land.size * 0.5
	return [at - along, at + along]

func _nearest(sides: Array, point: Vector3) -> String:
	var best := ""
	var away := INF
	var at := Vector2(point.x, point.z)
	for one in sides:
		var e := _ends(one)
		var d := Geometry2D.get_closest_point_to_segment(at, e[0], e[1]).distance_to(at)
		if d < away - 0.01:
			away = d
			best = one["id"]
	return best

## A tap on the ground picks the side of the square whose line is nearest.
func tap(point: Vector3) -> void:
	pick(_nearest(_list, point))

func command(action: String) -> void:
	if action.begins_with("tower:"):
		tower = action.trim_prefix("tower:")
		refresh()
		return
	match action:
		"close":
			world.cancel_build_mode()
		"wall", "gate":
			world.begin_build_mode(action)
		"place":
			var raising: bool = _view["missing"].is_empty()
			var from := picked()
			if world.strategy_command("raise_side" if raising else "wall_side", side, from["way"], false, tower):
				if _go_on(from, raising): # straight to the next one: the button is under the finger already
					return
			refresh()
		"all":
			world.strategy_command("raise_all" if bool(_all.get("raising", false)) else "wall_all", "", Vector2i.ZERO, false, tower)
			refresh()
		"undo":
			take_back()

## The next side with something to do, going round the land: the one that begins nearest to where this one ends.
func _go_on(from: Dictionary, raising: bool) -> bool:
	_look()
	var ends := _ends(from)
	var away := func(one: Dictionary) -> float:
		var e := _ends(one)
		return minf(minf(e[0].distance_to(ends[0]), e[0].distance_to(ends[1])), minf(e[1].distance_to(ends[0]), e[1].distance_to(ends[1])))
	var next: Array = _list.filter(func(one): return one["id"] != from["id"] and _states[one["id"]] == ("stands" if raising else ""))
	next.sort_custom(func(a, b): return [away.call(a), a["id"]] < [away.call(b), b["id"]])
	for one in next:
		if raising and Walls.view(world.sim, one["way"], one["section"], tower, _known)["raise"]["anchors"].is_empty():
			continue
		pick(one["id"])
		return true
	return false

const NAMES := {"every": "All sides", "new": "Walls on the new land"}
## Tells what was started, with one Undo for all of it.
func placed(anchors: Array, name: String = "") -> void:
	last = anchors.duplicate()
	_undo_at = [-1, false]
	var mine := last
	world.hud.toast.push_action("%s ×%d" % [NAMES.get(name, "%s side" % Kit.words(name)), anchors.size()], "Undo",
		func(): if last == mine: take_back(),
		func() -> bool: return last == mine and can_undo())

func can_undo() -> bool:
	return not last.is_empty() and not world.guide_open and Walls.can_undo(world.sim, last)

## The same for the bar, asked in every frame: looked at once in a step.
func _undo_shown() -> bool:
	var now := [world.sim.clock.ticks, world.settlement.revision, last.size()]
	if _undo_at[0] is int or _undo_at[0] != now:
		_undo_at = [now, can_undo()]
	return _undo_at[1]

func take_back() -> void:
	if not can_undo():
		return
	var result: Dictionary = world._run_command({"cmd": "strategy", "action": "undo_side", "cells": last})
	world.notice = result["reason"]
	if result["ok"]:
		last = []
		world._save_if_enabled()
	world._update_hud()

func _state() -> Array:
	var town = world.settlement
	var have := {}
	for good in ["planks", "scrap", "bricks", "metal", "steel"]:
		have[good] = world.inventory.available(good)
	return [town.revision, town.plans.size(), town.sites.size(), town.buildings.size(), have, side, _undo_shown(), tower]

## What all the sides share is looked at once for each state of the town.
var _known: Dictionary = {}
var _known_of: Array = []
func _look() -> void:
	var town = world.settlement
	var now := [town.get_instance_id(), town.revision, town.plans.size(), town.sites.size(), town.buildings.size()]
	if now != _known_of:
		_known_of = now
		_known = Walls.book(town)
		_list = Walls.list(town)
		_states = Walls.states(town, _known)
	if picked().is_empty():
		side = _nearest(_list, world.sim.hero.position)

## Once a frame while the bar is open; works only when something changed.
func refresh() -> void:
	if not on():
		return
	var now := _state()
	if now == _made_of:
		_look_at_all(now)
		return
	_look()
	var one := picked()
	if one.is_empty(): # all the valley is yours
		world.cancel_build_mode()
		return
	var towers := Walls.towers(world.sim)
	if tower != "" and not towers.has(tower):
		tower = ""
	_view = Walls.view(world.sim, one["way"], one["section"], tower, _known)
	now = _state()
	_made_of = now
	world.build_mode.side_bar.show_side(side, _view, _list, _states, world.settlement.owned.keys(), now[4], now[6], towers, tower, _note())
	_ghosts(now[4])

## The button for all sides at once: what is still open, or without any what can be raised a level.
func _look_at_all(now: Array) -> void:
	var made_of := now.slice(0, 4) + [tower]
	if made_of != _all_of:
		_all_of = made_of
		var open: int = _states.values().count("")
		if open > 0:
			_all = Walls.all(world.sim, tower) if open > 1 else {}
		else:
			var rows := Walls.all_raise(world.settlement)
			_all = {"price": rows["price"], "sides": rows["anchors"].size(), "raising": true, "level": rows["level"]} if rows["anchors"].size() > _view["raise"]["anchors"].size() else {}
	world.build_mode.side_bar.show_all(_all, now[4])

## What the side comes with, in figures.
func _note() -> String:
	if tower == "":
		return "Walls and one gate"
	var roads := _roads()
	if roads != "": # what it does for a road says more than how far it shoots
		return roads
	var many := {}
	for piece in _view["missing"]:
		many[piece["kind"]] = int(many.get(piece["kind"], 0)) + 1
	var parts: Array = many.keys().map(func(kind): return "%d %s" % [many[kind], ("walls" if kind == "wall" and many[kind] > 1 else Kit.words(kind).to_lower() + ("s" if many[kind] > 1 else ""))])
	var reach: float = float(world.settlement.level_spec(tower, 1)["range"])
	return "%s%s: reach %s cells, %d cells apart, each covers the other" % [", ".join(parts) + ". " if not parts.is_empty() else "", Kit.words(tower), String.num(reach * 0.5, 1).trim_suffix(".0"), Walls.apart(world.sim, tower)]

## The roads the towers of this side would watch: "Road to Ashforge: towers watch 20% -> 64%".
func _roads() -> String:
	var sim = world.sim
	var land: Dictionary = {}
	var more: Array = []
	for piece in _view["missing"]:
		if piece["kind"] == tower:
			var c: Vector2 = world.settlement.building_rect([piece["anchor"]]).get_center()
			more.append([Vector3(c.x, 0, c.y), sim.combat._tower_reach({}, world.settlement.level_spec(tower, 1))])
	if more.is_empty():
		return ""
	for id in sim.roads.villages():
		if sim.roads.points(id).is_empty():
			continue
		var was := roundi(sim.roads.watched(id) * 100.0)
		var then := roundi(sim.roads.watched(id, more) * 100.0)
		if then > was:
			land[id] = [was, then]
	var ids := land.keys()
	ids.sort_custom(func(a, b): return land[a][1] - land[a][0] > land[b][1] - land[b][0])
	return "\n".join(PackedStringArray(ids.slice(0, 2).map(func(id): return "Road to %s: towers watch %d%% → %d%%" % [sim.neighbors.stop_name(id), land[id][0], land[id][1]])))

func _ghosts(have: Dictionary) -> void:
	var left := have.duplicate()
	var rows: Array = []
	for piece in _view["missing"]:
		var price: Dictionary = world.settlement.price(piece["kind"], piece["anchor"])
		var ready := price.keys().all(func(g): return int(left.get(g, 0)) >= int(price[g]))
		if ready:
			for g in price:
				left[g] -= int(price[g])
		rows.append([piece["kind"], piece["anchor"], ready])
	var shown := [rows, side, _states]
	if shown == _ghost_of and _root != null:
		return
	_ghost_of = shown.duplicate(true)
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	_root.name = "SideGhost"
	world.add_child(_root)
	# The other sides that are still open are lines on the ground: tap one.
	for one in _list:
		if one["id"] == side or _states[one["id"]] == "":
			var e := _ends(one)
			var middle: Vector2 = (e[0] + e[1]) * 0.5 - Vector2(one["way"]) * 1.0
			var long: Vector2 = (e[1] - e[0]).abs()
			var mine: bool = one["id"] == side
			world._box(_root, "Line_" + one["id"], Vector3(maxf(long.x - 1.0, 0.5), 0.05, maxf(long.y - 1.0, 0.5)), Vector3(middle.x, 0.04, middle.y), Color(0.5, 0.95, 0.85, 0.7) if mine else Color(1.0, 0.84, 0.37, 0.6))
	var tints := {}
	for ready in [true, false]:
		tints[ready] = StandardMaterial3D.new()
		tints[ready].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tints[ready].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tints[ready].albedo_color = READY if ready else LATER
	for row in rows:
		var rect: Rect2 = world.settlement.building_rect([row[1]])
		var center := rect.get_center()
		var before := _root.get_child_count()
		BuildingModel.create(_root, row[0], 1, rect, Vector3(center.x, 0, rect.end.y), Vector2i.ONE)
		if _root.get_child_count() == before:
			world._box(_root, "Piece", Vector3(rect.size.x, 1.5, rect.size.y), Vector3(center.x, 0.75, center.y), READY)
		world._box(_root, "Plate", Vector3(1.9, 0.06, 1.9), Vector3(center.x, 0.05, center.y), Color(tints[row[2]].albedo_color, 0.45))
		for mesh in _root.get_child(before).find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = tints[row[2]]
		if row[0] == tower and tower != "": # how far it shoots
			var ring := MeshInstance3D.new()
			var shape := TorusMesh.new()
			var reach: float = float(world.settlement.level_spec(tower, 1)["range"])
			shape.outer_radius = reach
			shape.inner_radius = reach - 0.16
			shape.rings = 48
			shape.ring_segments = 4
			ring.mesh = shape
			ring.position = Vector3(center.x, 0.06, center.y)
			ring.scale.y = 0.2
			ring.material_override = tints[row[2]]
			_root.add_child(ring)
		if row[0] == "gate":
			var icon := Sprite3D.new()
			icon.texture = Kit.glyph("door-open")
			icon.position = Vector3(center.x, 3.2, center.y)
			icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			icon.pixel_size = 0.055
			icon.modulate = Kit.INK
			icon.no_depth_test = true
			_root.add_child(icon)

## The whole line fits into the free room above the bar.
func _frame() -> void:
	if not world.overview.active:
		return
	var one := picked()
	if one.is_empty():
		return
	var e := _ends(one)
	var area := Rect2(e[0], Vector2.ZERO).expand(e[1])
	area = area.expand(area.get_center() - Vector2(one["way"]) * Valley.SECTION_SIZE).grow(5.0) # that square
	var screen: Vector2 = world.get_viewport().get_visible_rect().size
	var top: float = world.hud.hud_bottom()
	var bottom: float = screen.y - maxf(world.build_mode.side_bar.size.y, 240.0) - 16.0
	var free := maxf(bottom - top, 200.0)
	world.overview.size = clampf(maxf(area.size.x, area.size.y * screen.x / free), float(world.config["camera"]["overview_min_size"]), world.overview.max_size())
	var metres: float = world.overview.size / screen.x
	var middle := area.get_center()
	world.overview.focus = Vector3(middle.x, 0.0, middle.y + (screen.y * 0.5 - (top + bottom) * 0.5) * metres)
