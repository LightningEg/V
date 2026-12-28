extends PanelContainer
## The Skills sheet: five branches and those a better town opens (a closed one is not shown), one tree at a time, one card with one button. Bottom to top, so the
## first perks and the button sit under the thumb and the big choice is what you look up to.
## Dots at the foot of a skill are its levels, the last one a star: there it does something new. One without an end shows
## how far you are as a number after that.
## The list: what the town buys next by itself, in a strip above the card; the button for it stands on the card.
## It draws only sim.skills.view() and knows no rules; every change is one sim command.
##  * learned: filled in the branch colour and glowing; its links light up and carry sparks;
##  * can learn: a full ring that beats; with goods missing the ring is only filled as far as you got;
##  * locked: dark, with a small lock. A skill is bought with goods; coins stand in for a part of them.
const Art = preload("res://scripts/ui/art.gd")
signal command(cmd: Dictionary)
## "Show" on a perk that opened a recipe: the world selects a fitting machine or opens Build.
signal show_recipe(perk_id: String)
signal open_stock(good: String)
signal open_gear()

const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const BRANCHES := ["make", "gather", "fight", "trade", "town", "command", "engineer", "powder"]
## With more tabs than this only the open one says its name.
const NAMED := 5
const LOOK := {
	"make": {"name": "Make", "icon": "hammer", "color": Color("#ff9d4d")},
	"gather": {"name": "Gather", "icon": "axe", "color": Color("#9adb6b")},
	"fight": {"name": "Fight", "icon": "swords", "color": Color("#f57b72")},
	"trade": {"name": "Trade", "icon": "handshake", "color": Color("#69c4f2")},
	"town": {"name": "Town", "icon": "house", "color": Color("#c3a5f7")},
	"command": {"name": "Command", "icon": "flag", "color": Color("#f2cf5b")},
	"engineer": {"name": "Engineer", "icon": "cog", "color": Color("#86d6cb")},
	"powder": {"name": "Powder", "icon": "flame", "color": Color("#ffd84d")},
}
const ROWS := 3
const GUTTER := 0.0
const NODE := 34.0          # radius of a perk
const NAME_GAP := 8.0
const PAD := 8.0             # air above the top row and below the bottom one
const NAME_HEIGHT := 22.0
## The tree itself stands in the night, so that what is learned can glow; the tabs and the card are paper like the rest.
const GROUND := Kit.NIGHT
const DARK := Color("#274a43")
const DARK_EDGE := Color("#4a7468")
const CREAM := Kit.CREAM
const BURST_SECONDS := 0.7
const SPARK_SPEED := 0.45

## Something can be learned now: the badge on the tab.
var can_learn := false
var branch := "make"
var picked: Dictionary = {}       # branch -> perk id
var tabs: Dictionary = {}         # branch -> {button, bar, label, dot}
var tree: Control
var nodes: Dictionary = {}        # perk id -> Button (the tap area)
var card: VBoxContainer
var list_strip: HFlowContainer
var purse                         # HBoxContainer in the sheet's header, may be gone
var gear_button: Button
var _purse_label
var _names: Dictionary = {}       # perk id -> Label
var _world
var _view: Dictionary = {}
var _key := ""
var _wanted := ""                 # open_perk before the sheet was drawn
var _at: Dictionary = {}          # perk id -> centre in the tree
var _lines: Array = []            # {points, lit, live}
var _pulse: Control
var _clock := 0.0
var _glows := false
var _grown := 0.0                  # share of this branch that is learned
var _bursts: Dictionary = {}      # perk id -> clock when it was learned
var _nodes_of := ""
var dearer: Control
static var _halo_art: GradientTexture2D
static var _art: Dictionary = {}  # icon name -> Texture2D

## Kept, because the tree draws them itself: nothing else holds the pictures between two frames.
static func art(icon: String) -> Texture2D:
	if not _art.has(icon):
		_art[icon] = Kit.texture("cog")
		for folder in ["ui", "skills"]: # the skills ones are drawn larger, so they win
			var path := "res://assets/ui/icons/%s/%s.svg" % [folder, icon]
			if ResourceLoader.exists(path):
				_art[icon] = Art.of(path)
	return _art[icon]

