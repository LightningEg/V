extends RefCounted
## MESH KIT: builds one vertex-coloured mesh from many simple parts (boxes, roofs, cylinders, cones), each placed by a
## Transform3D. One mesh means one draw call however many parts. Edges are softened, round things are smooth; single
## triangles (_tri, _quad) stay flat. View only.
## Rounded parts (round_kit.gd) go into the same mesh: they bring their own normals, so they stay smooth.
## Usage: var kit := MeshKit.new(); kit.box(xform, color); ...; var mesh := kit.commit()

const SoftLook := preload("res://scripts/view/look/soft_look.gd")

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

## Shared material for kit meshes (soft_look.gd): vertex colour, soft light. Alpha under 1 shines by itself.
static func material() -> ShaderMaterial:
	return SoftLook.material()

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
		st.set_color(_deep(color))
		st.add_vertex(frame * (xf * v))

func _quad(xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(xf, a, b, c, color)
	_tri(xf, a, c, d, color)

## Colours of the plain parts are a little deeper than written: straight into a mesh they come out pale.
static func _deep(c: Color) -> Color:
	return Color(pow(c.r, 1.28), pow(c.g, 1.28), pow(c.b, 1.28), c.a)

## Adds a part whose corners have normals of their own; every face is turned to look along them.
func _part(xf: Transform3D, points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, corners: PackedInt32Array) -> void:
	var whole := frame * xf
	var lean := whole.basis.inverse().transposed()
	var first := _points.size()
	for i in points.size():
		_points.append(whole * points[i])
		_normals.append((lean * normals[i]).normalized())
		_colors.append(_deep(colors[i]))
	var turned := whole.basis.determinant() < 0.0
	for i in range(0, corners.size(), 3):
		_corners.append(first + corners[i])
		_corners.append(first + corners[i + (2 if turned else 1)])
		_corners.append(first + corners[i + (1 if turned else 2)])
	count += 1

## The faces of a box with cut edges: 24 corners (eight for each axis), 44 triangles, clockwise from outside.
static var _box_faces: PackedInt32Array
static func _box_corner(axis: int, sx: int, sy: int, sz: int) -> int:
	return axis * 8 + sx + sy * 2 + sz * 4

static func _faces_of_box() -> PackedInt32Array:
	if _box_faces.is_empty():
		var at := func(axis: int, s: Vector3i) -> int: return _box_corner(axis, s.x, s.y, s.z)
		var quads: Array = []
		for a in 3:
			var u := (a + 1) % 3
			var v := (a + 2) % 3
			for sa in 2:
				var ring: Array = []
				for uv in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var s := Vector3i.ZERO
					s[a] = sa
					s[u] = uv[0]
					s[v] = uv[1]
					ring.append(at.call(a, s))
				quads.append(ring)
			for su in 2: # the cut edges that run along this axis
				for sv in 2:
					var lo := Vector3i.ZERO
					lo[u] = su
					lo[v] = sv
					var hi := lo
					hi[a] = 1
					quads.append([at.call(u, lo), at.call(u, hi), at.call(v, hi), at.call(v, lo)])
		var tris: Array = []
		for q in quads:
			tris.append([q[0], q[1], q[2]])
			tris.append([q[0], q[2], q[3]])
		for i in 8:
			tris.append([i, 8 + i, 16 + i])
		for t in tris:
			var p: Array = []
			var out := Vector3.ZERO
			for c in t:
				var one := _box_point(c, Vector3.ONE, 0.3)
				p.append(one)
				out += one
			var clockwise: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(out) < 0.0
			_box_faces.append_array(PackedInt32Array(t if clockwise else [t[0], t[2], t[1]]))
	return _box_faces

static func _box_point(i: int, h: Vector3, cut: float) -> Vector3:
	var p := Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z)
	for other in 3:
		if other != i / 8:
			p[other] -= signf(p[other]) * cut
	return p

