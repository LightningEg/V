extends Node3D
## ART SAMPLE: one small corner of a town, set up twice with everything on the same spots: as the game draws it today,
## and in the rounded look. Used by make_picture.gd. The game does not load this.
const LookPass := preload("res://scripts/view/look/look_pass.gd")
const Props := preload("res://scripts/view/look/world_props.gd")
const Scatter := preload("res://scripts/view/look/scatter.gd")
const Runs := preload("res://scripts/view/look/wall_runs.gd")
const Fields := preload("res://scripts/view/resource_field_view.gd")
const Building := preload("res://scripts/view/building_model.gd")
const Made := preload("res://scripts/view/look/made_buildings.gd")
const Actor := preload("res://scripts/view/actor_model.gd")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Soft := preload("res://tools/art_sample/soft_look.gd")
const Things := preload("res://tools/art_sample/soft_buildings.gd")
const MODELS := "res://assets/models/sample/"
const HEIGHT := 1.35 # of a person, as in the game

const HOUSE := Vector3(-3.5, 0, -2.3)
const SAWMILL := Vector3(3.5, 0, -2.3)
const YARD := Vector3(-3.5, 0, 3.6)
const WALL_Z := -7.0
## [kind, place, size, turn]
const PLANTS := [["fir_a", Vector3(2.7, 0, -13.4), 1.0, 0.4], ["fir_b", Vector3(-3.9, 0, 7.3), 0.85, 2.0], ["broad_a", Vector3(4.9, 0, 3.9), 0.95, 1.0], ["fir_a", Vector3(-4.9, 0, -9.6), 1.05, 3.0],
	["broad_b", Vector3(-2.7, 0, -10.9), 1.0, 0.3], ["fir_b", Vector3(4.6, 0, -9.4), 1.1, 1.0], ["broad_a", Vector3(6.4, 0, -11.6), 1.05, 2.2], ["broad_b", Vector3(-6.6, 0, -12.6), 1.0, 4.0]]
const BUSHES := [["bush_berries", Vector3(2.35, 0, 4.7), 1.0, 0.0], ["bush", Vector3(-1.6, 0, -9.1), 1.0, 1.0], ["bush", Vector3(5.6, 0, 1.6), 0.9, 2.0], ["bush_berries", Vector3(-1.9, 0, 7.7), 1.0, 2.6]]
const STONES := [["stone_a", Vector3(3.5, 0, -10.6), 1.0, 0.3], ["stone_b", Vector3(-3.3, 0, -9.0), 1.0, 1.0], ["stone_a", Vector3(2.0, 0, 8.3), 0.9, 0.2], ["stone_b", Vector3(5.4, 0, 6.0), 1.0, 0.0]]
const SCRAP := Vector3(2.9, 0, 6.6)
## [model, place, turn, what it does]
const PEOPLE := [["hero_scavenger", Vector3(0.15, 0, 2.4), 0.35, "idle", "machete"], ["survivor_a", Vector3(1.05, 0, -4.3), 2.6, "carry_walk", "logs"],
	["survivor_b", Vector3(2.2, 0, 0.35), 2.9, "gather_chop", ""], ["trader", Vector3(-1.05, 0, 0.35), -0.5, "idle", ""], ["shambler", Vector3(2.35, 0, -9.5), -0.45, "walk_shamble", ""]]
const WAYS := [[Vector2(0, -13), Vector2(0, 9)], [Vector2(0, 1), Vector2(-4, 1)], [Vector2(0, 1), Vector2(4, 1)]]

var _environment := Environment.new() # LookPass reads it by this name
var sun := DirectionalLight3D.new()
var camera := Camera3D.new()
var new_look := false
var actors: Array = []

func setup(rounded: bool) -> void:
	new_look = rounded
	var holder := WorldEnvironment.new()
	holder.environment = _environment
	_environment.background_mode = Environment.BG_COLOR
	add_child(holder)
	sun.name = "Sun"
	sun.shadow_enabled = true
	# As the game's "balanced" setting (display_profile.gd).
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 26.0
	add_child(sun)
	var ground := Node3D.new()
	ground.name = "Ground"
	add_child(ground)
	var plane := _mesh(ground, _plane(96.0), null)
	Actor.crowd_shadows = false
	if new_look:
		_new(plane)
	else:
		_today()
	camera.fov = 38.0
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	add_child(camera)

