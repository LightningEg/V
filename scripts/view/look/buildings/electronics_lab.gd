extends RefCounted
## ELECTRONICS LAB: a turning dish on the roof beside a tall aerial mast, cables between them, glowing screens.
##  L1 a radio bench under a canvas sheet, the dish on a pole.  L2 a metal cabin with a ribbed rust roof.
##  L3 a big dish, a braced mast with a red light, solar panels, lit windows and a larger bench.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var wood: Color = Pal.color("wood")
	var dark: Color = Pal.color("wood_dark")
	var light: Color = Pal.color("wood_light")
	var rust: Color = Pal.color("rust")
	var ink: Color = Pal.color("ink")
	var steel: Color = Pal.color("storage_bluegrey")
	var sheet: Color = Pal.color("concrete_light").darkened(0.3)
	var copper: Color = Pal.color("rust_light")
	var screen := Color("#7fe3c4")
	k.block(Vector3(0, 0.05, 0), Vector3(size.x - 0.1, 0.1, size.y - 0.1), [Color("#7d6a50"), Pal.color("concrete_dark"), Pal.color("concrete").darkened(0.1)][level - 1])
	var w := 2.55
	var d := 1.95
	var room := Vector3(-hx + w * 0.5 + 0.1, 0.1, -hz + d * 0.5 + 0.12)
	var front := room.z + d * 0.5
	var wall := 1.6
	var tilt := 0.2
	var roof := Transform3D(Basis(Vector3.RIGHT, tilt), room + Vector3(0, wall + 0.22, 0))
	if level == 1:
		for sx in [-1.0, 1.0]:
			k.block(room + Vector3(sx * (w * 0.5 - 0.08), 0.8, d * 0.5 - 0.08), Vector3(0.11, 1.6, 0.11), light)
			k.block(room + Vector3(sx * (w * 0.5 - 0.08), 1.0, -d * 0.5 + 0.08), Vector3(0.11, 2.0, 0.11), light)
		k.block(room + Vector3(0, 0.7, -d * 0.5 + 0.08), Vector3(w - 0.2, 1.1, 0.07), wood)
		k.box(roof, Vector3(w + 0.05, 0.06, d + 0.15), Color("#c9b27c"))
		k.box(roof * Transform3D(Basis(), Vector3(0.45, 0.05, 0)), Vector3(0.5, 0.05, d + 0.17), Color("#c9b27c").darkened(0.18))
	else:
		k.block(room + Vector3(0, wall * 0.5, 0), Vector3(w, wall, d), sheet)
		k.box(roof * Transform3D(Basis(), Vector3(0, -0.16, 0)), Vector3(w - 0.06, 0.36, d - 0.06), sheet.darkened(0.1))
		k.block(room + Vector3(0, 0.22, 0), Vector3(w + 0.05, 0.44, d + 0.05), steel.darkened(0.15))
		for sx in [-1.0, 1.0]:
			k.block(room + Vector3(sx * w * 0.5, wall * 0.5, d * 0.5), Vector3(0.12, wall, 0.12), steel)
		k.box(roof, Vector3(w + 0.12, 0.1, d + 0.2), rust)
		for i in 5:
			k.box(roof * Transform3D(Basis(), Vector3(-w * 0.5 + w * 0.25 * i, 0.07, 0)), Vector3(0.09, 0.08, d + 0.22), rust.darkened(0.2))
		# Door, and a window that is all one instrument panel.
		k.block(Vector3(room.x - 0.8, 0.78, front + 0.03), Vector3(0.62, 1.3, 0.08), steel.darkened(0.3))
		k.block(Vector3(room.x + 0.42, 1.08, front + 0.02), Vector3(1.36, 0.66, 0.08), ink)
		panes.block(Vector3(room.x + 0.42, 1.08, front + 0.07), Vector3(1.22, 0.52, 0.03), Color.WHITE)
		for x in [-0.2, 0.2]:
			k.block(Vector3(room.x + 0.42 + x, 1.08, front + 0.09), Vector3(0.05, 0.52, 0.03), ink)
	if level >= 2:
		# A switch cabinet on the back wall.
		k.block(room + Vector3(-0.55, 0.85, -d * 0.5 - 0.02), Vector3(0.7, 0.9, 0.14), steel)
		k.block(room + Vector3(-0.55, 1.05, -d * 0.5 - 0.08), Vector3(0.5, 0.2, 0.06), ink)
	# The dish on its stand: turns while the lab works.
	var dish := MeshKit.new()
	var big: float = [0.62, 0.72, 0.86][level - 1]
	var hub := Vector3(-hx + 1.03, 2.75 if level == 1 else 2.85, room.z - 0.06)
	k.post(Vector3(hub.x, 0.1 if level == 1 else 1.6, hub.z), 0.07, hub.y - (0.1 if level == 1 else 1.6), steel.darkened(0.25), 6)
	if level >= 2:
		k.post(Vector3(hub.x, 1.75, hub.z), 0.26, 0.42, steel, 8)
	_dish(dish, big, Pal.color("cream").darkened(0.24), steel.darkened(0.1), copper)
	# The mast at the right with its aerials.
	var mast := Vector3(hx - 0.42, 0.1, -hz + 0.6)
	var tall: float = [3.2, 3.8, 4.25][level - 1]
	k.block(mast + Vector3(0, 0.1, 0), Vector3(0.6, 0.2, 0.6), ink.lightened(0.15))
	if level < 3:
		k.post(mast, 0.07 if level == 1 else 0.09, tall, light if level == 1 else steel, 6)
	else:
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				_beam(k, mast + Vector3(sx * 0.24, 0.1, sz * 0.24), mast + Vector3(sx * 0.07, tall, sz * 0.07), 0.06, steel)
		for i in 4:
			var y: float = [0.7, 1.9, tall - 1.0, tall - 0.3][i] # the two upper plates carry the aerials
			var side := 0.52 - 0.34 * y / tall
			k.block(mast + Vector3(0, y, 0), Vector3(side, 0.09, side), rust if i % 2 == 0 else steel)
	# Fishbone aerials: a boom with rods that get shorter toward its tip.
	_aerial(k, mast + Vector3(0, tall - 0.3, 0), Vector3(-1, 0, 0), 1.05, 5, copper.darkened(0.1), ink)
	if level >= 2:
		_aerial(k, mast + Vector3(0, tall - 1.0, 0), Vector3(0, 0, 1), 0.95, 3, steel.lightened(0.15), ink)
	# Cables sag from the mast to the roof.
	for i in mini(level, 2):
		var from := mast + Vector3(-0.05, tall - 1.35 - 0.3 * i, 0)
		var to := Vector3(room.x + w * 0.5 - 0.1, 1.95 - 0.1 * i, room.z + 0.1 + 0.3 * i)
		var low := (from + to) * 0.5 + Vector3(0, -0.22, 0)
		_beam(k, from, low, 0.04, ink)
		_beam(k, low, to, 0.04, ink)
	if level >= 3:
		# Sun panels on the free half of the roof.
		for i in 2:
			var at := roof * Transform3D(Basis(), Vector3(0.5 + 0.02, 0.2, -0.46 + 0.86 * i))
			k.box(at, Vector3(1.2, 0.06, 0.76), steel.lightened(0.25))
			k.box(at * Transform3D(Basis(), Vector3(0, 0.03, 0)), Vector3(1.1, 0.05, 0.66), Color("#23405c"))
			k.box(at * Transform3D(Basis(), Vector3(0, 0.06, 0)), Vector3(0.04, 0.04, 0.66), steel.lightened(0.25))
	# The bench at the front: screens, circuit boards, a coil.
	var bench := Vector3(hx - 0.92, 0.1, hz - 0.5)
	k.block(bench + Vector3(0, 0.66, 0), Vector3(1.54, 0.08, 0.66), light if level == 1 else steel)
	for sx in [-0.68, 0.68]:
		k.block(bench + Vector3(sx, 0.31, 0), Vector3(0.08, 0.62, 0.56), wood if level == 1 else steel.darkened(0.3))
	for i in (2 if level >= 3 else 1):
		var tv := Transform3D(Basis(Vector3.RIGHT, -0.35), bench + Vector3(-0.44 + 0.58 * i, 0.95, -0.12))
		k.box(tv, Vector3(0.56, 0.46, 0.3), ink.lightened(0.08))
		glow.box(tv * Transform3D(Basis(), Vector3(0, 0, 0.16)), Vector3(0.44, 0.34, 0.03), screen if i == 0 else Color("#ffc05a"))
	for i in 3:
		k.block(bench + Vector3((0.0 if level < 3 else -0.6) + 0.22 * i, 0.73, 0.2), Vector3(0.19, 0.06, 0.2), Color("#3f7a4d").darkened(0.1 * i))
	k.block(bench + Vector3(0.57, 0.8, 0.06), Vector3(0.3, 0.2, 0.3), rust)
	k.cylinder(Transform3D(Basis(), bench + Vector3(0.57, 1.0, 0.06)), 0.1, 0.1, 0.24, copper, 7)
	# A drum of cable by the wall.
	var drum := Vector3(-0.38, 0.52, hz - 0.5)
	var side := Basis(Vector3.RIGHT, PI * 0.5)
	k.cylinder(Transform3D(side, drum), 0.27, 0.27, 0.5, copper.darkened(0.15), 8)
	for sz in [-0.27, 0.27]:
		k.cylinder(Transform3D(side, drum + Vector3(0, 0, sz)), 0.42, 0.42, 0.08, light, 8)
	k.cylinder(Transform3D(side, drum + Vector3(0, 0, 0.32)), 0.1, 0.1, 0.04, dark, 6)
	glow.block(mast + Vector3(0, tall + 0.06, 0), Vector3(0.14, 0.14, 0.14), Color("#ff5a3c"))
	return {"height": tall + 0.2, "work": Vector3(0.9, 0.9, hz - 0.35), "spin": {"kit": dish, "at": hub, "axis": Vector3.UP, "speed": 0.7}}

