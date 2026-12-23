extends RefCounted
## MESH KIT: builds one vertex-coloured low-poly mesh from many simple parts (boxes, prisms, cylinders,
## cones), each placed by a Transform3D. One mesh means one draw call however many parts. Flat shading:
## triangles are not indexed, so generate_normals() gives every face its own normal. View only.
## Rounded parts (round_kit.gd) go into the same mesh: they bring their own normals, so they stay smooth.
## Usage: var kit := MeshKit.new(); kit.box(xform, color); ...; var mesh := kit.commit()

var st := SurfaceTool.new()
var count := 0
## Everything added is put through this first: a part can be made smaller and lifted onto another.
var frame := Transform3D.IDENTITY
## Rounded parts are a little darker near the ground, as if standing in their own shade. A part built round its own
## origin (a wheel, a crane arm) has no ground: set this to false.
var grounded := true
## The rounded parts, with shared corners (see round_kit.gd).
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _corners := PackedInt32Array()

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1) # every face keeps its own normal

## Shared material for kit meshes: vertex colour as albedo, matte.
static var _material: StandardMaterial3D
static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.95
	return _material

## Shared glowing material (embers, lamps, beacon lights). Vertex colour also drives the emission.
static var _glow: StandardMaterial3D
static func glow_material() -> StandardMaterial3D:
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.vertex_color_use_as_albedo = true
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _glow

## Parts are authored counter-clockwise seen from outside; Godot's front faces are clockwise, so emit a, c, b.
func _tri(xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	for v in [a, c, b]:
		st.set_color(color)
		st.add_vertex(frame * (xf * v))

func _quad(xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(xf, a, b, c, color)
	_tri(xf, a, c, d, color)

## A box of `size` centred on xf.origin (xf may rotate).
func box(xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var p := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	_quad(xf, p[4], p[5], p[6], p[7], color)          # +Z
	_quad(xf, p[1], p[0], p[3], p[2], color)          # -Z
	_quad(xf, p[5], p[1], p[2], p[6], color)          # +X
	_quad(xf, p[0], p[4], p[7], p[3], color)          # -X
	_quad(xf, p[7], p[6], p[2], p[3], color.lightened(0.06))  # top, a touch lighter
	_quad(xf, p[0], p[1], p[5], p[4], color.darkened(0.2))    # bottom
	count += 1

## Shorthand: an axis-aligned box at a position, optionally turned by yaw (radians).
func block(pos: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	box(Transform3D(Basis(Vector3.UP, yaw), pos), size, color)

## A gable roof (triangular prism) with its ridge along local X: size.x long, size.y tall, size.z deep.
## The two slopes take `color`, the gable ends a darker shade.
func gable(xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var a := Vector3(-h.x, -h.y, -h.z)
	var b := Vector3(-h.x, -h.y, h.z)
	var r := Vector3(-h.x, h.y, 0.0)
	var a2 := Vector3(h.x, -h.y, -h.z)
	var b2 := Vector3(h.x, -h.y, h.z)
	var r2 := Vector3(h.x, h.y, 0.0)
	_quad(xf, b, b2, r2, r, color)                    # front slope (+Z)
	_quad(xf, a2, a, r, r2, color.darkened(0.08))     # back slope (-Z)
	_tri(xf, a, b, r, color.darkened(0.25))           # gable -X
	_tri(xf, b2, a2, r2, color.darkened(0.25))        # gable +X
	_quad(xf, a, a2, b2, b, color.darkened(0.3))      # underside
	count += 1

## A cylinder or cone along local Y, centred on xf.origin: bottom radius r0, top radius r1, height h.
func cylinder(xf: Transform3D, r0: float, r1: float, h: float, color: Color, sides: int = 7) -> void:
	for i in range(sides):
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var lo0 := d0 * r0 + Vector3(0, -h * 0.5, 0)
		var lo1 := d1 * r0 + Vector3(0, -h * 0.5, 0)
		var hi0 := d0 * r1 + Vector3(0, h * 0.5, 0)
		var hi1 := d1 * r1 + Vector3(0, h * 0.5, 0)
		var shade := color.darkened(0.12 * (0.5 + 0.5 * sin(a0 + 0.8)))
		if r1 > 0.001:
			_quad(xf, lo1, lo0, hi0, hi1, shade)
			_tri(xf, Vector3(0, h * 0.5, 0), hi1, hi0, color.lightened(0.05))
		else:
			_tri(xf, lo1, lo0, Vector3(0, h * 0.5, 0), shade)
		_tri(xf, Vector3(0, -h * 0.5, 0), lo0, lo1, color.darkened(0.25))
	count += 1

## Shorthand: an upright cylinder standing on `base` (its bottom at base.y).
func post(base: Vector3, radius: float, height: float, color: Color, sides: int = 6) -> void:
	cylinder(Transform3D(Basis(), base + Vector3(0, height * 0.5, 0)), radius, radius, height, color, sides)

## A log lying along local X (a cylinder turned on its side).
func log_x(center: Vector3, radius: float, length: float, color: Color, yaw: float = 0.0) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5)
	cylinder(Transform3D(b, center), radius, radius, length, color, 6)

## Adds one rounded part: points with their own normals and colours, three corners a face, already in place.
func smooth(points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, corners: PackedInt32Array) -> void:
	var first := _points.size()
	_points.append_array(points)
	_normals.append_array(normals)
	_colors.append_array(colors)
	for i in corners:
		_corners.append(first + i)
	count += 1

func commit() -> ArrayMesh:
	st.generate_normals()
	if _corners.is_empty():
		return st.commit()
	# Flat and rounded parts together in one surface: still one draw call.
	var flat := st.commit_to_arrays()
	if flat[Mesh.ARRAY_VERTEX] != null:
		var points: PackedVector3Array = flat[Mesh.ARRAY_VERTEX]
		var corners := PackedInt32Array(range(points.size()))
		smooth(points, flat[Mesh.ARRAY_NORMAL], flat[Mesh.ARRAY_COLOR], corners)
		count -= 1
	var all: Array = []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = _points
	all[Mesh.ARRAY_NORMAL] = _normals
	all[Mesh.ARRAY_COLOR] = _colors
	all[Mesh.ARRAY_INDEX] = _corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all)
	return mesh

## A MeshInstance3D for the kit's mesh with the shared material (or the glow material).
func instance(node_name: String, glow: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = commit()
	mi.material_override = glow_material() if glow else material()
	if glow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
