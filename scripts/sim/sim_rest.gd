extends RefCounted
## Where people stand when there is nothing for them to do: scattered beside the HQ, a few at the houses and the
## stores, never on a doorstep or on the HQ pad, where the hero comes and goes. Each person has a place of their own
## that follows from their number and the buildings (nothing is saved). It is worked out again only when the town
## changes, and stays the same unless something stands there now.
const Settlement = preload("res://scripts/systems/settlement.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const GOLDEN := 2.399963 # each next one a golden turn further: never a row
const PAD_FREE := 2.7
const DOOR_FREE := 1.3
const APART := 1.15
const FAR := 16.0
const TRIES := 30
var _key: Array = []
var _placed := 0
var _doors: Array = []
var _homes: Array = []
var _stores: Array = []
var _near := {} # squares people get to from HQ without a long way round
var _near_of := [] # the ways these squares were found on
var _made_of := [] # all that decides who waits where
## The doors and the places given away, by squares as wide as people keep from them: only the squares round a spot
## are looked at, not every door in town.
var _doors_in := {}
var _taken_in := {}

func refresh(sim) -> void:
	var town = sim.settlement
	var key := [town.get_instance_id(), town.revision]
	if key == _key and sim.workers.size() == _placed:
		return
	if key != _key or sim.workers.size() < _placed:
		_key = key
		step_aside(sim)
		_look(sim)
		# A better level, a wall far off: where people may stand is as it was, and so is everybody's place.
		var made_of := [_near_of, _doors, _homes, _stores, town.owned.size(), sim.fields.revision]
		if made_of != _made_of or sim.workers.size() < _placed:
			_made_of = made_of
			_placed = 0
	# Somebody new changes nothing for the others.
	_taken_in = {}
	for w in sim.workers.slice(0, _placed):
		_put(_taken_in, w.home, APART)
	for i in range(_placed, sim.workers.size()):
		var place := _place_for(town, int(sim.workers[i].recruit_id))
		if place.is_finite():
			sim.workers[i].home = place
		elif not town.gets_home(sim.workers[i].home):
			sim.workers[i].home = town.open_point_near(sim.workers[i].home)
		_put(_taken_in, sim.workers[i].home, APART)
	_placed = sim.workers.size()

static func _put(squares: Dictionary, p: Vector3, wide: float) -> void:
	var square := Vector2i(floori(p.x / wide), floori(p.z / wide))
	if not squares.has(square):
		squares[square] = []
	squares[square].append(p)

static func _too_near(squares: Dictionary, p: Vector3, wide: float) -> bool:
	var square := Vector2i(floori(p.x / wide), floori(p.z / wide))
	for x in range(square.x - 1, square.x + 2):
		for y in range(square.y - 1, square.y + 2):
			for o: Vector3 in squares.get(Vector2i(x, y), []):
				if Rules.planar_delta(p, o).length() < wide:
					return true
	return false

func _look(sim) -> void:
	var ways := [sim.settlement.get_instance_id(), sim.settlement.walk_revision]
	if ways != _near_of:
		_near_of = ways
		_walk(sim.settlement, int(FAR) + 8)
	_doors = [Settlement.HQ]
	_homes = []
	_stores = []
	for b in sim.settlement.buildings + sim.settlement.sites:
		var door := Vector3(b["access"].x, 0.0, b["access"].z)
		_doors.append(door)
		if b.has("id") or Rules.planar_delta(door, Settlement.HQ).length() > FAR:
			continue # still a site, or too far to wait at
		if sim.housing.is_house(b):
			_homes.append(door)
		elif Settlement.STORE_KINDS.has(b["kind"]):
			_stores.append(door)
	_doors_in = {}
	for door in _doors:
		_put(_doors_in, door, DOOR_FREE)

## Nothing in their hands and nothing to do.
static func resting(w) -> bool:
	return w.health_status == "healthy" and w.cargo == 0 and w.job.is_empty() and not w.sheltered and w.state in ["idle", "waiting", "going_home", "target met"]

## At work or asleep at a door. When something is built there the door moves, and they with it.
static func at_door(w) -> bool:
	return w.health_status == "healthy" and w.state in ["operating", "building", "sleeping"]

## Something was just planned or built where people stood waiting: they take the step beside it at once, so nobody
## stands in a wall and no save is ever made of that.
static func step_aside(sim) -> void:
	for w in sim.workers:
		if (resting(w) or at_door(w)) and not sim.settlement.gets_home(w.position):
			w.position = sim.settlement.open_point_near(w.position)
			if w.state == "going_home":
				w.route.clear()
				w.state = "waiting"

## Three in five near the HQ, one at a house, one at a store. Small numbers first, so a new building moves few.
func _place_for(town, id: int) -> Vector3:
	var group: Array = _homes if id % 5 == 3 else (_stores if id % 5 == 1 else [])
	for attempt in TRIES:
		var centre: Vector3 = Layout.HQ_PAD
		var n := id + attempt * 7
		var far := PAD_FREE + 0.35 + fmod(float(n) * 0.618, 1.0) * 2.4 + 0.05 * float(id) + 0.12 * float(attempt)
		if not group.is_empty() and attempt < 7:
			centre = group[mini(id / 5, group.size() - 1)]
			far = DOOR_FREE + 0.3 + fmod(float(n) * 0.618, 1.0) * 1.2
		var turn := float(n) * GOLDEN + 0.6
		var spot := Vector3(centre.x + cos(turn) * far, 0.0, centre.z + sin(turn) * far)
		if _good(town, spot):
			return spot
	return Vector3.INF

func _good(town, spot: Vector3) -> bool:
	# First what is quick to say: most places in a full town stand in a wall.
	var square: Vector2i = town.nav_id(spot)
	if not _near.has(square):
		return false
	if Rules.planar_delta(spot, Layout.HQ_PAD).length() < PAD_FREE or not town.owned.has(town.section_of(town.cell_at(spot))) or town.node_cells.has(town.cell_at(spot)):
		return false
	if _too_near(_taken_in, spot, APART) or _too_near(_doors_in, spot, DOOR_FREE):
		return false
	return town.segment_clear(town.nav_point(square), spot, town.worker_nav)

## Every square within so many steps of HQ. One look for the whole town: a search of its own for every place anybody
## could stand on took a tenth of a second in a big town, each time something was built or fell.
func _walk(town, most: int) -> void:
	_near = {}
	var g: AStarGrid2D = town.worker_nav
	var line: Array[Vector2i] = [town.nav_id(town.HQ)]
	_near[line[0]] = true
	for i in most:
		var next: Array[Vector2i] = []
		for at in line:
			for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var to: Vector2i = at + way
				if not _near.has(to) and g.region.has_point(to) and not g.is_point_solid(to):
					_near[to] = true
					next.append(to)
		line = next
