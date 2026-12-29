extends RefCounted
## Build mode: the ground where this building fits is green, everything else stays bare. A green cell is one the
## building would stand on. Two looks, both nearest to the ghost first and a little each frame: the quick rules (own
## land, nothing in the way) paint a cell, and where the building would cut off a way (that needs a route map) it is
## taken back.
const Valley = preload("res://scripts/core/valley.gd")
const BUDGET_US := 1500
## The first look, in the frame the ghost comes out.
const OPENING_US := 5000
const FITS := Color(0.45, 0.95, 0.55, 0.34)
## On a wall (or its scaffold) the green lies on top, where it can be seen.
const ON_TOP := 2.5
const NONE := Color(0, 0, 0, 0)
var sim
var kind := ""
var turned := false
## Anchors where it can stand (not yet disproved).
var fits := {}
var finished := true
var _mesh: MultiMesh
var _slot := {} # cell -> instance
var _cover := {} # cell -> how many of the spots above stand on it
var _painted := {}
var _old := {}
var _look: Array = [] # cells not looked at yet, the nearest one last
var _todo: Array = [] # spots to prove, the nearest one last
var _made_of: Array = []

func start(world_sim, mesh: MultiMesh, building: String, rotated: bool, near: Vector2i, again := false) -> void:
	sim = world_sim
	_mesh = mesh
	kind = building
	turned = rotated
	var town = sim.settlement
	_made_of = _state()
	fits.clear()
	var before := _slot.duplicate()
	_slot.clear()
	_cover.clear()
	_todo.clear()
	_look.clear()
	var rows: Array = []
	for section in town.owned:
		for c in Valley.cells_of(section):
			_slot[c] = _slot.size()
			rows.append([-(c - near).length_squared(), c])
	rows.sort()
	for row in rows:
		_look.append(row[1])
	finished = false
	if _mesh.instance_count != _slot.size():
		_mesh.instance_count = _slot.size()
	# The same land looked at again (a tree is gone): the green of before stays until the new look is done.
	if again and before == _slot:
		_old = _painted.duplicate()
	else:
		_old.clear()
		_painted.clear()
		for c in _slot:
			_mesh.set_instance_transform(_slot[c], Transform3D(Basis(), town.cell_center(c) + Vector3(0, ON_TOP if kind in town.ON_WALL and town.occupied.has(c) and town.has_wall(c) else 0.06, 0)))
			_mesh.set_instance_color(_slot[c], NONE)
	_first_look(Time.get_ticks_usec() + OPENING_US)

func _first_look(until: int) -> void:
	while not _look.is_empty() and Time.get_ticks_usec() < until:
		var c: Vector2i = _look.pop_back()
		var seen: Dictionary = sim.settlement._footprint_preview(kind, c, turned)
		if not seen["ok"]:
			continue
		fits[c] = seen["cells"]
		_todo.append(c)
		for under in seen["cells"]:
			_cover[under] = int(_cover.get(under, 0)) + 1
			if _cover[under] == 1:
				_paint(under, true)
	if _look.is_empty():
		_todo.reverse()
		for c in _old:
			if not green(c):
				_paint(c, false)
		_old.clear()

func _paint(cell: Vector2i, on: bool) -> void:
	if _painted.has(cell) == on:
		return
	if on:
		_painted[cell] = true
	else:
		_painted.erase(cell)
	_mesh.set_instance_color(_slot[cell], FITS if on else NONE)

func _state() -> Array:
	return [sim.settlement.revision, sim.settlement.node_cells.size(), sim.settlement.sites.size()]

## Once a frame while the ghost is out.
func advance(near: Vector2i) -> void:
	if sim == null:
		return
	if _state() != _made_of:
		start(sim, _mesh, kind, turned, near, true)
		return
	if finished:
		return
	var until := Time.get_ticks_usec() + BUDGET_US
	if not _look.is_empty():
		_first_look(until)
		return
	while not _todo.is_empty():
		var c: Vector2i = _todo.pop_back()
		if not sim.settlement.preview(kind, c, turned)["ok"]:
			drop(c)
		if Time.get_ticks_usec() >= until:
			return
	finished = true

func drop(anchor: Vector2i) -> void:
	if not fits.has(anchor):
		return
	for under in fits[anchor]:
		_cover[under] -= 1
		if _cover[under] == 0:
			_paint(under, false)
	fits.erase(anchor)

func green(cell: Vector2i) -> bool:
	return int(_cover.get(cell, 0)) > 0

## Where a tap on `cell` puts the ghost: at `wish`, or when it does not fit there on the nearest spot that covers the cell.
func spot_near(cell: Vector2i, wish: Vector2i) -> Vector2i:
	if fits.has(wish) or not _look.is_empty():
		return wish
	var best := wish
	var away := INF
	if green(cell):
		for anchor in fits:
			if fits[anchor].has(cell) and (anchor - wish).length_squared() < away:
				best = anchor
				away = (anchor - wish).length_squared()
	return best
