extends Node3D
## M4-06: a read-only dotted line along a Trader's real path with a moving dot for the Trader. The points come
## from the same worker_path the Trader walks, so the line bends around known nests. Shown while the Trade sheet is
## open (every route) or a Trader is selected (that Trader's route), in the normal and the overview camera.
const DOT_SPACING := 1.2
const LIFT := 0.15
var _dots: MultiMeshInstance3D
var _movers: Dictionary = {}
var _key := ""
## Dot centres currently drawn (tests read this).
var dot_positions: Array[Vector3] = []
var line_points: Array = []

func _ready() -> void:
	name = "RouteLine"
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	mesh.radial_segments = 8
	mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#f0d878")
	mesh.material = material
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	_dots = MultiMeshInstance3D.new()
	_dots.multimesh = multi
	add_child(_dots)
	visible = false

## Waypoints of a route in walking order: home storage, each village's post, home.
static func waypoints(sim, route: Dictionary) -> Array[Vector3]:
	var holders: Array = sim.inventory.holder_ids()
	var home: Vector3 = sim.inventory.holder_position(holders[0]) if not holders.is_empty() else sim.settlement.HQ
	var out: Array[Vector3] = [home]
	for st in route["stops"]:
		if str(st["village"]) != "":
			out.append(sim.neighbors.post(str(st["village"])))
	out.append(home)
	return out

## The walked path through the waypoints (what the Trader's legs use), lifted off the ground a little.
static func path_points(sim, route: Dictionary) -> Array[Vector3]:
	var wps := waypoints(sim, route)
	var out: Array[Vector3] = [wps[0]]
	for i in range(wps.size() - 1):
		for p in sim.settlement.worker_path(wps[i], wps[i + 1]):
			out.append(p)
	return out

## Evenly spaced points along a polyline.
static func dots_along(points: Array, spacing: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if points.is_empty():
		return out
	out.append(points[0])
	var carry := 0.0
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var length := a.distance_to(b)
		var at := spacing - carry
		while at <= length:
			out.append(a.lerp(b, at / length))
			at += spacing
		carry = length - (at - spacing)
	return out

## Which routes to draw: all while the Trade sheet is open, else the selected Trader's.
static func routes_to_show(sim, sheet_open: bool, selected_worker: int) -> Array:
	if sheet_open:
		return sim.neighbors.routes.duplicate()
	if selected_worker >= 0:
		var r: Dictionary = sim.neighbors.route_of(selected_worker)
		if not r.is_empty():
			return [r]
	return []

func update_view(sim, sheet_open: bool, selected_worker: int, overview: bool) -> void:
	var shown := routes_to_show(sim, sheet_open, selected_worker)
	if shown.is_empty():
		visible = false
		_key = ""
		return
	var key := "%s|%d|%d|%s" % [str(shown), sim.settlement.revision, sim.nests.cleared_count(), overview]
	if key != _key:
		_key = key
		_rebuild(sim, shown, overview)
	visible = true
	# Moving dots: one per route that has a Trader.
	for r in shown:
		var mover: MeshInstance3D = _movers.get(int(r["id"]))
		if mover == null:
			continue
		var tid := int(r["trader_id"])
		mover.visible = tid >= 0 and tid < sim.workers.size()
		if mover.visible:
			var pos: Vector3 = sim.workers[tid].position
			mover.position = Vector3(pos.x, LIFT + 0.4, pos.z)

func _rebuild(sim, shown: Array, overview: bool) -> void:
	for m in _movers.values():
		m.queue_free()
	_movers.clear()
	dot_positions.clear()
	line_points.clear()
	var scale_up := 2.2 if overview else 1.0
	for r in shown:
		var points := path_points(sim, r)
		line_points.append(points)
		for p in dots_along(points, DOT_SPACING * scale_up):
			dot_positions.append(Vector3(p.x, LIFT, p.z))
		var mover := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.32 * scale_up
		mesh.height = 0.64 * scale_up
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color("#ffffff")
		mesh.material = material
		mover.mesh = mesh
		add_child(mover)
		_movers[int(r["id"])] = mover
	var multi := _dots.multimesh
	multi.instance_count = 0
	multi.instance_count = dot_positions.size()
	for i in range(dot_positions.size()):
		multi.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * scale_up), dot_positions[i]))
