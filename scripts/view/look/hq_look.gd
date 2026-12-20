extends RefCounted
## HQ LEVELS (master A1, owner request 2026-12-20): the HQ grows with the town so its level reads at a glance.
##  L1 (Survivors)  a timber-and-canvas camp: plank deck, low walls, a canvas roof, a radio table with a lantern,
##                  crates, barrels and a flag.
##  L2 (Settlers)   the prefabricated concrete command post (the existing HQ box, roof and HQDetails).
##  L3 (Engineers+) L2 plus a rooftop lookout with lit windows, a radio mast with a red beacon and a flag.
## View only: the HQ collider, the deposit pad and every sim rule are unchanged. Each level's extra parts are one
## merged mesh (MeshKit), plus one glow mesh and one window mesh that lights at dusk with the houses (TownLook).
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const TownLook := preload("res://scripts/view/look/town_look.gd")
const ROOT := "HQLevels"
const WOOD := Color("#7d5e3e")
const WOOD_DARK := Color("#5a4129")
const PLANK := Color("#9c7a4c")
const CANVAS := Color("#a39d6e")
const CANVAS_LIGHT := Color("#d9cfa8")
const RUST := Color("#8e4a2c")
const OLIVE := Color("#5f6b3d")
const CONCRETE := Color("#b9b3a3")
const BLUEGREY := Color("#6f8794")
const STEEL := Color("#9aa39a")

## Which HQ level a settlement tier shows.
static func level_for_tier(tier: String) -> int:
	match tier:
		"survivors":
			return 1
		"settlers":
			return 2
		_:
			return 3

static func build(world: Node3D) -> void:
	if world.get_node_or_null(ROOT) != null:
		return
	var root := Node3D.new()
	root.name = ROOT
	world.add_child(root)
	var l1 := Node3D.new()
	l1.name = "L1"
	root.add_child(l1)
	_camp(l1)
	var l3 := Node3D.new()
	l3.name = "L3"
	root.add_child(l3)
	_lookout(l3)
	world.set_meta("hq_level", 0)

## Show one level. Cheap when the level did not change.
static func apply(world: Node3D, level: int) -> void:
	var root := world.get_node_or_null(ROOT)
	if root == null or int(world.get_meta("hq_level", 0)) == level:
		return
	world.set_meta("hq_level", level)
	var concrete := level >= 2
	var body := world.get_node_or_null("HQ")
	if body != null:
		for child in body.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).visible = concrete
	for name in ["HQRoof", "HQDetails"]:
		var n := world.get_node_or_null(name) as Node3D
		if n != null:
			n.visible = concrete
	(root.get_node("L1") as Node3D).visible = level == 1
	(root.get_node("L3") as Node3D).visible = level >= 3

## L1: a camp on the HQ footprint (x -2..2, z -3.5..-0.5, front toward the deposit pad at +Z).
static func _camp(parent: Node3D) -> void:
	var k := MeshKit.new()
	k.block(Vector3(0, 0.08, -2), Vector3(4.2, 0.16, 3.2), WOOD_DARK)
	for i in range(6):
		k.block(Vector3(0, 0.17, -3.4 + 0.56 * i), Vector3(4.1, 0.02, 0.05), WOOD_DARK.darkened(0.25))
	for x in [-1.9, 1.9]:
		for z in [-0.65, -3.35]:
			k.post(Vector3(x, 0.16, z), 0.1, 2.05, WOOD)
	# Low plank walls at the back and sides, open at the front.
	for i in range(3):
		var y := 0.38 + 0.3 * i
		var shade := PLANK if i % 2 == 0 else PLANK.darkened(0.12)
		k.block(Vector3(0, y, -3.35), Vector3(3.7, 0.27, 0.1), shade)
		k.block(Vector3(-1.9, y, -2.0), Vector3(0.1, 0.27, 2.6), shade)
		k.block(Vector3(1.9, y, -2.0), Vector3(0.1, 0.27, 2.6), shade)
	# Canvas roof with a ridge log and a rolled-up front flap.
	k.gable(Transform3D(Basis(), Vector3(0, 2.62, -2.0)), Vector3(4.5, 1.05, 3.7), CANVAS)
	k.log_x(Vector3(0, 3.16, -2.0), 0.08, 4.7, WOOD_DARK)
	k.log_x(Vector3(0, 2.02, -0.3), 0.13, 3.9, CANVAS_LIGHT)
	# Radio table.
	k.block(Vector3(0.7, 0.92, -1.4), Vector3(1.5, 0.08, 0.7), PLANK)
	for dx in [-0.65, 0.65]:
		for dz in [-0.28, 0.28]:
			k.block(Vector3(0.7 + dx, 0.53, -1.4 + dz), Vector3(0.07, 0.74, 0.07), WOOD_DARK)
	k.block(Vector3(1.0, 1.1, -1.45), Vector3(0.48, 0.28, 0.32), OLIVE.darkened(0.25))
	k.post(Vector3(1.15, 1.24, -1.5), 0.012, 0.5, STEEL, 4)
	# Crates and barrels.
	for spot in [Vector3(2.75, 0.3, -0.9), Vector3(2.75, 0.3, -1.6), Vector3(2.72, 0.9, -1.25), Vector3(3.4, 0.25, -1.3)]:
		var s := 0.6 if spot.y < 0.8 else 0.55
		if spot.x > 3.0:
			s = 0.5
		k.block(spot, Vector3(s, s, s), PLANK, 0.12 * spot.z)
		k.block(spot + Vector3(0, 0, s * 0.5 + 0.001), Vector3(s * 0.95, 0.06, 0.02), WOOD_DARK)
	for b in [[Vector3(-2.7, 0, -1.0), RUST], [Vector3(-2.75, 0, -1.75), OLIVE], [Vector3(-3.3, 0, -1.35), RUST.darkened(0.15)]]:
		k.post(b[0], 0.3, 0.85, b[1], 8)
		k.post(b[0] + Vector3(0, 0.3, 0), 0.31, 0.05, b[1].darkened(0.3), 8)
	# Flag.
	k.post(Vector3(2.3, 0, -3.5), 0.05, 3.9, WOOD)
	k.block(Vector3(2.62, 3.55, -3.5), Vector3(0.62, 0.38, 0.03), CANVAS_LIGHT)
	k.block(Vector3(2.62, 3.55, -3.48), Vector3(0.62, 0.1, 0.03), RUST)
	parent.add_child(k.instance("CampMesh"))
	var g := MeshKit.new()
	g.block(Vector3(0.2, 1.05, -1.3), Vector3(0.13, 0.2, 0.13), Color("#ffd27a"))
	parent.add_child(g.instance("CampLantern", true))

