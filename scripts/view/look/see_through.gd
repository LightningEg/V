extends RefCounted
## The building the hero is in or behind is drawn see-through, so the player never loses him. View only.
## GL Compatibility ignores GeometryInstance3D.transparency, so the meshes borrow a transparent copy of
## their (shared) materials; there are only about eight of those in the whole game.
const ALPHA := 0.28
const HERO_TOP := 1.4
## Metres hidden behind one metre of height at the follow camera's 50 degree pitch.
const LEAN := 0.84
## Fields and other low things never hide the hero.
const LOW := 1.3
static var _copies := {} # material -> its transparent copy

var _rows: Array = []    # [ground that hides the hero: Rect2, roots: Array]
var _key: Array = []
var _shown: Array = []   # the roots drawn see-through now
var _kept: Array = []    # [mesh, override, [surface overrides]]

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

## Every frame; it only looks again when the hero moved a quarter metre.
func follow(at: Vector3, map_open: bool) -> void:
	var p := Vector2(at.x, at.z)
	var key := [(p * 4.0).round(), _rows.size(), map_open]
	if key == _key:
		return
	_key = key
	var best: Array = []
	var near := INF
	for row in _rows:
		if not map_open and row[0].has_point(p):
			var d: float = p.distance_to(row[0].get_center())
			if d < near:
				near = d
				best = row[1]
	_show(best)

func _show(roots: Array) -> void:
	if roots == _shown:
		return
	_clear()
	_shown = roots
	for root in roots:
		if not is_instance_valid(root):
			continue
		var meshes: Array = root.find_children("*", "MeshInstance3D", true, false)
		if root is MeshInstance3D:
			meshes.append(root)
		for mesh in meshes:
			_ghost(mesh)

func _ghost(mesh: MeshInstance3D) -> void:
	var own: Array = []
	for i in mesh.get_surface_override_material_count():
		own.append(mesh.get_surface_override_material(i))
	_kept.append([mesh, mesh.material_override, own])
	if mesh.material_override != null:
		mesh.material_override = _copy(mesh.material_override)
	else:
		for i in own.size():
			mesh.set_surface_override_material(i, _copy(mesh.get_active_material(i)))

func _clear() -> void:
	for row in _kept:
		if is_instance_valid(row[0]):
			row[0].material_override = row[1]
			for i in row[2].size():
				row[0].set_surface_override_material(i, row[2][i])
	_kept.clear()
	_shown = []

static func _copy(from: Material) -> Material:
	if not from is BaseMaterial3D:
		return from
	if not _copies.has(from):
		var m: BaseMaterial3D = from.duplicate()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS # no layers showing through each other
		m.albedo_color.a = ALPHA
		_copies[from] = m
	return _copies[from]
