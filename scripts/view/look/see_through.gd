extends RefCounted
## The building the hero is in or behind is drawn see-through, so the player never loses him; in a fight also the ones
## that hide the nearest attackers. (Trees: resource_field_view.gd.) View only.
## GL Compatibility ignores GeometryInstance3D.transparency, so the meshes borrow a transparent copy of
## their (shared) materials; there are only about eight of those in the whole game.
const SoftLook := preload("res://scripts/view/look/soft_look.gd")
const ALPHA := 0.28
const HERO_TOP := 1.4
## Metres hidden behind one metre of height at the follow camera's 50 degree pitch.
const LEAN := 0.84
## Fields and other low things never hide the hero.
const LOW := 1.3
static var _copies := {} # material -> its transparent copy

## Seconds something stays see-through after an attacker has come out from behind it: no flicker.
const HOLD := 0.7
var _rows: Array = []    # [ground that hides the hero: Rect2, roots: Array]
var _key: Array = []
var _shown: Dictionary = {} # number of a row -> {kept: Array, until: seconds, -1 = as long as the hero is there}

## The ground on which a building of this height hides the hero (the camera looks north, toward -Z).
static func hides(rect: Rect2, height: float) -> Rect2:
	var back := maxf(0.0, (height - HERO_TOP) * LEAN)
	return Rect2(rect.position - Vector2(0.1, back), rect.size + Vector2(0.2, back + 0.1))

## One building; `roots` because the HQ is made of several nodes.
func add(rect: Rect2, height: float, roots: Array) -> void:
	if height >= LOW:
		_rows.append([hides(rect, height), roots])

## Before the buildings are made again: the old materials go back and every row is forgotten.
func reset() -> void:
	_clear()
	_rows.clear()
	_key = []

## Every frame; it only looks again when the hero or one of the attackers (`foes`) moved a quarter metre.
func follow(at: Vector3, map_open: bool, foes: Array = []) -> void:
	var p := Vector2(at.x, at.z)
	var key := [(p * 4.0).round(), _rows.size(), map_open]
	for foe in foes:
		key.append(Vector2i(roundi(foe.x * 4.0), roundi(foe.z * 4.0)))
	var holding := false
	for i in _shown:
		holding = holding or _shown[i]["until"] >= 0.0
	if key == _key and not holding:
		return
	_key = key
	var now := float(Time.get_ticks_msec()) / 1000.0
	var hero := -1 if map_open else _row_over(p)
	var wanted := {}
	if hero >= 0:
		wanted[hero] = -1.0
	if not map_open:
		for foe in foes:
			var i := _row_over(Vector2(foe.x, foe.z))
			if i >= 0 and not wanted.has(i):
				wanted[i] = now + HOLD
	for i in _shown.keys():
		var until: float = _shown[i]["until"]
		if not wanted.has(i) and (map_open or until < now):
			_restore(i)
	for i in wanted:
		if not _shown.has(i):
			_shown[i] = {"kept": _fade(_rows[i][1]), "until": -1.0}
		_shown[i]["until"] = wanted[i]

func _row_over(p: Vector2) -> int:
	var best := -1
	var near := INF
	for i in _rows.size():
		if _rows[i][0].has_point(p):
			var d: float = p.distance_to(_rows[i][0].get_center())
			if d < near:
				near = d
				best = i
	return best

func _show(roots: Array) -> void:
	_clear()
	_shown[-1] = {"kept": _fade(roots), "until": -1.0}

func _fade(roots: Array) -> Array:
	var kept: Array = []
	for root in roots:
		if not is_instance_valid(root):
			continue
		var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
		if root is MeshInstance3D:
			meshes.append(root)
		for mesh in meshes:
			_ghost(mesh, kept)
	return kept

func _ghost(mesh: MeshInstance3D, kept: Array) -> void:
	var own: Array = []
	for i in mesh.get_surface_override_material_count():
		own.append(mesh.get_surface_override_material(i))
	kept.append([mesh, mesh.material_override, own])
	if mesh.material_override != null:
		mesh.material_override = _copy(mesh.material_override)
	else:
		for i in own.size():
			mesh.set_surface_override_material(i, _copy(mesh.get_active_material(i)))

func _clear() -> void:
	for i in _shown.keys():
		_restore(i)

func _restore(index: int) -> void:
	for row in _shown[index]["kept"]:
		if is_instance_valid(row[0]):
			row[0].material_override = row[1]
			for i in row[2].size():
				row[0].set_surface_override_material(i, row[2][i])
	_shown.erase(index)

static func _copy(from: Material) -> Material:
	var soft := SoftLook.ghost(from, ALPHA)
	if soft != null:
		return soft
	if not from is BaseMaterial3D:
		return from
	if not _copies.has(from):
		var m: BaseMaterial3D = from.duplicate()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS # no layers showing through each other
		m.albedo_color.a = ALPHA
		m.render_priority = 3 # after the danger rings on the ground, or it would cut a hole into them
		_copies[from] = m
	return _copies[from]
