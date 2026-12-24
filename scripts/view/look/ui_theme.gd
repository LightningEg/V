extends RefCounted
## UI look in one place: fonts, colours, icons. Fonts are Fredoka and, for titles, Lilita One like the logo (both OFL);
## the line signs are Lucide (ISC). The light paper look and its colours are in scripts/ui/kit.gd.
## Hook (once, at start-up):  get_tree().root.theme = UiTheme.build()
## Icons load at runtime from SVG text, so they need no import step:
##   UiTheme.icon("tree-pine", UiTheme.COLOR["text"], 24)  -> Texture2D
const FONT_BODY := "res://assets/look/fonts/fredoka-latin-500-normal.woff2"
const FONT_STRONG := "res://assets/look/fonts/fredoka-latin-600-normal.woff2"
const FONT_HEAD := "res://assets/look/fonts/lilita-one-latin-400-normal.woff2"
## Arrows, stars and marks: the fonts have none, and looking for one in the fonts of the phone takes 2 ms a text.
const FONT_SIGNS := "res://assets/look/fonts/outpost-signs.woff2"
const ICON_DIR := "res://assets/look/icons/"
const COLOR := {
	"panel": Color("#1F241E"), "panel_raised": Color("#2A3027"), "edge": Color("#5C6650"),
	"text": Color("#ECE6D6"), "quiet": Color("#A7A58F"), "accent": Color("#E3B261"), "warn": Color("#C9714E"),
	"wood": Color("#C08A52"), "scrap": Color("#A9B0B2"), "food": Color("#C9714E"), "water": Color("#7FA4B5"),
}
const BODY_SIZE := 17
static var _fonts: Dictionary = {}

static func font(path: String) -> Font:
	if not _fonts.has(path):
		var f: Font = load(path) if ResourceLoader.exists(path) else null
		if f == null and FileAccess.file_exists(path):
			var ff := FontFile.new()
			ff.load_dynamic_font(path)
			f = ff
		if f != null and path != FONT_SIGNS and font(FONT_SIGNS) != null:
			f.fallbacks = [font(FONT_SIGNS)]
		_fonts[path] = f
	return _fonts[path]

static func build() -> Theme:
	var theme := Theme.new()
	var body := font(FONT_BODY)
	if body:
		theme.default_font = body
		ThemeDB.fallback_font = body        # reaches every Control, including ones under CanvasLayers
		ThemeDB.get_default_theme().default_font = body
	theme.default_font_size = BODY_SIZE
	var head := font(FONT_HEAD)
	if head:
		theme.set_font("font", "HeaderLarge", head)
		theme.set_type_variation("HeaderLarge", "Label")
		theme.set_font_size("font_size", "HeaderLarge", 22)
	var ink := Color("#2a3a33")
	theme.set_color("font_color", "Label", ink)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		for kind in ["Button", "OptionButton"]:
			theme.set_color(state, kind, ink)
	for kind in ["Button", "OptionButton"]:
		theme.set_color("font_disabled_color", kind, Color("#6f6a56"))
	var lip := Color("#d9c391")
	var panel := _flat(Color("#fbf1dc"), lip, 16, 2, 10)
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_stylebox("panel", "PopupMenu", panel)
	theme.set_color("font_color", "PopupMenu", ink)
	theme.set_color("font_hover_color", "PopupMenu", ink)
	theme.set_stylebox("hover", "PopupMenu", _flat(Color("#d8f0de"), lip, 8, 0, 4))
	# A button is a key: a light face on a thick lower edge, so what can be tapped looks different from what is only
	# written there (owner, 2026-12-24: the screens are "very hard to navigate").
	var button := _flat(Color("#fffdf6"), lip, 14, 2, 8)
	button.border_width_bottom = 5
	var hover := button.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#fff6dd")
	var pressed := _flat(Color("#d8f0de"), Color("#2f9a66"), 14, 3, 8)
	var off := _flat(Color("#efe3c6"), Color("#e2d2a9"), 14, 2, 8)
	for kind in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", kind, button)
		theme.set_stylebox("hover", kind, hover)
		theme.set_stylebox("pressed", kind, pressed)
		theme.set_stylebox("hover_pressed", kind, pressed)
		theme.set_stylebox("disabled", kind, off)
	theme.set_color("font_color", "LineEdit", ink)
	theme.set_color("caret_color", "LineEdit", ink)
	theme.set_color("font_uneditable_color", "LineEdit", Color("#6f6a56"))
	theme.set_stylebox("normal", "LineEdit", _flat(Color("#fffdf6"), lip, 10, 2, 8))
	theme.set_stylebox("read_only", "LineEdit", _flat(Color("#efe3c6"), lip, 10, 2, 8))
	# The bar at the side of a list: thin and soft.
	var track := _flat(Color("#e4d3a8", 0.45), lip, 4, 0, 0)
	track.content_margin_left = 3
	track.content_margin_right = 3
	theme.set_stylebox("scroll", "VScrollBar", track)
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(state, "VScrollBar", _flat(Color("#b9a06a"), lip, 4, 0, 0))
	# The theme of the root window stops at a CanvasLayer, and every panel stands in one: the project theme reaches them.
	var project := ThemeDB.get_project_theme()
	if project != null:
		project.merge_with(theme)
	return theme

static func _flat(fill: Color, edge: Color, radius: int, border: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s

static func icon(name: String, color: Color = Color("#ECE6D6"), size: int = 24) -> Texture2D:
	var img := _icon_image(name, color, size)
	return ImageTexture.create_from_image(img) if img else null

static func _icon_image(name: String, color: Color, size: int) -> Image:
	var path := ICON_DIR + name + ".svg"
	if not FileAccess.file_exists(path):
		return null
	var svg := FileAccess.get_file_as_string(path).replace("currentColor", "#" + color.to_html(false))
	var img := Image.new()
	if img.load_svg_from_string(svg, float(size) / 24.0) != OK:
		return null
	return img

## Round light bubble with an icon, for the world (see label_bubbles.gd).
static func bubble(name: String, color: Color = Color("#17403a")) -> Texture2D:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d <= 29.0:
				img.set_pixel(x, y, Color("#d9a441") if d > 26.0 else Color("#fffdf6"))
			elif d <= 30.0:
				img.set_pixel(x, y, Color(Color("#d9a441"), 30.0 - d))
	var glyph := _icon_image(name, color, 36)
	if glyph:
		img.blend_rect(glyph, Rect2i(Vector2i.ZERO, glyph.get_size()), Vector2i((size - glyph.get_width()) / 2, (size - glyph.get_height()) / 2))
	return ImageTexture.create_from_image(img)

## Keep coloured icons readable when a tab or inventory item is selected.
static func style_tab(button: Button) -> void:
	var selected := _flat(Color("#d8f0de"), Color("#2f9a66"), 14, 3, 8)
	for state in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, selected)
		button.add_theme_color_override("font_" + state + "_color", Color("#17403a"))
