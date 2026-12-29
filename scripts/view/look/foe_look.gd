extends RefCounted
## What the special infected carry on their bodies, so each is known at a glance from the high camera: the spitter's
## swollen throat and boils, the looter's hood and sack (empty, then full), the crusher's boulder arms and slabs, the
## spewer's tank with three throats. Original low-poly parts fixed to bones, one mesh a bone, one shared material, made
## once. Rig space: +Y up, +Z front, origin at the bone (arm bones: +Y runs down the arm). View only.
const SoftLook := preload("res://scripts/view/look/soft_look.gd")
const Baked := preload("res://scripts/view/baked.gd")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
## A colour with alpha 0 glows a little by itself (night).
const ACID := Color(0.5, 0.86, 0.07, 0.0)
const ACID_DEEP := Color(0.27, 0.5, 0.05, 0.4)
const HOOD := Color("#4b3431")
const BANDANA := Color("#d8402f")
const SACK := Color("#dcb46c")
const ROPE := Color("#6b4f35")
const ROCK := Color("#75716a")
const RUST := Color("#b5562b")
const IRON := Color("#4a4d4f")
const STRIPE := Color("#f0b92c")
const GLASS := Color("#5b6d63")
## Where a spit leaves the body: [slot worn, place in the space of its bone].
const MOUTHS := {
	"spitter": [["sac", Vector3(0.0, 0.32, 0.34)]],
	"spewer": [["tank", Vector3(0.0, 0.66, 0.1)], ["tank", Vector3(0.36, 0.42, 0.24)], ["tank", Vector3(-0.36, 0.42, 0.24)]],
}
## The part that swells before a spit.
const SWELLS := {"spitter": "sac", "spewer": "tank", "burster": "gut"}
const EMBER := Color(1.0, 0.48, 0.06, 0.0)
const EMBER_DEEP := Color(0.72, 0.2, 0.05, 0.35)
const BONE := Color("#e3d8bd")
const EGG := Color(0.93, 0.5, 0.72, 0.45)
const WOOD := Color("#8a6238")
const FROG := Color("#2f8f8a")
const CHAIN := Color("#8d959a")
static var _made: Dictionary = {}

static func material() -> ShaderMaterial:
	return SoftLook.people()

static func _mesh(key: String, build: Callable) -> Mesh:
	if not _made.has(key):
		_made[key] = Baked.mesh("foe_" + key, _drawn.bind(build))
	return _made[key]

static func _drawn(build: Callable) -> Mesh:
	var kit := MeshKit.new()
	build.call(kit)
	return kit.commit()

static func dress(figure, kind: String) -> void:
	var m := material()
	match kind:
		"spitter":
			figure.dress("sac", "chest", _mesh("sac", _sac), m)
			figure.dress("jaw", "head", _mesh("jaw", _jaw), m)
		"looter":
			figure.dress("hood", "head", _mesh("hood", _hood), m)
			sack(figure, false)
		"crusher":
			figure.dress("slab", "chest", _mesh("slab", _slab), m)
			figure.dress("helm", "head", _mesh("helm", _helm), m)
			for side in ["l", "r"]:
				figure.dress("arm_" + side, "upperarm." + side, _mesh("pad_" + side, _pad.bind(1.0 if side == "l" else -1.0)), m)
				figure.dress("fist_" + side, "lowerarm." + side, _mesh("fist", _fist), m)
		"spewer":
			figure.dress("tank", "chest", _mesh("tank", _tank), m)
			figure.dress("belly", "spine", _mesh("belly", _belly), m)
		"bearer":
			figure.dress("shield", "chest", _mesh("shield", _shield), m)
			figure.dress("pot", "head", _mesh("pot", _pot), m)
		"burster":
			figure.dress("gut", "spine", _mesh("gut", _gut), m)
			figure.dress("fuse", "chest", _mesh("fuse", _embers), m)
		"howler":
			figure.dress("horn", "head", _mesh("horn", _horn), m)
			figure.dress("cape", "chest", _mesh("cape", _cape), m)
		"rammer":
			figure.dress("prow", "head", _mesh("prow", _prow), m)
			figure.dress("hump", "chest", _mesh("hump", _hump), m)
		"mother":
			figure.dress("eggs", "chest", _mesh("eggs", _eggs), m)
			figure.dress("womb", "spine", _mesh("womb", _womb), m)
			figure.dress("crest", "head", _mesh("crest", _crest), m)
		"stomper":
			for side in ["l", "r"]:
				figure.dress("boot_" + side, "lowerleg." + side, _mesh("boot", _boot), m)
			figure.dress("yoke", "chest", _mesh("yoke", _yoke), m)
		"leaper":
			figure.dress("fin", "chest", _mesh("fin", _fin), m)
			figure.dress("eyes", "head", _mesh("frog", _frog), m)
		"dragger":
			figure.dress("coil", "chest", _mesh("coil", _coil), m)
			figure.dress("claw", "lowerarm.r", _mesh("claw", _claw), m)
			figure.dress("visor", "head", _mesh("visor", _visor), m)
		"stoneback":
			figure.dress("brow", "head", _mesh("brow", _brow), m)
			stone(figure, true)
		"warden":
			figure.dress("core", "chest", _mesh("core", _core), m)
			figure.dress("gate", "head", _mesh("gate", _gate), m)
			for side in ["l", "r"]:
				figure.dress("fist_" + side, "lowerarm." + side, _mesh("maul", _maul), m)
			shell(figure, true)

