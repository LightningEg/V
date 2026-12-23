extends Node3D
const Valley = preload("res://scripts/core/valley.gd")
## Draws every resource node (Phase 3) with a handful of MultiMeshes: one per model part, so a
## map of ~100 trees, scrap piles and bushes costs about eight draw calls. Live trees, stumps,
## piles, full and picked bushes are separate parts; a hidden instance is scaled to zero.
## Presentation only: reads sim.fields and sim.resource_nodes, never changes them.
const Pal = preload("res://scripts/view/outpost_palette.gd")
const MeshKit = preload("res://scripts/view/look/mesh_kit.gd")
var _parts: Dictionary = {}
const Fx = preload("res://scripts/view/look/fx.gd")
## Node id -> [[part, instance, transform], ...]: what a blow shakes.
var _where: Dictionary = {}
var _shaking: Dictionary = {} # node id -> seconds left
var _falling: Array = []      # {node, time, way}: trees on their way down
var _alive: Dictionary = {}   # wood nodes that stood at the last drawing
const SHAKE := 0.32
const FALL := 0.75
const LIE := 0.5
const MOST_FALLING := 10
## What goes with one swing goes one after another: node id -> seconds until its turn.
const ONE_BY_ONE := 0.07
var _turn: Dictionary = {}
var _popping: Array = [] # {node, time, color, burst}: piles and bushes that jump up and are gone
var _shown_revision := -1
var _shown_fog := -1
var _shown_count := -1

func _ready() -> void:
	name = "ResourceNodes"
	add_to_group("resource_view")
	_part("trunk", _cylinder(0.17, 0.22, 1.2, 6), Color("#765039"))
	_part("crown", _cylinder(0.02, 0.86, 1.7, 7), Color("#48694d"))
	_part("crown_top", _cylinder(0.02, 0.62, 1.15, 7), Color("#6d8d59"))
	_part("stump", _cylinder(0.24, 0.28, 0.32, 6), Color("#9d794e"))
	_part("scrap_plate", _scrap_heap(), Color.WHITE)
	_part("scrap_pipe", _scrap_top(), Color.WHITE)
	_part("bush", _bush(), Color.WHITE)
	_part("berries", _berries(), Color.WHITE)

func _part(id: String, mesh: Mesh, color: Color) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	var holder := MultiMeshInstance3D.new()
	holder.name = "Part_" + id
	holder.multimesh = multi
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Pal.snap(color) if color != Color.WHITE else color
	mat.vertex_color_use_as_albedo = true # drawn heaps carry their colours; trees get a shade each
	mat.roughness = 1.0
	holder.material_override = mat
	add_child(holder)
	_parts[id] = holder

static func _cylinder(top: float, bottom: float, height: float, sides: int) -> Mesh:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 1
	return shape

## A heap of sheet metal, an engine block and a wheel (item 4, 2026-12-22: no more plain plates).
static func _scrap_heap() -> Mesh:
	var k := MeshKit.new()
	k.cylinder(Transform3D(Basis(), Vector3(0, -0.06, 0)), 0.62, 0.42, 0.18, Color("#5b5a52"), 6)
	k.box(Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.BACK, 0.35), Vector3(-0.18, 0.1, 0.05)), Vector3(0.75, 0.06, 0.55), Color("#7d8d93"))
	k.box(Transform3D(Basis(Vector3.UP, -0.6) * Basis(Vector3.RIGHT, 0.4), Vector3(0.2, 0.12, -0.12)), Vector3(0.6, 0.06, 0.5), Color("#a2643f"))
	k.box(Transform3D(Basis(Vector3.UP, 0.8), Vector3(0.22, 0.12, 0.24)), Vector3(0.34, 0.3, 0.28), Color("#5c6a70"))
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.35), Vector3(-0.3, 0.12, 0.34)), 0.21, 0.21, 0.12, Color("#34332f"), 7)
	return k.commit()

