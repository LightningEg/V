extends Control
## The mini map in the top left corner: 48 m around the hero, north up. The land is baked into ONE small
## picture, only when the land changes; it slides under the hero every frame; the dots are redrawn three times
## a second. A tap opens the big Map. A view only: nothing here changes the game.
signal tapped
const Valley = preload("res://scripts/core/valley.gd")
const Roles = preload("res://scripts/core/roles.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const MapLayer = preload("res://scripts/ui/map_layer.gd")
const Sheet = preload("res://scripts/ui/sign_sheet.gd")
const SIDE := 120.0
const SIDE_MAP_OPEN := 56.0
## Picture pixels per metre (the whole valley is 512 x 512) and screen pixels per metre.
const PX := 4.0
const VIEW := 2.5
const ORIGIN := Vector2(-Valley.WORLD_MIN, -Valley.WORLD_MIN)
const BAKE_SIZE := int((Valley.WORLD_MAX - Valley.WORLD_MIN) * PX)
const BAKE_MS := 1000
const MARKS_MS := 300
const TAP_SLOP := 12.0
const ENEMY_SEEN := 24.0
const MAX_TROUBLES := 6
const UNKNOWN := Color("#141c17")
const OWN_LAND := Color("#6d9150")
const HOME_LAND := Color("#486640")
const OWN_EDGE := Color("#e6cf8c")
const PAVED := Color("#b9966a")
const HQ_COLOR := Color("#ffe4a8")
const VILLAGE := Color("#d9b36b")
const SITE := Color("#ffffff")
const MACHINE := Color("#c9a06a")
const FIELD := {"wood": Color("#2c4a2b"), "scrap": Color("#a9b0b2"), "food": Color("#d0715a")}
const BUILDING := {"house": Color("#e0835f"), "shelter": Color("#e0835f"), 
	"warehouse": Color("#e8cf7a"), "depot": Color("#e8cf7a"), "drop_point": Color("#e8cf7a"), "camp": Color("#e8cf7a"),
	"trading_post": Color("#8fd3ff"), "guard_post": Color("#9aa7b8"), "barracks": Color("#9aa7b8"),
	"wall": Color("#d8d2c0"), "gate": Color("#8fd3ff"), "guard_tower": Color("#8fd3ff"),
	"fire_tower": Color("#ff9a4a"), "cannon_tower": Color("#c9d4e0"), "mortar_tower": Color("#f2c744")}
const PERSON := Color("#fff6dc")
const TRADER := Color("#f0cd6a")
const GUARD := Color("#8fd3ff")
const HURT := Color("#ef8f78")
const ENEMY := Color("#e0584a")
const TROUBLE := Color("#f0b04a")
const BACK := Color(0.06, 0.1, 0.08, 0.85)
const PLATE := Color("#fffdf6")

var land: TextureRect
var marks: Control
var edge_marks: Control
var hero: TextureRect
var close_icon: TextureRect
var close_plate: Panel
var ground: ColorRect
var border: Panel
var _image: Image
var _texture: ImageTexture
var _key: Array = []
var _baked_at := -BAKE_MS
var _marked_at := -MARKS_MS
var _marks_drawn := 0
var _edges_drawn := 0
var _open := false
var _pressed_at := Vector2.INF
var _at := Vector2.ZERO
## [centre in metres, side in px, colour] and [centre in metres, icon, tint, side in px, colour of a small dot or null].
var _dots: Array = []
var _icons: Array = []
## Lands near you that are not yours and out in the wild: their middle in metres and one to three skulls.
var _wild: Array = []
var _edges: Array = []
## Held here: a picture nobody keeps is freed before the frame is drawn.
var _art := {}

func _init() -> void:
	name = "MiniMap"
	custom_minimum_size = Vector2(SIDE, SIDE)
	size = Vector2(SIDE, SIDE)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Map"

func _ready() -> void:
	ground = ColorRect.new()
	ground.color = UNKNOWN
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image = Image.create(BAKE_SIZE, BAKE_SIZE, false, Image.FORMAT_RGBA8)
	_image.fill(UNKNOWN)
	_texture = ImageTexture.create_from_image(_image)
	land = _picture(self, _texture, Vector2.ONE * BAKE_SIZE / PX * VIEW)
	marks = _layer(self, _draw_marks)
	marks.size = land.size
	hero = _picture(self, Kit.texture("navigation"), Vector2(18, 18))
	hero.position = Vector2(SIDE, SIDE) * 0.5 - hero.size * 0.5
	hero.pivot_offset = hero.size * 0.5
	hero.self_modulate = Color("#ffcf4a")
	edge_marks = _layer(self, _draw_edges)
	# While the big Map is open: the same red key that closes everything else. The large way back is at the bottom,
	# under the thumb (slice_hud.map_back).
	close_plate = Panel.new()
	close_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_plate.add_theme_stylebox_override("panel", Kit.key(Color("#e65a47"), Color("#a83526"), 14, 0))
	add_child(close_plate)
	close_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	close_plate.hide()
	close_icon = _picture(self, Kit.texture("close"), Vector2(28, 28))
	close_icon.position = Vector2(SIDE_MAP_OPEN, SIDE_MAP_OPEN) * 0.5 - Vector2(14, 14)
	close_icon.hide()
	border = Panel.new()
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = Kit.PAPER
	frame.set_border_width_all(4)
	frame.set_corner_radius_all(0)
	border.add_theme_stylebox_override("panel", frame)
	add_child(border)
	border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _picture(parent: Control, art: Texture2D, side: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = art
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	t.size = side
	return t

func _layer(parent: Control, painter: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(painter)
	parent.add_child(c)
	return c

## Every frame: the land slides, the arrow turns. Nothing is drawn again.
func follow(at: Vector3, facing: Vector3) -> void:
	if land == null or _open:
		return
	_at = Vector2(at.x, at.z)
	land.position = Vector2(SIDE, SIDE) * 0.5 - (_at + ORIGIN) * VIEW
	marks.position = land.position
	# The Lucide arrow points up and right (45 degrees); its tip should show where the hero looks.
	hero.rotation = atan2(facing.x, -facing.z) - PI * 0.25

## While the big Map is open this is its small close button.
func set_open(on: bool) -> void:
	if land == null or on == _open:
		return
	_open = on
	land.visible = not on
	marks.visible = not on
	hero.visible = not on
	edge_marks.visible = not on
	close_icon.visible = on
	close_plate.visible = on
	ground.visible = not on
	border.visible = not on
	custom_minimum_size = Vector2.ONE * (SIDE_MAP_OPEN if on else SIDE)
	size = custom_minimum_size

## With every HUD tick; it limits itself: the land at most once a second and only when it changed.
func refresh(world) -> void:
	if land == null or _open or not is_visible_in_tree():
		return
	var now := Time.get_ticks_msec()
	var key := land_key(world)
	if key != _key and (now - _baked_at >= BAKE_MS or _key.is_empty() or key[0] != _key[0]):
		_key = key
		_baked_at = now
		bake(world, _image)
		_texture.update(_image)
	if now - _marked_at >= MARKS_MS:
		_marked_at = now
		_collect(world)
		# In a quiet moment (paused, everybody at work) the drawn ones still stand.
		var drawn := hash([_dots, _icons, _wild])
		if drawn != _marks_drawn:
			_marks_drawn = drawn
			marks.queue_redraw()
		drawn = hash([_edges, _at if not _edges.is_empty() else null])
		if drawn != _edges_drawn:
			_edges_drawn = drawn
			edge_marks.queue_redraw()

static func land_key(world) -> Array:
	var town = world.settlement
	var nb = world.sim.neighbors
	var found := 0
	for id in nb.order:
		found += int(nb.found(id))
	return [[world.sim.get_instance_id(), town.land.city, town.land.number], town.revision, town.owned.size(), town.revealed.size(), town.buildings.size(), town.sites.size(), world.sim.fields.revision, town.paved.size(), found]

static func _pixels(r: Rect2) -> Rect2i:
	return Rect2i(Vector2i(((r.position + ORIGIN) * PX).round()), Vector2i((r.size * PX).round()))

## The land from above, 4 pixels per metre. Static, so a test can bake without a screen.
static func bake(world, img: Image) -> void:
	img.fill(UNKNOWN)
	var town = world.settlement
	var sim = world.sim
	for s in Valley.all_sections():
		if not town.is_revealed(s):
			continue
		var color := OWN_LAND
		if s != town.land.HQ: # yours is brighter and has the edge round it; what kind it is still shows
			var type: Color = MapLayer.FRONTIER_COLOURS[town.land.type_of(s)]
			color = type.lerp(OWN_LAND, 0.3) if town.owned.has(s) else type.darkened(0.32)
		elif not town.owned.has(s):
			color = HOME_LAND
		img.fill_rect(_pixels(Valley.section_rect(s)), color)
	for cell in town.paved:
		img.fill_rect(_pixels(town.cell_rect(cell)), PAVED)
	for id in sim.fields.order:
		var node: Dictionary = sim.fields.nodes[id]
		var p: Vector3 = node["point"]
		if int(node["units"]) > 0 and town.is_revealed(Valley.section_at(p)):
			img.fill_rect(_pixels(Rect2(p.x - 0.75, p.z - 0.75, 1.5, 1.5)), FIELD.get(str(node["kind"]), MACHINE))
	for s in town.owned:
		var r := _pixels(Valley.section_rect(s))
		for side in [[Vector2i.UP, Rect2i(r.position, Vector2i(r.size.x, 2))], [Vector2i.DOWN, Rect2i(r.position + Vector2i(0, r.size.y - 2), Vector2i(r.size.x, 2))],
			[Vector2i.LEFT, Rect2i(r.position, Vector2i(2, r.size.y))], [Vector2i.RIGHT, Rect2i(r.position + Vector2i(r.size.x - 2, 0), Vector2i(2, r.size.y))]]:
			if not town.owned.has(s + side[0]):
				img.fill_rect(side[1], OWN_EDGE)
	img.fill_rect(_pixels(Rect2(-2, -3.5, 4, 3)), HQ_COLOR)
	var nb = sim.neighbors
	for id in nb.order:
		if nb.places.has(id) and nb.found(id) and Valley.valid_section(nb.places[id]["section"]):
			img.fill_rect(_pixels(nb.footprint(nb.data, nb.places[id]["section"])), VILLAGE)
	for b in town.buildings:
		img.fill_rect(_pixels(b["rect"]), BUILDING.get(str(b["kind"]), MACHINE))
	for b in town.sites:
		var r := _pixels(b["rect"])
		for line in [Rect2i(r.position, Vector2i(r.size.x, 1)), Rect2i(r.position + Vector2i(0, r.size.y - 1), Vector2i(r.size.x, 1)),
			Rect2i(r.position, Vector2i(1, r.size.y)), Rect2i(r.position + Vector2i(r.size.x - 1, 0), Vector2i(1, r.size.y))]:
			img.fill_rect(line, SITE)

func _near(p: Vector2, margin: float = 0.0) -> bool:
	var reach := SIDE * 0.5 / VIEW + margin
	return absf(p.x - _at.x) <= reach and absf(p.y - _at.y) <= reach

static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)

## What moves or waits: people, infected near the hero, villages, nests, finds and trouble.
func _collect(world) -> void:
	_dots.clear()
	_icons.clear()
	_wild.clear()
	_edges.clear()
	var sim = world.sim
	var town = world.settlement
	for s in Valley.all_sections():
		if Valley.is_rim(s) and not town.owned.has(s) and _near(_flat(Valley.section_center(s)), 8.0):
			_wild.append([_flat(Valley.section_center(s)), Valley.depth(s)])
	for w in sim.workers:
		var p := _flat(w.position)
		if w.health_status == "dead" or not _near(p, 2.0):
			continue
		var job: String = Roles.job_of(w.requested_role)
		_dots.append([p, 4.0, HURT if w.health_status != "healthy" else (TRADER if job == "trader" else PERSON)])
	for g in sim.guards.units:
		if g.is_alive() and not g.away and _near(_flat(g.position), 2.0):
			_dots.append([_flat(g.position), 4.5, GUARD])
	# Attackers near you. Where a wave comes from is for the Map to show.
	for u in sim.raids.units:
		if not u.is_alive():
			continue
		if _near(_flat(u.position)):
			_dots.append([_flat(u.position), 5.0, ENEMY])
	for nest in sim.nests.nests:
		if nest["cleared"] or not town.is_revealed(nest["section"]):
			continue
		_icon(_flat(nest["center"]), "biohazard", sim.nests.color_of(nest), sim.nests.color_of(nest))
		for e in nest["enemies"]:
			if e.is_alive() and _flat(e.position).distance_to(_at) <= ENEMY_SEEN:
				_dots.append([_flat(e.position), 5.0, ENEMY])
	for camp in sim.roads.known():
		if _near(_flat(camp["center"])):
			_icon(_flat(camp["center"]), "swords", ENEMY)
		else:
			_edges.append([_flat(camp["center"]), "swords", ENEMY])
	var nb = sim.neighbors
	for id in nb.order:
		if not nb.places.has(id):
			continue
		var post := _flat(nb.post(id))
		if nb.found(id):
			_icon(post, "flag", _village_color(sim, id), Kit.COIN if order_ready(sim, id) else null)
		elif nb.hint_active() and nb.hint_target() == id and not _near(post):
			_edges.append([post, "flag", VILLAGE])
	var risk = world.get("risk")
	if risk != null and "sites" in risk:
		for i in range(risk.sites.size()):
			if risk.shown(i) and town.is_revealed(Valley.section_at(risk.sites[i])) and _near(_flat(risk.sites[i])):
				_icon(_flat(risk.sites[i]), "search", TROUBLE)
	for p in town.land.places:
		if town.land.on_map(town, p):
			_icon(_flat(town.land.spot(town, p)), town.land.rule(p)["icon"], Color("#ffe4a8"))
	if not _near(Vector2(0, -2)):
		_edges.append([Vector2(0, -2), "house", HQ_COLOR])
	# The way out, from the day the Warden fell.
	if sim.warden.is_open():
		var gate := _flat(Valley.section_center(town.land.pass_at()))
		if _near(gate):
			_icon(gate, "flag", HQ_COLOR)
		elif not sim.cities.founded():
			_edges.append([gate, "flag", HQ_COLOR])
	if world.free_play:
		var shown := 0
		for row in world.town_needs.rows(sim):
			if not row.has("point") or shown >= MAX_TROUBLES:
				continue
			var p := _flat(row["point"])
			if _near(p):
				_icon(p, "triangle-alert", TROUBLE)
			elif shown == 0:
				_edges.append([p, "triangle-alert", TROUBLE])
			shown += 1

func _icon(p: Vector2, art: String, tint: Color, dot = null) -> void:
	if _near(p, 4.0):
		_icons.append([p, art, tint, dot])

static func _village_color(sim, id: String) -> Color:
	if sim.village_orders.accepted(id):
		return Kit.COIN
	return VILLAGE

## Everything the village still wants lies in your storage.
static func order_ready(sim, id: String) -> bool:
	var view: Dictionary = sim.village_orders.view(id)
	if view.is_empty():
		return false
	for line in view["lines"]:
		if sim.inventory.available(str(line["good"])) < int(line["need"]) - int(line["done"]):
			return false
	return true

func _draw_marks() -> void:
	for w in _wild:
		MapLayer.draw_skulls(marks, _skull_art(), (w[0] + ORIGIN + Vector2(0, -5)) * VIEW, w[1], 12.0)
	for d in _dots:
		var c: Vector2 = (d[0] + ORIGIN) * VIEW
		draw_on(marks, c, d[1] + 2.0, BACK)
		draw_on(marks, c, d[1], d[2])
	for i in _icons:
		var c: Vector2 = (i[0] + ORIGIN) * VIEW
		_draw_icon(marks, c, i[1], i[2])
	for i in _icons:
		if i[3] != null:
			draw_on(marks, (i[0] + ORIGIN) * VIEW + Vector2(7, -7), 6.0, i[3])

func _skull_art() -> Texture2D:
	if not _art.has("skull"):
		_art["skull"] = Kit.texture("skull")
	return _art["skull"]

static func draw_on(canvas: Control, c: Vector2, side: float, color: Color) -> void:
	canvas.draw_rect(Rect2(c - Vector2.ONE * side * 0.5, Vector2.ONE * side), color)

func _draw_icon(canvas: Control, c: Vector2, art: String, tint: Color) -> void:
	if not _art.has(art):
		_art[art] = Kit.texture(art)
	Sheet.disc(canvas, c, 11.0, tint.darkened(0.2))
	Sheet.disc(canvas, c, 9.5, PLATE)
	Sheet.draw(canvas, _art[art], Rect2(c - Vector2(8, 8), Vector2(16, 16)), Kit.tint_of(_art[art], Kit.TITLE))

## Things outside the window stand at its edge, in their direction.
func _draw_edges() -> void:
	var half := SIDE * 0.5
	for e in _edges:
		var way: Vector2 = (e[0] - _at) * VIEW
		var most := maxf(absf(way.x), absf(way.y))
		if most > 0.0:
			_draw_icon(edge_marks, Vector2(half, half) + way * ((half - 12.0) / most), e[1], e[2])

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_pressed_at = event.position
		else:
			if event.position.distance_to(_pressed_at) <= TAP_SLOP:
				tapped.emit()
			_pressed_at = Vector2.INF
		accept_event()
