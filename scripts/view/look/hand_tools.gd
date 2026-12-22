extends RefCounted
## Tools and weapons built in code from a few boxes in the palette colours: no model files to manage.
## Built along +Y with the grip at the origin, in rig units (the rig is 1.75 m tall), so they scale
## with the figure. GRIP rotates them to sit in the right hand; tune it once if the rig changes.
static var GRIP := Vector3(0, 0, 90)     # degrees, applied on the hand socket (tuned against the rig)
## Guns point the other way: at whoever the arm is stretched out to.
const GUN_GRIP := Vector3(0, 0, -90)
const GUNS := ["rifle", "shotgun"]
const GRIP_OFFSET := Vector3(0, 0.02, 0)
const WOOD := Color("#7A5A3A")
const STEEL := Color("#8E938F")
const DARK := Color("#3C3B38")
const EDGE := Color("#dfe6e2")
const RUST := Color("#8E5A3A")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
## kind -> one mesh.
static var _made: Dictionary = {}

static func make(kind: String) -> Node3D:
	if not _made.has(kind):
		_made[kind] = _build(kind)
	var root := MeshInstance3D.new()
	root.name = "Tool_" + kind
	root.mesh = _made[kind]
	root.material_override = MeshKit.material()
	return root

static func _build(kind: String) -> Mesh:
	var root := MeshKit.new()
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
		"machete":
			_box(root, Vector3(0.045, 0.2, 0.05), Vector3(0, 0.02, 0), WOOD)
			_box(root, Vector3(0.12, 0.03, 0.06), Vector3(0.01, 0.13, 0), DARK)
			_box(root, Vector3(0.085, 0.42, 0.022), Vector3(0.01, 0.35, 0), STEEL)
			_box(root, Vector3(0.11, 0.24, 0.02), Vector3(0.025, 0.62, 0), STEEL, Vector3(0, 0, -7))
			_box(root, Vector3(0.018, 0.58, 0.024), Vector3(0.072, 0.44, 0), EDGE)
		"shotgun":
			_box(root, Vector3(0.06, 0.3, 0.09), Vector3(0, 0.0, -0.01), WOOD)
			_box(root, Vector3(0.07, 0.2, 0.09), Vector3(0, 0.2, 0.01), DARK)
			_box(root, Vector3(0.075, 0.4, 0.045), Vector3(0, 0.46, 0.02), STEEL)
			_box(root, Vector3(0.065, 0.16, 0.05), Vector3(0, 0.42, -0.03), RUST)
		"club":
			_box(root, Vector3(0.05, 0.5, 0.05), Vector3(0, 0.2, 0), WOOD)
			_box(root, Vector3(0.09, 0.2, 0.09), Vector3(0, 0.5, 0), RUST)
		"rifle":
			_box(root, Vector3(0.05, 0.42, 0.07), Vector3(0, 0.12, 0), WOOD)
			_box(root, Vector3(0.025, 0.4, 0.025), Vector3(0, 0.5, 0.01), DARK)
	return root.commit() if root.count > 0 else null

static func _box(kit: MeshKit, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	kit.box(Transform3D(Basis.from_euler(rot * PI / 180.0), pos), size, color)
