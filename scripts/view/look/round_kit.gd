extends RefCounted
## ROUND KIT: rounded parts with smooth shading for buildings drawn in code (owner: "rounded, functional over pretty").
## Every helper adds to a MeshKit, next to its flat parts, so a building stays one mesh and one draw call.
## Triangles: soft box 108, beam 50-80, trunk 200, tyre 170, gear 280, saw 400, heap 250. A building: under 6000.
## Usage: Round.box(k, Transform3D(Basis(), at), Vector3(1, 1, 1), 0.1, Round.paint("#4f7a45"))
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")

## A colour about as it is seen on the screen (written straight into a mesh it would come out much paler).
static func paint(hex: String) -> Color:
	var c := Color(hex)
	return Color(pow(c.r, 1.5), pow(c.g, 1.5), pow(c.b, 1.5))

## Puts a part in place. Faces may be given in any order round: they are turned to look along their normals.
static func _put(k: MeshKit, xf: Transform3D, points: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, corners: PackedInt32Array) -> void:
	var lean := xf.basis.inverse().transposed()
	var turn := k.frame.basis.orthonormalized()
	for i in points.size():
		var p := xf * points[i]
		var n := (lean * normals[i]).normalized()
		# Soft shade: undersides and what stands near the ground are darker, tops a touch lighter.
		var shade := 1.0 + 0.07 * n.y if n.y > 0.0 else 1.0 + 0.32 * n.y
		if k.grounded:
			shade *= lerpf(0.8, 1.0, smoothstep(0.0, 0.45, p.y)) if n.y < 0.7 else 1.0
		var c := colors[i]
		colors[i] = Color(minf(c.r * shade, 1.0), minf(c.g * shade, 1.0), minf(c.b * shade, 1.0))
		points[i] = k.frame * p
		normals[i] = turn * n
	var kept := PackedInt32Array()
	for i in range(0, corners.size(), 3):
		var a := corners[i]
		var b := corners[i + 1]
		var c := corners[i + 2]
		var across := (points[b] - points[a]).cross(points[c] - points[a])
		if across.length_squared() < 1e-13:
			continue # a corner of a cone or a colour edge: no face
		# Godot's front faces go clockwise.
		if across.dot(normals[a] + normals[b] + normals[c]) > 0.0:
			kept.append_array([a, c, b])
		else:
			kept.append_array([a, b, c])
	k.smooth(points, normals, colors, kept)

## Two triangles for every field of a net of `rows` by `wide` points; `closed` = the last column meets the first.
static func _net(rows: int, wide: int, closed: bool, first: int = 0) -> PackedInt32Array:
	var out := PackedInt32Array()
	for r in rows - 1:
		for c in (wide if closed else wide - 1):
			var a := first + r * wide + c
			var b := first + r * wide + (c + 1) % wide
			out.append_array([a, b, b + wide, a, b + wide, a + wide])
	return out

## Where a part that stands along local Y goes when it should start at `at` and point along `d`.
static func along(at: Vector3, d: Vector3) -> Transform3D:
	var up := d.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(side, up, side.cross(up)), at)

# --- boxes ----------------------------------------------------------------------------------------
## A box with soft edges, centred on xf.origin.
static func box(k: MeshKit, xf: Transform3D, size: Vector3, radius: float, color: Color) -> void:
	var h := size * 0.5
	var r := minf(radius, minf(h.x, minf(h.y, h.z)) * 0.98)
	var inner := h - Vector3(r, r, r)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var corners := PackedInt32Array()
	for face in 6:
		var axis := face / 2
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var first := points.size()
		for i in 4:
			for j in 4:
				var p := Vector3.ZERO
				p[axis] = h[axis] if face % 2 == 0 else -h[axis]
				p[u] = [-h[u], -inner[u], inner[u], h[u]][i]
				p[v] = [-h[v], -inner[v], inner[v], h[v]][j]
				var core := p.clamp(-inner, inner)
				var n := (p - core).normalized()
				points.append(core + n * r)
				normals.append(n)
		corners.append_array(_net(4, 4, false, first))
	_put(k, xf, points, normals, _one(color, points.size()), corners)