## A thick hide (sim_hides.gd): lumps of rock on both shoulders, so it is seen from far.
static func thick(figure) -> void:
	for side in ["l", "r"]:
		figure.dress("hide_" + side, "upperarm." + side, _mesh("pad_" + side, _pad.bind(1.0 if side == "l" else -1.0)), material())

## The Warden's shell: on its back, chest and shoulders, or gone for a while.
static func shell(figure, on: bool) -> void:
	figure.dress("shell", "chest", _mesh("shell", _carapace) if on else null, material())
	figure.dress("apron", "spine", _mesh("apron", _apron) if on else null, material())
	for side in ["l", "r"]:
		figure.dress("arm_" + side, "upperarm." + side, _mesh("rock_" + side, _boulder.bind(1.0 if side == "l" else -1.0)) if on else null, material())

## The crust of a Stoneback (sim_crust.gd): slabs all over it, or bare once it is broken.
static func stone(figure, on: bool) -> void:
	figure.dress("coat", "chest", _mesh("coat", _coat) if on else null, material())
	figure.dress("apron", "spine", _mesh("apron", _apron) if on else null, material())
	for side in ["l", "r"]:
		figure.dress("arm_" + side, "upperarm." + side, _mesh("rock_" + side, _boulder.bind(1.0 if side == "l" else -1.0)) if on else null, material())

static func sack(figure, full: bool) -> void:
	figure.dress("sack", "chest", _mesh("sack_full", _full) if full else _mesh("sack_empty", _empty), material())

## A lump of a few flat faces.
static func ball(k: MeshKit, at: Vector3, r: Vector3, color: Color, sides: int = 7, rings: int = 4) -> void:
	var xf := Transform3D(Basis.from_scale(r), at)
	for j in rings:
		var a := PI * float(j) / float(rings) - PI * 0.5
		var b := PI * float(j + 1) / float(rings) - PI * 0.5
		var tone := color.darkened(0.16 * (1.0 - float(j) / float(rings - 1)))
		tone.a = color.a
		for i in sides:
			var u := TAU * (float(i) + 0.5 * float(j)) / float(sides)
			var w := TAU * (float(i + 1) + 0.5 * float(j)) / float(sides)
			var p := Vector3(cos(u) * cos(a), sin(a), sin(u) * cos(a))
			var q := Vector3(cos(w) * cos(a), sin(a), sin(w) * cos(a))
			var up := 0.5 * TAU / float(sides)
			var p2 := Vector3(cos(u + up) * cos(b), sin(b), sin(u + up) * cos(b))
			var q2 := Vector3(cos(w + up) * cos(b), sin(b), sin(w + up) * cos(b))
			if j > 0:
				k._tri(xf, q, p, p2, tone)
			if j < rings - 1:
				k._tri(xf, q, p2, q2, tone)

static func _sac(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.1, 0.21), Vector3(0.25, 0.23, 0.22), ACID, 8, 5)         # the throat
	ball(k, Vector3(0, -0.2, 0.12), Vector3(0.29, 0.25, 0.24), ACID_DEEP, 8, 5)   # down to the belly
	for spot in [[-0.17, 0.12, -0.17, 0.13], [0.14, 0.16, -0.18, 0.11], [0.03, -0.02, -0.24, 0.15], [-0.17, -0.18, -0.2, 0.1], [0.2, -0.13, -0.18, 0.11], [0.27, 0.17, 0.02, 0.09], [-0.28, 0.15, 0.04, 0.08]]:
		ball(k, Vector3(spot[0], spot[1], spot[2]), Vector3.ONE * spot[3], ACID, 6, 4)

static func _jaw(k: MeshKit) -> void:
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, -0.02, 0.15)), Vector3(0.24, 0.07, 0.2), Color("#5c6b2a"))
	k.block(Vector3(0, 0.05, 0.185), Vector3(0.17, 0.08, 0.03), Color("#2b2f18"))
	ball(k, Vector3(0.09, 0.3, -0.03), Vector3.ONE * 0.075, ACID, 6, 4)

