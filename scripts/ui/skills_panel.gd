extends PanelContainer
## The Skills sheet: four branches, one tree at a time, one card with one button. Bottom to top, so the
## first perks and the button sit under the thumb and the big choice is what you look up to.
## It draws only sim.skills.view() and knows no rules; every change is one sim command.
##  * learned: filled in the branch colour and glowing; its links light up and carry sparks;
##  * can learn: a full ring that beats; with goods missing the ring is only filled as far as you got;
##  * locked: dark, with a small lock. The left rail shows how far the branch has grown.
signal command(cmd: Dictionary)
## "Show" on a perk that opened a recipe: the world selects a fitting machine or opens Build.
signal show_recipe(perk_id: String)
signal open_stock(good: String)
signal open_gear()

const Kit = preload("res://scripts/ui/kit.gd")
const BRANCHES := ["make", "gather", "fight", "trade"]
const LOOK := {
	"make": {"name": "Make", "icon": "hammer", "color": Color("#ff9d4d"), "grows": "Make grows when machines work."},
	"gather": {"name": "Gather", "icon": "axe", "color": Color("#9adb6b"), "grows": "Gather grows with all you gather."},
	"fight": {"name": "Fight", "icon": "swords", "color": Color("#f57b72"), "grows": "Fight grows when you clear nests."},
	"trade": {"name": "Trade", "icon": "handshake", "color": Color("#69c4f2"), "grows": "Trade grows with coins and gifts."},
}
const ROWS := 4
const GUTTER := 44.0
const NODE := 34.0          # radius of a perk
const NAME_GAP := 6.0
const PAD := 8.0             # air above the top row and below the bottom one
const NAME_HEIGHT := 22.0
const GROUND := Color("#0e1a15")
const DARK := Color("#1b2b23")
const DARK_EDGE := Color("#3a5144")
const CREAM := Color("#fff3d2")
## Taking a perk back needs a second tap within this time.
const SURE_MSEC := 4000
const BURST_SECONDS := 0.7
const SPARK_SPEED := 0.45

## Stars to spend now: 0 while no perk can be learned with them, so the badge on the tab never nags.
var free_points := 0
var branch := "make"
var picked: Dictionary = {}       # branch -> perk id
var tabs: Dictionary = {}         # branch -> {button, bar, label, dot}
var tree: Control
var nodes: Dictionary = {}        # perk id -> Button (the tap area)
var card: VBoxContainer
var stars                         # HBoxContainer in the sheet's header, may be gone
var gear_button: Button
var _stars_label
var _names: Dictionary = {}       # perk id -> Label
var _world
var _view: Dictionary = {}
var _gifts: Dictionary = {}
var _key := ""
var _wanted := ""                 # open_perk before the sheet was drawn
var _sure_until := 0
var _at: Dictionary = {}          # perk id -> centre in the tree
var _lines: Array = []            # {points, lit, live}
var _pulse: Control
var _clock := 0.0
var _glows := false
var _bursts: Dictionary = {}      # perk id -> clock when it was learned
var _nodes_of := ""
static var _halo_art: GradientTexture2D
static var _art: Dictionary = {}  # icon name -> Texture2D

## Kept, because the tree draws them itself: nothing else holds the pictures between two frames.
static func art(icon: String) -> Texture2D:
	if not _art.has(icon):
		_art[icon] = Kit.texture("cog")
		for folder in ["ui", "skills"]: # the skills ones are drawn larger, so they win
			var path := "res://assets/ui/icons/%s/%s.svg" % [folder, icon]
			if ResourceLoader.exists(path):
				_art[icon] = load(path)
	return _art[icon]

static func gift_art(kind: String) -> Texture2D:
	var path := "res://assets/ui/icons/gifts/%s.svg" % kind
	return load(path) if ResourceLoader.exists(path) else art("gift")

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
	var strip := Kit.row(page, 6)
	strip.name = "Branches"
	for id in BRANCHES:
		_make_tab(strip, id)
	tree = Control.new()
	tree.name = "Tree"
	tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size = Vector2(0, 420)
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
	gear_button = Kit.button(tree, "", func(): open_gear.emit(), false, Kit.texture("backpack"), 48)
	gear_button.name = "Gear"
	gear_button.tooltip_text = "Gear"
	gear_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	gear_button.offset_left = -54
	gear_button.offset_right = -6
	gear_button.offset_top = 6
	gear_button.offset_bottom = 54
	card = Kit.card(page, 6)
	card.name = "PerkCard"
	card.custom_minimum_size.y = 200
	hide()
	set_process(false)