## A soft round light, tinted where it is drawn.
static func _halo() -> GradientTexture2D:
	if _halo_art == null:
		_halo_art = GradientTexture2D.new()
		_halo_art.width = 128
		_halo_art.height = 128
		_halo_art.fill = GradientTexture2D.FILL_RADIAL
		_halo_art.fill_from = Vector2(0.5, 0.5)
		_halo_art.fill_to = Vector2(1.0, 0.5)
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		fade.add_point(0.45, Color(1, 1, 1, 0.32))
		_halo_art.gradient = fade
	return _halo_art

func _init() -> void:
	Kit.bare(self)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var page := Kit.column(self, 8)
	var strip := Kit.row(page, 5)
	strip.name = "Branches"
	for id in BRANCHES:
		_make_tab(strip, id)
	tree = Control.new()
	tree.name = "Tree"
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size = Vector2(0, 330)
	tree.clip_contents = true
	tree.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(tree)
	tree.draw.connect(_draw_tree)
	tree.resized.connect(_place_nodes)
	_pulse = Control.new()
	_pulse.name = "Glow"
	_pulse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var light := CanvasItemMaterial.new()
	light.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_pulse.material = light
	tree.add_child(_pulse)
	_pulse.draw.connect(_draw_pulse)
	gear_button = Kit.button(tree, "", func(): open_gear.emit(), false, Kit.texture("backpack"), 52)
	gear_button.name = "Gear"
	gear_button.tooltip_text = "Gear"
	gear_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gear_button.offset_left = -54
	gear_button.offset_right = -6
	gear_button.offset_top = 6 # the last row is one skill in the middle
	gear_button.offset_bottom = 54
	list_strip = Kit.flow(page, 6)
	list_strip.name = "List"
	list_strip.add_theme_constant_override("v_separation", 4)
	card = Kit.card(page, 6)
	card.name = "PerkCard"
	card.custom_minimum_size.y = 190
	hide()
	set_process(false)

## The coins stand in the header of the sheet, which empties that corner whenever the view changes.
func _show_purse(sheet) -> void:
	if sheet == null or sheet.get("header_right") == null or (is_instance_valid(purse) and not purse.is_queued_for_deletion()):
		return
	purse = Kit.row(sheet.header_right, 12)
	# How much dearer everything is by now for what you own already.
	dearer = Kit.amount(purse, Kit.texture("star"), "", Kit.PALE, 18, 24)
	dearer.name = "Dearer"
	var coins := Kit.coins(purse, "", Kit.PALE, 20)
	purse.name = "Purse"
	purse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_purse_label = coins.get_child(1)

## [hammer] Make, a thin bar of what is learned, and a dot while a skill can be bought there.
func _make_tab(strip: Control, id: String) -> void:
	var look: Dictionary = LOOK[id]
	var b := Button.new()
	b.name = "Tab_" + id
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = look["name"]
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, Kit.key())
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, Kit.skin(Kit.CARD.lerp(look["color"], 0.38), look["color"].darkened(0.25), 14, 3))
	var line := Kit.row(b, 3)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_bottom = -14
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.picture(line, Kit.texture(look["icon"]), 24)
	var caption := Kit.label(line, look["name"], 16)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", Kit.skin(Kit.WELL, Kit.WELL, 4, 0, 0))
	bar.add_theme_stylebox_override("fill", Kit.skin(look["color"].darkened(0.12), look["color"], 4, 0, 0))
	b.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 10
	bar.offset_right = -10
	bar.offset_top = -17
	bar.offset_bottom = -10
	var dot := Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", Kit.skin(Kit.BAD, Color.WHITE, 8, 2, 0))
	b.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -14
	dot.offset_right = 2
	dot.offset_top = -3
	dot.offset_bottom = 13
	b.pressed.connect(func(): _show_branch(id))
	strip.add_child(b)
	tabs[id] = {"button": b, "bar": bar, "label": caption, "dot": dot}

func _show_branch(id: String) -> void:
	branch = id
	_key = ""
	_redraw()

func _pick(id: String) -> void:
	picked[branch] = id
	_key = ""
	_redraw()

## Opens on this perk (a locked recipe was tapped somewhere); works before the sheet is on screen too.
func open_perk(id: String) -> void:
	_wanted = id
	_key = ""
	_redraw()

func perk(id: String) -> Dictionary:
	for p in _view.get("perks", []):
		if p["id"] == id:
			return p
	return {}

## The light moves 24 times a second at most, and only while the sheet is open and something glows.
const GLOW_SECONDS := 1.0 / 24.0
var _glow_wait := 0.0
func _process(delta: float) -> void:
	_clock += delta
	_glow_wait -= delta
	if _glow_wait <= 0.0:
		_glow_wait = maxf(_glow_wait + GLOW_SECONDS, 0.0)
		if _glows and is_visible_in_tree():
			_pulse.queue_redraw()