## What sticks out of it: a bent pipe, a beam and a cog. (The part is laid on its side by refresh.)
static func _scrap_top() -> Mesh:
	var k := MeshKit.new()
	k.cylinder(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.05, 0.05, 0.0)), 0.07, 0.07, 0.8, Color("#c08457"), 4)
	k.cylinder(Transform3D(Basis(Vector3.BACK, 1.3), Vector3(0.02, -0.2, 0.12)), 0.05, 0.05, 0.6, Color("#8fa0a6"), 4)
	k.box(Transform3D(Basis(Vector3.BACK, -0.6), Vector3(-0.1, 0.12, -0.18)), Vector3(0.1, 0.7, 0.1), Color("#d2a24a"))
	return k.commit()

static func _bush() -> Mesh:
	var k := MeshKit.new()
	for lump in [[Vector3(0, -0.02, 0), 0.42, 0.6], [Vector3(-0.3, -0.12, 0.12), 0.3, 0.4], [Vector3(0.28, -0.1, 0.16), 0.32, 0.44], [Vector3(0.08, -0.1, -0.28), 0.32, 0.42]]:
		var tone := Color("#5a8052").lightened(0.06 * float(lump[1] * 10.0 - 3.0))
		k.cylinder(Transform3D(Basis(), lump[0] - Vector3(0, lump[2] * 0.12, 0)), lump[1] * 0.8, lump[1], lump[2] * 0.5, tone.darkened(0.08), 5)
		k.cylinder(Transform3D(Basis(), lump[0] + Vector3(0, lump[2] * 0.32, 0)), lump[1], lump[1] * 0.4, lump[2] * 0.4, tone, 5)
	return k.commit()

static func _berries() -> Mesh:
	var k := MeshKit.new()
	for i in 8:
		var a := 2.4 * float(i)
		var r := 0.12 + 0.034 * float(i)
		k.block(Vector3(cos(a) * r, -0.02 - 0.75 * r * r, sin(a) * r), Vector3(0.1, 0.1, 0.1), Color("#d4526b") if i % 3 else Color("#e8836f"), a)
	return k.commit()

## In a fight a tree that hides somebody important is drawn see-through: its place in the MultiMesh is emptied and a
## copy of the whole tree stands there meanwhile (one draw call each, a few at the most, kept and used again).
const GHOSTS := 4
const GHOST_ALPHA := 0.26
const GHOST_HOLD := 0.7
## The ground north of a tree that its crown covers at the camera's pitch.
const COVERS := Rect2(-0.8, -2.7, 1.6, 2.8)
var _ghosts: Dictionary = {} # node id -> {node, until}
var _idle_ghosts: Array = []
static var _whole: Mesh

func show_through(points: Array) -> void:
	if points.is_empty() and _ghosts.is_empty():
		return
	var now := float(Time.get_ticks_msec()) / 1000.0
	for id in _alive if not points.is_empty() else {}:
		var foot: Vector3 = _where[id][0][2].origin
		for p in points:
			var x: float = p.x - foot.x
			if absf(x) < 0.8 and COVERS.has_point(Vector2(x, p.z - foot.z)):
				if not _ghosts.has(id) and _ghosts.size() < GHOSTS:
					_ghosts[id] = {"node": _ghost(id), "until": 0.0}
				if _ghosts.has(id):
					_ghosts[id]["until"] = now + GHOST_HOLD
				break
	for id in _ghosts.keys():
		if float(_ghosts[id]["until"]) < now:
			_unghost(id)

