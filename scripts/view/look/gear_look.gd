extends RefCounted
## What fighters wear: the hero's armour and shoes, and a guard's kit (each kind has its own colour, helmet and
## silhouette, so guards never look like the people of the town). Original low-poly parts fixed to bones, one mesh
## a bone. Rig space: +Y up, +Z front, origin at the bone. View only.
const Baked := preload("res://scripts/view/baked.gd")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const STEEL := Color("#8d979b")
const DARK := Color("#3a3f41")
const STRAP := Color("#6b4f35")
const GUARD := {
	"shooter": Color("#6f8048"), "tank": Color("#54697a"), "ranger": Color("#3f7360"), "breaker": Color("#a5502f"), "medic": Color("#e0d6bd"),
	"tower": Color("#7a6a4a"),
}
static var _made: Dictionary = {}

static func _mesh(key: String, build: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = Baked.mesh("gear_" + key, _drawn.bind(build))
	return _made[key]

static func _drawn(build: Callable) -> Mesh:
	var kit := MeshKit.new()
	build.call(kit)
	return kit.commit()

## Hero: kinds from data/combat.json, "" for nothing.
static func hero(view, armour: String, shoes: String) -> void:
	var material := MeshKit.material()
	var chest: Mesh = null
	var shoulders: Mesh = null
	match armour:
		"vest":
			chest = _mesh("vest", func(k): _vest(k, Color("#8a5a3c"), STEEL.darkened(0.15)))
		"plates":
			chest = _mesh("plates", func(k): _plates(k, Color("#a9b6ba")))
			shoulders = _mesh("pads", func(k): _pads(k, Color("#a9b6ba"), 0.2))
		"hard":
			chest = _mesh("hard", func(k): _plates(k, Color("#5d6f86")))
			shoulders = _mesh("hard_pads", func(k): _pads(k, Color("#d6a94a"), 0.2))
	view.dress("chest", "chest", chest, material)
	view.dress("pads", "chest", shoulders, material)
	var foot: Mesh = null
	match shoes:
		"boots":
			foot = _mesh("boots", func(k): _shoe(k, Color("#5a3d28"), DARK))
		"runners":
			foot = _mesh("runners", func(k): _shoe(k, Color("#3f8fb0"), Color("#f2ead2")))
	for side in ["l", "r"]:
		view.dress("shoe_" + side, "foot." + side, foot, material)

static func guard(view, kind: String) -> void:
	var color: Color = GUARD.get(kind, GUARD["shooter"])
	var material := MeshKit.material()
	view.dress("chest", "chest", _mesh("g_chest_" + kind, func(k): _guard_chest(k, kind, color)), material)
	view.dress("head", "head", _mesh("g_head_" + kind, func(k): _guard_head(k, kind, color)), material)

static func _vest(k: MeshKit, cloth: Color, plate: Color) -> void:
	k.block(Vector3(0, -0.1, 0.0), Vector3(0.5, 0.36, 0.35), cloth)
	for sx in [-1.0, 1.0]: # straps over the shoulders, two plates sewn on in front
		k.block(Vector3(sx * 0.14, 0.09, 0.0), Vector3(0.09, 0.05, 0.36), STRAP)
		k.block(Vector3(sx * 0.105, -0.05, 0.18), Vector3(0.17, 0.17, 0.03), plate)
	k.block(Vector3(0, -0.06, -0.18), Vector3(0.34, 0.24, 0.03), plate)
	k.block(Vector3(0, -0.22, 0.0), Vector3(0.53, 0.07, 0.38), STRAP)

static func _plates(k: MeshKit, plate: Color) -> void:
	k.block(Vector3(0, -0.1, 0), Vector3(0.58, 0.44, 0.42), DARK)
	k.block(Vector3(0, -0.02, 0.23), Vector3(0.46, 0.24, 0.05), plate)
	k.block(Vector3(0, -0.23, 0.22), Vector3(0.38, 0.13, 0.05), plate.darkened(0.12))
	k.block(Vector3(0, -0.06, -0.23), Vector3(0.46, 0.32, 0.05), plate.darkened(0.08))
	k.block(Vector3(0, -0.02, 0.262), Vector3(0.07, 0.24, 0.02), Color("#e2b04a"))

static func _pads(k: MeshKit, plate: Color, size: float) -> void:
	for sx in [-1.0, 1.0]:
		k.box(Transform3D(Basis(Vector3.BACK, -sx * 0.35), Vector3(sx * 0.33, 0.09, 0)), Vector3(size, 0.12, 0.34), plate)

static func _shoe(k: MeshKit, body: Color, sole: Color) -> void:
	# The foot bone points down and forward: these follow it.
	k.box(Transform3D(Basis(), Vector3(0, 0.03, 0.0)), Vector3(0.15, 0.15, 0.15), body)
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.77), Vector3(0, 0.07, -0.02)), Vector3(0.17, 0.1, 0.27), body)
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.77), Vector3(0, 0.1, -0.05)), Vector3(0.19, 0.04, 0.29), sole)