static func _hood(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.17, -0.04), Vector3(0.25, 0.25, 0.25), HOOD, 7, 5)
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, -0.95), Vector3(0, 0.33, -0.22)), 0.15, 0.03, 0.22, HOOD.darkened(0.1), 6) # its tip hangs back
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.27, 0.15)), Vector3(0.34, 0.07, 0.16), HOOD.lightened(0.1))
	k.block(Vector3(0, 0.17, 0.2), Vector3(0.26, 0.07, 0.05), Color("#e8d9b8")) # eyes between hood and scarf
	for sx in [-1.0, 1.0]:
		k.block(Vector3(sx * 0.07, 0.17, 0.228), Vector3(0.05, 0.05, 0.01), Color("#1d1a18"))
	k.block(Vector3(0, 0.06, 0.07), Vector3(0.44, 0.17, 0.33), BANDANA)
	k.box(Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0, -0.03, 0.225)), Vector3(0.2, 0.2, 0.04), BANDANA.darkened(0.12))
	k.box(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(0.12, 0.02, -0.24)), Vector3(0.08, 0.24, 0.05), BANDANA)

static func _strap(k: MeshKit) -> void:
	k.box(Transform3D(Basis(Vector3.BACK, 0.75), Vector3(0, -0.08, 0.2)), Vector3(0.07, 0.56, 0.03), ROPE)

static func _empty(k: MeshKit) -> void:
	_strap(k)
	# A limp bag over the back.
	k.box(Transform3D(Basis(Vector3.BACK, 0.18), Vector3(-0.05, -0.1, -0.22)), Vector3(0.36, 0.42, 0.06), SACK)
	k.box(Transform3D(Basis(Vector3.BACK, 0.3) * Basis(Vector3.RIGHT, 0.25), Vector3(-0.1, -0.33, -0.25)), Vector3(0.3, 0.16, 0.08), SACK.darkened(0.12))
	k.box(Transform3D(Basis(Vector3.BACK, 0.18), Vector3(-0.09, 0.12, -0.21)), Vector3(0.38, 0.05, 0.08), ROPE)

static func _full(k: MeshKit) -> void:
	_strap(k)
	ball(k, Vector3(0, -0.02, -0.5), Vector3(0.46, 0.44, 0.4), SACK, 8, 5)
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.4, -0.38)), 0.12, 0.2, 0.17, SACK.lightened(0.12), 7)
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.33, -0.42)), 0.14, 0.14, 0.05, ROPE, 7)
	# What it took looks out at the top; a patch in the side.
	k.box(Transform3D(Basis(Vector3.BACK, 0.4), Vector3(0.08, 0.52, -0.33)), Vector3(0.08, 0.3, 0.05), Color("#a9774f"))
	k.box(Transform3D(Basis(Vector3.BACK, -0.35), Vector3(-0.09, 0.5, -0.33)), Vector3(0.12, 0.16, 0.12), Color("#b9c4c8"))
	k.box(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.16, 0.02, -0.86)), Vector3(0.17, 0.17, 0.05), Color("#b5562b"))

static func _slab(k: MeshKit) -> void:
	# A back of broken concrete with bars in it, a road sign and a tyre in front.
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.02, -0.25)), Vector3(0.74, 0.62, 0.2), ROCK)
	k.box(Transform3D(Basis(Vector3.BACK, 0.35), Vector3(0.26, 0.28, -0.24)), Vector3(0.34, 0.26, 0.24), ROCK.darkened(0.12))
	k.box(Transform3D(Basis(Vector3.BACK, -0.45), Vector3(-0.24, 0.26, -0.27)), Vector3(0.36, 0.22, 0.22), ROCK.lightened(0.08))
	for bar in [[-0.3, 0.5, -0.3, 0.3], [-0.1, 0.5, -0.32, -0.12], [0.16, 0.54, -0.3, -0.3], [0.33, 0.48, -0.26, -0.55]]:
		k.cylinder(Transform3D(Basis(Vector3.BACK, bar[3]), Vector3(bar[0], bar[1], bar[2])), 0.022, 0.022, 0.34, RUST, 4)
	k.block(Vector3(0, -0.1, 0.2), Vector3(0.62, 0.42, 0.1), IRON)
	for i in 4:
		k.box(Transform3D(Basis(Vector3.BACK, -0.6), Vector3(-0.21 + 0.14 * i, -0.1, 0.256)), Vector3(0.06, 0.34, 0.02), STRIPE)
	k.block(Vector3(0, -0.34, 0.0), Vector3(0.62, 0.1, 0.46), RUST)

