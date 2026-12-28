extends HBoxContainer
## U3 goods chip: the good's icon and an amount. Used on cards, never decorative.
const Art = preload("res://scripts/ui/art.gd")
var icon: TextureRect
var value: Label
## The name: a good is never only a picture.
var caption: Label

static func icon_path(good: String) -> String:
	return "res://assets/ui/icons/color/%s.svg" % good

func _init() -> void:
	add_theme_constant_override("separation", 3)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon = TextureRect.new()
	icon.custom_minimum_size = Vector2(26, 26)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	value = Label.new()
	value.add_theme_font_size_override("font_size", 16)
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(value)
	caption = Label.new()
	caption.add_theme_font_size_override("font_size", 15)
	caption.add_theme_color_override("font_color", Color("#5c685b"))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caption)

func setup(good: String, text: String) -> void:
	var path := icon_path(good)
	if ResourceLoader.exists(path):
		icon.texture = Art.of(path)
	value.text = text
	caption.text = preload("res://scripts/ui/kit.gd").words(good)
	tooltip_text = caption.text
