extends RefCounted
## Stage 3 looks (logs/14 §5): houses that show their level, and stone paving that reads differently from a worn
## path, at the perspective camera (FOV 38, ~50° pitch). Procedural, original, low-poly; view only.
##
## * House L1 keeps the plain art-pipeline model.
## * House L2 adds a second-storey look on its front: window panes on both floors (lit at dusk), shutters, a
##   flower box under the upper windows and two stepping stones at the door.
## * House L3 adds, on top of that, a pennant on the roof, a bench and a low hedge by the door.
## Draw calls: each L2/L3 house gets two meshes (one vertex-coloured accent mesh, one window mesh), both cached per
## level and sharing two materials, so windows of every house light together by changing one material.
## * Paved cells use a cobble tile (16 stones on a dark bed) instead of the flat paved tile: still one MultiMesh.
const ACCENT_NAME := "LevelAccents"
const WINDOW_NAME := "LevelWindows"
## Model-space numbers measured from house_l2/l3.glb (front +Z): the front wall sits at z≈0.85–0.9, the upper
## storey runs y 2.0–3.2, the door is at x≈-0.5.
const WALL_Z := 0.9
const LOWER_Y := 1.25
const UPPER_Y := 2.6
const WINDOW_SIZE := Vector2(0.46, 0.42)
static var _accents: Dictionary = {}
static var _windows: Dictionary = {}
static var _accent_material: StandardMaterial3D
static var _window_material: StandardMaterial3D
static var _cobble: ArrayMesh
static var night := 0.0

static func accent_material() -> StandardMaterial3D:
	if _accent_material == null:
		_accent_material = StandardMaterial3D.new()
		_accent_material.vertex_color_use_as_albedo = true
		_accent_material.roughness = 0.9
	return _accent_material

static func window_material() -> StandardMaterial3D:
	if _window_material == null:
		_window_material = StandardMaterial3D.new()
		_window_material.albedo_color = Color("#3d4b57")
		_window_material.roughness = 0.4
		_window_material.emission_enabled = true
		_window_material.emission = Color("#ffcf7a")
		_window_material.emission_energy_multiplier = 0.0
	return _window_material

## Dusk lights every L2/L3 window together (0 = day, 1 = full night). View only.
static func set_night(value: float) -> void:
	night = clampf(value, 0.0, 1.0)
	var m := window_material()
	m.emission_energy_multiplier = 1.8 * night
	m.albedo_color = Color("#3d4b57").lerp(Color("#f3c46e"), night * 0.6)