static func _helm(k: MeshKit) -> void:
	# A dented pot with a welded face: two burning eyes that are seen from above.
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.2, -0.02)), 0.25, 0.21, 0.3, IRON.lightened(0.1), 8)
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.38, -0.02)), 0.21, 0.1, 0.08, IRON.lightened(0.18), 8)
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.27, -0.02)), 0.27, 0.27, 0.05, RUST, 8)
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0, 0.12, 0.23)), Vector3(0.36, 0.26, 0.07), RUST.darkened(0.15))
	for sx in [-1.0, 1.0]:
		k.box(Transform3D(Basis(Vector3.RIGHT, -0.3) * Basis(Vector3.BACK, sx * 0.3), Vector3(sx * 0.09, 0.17, 0.262)), Vector3(0.12, 0.07, 0.03), Color(1.0, 0.45, 0.08, 0.0))
		k.cylinder(Transform3D(Basis(Vector3.BACK, -sx * 1.0), Vector3(sx * 0.3, 0.33, 0.0)), 0.07, 0.01, 0.26, Color("#d9cfb6"), 5) # horns of bent pipe

## One big shoulder of rock (`side` 1 left, -1 right).
static func _pad(k: MeshKit, side: float) -> void:
	ball(k, Vector3(0.0, 0.05, 0.06), Vector3(0.24, 0.22, 0.24), ROCK.lightened(0.05), 6, 4)
	k.box(Transform3D(Basis(Vector3.UP, side * 0.5), Vector3(0, 0.2, 0.0)), Vector3(0.24, 0.16, 0.24), RUST.darkened(0.1))

static func _fist(k: MeshKit) -> void:
	k.block(Vector3(0, 0.08, 0), Vector3(0.24, 0.12, 0.24), IRON)
	ball(k, Vector3(0, 0.34, 0.0), Vector3(0.31, 0.3, 0.31), ROCK, 7, 5)
	k.box(Transform3D(Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, 0.4), Vector3(0.04, 0.44, 0.06)), Vector3(0.36, 0.26, 0.34), ROCK.darkened(0.1))
	k.block(Vector3(0, 0.24, 0), Vector3(0.58, 0.07, 0.5), RUST)
	k.cylinder(Transform3D(Basis(Vector3.BACK, 1.1), Vector3(0.26, 0.46, 0.05)), 0.02, 0.02, 0.24, RUST.lightened(0.1), 4)

static func _tank(k: MeshKit) -> void:
	# A drum of acid across the back, iron rings round it, and three throats that rise from it.
	k.cylinder(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.05, -0.36)), 0.29, 0.29, 0.74, ACID, 9)
	for x in [-0.38, -0.13, 0.13, 0.38]:
		k.cylinder(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(x, 0.05, -0.36)), 0.32, 0.32, 0.07, IRON, 9)
	k.block(Vector3(0, -0.05, -0.1), Vector3(0.6, 0.4, 0.14), IRON)
	for row in [[Vector3(0, 0.4, -0.2), Vector3(0, 0.66, 0.05)], [Vector3(0.34, 0.24, -0.16), Vector3(0.36, 0.42, 0.18)], [Vector3(-0.34, 0.24, -0.16), Vector3(-0.36, 0.42, 0.18)]]:
		var a: Vector3 = row[0]
		var b: Vector3 = row[1]
		var way := (b - a).normalized()
		var turn := Basis(Quaternion(Vector3.UP, way))
		k.cylinder(Transform3D(turn, (a + b) * 0.5), 0.11, 0.15, a.distance_to(b) + 0.06, Color("#5f2f4a"), 7)
		k.cylinder(Transform3D(turn, b), 0.19, 0.2, 0.09, Color("#8e4468"), 7)
		k.cylinder(Transform3D(turn, b + way * 0.05), 0.13, 0.13, 0.03, ACID, 7)

static func _belly(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.14, 0.14), Vector3(0.38, 0.32, 0.32), Color("#6d3450"), 8, 5)
	for spot in [[0.16, 0.2, 0.37, 0.09], [-0.14, 0.08, 0.41, 0.11], [0.04, 0.33, 0.35, 0.07]]:
		ball(k, Vector3(spot[0], spot[1], spot[2]), Vector3.ONE * spot[3], ACID, 6, 4)

