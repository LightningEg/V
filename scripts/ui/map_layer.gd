extends Control
## Stage 2 (one map, master 6.11): the overview camera is the town map. While the Map is open this layer
## draws over the world, per valley section, through camera.unproject_position: your land tinted, a plus on
## land you can claim next (bright when every step is met), fog dark, the good a section gives in its corner,
## one to three skulls for how dangerous land is, a nest sign with the count on uncleared nests you have seen,
## a flag on villages, a glass on open finds, a box with
## a soft ring (about a 30 s round trip) on each store, the hero, and Guards that follow you. The signs are
## explained in a strip at the bottom. A view only: taps go through to the world (world_map.gd).
const Valley = preload("res://scripts/core/valley.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const SafeArea = preload("res://scripts/ui/safe_area.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
const Sheet = preload("res://scripts/ui/sign_sheet.gd")
## Stage 3 (M4-11/M4-12): claimable land outside every hub ring gets a soft amber edge.
const FAR_EDGE := Color(0.95, 0.68, 0.3, 0.55)
## The signs and their words: [picture, words].
## The part of a road your towers reach.
const WATCHED := Color("#6fe39a")
const LEGEND := [["plus", "Can claim"], ["flag", "Village"], ["biohazard", "Nest"], ["skull", "How dangerous"], ["search", "Something to find"], ["package", "Storage"], ["star", "Special place"], ["zap", "Nest with a power"], ["shield", "Guards on a road"]]
## The rim of a sign; a line sign (plus) is drawn in it too.
const RING := {"shield": Color("#2f9a66"), "plus": Color("#1f8f55"), "flag": Color("#2f7fd1"), "skull": Color("#c0392b"), "biohazard": Color("#8a3fae"), "swords": Color("#c0392b"), "search": Color("#2f7fd1"), "package": Color("#a86a26"), "house": Color("#d9701a"), "star": Color("#e09a1a"), "truck": Color("#128d7a"), "zap": Color("#c0392b")}
const PLATE := Color("#fffdf6")
const OWNED := Color(0.91, 0.78, 0.45, 0.2)
const OWNED_EDGE := Color("#e6cf8c")
const FOG := Color(0.03, 0.05, 0.04, 0.72)
const TEXT := Color("#f3ead2")
const FRONTIER_COLOURS := {"forest": Color("#3f6b3a"), "scrap": Color("#7a6a58"), "farm": Color("#a08a3c"), "hills": Color("#8a7f70"), "meadow": Color("#7fa05a"), "ruins": Color("#6b5b6b"), "open": Color("#9a9a72")}
var world
var legend: PanelContainer
var legend_box: HFlowContainer
## The legend shows by itself on the first Map; later this button opens it.
var legend_folded := false
var help_button: Button
## Held here: a picture nobody keeps is freed before the frame is drawn.
var _art := {}

func _ready() -> void:
	name = "MapLayer"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend = PanelContainer.new()
	legend.name = "Legend"
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_theme_stylebox_override("panel", Kit.plate(8))
	add_child(legend)
	legend.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	legend.grow_vertical = Control.GROW_DIRECTION_BEGIN
	legend_box = Kit.flow(legend, 12)
	legend_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for row in LEGEND:
		if row[0] == "biohazard":
			continue # one for each colour, once there is a game to ask (refresh)
		Kit.amount(legend_box, Kit.texture(row[0]), row[1], Kit.TEXT, 15, 22, RING[row[0]])
	help_button = Kit.button(self, "", func(): legend_folded = not legend_folded, false, Kit.texture("circle-help"), 60)
	Kit.set_icon(help_button, help_button.icon, 36)
	help_button.tooltip_text = "Map signs"
	help_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hide()

## Show or hide the layer; while shown, redraw and keep the legend just above the bottom bar.
func refresh(session, shown: bool, bottom_inset: float) -> void:
	world = session
	visible = shown
	if not shown:
		return
	if not legend_box.has_node("Nest0"):
		var grades: Array = world.sim.nests.data["grades"]
		for i in grades.size():
			var line := Kit.row(legend_box, 4)
			line.name = "Nest%d" % i
			var dot := Panel.new() # the colour of the rim of its sign
			dot.custom_minimum_size = Vector2(16, 16)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.add_theme_stylebox_override("panel", Kit.skin(Color(str(grades[i]["color"])), Color(str(grades[i]["color"])), 8, 0, 0))
			line.add_child(dot)
			Kit.label(line, "%s nest" % grades[i]["name"], 15)
		var watched := Kit.row(legend_box, 4)
		watched.name = "Watched"
		var stripe := Panel.new()
		stripe.custom_minimum_size = Vector2(20, 6)
		stripe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stripe.add_theme_stylebox_override("panel", Kit.skin(WATCHED, WATCHED, 3, 0, 0))
		watched.add_child(stripe)
		Kit.label(watched, "Road under your towers", 15)
	var m := SafeArea.margins(get_viewport())
	# Beside the button back to town; the signs themselves above both.
	legend.offset_left = m.x + 8.0
	help_button.offset_left = -m.z - 68.0
	help_button.offset_right = -m.z - 8.0
	help_button.offset_bottom = -m.w - bottom_inset - 10.0
	help_button.offset_top = help_button.offset_bottom - 60.0
	# A card stands in the same place.
	legend.visible = not legend_folded and world.selection.is_empty()
	legend.offset_right = -m.z - 8.0
	legend.offset_bottom = -m.w - bottom_inset - 80.0
	legend.offset_top = legend.offset_bottom - legend.get_combined_minimum_size().y
	queue_redraw()

func _screen(p: Vector3) -> Vector2:
	return world.camera.unproject_position(Vector3(p.x, 0.0, p.z))

func _quad(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([_screen(Vector3(r.position.x, 0, r.position.y)), _screen(Vector3(r.end.x, 0, r.position.y)),
		_screen(Vector3(r.end.x, 0, r.end.y)), _screen(Vector3(r.position.x, 0, r.end.y))])

## A ground rect as a screen quad, or an empty array when it cannot be drawn as one: a corner behind
## the camera (the perspective follow view eases into the map) or a degenerate (zero-area) quad, which
## Godot's triangulation rejects with an engine error every frame.
func _quad_or_empty(r: Rect2) -> PackedVector2Array:
	for corner in [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]:
		if world.camera.is_position_behind(corner):
			return PackedVector2Array()
	var quad := _quad(r)
	if Geometry2D.triangulate_polygon(quad).is_empty():
		return PackedVector2Array()
	return quad

func _fill(quad: PackedVector2Array, color: Color) -> void:
	if not quad.is_empty():
		draw_primitive(quad, [color], [])

## Light letters with a dark rim: they stand on every ground. All of them are written after everything else, the rims
## before the letters: the phone draws them in one go then.
var _texts: Array = []
func _text(at: Vector2, value: String, size: int = 15, color: Color = TEXT) -> void:
	_texts.append([at, value, size, color])

func _write() -> void:
	var font := get_theme_default_font()
	for t in _texts:
		t[0] -= Vector2(font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, t[2]).x * 0.5, -t[2] * 0.35)
		draw_string_outline(font, t[0], t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, t[2], 6, Color(0.05, 0.12, 0.1, 0.95))
	for t in _texts:
		draw_string(font, t[0], t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, t[2], t[3])
	_texts.clear()

func _picture(name: String) -> Texture2D:
	if not _art.has(name):
		_art[name] = Kit.good_texture(name) if name in ["wood", "scrap", "food"] else Kit.texture(name)
	return _art[name]

## A sign on the map: a light round plate with a picture, big enough to be seen on a phone.
func _sign(at: Vector2, name: String, strong: bool = true, radius: float = 14.0, colour = null) -> void:
	var tint: Color = RING.get(name, TEXT) if colour == null else colour
	Sheet.disc(self, at + Vector2(0, 2), radius + 2.5, Color(0.05, 0.1, 0.08, 0.35 if strong else 0.15))
	Sheet.disc(self, at, radius + (2.5 if colour == null else 5.0), Color(tint, 1.0 if strong or colour != null else 0.5))
	Sheet.disc(self, at, radius, Color(PLATE, 1.0 if strong else 0.6))
	var half := radius * 0.78
	Sheet.draw(self, _picture(name), Rect2(at - Vector2(half, half), Vector2(half, half) * 2.0), Kit.tint_of(_picture(name), Color(tint, 1.0 if strong else 0.55)))

## Whose nest it is: the face of those most of them are, unless they live everywhere (sim_fits.gd).
func _face(at: Vector2, sim, nest: Dictionary) -> void:
	var who: Array = sim.fits.special(nest["enemies"].filter(sim.fits.counts))
	if not who.is_empty() and not sim.fits.cfg["everywhere"].has(who[0][0]):
		_badge(at + Vector2(-19, 13), Kit.enemy_texture(who[0][0]))

## What a nest hides, on the shoulder of its sign, and a bolt on the other for a power.
func _prize(at: Vector2, sim, nest: Dictionary) -> void:
	_face(at, sim, nest)
	var prize: Dictionary = sim.spoils.prize_of(nest)
	if prize.is_empty():
		return
	var art: Texture2D = Kit.good_texture(prize["good"]) if prize.has("good") else Kit.texture(str(prize["icon"]))
	_badge(at + Vector2(19, -15), art)
	if sim.spoils.has_power(nest):
		_badge(at + Vector2(-19, -15), Kit.texture("zap"), RING["zap"])

func _badge(at: Vector2, art: Texture2D, tint: Color = Kit.TITLE) -> void:
	Sheet.disc(self, at, 12.0, PLATE)
	Sheet.draw(self, art, Rect2(at - Vector2(9, 9), Vector2(18, 18)), Kit.tint_of(art, tint))

## What a section holds, as one small picture: the good it gives.
## The bonus of a land that has one, in its lower left corner: a small light plate, so it is not taken for a sign to tap.
func _bonus(land, s: Vector2i, r: Rect2) -> void:
	var id: String = land.bonus_of(s)
	if id == "":
		return
	var at := _screen(Vector3(r.position.x + 2.6, 0, r.end.y - 2.6))
	Sheet.disc(self, at, 10.0, PLATE)
	var art := _picture(str(land.data["jobs"][id]["icon"]))
	Sheet.draw(self, art, Rect2(at - Vector2(7, 7), Vector2(14, 14)), Kit.tint_of(art, Kit.TITLE))

static func holds_icon(town, section: Vector2i) -> String:
	return {"scrap": "scrap", "farm": "food", "forest": "wood"}.get(town.land.type_of(section), "")

## A special place of this run: its picture, with the name under it while there is room for words.
func _draw_place(town, p: Dictionary) -> void:
	var rule: Dictionary = town.land.rule(p)
	var at := _screen(town.land.spot(town, p))
	var side := absf(_screen(Vector3(Valley.SECTION_SIZE.x, 0, 0)).x - _screen(Vector3.ZERO).x)
	Sheet.disc(self, at, 17.5, RING["star"])
	Sheet.disc(self, at, 15.0, PLATE)
	Sheet.draw(self, _picture(rule["icon"]), Rect2(at - Vector2(11, 11), Vector2(22, 22)), Kit.tint_of(_picture(rule["icon"]), Kit.TITLE))
	if side >= 76.0:
		_text(at + Vector2(0, 27), str(rule["name"]), 15)

## How dangerous a land is: small skulls side by side round the point (here and on the mini map).
static func draw_skulls(canvas: Control, art: Texture2D, at: Vector2, count: int, side: float, shown: float = 1.0) -> void:
	for i in count:
		var c := at + Vector2((i - (count - 1) * 0.5) * side * 1.05, 0)
		Sheet.draw(canvas, art, Rect2(c - Vector2.ONE * side * 0.5, Vector2.ONE * side), Color(1, 1, 1, shown))

## One to three small skulls in the upper right of a land that is not yours: how dangerous it is there. Also over the fog.
func _danger(s: Vector2i, r: Rect2, shown: float = 1.0) -> void:
	var count := Valley.depth(s)
	if s == world.settlement.land.pass_at():
		count = 0 if world.sim.warden.is_open() else 4
	if count == 0:
		return
	var side := clampf(absf(_screen(Vector3(Valley.SECTION_SIZE.x, 0, 0)).x - _screen(Vector3.ZERO).x) * 0.22, 11.0, 24.0)
	draw_skulls(self, _picture("skull"), _screen(Vector3(r.end.x - 1.0, 0, r.position.y + 1.0)) + Vector2(-side * 0.53 * count, side * 0.6), count, side, shown)

func _edge(quad: PackedVector2Array, color: Color) -> void:
	for i in quad.size():
		draw_line(quad[i], quad[(i + 1) % 4], color, 2.0)

func _draw() -> void:
	if world == null or world.camera == null:
		return
	var town = world.settlement
	var sim = world.sim
	if ReleaseGate.open("frontier"):
		_draw_frontier(sim)
	var land = town.land
	# The ground first, then what stands on it.
	for s in Valley.all_sections():
		var quad := _quad_or_empty(Valley.section_rect(s))
		if not town.is_revealed(s):
			_fill(quad, FOG)
		elif town.owned.has(s):
			_fill(quad, OWNED)
	for s in Valley.all_sections():
		if not town.is_revealed(s):
			continue
		var quad := _quad_or_empty(Valley.section_rect(s))
		if town.owned.has(s):
			_edge(quad, OWNED_EDGE)
	for s in Valley.all_sections():
		var r: Rect2 = Valley.section_rect(s)
		if not town.is_revealed(s):
			_danger(s, r, 0.45) # faint: what you know stands out
			continue
		if not town.owned.has(s):
			_danger(s, r)
		if town.adjacent(s) and not town.owned.has(s):
			var can_claim: bool = town.claim_problems(s, world.faction.first_assigned).is_empty()
			_sign(_screen(Valley.section_center(s)), "plus", can_claim)
			# Far land wants a hub (master 4.8): a soft amber edge. Hub walk times are lookups in distance
			# fields built once per layout (sim_hubs.gd), so this stays cheap per frame.
			if Hubs.section_far(sim, s):
				_edge(_quad_or_empty(r), FAR_EDGE)
		var icon := holds_icon(town, s)
		if icon != "":
			Sheet.draw(self, _picture(icon), Rect2(_screen(Vector3(r.position.x + 2.0, 0, r.position.y + 2.0)) - Vector2(8, 8), Vector2(20, 20)), Color(1, 1, 1, 0.85))
		_bonus(land, s, r)
	for id in sim.roads.villages():
		_draw_road(sim, id)
	for p in town.land.places:
		if town.land.on_map(town, p):
			_draw_place(town, p)
	# Nests you have not cleared, in the colour of how strong they are; seen ones with how many are inside. Those round
	# home show from the start, as smoke would: what this run is like is there to see before you choose (owner, 2026-12-27).
	for nest in sim.nests.nests:
		if not nest["cleared"] and nest.has("pass"): # there from the first minute, for everybody to see
			_sign(_screen(nest["center"]), "skull", true, 18.0)
		elif not nest["cleared"] and town.is_revealed(nest["section"]):
			var there := _screen(nest["center"])
			_sign(there, "biohazard", true, 14.0, sim.nests.color_of(nest))
			_text(there + Vector2(0, 27), str(sim.nests.alive(nest)), 16, Color("#ffc9b5"))
			_prize(there, sim, nest)
		elif not nest["cleared"] and Valley.is_old(nest["section"]):
			_sign(_screen(nest["center"]), "biohazard", false, 12.0, sim.nests.color_of(nest))
			_prize(_screen(nest["center"]), sim, nest)
	_draw_pass(sim)
	# Villages once found; a glass on the one the wanderer told you about.
	var nb = sim.neighbors
	for id in nb.order:
		if not nb.places.has(id):
			continue
		var at := _screen(nb.post(id))
		if nb.found(id):
			_sign(at, "flag", nb.opened(id))
			var far := snappedf(nb.pay(id), 0.1)
			_text(at + Vector2(0, 27), str(nb.def(id)["name"]) + ("  ×%s" % str(far) if far > 1.0 else ""), 15)
		elif nb.hint_active() and nb.hint_target() == id:
			_sign(at, "search")
	# Open finds (opportunity sites) you can walk to.
	var risk = world.get("risk")
	if risk != null and "sites" in risk:
		for i in range(risk.sites.size()):
			if risk.site_state[i] == "open" and town.is_revealed(Valley.section_at(risk.sites[i])):
				_sign(_screen(risk.sites[i]), "search", true, 12.0)
	# Hubs: HQ and each Warehouse, with a soft ring as wide as the far line's round trip (M4-12).
	var reach: float = Hubs.ring_seconds(world.config) * 0.5 * float(world.config["workers"]["speed"])
	var stores: Array = [Layout.HQ_PAD]
	for b in town.buildings:
		if str(b["kind"]) in ["depot", "warehouse"]:
			var rect: Rect2 = b["rect"]
			stores.append(Vector3(rect.get_center().x, 0, rect.get_center().y))
	for p in stores:
		var c := _screen(p)
		var edge := _screen(p + Vector3(reach, 0, 0))
		draw_arc(c, c.distance_to(edge), 0.0, TAU, 64, Color(0.9, 0.85, 0.6, 0.22), 2.0, true)
		_sign(c, "house" if p == Layout.HQ_PAD else "package", true, 12.0)
	for camp in sim.roads.known():
		var there := _screen(camp["center"])
		Sheet.disc(self, there, 18.0, Color("#7a2f24"))
		_sign(there, "swords")
		_text(there + Vector2(0, 27), str(sim.roads.alive(camp["road"])), 16, Color("#ffc9b5"))
	# Your guards, and attackers wherever they are.
	for q in sim.squads.squads:
		_draw_squad(sim, q)
	for g in sim.guards.units.filter(func(one): return one.hp > 0 and not one.away):
		var c := _screen(g.position)
		Sheet.disc(self, c, 6.0, Color("#101f1b"))
		Sheet.disc(self, c, 4.5, Color("#8fd3ff"))
	for u in sim.raids.units:
		if u.is_alive():
			var c := _screen(u.position)
			Sheet.disc(self, c, 7.0, Color("#101f1b"))
			Sheet.disc(self, c, 5.0, Color("#ff6b5e"))
	# Where a wave walks in, as long as more of it are to come.
	if sim.raids.here() and not sim.raids.queue.is_empty():
		_skull(sim.raids.spawn_point())
	elif sim.raids.here():
		for u in sim.raids.units:
			if u.is_alive() and not u.band:
				_skull(u.position)
				break
	# The hero.
	var hero := _screen(sim.hero.position)
	Sheet.disc(self, hero, 9.0, Color("#101f1b"))
	Sheet.disc(self, hero, 6.5, Color("#fff2cb"))
	_write()

## The open pass with the name of the town beyond it, and the convoy between the two.
func _draw_pass(sim) -> void:
	if not sim.warden.is_open():
		return
	var gate := _screen(Valley.section_center(sim.settlement.land.pass_at()))
	_sign(gate, "house" if sim.cities.founded() else "flag", true, 16.0)
	_text(gate + Vector2(0, 30), sim.cities.name_of(sim.cities.other()) if sim.cities.founded() else "The pass", 15)
	if sim.cities.founded() and str(sim.cities.convoy["state"]) != "gorge":
		_sign(_screen(sim.cities.convoy["position"]), "truck", true, 12.0)

## A trade road (owner, 2026-12-23: "a map showing an active trading route ... I can assign guards to that line"): a
## line from HQ to the town. Green where your towers reach it, bright while people trade on it, red while raiders sit there, broken while nobody goes. The
## shield in its middle says how many Guards walk it up and down; a tap on the line lets you change that (world_map.gd).
func _draw_road(sim, id: String) -> void:
	var way: Array = sim.roads.whole(id)
	if way.size() < 2:
		return
	var row: Dictionary = sim.roads.row(id)
	var line := PackedVector2Array()
	for p in way:
		if world.camera.is_position_behind(p):
			return
		line.append(_screen(p))
	var tint := Color("#ff6b5e") if row["closed"] else (Color("#f1c75b") if row["active"] else Color("#f1dca2", 0.75))
	if row["active"] or row["closed"]:
		draw_polyline(line, Color(0.05, 0.08, 0.06, 0.8), 8.0, true)
		draw_polyline(line, tint, 4.5, true)
	else:
		for i in range(0, line.size() - 1, 2):
			draw_line(line[i], line[i + 1], Color(0.05, 0.08, 0.06, 0.7), 6.0, true)
			draw_line(line[i], line[i + 1], tint, 3.0, true)
	var out: Array = sim.roads.points(id)
	if out.is_empty():
		return
	# Green: a tower of yours reaches it, no raiders settle there.
	var under: Array = sim.roads.watched_points(id)
	var from := 0
	while from < out.size():
		var to := from
		while to + 1 < out.size() and under[to + 1] == under[from]:
			to += 1
		if under[from] and to > from:
			draw_polyline(PackedVector2Array(out.slice(from, to + 1).map(_screen)), WATCHED, 5.5, true)
		from = to + 1
	var at := _screen(out[out.size() / 2])
	var shield: Color = [Color("#e65a47"), Color("#f2a93b"), Color("#43b377")][row["kept"]]
	Sheet.disc(self, at, 19.5, shield)
	Sheet.disc(self, at, 17.0, PLATE)
	Sheet.draw(self, _picture("shield"), Rect2(at - Vector2(17, 9), Vector2(18, 18)))
	_text(at + Vector2(8, 0), str(row["guards"]), 17)

## A squad that is out: a dotted line to where it goes, and a shield with a ring round it that shows its health. A tap
## on it opens its card.
func _draw_squad(sim, q: Dictionary) -> void:
	var here: Vector3 = sim.squads.place(q)
	var there: Vector3 = Layout.HQ_PAD if q["state"] == "home" else Valley.section_center(q["section"])
	if world.camera.is_position_behind(here) or world.camera.is_position_behind(there):
		return
	var a := _screen(here)
	var b := _screen(there)
	var dots := int(a.distance_to(b) / 13.0)
	for i in range(2, dots):
		Sheet.disc(self, a.lerp(b, float(i) / dots), 2.6, Color("#8fd3ff", 0.85))
	var health: float = sim.squads.health(q)
	Sheet.disc(self, a, 20.0, Color("#101f1b", 0.85))
	Sheet.disc(self, a, 15.0, PLATE)
	draw_arc(a, 17.5, -PI * 0.5, -PI * 0.5 + TAU * maxf(health, 0.02), 32, Color("#43b377") if health > 0.6 else (Color("#f2a93b") if health > 0.34 else Color("#e65a47")), 4.0, true)
	Sheet.draw(self, _picture("shield"), Rect2(a - Vector2(10, 10), Vector2(20, 20)), Kit.tint_of(_picture("shield"), RING["shield"]))
	_text(a + Vector2(0, 30), str(q["members"].size()), 16)

## Always to be seen: outside the picture it stands at the edge toward them.
func _skull(at: Vector3) -> void:
	var c := _screen(at)
	var room := Rect2(Vector2(30, 150), get_viewport_rect().size - Vector2(60, 420))
	c = c.clamp(room.position, room.end)
	Sheet.disc(self, c, 21.0, Color("#7a2f24"))
	_sign(c, "skull", true)

## Frontier land (Explore's ring) once its release opens: Explore's colours, reachable land outlined.
func _draw_frontier(sim) -> void:
	var fr = sim.get("frontier")
	if fr == null:
		return
	var reach := mini(3, int(fr.limit()))
	for y in range(Valley.MIN_SECTION - reach, Valley.MAX_SECTION + reach + 1):
		for x in range(Valley.MIN_SECTION - reach, Valley.MAX_SECTION + reach + 1):
			var s := Vector2i(x, y)
			if Valley.valid_section(s):
				continue
			var quad := _quad_or_empty(Valley.section_rect(s))
			if quad.is_empty():
				continue
			if fr.known(s):
				_fill(quad, FRONTIER_COLOURS.get(fr.section_type(s), Color("#555555")))
			elif fr.reachable(s):
				var edge := quad.duplicate()
				edge.append(quad[0])
				draw_polyline(edge, Color("#e8c681", 0.6), 1.5)
