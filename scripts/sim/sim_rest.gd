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

func refresh(sim) -> void:
	var town = sim.settlement
	var key := [town.get_instance_id(), town.revision]
	if key == _key and sim.workers.size() == _placed:
		return
	if key != _key or sim.workers.size() < _placed:
		_key = key
		_placed = 0
		step_aside(sim)
		_look(sim)
	# Somebody new changes nothing for the others.
	for i in range(_placed, sim.workers.size()):
		var place := _place_for(town, int(sim.workers[i].recruit_id), sim.workers.slice(0, i).map(func(w): return w.home))
		if place.is_finite():
			sim.workers[i].home = place
		elif not town.gets_home(sim.workers[i].home):
			sim.workers[i].home = town.open_point_near(sim.workers[i].home)
	_placed = sim.workers.size()

func _look(sim) -> void:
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

## Nothing in their hands and nothing to do.
static func resting(w) -> bool:
	return w.health_status == "healthy" and w.cargo == 0 and w.job.is_empty() and not w.sheltered and w.state in ["idle", "waiting", "going_home", "target met"]

## Something was just planned or built where people stood waiting: they take the step beside it at once, so nobody
## stands in a wall and no save is ever made of that.
static func step_aside(sim) -> void:
	for w in sim.workers:
		if resting(w) and not sim.settlement.gets_home(w.position):
			w.position = sim.settlement.open_point_near(w.position)
			if w.state == "going_home":
				w.route.clear()
				w.state = "waiting"

## Three in five near the HQ, one at a house, one at a store. Small numbers first, so a new building moves few.
func _place_for(town, id: int, taken: Array) -> Vector3:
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
		if _good(town, spot, taken):
			return spot
	return Vector3.INF

func _good(town, spot: Vector3, taken: Array) -> bool:
	if Rules.planar_delta(spot, Layout.HQ_PAD).length() < PAD_FREE or not town.owned.has(town.section_of(town.cell_at(spot))) or town.node_cells.has(town.cell_at(spot)):
		return false
	if _doors.any(func(d): return Rules.planar_delta(spot, d).length() < DOOR_FREE) or taken.any(func(o): return Rules.planar_delta(spot, o).length() < APART):
		return false
	var way: Array[Vector3] = town.worker_path(town.HQ, spot)
	return not way.is_empty() and town.route_length(town.HQ, way) <= FAR + 8.0