## L3: a rooftop lookout, lit windows, a radio mast with a red beacon and a flag (on top of the L2 post).
static func _lookout(parent: Node3D) -> void:
	var k := MeshKit.new()
	k.block(Vector3(0.7, 3.35, -2.45), Vector3(2.1, 1.3, 1.6), CONCRETE)
	k.block(Vector3(0.7, 4.08, -2.45), Vector3(2.45, 0.14, 1.95), BLUEGREY)
	k.block(Vector3(0.7, 2.76, -1.6), Vector3(2.3, 0.1, 0.25), BLUEGREY.darkened(0.2))
	for x in [-0.25, 1.65]:
		k.block(Vector3(x, 3.35, -1.64), Vector3(0.14, 1.3, 0.08), STEEL.darkened(0.25))
	# Radio mast: a tapered tower with cross bars and a dish.
	var base := Vector3(-1.45, 2.65, -3.0)
	k.cylinder(Transform3D(Basis(), base + Vector3(0, 2.4, 0)), 0.1, 0.035, 4.8, STEEL, 6)
	for i in range(6):
		var y := 0.5 + 0.7 * i
		var w := 0.5 - 0.06 * i
		k.block(base + Vector3(0, y, 0), Vector3(w, 0.035, 0.035), STEEL.darkened(0.15), 0.6 * i)
	k.cylinder(Transform3D(Basis(Vector3.RIGHT, 1.2), base + Vector3(0.0, 3.1, 0.25)), 0.32, 0.36, 0.06, CANVAS_LIGHT, 10)
	# Flag on the lookout.
	k.post(Vector3(1.7, 4.15, -3.1), 0.04, 1.6, STEEL)
	k.block(Vector3(1.98, 5.5, -3.1), Vector3(0.55, 0.34, 0.03), RUST)
	k.block(Vector3(1.98, 5.5, -3.08), Vector3(0.18, 0.34, 0.03), CANVAS_LIGHT)
	parent.add_child(k.instance("LookoutMesh"))
	var g := MeshKit.new()
	g.block(base + Vector3(0, 4.85, 0), Vector3(0.14, 0.14, 0.14), Color("#ff5a45"))
	parent.add_child(g.instance("MastBeacon", true))
	# Windows on the lookout and on the post's front; they light at dusk with the houses.
	var w := MeshKit.new()
	for x in [0.25, 1.15]:
		w.block(Vector3(x, 3.45, -1.64), Vector3(0.6, 0.45, 0.04), Color.WHITE)
	for x in [-1.14, 1.14]:
		w.block(Vector3(x, 1.54, -0.35), Vector3(0.78, 0.4, 0.04), Color.WHITE)
	var wm := MeshInstance3D.new()
	wm.name = "LookoutWindows"
	wm.mesh = w.commit()
	wm.material_override = TownLook.window_material()
	wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(wm)
