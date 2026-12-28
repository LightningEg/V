extends RefCounted
## Shared pieces for the menus (owner, 2026-12-22: "the menus are not simple at all", "too much text that explains
## nothing"). One look: pictures and numbers first, one short line at the most, big things to tap.
## Since 2026-12-24 (owner: "beautify every single UI", "very hard to navigate") that look is paper: dark ink on light
## cards, full-colour pictures, and what can be tapped stands on a thick lower edge, like a key. Every section has its
## own colour (SECTION), on its button in the bottom bar and on the head of its sheet.
const Art = preload("res://scripts/ui/art.gd")
const Theme_ = preload("res://scripts/view/look/ui_theme.gd")
const GoodsChip = preload("res://scripts/ui/components/goods_chip.gd")
const TEXT := Color("#2a3a33")
const QUIET := Color("#5c685b")
const TITLE := Color("#17403a")
const GOOD := Color("#1a7544")
const WARN := Color("#ab4a0c")
const BAD := Color("#c0392b")
const COIN := Color("#8a5c00")
const HEART := Color("#d8455b")
## The sheet itself, a card on it, and a sunk place: the back of a bar or of a group.
const PAPER := Color("#fbf1dc")
const CARD := Color("#fffdf6")
const CARD_EDGE := Color("#ead9b4")
const WELL := Color("#eddfbd")
## The lower edge of a thing that can be tapped.
const LIP := Color("#d9c391")
const PICKED := Color("#d8f0de")
const PICKED_EDGE := Color("#2f9a66")
const PRIMARY := Color("#ffc13d")
const PRIMARY_LIP := Color("#d58c14")
const INK := Color("#2a2413")
## Over the dark: the skill tree, the shade behind a question, the world itself.
const NIGHT := Color("#17302b")
const CREAM := Color("#fff4dc")
const CREAM_QUIET := Color("#c4d3c8")
## White on a coloured button. Pure white would mean "no wish" to tint_of.
const PALE := Color("#fffffe")
const GOLD := Color("#ffd257")
## Fills of bars, by how good the news is.
const FINE_FILL := Color("#43b377")
const WARN_FILL := Color("#f2a93b")
const BAD_FILL := Color("#e65a47")
## The colour and the picture of every place that has a page.
const SECTION := {
	"faction": [Color("#2f7fd1"), "people"], "build": [Color("#d9701a"), "build"], "routes": [Color("#128d7a"), "trade"],
	"skills": [Color("#7b51c9"), "skills"], "facts": [Color("#cd4640"), "town"], "gear": [Color("#4f6f96"), "gear"],
	"trips": [Color("#2f8a4e"), "trips"], "army": [Color("#4f6f96"), "swords"], "explore": [Color("#2f8a4e"), "map"],
	"map": [Color("#2f8a4e"), "map"], "stock": [Color("#a86a26"), "package"], "help": [Color("#2f7fd1"), "circle-help"],
}

static func clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

## A picture by its name: the full-colour one (assets/ui/icons/color) or, where none is drawn, the line sign.
static func texture(name: String) -> Texture2D:
	var art := Art.of("res://assets/ui/icons/color/%s.svg" % name)
	return art if art != null else glyph(name)

## A white line sign (assets/ui/icons/ui), coloured where it is drawn: arrows, close, and signs on the ground.
static func glyph(name: String) -> Texture2D:
	return Art.of("res://assets/ui/icons/ui/%s.svg" % name)

static var _drawn: Dictionary = {}
## Has its own colours, so no tint may lie on it. The line signs (icons/ui and the like) are white.
static func coloured(art: Texture2D) -> bool:
	if art == null:
		return true
	if not _drawn.has(art):
		var path := art.resource_path
		_drawn[art] = path == "" or ["/icons/color/", "/icons/goods/", "/icons/enemies/", "/thumbs/", "/gifts/", "/tiers/"].any(func(part): return part in path)
	return _drawn[art]

## The tint a picture may have: none for a coloured one (only how faint it is), ink for a line sign without one.
static func tint_of(art: Texture2D, wish: Color) -> Color:
	if coloured(art):
		return Color(1, 1, 1, wish.a)
	return Color(TEXT, wish.a) if wish.r == 1.0 and wish.g == 1.0 and wish.b == 1.0 else wish

## Shows `art` on a picture that is there already, in the colours it may have.
static func repaint(icon: TextureRect, art: Texture2D, tint: Color = Color.WHITE) -> void:
	icon.texture = art
	icon.self_modulate = tint_of(art, tint)

## The picture of a button.
static func set_icon(b: Button, art: Texture2D, width: int = 26, tint: Color = Color.WHITE) -> void:
	b.icon = art
	b.add_theme_constant_override("icon_max_width", width)
	var color := tint_of(art, tint)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_color_override("icon_%s_color" % state, color)
	b.add_theme_color_override("icon_disabled_color", Color(color, 0.45))