## The free stars stand in the header of the sheet, which empties that corner whenever the view changes.
func _show_stars(sheet) -> void:
	if sheet == null or sheet.get("header_right") == null or (is_instance_valid(stars) and not stars.is_queued_for_deletion()):
		return
	stars = Kit.row(sheet.header_right, 4)
	stars.name = "Stars"
	stars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.picture(stars, art("star"), 22, Kit.COIN)
	_stars_label = Kit.label(stars, "", 20, Kit.COIN)

## [hammer] Make 2, a thin bar to the next level, and a dot while a perk waits there.
func _make_tab(strip: Control, id: String) -> void:
	var look: Dictionary = LOOK[id]
	var b := Button.new()
	b.name = "Tab_" + id
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.tooltip_text = look["name"]
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, Kit.skin(Kit.CARD, Kit.CARD_EDGE))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, Kit.skin(Kit.CARD.lerp(look["color"], 0.22), look["color"], 10, 2))
	var line := Kit.row(b, 5)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_bottom = -6
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.picture(line, art(look["icon"]), 20, look["color"])
	var caption := Kit.label(line, look["name"], 16)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", Kit.skin(GROUND, GROUND, 2, 0, 0))
	bar.add_theme_stylebox_override("fill", Kit.skin(look["color"], look["color"], 2, 0, 0))
	b.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 10
	bar.offset_right = -10
	bar.offset_top = -10
	bar.offset_bottom = -6
	var dot := Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", Kit.skin(Kit.COIN, GROUND, 7, 2, 0))
	b.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -12
	dot.offset_right = 2
	dot.offset_top = -2
	dot.offset_bottom = 12
	b.pressed.connect(func(): _show_branch(id))
	strip.add_child(b)
	tabs[id] = {"button": b, "bar": bar, "label": caption, "dot": dot}

func _show_branch(id: String) -> void:
	branch = id
	_sure_until = 0
	_key = ""
	_redraw()

func _pick(id: String) -> void:
	picked[branch] = id
	_sure_until = 0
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
	if is_instance_valid(stars):
		stars.visible = shown
	var skills = world.sim.skills
	var points: int = skills.points()
	free_points = points if points > 0 and BRANCHES.any(func(id): return skills.can_learn_any(id)) else 0
	if not shown:
		_sure_until = 0
		return
	_show_stars(world.management_sheet)
	if is_instance_valid(stars):
		_stars_label.text = str(points)
	_redraw()

func _redraw() -> void:
	if _world == null or not visible:
		return
	var skills = _world.sim.skills
	if _wanted != "":
		for id in BRANCHES:
			if skills.view(id)["perks"].any(func(p): return p["id"] == _wanted):
				branch = id
				picked[id] = _wanted
		_wanted = ""
	var fresh: Dictionary = skills.view(branch)
	_gifts = _world.sim.village_orders.gifts
	var sure := Time.get_ticks_msec() < _sure_until
	var tab_state := []
	for id in BRANCHES:
		tab_state.append([skills.level(id), skills.can_learn_any(id), fresh["progress"] if id == branch else -1.0])
	var key := var_to_str([branch, picked.get(branch, ""), fresh, _gifts, tab_state, sure])
	if key == _key:
		return
	_key = key
	# A perk that was open a moment ago and is learned now lights up with a short burst.
	for p in fresh["perks"]:
		var before := perk(p["id"])
		if p["learned"] and not before.is_empty() and not before["learned"]:
			_bursts[p["id"]] = _clock
	_view = fresh
	for id in BRANCHES:
		var t: Dictionary = tabs[id]
		t["button"].set_pressed_no_signal(id == branch)
		t["label"].text = "%s %d" % [LOOK[id]["name"], skills.level(id)]
		t["dot"].visible = skills.can_learn_any(id)
		t["bar"].value = fresh["progress"] if id == branch else skills.view(id)["progress"]
	if perk(picked.get(branch, "")).is_empty():
		picked[branch] = _first_pick()
	gear_button.visible = branch == "fight"
	if _nodes_of != branch:
		_make_nodes()
	_place_nodes()
	_build_card()