# --- geometry -------------------------------------------------------------------------------------
## An axis-aligned box with flat normals and one vertex colour, added to a SurfaceTool.
static func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var faces := [
		[Vector3(0, 0, 1), [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
	]
	for face in faces:
		var n: Vector3 = face[0]
		var q: Array = face[1]
		for i in [0, 2, 1, 0, 3, 2]: # clockwise is the outside (the other way round the paving stones were not seen)
			st.set_color(color)
			st.set_normal(n)
			st.add_vertex(center + q[i])

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

## Window centres on the front wall for a level (x, y).
static func window_spots(level: int) -> Array:
	if level < 2:
		return []
	return [Vector2(0.8, LOWER_Y), Vector2(-0.8, UPPER_Y), Vector2(0.8, UPPER_Y)]

## The accent mesh of a house level (null for L1).
static func accent_mesh(level: int) -> ArrayMesh:
	if level < 2:
		return null
	if _accents.has(level):
		return _accents[level]
	var st := _begin()
	var wood := Color("#5b4532")
	var shutter := Color("#3f6b5a") if level == 2 else Color("#7a3f35")
	for spot in window_spots(level):
		var p := Vector3(spot.x, spot.y, WALL_Z + 0.01)
		# Frame and two shutters.
		_box(st, p - Vector3(0, 0, 0.005), Vector3(WINDOW_SIZE.x + 0.12, WINDOW_SIZE.y + 0.12, 0.03), wood)
		_box(st, p + Vector3(-(WINDOW_SIZE.x * 0.5 + 0.14), 0, 0.01), Vector3(0.16, WINDOW_SIZE.y + 0.08, 0.04), shutter)
		_box(st, p + Vector3(WINDOW_SIZE.x * 0.5 + 0.14, 0, 0.01), Vector3(0.16, WINDOW_SIZE.y + 0.08, 0.04), shutter)
	# Flower box under the upper windows (green leaves, a few red and yellow flowers).
	_box(st, Vector3(0.0, UPPER_Y - 0.36, WALL_Z + 0.12), Vector3(2.2, 0.14, 0.22), wood)
	_box(st, Vector3(0.0, UPPER_Y - 0.26, WALL_Z + 0.12), Vector3(2.1, 0.08, 0.18), Color("#5f8a3e"))
	for i in range(6):
		_box(st, Vector3(-0.9 + i * 0.36, UPPER_Y - 0.19, WALL_Z + 0.12), Vector3(0.09, 0.08, 0.09), Color("#d0503c") if i % 2 == 0 else Color("#e6c04c"))
	# Two stepping stones at the door.
	_box(st, Vector3(-0.5, 0.03, 1.7), Vector3(0.5, 0.06, 0.32), Color("#a8a297"))
	_box(st, Vector3(-0.45, 0.03, 2.1), Vector3(0.44, 0.06, 0.3), Color("#9d978c"))
	if level >= 3:
		# A pennant on the roof, a bench by the door and a low hedge on the other side.
		_box(st, Vector3(1.2, 5.45, -0.3), Vector3(0.06, 1.1, 0.06), wood)
		_box(st, Vector3(1.43, 5.8, -0.3), Vector3(0.42, 0.26, 0.03), Color("#e0b84a"))
		_box(st, Vector3(-1.4, 0.22, 1.35), Vector3(0.7, 0.08, 0.28), wood)
		_box(st, Vector3(-1.68, 0.11, 1.35), Vector3(0.08, 0.22, 0.24), wood)
		_box(st, Vector3(-1.12, 0.11, 1.35), Vector3(0.08, 0.22, 0.24), wood)
		_box(st, Vector3(1.25, 0.22, 1.45), Vector3(1.0, 0.44, 0.34), Color("#4f7a3a"))
	var mesh := st.commit()
	_accents[level] = mesh
	return mesh

## The window panes of a house level (null for L1); one shared material lights them at dusk.
static func window_mesh(level: int) -> ArrayMesh:
	if level < 2:
		return null
	if _windows.has(level):
		return _windows[level]
	var st := _begin()
	for spot in window_spots(level):
		_box(st, Vector3(spot.x, spot.y, WALL_Z + 0.02), Vector3(WINDOW_SIZE.x, WINDOW_SIZE.y, 0.02), Color.WHITE)
	var mesh := st.commit()
	_windows[level] = mesh
	return mesh

## Adds the level look to a house model view (BuildingModel: positioned and turned to face the door; its scene
## child carries the fit scale). Returns the meshes added (0 for L1 and for other kinds).
static func decorate(view: Node3D, kind: String, level: int) -> int:
	if view == null or kind != "house" or level < 2 or not view.info.is_empty(): # houses drawn in code have their own windows
		return 0
	var scale := 1.0
	for child in view.get_children():
		if child is Node3D:
			scale = (child as Node3D).scale.x
			break
	var added := 0
	var accent := MeshInstance3D.new()
	accent.name = ACCENT_NAME
	accent.mesh = accent_mesh(level)
	accent.material_override = accent_material()
	accent.scale = Vector3.ONE * scale
	accent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(accent)
	added += 1
	var windows := MeshInstance3D.new()
	windows.name = WINDOW_NAME
	windows.mesh = window_mesh(level)
	windows.material_override = window_material()
	windows.scale = Vector3.ONE * scale
	windows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(windows)
	added += 1
	return added

# --- paving ---------------------------------------------------------------------------------------
## A 2x2 m cobble tile: a dark bed and 4x4 cut stones in three greys with mortar gaps. Paved cells are built by the
## player, so they read as laid stone next to the brown worn paths that walking makes.
static func cobble_tile() -> ArrayMesh:
	if _cobble != null:
		return _cobble
	var st := _begin()
	_box(st, Vector3(0, 0.015, 0), Vector3(1.98, 0.03, 1.98), Color("#5e5b55"))
	var greys := [Color("#b4aea2"), Color("#a29d92"), Color("#bfb8aa"), Color("#989388")]
	var stone := 0.43
	for iz in range(4):
		var z := -0.75 + iz * 0.5
		# Odd rows are laid half a stone over (a running bond); their edge stones are cut narrow.
		var offset := 0.12 if iz % 2 == 1 else 0.0
		for ix in range(4):
			var color: Color = greys[(ix * 3 + iz * 5) % greys.size()]
			var x := -0.75 + ix * 0.5 + offset
			var width := stone
			if offset > 0.0 and ix == 3:
				x = 0.82
				width = 0.32
			_box(st, Vector3(x, 0.045, z), Vector3(width, 0.05, stone), color)
		if offset > 0.0:
			_box(st, Vector3(-0.925, 0.045, z), Vector3(0.11, 0.05, stone), greys[iz % greys.size()])
	_cobble = st.commit()
	return _cobble
