extends RefCounted
## Shared pieces for the menus (owner, 2026-12-22: "the menus are not simple at all", "too much text that explains
## nothing"). One look: pictures and numbers first, one short line at the most, big things to tap.
const Art = preload("res://scripts/ui/art.gd")
const GoodsChip = preload("res://scripts/ui/components/goods_chip.gd")
const TEXT := Color("#eef0e4")
const QUIET := Color("#a9b8ab")
const TITLE := Color("#ffe4a8")
const GOOD := Color("#a5ebc3")
const WARN := Color("#ffc98a")
const COIN := Color("#f0cd6a")
const HEART := Color("#ef9a8f")
const CARD := Color("#24382d")
const CARD_EDGE := Color("#24382d") ## the same as CARD: a card is a plate, not a box
const PICKED := Color("#21483e")
const PICKED_EDGE := Color("#8adec0")
const PRIMARY := Color("#d6b04a")
const INK := Color("#16241c")

static func clear(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

## A white line icon (assets/ui/icons/ui), coloured where it is drawn. Imported like every texture, so an
## exported game has it too.
static func texture(name: String) -> Texture2D:
	return Art.of("res://assets/ui/icons/ui/%s.svg" % name)

## The picture of a weapon or other gear by the name in data/combat.json; one that is not drawn yet shows a sword.
static func item_texture(name: String) -> Texture2D:
	return texture(name if ResourceLoader.exists("res://assets/ui/icons/ui/%s.svg" % name) else "sword")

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
	icon.texture = art
	icon.self_modulate = tint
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

## A raised card; returns the column inside it.
static func card(parent: Control, gap: int = 8) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", skin(CARD, CARD_EDGE))
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(frame)
	return column(frame, gap)

## A menu page inside the sheet needs no frame of its own.
static func bare(panel: PanelContainer) -> void:
	var s := StyleBoxEmpty.new()
	s.content_margin_top = 6
	panel.add_theme_stylebox_override("panel", s)

static func amount(parent: Control, art: Texture2D, text: String, color: Color = TEXT, size: int = 17, picture_size: int = 22, tint: Color = Color.WHITE) -> HBoxContainer:
	var r := row(parent, 4)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picture(r, art, picture_size, tint)
	label(r, text, size, color)
	return r

## A good is never only a picture: the amount and, small beside it, the name.
static func good_amount(parent: Control, good: String, text: String, color: Color = TEXT, size: int = 17, picture_size: int = 22) -> HBoxContainer:
	var r := amount(parent, good_texture(good), text, color, size, picture_size)
	label(r, words(good), 15, QUIET).name = "Name"
	return r

static func coins(parent: Control, text: String, color: Color = COIN, size: int = 17) -> HBoxContainer:
	return amount(parent, texture("coins"), text, color, size, 20, COIN)

static func hearts(parent: Control, filled: int, total: int = 3) -> HBoxContainer:
	var r := row(parent, 2)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in range(total):
		picture(r, texture("heart" if i < filled else "heart-empty"), 16, HEART)
	return r

static func primary(b: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, skin(PRIMARY if state == "normal" else (Color("#e2c260") if state == "hover" else Color("#b8953a")), PRIMARY, 10, 0))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(key, INK)

static func button(parent: Control, caption: String, action: Callable, main: bool = false, art: Texture2D = null, width: int = 0) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(maxi(width, 48), 48)
	b.add_theme_font_size_override("font_size", 16)
	if width == 0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if art != null:
		b.icon = art
		b.add_theme_constant_override("icon_max_width", 22)
		if caption == "":
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if main:
		primary(b)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## A square to pick: a picture, a name and (optional) a price in coins. Picked ones light up.
## A flat choice: picture left, name and what it does beside it.
static func choice(parent: Control, art: Texture2D, title: String, text: String, picked: bool, action: Callable) -> Button:
	var b := tile(parent, art, title, picked, action)
	var old := b.get_child(0)
	b.remove_child(old)
	old.free()
	b.custom_minimum_size = Vector2(148, 54)
	var line := row(b, 8)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	picture(line, art, 26)
	var words := column(line, 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	label(words, title, 16)
	label(words, text, 13, QUIET)
	return b

static func tile(parent: Control, art: Texture2D, caption: String, picked: bool, action: Callable, price: String = "", price_color: Color = COIN) -> Button:
	var b := Button.new()
	b.name = "Tile_" + caption.replace(" ", "_").to_lower()
	b.set_meta("caption", caption)
	b.toggle_mode = true
	b.set_pressed_no_signal(picked)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(106, 88 if price != "" else 72)
	b.tooltip_text = caption
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, skin(CARD, CARD_EDGE))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, skin(PICKED, PICKED_EDGE, 10, 3))
	var c := column(b, 2)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	picture(c, art, 34).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	label(c, caption, 15).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if price != "":
		coins(c, price, price_color, 15).alignment = BoxContainer.ALIGNMENT_CENTER
	b.pressed.connect(action)
	parent.add_child(b)
	return b

static func words(id: String) -> String:
	return id.replace("_", " ").capitalize()