func _ghost(id: String) -> MeshInstance3D:
	if _whole == null:
		var k := MeshKit.new()
		k.cylinder(Transform3D(Basis(), Vector3(0, 0.6, 0)), 0.22, 0.17, 1.2, Pal.snap(Color("#765039")), 6)
		k.cylinder(Transform3D(Basis(), Vector3(0, 1.85, 0)), 0.86, 0.02, 1.7, Pal.snap(Color("#48694d")), 7)
		k.cylinder(Transform3D(Basis(), Vector3(0, 2.6, 0)), 0.62, 0.02, 1.15, Pal.snap(Color("#6d8d59")), 7)
		_whole = k.commit()
	var node: MeshInstance3D = _idle_ghosts.pop_back() if not _idle_ghosts.is_empty() else null
	if node == null:
		node = MeshInstance3D.new()
		node.mesh = _whole
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 1.0
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		mat.render_priority = 3 # after the danger rings on the ground, or it would cut a hole into them
		node.material_override = mat
		add_child(node)
	var trunk: Transform3D = _where[id][0][2]
	node.transform = Transform3D(trunk.basis, Vector3(trunk.origin.x, 0, trunk.origin.z))
	(node.material_override as StandardMaterial3D).albedo_color.a = 1.0
	node.show()
	_empty(id)
	return node

## Its trunk and crown are not drawn while the copy stands there.
func _empty(id: String) -> void:
	for row in _where[id]:
		(_parts[row[0]].multimesh as MultiMesh).set_instance_transform(row[1], Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -50, 0)))

func _unghost(id: String) -> void:
	var node: MeshInstance3D = _ghosts[id]["node"]
	node.hide()
	_idle_ghosts.append(node)
	_ghosts.erase(id)
	if _alive.has(id) and _where.has(id):
		for row in _where[id]:
			(_parts[row[0]].multimesh as MultiMesh).set_instance_transform(row[1], row[2])

## Redraw when the node set changed (cheap check; call every frame).
func refresh(sim) -> void:
	if sim == null or sim.fields == null:
		return
	# Phase A: nodes under the fog are not drawn; the fog count changes when a section is revealed.
	var fog_key: int = sim.settlement.revealed.size()
	if sim.fields.revision == _shown_revision and sim.fields.order.size() == _shown_count and fog_key == _shown_fog:
		return
	_shown_revision = sim.fields.revision
	_shown_count = sim.fields.order.size()
	_shown_fog = fog_key
	var stood := _alive
	# What was there at the last drawing and is used up now: a tree falls, a pile or bush bursts.
	for id in _where:
		if sim.fields.nodes.has(id) or _where[id][0].size() < 3:
			continue
		var was: Transform3D = _where[id][0][2]
		var foot := Vector3(was.origin.x, 0, was.origin.z)
		if stood.has(id):
			_fell(foot, was.basis.get_scale().x, was.basis.get_euler().y, float(_turn.get(id, 0.0)))
		else:
			_pop(foot, _where[id], float(_turn.get(id, 0.0)), Color("#8d9a9c") if str(id).begins_with("scrap") else Color("#d4526b"))
	_turn = {}
	_alive = {}
	_where = {}
	var per_part: Dictionary = {}
	for id in _parts:
		per_part[id] = []
	var hidden := Transform3D(Basis().scaled(Vector3.ZERO), Vector3(0, -50, 0))
	for id in sim.fields.order:
		var node: Dictionary = sim.fields.nodes[id]
		var p: Vector3 = node["point"]
		if not sim.settlement.is_revealed(Valley.section_at(p)):
			continue
		var live: bool = int(node["units"]) > 0
		# A stable per-node turn and size so the scattered forest does not look stamped.
		var h := absi(hash(id))
		var turn := Basis(Vector3.UP, float(h % 628) / 100.0)
		var size := (0.85 + float((h / 7) % 30) / 100.0) * (1.0 + 0.3 * float(mini(sim.fields.worth_of(id), 3) - 1))
		var basis := turn.scaled(Vector3(size, size, size))
		match str(node["kind"]):
			"wood":
				if live:
					_alive[id] = true
					_where[id] = [["trunk", per_part["trunk"].size()], ["crown", per_part["crown"].size()], ["crown_top", per_part["crown_top"].size()]]
					per_part["trunk"].append(Transform3D(basis, p + Vector3(0, 0.6 * size, 0)))
					per_part["crown"].append(Transform3D(basis, p + Vector3(0, 1.85 * size, 0)))
					per_part["crown_top"].append(Transform3D(basis, p + Vector3(0, 2.6 * size, 0)))
				else:
					if stood.has(id):
						_fell(p, size, turn.get_euler().y)
					per_part["stump"].append(Transform3D(basis, p + Vector3(0, 0.16, 0)))
			"scrap":
				if live:
					_where[id] = [["scrap_plate", per_part["scrap_plate"].size()], ["scrap_pipe", per_part["scrap_pipe"].size()]]
					per_part["scrap_plate"].append(Transform3D(basis, p + Vector3(0, 0.15, 0)))
					per_part["scrap_pipe"].append(Transform3D(basis * Basis(Vector3.FORWARD, PI / 2.0), p + Vector3(0, 0.42, 0)))
			"food":
				_where[id] = [["bush", per_part["bush"].size()]] + ([["berries", per_part["berries"].size()]] if live else [])
				per_part["bush"].append(Transform3D(basis, p + Vector3(0, 0.31, 0)))
				if live:
					per_part["berries"].append(Transform3D(basis, p + Vector3(0, 0.66 * size, 0)))
	for id in _parts:
		var multi: MultiMesh = _parts[id].multimesh
		var list: Array = per_part[id]
		multi.instance_count = maxi(1, list.size())
		if list.is_empty():
			multi.set_instance_transform(0, hidden)
		for i in range(list.size()):
			multi.set_instance_transform(i, list[i])
			# Every tree a little lighter, darker or warmer than the next.
			var p: Vector3 = list[i].origin
			var h := absi(hash(Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0))))
			var light := 0.86 + float(h % 29) / 100.0
			multi.set_instance_color(i, Color(light * (1.0 + float(h / 31 % 14) / 100.0), light, light * 0.97))

	for id in _where:
		for row in _where[id]:
			var still: Transform3D = per_part[row[0]][row[1]]
			if sim.fields.cut.has(id):
				still = _leaning(id, still)
				(_parts[row[0]].multimesh as MultiMesh).set_instance_transform(row[1], still)
			row.append(still)
	for id in _ghosts.keys():
		if _alive.has(id):
			_empty(id)
		else:
			_unghost(id)