## The camera of the game: pitch 48 degrees, 17.5 m away.
func aim(at: Vector3, distance: float = 17.5) -> void:
	camera.position = at + Vector3(0, sin(deg_to_rad(48.0)), cos(deg_to_rad(48.0))) * distance
	camera.look_at_from_position(camera.position, at, Vector3.UP)
	camera.current = true

static func _plane(size: float) -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = Vector2(size, size)
	return m

func _mesh(parent: Node3D, mesh: Mesh, material: Material, at := Transform3D.IDENTITY, shadow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.transform = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _many(mesh: Mesh, material: Material, places: Array, tints: Array, shadow: bool) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i in places.size():
		multi.set_instance_transform(i, places[i])
		multi.set_instance_color(i, tints[i] if tints.size() > i else Color.WHITE)
	var holder := MultiMeshInstance3D.new()
	holder.multimesh = multi
	holder.material_override = material
	holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(holder)

static func _stand(row: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, row[3]).scaled(Vector3.ONE * float(row[2])), row[1])

static func _rect(at: Vector3) -> Rect2:
	return Rect2(at.x - 1.85, at.z - 1.85, 3.7, 3.7)

func _people(folder: String) -> void:
	for row in PEOPLE:
		var one: Node3D = Actor.create(self, folder + row[0], HEIGHT, 0.0)
		one.position = row[1]
		one.rotation.y = row[2]
		one.play(row[3])
		actors.append([one, row])

# --- as it is today -------------------------------------------------------------------------------
func _today() -> void:
	var land := Node3D.new()
	land.name = "Territory"
	add_child(land)
	var own := Node3D.new()
	own.name = "OwnedSection"
	land.add_child(own)
	_mesh(own, _plane(16.0), null, Transform3D(Basis(), Vector3(0, 0.0125, 1.0)))
	LookPass.apply(self)
	Scatter.build(self)
	var cells: Array = []
	for z in range(-12, 11, 2):
		cells.append(Vector3(0, 0.03, z + 1))
	cells.append_array([Vector3(-2, 0.03, 1), Vector3(2, 0.03, 1), Vector3(-4, 0.03, 1), Vector3(4, 0.03, 1)])
	_many(Props.soft_path_mesh(), Props.soft_path_material(1), cells.map(func(c): return Transform3D(Basis(), c)), [], false)
	Building.create(self, "house", 2, _rect(HOUSE), HOUSE + Vector3(0, 0, 4), Vector2i(2, 2))
	Building.create(self, "sawmill", 2, _rect(SAWMILL), SAWMILL + Vector3(0, 0, 4), Vector2i(2, 2))
	Building.create(self, "lumber_yard", 2, _rect(YARD), YARD + Vector3(0, 0, 4), Vector2i(2, 2))
	var town: Array = []
	for x in range(-8, 9, 2):
		var kind := "gate" if x == 0 else "wall"
		var rect := Rect2(x - 0.85, WALL_Z - 0.85, 1.7, 1.7)
		town.append({"kind": kind, "anchor": Vector2i(x / 2, 0), "rect": rect, "level": 1})
		Building.create(self, kind, 1, rect, Vector3(x, 0, WALL_Z + 2), Vector2i(1, 1))
	_mesh(self, Runs.build(town), MeshKit.material(), Transform3D.IDENTITY, true)
	# Trees, bushes and scrap: the parts of resource_field_view.gd, with its own places and materials.
	var parts := Fields.new()
	add_child(parts)
	var rows := {"trunk": [], "crown": [], "crown_top": [], "bush": [], "berries": [], "scrap_plate": [], "scrap_pipe": []}
	for row in PLANTS:
		var basis := Basis(Vector3.UP, row[3]).scaled(Vector3.ONE * float(row[2]))
		for one in [["trunk", 0.6], ["crown", 1.85], ["crown_top", 2.6]]:
			rows[one[0]].append(Transform3D(basis, row[1] + Vector3(0, one[1] * float(row[2]), 0)))
	for row in BUSHES:
		rows["bush"].append(Transform3D(Basis(Vector3.UP, row[3]), row[1] + Vector3(0, 0.31, 0)))
		if row[0] == "bush_berries":
			rows["berries"].append(Transform3D(Basis(Vector3.UP, row[3]), row[1] + Vector3(0, 0.66, 0)))
	rows["scrap_plate"].append(Transform3D(Basis(), SCRAP + Vector3(0, 0.15, 0)))
	rows["scrap_pipe"].append(Transform3D(Basis(Vector3.FORWARD, PI / 2.0), SCRAP + Vector3(0, 0.42, 0)))
	for id in rows:
		var multi: MultiMesh = parts._parts[id].multimesh
		multi.instance_count = rows[id].size()
		for i in rows[id].size():
			parts._put([id, i, rows[id][i]])
	_many(Scatter._boulder_mesh(), _plain(), STONES.map(func(r): return Transform3D(Basis(Vector3.UP, r[3]).scaled(Vector3(0.42, 0.26, 0.34) * (1.0 if r[0] == "stone_a" else 0.6)), r[1] + Vector3(0, 0.08, 0))), STONES.map(func(_r): return Color("#8f8b7e")), false)
	_people("")
	for one in actors:
		if one[1][4] == "machete":
			one[0].set_meta("weapon", "machete")
			Actor.PeopleLook.refresh(one[0])
		elif one[1][4] == "logs":
			one[0].attach("res://assets/models/carry/wood.glb", "back")
		elif one[1][0] == "shambler":
			one[0].skin("walker")

