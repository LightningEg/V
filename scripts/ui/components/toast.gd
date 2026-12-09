extends PanelContainer

const DISPLAY_SECONDS := 4.0
const FADE_SECONDS := 0.2
const MAX_QUEUED := 3

var line: Label
var active: Dictionary = {}
var queued: Array[Dictionary] = []
var _motion: Tween

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#1a2b22eb")
	skin.border_color = Color("#a9b895")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(12)
	skin.set_content_margin_all(8)
	add_theme_stylebox_override("panel", skin)
	line = Label.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.clip_text = true
	line.add_theme_font_size_override("font_size", 16)
	add_child(line)
	hide()

func push(text: String, icon: String = "•", key: String = "", count: int = 0) -> void:
	if text.is_empty():
		return
	var item := {"text": text, "icon": icon, "key": key if key != "" else text, "count": count}
	if active.get("key") == item["key"]:
		active["count"] += count
		_render()
		return
	for queued_item in queued:
		if queued_item["key"] == item["key"]:
			queued_item["count"] += count
			return
	if active.is_empty():
		_show_item(item)
	elif queued.size() < MAX_QUEUED:
		queued.append(item)

func clear() -> void:
	if _motion != null:
		_motion.kill()
	active.clear()
	queued.clear()
	hide()

func _render() -> void:
	var caption := str(active["text"])
	if int(active["count"]) > 0:
		caption = caption % int(active["count"])
	line.text = "%s  %s" % [active["icon"], caption]

func _show_item(item: Dictionary) -> void:
	active = item
	_render()
	modulate.a = 0.0
	show()
	_motion = create_tween()
	_motion.tween_property(self, "modulate:a", 1.0, FADE_SECONDS)
	_motion.tween_interval(DISPLAY_SECONDS)
	_motion.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	_motion.tween_callback(_advance)

func _advance() -> void:
	active = {}
	if queued.is_empty():
		hide()
	else:
		_show_item(queued.pop_front())