## A blow with an axe, a pick or a hand: the whole thing shakes for a moment.
func hit(id: String, place: int = 0, cut := false) -> void:
	if cut and _where.has(id):
		_bend(id)
	_turn[id] = ONE_BY_ONE * place
	if _where.has(id):
		_shaking[id] = SHAKE

## Cut once: it leans and stays so until the next swing takes it.
const LEANS := 0.16
func _bend(id: String) -> void:
	for row in _where[id]:
		row[2] = _leaning(id, row[2])

static func _leaning(id: String, still: Transform3D) -> Transform3D:
	var foot := Vector3(still.origin.x, 0.0, still.origin.z)
	var way := Vector3.RIGHT.rotated(Vector3.UP, float(absi(hash(id)) % 628) / 100.0)
	return Transform3D(Basis(way, LEANS), foot) * Transform3D(Basis(), -foot) * still

## Where a part stands `left` seconds before the shaking ends; it sways about its foot.
static func shaken(still: Transform3D, left: float) -> Transform3D:
	if left <= 0.0:
		return still
	var foot := Vector3(still.origin.x, 0.0, still.origin.z)
	var bend := sin(left * 42.0) * 0.075 * clampf(left / SHAKE, 0.0, 1.0)
	return Transform3D(Basis(Vector3(0.6, 0.0, 0.8), bend), foot) * Transform3D(Basis(), -foot) * still