static func _plain() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	return mat

# --- the rounded look -----------------------------------------------------------------------------
static func _model(path: String) -> Mesh:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(MODELS + path + ".glb", state) != OK:
		return null
	var made := document.generate_scene(state)
	var mesh: Mesh = (made.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	made.free()
	return mesh

## `draw` fills a kit; its corners get their soft shade here.
static func _built(draw: Callable) -> Array:
	var k := MeshKit.new()
	var info: Variant = draw.call(k)
	return [Soft.shaded(k.commit()), info]

func _place(built: Array, at: Vector3) -> void:
	var body := _mesh(self, built[0], Soft.material(), Transform3D(Basis(), at), true)
	if built[1] is Dictionary and built[1].has("spin"):
		_mesh(body, built[1]["spin"]["kit"].commit(), Soft.material(), Transform3D(Basis(), built[1]["spin"]["at"]), true)

func _new(plane: MeshInstance3D) -> void:
	Soft.light(_environment, sun)
	# --- the ground, with its paths and the shade round everything ---
	var area := Rect2(-16, -18, 32, 32)
	var spots: Array = []
	for at in [HOUSE, SAWMILL, YARD]:
		spots.append([Vector2(at.x, at.z), Vector2(1.85, 1.85), 0.5, 0.62])
	for s in [-1.0, 1.0]:
		spots.append([Vector2(s * 5.0, WALL_Z), Vector2(4.0, 0.2), 0.2, 0.75])
	for row in PLANTS:
		spots.append([Vector2(row[1].x, row[1].z), Vector2(0.75, 0.75), 0.75, 0.45])
	for row in BUSHES + STONES + [["", SCRAP, 1.0]]:
		spots.append([Vector2(row[1].x, row[1].z), Vector2(0.42, 0.38), 0.38, 0.6])
	for row in PEOPLE:
		spots.append([Vector2(row[1].x, row[1].z), Vector2(0.18, 0.16), 0.16, 0.95])
	var worn: Array = [[Vector2(0, 1), 4.0], [Vector2(SAWMILL.x, SAWMILL.z), 3.6], [Vector2(YARD.x, YARD.z), 3.4], [Vector2(SCRAP.x, SCRAP.z), 1.6], [Vector2(0, WALL_Z), 2.6]]
	plane.material_override = Soft.ground(Soft.marks(area, WAYS.map(func(w): return [w[0], w[1], 0.95]), spots, worn), area)
	# --- buildings ---
	_place(_built(Things.house), HOUSE)
	_place(_built(Things.sawmill), SAWMILL)
	var yard := Made.made("lumber_yard", 2, Vector2i(2, 2))
	_place([Soft.shaded(yard["body"]), null], YARD)
	_mesh(self, yard["panes"], _pane(), Transform3D(Basis(), YARD))
	_mesh(self, yard["spin"], Soft.material(), Transform3D(Basis(), YARD + yard["info"]["spin"]["at"]), true)
	_place(_built(func(k):
		Things.palisade(k, Vector3(-9, 0, WALL_Z), Vector3(-1.2, 0, WALL_Z))
		Things.palisade(k, Vector3(1.2, 0, WALL_Z), Vector3(9, 0, WALL_Z))
		Things.gate(k, Vector3(0, 0, WALL_Z))
		return null), Vector3.ZERO)
	# --- what grows and lies about: one draw call a kind ---
	var kinds := {}
	for row in PLANTS + BUSHES + STONES:
		if not kinds.has(row[0]):
			kinds[row[0]] = []
		kinds[row[0]].append(_stand(row))
	for kind in kinds:
		_many(_model("plants/" + kind), Soft.material(), kinds[kind], [], true)
	_many(_built(Things.scrap)[0], Soft.material(), [Transform3D(Basis(), SCRAP)], [], true)
	_grass(area)
	_people("../../sample/people/")
	for one in actors:
		var figure: Node3D = one[0]
		for part in figure.find_children("*_figure", "MeshInstance3D", true, false):
			part.material_override = Soft.people()
			if one[1][0].begins_with("hero"): # as today: only the hero throws a sun shadow
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if one[1][4] == "machete":
			_hold(figure, "hand_r", Things.axe, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.02, 0)))
		elif one[1][4] == "logs":
			_hold(figure, "back", Things.logs, Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0, -0.10, -0.06)))
		elif one[1][3] == "gather_chop":
			for tool in figure.find_children("Tool_*", "MeshInstance3D", true, false):
				tool.mesh = _built(Things.axe)[0]
				tool.material_override = Soft.material()