static func _guard_chest(k: MeshKit, kind: String, color: Color) -> void:
	match kind:
		"tank":
			_plates(k, color.lightened(0.12))
			_pads(k, color, 0.3)
			k.block(Vector3(0, 0.12, -0.2), Vector3(0.4, 0.16, 0.12), DARK)
		"ranger":
			k.block(Vector3(0, -0.1, 0), Vector3(0.55, 0.42, 0.39), color)
			k.block(Vector3(0, -0.14, -0.23), Vector3(0.52, 0.6, 0.05), color.darkened(0.2))
			k.box(Transform3D(Basis(Vector3.BACK, 0.7), Vector3(0, -0.06, 0.2)), Vector3(0.07, 0.5, 0.03), STRAP)
		"breaker":
			_vest(k, DARK, color)
			_pads(k, color, 0.24)
			for i in 4:
				k.block(Vector3(-0.15 + 0.1 * i, -0.24, 0.24), Vector3(0.05, 0.1, 0.05), Color("#d8a33c"))
		"medic":
			_vest(k, color, color.lightened(0.1))
			k.block(Vector3(0, -0.06, 0.235), Vector3(0.06, 0.2, 0.02), Color("#4f8a4d"))
			k.block(Vector3(0, -0.06, 0.235), Vector3(0.2, 0.06, 0.021), Color("#4f8a4d"))
			k.block(Vector3(0, -0.08, -0.3), Vector3(0.36, 0.34, 0.16), Color("#4f8a4d"))
		_:
			_vest(k, color, color.darkened(0.25))
			_pads(k, color.darkened(0.12), 0.16)

static func _guard_head(k: MeshKit, kind: String, color: Color) -> void:
	# The head is a ball 0.36 across, its middle 0.13 above the bone.
	k.frame = Transform3D(Basis.from_scale(Vector3(1.36, 1.3, 1.36)), Vector3(0, 0.04, 0)) # over the hair
	match kind:
		"tank":
			k.block(Vector3(0, 0.24, -0.01), Vector3(0.42, 0.2, 0.42), color)
			k.block(Vector3(0, 0.35, -0.01), Vector3(0.3, 0.05, 0.32), color.lightened(0.12))
			k.block(Vector3(0, 0.17, 0.2), Vector3(0.36, 0.05, 0.04), DARK)
			for sx in [-1.0, 1.0]:
				k.block(Vector3(sx * 0.2, 0.1, 0.0), Vector3(0.04, 0.18, 0.28), color.darkened(0.12))
		"ranger":
			k.block(Vector3(0, 0.25, -0.03), Vector3(0.42, 0.18, 0.4), color)
			k.block(Vector3(0, 0.35, -0.08), Vector3(0.28, 0.06, 0.26), color.darkened(0.1))
			k.block(Vector3(0, 0.09, -0.19), Vector3(0.38, 0.24, 0.08), color.darkened(0.16))
		"breaker":
			k.block(Vector3(0, 0.27, 0), Vector3(0.41, 0.12, 0.41), color)
			k.block(Vector3(0, 0.36, 0), Vector3(0.09, 0.1, 0.38), color.lightened(0.16))
			k.block(Vector3(0, 0.15, 0.19), Vector3(0.32, 0.08, 0.05), Color("#e2b04a"))
		"medic":
			k.block(Vector3(0, 0.28, 0), Vector3(0.4, 0.13, 0.4), color)
			k.block(Vector3(0, 0.28, 0.205), Vector3(0.035, 0.1, 0.02), Color("#4f8a4d"))
			k.block(Vector3(0, 0.28, 0.205), Vector3(0.1, 0.035, 0.021), Color("#4f8a4d"))
		_:
			k.block(Vector3(0, 0.28, -0.01), Vector3(0.4, 0.12, 0.4), color)
			k.block(Vector3(0, 0.24, 0.24), Vector3(0.32, 0.035, 0.12), color.darkened(0.25))