# --- refresh -------------------------------------------------------------------------------------
func refresh(world, shown: bool) -> void:
	_world = world
	visible = shown
	set_process(shown)
	if is_instance_valid(purse):
		purse.visible = shown
	can_learn = BRANCHES.any(func(id): return world.sim.skills.can_learn_any(id))
	if not shown:
		return
	_show_purse(world.management_sheet)
	if is_instance_valid(purse):
		_purse_label.text = str(int(world.sim.neighbors.coins))
		var times: float = world.sim.skills.dearer()
		dearer.visible = times > 1.0
		dearer.get_child(1).text = "×%.1f" % times if times < 10.0 else "×%d" % roundi(times)
	_redraw()

func _redraw() -> void:
	if _world == null or not visible or (_key != "" and TouchScroll.finger_on(self)): # a button made anew loses its tap
		return
	var skills = _world.sim.skills
	if _wanted != "":
		for id in BRANCHES:
			if id != branch and skills.view(id)["perks"].any(func(p): return p["id"] == _wanted):
				branch = id
				break
		picked[branch] = _wanted
		_wanted = ""
	if not skills.branch_open(branch):
		branch = "make"
	var fresh: Dictionary = skills.view(branch)
	var tab_state := []
	for id in BRANCHES:
		tab_state.append([skills.can_learn_any(id), skills.progress(id), skills.branch_open(id)])
	var list: Dictionary = skills.list_view()
	var key := var_to_str([branch, picked.get(branch, ""), fresh, tab_state, list])
	if key == _key:
		return
	_key = key
	# A perk that was open a moment ago and is learned now lights up with a short burst.
	for p in fresh["perks"]:
		var before := perk(p["id"])
		if not before.is_empty() and int(p["level"]) > int(before["level"]) and p["learned"]:
			_bursts[p["id"]] = _clock
	_view = fresh
	var shown: Array = BRANCHES.filter(skills.branch_open)
	for i in BRANCHES.size():
		var t: Dictionary = tabs[BRANCHES[i]]
		t["button"].visible = BRANCHES[i] in shown
		t["label"].visible = shown.size() <= NAMED or BRANCHES[i] == branch
		t["button"].size_flags_stretch_ratio = 1.0 if shown.size() <= NAMED or BRANCHES[i] != branch else 2.4
		t["button"].set_pressed_no_signal(BRANCHES[i] == branch)
		t["dot"].visible = tab_state[i][0]
		t["bar"].value = tab_state[i][1]
	_grown = tab_state[BRANCHES.find(branch)][1]
	if perk(picked.get(branch, "")).is_empty():
		picked[branch] = _first_pick()
	gear_button.visible = branch == "fight"
	if _nodes_of != branch:
		_make_nodes()
	_place_nodes()
	_build_list(list)
	_build_card()

## What to look at first: a perk that can be learned, else the lowest one still open.
func _first_pick() -> String:
	var rest: Array = _view["perks"].filter(func(p): return not p["done"])
	for block in ["", "goods"]:
		for p in rest:
			if p["block"] == block:
				return p["id"]
	if rest.is_empty():
		return _view["perks"][0]["id"] if not _view["perks"].is_empty() else ""
	return rest[0]["id"]

func _make_nodes() -> void:
	_nodes_of = branch
	_bursts.clear()
	for id in nodes:
		nodes[id].queue_free()
		_names[id].queue_free()
	nodes.clear()
	_names.clear()
	for p in _view["perks"]:
		var id: String = p["id"]
		var b := Button.new()
		b.name = "Perk_" + id
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = p["name"]
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		b.pressed.connect(func(): _pick(id))
		tree.add_child(b)
		nodes[id] = b
		var l := Label.new()
		l.text = p["name"]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 15)
		tree.add_child(l)
		_names[id] = l
	if _world != null and _world.has_method("text_scale"):
		preload("res://scripts/ui/touch_sizes.gd").apply(tree, _world.text_scale())