## An open bowl looking up and forward, with a feed on three arms; its foot is the origin, it turns about Y.
static func _dish(k: MeshKit, radius: float, face: Color, back: Color, feed: Color) -> void:
	var xf := Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0, 0.22, 0.1))
	k.block(Vector3(0, 0.08, 0), Vector3(0.2, 0.24, 0.2), back.darkened(0.3))
	var sides := 10
	var rings := [[0.12, 0.0], [radius * 0.62, radius * 0.14], [radius, radius * 0.42]]
	for i in sides:
		var a := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
		var b := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
		var lift := Vector3(0, 0.05, 0)
		k._tri(xf, lift, b * 0.12 + lift, a * 0.12 + lift, face.darkened(0.1))
		for n in 2:
			var low := Vector3(0, rings[n][1], 0)
			var high := Vector3(0, rings[n + 1][1], 0)
			var r0: float = rings[n][0]
			var r1: float = rings[n + 1][0]
			k._quad(xf, a * r0 + low + lift, b * r0 + low + lift, b * r1 + high + lift, a * r1 + high + lift, face.darkened(0.1 - 0.1 * n))
			k._quad(xf, b * r0 + low, a * r0 + low, a * r1 + high, b * r1 + high, back)
		var rim := Vector3(0, rings[2][1], 0)
		k._quad(xf, b * radius + rim, a * radius + rim, a * radius + rim + lift, b * radius + rim + lift, back.darkened(0.2))
	k.count += 1
	var tip := Vector3(0, radius * 0.95, 0)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		_beam(k, xf * (Vector3(cos(a), 0.0, sin(a)) * radius * 0.8 + Vector3(0, radius * 0.3, 0)), xf * tip, 0.035, back.darkened(0.3))
	k.box(xf * Transform3D(Basis(), tip), Vector3(0.14, 0.18, 0.14), feed)

static func _aerial(k: MeshKit, at: Vector3, along: Vector3, length: float, rods: int, color: Color, boom: Color) -> void:
	_beam(k, at - along * 0.2, at + along * length, 0.05, boom)
	for i in rods:
		k.block(at + along * (length - 0.05) * (1.0 - float(i) / rods), Vector3(0.05, 0.3 + 0.1 * i, 0.05), color)

static func _beam(k: MeshKit, a: Vector3, b: Vector3, thick: float, color: Color) -> void:
	var d := b - a
	k.box(Transform3D(Basis.looking_at(d, Vector3.RIGHT if absf(d.normalized().y) > 0.95 else Vector3.UP), (a + b) * 0.5), Vector3(thick, thick, d.length()), color)