## A car door before the chest, a road sign nailed on it.
static func _shield(k: MeshKit) -> void:
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0, -0.12, 0.42)), Vector3(0.86, 0.98, 0.09), Color("#5f7f93"))
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.06), Vector3(0, 0.24, 0.47)), Vector3(0.66, 0.24, 0.03), Color("#2c3a42"))
	k.box(Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0, -0.24, 0.49)), Vector3(0.34, 0.34, 0.03), STRIPE)
	k.block(Vector3(0, -0.24, 0.515), Vector3(0.06, 0.24, 0.02), Color("#2a2620"))
	for x in [-0.41, 0.41]:
		k.block(Vector3(x, -0.12, 0.43), Vector3(0.07, 1.02, 0.13), RUST)
	k.block(Vector3(0, 0.38, 0.4), Vector3(0.9, 0.08, 0.14), Color("#a9bcc6"))
	k.block(Vector3(0, -0.1, 0.27), Vector3(0.5, 0.09, 0.2), ROPE)

static func _pot(k: MeshKit) -> void:
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.27, -0.01)), 0.25, 0.17, 0.2, Color("#7b8b93"), 8)
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.18, -0.01)), 0.3, 0.3, 0.04, Color("#5d6a71"), 8)

## A glowing belly far too big for it, in cracked skin.
static func _gut(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.12, 0.16), Vector3(0.4, 0.38, 0.38), EMBER, 9, 5)
	for spot in [[0.0, 0.42, 0.2, 0.16], [0.27, 0.05, 0.4, 0.13], [-0.27, 0.2, 0.36, 0.14], [0.1, -0.16, 0.42, 0.12], [-0.12, -0.05, 0.5, 0.1], [0.3, 0.3, 0.12, 0.13], [-0.34, -0.08, 0.14, 0.13]]:
		ball(k, Vector3(spot[0], spot[1], spot[2]), Vector3.ONE * spot[3], EMBER_DEEP, 6, 4)

static func _embers(k: MeshKit) -> void:
	for spot in [[-0.17, 0.1, -0.19, 0.13], [0.15, 0.16, -0.17, 0.11], [0.02, -0.1, -0.22, 0.14], [0.27, 0.16, 0.03, 0.09]]:
		ball(k, Vector3(spot[0], spot[1], spot[2]), Vector3.ONE * spot[3], EMBER, 6, 4)

## A megaphone for a mouth and long white hair.
static func _horn(k: MeshKit) -> void:
	var out := Basis(Vector3.RIGHT, PI * 0.5 - 0.15)
	k.cylinder(Transform3D(out, Vector3(0, 0.1, 0.34)), 0.09, 0.27, 0.34, Color("#e6e0d0"), 9)
	k.cylinder(Transform3D(out, Vector3(0, 0.125, 0.52)), 0.28, 0.28, 0.04, BANDANA, 9)
	k.cylinder(Transform3D(out, Vector3(0, 0.13, 0.545)), 0.2, 0.2, 0.01, Color("#2a1512"), 9)
	ball(k, Vector3(0, 0.24, -0.06), Vector3(0.24, 0.17, 0.25), Color("#f0ece2"), 7, 4)
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, -0.03, -0.24)), Vector3(0.38, 0.5, 0.08), Color("#dcd6c8"))

static func _cape(k: MeshKit) -> void:
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, -0.2, -0.24)), Vector3(0.62, 0.72, 0.05), BANDANA.darkened(0.25))
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.2, 0)), 0.31, 0.22, 0.12, BANDANA, 8)

## A plough of welded beams with two great horns.
static func _prow(k: MeshKit) -> void:
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.2, -0.02)), 0.25, 0.2, 0.3, Color("#6a4538"), 8)
	k.box(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 0.12, 0.24)), Vector3(0.34, 0.36, 0.34), IRON.lightened(0.15))
	k.box(Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 0.26, 0.26)), Vector3(0.38, 0.06, 0.38), STRIPE)
	for sx in [-1.0, 1.0]:
		k.cylinder(Transform3D(Basis(Vector3.BACK, -sx * 1.25), Vector3(sx * 0.36, 0.26, 0.02)), 0.12, 0.1, 0.34, BONE.darkened(0.15), 6)
		k.cylinder(Transform3D(Basis(Vector3.RIGHT, 1.15) * Basis(Vector3.BACK, -sx * 0.2), Vector3(sx * 0.53, 0.33, 0.24)), 0.1, 0.01, 0.52, BONE, 6)
		k.block(Vector3(sx * 0.13, 0.24, 0.2), Vector3(0.08, 0.06, 0.1), Color(1.0, 0.45, 0.08, 0.0))