func _hold(figure: Node3D, bone: String, draw: Callable, at: Transform3D) -> void:
	var holder := BoneAttachment3D.new()
	holder.bone_name = bone
	figure.skeleton_of().add_child(holder)
	_mesh(holder, _built(draw)[0], Soft.material(), at)

static func _pane() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#4f6f7c")
	mat.roughness = 0.5
	return mat

## Tufts of grass and small flowers in loose groups, away from paths and buildings.
func _grass(area: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var tufts: Array = []
	var tints: Array = []
	var heads: Array = []
	var colours: Array = []
	var middle := Vector2.ZERO
	for i in 330:
		if i % 7 == 0:
			middle = Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))
		var p := middle + Vector2(rng.randfn(0.0, 0.55), rng.randfn(0.0, 0.55))
		var free := absf(p.x) > 1.5 and not (absf(p.y - 1.0) < 1.4 and absf(p.x) < 5.5) and absf(p.y - WALL_Z) > 0.6
		for at in [HOUSE, SAWMILL, YARD]:
			free = free and not (absf(p.x - at.x) < 2.1 and absf(p.y - at.z) < 2.1)
		if not free:
			continue
		var size := rng.randf_range(0.8, 1.3)
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * size), Vector3(p.x, 0, p.y)))
		var light := rng.randf_range(0.85, 1.1)
		tints.append(Color(light, light, light))
		if i % 7 > 3 and int(middle.x * 10.0) % 2 == 0:
			heads.append(Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.8, 1.2)), Vector3(p.x + 0.1, 0.24 * size, p.y + 0.05)))
			colours.append([Things.Round.paint("#fff3da"), Things.Round.paint("#ffd45e"), Things.Round.paint("#f58ca0")][int(absf(middle.y) * 10.0) % 3])
	_many(_model("plants/grass"), Soft.material(), tufts, tints, false)
	var k := MeshKit.new()
	k.grounded = false
	Things.Round.lathe(k, Transform3D(), [[0.0, -0.03], [0.055, 0.0], [0.05, 0.03], [0.0, 0.045]], Color.WHITE, 6)
	_many(k.commit(), Soft.material(), heads, colours, false)

## Every figure stands still in the middle of what it does.
func freeze() -> void:
	for one in actors:
		var figure: Node3D = one[0]
		figure.player.stop()
		figure.player.play(one[1][3], 0.0)
		figure.player.seek({"carry_walk": 0.25, "gather_chop": 0.30, "walk_shamble": 0.5}.get(one[1][3], 0.4), true)
		figure.player.speed_scale = 0.0
