extends Control
## Stage 2 (one map, master 6.11): the overview camera is the town map. While the Map is open this layer
## draws over the world, per valley section, through camera.unproject_position: your land tinted, ＋ on
## land you can claim next (bright when every step is met), fog dark, one small icon for what a section
## holds, ☠ + strength word on uncleared nests you have seen, ⚑ + friendship pips on villages, ? on open
## finds, ⌂ with a soft ring (about a 30 s round trip) on HQ and each depot, the hero, and Guards that
## follow you. A legend strip sits at the bottom. A view only: taps go through to the world (world_map.gd).
const Valley = preload("res://scripts/core/valley.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const CardData = preload("res://scripts/ui/card_data.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const SafeArea = preload("res://scripts/ui/safe_area.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Hubs = preload("res://scripts/sim/sim_hubs.gd")
## Stage 3 (M4-11/M4-12): claimable land outside every hub ring gets a soft amber edge.
const FAR_EDGE := Color(0.95, 0.68, 0.3, 0.55)
const LEGEND := "■ Yours · ＋ Can claim · ⚑ Village · ☠ Nest · ? Find · ⌂ Storage · ★ Special"
const OWNED := Color(0.91, 0.78, 0.45, 0.2)
const OWNED_EDGE := Color("#e6cf8c")
const FOG := Color(0.03, 0.05, 0.04, 0.72)
const TEXT := Color("#f3ead2")
const DIM := Color(0.85, 0.85, 0.78, 0.45)
const FRONTIER_COLOURS := {"forest": Color("#3f6b3a"), "scrap": Color("#7a6a58"), "farm": Color("#a08a3c"), "hills": Color("#8a7f70"), "meadow": Color("#7fa05a"), "ruins": Color("#6b5b6b"), "open": Color("#9a9a72")}
var world
var legend: PanelContainer
var legend_label: Label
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
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0.06, 0.115, 0.09, 0.9)
	skin.border_color = Color("#71856d")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(10)
	skin.content_margin_left = 10
	skin.content_margin_right = 10
	skin.content_margin_top = 4
	skin.content_margin_bottom = 4
	legend.add_theme_stylebox_override("panel", skin)
	add_child(legend)
	legend.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	legend.grow_vertical = Control.GROW_DIRECTION_BEGIN
	legend_label = Label.new()
	legend_label.text = LEGEND
	legend_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legend_label.add_theme_font_size_override("font_size", 15)
	legend_label.add_theme_color_override("font_color", Color("#e7e7db"))
	legend_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.add_child(legend_label)
	help_button = Kit.button(self, "", func(): legend_folded = not legend_folded, false, Kit.texture("circle-help"), 48)
	help_button.tooltip_text = "Map signs"
	help_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hide()

## Show or hide the layer; while shown, redraw and keep the legend just above the bottom bar.
func refresh(session, shown: bool, bottom_inset: float) -> void:
	world = session
	visible = shown
	if not shown:
		return
	var m := SafeArea.margins(get_viewport())
	legend.offset_left = m.x + 8.0
	help_button.offset_left = -m.z - 56.0
	help_button.offset_right = -m.z - 8.0
	help_button.offset_bottom = -m.w - bottom_inset - 6.0
	help_button.offset_top = help_button.offset_bottom - 48.0
	legend.visible = not legend_folded
	legend.offset_right = -m.z - 64.0
	legend.offset_bottom = -m.w - bottom_inset - 6.0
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
		draw_colored_polygon(quad, color)