## What to look at first: a perk that can be learned, else the lowest one still open.
func _first_pick() -> String:
	var rest: Array = _view["perks"].filter(func(p): return not p["learned"] and not p["twin"])
	for block in ["", "goods", "gifts"]:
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
		l.add_theme_color_override("font_color", CREAM if p["learned"] or p["twin"] else (Kit.TEXT if _open(p) else Color("#8b9c8f")))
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
			var lit: bool = parent["learned"] or parent["twin"]
			_lines.append({"points": points, "lit": lit, "live": lit and (p["learned"] or p["twin"] or _open(p))})
	_glows = not _bursts.is_empty() or _view["perks"].any(func(p): return p["learned"] or p["twin"] or p["block"] == "")
	tree.queue_redraw()
	_pulse.queue_redraw()

## Level and link are there: only a star, goods or gifts may be missing.
static func _open(p: Dictionary) -> bool:
	return p["block"] in ["", "point", "goods", "gifts", "fight"]

## How much of the price you have, 0..1.
func _paid(p: Dictionary) -> float:
	if p["block"] == "":
		return 1.0
	var need := 0
	var got := 0
	for g in p["cost"]:
		need += int(p["cost"][g])
		got += mini(int(p["have"].get(g, 0)), int(p["cost"][g])) if int(p["coins"]) == 0 else int(p["cost"][g])
	for g in p["gifts"]:
		need += int(p["gifts"][g])
		got += mini(_gift_count(g), int(p["gifts"][g]))
	return float(got) / need if need > 0 else 1.0

func _gift_count(kind: String) -> int:
	if kind != "any":
		return int(_gifts.get(kind, 0))
	var all := 0
	for k in _gifts:
		all += int(_gifts[k])
	return all

# --- the tree ------------------------------------------------------------------------------------
func _draw_tree() -> void:
	if _view.is_empty():
		return
	var color: Color = LOOK[branch]["color"]
	var size := tree.size
	tree.draw_style_box(Kit.skin(GROUND, DARK_EDGE.lerp(color, 0.25), 14, 1, 0), Rect2(Vector2.ZERO, size))
	# The branch glows from its root; more of the tree lights up as it grows.
	var grown := clampf((int(_view["level"]) + float(_view["progress"])) / ROWS, 0.0, 1.0)
	var middle := (size.x + GUTTER) / 2.0
	var reach := size.y * lerpf(0.55, 1.05, grown)
	tree.draw_texture_rect(_halo(), Rect2(middle - 300, size.y - reach, 600, reach * 2.0), false, Color(color, 0.20))
	tree.draw_texture_rect(art(LOOK[branch]["icon"]), Rect2(middle - 120, size.y * 0.5 - 120, 240, 240), false, Color(color, 0.045))
	_draw_rail(color, size, grown)
	for line in _lines:
		if line["lit"]:
			tree.draw_polyline(line["points"], Color(color, 0.16), 12.0, true)
			tree.draw_polyline(line["points"], color if line["live"] else color.darkened(0.45), 4.0, true)
		else:
			tree.draw_polyline(line["points"], Color("#2c4035"), 3.0, true)
	var top: Array = _view["perks"].filter(func(p): return int(p["tier"]) == ROWS)
	if top.size() == 2:
		_draw_or(_at[top[0]["id"]], _at[top[1]["id"]], color)
	for p in _view["perks"]:
		# A dark plate keeps the name readable where a link passes behind it.
		var l: Label = _names[p["id"]]
		var wide := minf(l.size.x, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 16.0)
		tree.draw_style_box(Kit.skin(Color(GROUND, 0.86), GROUND, 9, 0, 0), Rect2(_at[p["id"]].x - wide / 2.0, l.position.y, wide, l.size.y))
		_draw_node(p, _at[p["id"]], color)