## The picture of a weapon or other gear by the name in data/combat.json; one that is not drawn yet shows a sword.
static func item_texture(name: String) -> Texture2D:
	var art := texture(name)
	return art if art != null else texture("sword")

## The face of an enemy kind (assets/ui/icons/enemies, coloured already).
static func enemy_texture(kind: String) -> Texture2D:
	var path := "res://assets/ui/icons/enemies/%s.svg" % kind
	var art := Art.of(path)
	return art if art != null else texture("skull")

static func good_texture(good: String) -> Texture2D:
	var path := GoodsChip.icon_path(good)
	var art := Art.of(path)
	return art if art != null else texture("package")

static func picture(parent: Control, art: Texture2D, size: int = 24, tint: Color = Color.WHITE) -> TextureRect:
	var icon := TextureRect.new()
	repaint(icon, art, tint)
	icon.custom_minimum_size = Vector2(size, size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	return icon

## A compass arrow that keeps its turn: a container sets a child of its own upright again whenever it lays it out.
static func arrow(parent: Control, size: int, tint: Color = Color.WHITE) -> TextureRect:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(size, size)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(holder)
	var icon := picture(holder, texture("navigation"), size, tint)
	icon.size = Vector2(size, size)
	icon.pivot_offset = icon.size * 0.5
	return icon

static func label(parent: Control, text: String, size: int = 16, color: Color = TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 60
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

static func row(parent: Control, gap: int = 8) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

static func flow(parent: Control, gap: int = 6) -> HFlowContainer:
	var r := HFlowContainer.new()
	r.add_theme_constant_override("h_separation", gap)
	r.add_theme_constant_override("v_separation", gap)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

static func column(parent: Control, gap: int = 6) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

static func space(parent: Control) -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(s)
	return s

static func skin(fill: Color, edge: Color, radius: int = 10, border: int = 1, pad: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

## The face of something that can be tapped: a light plate on a thick lower edge.
static func key(fill: Color = CARD, lip: Color = LIP, radius: int = 14, pad: int = 8) -> StyleBoxFlat:
	var s := skin(fill, lip, radius, 2, pad)
	s.border_width_bottom = 5
	s.content_margin_bottom = pad + 2
	return s

## The same key held down: the edge is gone and the face sits lower.
static func key_down(fill: Color, lip: Color, radius: int = 14, pad: int = 8) -> StyleBoxFlat:
	var s := skin(fill, lip, radius, 2, pad)
	s.border_width_top = 3
	s.content_margin_top = pad + 2
	return s

## A paper plate that lies over the world: chips, messages, cards.
static func plate(pad: int = 10, edge: Color = LIP, fill: Color = PAPER, radius: int = 16) -> StyleBoxFlat:
	var s := skin(fill, edge, radius, 2, pad)
	s.shadow_color = Color(0.05, 0.1, 0.08, 0.28)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 3)
	return s

static var _heads: Font
## Titles: the letters of the logo.
static func head(l: Control, size: int = 24, color: Color = TITLE) -> void:
	if _heads == null:
		_heads = Theme_.font(Theme_.FONT_HEAD)
	if _heads != null:
		l.add_theme_font_override("font", _heads)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)

static func title(parent: Control, text: String, size: int = 20, color: Color = TITLE, wrap: bool = false) -> Label:
	var l := label(parent, text, size, color, wrap)
	head(l, size, color)
	return l

## Letters over the world or a picture: light, with a dark rim.
static func over_world(l: Label, color: Color = CREAM, rim: int = 6) -> void:
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", NIGHT)
	l.add_theme_constant_override("outline_size", rim)

## A raised card; returns the column inside it.
static func card(parent: Control, gap: int = 8) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", skin(CARD, CARD_EDGE, 14, 2, 10))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(frame)
	return column(frame, gap)

## A menu page inside the sheet needs no frame of its own.
static func bare(panel: PanelContainer) -> void:
	var s := StyleBoxEmpty.new()
	s.content_margin_top = 6
	panel.add_theme_stylebox_override("panel", s)

static func amount(parent: Control, art: Texture2D, text: String, color: Color = TEXT, size: int = 17, picture_size: int = 26, tint: Color = Color.WHITE) -> HBoxContainer:
	var r := row(parent, 4)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture(r, art, picture_size, tint)
	label(r, text, size, color)
	return r

## A good is never only a picture: the amount and, small beside it, the name.
static func good_amount(parent: Control, good: String, text: String, color: Color = TEXT, size: int = 17, picture_size: int = 26) -> HBoxContainer:
	var r := amount(parent, good_texture(good), text, color, size, picture_size)
	label(r, words(good), 15, QUIET).name = "Name"
	return r

static func coins(parent: Control, text: String, color: Color = COIN, size: int = 17) -> HBoxContainer:
	return amount(parent, texture("coins"), text, color, size, 24)

## A bar in the paper look.
static func bar_look(bar: ProgressBar, fill: Color) -> void:
	bar.add_theme_stylebox_override("background", skin(WELL, LIP, 8, 1, 0))
	bar.add_theme_stylebox_override("fill", skin(fill, fill, 8, 0, 0))

## How good a friend a village is, in words, and how far it is to the next step: "Partner 1300/2500" (owner,
## 2026-12-27: "No hearts").
## `how`: friend_view of sim_neighbors, plain figures, because a card compares its whole model.
static func friend(parent: Control, how: Dictionary) -> HBoxContainer:
	var r := row(parent, 6)
	r.name = "Friend"
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label(r, str(how["name"]), 16, QUIET if int(how["level"]) == 0 else GOOD).name = "Level"
	if int(how["next"]) > 0:
		label(r, "%d/%d" % [how["points"], int(how["points"]) + int(how["next"])], 15, QUIET).name = "Points"
	return r

static func primary(b: Button) -> void:
	painted(b, PRIMARY, PRIMARY_LIP, INK)

## A button in a colour of its own.
static func painted(b: Button, fill: Color, lip: Color, letters: Color) -> void:
	b.add_theme_stylebox_override("normal", key(fill, lip))
	b.add_theme_stylebox_override("hover", key(fill.lightened(0.12), lip))
	b.add_theme_stylebox_override("pressed", key_down(fill.darkened(0.08), lip))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, letters)
	if b.icon != null and not coloured(b.icon):
		set_icon(b, b.icon, b.get_theme_constant("icon_max_width"), letters)