## Shorthand: an upright soft box at a place, turned by yaw.
static func block(k: MeshKit, at: Vector3, size: Vector3, radius: float, color: Color, yaw: float = 0.0) -> void:
	box(k, Transform3D(Basis(Vector3.UP, yaw), at), size, radius, color)

## A soft square bar from a to b.
static func bar(k: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var d := b - a
	box(k, Transform3D(along(Vector3.ZERO, d).basis, (a + b) * 0.5), Vector3(thick, d.length(), thick), thick * 0.3, color)

static func _one(color: Color, many: int) -> PackedColorArray:
	var out := PackedColorArray()
	out.resize(many)
	out.fill(color)
	return out

# --- things turned on a lathe ---------------------------------------------------------------------
## Turns an outline round local Y. `outline` = [radius, height] from the bottom (middle outward) to the top; the same
## point twice makes a sharp edge there. `colors` = one Color, or one for every point of the outline.
static func lathe(k: MeshKit, xf: Transform3D, outline: Array, colors: Variant, sides: int = 12) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	for i in outline.size():
		var n := Vector2.ZERO
		for j in [i - 1, i]: # the pieces before and after this point
			if j >= 0 and j + 1 < outline.size():
				var d := Vector2(outline[j + 1][0] - outline[j][0], outline[j + 1][1] - outline[j][1])
				if d.length() > 0.0001:
					n += Vector2(d.y, -d.x).normalized()
		n = n.normalized()
		for s in sides:
			var a := TAU * s / sides
			points.append(Vector3(cos(a) * outline[i][0], outline[i][1], sin(a) * outline[i][0]))
			normals.append(Vector3(cos(a) * n.x, n.y, sin(a) * n.x))
			tints.append(colors[i] if colors is Array else colors)
	_put(k, xf, points, normals, tints, _net(outline.size(), sides, true))

## A round beam from a to b with rounded ends.
static func beam(k: MeshKit, a: Vector3, b: Vector3, radius: float, color: Color, sides: int = 8) -> void:
	var l := (b - a).length()
	var e := minf(radius * 0.55, l * 0.4)
	lathe(k, along(a, b - a), [[0.0, 0.0], [radius * 0.62, e * 0.2], [radius, e], [radius, l - e], [radius * 0.62, l - e * 0.2], [0.0, l]], color, sides)

## A log from a to b: bark round it, year rings on both sawn ends.
static func trunk(k: MeshKit, a: Vector3, b: Vector3, radius: float, bark: Color, wood: Color, sides: int = 10) -> void:
	var l := (b - a).length()
	var ring := wood.darkened(0.38)
	var out: Array = []
	var tint: Array = []
	for row in [[0.0, ring], [0.36, wood], [0.36, ring], [0.50, ring], [0.50, wood], [0.80, wood], [0.80, bark.darkened(0.2)]]:
		out.append([radius * row[0], 0.0])
		tint.append(row[1])
	out.append([radius, 0.05])
	tint.append(bark)
	for i in range(out.size() - 1, -1, -1):
		out.append([out[i][0], l - out[i][1]])
		tint.append(tint[i])
	lathe(k, along(a, b - a), out, tint, sides)

## A drum with two raised hoops, standing on xf.origin.
static func barrel(k: MeshKit, xf: Transform3D, radius: float, tall: float, color: Color, lid: Color) -> void:
	var r := radius
	var out: Array = [[r * 0.92, 0.0], [r, 0.03]]
	for y in [0.34, 0.67]:
		out.append_array([[r, tall * y - 0.035], [r * 1.07, tall * y], [r, tall * y + 0.035]])
	out.append_array([[r, tall - 0.03], [r * 0.95, tall], [r * 0.86, tall], [r * 0.86, tall], [r * 0.82, tall - 0.03], [0.0, tall - 0.03]])
	var tint: Array = []
	for i in out.size():
		tint.append(lid if i >= out.size() - 3 else color)
	lathe(k, xf, out, tint, 10)

## A tyre lying flat round local Y, with its steel rim (or a dark hole when `rim` is clear).
static func tyre(k: MeshKit, xf: Transform3D, radius: float, wide: float, rubber: Color, rim: Color) -> void:
	var h := wide * 0.5
	var r := radius
	var out: Array = [[r * 0.5, -h * 0.5], [r * 0.72, -h], [r * 0.99, -h * 0.5], [r * 0.99, h * 0.5], [r * 0.72, h], [r * 0.5, h * 0.5]]
	lathe(k, xf, out, rubber, 12)
	var hole := rubber.darkened(0.6)
	var plate := rim if rim.a > 0.5 else hole
	var hub := rim.darkened(0.45) if rim.a > 0.5 else hole
	for turn in [xf, xf * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)]:
		lathe(k, turn, [[r * 0.54, h * 0.62], [r * 0.2, h * 0.4], [r * 0.2, h * 0.4], [0.0, h * 0.45]], [plate, plate, hub, hub], 9)

