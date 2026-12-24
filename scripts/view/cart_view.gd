extends Node3D
## The Drop point carts (owner, 2026-12-22), drawn from sim.carts. View only: a low-poly two-wheeled cart per
## Drop point that follows the simulated cart, turns the way it rolls and shows crates while it is loaded.
const Art = preload("res://scripts/view/field_art.gd")
const WOOD := Color("#8b6e49")
const DARK := Color("#4b4540")
const CRATE := Color("#b89a63")
const CLOTH := Color("#e9dcc0")
const CONVOY := "convoy"
var _views: Dictionary = {}
var _tick := -1

## Snap instead of glide after a load or a long frame.
const SNAP := 3.0

## `part`: how far time is between the last two steps of the simulation (0..1).
func refresh(sim, delta: float, part := 1.0) -> void:
	var step: bool = sim.clock.ticks != _tick
	_tick = sim.clock.ticks
	if step:
		for id in _views.keys():
			if not sim.carts.carts.has(id):
				_views[id]["node"].queue_free()
				_views.erase(id)
	for id in sim.carts.carts:
		if not _views.has(id):
			_views[id] = _build(id, sim.carts.carts[id]["position"])
		_move(_views[id], sim.carts.carts[id], delta, part, step)

## One cart that belongs to no Drop point: the convoy (world_cities.gd). `cart`: {position, load}, {} = out of sight.
func follow(cart: Dictionary, tick: int, delta: float, part: float) -> void:
	if cart.is_empty():
		clear()
		return
	var step := tick != _tick
	_tick = tick
	if not _views.has(CONVOY):
		_views[CONVOY] = _build(CONVOY, cart["position"])
		_canvas(_views[CONVOY]["node"])
	_move(_views[CONVOY], cart, delta, part, step)

## Longer than a Drop point's cart, with a cloth over it: known from far away.
func _canvas(node: Node3D) -> void:
	node.scale = Vector3.ONE * 1.35
	for z in [-0.4, 0.0, 0.4]:
		for side in [-1.0, 1.0]:
			Art.box(node, "Hoop", Vector3(0.04, 0.5, 0.04), Vector3(side * 0.31, 0.86, z), DARK)
	Art.box(node, "Cloth", Vector3(0.74, 0.06, 1.0), Vector3(0, 1.13, 0), CLOTH)
	for side in [-1.0, 1.0]:
		Art.box(node, "Hem", Vector3(0.05, 0.16, 1.0), Vector3(side * 0.36, 1.04, 0), CLOTH)

func clear() -> void:
	for id in _views:
		_views[id]["node"].queue_free()
	_views.clear()

func _build(id: String, at: Vector3) -> Dictionary:
	var node := Node3D.new()
	node.name = "Cart_" + id
	node.position = at
	add_child(node)
	Art.box(node, "Bed", Vector3(0.62, 0.08, 0.95), Vector3(0, 0.42, 0), WOOD)
	for side in [-1.0, 1.0]:
		Art.box(node, "Side", Vector3(0.05, 0.2, 0.95), Vector3(side * 0.31, 0.54, 0), WOOD)
		Art.box(node, "Handle", Vector3(0.05, 0.05, 0.6), Vector3(side * 0.24, 0.46, 0.72), DARK)
		var wheel := Art.taper(node, "Wheel", 0.3, 0.3, 0.08, Vector3(side * 0.39, 0.3, -0.05), DARK, 10)
		wheel.rotation.z = PI / 2.0
	var load := Node3D.new()
	load.name = "Load"
	node.add_child(load)
	Art.box(load, "CrateA", Vector3(0.42, 0.34, 0.4), Vector3(0, 0.63, -0.22), CRATE)
	Art.box(load, "CrateB", Vector3(0.34, 0.28, 0.34), Vector3(0.05, 0.6, 0.22), Color("#c9a45c"))
	return {"node": node, "load": load, "from": at, "to": at}

## Rolls evenly from where it was at the last step to where it is now.
func _move(view: Dictionary, cart: Dictionary, delta: float, part: float, step: bool) -> void:
	var node: Node3D = view["node"]
	var target := Vector3(cart["position"].x, 0.0, cart["position"].z)
	if step or target != view["to"]:
		view["from"] = view["to"] if view["to"].distance_to(target) < SNAP else target
		view["to"] = target
		view["load"].visible = not cart["load"].is_empty()
	var way: Vector3 = view["to"] - view["from"]
	if way == Vector3.ZERO:
		if node.position != target:
			node.position = target
		return
	node.position = (view["from"] as Vector3).lerp(target, part)
	node.rotation.y = lerp_angle(node.rotation.y, atan2(way.x, way.z), 1.0 - exp(-8.0 * delta))
