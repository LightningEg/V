extends RefCounted
## Tools and weapons built in code from a few boxes in the palette colours: no model files to manage.
## Built along +Y with the grip at the origin, in rig units (the rig is 1.75 m tall), so they scale
## with the figure. GRIP rotates them to sit in the right hand; tune it once if the rig changes.
static var GRIP := Vector3(0, 0, 90)     # degrees, applied on the hand socket (tuned against the rig)
## Guns point the other way: at whoever the arm is stretched out to.
const GUN_GRIP := Vector3(0, 0, -90)
const GUNS := ["rifle", "shotgun", "sniper", "launcher"]
## Where a gun's barrel ends, along its length.
const MUZZLE := {"rifle": 0.98, "shotgun": 0.68, "sniper": 1.46, "launcher": 0.66}
## A weapon (data/combat.json) that is drawn under another name: "hammer" is also the builder's small tool.
const WEAPON := {"hammer": "war_hammer"}
const GRIP_OFFSET := Vector3(0, 0.02, 0)
const WOOD := Color("#7A5A3A")
const STEEL := Color("#8E938F")
const DARK := Color("#3C3B38")
const EDGE := Color("#dfe6e2")
const RUST := Color("#8E5A3A")
const Baked := preload("res://scripts/view/baked.gd")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
## kind -> one mesh.
static var _made: Dictionary = {}