# --- flat shapes with thickness -------------------------------------------------------------------
## Pulls an outline (XY, counter-clockwise) along local Z, `deep` in all, with soft rims (`soft` 0 = plain
## rims, a third of the triangles). Corners sharper than about 40 degrees stay corners, the others are smooth.
static func slab(k: MeshKit, xf: Transform3D, outline: PackedVector2Array, deep: float, soft: float, color: Color) -> void:
	var many := outline.size()
	var rim: Array = [] # [point of the outline, normal, inset point]
	var starts := PackedInt32Array()
	var inset := PackedVector2Array()
	for i in many:
		var p := outline[i]
		var before := (p - outline[(i + many - 1) % many]).normalized()
		var after := (outline[(i + 1) % many] - p).normalized()
		var n0 := Vector2(before.y, -before.x)
		var n1 := Vector2(after.y, -after.x)
		var n := (n0 + n1).normalized()
		var inside := p - n * soft / maxf(n.dot(n0), 0.4)
		inset.append(inside)
		starts.append(rim.size())
		if n0.dot(n1) > 0.76:
			rim.append([p, n, inside])
		else:
			rim.append([p, n0, inside])
			rim.append([p, n1, inside])
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var h := deep * 0.5
	for row in 4: # end, side, side, end
		var end := row == 0 or row == 3
		var z: float = [-h, -h + soft, h - soft, h][row]
		for r in rim:
			var p: Vector2 = r[2] if end else r[0]
			points.append(Vector3(p.x, p.y, z))
			normals.append(Vector3(0, 0, signf(z)) if end else Vector3(r[1].x, r[1].y, 0))
	var corners := _net(4, rim.size(), true) if soft > 0.0 else _net(2, rim.size(), true, rim.size())
	var flat := Geometry2D.triangulate_polygon(inset)
	for i in flat:
		corners.append(starts[i])
	for i in flat:
		corners.append(rim.size() * 3 + starts[i])
	_put(k, xf, points, normals, _one(color, points.size()), corners)

## The outline of a rectangle with round corners.
static func rounded(size: Vector2, radius: float, steps: int = 3) -> PackedVector2Array:
	var out := PackedVector2Array()
	var h := size * 0.5 - Vector2(radius, radius)
	for c in 4:
		var mid := Vector2(h.x if c in [0, 3] else -h.x, h.y if c < 2 else -h.y)
		for i in steps + 1:
			out.append(mid + Vector2.from_angle(PI * 0.5 * (c + float(i) / steps)) * radius)
	return out

