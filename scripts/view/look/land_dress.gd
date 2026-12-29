extends RefCounted
## What lies about on each kind of land (owner, 2026-12-23: "rethink and polish the different lands"): fallen logs and
## toadstools in the woods, tyres and rusty plates between the scrap, hay and old fence on farmland, flat stones on
## open land. One batch (MultiMesh) for each thing on each land, so only what is in the picture is drawn. Looks only: nothing here blocks, and a thing gives
## way to a building. All shapes are original, made in code.
const MeshKit = preload("res://scripts/view/look/mesh_kit.gd")
const Round = preload("res://scripts/view/look/round_kit.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Baked = preload("res://scripts/view/baked.gd")
const THINGS := {"forest": ["log", "toadstool"], "scrap": ["tyre", "plate"], "farm": ["hay", "fence"], "open": ["slab", "cairn"]}
const EACH := 5
const EDGE := 2.4
const BARK := Color("#6d4f36")
const RUST := Color("#6e4a38")
const HAY := Color("#d3b25c")
const STONE := Color("#9a968a")
static var _meshes := {}
var root: Node3D
var _at := -1
## thing and land -> [[place, cell]] in the order of its batch.
var _places := {}

## Anew for the land of this run.
func build(world) -> void:
	if root != null:
		root.free()
	root = Node3D.new()
	root.name = "LandDress"
	world.add_child(root)
	_places = {}
	_at = -1
	var town = world.settlement
	var rng := RandomNumberGenerator.new()
	for s in Valley.all_sections():
		if s == town.land.HQ:
			continue
		rng.seed = hash([town.land.number, "dress", s])
		var rect: Rect2 = Valley.section_rect(s).grow(-EDGE)
		for thing in THINGS.get(town.land.type_of(s), []):
			var batch := "%s_%d_%d" % [thing, s.x, s.y]
			_places[batch] = []
			for i in EACH:
				var p := Vector3(rng.randf_range(rect.position.x, rect.end.x), 0.03, rng.randf_range(rect.position.y, rect.end.y))
				var size := rng.randf_range(0.8, 1.2)
				_places[batch].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), p), town.cell_at(p)])
	for thing in _places:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _mesh(thing.get_slice("_", 0))
		var land: Rect2 = Valley.section_rect(Vector2i(int(thing.get_slice("_", 1)), int(thing.get_slice("_", 2))))
		many.custom_aabb = AABB(Vector3(land.position.x, 0, land.position.y), Vector3(land.size.x, 1.2, land.size.y))
		many.instance_count = _places[thing].size()
		var view := MultiMeshInstance3D.new()
		view.name = thing
		view.multimesh = many
		view.material_override = MeshKit.material()
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		load("res://scripts/view/building_model.gd").of_land(view)
		root.add_child(view)
	refresh(world)

## Nothing lies where a building stands or is being built, or on a special place.
func refresh(world) -> void:
	var town = world.settlement
	if root == null or town.revision == _at:
		return
	_at = town.revision
	var taken := {}
	for b in town.buildings + town.sites:
		for cell in b["cells"]:
			taken[cell] = true
	for cell in town.land.blocked_cells():
		taken[cell] = true
	for thing in _places:
		var many: MultiMesh = root.get_node(thing).multimesh
		for i in _places[thing].size():
			var row: Array = _places[thing][i]
			many.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -5, 0)) if taken.has(row[1]) or town.paved.has(row[1]) else row[0])

static func _mesh(thing: String) -> Mesh:
	if not _meshes.has(thing):
		_meshes[thing] = Baked.mesh("dress_" + thing, _draw.bind(thing))
	return _meshes[thing]

static func _draw(thing: String) -> Mesh:
	var k := MeshKit.new()
	match thing:
		"log":
			k.log_x(Vector3(0, 0.14, 0), 0.15, 1.25, BARK, 0.2)
			k.log_x(Vector3(0.66, 0.14, -0.13), 0.12, 0.04, Color("#c9a878"), 0.2)
			k.log_x(Vector3(-0.1, 0.22, 0.12), 0.05, 0.4, BARK.lightened(0.05), 1.1)
			for x in [-0.35, 0.05, 0.35]:
				k.block(Vector3(x, 0.28, -x * 0.2), Vector3(0.22, 0.04, 0.16), Color("#6f9a4b"), x)
		"toadstool":
			for row in [[Vector3(0, 0, 0), 1.0], [Vector3(0.2, 0, 0.12), 0.7], [Vector3(-0.14, 0, 0.18), 0.55]]:
				k.post(row[0], 0.045 * row[1], 0.18 * row[1], Color("#eadfc6"), 5)
				k.cylinder(Transform3D(Basis(), row[0] + Vector3(0, 0.23 * row[1], 0)), 0.15 * row[1], 0.04 * row[1], 0.11 * row[1], Color("#c8543f"), 7)
		"tyre":
			Round.tyre(k, Transform3D(Basis(), Vector3(0, 0.12, 0)), 0.4, 0.24, Round.paint("#474747"), Color(0, 0, 0, 0))
		"plate":
			k.box(Transform3D(Basis.from_euler(Vector3(0.06, 0.3, 0.04)), Vector3(0, 0.05, 0)), Vector3(0.9, 0.04, 0.6), RUST)
			k.box(Transform3D(Basis.from_euler(Vector3(-0.1, 1.2, 0.12)), Vector3(0.35, 0.1, 0.2)), Vector3(0.55, 0.04, 0.34), Color("#5f6466"))
			k.log_x(Vector3(-0.35, 0.08, 0.35), 0.05, 0.8, Color("#6f5648"), 0.6)
		"hay":
			k.log_x(Vector3(0, 0.3, 0), 0.32, 0.62, HAY, 0.3)
			k.block(Vector3(0.05, 0.03, 0.42), Vector3(0.9, 0.05, 0.4), HAY.darkened(0.12), 0.2)
		"fence":
			for x in [-0.8, 0.0, 0.8]:
				k.post(Vector3(x, 0, 0), 0.055, 0.62 - 0.1 * absf(x), Color("#8c6b48"), 5)
			k.box(Transform3D(Basis.from_euler(Vector3(0, 0, 0.05)), Vector3(-0.1, 0.42, 0)), Vector3(1.6, 0.09, 0.05), Color("#9a7850"))
			k.box(Transform3D(Basis.from_euler(Vector3(0, 0, -0.16)), Vector3(0.35, 0.2, 0)), Vector3(1.0, 0.09, 0.05), Color("#9a7850"))
		"slab":
			for row in [[Vector3(0, 0.03, 0), 0.5, 0.0], [Vector3(0.55, 0.025, 0.25), 0.32, 0.7], [Vector3(-0.35, 0.025, 0.5), 0.26, 1.6]]:
				k.cylinder(Transform3D(Basis(Vector3.UP, row[2]), row[0]), row[1], row[1] * 0.86, 0.08, STONE.lightened(0.05 * row[2]), 6)
		"cairn":
			for row in [[0.09, 0.27, 0.18], [0.24, 0.2, 0.14], [0.36, 0.13, 0.11]]:
				k.cylinder(Transform3D(Basis(Vector3.UP, row[0] * 9.0), Vector3(0, row[0], 0)), row[1], row[1] * 0.75, row[2], STONE.darkened(0.08).lightened(row[0] * 0.4), 6)
	return k.commit()
