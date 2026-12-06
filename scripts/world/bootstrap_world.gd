extends Node3D
const Config = preload("res://scripts/core/balance_config.gd")
const PlayerScript = preload("res://scripts/actors/bootstrap_player.gd")

var boot_ok := false
var config: Dictionary = {}
var player: CharacterBody3D
var camera: Camera3D
var camera_offset := Vector3(0, 14, 14)

func _ready() -> void:
	config = Config.load_data()
	if config.is_empty():
		return
	var world: Dictionary = config["world"]
	var player_config: Dictionary = config["player"]
	var camera_config: Dictionary = config["camera"]
	var size := float(world["size"])
	var half := size / 2.0
	var env_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#202d28")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c9d5c4")
	environment.ambient_light_energy = 0.65
	env_node.environment = environment
	add_child(env_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	_box(self, "Ground", Vector3(size, 0.2, size), Vector3(0, -0.1, 0), Color("#71856b"), true)
	_box(self, "NorthWall", Vector3(size, 1.0, 0.4), Vector3(0, 0.5, -half), Color("#445b4f"), true)
	_box(self, "SouthWall", Vector3(size, 1.0, 0.4), Vector3(0, 0.5, half), Color("#445b4f"), true)
	_box(self, "WestWall", Vector3(0.4, 1.0, size), Vector3(-half, 0.5, 0), Color("#445b4f"), true)
	_box(self, "EastWall", Vector3(0.4, 1.0, size), Vector3(half, 0.5, 0), Color("#445b4f"), true)

	var territory := Node3D.new()
	territory.name = "Territory"
	add_child(territory)
	var cell := float(world["cell_size"])
	var cells := int(world["section_cells"])
	var section := cell * cells
	_box(territory, "OwnedSection", Vector3(section, 0.025, section), Vector3(0, 0.0125, 0), Color("#96a78a"))
	for i in range(cells + 1):
		var p := -section / 2.0 + i * cell
		_box(territory, "GridX%d" % i, Vector3(0.035, 0.015, section), Vector3(p, 0.034, 0), Color("#657c68"))
		_box(territory, "GridZ%d" % i, Vector3(section, 0.015, 0.035), Vector3(0, 0.034, p), Color("#657c68"))
	_box(self, "HQ", Vector3(4, 2.4, 3), Vector3(0, 1.2, -2), Color("#354b47"), true)
	_box(self, "HQRoof", Vector3(4.4, 0.25, 3.4), Vector3(0, 2.55, -2), Color("#263833"))
	_label("HQ / SAFE", Vector3(0, 3.0, -2), Color("#fff4d6"))
	_box(self, "Obstacle", Vector3(3, 1.2, 2), Vector3(5, 0.6, 4), Color("#8b8c78"), true)

	var resources := Node3D.new()
	resources.name = "Resources"
	add_child(resources)
	for i in range(3):
		_box(resources, "Wood%d" % i, Vector3(0.7, 1.8, 0.7), Vector3(-11 + i * 1.35, 0.9, 2), Color("#765039"), true)
		_box(resources, "Canopy%d" % i, Vector3(1.3, 1.2, 1.3), Vector3(-11 + i * 1.35, 2.0, 2), Color("#35634e"))
	_label("WOOD", Vector3(-9.5, 3, 2), Color("#f4ead5"))
	for i in range(3):
		_box(resources, "Scrap%d" % i, Vector3(1.0, 0.65, 0.8), Vector3(10 + i * 1.4, 0.325, -1), Color("#9a9d98"), true)
	_label("SCRAP", Vector3(11.5, 1.6, -1), Color("#f4ead5"))
	for i in range(3):
		_box(resources, "Food%d" % i, Vector3(0.8, 0.5, 0.8), Vector3(-11 + i * 1.35, 0.25, -6), Color("#c1ab56"))
	_label("FOOD", Vector3(-9.5, 1.4, -6), Color("#f4ead5"))
	_box(self, "EnemyZone", Vector3(8, 0.03, 6), Vector3(10, 0.015, -11), Color("#a4684c"))
	_label("INFECTED ZONE / MARKER", Vector3(10, 1.2, -11), Color("#ffdfbd"))

	player = PlayerScript.new()
	player.name = "Player"
	var spawn: Array = player_config["spawn"]
	player.set("spawn_position", Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2])))
	player.set("move_speed", float(player_config["move_speed"]))
	add_child(player)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = float(camera_config["size"])
	camera_offset = Vector3(0, float(camera_config["height"]), float(camera_config["offset_z"]))
	add_child(camera)
	camera.current = true
	_update_camera()
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	layer.add_child(panel)
	var label := Label.new()
	label.text = "OUTPOST / P0  ·  TECHNICAL SANDBOX\nWASD / arrows: move    R: reset\nZones are placeholders; no gathering or combat yet."
	label.add_theme_font_size_override("font_size", 17)
	panel.add_child(label)
	boot_ok = true

func _process(_delta: float) -> void:
	if boot_ok:
		_update_camera()

func _update_camera() -> void:
	camera.global_position = player.global_position + camera_offset
	camera.look_at(player.global_position, Vector3.UP)

func _box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, color: Color, solid: bool = false) -> Node3D:
	var node: Node3D
	if solid:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body.add_child(collider)
		node = body
	else:
		node = Node3D.new()
	node.name = node_name
	node.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh_instance.material_override = material
	node.add_child(mesh_instance)
	parent.add_child(node)
	return node

func _label(caption: String, pos: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = caption
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.012
	label.modulate = color
	add_child(label)
