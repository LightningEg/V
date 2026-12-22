extends RefCounted
## The border of your land: short posts with a pale top and field stones between them, one mesh for the whole
## border (was: a cream bar around every section). View only; people walk between the posts.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Valley := preload("res://scripts/core/valley.gd")
const WOOD := Color("#7a5b3c")
const TOP := Color("#e9ddbd")
const STONES := [Color("#8b877b"), Color("#757268"), Color("#9a9484")]
const HALF := 8.0

static func build(parent: Node3D, owned: Dictionary) -> void:
	var k := MeshKit.new()
	for section in owned:
		var c: Vector3 = Valley.section_center(section)
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not owned.has(section + d):
				_side(k, c + Vector3(d.x, 0, d.y) * HALF, Vector3(absi(d.y), 0, absi(d.x)))
	var mi := k.instance("Boundary")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

static func _side(k, middle: Vector3, along: Vector3) -> void:
	for i in 8:
		var p := middle + along * (-HALF + 2.0 * float(i))
		if i % 2 == 0:
			k.post(p, 0.09, 0.5, WOOD, 6)
			k.post(p + Vector3(0, 0.5, 0), 0.11, 0.08, TOP, 6)
		for j in 3:
			var h := absi(hash(Vector3i(roundi(p.x * 7.0), roundi(p.z * 7.0), j)))
			var s := 0.16 + 0.05 * float(h % 4)
			var q := p + along * (0.55 + 0.45 * float(j)) + Vector3(along.z, 0, along.x) * (0.1 * float(h / 5 % 3 - 1))
			k.cylinder(Transform3D(Basis(Vector3.UP, float(h % 6)).scaled(Vector3(1.35, 1.0, 1.0)), q + Vector3(0, s * 0.24, 0)), s * 0.62, s * 0.34, s * 0.55, STONES[h % 3], 5)
