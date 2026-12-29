extends Node3D
const Valley = preload("res://scripts/core/valley.gd")
## Draws every resource node with a MultiMesh for each shape on each land: trees, stumps, heaps, full and picked bushes.
## A hidden instance is scaled to zero.
## Presentation only: reads sim.fields and sim.resource_nodes, never changes them.
const Baked = preload("res://scripts/view/baked.gd")
const MeshKit = preload("res://scripts/view/look/mesh_kit.gd")
const Round = preload("res://scripts/view/look/round_kit.gd")
const SoftLook = preload("res://scripts/view/look/soft_look.gd")
const Things = preload("res://scripts/view/look/soft_things.gd")
const PLANTS := "res://assets/models/plants/%s.glb"
const TREES := ["fir_a", "fir_b", "broad_a", "broad_b"]
var _parts: Dictionary = {}
const Fx = preload("res://scripts/view/look/fx.gd")
## Node id -> [[part, instance, transform], ...]: what a blow shakes.
var _where: Dictionary = {}
var _shaking: Dictionary = {} # node id -> seconds left
var _falling: Array = []      # {node, time, way}: trees on their way down
var _alive: Dictionary = {}   # wood nodes that stood at the last drawing -> which tree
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
	for tree in TREES:
		_shapes[tree] = SoftLook.model(PLANTS % tree)
	_shapes["bush"] = SoftLook.model(PLANTS % "bush")
	_shapes["berries"] = SoftLook.model(PLANTS % "bush_berries")
	_shapes["stump"] = Baked.mesh("stump", _stump)
	_shapes["scrap"] = Baked.mesh("scrap_pile", _scrap)

static func _stump() -> Mesh:
	var k := MeshKit.new()
	Round.trunk(k, Vector3(0, -0.1, 0), Vector3(0, 0.24, 0), 0.24, Round.paint("#84644c"), Round.paint("#e8c48b"), 10)
	return k.commit()

static func _scrap() -> Mesh:
	var k := MeshKit.new()
	Things.scrap(k)
	return SoftLook.shaded(k.commit())

## Every land has its own batch of each shape: what is not in the picture is not drawn. Called "<shape>@<x>,<y>".
var _shapes: Dictionary = {}
func _part(id: String) -> void:
	if _parts.has(id):
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = _shapes[shape_of(id)]
	var at := id.get_slice("@", 1).split(",")
	var land := Valley.section_rect(Vector2i(int(at[0]), int(at[1]))).grow(2.5)
	multi.custom_aabb = AABB(Vector3(land.position.x, -0.5, land.position.y), Vector3(land.size.x, 6.0, land.size.y))
	var holder := MultiMeshInstance3D.new()
	holder.name = "Part_" + id.replace("@", "_").replace(",", "_")
	holder.multimesh = multi
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.material_override = SoftLook.material()
	load("res://scripts/view/building_model.gd").of_land(holder)
	add_child(holder)
	_parts[id] = holder

static func shape_of(id: String) -> String:
	return id.get_slice("@", 0)

## In a fight a tree that hides somebody important is drawn see-through: its place in the MultiMesh is emptied and a
## copy of the whole tree stands there meanwhile (one draw call each, a few at the most, kept and used again).
const GHOSTS := 4
const GHOST_ALPHA := 0.26
const GHOST_HOLD := 0.7
## The ground north of a tree that its crown covers at the camera's pitch.
const COVERS := Rect2(-0.8, -2.7, 1.6, 2.8)
var _ghosts: Dictionary = {} # node id -> {node, until}
var _idle_ghosts: Array = []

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
	var node: MeshInstance3D = _idle_ghosts.pop_back() if not _idle_ghosts.is_empty() else null
	if node == null:
		node = MeshInstance3D.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := SoftLook.made(0.1, true)
		mat.render_priority = 3 # after the danger rings on the ground, or it would cut a hole into them
		node.material_override = mat
		add_child(node)
	node.mesh = _parts[_where[id][0][0]].multimesh.mesh
	node.transform = _where[id][0][2]
	node.material_override.set_shader_parameter("alpha", 1.0)
	node.show()
	_empty(id)
	return node

## It is not drawn while the copy stands there.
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

## Redraw when the node set changed (cheap check; call every frame). Usually one tree is gone or one has grown: only
## that one is taken away or put in. A start, a load or new land draws all of them.
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -50, 0))
const SPARE := 6
## Another town, or a load: nothing of what stood here falls, bursts or shakes on there.
func forget() -> void:
	for id in _ghosts.keys():
		_unghost(id)
	for row in _falling + _popping:
		row["node"].queue_free()
	_falling = []
	_popping = []
	_shaking = {}
	_turn = {}
	_drawn = {}
	_where = {}
	_alive = {}
	_shown_revision = -1