func _place_nodes() -> void:
	if _view.is_empty():
		return
	var row := (tree.size.y - PAD * 2.0) / ROWS
	var middle := (tree.size.x + GUTTER) / 2.0
	var far := 0.5
	for p in _view["perks"]:
		far = maxf(far, absf(float(p["col"]) - 1.0))
	# Two columns get room to breathe; three still fit.
	var step := minf(196.0, (middle - GUTTER - 76.0) / far)
	_at.clear()
	for p in _view["perks"]:
		var c := Vector2(middle + (float(p["col"]) - 1.0) * step, tree.size.y - PAD - (int(p["tier"]) - 0.5) * row - (NAME_GAP + NAME_HEIGHT) / 2.0)
		_at[p["id"]] = c
		var b: Button = nodes[p["id"]]
		b.position = c - Vector2(62, NODE + 6)
		b.size = Vector2(124, NODE * 2 + NAME_GAP + NAME_HEIGHT + 10)
		var l: Label = _names[p["id"]]
		l.position = c + Vector2(-74, NODE + NAME_GAP)
		l.size = Vector2(148, NAME_HEIGHT)
		l.add_theme_color_override("font_color", CREAM if p["learned"] or _open(p) else Color("#9fb8ad"))
	_lines.clear()
	for p in _view["perks"]:
		for need in p["needs"]:
			if not _at.has(need):
				continue
			var from: Vector2 = _at[need] - Vector2(0, NODE)
			var to: Vector2 = _at[p["id"]] + Vector2(0, NODE)
			var bend := Vector2(0, (from.y - to.y) * 0.5)
			var points := PackedVector2Array()
			for i in 17:
				points.append(from.bezier_interpolate(from - bend, to + bend, to, i / 16.0))
			var parent := perk(need)
			var lit: bool = parent["learned"]
			_lines.append({"points": points, "lit": lit, "live": lit and (p["learned"] or _open(p))})
	_glows = not _bursts.is_empty() or _view["perks"].any(func(p): return p["learned"] or _ready_now(p))
	tree.queue_redraw()
	_pulse.queue_redraw()

## The skills below it are there: only the price may be missing.
static func _open(p: Dictionary) -> bool:
	return p["block"] in ["", "goods"]

## The next level could be bought right now.
static func _ready_now(p: Dictionary) -> bool:
	return not p["done"] and p["block"] == ""

## How much of the price you have, 0..1.
func _paid(p: Dictionary) -> float:
	if p["block"] == "":
		return 1.0
	return float(p["paid"])

# --- the tree ------------------------------------------------------------------------------------
func _draw_tree() -> void:
	if _view.is_empty():
		return
	var color: Color = LOOK[branch]["color"]
	var size := tree.size
	tree.draw_style_box(Kit.skin(GROUND, DARK_EDGE.lerp(color, 0.25), 18, 2, 0), Rect2(Vector2.ZERO, size))
	# The branch glows from its root; more of the tree lights up as it grows.
	var middle := (size.x + GUTTER) / 2.0
	var reach := size.y * lerpf(0.55, 1.05, _grown)
	tree.draw_texture_rect(_halo(), Rect2(middle - 300, size.y - reach, 600, reach * 2.0), false, Color(color, 0.20))
	tree.draw_texture_rect(art(LOOK[branch]["icon"]), Rect2(middle - 120, size.y * 0.5 - 120, 240, 240), false, Color(color, 0.045))
	for line in _lines:
		if line["lit"]:
			tree.draw_polyline(line["points"], Color(color, 0.16), 12.0, true)
			tree.draw_polyline(line["points"], color if line["live"] else color.darkened(0.45), 4.0, true)
		else:
			tree.draw_polyline(line["points"], Color("#3d6158"), 3.0, true)
	# A fork: the two sides are held together by a line with an "or".
	for p in _view["perks"]:
		if p["fork"] != "" and _at.has(p["fork"]) and _at[p["id"]].x < _at[p["fork"]].x:
			var a: Vector2 = _at[p["id"]] + Vector2(NODE + 3, 0)
			var b: Vector2 = _at[p["fork"]] - Vector2(NODE + 3, 0)
			var spot := (a + b) / 2.0
			tree.draw_dashed_line(a, b, Color(CREAM, 0.55), 2.0, 5.0)
			tree.draw_style_box(Kit.skin(GROUND, Color(CREAM, 0.55), 9, 1, 0), Rect2(spot - Vector2(15, 11), Vector2(30, 22)))
			tree.draw_string(tree.get_theme_default_font(), spot + Vector2(-15, 5), "or", HORIZONTAL_ALIGNMENT_CENTER, 30, 15, CREAM)
	for p in _view["perks"]:
		# A dark plate keeps the name readable where a link passes behind it.
		var l: Label = _names[p["id"]]
		var wide := minf(l.size.x, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 16.0)
		tree.draw_style_box(Kit.skin(Color(GROUND, 0.86), GROUND, 9, 0, 0), Rect2(_at[p["id"]].x - wide / 2.0, l.position.y, wide, l.size.y))
		_draw_node(p, _at[p["id"]], color)