## A box of `size` centred on xf.origin (xf may rotate), its edges softened.
func box(xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var least := minf(h.x, minf(h.y, h.z))
	var cut := minf(least * 0.5, 0.075)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var top := color.lightened(0.06)
	var low := color.darkened(0.2)
	for i in 24:
		var axis := i / 8
		var p := _box_point(i, h, cut)
		var n := Vector3.ZERO
		n[axis] = signf(p[axis])
		points.append(p)
		normals.append(n)
		colors.append(color if axis != 1 else (top if p.y > 0.0 else low))
	_part(xf, points, normals, colors, _faces_of_box())

## Shorthand: an axis-aligned box at a position, optionally turned by yaw (radians).
func block(pos: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	box(Transform3D(Basis(Vector3.UP, yaw), pos), size, color)

## A gable roof with its ridge along local X: size.x long, size.y tall, size.z deep. The two slopes swell a little and
## the ridge is round; they take `color`, the gable ends a darker shade.
func gable(xf: Transform3D, size: Vector3, color: Color) -> void:
	var h := size * 0.5
	var line: Array = [] # (z, y) from the front eave over the ridge to the back eave
	for i in 13:
		var t := -1.0 + i / 6.0
		var up := 1.0 - absf(t)
		var swell := sin(PI * minf(up * 1.05, 1.0)) * 0.07 * size.y
		line.append(Vector2(-t * h.z, -h.y + size.y * (up - 0.06 * pow(maxf(0.0, 1.0 - absf(t) * 3.0), 2.0)) + swell))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	for i in line.size():
		var d: Vector2 = (line[mini(i + 1, 12)] - line[maxi(i - 1, 0)]).normalized()
		for s in 2:
			points.append(Vector3(h.x if s == 1 else -h.x, line[i].y, line[i].x))
			normals.append(Vector3(0, -d.x, d.y))
			colors.append(color.darkened(0.08 if i > 6 else 0.0))
		if i > 0:
			var a := i * 2
			corners.append_array([a - 2, a, a + 1, a - 2, a + 1, a - 1])
	for s in 2: # the ends
		var first := points.size()
		for i in line.size():
			points.append(Vector3(h.x if s == 1 else -h.x, line[i].y, line[i].x))
			normals.append(Vector3(1 if s == 1 else -1, 0, 0))
			colors.append(color.darkened(0.25))
			if i > 1:
				corners.append_array([first, first + i, first + i - 1] if s == 0 else [first, first + i - 1, first + i])
	var base := points.size()
	for p in [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)]:
		points.append(p)
		normals.append(Vector3.DOWN)
		colors.append(color.darkened(0.3))
	corners.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	_part(xf, points, normals, colors, corners)

## A cylinder or cone along local Y, centred on xf.origin: bottom radius r0, top radius r1, height h. Round to the eye;
## with three or four sides it is a prism or a pyramid.
func cylinder(xf: Transform3D, r0: float, r1: float, h: float, color: Color, sides: int = 7) -> void:
	var smooth := sides > 4
	if smooth and maxf(r0, r1) > 0.09:
		sides = clampi(ceili(sides * 1.4), 9, 16)
	var c0 := minf(minf(r0 * 0.3, 0.05), h * 0.3)
	var c1 := minf(minf(r1 * 0.3, 0.05), h * 0.3)
	var lean := Vector2(h, r0 - r1).normalized() # outward and up of the side
	var low := color.darkened(0.25)
	# [radius, height, normal outward, normal up, colour]
	var rows: Array = [[0.0, -h * 0.5, 0.0, -1.0, low], [maxf(r0 - c0, 0.0), -h * 0.5, 0.0, -1.0, low], [r0, -h * 0.5 + c0, lean.x, lean.y, color.darkened(0.06)],
		[lerpf(r1, r0, c1 / h), h * 0.5 - c1, lean.x, lean.y, color], [maxf(r1 - c1, 0.0), h * 0.5, 0.0, 1.0, color.lightened(0.05)], [0.0, h * 0.5, 0.0, 1.0, color.lightened(0.05)]]
	if r1 <= 0.03: # a cone: its tip is one soft point
		rows = rows.slice(0, 3) + [[maxf(r0 * 0.12, r1), h * 0.44, lean.x, lean.y, color.lightened(0.04)], [0.0, h * 0.5, 0.0, 1.0, color.lightened(0.05)]]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedInt32Array()
	if smooth:
		for r in rows.size():
			for i in sides:
				var d := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
				points.append(d * float(rows[r][0]) + Vector3(0, rows[r][1], 0))
				normals.append(Vector3(d.x * rows[r][2], rows[r][3], d.z * rows[r][2]))
				colors.append(rows[r][4])
				if r > 0:
					var a := (r - 1) * sides + i
					var b := (r - 1) * sides + (i + 1) % sides
					if float(rows[r - 1][0]) > 0.0:
						corners.append_array([a, b, b + sides])
					if float(rows[r][0]) > 0.0:
						corners.append_array([a, b + sides, a + sides])
	else:
		for r in rows.size() - 1:
			for i in sides:
				var first := points.size()
				var out := Vector3(cos(TAU * (i + 0.5) / sides) * (rows[r][2] + rows[r + 1][2]), rows[r][3] + rows[r + 1][3], sin(TAU * (i + 0.5) / sides) * (rows[r][2] + rows[r + 1][2])).normalized()
				for corner in [[r, i], [r, i + 1], [r + 1, i + 1], [r + 1, i]]:
					points.append(Vector3(cos(TAU * corner[1] / sides) * rows[corner[0]][0], rows[corner[0]][1], sin(TAU * corner[1] / sides) * rows[corner[0]][0]))
					normals.append(out)
					colors.append(rows[corner[0]][4])
				corners.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	_part(xf, points, normals, colors, corners)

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