var _drawn: Dictionary = {} # node id -> [place, has something, is cut, instances]; [] in the fog
var _free: Dictionary = {}  # part -> its instances nobody uses
func refresh(sim) -> void:
	if sim == null or sim.fields == null:
		return
	# Phase A: nodes under the fog are not drawn; the fog count changes when a section is revealed.
	var fog_key: int = sim.settlement.revealed.size()
	if sim.fields.revision == _shown_revision and sim.fields.order.size() == _shown_count and fog_key == _shown_fog:
		return
	_shown_revision = sim.fields.revision
	_shown_count = sim.fields.order.size()
	# What was there at the last drawing and is used up now: a tree falls, a pile or bush bursts.
	for id in _drawn.keys():
		if sim.fields.nodes.has(id):
			continue
		if _where.has(id):
			var was: Transform3D = _where[id][0][2]
			var foot := Vector3(was.origin.x, 0, was.origin.z)
			if _alive.has(id):
				_fell(_where[id][0][0], foot, was.basis.get_scale().x, was.basis.get_euler().y, float(_turn.get(id, 0.0)))
			else:
				_pop(foot, _where[id], float(_turn.get(id, 0.0)), Color("#8d9a9c") if str(id).begins_with("scrap") else Color("#d4526b"))
		_take_away(id)
	_turn = {}
	var everything := fog_key != _shown_fog or _drawn.is_empty()
	_shown_fog = fog_key
	if not everything:
		everything = not _put_changed(sim)
	if everything:
		_draw_all(sim)
	for id in _ghosts.keys():
		if _alive.has(id):
			_empty(id)
		else:
			_unghost(id)

func _take_away(id: String) -> void:
	for row in _drawn[id][3] if not _drawn[id].is_empty() else []:
		(_parts[row[0]].multimesh as MultiMesh).set_instance_transform(row[1], GONE)
		_free[row[0]].append(row[1])
	_drawn.erase(id)
	_where.erase(id)
	_alive.erase(id)

## False when there is no more room for it.
func _put_changed(sim) -> bool:
	for id in sim.fields.order:
		var node: Dictionary = sim.fields.nodes[id]
		if _drawn.has(id):
			var seen: Array = _drawn[id]
			if seen.is_empty() or (seen[0] == node["point"] and seen[1] == (int(node["units"]) > 0) and seen[2] == sim.fields.cut.has(id)):
				continue
			if _alive.has(id) and int(node["units"]) <= 0:
				var was: Transform3D = _where[id][0][2]
				_fell(_where[id][0][0], node["point"], was.basis.get_scale().x, was.basis.get_euler().y)
			_take_away(id)
		if not sim.settlement.is_revealed(Valley.section_at(node["point"])):
			_drawn[id] = []
			continue
		var rows := _rows_of(sim, id)
		for row in rows:
			if _free.get(row[0], []).is_empty():
				return false
			row[1] = _free[row[0]].pop_back()
			_put(row)
		_keep(sim, id, rows)
	return true

func _draw_all(sim) -> void:
	var stood := _alive
	_alive = {}
	_where = {}
	_drawn = {}
	var per_part: Dictionary = {}
	for part in _parts:
		per_part[part] = []
	for id in sim.fields.order:
		var node: Dictionary = sim.fields.nodes[id]
		if not sim.settlement.is_revealed(Valley.section_at(node["point"])):
			_drawn[id] = []
			continue
		var rows := _rows_of(sim, id)
		if stood.has(id) and int(node["units"]) <= 0:
			_fell(stood[id], node["point"], rows[0][2].basis.get_scale().x, rows[0][2].basis.get_euler().y)
		for row in rows:
			_part(row[0])
			if not per_part.has(row[0]):
				per_part[row[0]] = []
			row[1] = per_part[row[0]].size()
			per_part[row[0]].append(row)
		_keep(sim, id, rows)
	for part in _parts:
		var multi: MultiMesh = _parts[part].multimesh
		var used: int = per_part[part].size()
		multi.instance_count = used + SPARE
		multi.visible_instance_count = used
		for row in per_part[part]:
			_put(row)
		_free[part] = []
		for i in SPARE:
			multi.set_instance_transform(used + SPARE - 1 - i, GONE)
			_free[part].append(used + SPARE - 1 - i)

