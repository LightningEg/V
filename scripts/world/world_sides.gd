extends RefCounted
## Walls by side on the screen: the bar with four sides, the line as see-through pieces on the ground (green: its
## goods are here, amber: it waits for them), the camera over that side. The model is sim_walls.gd; nothing is placed
## or set aside before the button is tapped.
const Walls = preload("res://scripts/sim/sim_walls.gd")
const BuildingModel = preload("res://scripts/view/building_model.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const READY := Color(0.55, 1.0, 0.65, 0.8)
const LATER := Color(1.0, 0.78, 0.3, 0.8)
var world
var side := "north"
## What the last tap on Build started, for one Undo.
var last: Array = []
var last_side := ""
var _root: Node3D
var _views: Dictionary = {}
var _made_of: Array = []
var _ghost_of: Array = []
var _own_size := 0.0

func _init(owner) -> void:
	world = owner

func on() -> bool:
	return world.build_mode != null and world.build_mode.siding

func begin() -> bool:
	if not world.manage_available() or world.guide_open:
		world.notice = "Build mode is unavailable here."
		return false
	world.set_management(false)
	world.build_mode.active = true
	world.build_mode.siding = true
	world.build_mode.kind = "wall"
	world.build_mode.panel.hide()
	world.build_mode.trip_tag.hide()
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
	_look()
	# The side with the most still open.
	for one in Walls.SIDES:
		if _views[one]["missing"].size() > _views[side]["missing"].size():
			side = one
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
	_frame()

## A tap on the ground picks the side whose line is nearest.
func tap(point: Vector3) -> void:
	var cell: Vector2i = world.settlement.cell_at(point)
	var best := side
	var away := INF
	for one in Walls.SIDES:
		for lane in Walls.edge(world.settlement, Walls.SIDES[one]):
			var d: float = (lane["cell"] - cell).length_squared()
			if d < away:
				away = d
				best = one
	pick(best)

func command(action: String) -> void:
	match action:
		"close":
			world.cancel_build_mode()
		"wall", "gate":
			world.begin_build_mode(action)
		"place":
			var raising: bool = _views[side]["missing"].is_empty()
			world.strategy_command("raise_side" if raising else "wall_side", side, Walls.SIDES[side])
			refresh()
		"undo":
			take_back()

## Tells what was started, with one Undo for all of it.
func placed(anchors: Array) -> void:
	last = anchors.duplicate()
	last_side = side
	var mine := last
	world.hud.toast.push_action("%s side ×%d" % [Kit.words(side), anchors.size()], "Undo",
		func(): if last == mine: take_back(),
		func() -> bool: return last == mine and can_undo())

func can_undo() -> bool:
	return not last.is_empty() and not world.guide_open and Walls.can_undo(world.sim, last)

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
	return [town.revision, town.plans.size(), town.sites.size(), town.buildings.size(), have, side, last_side == side and can_undo()]

func _look() -> void:
	for one in Walls.SIDES:
		_views[one] = Walls.view(world.sim, Walls.SIDES[one])

## Once a frame while the bar is open; works only when something changed.
func refresh() -> void:
	if not on():
		return
	var now := _state()
	if now == _made_of:
		return
	if _made_of.is_empty() or now.slice(0, 4) != _made_of.slice(0, 4):
		_look()
	_made_of = now
	world.build_mode.side_bar.show_side(side, _views, world.settlement.owned.keys(), now[4], now[6])
	_ghosts(now[4])

func _ghosts(have: Dictionary) -> void:
	var left := have.duplicate()
	var rows: Array = []
	for piece in _views[side]["missing"]:
		var price: Dictionary = world.settlement.price(piece["kind"], piece["anchor"])
		var ready := price.keys().all(func(g): return int(left.get(g, 0)) >= int(price[g]))
		if ready:
			for g in price:
				left[g] -= int(price[g])
		rows.append([piece["kind"], piece["anchor"], ready])
	if rows == _ghost_of and _root != null:
		return
	_ghost_of = rows
	if _root != null:
		_root.queue_free()
	_root = Node3D.new()
	_root.name = "SideGhost"
	world.add_child(_root)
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
		if row[0] == "gate":
			var icon := Sprite3D.new()
			icon.texture = Kit.texture("door-open")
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
	var line: Array = Walls.edge(world.settlement, Walls.SIDES[side]).map(func(lane): return world.settlement.cell_rect(lane["cell"]))
	if line.is_empty():
		return
	var area: Rect2 = line[0]
	for rect in line:
		area = area.merge(rect)
	area = area.merge(Rect2(world.settlement.HQ.x - 2.0, world.settlement.HQ.z - 2.0, 4.0, 4.0)).grow(3.0)
	var screen: Vector2 = world.get_viewport().get_visible_rect().size
	var top: float = world.hud.hud_bottom()
	var bottom: float = screen.y - maxf(world.build_mode.side_bar.size.y, 240.0) - 16.0
	var free := maxf(bottom - top, 200.0)
	world.overview.size = clampf(maxf(area.size.x, area.size.y * screen.x / free), float(world.config["camera"]["overview_min_size"]), world.overview.max_size())
	var metres: float = world.overview.size / screen.x
	var middle := area.get_center()
	world.overview.focus = Vector3(middle.x, 0.0, middle.y + (screen.y * 0.5 - (top + bottom) * 0.5) * metres)