## Moves what was hit or is falling (every frame, next to nothing when all is still).
func animate(delta: float) -> void:
	_step_popping(delta)
	for id in _ghosts:
		var mat := _ghosts[id]["node"].material_override as StandardMaterial3D
		if mat.albedo_color.a > GHOST_ALPHA:
			mat.albedo_color.a = maxf(GHOST_ALPHA, mat.albedo_color.a - delta * 5.0)
	for id in _shaking.keys():
		var left: float = _shaking[id] - delta
		_shaking[id] = left
		if left <= 0.0:
			_shaking.erase(id)
		if not _where.has(id) or _ghosts.has(id):
			continue
		for row in _where[id]:
			(_parts[row[0]].multimesh as MultiMesh).set_instance_transform(row[1], shaken(row[2], left))
	for row in _falling.duplicate():
		row["time"] += delta
		var node: Node3D = row["node"]
		var u := clampf(float(row["time"]) / FALL, 0.0, 1.0)
		# Slow at first, then fast, and a small bounce on the ground.
		node.basis = Basis(row["way"], u * u * u * (PI * 0.5 - 0.06) - (0.05 * sin((float(row["time"]) - FALL) * 22.0) * exp(-(float(row["time"]) - FALL) * 9.0) if u >= 1.0 else 0.0))
		if u >= 1.0 and not row["down"]:
			row["down"] = true
			var top: Vector3 = node.position + (row["way"] as Vector3).cross(Vector3.UP) * 1.8
			Fx.puff(self, top + Vector3(0, 0.2, 0), Fx.DUST, 12, 0.08, 1.4, 0.7)
			Fx.puff(self, top + Vector3(0, 0.3, 0), Color("#6d8d59"), 10, 0.07, 1.6, 0.8)
		if float(row["time"]) > FALL + LIE:
			node.position.y -= delta * 1.6
		if float(row["time"]) > FALL + LIE + 0.6:
			_falling.erase(row)
			node.queue_free()

## The last piece of a tree was taken: it tips over and goes into the ground, the stump stays.
func _fell(at: Vector3, size: float, turn: float, wait: float = 0.0) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or _falling.size() >= MOST_FALLING or not camera.is_position_in_frustum(at + Vector3(0, 1, 0)):
		return
	var tree := Node3D.new()
	tree.position = at
	add_child(tree)
	for part in [["trunk", 0.6], ["crown", 1.85], ["crown_top", 2.6]]:
		var piece := MeshInstance3D.new()
		piece.mesh = _parts[part[0]].multimesh.mesh
		piece.material_override = _parts[part[0]].material_override
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.position.y = float(part[1]) * size
		piece.scale = Vector3.ONE * size
		tree.add_child(piece)
	_falling.append({"node": tree, "time": -wait, "way": Vector3(cos(turn), 0, sin(turn)), "down": false})

func _pop(at: Vector3, parts: Array, wait: float, color: Color) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or _popping.size() >= MOST_FALLING or not camera.is_position_in_frustum(at + Vector3(0, 0.5, 0)):
		return
	var node := Node3D.new()
	node.position = at
	add_child(node)
	for row in parts:
		var piece := MeshInstance3D.new()
		piece.mesh = _parts[row[0]].multimesh.mesh
		piece.material_override = _parts[row[0]].material_override
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.transform = Transform3D(Basis(), -at) * (row[2] as Transform3D)
		node.add_child(piece)
	_popping.append({"node": node, "time": -wait, "color": color, "burst": false})

func _step_popping(delta: float) -> void:
	for row in _popping.duplicate():
		row["time"] += delta
		var t: float = row["time"]
		if t < 0.0:
			continue
		var node: Node3D = row["node"]
		if not row["burst"]:
			row["burst"] = true
			Fx.puff(self, node.position + Vector3(0, 0.4, 0), row["color"], 9, 0.1, 1.9, 0.5)
		node.scale = Vector3.ONE * (1.0 + 2.6 * t if t < 0.09 else maxf(0.01, 1.23 * (1.0 - (t - 0.09) / 0.16)))
		node.position.y = 2.4 * t
		if t >= 0.25:
			_popping.erase(row)
			node.queue_free()

## Instances drawn per part (tests and the facts screen).
func counts() -> Dictionary:
	var out := {}
	for id in _parts:
		var multi: MultiMesh = _parts[id].multimesh
		var visible_count := 0
		for i in range(multi.instance_count):
			if multi.get_instance_transform(i).basis.get_scale().x > 0.001:
				visible_count += 1
		out[id] = visible_count
	return out