static func make(kind: String) -> Node3D:
	if not _made.has(kind):
		_made[kind] = Baked.mesh("tool_" + kind, _build.bind(kind))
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
		"spear": # two hands: one at the origin, one further up the shaft
			_box(root, Vector3(0.05, 1.95, 0.05), Vector3(0, 0.16, 0), WOOD)
			_box(root, Vector3(0.07, 0.1, 0.07), Vector3(0, -0.8, 0), DARK)
			_box(root, Vector3(0.075, 0.16, 0.075), Vector3(0, 1.08, 0), Color("#b8452f"))
			_box(root, Vector3(0.19, 0.05, 0.05), Vector3(0, 1.18, 0), DARK)
			_blade(root, 1.2, 0.42, 0.17, 0.05)
		"war_hammer":
			_box(root, Vector3(0.06, 1.24, 0.06), Vector3(0, 0.24, 0), WOOD)
			_box(root, Vector3(0.08, 0.26, 0.08), Vector3(0, -0.2, 0), Color("#5b3a2a"))
			_box(root, Vector3(0.09, 0.08, 0.09), Vector3(0, -0.4, 0), DARK)
			_box(root, Vector3(0.34, 0.27, 0.27), Vector3(0, 0.88, 0), DARK)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(0.1, 0.33, 0.33), Vector3(side * 0.22, 0.88, 0), STEEL)
				_box(root, Vector3(0.025, 0.26, 0.26), Vector3(side * 0.28, 0.88, 0), EDGE)
			_box(root, Vector3(0.1, 0.3, 0.3), Vector3(0, 0.88, 0), Color("#c08a34"))
		"machete":
			_box(root, Vector3(0.045, 0.2, 0.05), Vector3(0, 0.02, 0), WOOD)
			_box(root, Vector3(0.12, 0.03, 0.06), Vector3(0.01, 0.13, 0), DARK)
			_box(root, Vector3(0.085, 0.42, 0.022), Vector3(0.01, 0.35, 0), STEEL)
			_box(root, Vector3(0.11, 0.24, 0.02), Vector3(0.025, 0.62, 0), STEEL, Vector3(0, 0, -7))
			_box(root, Vector3(0.018, 0.58, 0.024), Vector3(0.072, 0.44, 0), EDGE)
		"shotgun": # short and thick, two barrels (guns: +Z is up)
			_box(root, Vector3(0.07, 0.3, 0.11), Vector3(0, -0.14, -0.03), WOOD)
			_box(root, Vector3(0.09, 0.2, 0.12), Vector3(0, 0.08, 0.01), DARK)
			for side in [-1.0, 1.0]:
				_box(root, Vector3(0.05, 0.5, 0.055), Vector3(side * 0.028, 0.42, 0.03), STEEL)
			_box(root, Vector3(0.1, 0.2, 0.06), Vector3(0, 0.33, -0.03), WOOD)
			_box(root, Vector3(0.12, 0.05, 0.075), Vector3(0, 0.65, 0.03), DARK)
		"launcher": # a drum of grenades and a barrel as thick as an arm
			_box(root, Vector3(0.07, 0.3, 0.11), Vector3(0, -0.14, -0.03), WOOD)
			_box(root, Vector3(0.09, 0.18, 0.12), Vector3(0, 0.05, 0.01), DARK)
			for i in 3:
				root.cylinder(Transform3D(Basis(Vector3.UP, i * 0.35), Vector3(0, 0.13 + 0.07 * i, 0.03)), 0.115, 0.115, 0.06, Color("#6d7f63") if i != 1 else Color("#e8c53a"), 9)
			root.cylinder(Transform3D(Basis(), Vector3(0, 0.34, 0.03)), 0.075, 0.075, 0.28, STEEL, 9)
			root.cylinder(Transform3D(Basis(), Vector3(0, 0.6, 0.03)), 0.095, 0.095, 0.07, DARK, 9)
			_box(root, Vector3(0.05, 0.16, 0.05), Vector3(0, 0.38, -0.07), WOOD)
		"club":
			_box(root, Vector3(0.05, 0.5, 0.05), Vector3(0, 0.2, 0), WOOD)
			_box(root, Vector3(0.09, 0.2, 0.09), Vector3(0, 0.5, 0), RUST)
		"rifle":
			_box(root, Vector3(0.06, 0.3, 0.1), Vector3(0, -0.18, -0.03), WOOD)
			_box(root, Vector3(0.07, 0.22, 0.1), Vector3(0, 0.07, 0.0), DARK)
			_box(root, Vector3(0.06, 0.34, 0.06), Vector3(0, 0.34, -0.01), WOOD)
			_box(root, Vector3(0.045, 0.8, 0.045), Vector3(0, 0.56, 0.03), DARK)
			_box(root, Vector3(0.065, 0.07, 0.065), Vector3(0, 0.95, 0.035), STEEL)
		"sniper": # twice as long as the rifle, with a glass on top
			_box(root, Vector3(0.065, 0.12, 0.14), Vector3(0, -0.36, -0.04), DARK)
			_box(root, Vector3(0.06, 0.26, 0.09), Vector3(0, -0.2, -0.03), Color("#5d6b4a"))
			_box(root, Vector3(0.075, 0.34, 0.1), Vector3(0, 0.08, 0.0), Color("#4a5540"))
			_box(root, Vector3(0.065, 0.42, 0.065), Vector3(0, 0.42, -0.01), Color("#5d6b4a"))
			_box(root, Vector3(0.055, 0.95, 0.055), Vector3(0, 0.95, 0.03), DARK)
			_box(root, Vector3(0.1, 0.14, 0.1), Vector3(0, 1.4, 0.03), STEEL)
			_box(root, Vector3(0.06, 0.32, 0.06), Vector3(0, 0.14, 0.12), DARK)
			_box(root, Vector3(0.085, 0.05, 0.085), Vector3(0, 0.31, 0.12), Color("#8fd3ff"))
			for side in [-1.0, 1.0]: # the two legs, folded
				_box(root, Vector3(0.02, 0.3, 0.02), Vector3(side * 0.04, 0.78, -0.035), STEEL)
	return root.commit() if root.count > 0 else null

## A leaf-shaped blade: from `from` up, widest at a third of its length.
static func _blade(kit: MeshKit, from: float, length: float, wide: float, thick: float) -> void:
	for part in [[0.33, 0.35, 1.0, STEEL], [0.67, 1.0, 0.0, EDGE]]:
		var start := from if part[2] == 1.0 else from + length * 0.33
		kit.cylinder(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, thick / wide)), Vector3(0, start + length * part[0] * 0.5, 0)), wide * 0.5 * part[1], wide * 0.5 * part[2], length * part[0], part[3], 4)

static func _box(kit: MeshKit, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	kit.box(Transform3D(Basis.from_euler(rot * PI / 180.0), pos), size, color)
