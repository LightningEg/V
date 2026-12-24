extends RefCounted
## UI look in one place: fonts, colours, icons. Fonts are Barlow (OFL), icons are Lucide (ISC).
## Hook (once, at start-up):  get_tree().root.theme = UiTheme.build()
## Icons load at runtime from SVG text, so they need no import step:
##   UiTheme.icon("tree-pine", UiTheme.COLOR["text"], 24)  -> Texture2D
const FONT_BODY := "res://assets/look/fonts/barlow-latin-500-normal.woff2"
const FONT_STRONG := "res://assets/look/fonts/barlow-latin-700-normal.woff2"
const FONT_HEAD := "res://assets/look/fonts/barlow-semi-condensed-latin-700-normal.woff2"
## Arrows, stars and marks: Barlow has none, and looking for one in the fonts of the phone takes 2 ms a text.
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
		theme.set_font_size("font_size", "HeaderLarge", 21)
	theme.set_color("font_color", "Label", COLOR["text"])
	theme.set_color("font_color", "Button", COLOR["text"])
	var panel := StyleBoxFlat.new()
	panel.bg_color = COLOR["panel"]
	panel.border_color = COLOR["edge"]
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(10)
	panel.set_content_margin_all(10)
	theme.set_stylebox("panel", "PanelContainer", panel)
	# A button is a soft plate without an outline (owner, 2026-12-24: easier for the eye); only what is picked has one.
	var button := StyleBoxFlat.new()
	button.bg_color = Color("#2f4a3d")
	button.set_corner_radius_all(12)
	button.set_content_margin_all(8)
	theme.set_stylebox("normal", "Button", button)
	var pressed := button.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#21483e")
	pressed.border_color = Color("#8adec0")
	pressed.set_border_width_all(2)
	var hover := button.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#385646")
	var off := button.duplicate() as StyleBoxFlat
	off.bg_color = Color("#2f4a3d", 0.35)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("hover_pressed", "Button", pressed)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("disabled", "Button", off)
	theme.set_color("font_pressed_color", "Button", Color("#f6fff9"))
	return theme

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

## Round dark bubble with an icon, for the world (see label_bubbles.gd).
static func bubble(name: String, color: Color = Color("#E3B261")) -> Texture2D:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size, size) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if d <= 29.0:
				img.set_pixel(x, y, COLOR["edge"] if d > 26.5 else COLOR["panel"])
			elif d <= 30.0:
				img.set_pixel(x, y, Color(COLOR["edge"], 30.0 - d))
	var glyph := _icon_image(name, color, 36)
	if glyph:
		img.blend_rect(glyph, Rect2i(Vector2i.ZERO, glyph.get_size()), Vector2i((size - glyph.get_width()) / 2, (size - glyph.get_height()) / 2))
	return ImageTexture.create_from_image(img)

## Keep coloured icons readable when a tab or inventory item is selected.
static func style_tab(button: Button) -> void:
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color("#21483e")
	selected.border_color = Color("#8adec0")
	selected.set_border_width_all(2)
	selected.set_corner_radius_all(9)
	selected.set_content_margin_all(10)
	for state in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, selected)
		button.add_theme_color_override("font_" + state + "_color", Color("#f6fff9"))
		button.add_theme_color_override("icon_" + state + "_color", Color.WHITE)