static func _hump(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.2, -0.16), Vector3(0.5, 0.38, 0.36), Color("#7a4632"), 8, 5)
	for i in 4:
		k.cylinder(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0.0, 0.52 - 0.16 * i, -0.36 - 0.05 * i)), 0.08, 0.01, 0.3, BONE, 5)
	for sx in [-1.0, 1.0]:
		k.box(Transform3D(Basis(Vector3.BACK, -sx * 0.5), Vector3(sx * 0.4, 0.22, 0.02)), Vector3(0.34, 0.12, 0.42), RUST)
	k.block(Vector3(0, -0.12, 0.2), Vector3(0.56, 0.32, 0.08), IRON)

## Eggs all over her back; something stirs in them.
static func _eggs(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.06, -0.34), Vector3(0.5, 0.52, 0.36), Color("#6b3a58"), 8, 5)
	for spot in [[-0.3, 0.34, -0.42, 0.2], [0.02, 0.5, -0.4, 0.22], [0.32, 0.32, -0.44, 0.2], [-0.42, 0.02, -0.46, 0.19], [-0.12, 0.14, -0.64, 0.22], [0.2, 0.06, -0.62, 0.2], [0.45, -0.02, -0.4, 0.18], [0.0, -0.22, -0.58, 0.21], [-0.28, -0.26, -0.5, 0.17], [0.3, -0.26, -0.5, 0.17]]:
		ball(k, Vector3(spot[0], spot[1], spot[2]), Vector3(1.0, 1.2, 1.0) * spot[3], EGG, 7, 4)

static func _womb(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.1, 0.16), Vector3(0.44, 0.38, 0.36), Color("#83496b"), 8, 5)
	for spot in [[0.16, 0.16, 0.44, 0.12], [-0.14, 0.02, 0.46, 0.13], [0.02, 0.3, 0.4, 0.1]]:
		ball(k, Vector3(spot[0], spot[1], spot[2]), Vector3.ONE * spot[3], EGG, 6, 4)

static func _crest(k: MeshKit) -> void:
	for row in [[0.0, 0.42, 0.0, 0.3], [-0.16, 0.36, 0.5, 0.26], [0.16, 0.36, -0.5, 0.26], [-0.25, 0.24, 1.0, 0.2], [0.25, 0.24, -1.0, 0.2]]:
		k.cylinder(Transform3D(Basis(Vector3.BACK, row[2]), Vector3(row[0], row[1], -0.02)), 0.05, 0.01, row[3], Color("#f1b9d2"), 5)
	for sx in [-1.0, 1.0]:
		k.block(Vector3(sx * 0.09, 0.16, 0.2), Vector3(0.09, 0.07, 0.04), Color(1.0, 0.85, 0.3, 0.0))

## Two blocks of stone and iron for feet: what it stamps with (+Y runs down the leg).
static func _boot(k: MeshKit) -> void:
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.14, 0)), 0.14, 0.2, 0.24, IRON, 7)
	k.block(Vector3(0, 0.3, 0.05), Vector3(0.4, 0.18, 0.5), ROCK)
	k.block(Vector3(0, 0.38, 0.05), Vector3(0.46, 0.07, 0.56), RUST)
	k.block(Vector3(0, 0.24, 0.29), Vector3(0.3, 0.1, 0.08), STRIPE)

static func _yoke(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.14, -0.1), Vector3(0.42, 0.26, 0.3), Color("#8a5a3a"), 8, 5)
	k.box(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.2, -0.06)), Vector3(0.13, 0.98, 0.13), WOOD)
	for sx in [-1.0, 1.0]:
		k.block(Vector3(sx * 0.46, 0.2, -0.06), Vector3(0.12, 0.2, 0.2), IRON)
		k.cylinder(Transform3D(Basis(), Vector3(sx * 0.46, 0.0, -0.06)), 0.05, 0.13, 0.24, ROCK, 6) # stones hang from it

## A row of fins down the back and two great eyes: a frog that jumps.
static func _fin(k: MeshKit) -> void:
	for i in 4:
		k.cylinder(Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0, 0.3 - 0.17 * i, -0.24)), 0.1, 0.01, 0.44 - 0.06 * i, FROG.lightened(0.06 * i), 4)
	for sx in [-1.0, 1.0]:
		k.cylinder(Transform3D(Basis(Vector3.BACK, -sx * 1.1) * Basis(Vector3.RIGHT, -0.5), Vector3(sx * 0.26, 0.16, -0.12)), 0.09, 0.01, 0.36, FROG, 4)

static func _frog(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.13, 0.05), Vector3(0.27, 0.17, 0.26), FROG, 8, 4)
	k.block(Vector3(0, 0.05, 0.28), Vector3(0.36, 0.04, 0.06), Color("#123836"))
	for sx in [-1.0, 1.0]:
		ball(k, Vector3(sx * 0.15, 0.3, 0.12), Vector3.ONE * 0.12, Color(1.0, 0.86, 0.2, 0.0), 7, 5)
		k.block(Vector3(sx * 0.155, 0.31, 0.235), Vector3(0.05, 0.11, 0.02), Color("#1d1a18"))