## The ground a yard stands on: a low slab with round corners, its top at `tall`.
static func pad(k: MeshKit, size: Vector2, tall: float, radius: float, color: Color) -> void:
	slab(k, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, tall * 0.5, 0)), rounded(size, radius, 5), tall, tall * 0.45, color)

## A gear lying round local Z.
static func gear(k: MeshKit, xf: Transform3D, radius: float, wide: float, teeth: int, color: Color) -> void:
	var out := PackedVector2Array()
	for i in teeth:
		for step in [[0.0, 0.78], [0.42, 0.78], [0.54, 1.0], [0.88, 1.0]]:
			out.append(Vector2.from_angle(TAU * (i + step[0]) / teeth) * radius * step[1])
	slab(k, xf, out, wide, 0.0, color)
	var hole := color.darkened(0.65)
	for turn in [Basis(Vector3.RIGHT, PI * 0.5), Basis(Vector3.RIGHT, -PI * 0.5)]:
		lathe(k, xf * Transform3D(turn, Vector3.ZERO), [[radius * 0.44, wide * 0.45], [radius * 0.38, wide * 0.62], [radius * 0.22, wide * 0.62], [radius * 0.22, wide * 0.62], [0.0, wide * 0.6]], [color.lightened(0.1), color.lightened(0.1), color.lightened(0.1), hole, hole], 9)

## A round saw blade across local Z: slanted teeth, a painted ring and holes, so one sees it turn.
static func saw(k: MeshKit, radius: float, wide: float, teeth: int, steel: Color, ring: Color, hole: Color) -> void:
	var out := PackedVector2Array()
	for i in teeth:
		out.append(Vector2.from_angle(TAU * i / teeth) * radius * 0.84)
		out.append(Vector2.from_angle(TAU * (i + 0.72) / teeth) * radius)
		out.append(Vector2.from_angle(TAU * (i + 0.86) / teeth) * radius)
	slab(k, Transform3D(), out, wide, 0.0, steel)
	var up := wide * 0.5
	for turn in [Basis(Vector3.RIGHT, PI * 0.5), Basis(Vector3.RIGHT, -PI * 0.5)]:
		lathe(k, Transform3D(turn, Vector3.ZERO), [[radius * 0.60, up + 0.006], [radius * 0.42, up + 0.006]], ring, 18)
		lathe(k, Transform3D(turn, Vector3.ZERO), [[radius * 0.16, up], [radius * 0.13, up + 0.05], [0.0, up + 0.05]], hole, 9)
		for i in 4:
			lathe(k, Transform3D(turn, Vector3.ZERO) * Transform3D(Basis(), Vector3(cos(PI * 0.5 * i), 0, sin(PI * 0.5 * i)) * radius * 0.51), [[radius * 0.13, up + 0.012], [0.0, up + 0.012]], hole, 7)

## A soft arched roof, ridge along local X: size = length, rise, depth. It stands on xf.origin (the lower edge) and is
## laid in `strips`, every other one in the second colour and a little higher.
static func roof(k: MeshKit, xf: Transform3D, size: Vector3, thick: float, color: Color, second: Color, strips: int = 5) -> void:
	var steps := 6
	var out := PackedVector2Array()
	for side in 2:
		for i in steps + 1:
			var a := PI * (0.10 + 0.80 * (float(i) / steps if side == 0 else 1.0 - float(i) / steps))
			var low := thick * side
			out.append(Vector2(cos(a) / cos(PI * 0.1) * (size.z * 0.5 - low * 0.35), (sin(a) - sin(PI * 0.1)) / (1.0 - sin(PI * 0.1)) * (size.y - low) - (thick * 0.5 if side == 1 and i in [0, steps] else 0.0)))
	var wide := size.x / strips
	for i in strips:
		var at := Vector3(-size.x * 0.5 + wide * (i + 0.5), 0.0 if i % 2 == 0 else 0.03, 0)
		slab(k, xf * Transform3D(Basis(Vector3.UP, PI * 0.5), at), out, wide * 1.02, 0.0, color if i % 2 == 0 else second)