func _text(at: Vector2, value: String, size: int = 15, color: Color = TEXT) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(font, at - Vector2(width * 0.5, -size * 0.35), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0.05, 0.08, 0.06, 0.85))
	draw_string(font, at - Vector2(width * 0.5, -size * 0.35), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

## What a section holds, as one small icon.
static func holds_icon(town, section: Vector2i) -> String:
	return {"scrap": "⚙", "farm": "✿", "forest": "♣"}.get(town.land.type_of(section), "")

## A special place of this run: its picture, with the name under it while there is room for words.
func _draw_place(town, p: Dictionary) -> void:
	var rule: Dictionary = town.land.rule(p)
	var at := _screen(town.land.spot(town, p))
	var side := absf(_screen(Vector3(16, 0, 0)).x - _screen(Vector3.ZERO).x)
	if not _art.has(rule["icon"]):
		_art[rule["icon"]] = Kit.texture(rule["icon"])
	draw_circle(at, 13.0, Color("#ffe4a8"))
	draw_circle(at, 11.5, Color("#101f1b"))
	draw_texture_rect(_art[rule["icon"]], Rect2(at - Vector2(8, 8), Vector2(16, 16)), false, Color("#ffe4a8"))
	if side >= 76.0:
		_text(at + Vector2(0, 21), str(rule["name"]), 13, Color("#ffe4a8"))

func _draw() -> void:
	if world == null or world.camera == null:
		return
	var town = world.settlement
	var sim = world.sim
	if ReleaseGate.open("frontier"):
		_draw_frontier(sim)
	for s in Valley.all_sections():
		var r: Rect2 = Valley.section_rect(s)
		var quad := _quad_or_empty(r)
		var centre := _screen(Valley.section_center(s))
		if not town.is_revealed(s):
			_fill(quad, FOG)
			continue
		if town.owned.has(s):
			if not quad.is_empty():
				_fill(quad, OWNED)
				var edge := quad.duplicate()
				edge.append(quad[0])
				draw_polyline(edge, OWNED_EDGE, 2.0)
		elif town.adjacent(s):
			var can_claim: bool = town.claim_problems(s, world.faction.first_assigned).is_empty()
			_text(centre, "＋", 26, TEXT if can_claim else DIM)
			# Far land wants a hub (master 4.8): a soft amber edge. Hub walk times are lookups in distance
			# fields built once per layout (sim_hubs.gd), so this stays cheap per frame.
			if not quad.is_empty() and Hubs.section_far(sim, s):
				var far_edge := quad.duplicate()
				far_edge.append(quad[0])
				draw_polyline(far_edge, FAR_EDGE, 2.0)
		var icon := holds_icon(town, s)
		if icon != "":
			_text(centre + Vector2(0, 22), icon, 14, Color(0.9, 0.92, 0.82, 0.75))
	for p in town.land.places:
		if town.land.on_map(town, p):
			_draw_place(town, p)
	# Nests you have seen and not cleared: ☠ and their strength word.
	for nest in sim.nests.nests:
		if not nest["cleared"] and town.is_revealed(nest["section"]):
			_text(_screen(nest["center"]), "☠ %d" % sim.nests.alive(nest), 16, Color("#f8d4a9"))
	# Villages: ⚑ + friendship pips once found; ? on the one the wanderer told you about.
	var nb = sim.neighbors
	for id in nb.order:
		if not nb.places.has(id):
			continue
		var at := _screen(nb.post(id))
		if nb.found(id):
			_text(at, "⚑ %s %s" % [str(nb.def(id)["name"]), nb.friend_pips(id)], 15, Color("#f1dca2"))
		elif nb.hint_active() and nb.hint_target() == id:
			_text(at, "?", 20, Color("#f1dca2"))
	# Open finds (opportunity sites) you can walk to.
	var risk = world.get("risk")
	if risk != null and "sites" in risk:
		for i in range(risk.sites.size()):
			if risk.site_state[i] == "open" and town.is_revealed(Valley.section_at(risk.sites[i])):
				_text(_screen(risk.sites[i]), "?", 18, Color("#dfb16b"))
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
		_text(c, "⌂", 18)
	# Your guards, and attackers wherever they are.
	for g in sim.guards.ready():
		var c := _screen(g.position)
		draw_circle(c, 6.0, Color("#101f1b"))
		draw_circle(c, 4.5, Color("#8fd3ff"))
	for u in sim.raids.units:
		if u.is_alive():
			var c := _screen(u.position)
			draw_circle(c, 7.0, Color("#101f1b"))
			draw_circle(c, 5.0, Color("#ff6b5e"))
	# The hero.
	var hero := _screen(sim.hero.position)
	draw_circle(hero, 9.0, Color("#101f1b"))
	draw_circle(hero, 6.5, Color("#fff2cb"))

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
