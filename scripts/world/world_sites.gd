extends RefCounted
## What is being built and what waits, on the ground (owner, 2026-12-29: "it got laggy ... when I drop the wall, it
## drops like a lot of things to build"). Only what changed is made anew: a line of a hundred walls that waits is not
## put together again because one of them began. Walls that wait are drawn together, one picture for each square of land,
## and so are all hourglasses. View only.
const BuildingModel = preload("res://scripts/view/building_model.gd")
const Valley = preload("res://scripts/core/valley.gd")
const MadeBuildings = preload("res://scripts/view/look/made_buildings.gd")
const HOURGLASS := preload("res://assets/look/icons/hourglass.svg")
const HOURGLASS_SIZE := 0.025
const WAITS := Color("#a9b89580")
var world
## key -> {group, anchor, held}: held back while a building still falls there.
var _views := {}
## Walls that rose out of the dust are pictures of their own, so they can grow.
var _alone := {}
var _glasses: MultiMeshInstance3D
static var _tint: StandardMaterial3D

func _init(owner) -> void:
	world = owner

static func tint() -> StandardMaterial3D:
	if _tint == null:
		_tint = StandardMaterial3D.new()
		_tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_tint.albedo_color = WAITS
	return _tint

func sync() -> void:
	var town = world.settlement
	var wanted := {} # key -> what makes it: [callable, arguments]
	var glasses: Array = [] # where an hourglass floats
	for item in town.sites:
		wanted["site %s %s %s" % [item["id"], item["rect"], world._faces(item, item["rect"])]] = [_site, item]
	var on_top := {} # cells where a gate or a tower is still to come: the wall below is drawn with it
	for list in [town.sites, town.plans]:
		for item in list:
			if item["kind"] in town.ON_WALL:
				for c in item["cells"]:
					on_top[c] = true
	var lines := {} # square of land -> the middles of the walls that wait there
	var alone := {}
	for item in town.plans:
		var anchor: Vector2i = item["anchor"]
		if item["kind"] == "wall":
			if on_top.has(anchor):
				continue
			if world.combat.falling(anchor):
				continue
			if world.combat.fresh(anchor) or _alone.has(item["id"]):
				alone[item["id"]] = true
			else:
				var s: Vector2i = town.section_of(anchor)
				if not lines.has(s):
					lines[s] = PackedVector2Array()
				lines[s].append(item["rect"].get_center())
				glasses.append(_over(item["rect"], _height("wall", 1)))
				continue
		wanted["plan %s %s %d" % [item["id"], item["rect"], world._wall_below(anchor)]] = [_plan, item]
		if not world.combat.falling(anchor):
			glasses.append(_over(item["rect"], _height(item["kind"], world._wall_below(anchor))))
	_alone = alone
	for s in lines:
		wanted["line %s %s" % [s, lines[s]]] = [_line, {"anchor": Valley.first_cell(s), "at": lines[s]}]
	for row in town.raises: # an upgrade in line: an hourglass over the building
		var at: int = town.building_at_anchor(row["anchor"])
		if at >= 0 and town.buildings[at]["kind"] == row["kind"]:
			var c: Vector2 = town.buildings[at]["rect"].get_center()
			glasses.append(Vector3(c.x, _box_height(row["kind"]) + 0.9, c.y))
	for key in _views.keys():
		var view: Dictionary = _views[key]
		if not wanted.has(key):
			_views.erase(key)
			world._site_views.erase(view["id"])
			world.site_root.remove_child(view["group"])
			view["group"].queue_free()
		elif world.combat.falling(view["anchor"]):
			view["group"].hide()
			view["held"] = true
		elif view["held"]:
			view["held"] = false
			view["group"].show()
			world.combat.hold_back(view["group"], view["anchor"], view["middle"])
	for key in wanted:
		if not _views.has(key):
			var item: Dictionary = wanted[key][1]
			var group := Node3D.new()
			world.site_root.add_child(group)
			var middle: Vector2 = item["rect"].get_center() if item.has("rect") else Vector2.ZERO
			_views[key] = {"group": group, "anchor": item["anchor"], "middle": middle, "held": false, "id": item.get("id", "")}
			if item.has("rect"):
				world.combat.hold_back(group, item["anchor"], middle)
				_views[key]["held"] = not group.visible
			wanted[key][0].call(group, item)
	_show_glasses(glasses)