## [part, instance, transform] of everything one node is drawn with.
func _rows_of(sim, id: String) -> Array:
	var node: Dictionary = sim.fields.nodes[id]
	var p: Vector3 = node["point"]
	var live: bool = int(node["units"]) > 0
	# A stable per-node turn and size so the scattered forest does not look stamped.
	var h := absi(hash(id))
	var turn := Basis(Vector3.UP, float(h % 628) / 100.0)
	var size := (0.85 + float((h / 7) % 30) / 100.0) * (1.0 + 0.3 * float(mini(sim.fields.worth_of(id), 3) - 1))
	var basis := turn.scaled(Vector3(size, size, size))
	var rows: Array = []
	match str(node["kind"]):
		"wood":
			if live:
				# Firs in the woods, round trees on open land, a few of the others among them.
				var firs: bool = sim.settlement.land.type_of(Valley.section_at(p)) == "forest"
				rows = [[TREES[(0 if firs == (h / 13 % 5 > 0) else 2) + h / 71 % 2], -1, Transform3D(basis, p)]]
			else:
				rows = [["stump", -1, Transform3D(basis, p)]]
		"scrap":
			if live:
				rows = [["scrap", -1, Transform3D(basis, p)]]
		"food":
			rows = [["berries" if live else "bush", -1, Transform3D(basis, p)]]
	var land := Valley.section_at(p)
	for row in rows:
		row[0] = "%s@%d,%d" % [row[0], land.x, land.y]
	if sim.fields.cut.has(id) and (live or str(node["kind"]) == "food"):
		for row in rows:
			row[2] = _leaning(id, row[2])
	return rows

func _put(row: Array) -> void:
	var multi: MultiMesh = _parts[row[0]].multimesh
	var at: Transform3D = row[2]
	if row[1] >= multi.visible_instance_count:
		multi.visible_instance_count = row[1] + 1
	multi.set_instance_transform(row[1], at)
	# Every tree a little lighter, darker or warmer than the next.
	var h := absi(hash(Vector2i(roundi(at.origin.x * 10.0), roundi(at.origin.z * 10.0))))
	var light := 0.86 + float(h % 29) / 100.0
	multi.set_instance_color(row[1], Color(light * (1.0 + float(h / 31 % 14) / 100.0), light, light * 0.97))

func _keep(sim, id: String, rows: Array) -> void:
	var node: Dictionary = sim.fields.nodes[id]
	var live: bool = int(node["units"]) > 0
	_drawn[id] = [node["point"], live, sim.fields.cut.has(id), rows]
	if rows.is_empty() or shape_of(rows[0][0]) == "stump":
		return
	_where[id] = rows
	if live and str(node["kind"]) == "wood":
		_alive[id] = rows[0][0]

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
	_drawn[id][2] = true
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
		var mat := _ghosts[id]["node"].material_override as ShaderMaterial
		var clear := float(mat.get_shader_parameter("alpha"))
		if clear > GHOST_ALPHA:
			mat.set_shader_parameter("alpha", maxf(GHOST_ALPHA, clear - delta * 5.0))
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
			Fx.puff(self, top + Vector3(0, 0.3, 0), Color("#7fa84a"), 10, 0.07, 1.6, 0.8)
		if float(row["time"]) > FALL + LIE:
			node.position.y -= delta * 1.6
		if float(row["time"]) > FALL + LIE + 0.6:
			_falling.erase(row)
			node.queue_free()

## The last piece of a tree was taken: it tips over and goes into the ground, the stump stays.
func _fell(tree_kind: String, at: Vector3, size: float, turn: float, wait: float = 0.0) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null or _falling.size() >= MOST_FALLING or not camera.is_position_in_frustum(at + Vector3(0, 1, 0)):
		return
	var tree := Node3D.new()
	tree.position = at
	add_child(tree)
	var piece := MeshInstance3D.new()
	piece.mesh = _parts[tree_kind].multimesh.mesh
	piece.material_override = SoftLook.material()
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.basis = Basis(Vector3.UP, turn).scaled(Vector3.ONE * size)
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
	for shape in _shapes:
		out[shape] = 0
	for id in _parts:
		var multi: MultiMesh = _parts[id].multimesh
		var visible_count := 0
		for i in range(multi.instance_count):
			if multi.get_instance_transform(i).basis.get_scale().x > 0.001:
				visible_count += 1
		out[shape_of(id)] += visible_count
	return out