func _draw_node(p: Dictionary, c: Vector2, color: Color) -> void:
	var owned: bool = p["learned"]
	var open := not owned and _open(p)
	var disc := Rect2(c - Vector2(NODE, NODE), Vector2(NODE, NODE) * 2.0)
	var fill := DARK
	var edge := DARK_EDGE
	if owned:
		fill = color
		edge = color.lightened(0.45)
	elif open:
		fill = DARK.lerp(color, 0.26)
		edge = Color(color, 0.3)
	if int(p["tier"]) == ROWS:
		# The big ones wear a second ring.
		tree.draw_circle(c, NODE + 5.0, Color(color, 0.8 if owned or open else 0.22), false, 1.5, true)
	var skin := Kit.skin(fill, edge, int(NODE), 3, 0)
	skin.corner_detail = 16
	if owned:
		skin.shadow_color = Color(color, 0.5)
		skin.shadow_size = 14
	tree.draw_style_box(skin, disc)
	if owned:
		tree.draw_texture_rect(_halo(), Rect2(c - Vector2(30, 34), Vector2(60, 44)), false, Color(1, 1, 1, 0.35))
	elif open:
		# The ring fills with what you already have of the price.
		var part := _paid(p)
		if part > 0.0:
			tree.draw_arc(c, NODE - 1.5, -PI / 2.0, -PI / 2.0 + TAU * part, 48, color, 4.0, true)
	var ink := Kit.INK if owned else (Color.WHITE if open else Color(1, 1, 1, 0.34))
	tree.draw_texture_rect(art(p["icon"]), Rect2(c - Vector2(18, 18), Vector2(36, 36)), false, ink)
	if p["id"] == picked.get(branch, ""):
		tree.draw_circle(c, NODE + 6.0, CREAM, false, 3.0, true)
	if owned and _ready_now(p):
		_draw_badge(c, "plus", Kit.GOLD)
	elif p["learned"] and p["done"]:
		_draw_badge(c, "check", color)
	elif p["block"] == "fork":
		_draw_badge(c, "close", Color("#e07a6e"))
	elif not owned and not open:
		_draw_badge(c, "lock", Color("#9fb8ad"))
	if int(p["place"]) > 0: # its place on the list
		var at := c + Vector2(-NODE, -NODE) * 0.72
		tree.draw_circle(at, 12.0, CREAM, true, -1.0, true)
		tree.draw_string(tree.get_theme_default_font(), at + Vector2(-12, 5.5), str(int(p["place"])), HORIZONTAL_ALIGNMENT_CENTER, 24, 15, Kit.INK)
	_draw_levels(p, c + Vector2(0, NODE), color if owned or open else Color("#7f9a8e"))

## The levels at the foot of a skill: a dot for each, a star for the last, lit when you have it; beyond that a number.
func _draw_levels(p: Dictionary, at: Vector2, color: Color) -> void:
	var last := int(p["new_at"])
	var level := int(p["level"])
	var text := str(level) if level > last else ""
	var wide := 11.0 * last + 13.0
	tree.draw_style_box(Kit.skin(GROUND, Color(color, 0.7), 8, 1, 0), Rect2(at - Vector2(wide / 2.0, 8), Vector2(wide, 16)))
	if text != "":
		tree.draw_string(tree.get_theme_default_font(), at + Vector2(-wide / 2.0, 5.5), text, HORIZONTAL_ALIGNMENT_CENTER, wide, 15, CREAM)
		return
	for i in last:
		var c := at + Vector2((i - (last - 1) / 2.0) * 11.0, 0)
		if i == last - 1:
			_draw_star(c, 7.0, color, i < level)
		elif i < level:
			tree.draw_circle(c, 4.2, color, true, -1.0, true)
		else:
			tree.draw_circle(c, 3.0, Color(color, 0.55), false, 1.2, true)

func _draw_star(at: Vector2, size: float, color: Color, full: bool) -> void:
	var ring := PackedVector2Array()
	for i in 10:
		ring.append(at + Vector2.UP.rotated(i * TAU / 10.0) * (size if i % 2 == 0 else size * 0.45))
	if full:
		tree.draw_colored_polygon(ring, color)
	else:
		ring.append(ring[0])
		tree.draw_polyline(ring, Color(color, 0.6), 1.2, true)