## Everything goes and is made again (another town on the same ground).
func clear() -> void:
	for key in _views:
		world.site_root.remove_child(_views[key]["group"])
		_views[key]["group"].queue_free()
	_views.clear()
	_alone.clear()
	world._site_views.clear()

## A translucent box that rises with the work done, the frame of the building and its words.
func _site(group: Node3D, item: Dictionary) -> void:
	var rect: Rect2 = item["rect"]
	var center := rect.get_center()
	group.name = item["id"]
	world._box(group, "Footprint", Vector3(rect.size.x, 0.08, rect.size.y), Vector3(center.x, 0.05, center.y), Color(0.9, 0.76, 0.38, 0.5))
	if not item.get("upgrade", false):
		# Construction-frame model (scaffold + partial structure) when the art pipeline provides one.
		BuildingModel.create(group, str(item["kind"]), 0, rect, world._faces(item, rect), world._building_cells(str(item["kind"])))
	var frame: Node3D = world._box(group, "Rising", Vector3(rect.size.x * 0.9, 1.0, rect.size.y * 0.9), Vector3(center.x, 0.0, center.y), Color(0.82, 0.66, 0.34, 0.45))
	var label := Label3D.new()
	label.position = Vector3(center.x, 2.2, center.y)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 34
	label.pixel_size = 0.01
	label.outline_size = 8
	label.modulate = Color("#f5e4b5")
	label.visible = false
	group.add_child(label)
	world._site_views[item["id"]] = {"rising": frame, "label": label}

func _plan(group: Node3D, item: Dictionary) -> void:
	var rect: Rect2 = item["rect"]
	var center := rect.get_center()
	var kind: String = item["kind"]
	group.name = "Plan_" + str(item["id"])
	var model := BuildingModel.create(group, kind, 1, rect, Vector3(center.x, 0, rect.end.y), world._building_cells(kind), world._wall_below(item["anchor"]))
	if model == null:
		var height := _box_height(kind)
		world._box(group, "Footprint", Vector3(rect.size.x, height, rect.size.y), Vector3(center.x, height / 2, center.y), WAITS)
		world.Art.building(group, kind, rect, height)
	for mesh in group.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = tint()

## The walls that wait on one square of land.
func _line(group: Node3D, item: Dictionary) -> void:
	group.name = "Line_%d_%d" % [item["anchor"].x, item["anchor"].y]
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = MadeBuildings.made("wall", 1, Vector2i.ONE)["body"]
	many.instance_count = item["at"].size()
	for i in item["at"].size():
		many.set_instance_transform(i, Transform3D(Basis(), Vector3(item["at"][i].x, 0, item["at"][i].y)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = tint()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(node)

func _box_height(kind: String) -> float:
	return float(world.BUILDING_LOOK.get(kind, world.BUILDING_LOOK["_default"])["height"])

func _height(kind: String, base: int) -> float:
	var high := _box_height(kind)
	if MadeBuildings.has(kind):
		high = maxf(high, float(MadeBuildings.made(kind, 1, world._building_cells(kind), base)["info"]["height"]))
	return high

func _over(rect: Rect2, height: float) -> Vector3:
	var c := rect.get_center()
	return Vector3(c.x, height + 0.5, c.y)

func _show_glasses(places: Array) -> void:
	if _glasses == null:
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = HOURGLASS
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		paint.no_depth_test = true
		var card := QuadMesh.new()
		card.size = HOURGLASS.get_size() * HOURGLASS_SIZE
		card.material = paint
		_glasses = MultiMeshInstance3D.new()
		_glasses.name = "Hourglasses"
		_glasses.multimesh = MultiMesh.new()
		_glasses.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_glasses.multimesh.mesh = card
		_glasses.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(_glasses)
	var all := _glasses.multimesh
	if all.instance_count < places.size():
		all.instance_count = places.size() + 32
	for i in places.size():
		all.set_instance_transform(i, Transform3D(Basis(), places[i]))
	all.visible_instance_count = places.size()
	_glasses.visible = not places.is_empty()
