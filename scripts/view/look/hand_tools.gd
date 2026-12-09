extends RefCounted
## Tools and weapons built in code from a few boxes in the palette colours: no model files to manage.
## Built along +Y with the grip at the origin, in rig units (the rig is 1.75 m tall), so they scale
## with the figure. GRIP rotates them to sit in the right hand; tune it once if the rig changes.
static var GRIP := Vector3(0, 0, 90)     # degrees, applied on the hand socket (tuned against the rig)
const GRIP_OFFSET := Vector3(0, 0.02, 0)
const WOOD := Color("#7A5A3A")
const STEEL := Color("#8E938F")
const DARK := Color("#3C3B38")
const RUST := Color("#8E5A3A")
static var _mats: Dictionary = {}

static func make(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Tool_" + kind
	match kind:
		"axe":
			_box(root, Vector3(0.035, 0.55, 0.035), Vector3(0, 0.22, 0), WOOD)
			_box(root, Vector3(0.16, 0.09, 0.025), Vector3(0.06, 0.46, 0), STEEL)
		"pick":
			_box(root, Vector3(0.035, 0.55, 0.035), Vector3(0, 0.22, 0), WOOD)
			_box(root, Vector3(0.36, 0.04, 0.035), Vector3(0, 0.47, 0), STEEL, Vector3(0, 0, 8))
		"hammer":
			_box(root, Vector3(0.03, 0.32, 0.03), Vector3(0, 0.12, 0), WOOD)
			_box(root, Vector3(0.12, 0.06, 0.06), Vector3(0, 0.28, 0), DARK)
		"wrench":
			_box(root, Vector3(0.03, 0.26, 0.015), Vector3(0, 0.1, 0), STEEL)
			_box(root, Vector3(0.08, 0.04, 0.015), Vector3(0, 0.24, 0), STEEL)
		"crowbar":
			_box(root, Vector3(0.025, 0.6, 0.025), Vector3(0, 0.22, 0), RUST)
			_box(root, Vector3(0.09, 0.025, 0.025), Vector3(0.035, 0.52, 0), RUST, Vector3(0, 0, -30))
		"spear":
			_box(root, Vector3(0.03, 1.1, 0.03), Vector3(0, 0.3, 0), STEEL)
			_box(root, Vector3(0.05, 0.16, 0.012), Vector3(0, 0.92, 0), DARK)
		"rifle":
			_box(root, Vector3(0.05, 0.42, 0.07), Vector3(0, 0.12, 0), WOOD)
			_box(root, Vector3(0.025, 0.4, 0.025), Vector3(0, 0.5, 0.01), DARK)
	return root

static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	m.mesh = mesh
	m.position = pos
	m.rotation_degrees = rot
	if not _mats.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.9
		_mats[color] = mat
	m.material_override = _mats[color]
	parent.add_child(m)