static func button(parent: Node, caption: String, action: Callable, main: bool = false, art: Texture2D = null, width: int = 0) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(maxi(width, 48), 48)
	b.add_theme_font_size_override("font_size", 16)
	if width == 0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if art != null:
		set_icon(b, art)
		if caption == "":
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if main:
		primary(b)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## The second way to pay (owner, 2026-12-26: "split it into normal button and buy for coins"): always in the colour of
## coins and with their number. The button beside it never takes any.
static func coin_button(parent: Node, coins: int, enough: bool, action: Callable, width: int = 132) -> Button:
	var b := button(parent, "Buy for %d" % coins, action, false, texture("coins"), width)
	painted(b, Color("#fff0c4"), Color("#d6a326"), COIN)
	b.name = "BuyCoins"
	b.disabled = not enough
	b.tooltip_text = "Uses the goods you have and pays the missing ones in coins"
	return b

## A flat choice: picture left, name and what it does beside it.
static func choice(parent: Control, art: Texture2D, title: String, text: String, picked: bool, action: Callable) -> Button:
	var b := tile(parent, art, title, picked, action)
	var old := b.get_child(0)
	b.remove_child(old)
	old.free()
	b.custom_minimum_size = Vector2(148, 54)
	var line := row(b, 8)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	picture(line, art, 32)
	var words := column(line, 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	label(words, title, 16)
	label(words, text, 13, QUIET)
	return b

## The two faces of a thing that can be picked.
static func picks(b: Button, pad: int = 8) -> void:
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, key(CARD, LIP, 14, pad))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, skin(PICKED, PICKED_EDGE, 14, 3, pad))

## A row of tabs: a sunk track, the open one a light key on it.
static func track(parent: Control) -> HBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", skin(WELL, WELL, 16, 0, 4))
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(frame)
	return row(frame, 4)

static func tab(b: Button) -> void:
	var off := StyleBoxEmpty.new()
	off.set_content_margin_all(8)
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, off)
		b.add_theme_color_override("font_color" if state == "normal" else "font_hover_color", QUIET)
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, key(CARD, LIP, 13, 8))
		b.add_theme_color_override("font_%s_color" % state, TITLE)

## The way out: the same big red key at the upper right of everything that can be closed (owner, 2026-12-24: "when I
## click on a land or a popup it is hard to make it go away").
static func close_button(parent: Control, action: Callable, side: int = 52) -> Button:
	var b := button(parent, "", action, false, texture("close"), side)
	b.custom_minimum_size = Vector2(side, side)
	b.name = "Close"
	b.tooltip_text = "Close"
	painted(b, Color("#e65a47"), Color("#a83526"), Color.WHITE)
	set_icon(b, b.icon, 28, PALE)
	return b

## A square to pick: a picture, a name and (optional) a price in coins. Picked ones light up.
static func tile(parent: Control, art: Texture2D, caption: String, picked: bool, action: Callable, price: String = "", price_color: Color = COIN) -> Button:
	var b := Button.new()
	b.name = "Tile_" + caption.replace(" ", "_").to_lower()
	b.set_meta("caption", caption)
	b.toggle_mode = true
	b.set_pressed_no_signal(picked)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(106, 88 if price != "" else 72)
	b.tooltip_text = caption
	picks(b)
	var c := column(b, 2)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	picture(c, art, 38).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label(c, caption, 15).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if price != "":
		coins(c, price, price_color, 15).alignment = BoxContainer.ALIGNMENT_CENTER
	b.pressed.connect(action)
	parent.add_child(b)
	return b

static func words(id: String) -> String:
	if id == "slugs":
		return "Steel rounds"
	return id.replace("_", " ").capitalize()