## Chain round the chest, a hook for a hand and a welder's mask.
static func _coil(k: MeshKit) -> void:
	for row in [[0.12, 0.35, 0.18], [-0.02, 0.38, -0.12], [-0.16, 0.36, 0.1]]:
		k.cylinder(Transform3D(Basis(Vector3.BACK, row[2]), Vector3(0, row[0], 0.0)), row[1], row[1], 0.075, CHAIN if row[2] > 0.0 else CHAIN.darkened(0.22), 9)
	k.box(Transform3D(Basis(Vector3.BACK, -0.7), Vector3(0, 0.02, 0.32)), Vector3(0.11, 0.62, 0.06), CHAIN.darkened(0.1))
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.0, -0.4)), 0.24, 0.24, 0.16, RUST, 8)

static func _claw(k: MeshKit) -> void:
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.22, 0)), 0.1, 0.13, 0.14, IRON, 7)
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.42, 0)), 0.05, 0.05, 0.34, CHAIN, 6)
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, 1.0), Vector3(0, 0.62, 0.12)), 0.055, 0.055, 0.3, CHAIN, 6)
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, 2.5), Vector3(0, 0.58, 0.3)), 0.055, 0.005, 0.3, Color("#d7dde0"), 6)

static func _visor(k: MeshKit) -> void:
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.21, -0.02)), 0.24, 0.21, 0.26, Color("#4b3a63"), 8)
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 0.12, 0.21)), Vector3(0.36, 0.3, 0.07), IRON)
	k.block(Vector3(0, 0.17, 0.255), Vector3(0.26, 0.06, 0.03), Color(0.55, 0.9, 1.0, 0.0))
	k.cylinder(Transform3D(Basis(Vector3.BACK, 0.4), Vector3(0.16, 0.4, -0.04)), 0.05, 0.01, 0.22, RUST, 5)

const SLATE := Color("#66727a")
const MOSS := Color("#6f8a4a")
## What is under the shell: a heart that burns through its ribs.
static func _core(k: MeshKit) -> void:
	ball(k, Vector3(0, 0.02, 0.02), Vector3(0.4, 0.42, 0.34), Color("#5a2f2a"), 9, 5)
	ball(k, Vector3(0, 0.0, 0.2), Vector3(0.22, 0.24, 0.2), EMBER, 8, 5)
	for i in 3:
		for sx in [-1.0, 1.0]:
			k.box(Transform3D(Basis(Vector3.BACK, sx * (0.35 + 0.12 * i)), Vector3(sx * 0.17, 0.2 - 0.17 * i, 0.34)), Vector3(0.3, 0.055, 0.07), BONE)
	for spot in [[0.0, 0.12, -0.34, 0.15], [-0.2, -0.1, -0.3, 0.12], [0.2, -0.08, -0.3, 0.12]]:
		ball(k, Vector3(spot[0], spot[1], spot[2]), Vector3.ONE * spot[3], EMBER_DEEP, 6, 4)

## A portcullis for a face, a crown of broken bars and two eyes of fire.
static func _gate(k: MeshKit) -> void:
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.2, -0.02)), 0.27, 0.23, 0.34, SLATE.darkened(0.2), 8)
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.38, -0.02)), 0.3, 0.3, 0.07, IRON, 8)
	for i in 7:
		var a := TAU * float(i) / 7.0
		k.cylinder(Transform3D(Basis(Vector3(sin(a), 0, -cos(a)), -0.25), Vector3(cos(a) * 0.27, 0.53, sin(a) * 0.27 - 0.02)), 0.045, 0.008, 0.28 + 0.07 * float(i % 2), RUST, 5)
	for x in [-0.13, -0.045, 0.045, 0.13]:
		k.block(Vector3(x, 0.08, 0.25), Vector3(0.035, 0.3, 0.035), IRON.lightened(0.12))
	for sx in [-1.0, 1.0]:
		k.box(Transform3D(Basis(Vector3.BACK, sx * 0.35), Vector3(sx * 0.1, 0.24, 0.235)), Vector3(0.13, 0.07, 0.04), Color(1.0, 0.5, 0.1, 0.0))

