extends RefCounted
## The land of this run on the screen: the colour of the ground, the names of the sections, the special places and
## what is said when you find one. No rule lives here (scripts/sim/sim_land.gd).
const Landmarks = preload("res://scripts/view/look/landmarks.gd")
const LandDress = preload("res://scripts/view/look/land_dress.gd")
const LookPass = preload("res://scripts/view/look/look_pass.gd")
const Art = preload("res://scripts/view/field_art.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Pal = preload("res://scripts/view/outpost_palette.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const MapLayer = preload("res://scripts/ui/map_layer.gd")
const Rules = preload("res://scripts/core/slice_rules.gd")
const TINTS := {"forest": Color(0.17, 0.30, 0.17, 0.72), "scrap": Color(0.40, 0.34, 0.30, 0.78), "farm": Color(0.50, 0.38, 0.20, 0.72), "open": Color(0.60, 0.62, 0.40, 0.55)}
## Beyond the pass: pale salt and mud, and yellow crust where the sulphur lies.
const PALE := {"forest": Color(0.42, 0.46, 0.36, 0.78), "farm": Color(0.55, 0.60, 0.42, 0.78), "open": Color(0.78, 0.76, 0.68, 0.82), "scrap": Color(0.62, 0.58, 0.52, 0.8)}
const YELLOW := Color(0.84, 0.74, 0.34, 0.85)
## Lands in a row; look_pass.gd reads the pictures with the same number.
const ACROSS := Valley.MAX_SECTION - Valley.MIN_SECTION + 1
const GOLD := Color("#ffe4a8")
const TAP := 1.9
var world
var root: Node3D
var dress := LandDress.new()
## One per special place, in their order.
var views: Array = []

func _init(owner_world) -> void:
	world = owner_world

## Everything anew: at the start and after a load.
func show_land() -> void:
	LookPass.paint_land(world, colours(world.settlement.land), types(world.settlement.land))
	dress.build(world)
	world.strategy_panel.name_land(world.settlement)
	name_lands()
	if root != null:
		root.free()
	root = Node3D.new()
	root.name = "SpecialPlaces"
	world.add_child(root)
	views = []
	for p in world.settlement.land.places:
		var view := Landmarks.make(str(p["kind"]), str(world.settlement.land.rule(p)["icon"]))
		view.position = world.settlement.land.spot(world.settlement, p)
		root.add_child(view)
		views.append(view)
	refresh()

## One name for each land, in the middle of it.
func name_lands() -> void:
	var land = world.settlement.land
	for child in world.get_children():
		if child is Label3D and child.has_meta("region_marker"):
			var s: Vector2i = child.get_meta("section")
			var all: Array = land.squares(s)
			var both: bool = all.size() > 1 and all.all(world.settlement.is_revealed)
			child.text = str(world.settlement.region_info(s)[0]) if not both or MapLayer._first(land, s) else ""
			child.position = Valley.section_center(s) + Vector3(0, 0.45, 0)
			if both:
				child.position = (Valley.section_center(all[0]) + Valley.section_center(all[1])) * 0.5 + Vector3(0, 0.45, 0)

static func colours(land) -> Image:
	var img := Image.create(ACROSS, ACROSS, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.5, 0.5, 0.5, 0.0))
	for s in Valley.all_sections():
		var c: Color = TINTS[land.type_of(s)]
		if land.number == 0 and Valley.is_home(s):
			c = Color(Pal.color(Art.REGION_COLORS[s.y * 3 + s.x]), 0.35)
		if land.city != "":
			c = YELLOW if str(land.trait_of(s).get("tag", "")) == "vents" else PALE[land.type_of(s)]
		if s != land.HQ:
			img.set_pixel(s.x - Valley.MIN_SECTION, s.y - Valley.MIN_SECTION, c)
	return img

## Which type each section is, for the pattern in the ground.
static func types(land) -> Image:
	var img := Image.create(ACROSS, ACROSS, false, Image.FORMAT_RGBA8)
	for s in Valley.all_sections():
		img.set_pixel(s.x - Valley.MIN_SECTION, s.y - Valley.MIN_SECTION, Color(float(land.TYPES.find(land.type_of(s))) / 3.0, 0, 0))
	return img

## Under fog nothing shows; a find that was taken has no mark over it any more.
func refresh() -> void:
	name_lands()
	var town = world.settlement
	for i in views.size():
		var p: Dictionary = town.land.places[i]
		views[i].visible = town.is_revealed(town.land.section_of(p)) and not town.land._gone(p)
		views[i].get_node("Mark").visible = not p["done"]

func select_at(point: Vector3) -> Dictionary:
	for i in views.size():
		if views[i].visible and Rules.planar_delta(point, views[i].position).length() <= TAP:
			return {"type": "section", "id": world.settlement.land.section_of(world.settlement.land.places[i])}
	return {}

func apply_event(event: Dictionary) -> bool:
	match str(event["type"]):
		"land_arrived":
			world.hud.toast.push("You arrive with %s" % event["text"], "★")
		"land_job":
			world._sync_buildings()
			LookPass.paint_land(world, colours(world.settlement.land), types(world.settlement.land))
			var job: Dictionary = world.settlement.land.data["jobs"][event["job"]]
			world.hud.toast.push("%s%s" % [job["name"], ". A %s stands there" % world.settlement.spec(event["building"])["name"] if event["building"] != "" else ""], "★")
		"place_seen":
			world.news.forget("land") # this line names the land too
			world.news.tell("%s in the %s" % [event["name"], event["land"]], "★")
			world.sound.feedback("complete")
		"place_gave":
			world.field_feedback.show_picture("+%d" % event["amount"], Kit.good_texture(str(event["good"])), event["position"] + Vector3(0, 1.6, 0), GOLD)
			return true
		"place_paid":
			_paid(event)
		_:
			return false
	refresh()
	return true

func _paid(event: Dictionary) -> void:
	var parts: PackedStringArray = []
	if event.has("building"):
		world._sync_buildings()
		parts.append("the tower is yours")
	if event.has("guard"):
		parts.append("%s joins you" % event["guard"])
	if str(event.get("item", "")) != "":
		parts.append(str(event["item"]))
	if int(event.get("coins", 0)) > 0:
		parts.append("%d coins" % event["coins"])
	for good in event.get("goods", {}):
		parts.append("%d %s" % [event["goods"][good], str(good).replace("_", " ")])
	if int(event.get("ammo", 0)) > 0:
		parts.append("%d ammo" % event["ammo"])
	world.hud.toast.push("%s: %s" % [event["name"], ", ".join(parts) if not parts.is_empty() else "yours now"], "★")
	world.sound.feedback("complete")