func _draw_badge(c: Vector2, icon: String, color: Color) -> void:
	var at := c + Vector2(NODE, -NODE) * 0.72
	tree.draw_circle(at, 12.0, GROUND, true, -1.0, true)
	tree.draw_circle(at, 12.0, Color(color, 0.8), false, 1.5, true)
	tree.draw_texture_rect(art(icon), Rect2(at - Vector2(7.5, 7.5), Vector2(15, 15)), false, color)

## Light only (drawn every frame while the sheet is open): the beat of a perk that can be learned, sparks
## that climb the lit links, and the burst of a new one.
func _draw_pulse() -> void:
	if _view.is_empty():
		return
	var color: Color = LOOK[branch]["color"]
	var beat := 0.5 + 0.5 * sin(_clock * 3.2)
	for i in _lines.size():
		var line: Dictionary = _lines[i]
		if not line["live"]:
			continue
		for k in 2:
			var along := fposmod(_clock * SPARK_SPEED + k * 0.5 + i * 0.23, 1.0)
			var p: Vector2 = _on_line(line["points"], along)
			_light(p, 11.0, Color(color.lightened(0.4), 0.9 * sin(along * PI)))
	for p in _view["perks"]:
		var c: Vector2 = _at[p["id"]]
		if p["learned"] and not _ready_now(p):
			_light(c, NODE * 1.9, Color(color, 0.16 + 0.06 * beat))
		elif _ready_now(p):
			_light(c, NODE * 2.1, Color(color, 0.22 + 0.34 * beat))
			_pulse.draw_circle(c, NODE + 1.0 + 9.0 * fposmod(_clock * 0.7, 1.0), Color(color, 0.7 * (1.0 - fposmod(_clock * 0.7, 1.0))), false, 2.0, true)
	for id in _bursts.keys():
		var t: float = (_clock - _bursts[id]) / BURST_SECONDS
		if t >= 1.0 or not _at.has(id):
			_bursts.erase(id)
			continue
		var c: Vector2 = _at[id]
		_light(c, lerpf(50.0, 130.0, t), Color(color.lightened(0.3), 1.0 - t))
		_pulse.draw_circle(c, lerpf(NODE, 105.0, sqrt(t)), Color(CREAM, 1.0 - t), false, 4.0 * (1.0 - t) + 1.0, true)
		for k in 10:
			var way := Vector2.from_angle(TAU * k / 10.0 + 0.3)
			_light(c + way * lerpf(NODE, 95.0, sqrt(t)), 9.0, Color(CREAM, 1.0 - t))