## Slabs of the mountain over back, chest and neck, with moss on them.
static func _carapace(k: MeshKit) -> void:
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0, 0.08, -0.33)), Vector3(0.96, 0.86, 0.3), SLATE)
	k.box(Transform3D(Basis(Vector3.BACK, 0.4), Vector3(0.36, 0.4, -0.3)), Vector3(0.5, 0.36, 0.34), SLATE.lightened(0.1))
	k.box(Transform3D(Basis(Vector3.BACK, -0.5), Vector3(-0.36, 0.38, -0.32)), Vector3(0.5, 0.32, 0.36), SLATE.darkened(0.1))
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 0.56, -0.26)), Vector3(0.7, 0.2, 0.42), MOSS)
	k.box(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0.2, 0.02, 0.36)), Vector3(0.42, 0.62, 0.17), SLATE.lightened(0.06))
	k.box(Transform3D(Basis(Vector3.BACK, -0.14), Vector3(-0.21, 0.0, 0.35)), Vector3(0.42, 0.58, 0.18), SLATE.darkened(0.06))
	k.box(Transform3D(Basis(Vector3.BACK, 0.75), Vector3(0, 0.03, 0.45)), Vector3(0.07, 0.86, 0.05), CHAIN)
	k.box(Transform3D(Basis(Vector3.BACK, -0.75), Vector3(0, 0.03, 0.455)), Vector3(0.07, 0.86, 0.05), CHAIN.darkened(0.15))
	k.block(Vector3(0, 0.03, 0.49), Vector3(0.2, 0.24, 0.07), STRIPE.darkened(0.15)) # the lock

## Rough slabs, higher at the back, with a crack that glows a little: there it opens.
static func _coat(k: MeshKit) -> void:
	k.box(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, 0.12, -0.3)), Vector3(0.86, 0.78, 0.3), ROCK)
	k.box(Transform3D(Basis(Vector3.BACK, 0.45), Vector3(0.3, 0.46, -0.28)), Vector3(0.42, 0.34, 0.36), ROCK.lightened(0.14))
	k.box(Transform3D(Basis(Vector3.BACK, -0.35), Vector3(-0.28, 0.5, -0.3)), Vector3(0.44, 0.4, 0.34), ROCK.darkened(0.1))
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0.02, 0.66, -0.34)), Vector3(0.36, 0.3, 0.3), ROCK.lightened(0.06))
	k.box(Transform3D(Basis(Vector3.BACK, 0.16), Vector3(0.21, 0.04, 0.34)), Vector3(0.36, 0.56, 0.16), ROCK.lightened(0.08))
	k.box(Transform3D(Basis(Vector3.BACK, -0.2), Vector3(-0.21, 0.02, 0.33)), Vector3(0.36, 0.52, 0.17), ROCK.darkened(0.05))
	k.box(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0.0, 0.03, 0.36)), Vector3(0.06, 0.5, 0.1), Color(EMBER, 0.2))

static func _brow(k: MeshKit) -> void:
	k.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.36, 0.06)), Vector3(0.44, 0.2, 0.44), ROCK.darkened(0.06))
	k.box(Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.02, 0.48, -0.04)), Vector3(0.28, 0.16, 0.3), ROCK.lightened(0.1))

static func _apron(k: MeshKit) -> void:
	for row in [[0.0, 0.05, 0.36, 0.0], [0.27, 0.02, 0.27, 0.6], [-0.27, 0.02, 0.27, -0.6], [0.0, 0.05, -0.33, 0.0]]:
		k.box(Transform3D(Basis(Vector3.UP, row[3]), Vector3(row[0], row[1], row[2])), Vector3(0.34, 0.42, 0.13), SLATE.darkened(0.05 + 0.1 * absf(row[3])))

static func _boulder(k: MeshKit, side: float) -> void:
	ball(k, Vector3(0.0, 0.04, 0.0), Vector3(0.36, 0.33, 0.36), SLATE.lightened(0.05), 7, 4)
	k.box(Transform3D(Basis(Vector3.UP, side * 0.7), Vector3(0, -0.2, 0.0)), Vector3(0.4, 0.14, 0.38), MOSS.darkened(0.08))
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.26, 0)), 0.22, 0.24, 0.14, IRON, 7)

## A block of the wall for a fist.
static func _maul(k: MeshKit) -> void:
	k.cylinder(Transform3D(Basis(), Vector3(0, 0.08, 0)), 0.16, 0.18, 0.18, IRON, 7)
	k.box(Transform3D(Basis(Vector3.UP, 0.35), Vector3(0, 0.36, 0)), Vector3(0.56, 0.46, 0.56), SLATE)
	k.box(Transform3D(Basis(Vector3.UP, 0.35), Vector3(0, 0.36, 0)), Vector3(0.62, 0.12, 0.62), RUST)
	for sx in [-0.17, 0.17]:
		k.cylinder(Transform3D(Basis(), Vector3(sx, 0.64, 0.06)), 0.06, 0.01, 0.16, BONE, 5)
