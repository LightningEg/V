extends RefCounted
## What lies on a feast table, and the feast itself: bunting, lanterns and a lit bowl. View only: read from the sim,
## one mesh (and one glowing mesh) for each table, made new only when a dish appears or the feast begins or ends.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Table := preload("res://scripts/view/look/buildings/feast_table.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const BUNTING := ["#c9733a", "#e8c45a", "#5f8f9c", "#8a9a5b", "#a8463a"]
## key -> {body, glow}: tables that look the same share their meshes.
static var _made: Dictionary = {}

static func update(feast, building_root: Node) -> void:
	for id in feast.table_ids():
		var model: Node = building_root.get_node_or_null(str(id) + "/Model")
		if model == null:
			continue
		var there: Array = feast.dishes().keys().filter(func(good): return feast.held(id, good) > 0)
		var key := ",".join(PackedStringArray(there)) + ("!" if feast.percent() > 0 else "")
		if str(model.get_meta("laid", "")) == key:
			continue
		model.set_meta("laid", key)
		show(model, there, feast.percent() > 0)

static func show(model: Node, there: Array, on: bool) -> void:
	var old := model.get_node_or_null("Laid")
	if old != null:
		model.remove_child(old)
		old.queue_free()
	if there.is_empty() and not on:
		return
	var key := ",".join(PackedStringArray(there)) + ("!" if on else "")
	if not _made.has(key):
		_made[key] = _build(there, on)
	var root := Node3D.new()
	root.name = "Laid"
	model.add_child(root)
	for part in _made[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = _made[key][part]
		mi.material_override = MeshKit.glow_material() if part == "glow" else MeshKit.material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

static func _build(there: Array, on: bool) -> Dictionary:
	var k := MeshKit.new()
	var glow := MeshKit.new()
	var y := Table.TOP
	var cream: Color = Pal.color("cream").darkened(0.08)
	if there.has("cloth"):
		k.block(Vector3(0, y + 0.012, 0), Vector3(0.44, 0.02, 2.96), cream)
		for z in [-1.4, 1.4]:
			k.block(Vector3(0, y + 0.024, z), Vector3(0.44, 0.02, 0.09), Pal.color("rust"))
	if there.has("bread"):
		for i in 5:
			k.block(Vector3(-0.2 if i % 2 else 0.2, y + 0.1, -1.15 + 0.5 * i), Vector3(0.2, 0.15, 0.3), Color("#d9a04a").darkened(0.07 * (i % 3)), 0.5 * (i % 3))
	if there.has("medicine"):
		for z in [-0.62, 0.86]:
			k.cylinder(Transform3D(Basis(), Vector3(0.08, y + 0.12, z)), 0.12, 0.09, 0.2, Pal.color("water"), 7)
			k.block(Vector3(0.22, y + 0.13, z), Vector3(0.12, 0.05, 0.05), Pal.color("water"))
			k.block(Vector3(0.08, y + 0.24, z), Vector3(0.07, 0.05, 0.07), Pal.color("leaf"))
	if there.has("fuel"):
		k.cylinder(Transform3D(Basis(), Vector3(0, y + 0.1, 0.12)), 0.14, 0.24, 0.18, Pal.color("concrete_dark"), 8)
		glow.cylinder(Transform3D(Basis(), Vector3(0, y + 0.27, 0.12)), 0.15, 0.0, 0.3 if on else 0.16, Color("#ffb347"), 6)
	if there.has("clothes"):
		for side in [-1.0, 1.0]:
			for i in 3:
				k.block(Vector3(side * 0.65, 0.48, -0.95 + 0.95 * i), Vector3(0.24, 0.07, 0.34), Color(BUNTING[(i + (0 if side < 0 else 2)) % 5]))
	if there.has("components") or on:
		# A string of bulbs from post to post, hanging a little.
		for i in 9:
			var t := float(i) / 8.0
			var at := Vector3(0, Table.POST - 0.55 * sin(PI * t), -1.66 + 3.32 * t)
			if there.has("components"):
				glow.block(at - Vector3(0, 0.08, 0), Vector3(0.09, 0.11, 0.09), Color("#ffe08a"))
			if on and i < 8:
				k.block(at + Vector3(0, -0.02 - 0.12, 0.2), Vector3(0.03, 0.24, 0.24), Color(BUNTING[i % 5]))
	if on:
		for z in [-1.71, 1.71]:
			glow.block(Vector3(0, Table.POST + 0.24, z), Vector3(0.2, 0.26, 0.2), Color("#ffd36b"))
			k.block(Vector3(0, Table.POST + 0.4, z), Vector3(0.28, 0.07, 0.28), Pal.color("wood_dark"))
	var out := {}
	if k.count > 0:
		out["body"] = k.commit()
	if glow.count > 0:
		out["glow"] = glow.commit()
	return out