## The gutter: a rail that fills with the branch's level, and one numbered stop per row.
func _draw_rail(color: Color, size: Vector2, grown: float) -> void:
	var x := GUTTER / 2.0 + 2.0
	var row := (size.y - PAD * 2.0) / ROWS
	var shift := (NAME_GAP + NAME_HEIGHT) / 2.0
	var bottom := size.y - 12.0
	var first := size.y - PAD - row * 0.5 - shift
	var last := PAD + row * 0.5 - shift
	tree.draw_line(Vector2(x, bottom), Vector2(x, last), DARK_EDGE, 4.0, true)
	var level := int(_view["level"])
	var from := bottom if level == 0 else first - (level - 1) * row
	var to := first - level * row if level < ROWS else last
	var y := lerpf(from, to, clampf(float(_view["progress"]), 0.0, 1.0)) if level < ROWS else last
	if grown > 0.0:
		tree.draw_line(Vector2(x, bottom), Vector2(x, y), Color(color, 0.25), 10.0, true)
		tree.draw_line(Vector2(x, bottom), Vector2(x, y), color, 4.0, true)
	var font := get_theme_default_font()
	for i in ROWS:
		var c := Vector2(x, first - i * row)
		var reached := level > i
		if i > 0:
			tree.draw_dashed_line(Vector2(GUTTER + 6, c.y + row * 0.5 + shift), Vector2(size.x - 12, c.y + row * 0.5 + shift), Color(DARK_EDGE, 0.55), 1.0, 5.0)
		tree.draw_circle(c, 15.0, color if reached else DARK, true, -1.0, true)
		tree.draw_circle(c, 15.0, color.lightened(0.35) if reached else DARK_EDGE, false, 2.0, true)
		tree.draw_string(font, c + Vector2(-15, 6), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 30, 17, Kit.INK if reached else Color("#8b9c8f"))

## The big choice: one of the two.
func _draw_or(a: Vector2, b: Vector2, color: Color) -> void:
	var c := (a + b) / 2.0
	tree.draw_dashed_line(Vector2(minf(a.x, b.x) + NODE + 10, c.y), Vector2(maxf(a.x, b.x) - NODE - 10, c.y), Color(color, 0.5), 2.0, 6.0)
	tree.draw_style_box(Kit.skin(DARK, Color(color, 0.7), 13, 1, 0), Rect2(c - Vector2(21, 13), Vector2(42, 26)))
	tree.draw_string(get_theme_default_font(), c + Vector2(-21, 5), "or", HORIZONTAL_ALIGNMENT_CENTER, 42, 16, CREAM)

func _draw_node(p: Dictionary, c: Vector2, color: Color) -> void:
	var owned: bool = p["learned"] or p["twin"]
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
	elif p["block"] == "choice":
		fill = GROUND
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
			tree.draw_arc(c, NODE - 1.5, -PI / 2.0, -PI / 2.0 + TAU * part, 48, color if p["block"] != "point" else Color(color, 0.55), 4.0, true)
	var ink := Kit.INK if owned else (Color.WHITE if open else Color(1, 1, 1, 0.34))
	if p["block"] == "choice" and not owned:
		ink.a = 0.2
	tree.draw_texture_rect(art(p["icon"]), Rect2(c - Vector2(18, 18), Vector2(36, 36)), false, ink)
	if p["id"] == picked.get(branch, ""):
		tree.draw_circle(c, NODE + 6.0, CREAM, false, 3.0, true)
	if p["learned"]:
		_draw_badge(c, "check", color)
	elif p["twin"]:
		_draw_badge(c, "link", color)
	elif not open:
		_draw_badge(c, "lock", Color("#8b9c8f"))

func _draw_badge(c: Vector2, icon: String, color: Color) -> void:
	var at := c + Vector2(NODE, NODE) * 0.72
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
		if p["learned"] or p["twin"]:
			_light(c, NODE * 1.9, Color(color, 0.16 + 0.06 * beat))
		elif p["block"] == "":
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
## The one button of a perk: [text, can be tapped]. Every `block` of view() has its words here.
static func button_text(p: Dictionary, branch_id: String, sure: bool) -> Array:
	if p["learned"]:
		if not p["holds"].is_empty():
			return [p["words"] if p["words"] != "" else "Another skill needs it", false]
		return ["Goods are not returned. Take back?" if sure else "Take back", true]
	if p["twin"]:
		return ["You know this", false]
	match str(p["block"]):
		"":
			return ["Learn", true]
		"goods", "gifts":
			return ["Learn", false]
		"point":
			return ["Needs a star", false]
		"fight":
			return ["After the fight", false]
		"level":
			return ["%s %d" % [LOOK[branch_id]["name"], int(p["tier"])], false]
	# link: "First: Steel"; choice: "You chose Big works".
	return [p["words"] if p["words"] != "" else "Locked", false]

