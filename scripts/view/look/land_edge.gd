extends RefCounted
## The border of your land: short posts with a pale top and field stones between them, one mesh for the whole
## border (was: a cream bar around every section). View only; people walk between the posts.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Valley := preload("res://scripts/core/valley.gd")
const WOOD := Color("#7a5b3c")
const TOP := Color("#e9ddbd")
const STONES := [Color("#8b877b"), Color("#757268"), Color("#9a9484")]
const HALF := Valley.SECTION_SIZE * 0.5

const STONE_SIDES := 6
const POST_SIDES := 5

## One mesh for each square with an open side: the engine leaves out those that are not in the picture. (2026-12-29:
## the border was one mesh for the whole land, always drawn from end to end: 97 000 of the 319 000 triangles in the
## picture of a big town.) Which sides a square shows -> its mesh, drawn once.
static var _squares := {}

static func build(parent: Node3D, owned: Dictionary) -> void:
	for section in owned:
		var open := []
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not owned.has(section + d):
				open.append(d)
		if open.is_empty():
			continue
		var key := [section, open]
		if not _squares.has(key):
			var k := MeshKit.new()
			for d in open:
				_side(k, Valley.section_center(section) + Vector3(d.x * HALF.x, 0, d.y * HALF.y), Vector3(absi(d.y), 0, absi(d.x)), HALF.x if d.y != 0 else HALF.y)
			_squares[key] = k.commit()
		var mi := MeshInstance3D.new()
		mi.name = "Boundary_%d_%d" % [section.x, section.y]
		mi.mesh = _squares[key]
		mi.material_override = MeshKit.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)

static func _side(k, middle: Vector3, along: Vector3, half: float) -> void:
	for i in int(half):
		var p := middle + along * (-half + 2.0 * float(i))
		if i % 2 == 0:
			_round(k, Transform3D(Basis(), p), POST_SIDES, [[0.09, 0.0, 0.0, WOOD.darkened(0.12)], [0.09, 0.5, 0.0, WOOD], [0.12, 0.5, 0.0, TOP], [0.11, 0.58, 0.35, TOP]], 0.6, TOP)
		for j in 3:
			var h := absi(hash(Vector3i(roundi(p.x * 7.0), roundi(p.z * 7.0), j)))
			var s := 0.16 + 0.05 * float(h % 4)
			var q := p + along * (0.55 + 0.45 * float(j)) + Vector3(along.z, 0, along.x) * (0.1 * float(h / 5 % 3 - 1))
			var tone: Color = STONES[h % 3]
			_round(k, Transform3D(Basis(Vector3.UP, float(h % 6)).scaled(Vector3(1.35, 1.0, 1.0)), q), STONE_SIDES, [[s * 0.62, 0.0, 0.1, tone.darkened(0.15)], [s * 0.42, s * 0.42, 0.7, tone]], s * 0.52, tone.lightened(0.05))

## A small round thing with as few faces as it takes: rings from the ground up [radius, height, how far its light looks
## up, colour] and one point on top. No bottom: nobody sees it.
static func _round(k, xf: Transform3D, sides: int, rings: Array, top: float, cap: Color) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	for r in rings.size():
		for i in sides:
			var d := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
			points.append(d * float(rings[r][0]) + Vector3(0, rings[r][1], 0))
			normals.append(Vector3(d.x, rings[r][2], d.z).normalized())
			colors.append(rings[r][3])
			var a: int = r * sides + i
			var b: int = r * sides + (i + 1) % sides
			if r + 1 < rings.size():
				corners.append_array([a, b, b + sides, a, b + sides, a + sides])
			else:
				corners.append_array([a, b, rings.size() * sides])
	points.append(Vector3(0, top, 0))
	normals.append(Vector3.UP)
	colors.append(cap)
	k._part(xf, points, normals, colors, corners)