# --- tubes and heaps ------------------------------------------------------------------------------
## A pipe or cable through points; open = its ends are dark holes.
static func tube(k: MeshKit, path: Array, radius: float, color: Color, sides: int = 7, open: bool = false) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tints := PackedColorArray()
	var side := Vector3.ZERO
	for i in path.size():
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		side = along(Vector3.ZERO, d).basis.x if i == 0 else (side - d * side.dot(d)).normalized()
		var other := d.cross(side)
		for s in sides:
			var n := side * cos(TAU * s / sides) + other * sin(TAU * s / sides)
			points.append(path[i] + n * radius)
			normals.append(n)
			tints.append(color)
	var corners := _net(path.size(), sides, true)
	for end in [0, path.size() - 1]:
		var out: Vector3 = (path[0] - path[1]).normalized() if end == 0 else (path[end] - path[end - 1]).normalized()
		var first := points.size()
		for s in sides:
			points.append(points[end * sides + s])
			normals.append(out)
			tints.append(color.darkened(0.7) if open else color)
			if s > 1:
				corners.append_array([first, first + s - 1, first + s])
	_put(k, Transform3D.IDENTITY, points, normals, tints, corners)

## A smooth unevenness, the same every time: about -1..1 for a direction.
static func _bump(p: Vector3, salt: float) -> float:
	return (sin(p.x * 3.7 + salt * 1.3 + p.y * 1.9) + sin(p.y * 4.3 + salt * 2.1 + p.z * 2.3) + sin(p.z * 4.1 + salt * 0.7 + p.x * 2.9)) / 3.0

## How high a heap is (0..1) this far out from its middle (0..1).
static func heap_height(out: float) -> float:
	return 0.5 + 0.5 * cos(PI * pow(out, 1.25))

## A heap on the ground: `half` = half its width and depth, round on top, running out softly.
static func pile(k: MeshKit, at: Vector3, half: Vector2, tall: float, color: Color, top: Color, salt: float, lump: float = 0.16, sides: int = 16, rows: int = 7) -> void:
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	for r in rows + 1:
		var out := 1.0 - float(r) / rows
		for s in sides:
			var b := TAU * (s + 0.5 * (r % 2)) / sides
			var d := Vector3(cos(b) * out, 0, sin(b) * out)
			var up := _bump(d * 1.6, salt)
			var y := heap_height(out)
			var wide := 1.0 + lump * 0.6 * up
			points.append(at + Vector3(d.x * half.x * wide, tall * y * (1.0 + lump * up), d.z * half.y * wide))
			tints.append(color.lerp(top, clampf(y + 0.35 * up, 0.0, 1.0)))
	_soft(k, points, tints, _net(rows + 1, sides, true), at)

## Normals for an uneven skin: at every point the mean of the faces round it. `inside` = a point it goes round.
static func _soft(k: MeshKit, points: PackedVector3Array, tints: PackedColorArray, corners: PackedInt32Array, inside: Vector3) -> void:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	var sums := {}
	for i in range(0, corners.size(), 3):
		var a := points[corners[i]]
		var n := (points[corners[i + 1]] - a).cross(points[corners[i + 2]] - a)
		if n.dot(a - inside) < 0.0:
			n = -n
		for j in 3: # points on the same spot (the tip) share their normal
			var spot := points[corners[i + j]].snappedf(0.001)
			sums[spot] = sums.get(spot, Vector3.ZERO) + n
	for i in points.size():
		var n: Vector3 = sums.get(points[i].snappedf(0.001), Vector3.UP)
		normals[i] = n.normalized() if n.length_squared() > 1e-12 else Vector3.UP
	_put(k, Transform3D.IDENTITY, points, normals, tints, corners)