func _build_card() -> void:
	Kit.clear(card)
	var p := perk(picked.get(branch, ""))
	if p.is_empty():
		return
	var color: Color = LOOK[branch]["color"]
	var owned: bool = p["learned"] or p["twin"]
	var head := Kit.row(card, 10)
	var medal := PanelContainer.new()
	medal.add_theme_stylebox_override("panel", Kit.skin(color if owned else DARK.lerp(color, 0.26), color, 24, 2, 9))
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(medal)
	Kit.picture(medal, art(p["icon"]), 28, Kit.INK if owned else Color.WHITE)
	var words := Kit.column(head, 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.label(words, p["name"], 20, Kit.TITLE).name = "PerkName"
	Kit.label(words, p["text"], 16, Kit.TEXT, true).name = "PerkText"
	if not owned:
		Kit.amount(head, art("star"), "1", Kit.COIN, 18, 20, Kit.COIN).name = "Star"
	if not p["recipes"].is_empty():
		var line := Kit.flow(card, 18)
		line.name = "Recipes"
		line.add_theme_constant_override("v_separation", 2)
		for r in p["recipes"]:
			_recipe(line, r)
	Kit.space(card).size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not owned:
		_price(p)
	if p["block"] in ["level", "point"] and not owned and p["recipes"].is_empty():
		Kit.label(card, LOOK[branch]["grows"], 15, Kit.QUIET).name = "Grows"
	var buttons := Kit.row(card, 8)
	if owned and not p["recipes"].is_empty():
		Kit.button(buttons, "Show", func(): show_recipe.emit(p["id"]), true, null, 110).name = "Show"
	var sure := Time.get_ticks_msec() < _sure_until
	var say := button_text(p, branch, sure)
	var main := Kit.button(buttons, say[0], func(): _act(p), not p["learned"])
	main.name = "Act"
	main.disabled = not say[1]
	if main.disabled:
		main.add_theme_stylebox_override("disabled", Kit.skin(DARK, DARK_EDGE, 10, 1))
		main.add_theme_color_override("font_disabled_color", Kit.QUIET)
	elif sure:
		main.add_theme_color_override("font_color", Kit.WARN)
	if _world != null and _world.has_method("text_scale"):
		preload("res://scripts/ui/touch_sizes.gd").apply(card, _world.text_scale())

func _act(p: Dictionary) -> void:
	if not p["learned"]:
		command.emit({"cmd": "skills", "action": "learn", "id": p["id"]})
	elif Time.get_ticks_msec() < _sure_until:
		_sure_until = 0
		command.emit({"cmd": "skills", "action": "forget", "id": p["id"]})
	else:
		_sure_until = Time.get_ticks_msec() + SURE_MSEC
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

## What it costs; have / need for what is short. A short good can be tapped: it opens the stock on it. With "Coins will do" a coin chip
## pays for what is short.
func _price(p: Dictionary) -> void:
	var line := Kit.flow(card, 10)
	line.name = "Price"
	for g in p["cost"]:
		var need := int(p["cost"][g])
		var have := int(p["have"].get(g, 0))
		var text := "%d/%d" % [have, need] if have < need else str(need)
		if have >= need or int(p["coins"]) > 0:
			Kit.good_amount(line, g, text, Kit.TEXT if have >= need else Kit.QUIET, 17, 26).custom_minimum_size.y = 48
			continue
		var b := Kit.button(line, "%s %s" % [text, Kit.words(g)], func(): open_stock.emit(g), false, Kit.good_texture(g), 78)
		b.name = "Short_" + str(g)
		b.tooltip_text = Kit.words(g)
		b.add_theme_color_override("font_color", Kit.WARN)
		b.add_theme_constant_override("icon_max_width", 26)
		b.add_theme_stylebox_override("normal", Kit.skin(DARK, Color(Kit.WARN, 0.55), 10, 1, 6))
	if int(p["coins"]) > 0:
		_chip(line, Kit.texture("coins"), str(int(p["coins"])), Kit.COIN, Kit.COIN)
	for kind in p["gifts"]:
		var have := _gift_count(kind)
		var need := int(p["gifts"][kind])
		_chip(line, gift_art(kind), "%d/%d" % [have, need] if have < need else str(need), Kit.TEXT if have >= need else Kit.WARN, gift_tint(_world, kind))

static func gift_tint(world, kind: String) -> Color:
	var row: Dictionary = world.sim.village_orders.gift_def(kind) if world != null and kind != "any" else {}
	return Color(row["color"]) if row.has("color") else Kit.TITLE

func _chip(parent: Control, picture: Texture2D, text: String, color: Color, tint: Color = Color.WHITE) -> void:
	var line := Kit.amount(parent, picture, text, color, 17, 26, tint)
	line.custom_minimum_size.y = 48
