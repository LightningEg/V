extends RefCounted
## Buildings drawn in code (2026-12-22, owner: "beautify the plain buildings"): every kind without a model file has
## its own small script in scripts/view/look/buildings/<kind>.gd. Original low-poly work, view only.
##
## CONTRACT of a building script (see buildings/house.gd):
##   static func build(k: MeshKit, glow: MeshKit, panes: MeshKit, level: int, size: Vector2) -> Dictionary
## Space: metres, origin on the ground at the middle of the plot, FRONT (door, where people arrive) toward +Z,
## `size` = plot width (x) and depth (z). Stay inside it (roofs may overhang 0.15).
##   k      the building: vertex colours, one mesh however many parts
##   glow   always bright: embers, lamps, screens (small and few)
##   panes  windows: dark by day, all lit together at dusk (colour is ignored)
## Rounded style (2026-12-23): round_kit.gd adds soft boxes, logs, wheels, roofs and heaps to the same kits.
## See buildings/lumber_yard.gd; up to about 6000 triangles.
## Returns {"height": top of the roof,
##   "smoke": Vector3 where smoke leaves (optional), "work": Vector3 where people work, chips and sparks fly (optional),
##   "spin": {"kit": MeshKit, "at": Vector3 pivot, "axis": Vector3, "speed": radians a second,
##   "swing": radians to each side (optional: to and fro like a crane, not round)} (optional; the kit is built around
##   its own origin and turns only while the machine works),
##   "gun": {"kit": MeshKit, "at": Vector3 pivot, "long": metres to the muzzle} (optional; shoots toward its +Z and is
##   turned by world_combat.gd), "nozzle": height where flames start, "stand": where a shooter stands (optional),
##   "flag": Vector3 where the pennants of levels 4 and 5 are planted (optional)}.
const Baked := preload("res://scripts/view/baked.gd")
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const TownLook := preload("res://scripts/view/look/town_look.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const Bastion := preload("res://scripts/view/look/buildings/bastion.gd")
## Loaded with the game: reading a script takes 5-20 ms, too long for a building that appears during play.
const SCRIPTS := {
	"warehouse": preload("res://scripts/view/look/buildings/warehouse.gd"),
	"drop_point": preload("res://scripts/view/look/buildings/drop_point.gd"),
	"camp": preload("res://scripts/view/look/buildings/camp.gd"),
	"trading_post": preload("res://scripts/view/look/buildings/trading_post.gd"),
	"electronics_lab": preload("res://scripts/view/look/buildings/electronics_lab.gd"),
	"gunsmith": preload("res://scripts/view/look/buildings/gunsmith.gd"),
	"quarry": preload("res://scripts/view/look/buildings/quarry.gd"),
	"flax_field": preload("res://scripts/view/look/buildings/flax_field.gd"),
	"loom": preload("res://scripts/view/look/buildings/loom.gd"),
	"barracks": preload("res://scripts/view/look/buildings/barracks.gd"),
	"armoury": preload("res://scripts/view/look/buildings/armoury.gd"),
	"wall": preload("res://scripts/view/look/buildings/wall.gd"),
	"gate": preload("res://scripts/view/look/buildings/gate.gd"),
	"guard_tower": preload("res://scripts/view/look/buildings/guard_tower.gd"),
	"fire_tower": preload("res://scripts/view/look/buildings/fire_tower.gd"),
	"cannon_tower": preload("res://scripts/view/look/buildings/cannon_tower.gd"),
	"mortar_tower": preload("res://scripts/view/look/buildings/mortar_tower.gd"),
	"sulphur_pit": preload("res://scripts/view/look/buildings/sulphur_pit.gd"),
	"powder_mill": preload("res://scripts/view/look/buildings/powder_mill.gd"),
	"salt_pan": preload("res://scripts/view/look/buildings/salt_pan.gd"),
	"fish_house": preload("res://scripts/view/look/buildings/fish_house.gd"),
	"sawmill": preload("res://scripts/view/look/buildings/sawmill.gd"),
	"house": preload("res://scripts/view/look/buildings/house.gd"),
	"shelter": preload("res://scripts/view/look/buildings/shelter.gd"),
	"depot": preload("res://scripts/view/look/buildings/depot.gd"),
	"well": preload("res://scripts/view/look/buildings/well.gd"),
	"farm": preload("res://scripts/view/look/buildings/farm.gd"),
	"herb_garden": preload("res://scripts/view/look/buildings/herb_garden.gd"),
	"kiln": preload("res://scripts/view/look/buildings/kiln.gd"),
	"smelter": preload("res://scripts/view/look/buildings/smelter.gd"),
	"workshop": preload("res://scripts/view/look/buildings/workshop.gd"),
	"ammo_bench": preload("res://scripts/view/look/buildings/ammo_bench.gd"),
	"lumber_yard": preload("res://scripts/view/look/buildings/lumber_yard.gd"),
	"scrap_yard": preload("res://scripts/view/look/buildings/scrap_yard.gd"),
}
## The plot of n cells is a little smaller than n * 2 m (settlement footprints leave a gap).
const CELL := 2.0
const GAP := 0.3
## kind:level:size -> {body, glow, panes, spin (meshes), info}. Buildings of a kind share their meshes.
static var _made: Dictionary = {}

static func has(kind: String) -> bool:
	return SCRIPTS.has(kind)

static func plot(cells: Vector2i) -> Vector2:
	return Vector2(cells) * CELL - Vector2(GAP, GAP)

## Towers stand on the wall: each is drawn on a bastion of its wall's material ("base"), a little smaller than when it
## was a building of its own. How much smaller, and the plot its script was drawn for.
const ON_BASTION := {"guard_tower": [0.8, Vector2i(1, 1)], "fire_tower": [0.86, Vector2i(1, 1)], "cannon_tower": [0.48, Vector2i(2, 2)], "mortar_tower": [0.48, Vector2i(2, 2)]}

static func made(kind: String, level: int, cells: Vector2i, base: int = 0) -> Dictionary:
	level = mini(level, DRAWN)
	base = clampi(base, 1, 3) if ON_BASTION.has(kind) else 0
	var key := key_of(kind, level, cells, base)
	if not _made.has(key):
		_made[key] = Baked.set_of(key, _draw.bind(kind, level, cells, base))
	return _made[key]

## A level above the last with a look of its own stands in that one's model (its pennants are building_model.gd's).
## (2026-12-29: level 4 and up asked for a file nobody makes, so the game drew them itself: 9-16 ms of standstill for
## each, and without the lighter versions a big town needs.)
const DRAWN := 3

static func key_of(kind: String, level: int, cells: Vector2i, base: int) -> String:
	return "%s_%d_%dx%d_%d" % [kind, mini(level, DRAWN), cells.x, cells.y, clampi(base, 1, 3) if ON_BASTION.has(kind) else 0]

static func _draw(kind: String, level: int, cells: Vector2i, base: int) -> Dictionary:
	var k := MeshKit.new()
	var glow := MeshKit.new()
	var panes := MeshKit.new()
	var info: Dictionary
	var foot: MeshKit = null
	if base > 0 and level > 0:
		foot = MeshKit.new()
		Bastion.build(foot, base)
		info = _on_bastion(kind, level, [k, glow, panes], base)
	else:
		info = SCRIPTS[kind].build(k, glow, panes, clampi(level, 1, 3), plot(cells)) if level > 0 else _frame(k, plot(cells))
	var out := {"info": info, "body": k.commit(), "parts": k.count}
	if foot != null:
		out["foot"] = foot.commit()
	if glow.count > 0:
		out["glow"] = glow.commit()
	if panes.count > 0:
		out["panes"] = panes.commit()
	for part in ["spin", "gun"]: # what moves is a mesh of its own; the kit it was drawn with is done
		if info.has(part):
			out[part] = info[part]["kit"].commit()
			info[part] = info[part].duplicate()
			info[part].erase("kit")
	return out

static func _on_bastion(kind: String, level: int, kits: Array, base: int) -> Dictionary:
	var small: float = ON_BASTION[kind][0]
	var up := Vector3(0, Bastion.high(base) + 0.04, 0)
	for kit in kits:
		kit.frame = Transform3D(Basis.from_scale(Vector3.ONE * small), up)
	var info: Dictionary = SCRIPTS[kind].build(kits[0], kits[1], kits[2], clampi(level, 1, 3), plot(ON_BASTION[kind][1])).duplicate()
	info["height"] = float(info["height"]) * small + up.y
	if info.has("stand"):
		info["stand"] = info["stand"] * small + up
	if info.has("nozzle"):
		info["nozzle"] = float(info["nozzle"]) * small + up.y
	if info.has("gun"):
		info["gun"] = {"kit": info["gun"]["kit"], "at": info["gun"]["at"] * small + up, "long": float(info["gun"]["long"]) * small, "small": small}
	return info

## The whole building as one node (front +Z), or null when the kind is not drawn in code.
static func scene(kind: String, level: int, cells: Vector2i, base: int = 0) -> Node3D:
	if not has(kind):
		return null
	var parts := made(kind, level, cells, base)
	var node := Node3D.new()
	var whole := node
	node.name = "Made"
	node.set_meta("info", parts["info"])
	node.set_meta("parts", parts["parts"])
	if parts.has("foot"): # what stands on the wall is a part of its own: it comes down on it when it is built
		_add(node, "Foot", parts["foot"], MeshKit.material(), true)
		node = Node3D.new()
		node.name = "Top"
		whole.add_child(node)
	_add(node, "Body", parts["body"], MeshKit.material(), true)
	if parts.has("glow"):
		_add(node, "Glow", parts["glow"], MeshKit.glow_material(), false)
	if parts.has("panes"):
		_add(node, "Panes", parts["panes"], TownLook.window_material(), false)
	if parts.has("spin"):
		_add(node, "Spin", parts["spin"], MeshKit.material(), true).position = parts["info"]["spin"]["at"]
	if parts.has("gun"):
		var gun := _add(node, "Gun", parts["gun"], MeshKit.material(), true)
		gun.position = parts["info"]["gun"]["at"]
		gun.scale = Vector3.ONE * float(parts["info"]["gun"].get("small", 1.0))
	return whole

static func _add(node: Node3D, name: String, mesh: Mesh, material: Material, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = material
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	return mi

## A building site: posts, beams and a stack of planks.
static func _frame(k: MeshKit, size: Vector2) -> Dictionary:
	var wood: Color = Pal.color("wood_light")
	var x := size.x * 0.5 - 0.25
	var z := size.y * 0.5 - 0.25
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.post(Vector3(sx * x, 0, sz * z), 0.08, 1.7, wood)
	for sz in [-1.0, 1.0]:
		k.block(Vector3(0, 1.62, sz * z), Vector3(size.x - 0.3, 0.12, 0.12), wood)
	k.block(Vector3(-x, 1.62, 0), Vector3(0.12, 0.12, size.y - 0.4), wood)
	k.block(Vector3(0, 0.45, -z), Vector3(size.x - 0.5, 0.7, 0.08), Pal.color("wood"))
	for i in 3:
		k.block(Vector3(x - 0.55, 0.08 + 0.13 * i, z - 0.35), Vector3(0.95, 0.11, 0.42), wood.darkened(0.08 * i), 0.1 * i)
	return {"height": 1.8}