func _light(c: Vector2, radius: float, color: Color) -> void:
	_pulse.draw_texture_rect(_halo(), Rect2(c - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)

static func _on_line(points: PackedVector2Array, along: float) -> Vector2:
	var f := along * (points.size() - 1)
	var i := mini(int(f), points.size() - 2)
	return points[i].lerp(points[i + 1], f - i)

# --- the card ------------------------------------------------------------------------------------
## The button of a perk that takes goods, never coins: [text, can be tapped]. Every `block` of view() has its words here.
static func button_text(p: Dictionary) -> Array:
	if p["done"]:
		return ["You know this", false]
	match str(p["block"]):
		"", "goods":
			return ["Learn" if int(p["level"]) == 0 else "Level %d" % (int(p["level"]) + 1), p["block"] == "" and int(p["coins"]) == 0]
	return [p["words"] if p["words"] != "" else "Locked", false] # "First: Steel", "You chose Big works"

## Buys next: Big bag 2, Drill 1 ... and what the first one waits for. A tap shows that skill.
func _build_list(list: Dictionary) -> void:
	Kit.clear(list_strip)
	list_strip.visible = not list["rows"].is_empty()
	if list["rows"].is_empty():
		return
	Kit.label(list_strip, "Buys next", 16, Kit.QUIET).name = "BuysNext"
	for row in list["rows"]:
		var b := Kit.button(list_strip, "%s %d" % [row["name"], int(row["level"])], func(): open_perk(str(row["id"])), false, art(row["icon"]))
		b.name = "Next_%s_%d" % [row["id"], int(row["level"])]
		b.add_theme_constant_override("icon_max_width", 20)
		b.add_theme_font_size_override("font_size", 15)
	if not list["waits"].is_empty():
		Kit.label(list_strip, "Saves up:", 15, Kit.QUIET)
		for good in list["waits"]:
			Kit.good_amount(list_strip, good, str(int(list["waits"][good])), Kit.WARN, 15, 22)
	if _world.has_method("text_scale"):
		preload("res://scripts/ui/touch_sizes.gd").apply(list_strip, _world.text_scale())

func _build_card() -> void:
	Kit.clear(card)
	var p := perk(picked.get(branch, ""))
	if p.is_empty():
		return
	var color: Color = LOOK[branch]["color"]
	var owned: bool = p["learned"]
	var head := Kit.row(card, 10)
	var medal := PanelContainer.new()
	medal.add_theme_stylebox_override("panel", Kit.skin(color if owned else DARK.lerp(color, 0.26), color, 24, 2, 9))
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(medal)
	Kit.picture(medal, art(p["icon"]), 28, Kit.INK if owned else Kit.PALE)
	var words := Kit.column(head, 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Kit.row(words, 8)
	Kit.title(title, p["name"], 22).name = "PerkName"
	if int(p["level"]) > 0:
		Kit.label(title, "Level %d" % int(p["level"]), 16, color.darkened(0.55)).name = "PerkLevel"
	Kit.label(words, p["text"], 16, Kit.TEXT, true).name = "PerkText"
	if not p["gains"].is_empty():
		_gains(p, color)
	if p["fork"] != "" and not owned and p["block"] != "fork":
		Kit.label(card, "This or %s, not both" % p["fork_name"], 15, Kit.WARN, true).name = "Fork"
	var there: bool = int(p["level"]) >= int(p["new_at"])
	_line("star", p["new"] if there else "Level %d: %s" % [int(p["new_at"]), p["new"]], there).name = "New"
	if not p["recipes"].is_empty():
		var line := Kit.flow(card, 18)
		line.name = "Recipes"
		line.add_theme_constant_override("v_separation", 2)
		for r in p["recipes"]:
			_recipe(line, r)
	for pair in p["pairs"]:
		_line(pair["icon"], "With %s: %s" % [pair["with"], str(pair["text"]).left(1).to_lower() + str(pair["text"]).substr(1)], pair["on"]).name = "Pair"
	Kit.space(card).size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not p["done"]:
		_price(p, color)
	var buttons := Kit.row(card, 8)
	if there and not p["recipes"].is_empty():
		Kit.button(buttons, "Show", func(): show_recipe.emit(p["id"]), true, null, 110).name = "Show"
	var say := button_text(p)
	var main := Kit.button(buttons, say[0], func(): _act(p), not p["done"])
	main.name = "Act"
	main.disabled = not say[1]
	if int(p["coins"]) > 0 and not p["short"] and str(p["block"]) in ["", "goods"]:
		Kit.coin_button(buttons, int(p["coins"]), p["block"] == "", func(): _act(p, true), 170)
	# The list: once more takes the last one off again.
	if int(p["listed"]) > 0 or (p["can_list"] and str(p["block"]) != ""):
		var on := int(p["listed"]) > 0
		var b := Kit.button(buttons, "On the list" if on else "Buy for me", func(): _act(p, false, "unlist" if on else "list"), false, null, 132)
		b.name = "List"
		if on:
			Kit.painted(b, Kit.PICKED, Kit.PICKED_EDGE, Kit.GOOD)
	if main.disabled:
		main.add_theme_stylebox_override("disabled", Kit.skin(Kit.WELL, Kit.LIP, 14, 2))
		main.add_theme_color_override("font_disabled_color", Kit.QUIET)
	if _world != null and _world.has_method("text_scale"):
		preload("res://scripts/ui/touch_sizes.gd").apply(card, _world.text_scale())

## A line with a picture: green once it is so.
func _line(icon: String, text: String, on: bool) -> Control:
	var line := Kit.row(card, 7)
	Kit.picture(line, art(icon), 22, Kit.GOOD if on else Kit.QUIET).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.label(line, text, 16, Kit.GOOD if on else Kit.TEXT, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line

func _act(p: Dictionary, coins: bool = false, action: String = "learn") -> void:
	command.emit({"cmd": "skills", "action": action, "id": p["id"], "coins": coins})
	_key = ""
	_redraw()

## 2 metal + 1 fuel -> 1 steel, as pictures.
func _recipe(parent: Control, r: Dictionary) -> void:
	var line := Kit.row(parent, 5)
	var first := true
	for g in r["in"]:
		if not first:
			Kit.label(line, "+", 16, Kit.QUIET)
		first = false
		Kit.good_amount(line, g, str(int(r["in"][g])), Kit.TEXT, 16, 24)
	Kit.label(line, "→", 17, Kit.QUIET)
	for g in r["out"]:
		Kit.good_amount(line, g, str(int(r["out"][g])), Kit.GOOD, 17, 26)

## What it gives now and at the next level: a picture, "+8% → +16%".
func _gains(p: Dictionary, color: Color) -> void:
	var line := Kit.flow(card, 22)
	line.name = "Gains"
	for g in p["gains"]:
		var one := Kit.row(line, 7)
		var good: bool = _world.sim.inventory.KINDS.has(g["icon"])
		Kit.picture(one, Kit.good_texture(g["icon"]) if good else art(g["icon"]), 28, Color.WHITE)
		if p["done"] or is_equal_approx(g["now"], g["next"]):
			Kit.label(one, written(g["form"], g["now"]), 20 if p["done"] else 18, Kit.TITLE if p["done"] else Kit.QUIET)
			continue
		Kit.label(one, written(g["form"], g["now"]), 18, Kit.QUIET)
		Kit.label(one, "→", 17, Kit.QUIET)
		Kit.label(one, written(g["form"], g["next"]), 20, Kit.GOOD)

## A figure of the data as the player reads it.
static func written(form: String, value: float) -> String:
	var plain := str(snappedf(value, 0.01)).trim_suffix(".0")
	var part := str(roundi(value * 100.0))
	match form:
		"percent":
			return "+%s%%" % part
		"less":
			return "-%s%%" % part if value > 0.0 else "0%"
		"share":
			return "%s%%" % part
		"plus":
			return "+%s" % plain
		"times":
			return "×%s" % plain
		"every":
			return "1 of %s" % plain if value > 0.0 else "0"
	return plain

## What it costs; have / need for what is short. A short good can be tapped: it opens the stock on it. The coin
## chip says how much of a price coins may pay when too much is missing; else the coin button has their number. The
## bar under it is the whole price: your goods, then what coins stand in for; it must be full.
func _price(p: Dictionary, color: Color) -> void:
	var line := Kit.flow(card, 10)
	line.name = "Price"
	for g in p["cost"]:
		var need := int(p["cost"][g])
		var have := int(p["have"].get(g, 0))
		var text := "%d/%d" % [have, need] if have < need else str(need)
		if have >= need:
			var there := Kit.amount(line, Kit.good_texture(g), text, Kit.TEXT, 18, 30)
			there.custom_minimum_size.y = 48
			there.tooltip_text = Kit.words(g)
			continue
		var b := Kit.button(line, text, func(): open_stock.emit(g), false, Kit.good_texture(g), 78)
		b.name = "Short_" + str(g)
		b.tooltip_text = Kit.words(g)
		b.add_theme_color_override("font_color", Kit.WARN)
		b.add_theme_constant_override("icon_max_width", 30)
		b.add_theme_stylebox_override("normal", Kit.key(Color("#fff0e2"), Color("#e5a878"), 13, 6))
	if p["short"]:
		_chip(line, Kit.texture("coins"), "max %d%%" % roundi(float(p["coin_share"]) * 100.0), Kit.QUIET, Color(Kit.COIN, 0.5))

	var bar := Control.new()
	bar.name = "PriceBar"
	bar.custom_minimum_size.y = 13
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bar)
	var goods := float(p["paid"])
	var coins := minf(1.0 - goods, float(p["coin_share"])) if int(p["coins"]) > 0 else 0.0
	bar.draw.connect(func():
		bar.draw_style_box(Kit.skin(Kit.WELL, Kit.LIP, 6, 1, 0), Rect2(Vector2.ZERO, bar.size))
		if goods > 0.0:
			bar.draw_style_box(Kit.skin(color.darkened(0.12), color, 6, 0, 0), Rect2(0, 0, bar.size.x * goods, bar.size.y))
		if coins > 0.0:
			bar.draw_style_box(Kit.skin(Color(Kit.PRIMARY, 0.55 if p["short"] else 1.0), Kit.PRIMARY, 6, 0, 0), Rect2(bar.size.x * goods, 0, bar.size.x * coins, bar.size.y)))

func _chip(parent: Control, picture: Texture2D, text: String, color: Color, tint: Color = Color.WHITE) -> void:
	var line := Kit.amount(parent, picture, text, color, 17, 26, tint)
	line.custom_minimum_size.y = 48
