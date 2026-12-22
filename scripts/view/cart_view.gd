extends Node3D
## The Drop point carts (owner, 2026-12-22), drawn from sim.carts. View only: a low-poly two-wheeled cart per
## Drop point that follows the simulated cart, turns the way it rolls and shows crates while it is loaded.
const Art = preload("res://scripts/view/field_art.gd")
const WOOD := Color("#8b6e49")
const DARK := Color("#4b4540")
const CRATE := Color("#b89a63")
var _views: Dictionary = {}

## Snap instead of glide after a load or a long frame.
const SNAP := 3.0

func refresh(sim, delta: float) -> void:
	for id in _views.keys():
		if not sim.carts.carts.has(id):
			_views[id]["node"].queue_free()
			_views.erase(id)
	for id in sim.carts.carts:
		if not _views.has(id):
			_views[id] = _build(id, sim.carts.carts[id]["position"])
		_move(_views[id], sim.carts.carts[id], delta)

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
	return {"node": node, "load": load}

func _move(view: Dictionary, cart: Dictionary, delta: float) -> void:
	var node: Node3D = view["node"]
	var target := Vector3(cart["position"].x, 0.0, cart["position"].z)
	var gap := target - node.position
	if gap.length() > SNAP:
		node.position = target
	else:
		node.position += gap * (1.0 - exp(-12.0 * delta))
	if gap.length() > 0.05:
		node.rotation.y = lerp_angle(node.rotation.y, atan2(gap.x, gap.z), 1.0 - exp(-8.0 * delta))
	view["load"].visible = not cart["load"].is_empty()
