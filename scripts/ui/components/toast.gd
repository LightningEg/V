extends PanelContainer

const Kit = preload("res://scripts/ui/kit.gd")
const DISPLAY_SECONDS := 4.0
const FADE_SECONDS := 0.2
const MAX_QUEUED := 3
## Small talk that waited longer than this is old news and is not shown any more.
const STALE_SECONDS := 6.0

var line: Label
var action_button: Button
## Goods that came with the message: a picture and a number each.
var goods_box: HBoxContainer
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
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	line = Label.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.max_lines_visible = 2
	line.add_theme_font_size_override("font_size", 16)
	row.add_child(line)
	goods_box = HBoxContainer.new()
	goods_box.add_theme_constant_override("separation", 10)
	goods_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(goods_box)
	goods_box.hide()
	action_button = Button.new()
	action_button.custom_minimum_size = Vector2(60, 48)
	action_button.focus_mode = Control.FOCUS_NONE
	action_button.pressed.connect(_perform_action)
	row.add_child(action_button)
	action_button.hide()
	set_process(false)
	hide()

## `text` may hold two forms for a count: "1 newcomer|%d newcomers".
func push(text: String, icon: String = "•", key: String = "", count: int = 0, goods: Dictionary = {}) -> void:
	if text.is_empty():
		return
	var item := {"text": text, "icon": icon, "key": key if key != "" else text, "count": count, "goods": goods}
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
		item["at"] = Time.get_ticks_msec()
		queued.append(item)

## Danger and results (an attack, a fall, somebody died): shown at once. What stood there gives way for good, news
## of the same kind waits its turn before all small talk and is never dropped.
func push_urgent(text: String, icon: String = "•", key: String = "", goods: Dictionary = {}, count: int = 0) -> void:
	if text.is_empty():
		return
	var item := {"text": text, "icon": icon, "key": key if key != "" else text, "count": count, "goods": goods, "urgent": true}
	if active.get("key") == item["key"]:
		active["count"] += count
		_render()
		return
	for waiting in queued:
		if waiting["key"] == item["key"]:
			waiting["count"] += count
			return
	if active.get("urgent", false):
		var place := 0
		while place < queued.size() and queued[place].get("urgent", false):
			place += 1
		queued.insert(place, item)
		return
	if _motion != null:
		_motion.kill()
	if active.has("action") and active["available"].call():
		queued.push_front(active) # a button somebody may still want
	_show_item(item)

## A time-sensitive action is shown immediately. Previous ordinary notices stay queued.
func push_action(text: String, caption: String, action: Callable, available: Callable) -> void:
	if _motion != null:
		_motion.kill()
	if not active.is_empty() and not active.has("action") and queued.size() < MAX_QUEUED:
		queued.push_front(active)
	_show_item({"text": text, "icon": "•", "key": "", "count": 0,
		"caption": caption, "action": action, "available": available})

func _process(_delta: float) -> void:
	var available: Callable = active["available"]
	if not available.call():
		action_button.hide()
		set_process(false)

func _perform_action() -> void:
	var available: Callable = active["available"]
	var action: Callable = active["action"]
	_motion.kill()
	_advance()
	if available.call():
		action.call()

## Retire an obsolete prompt without dropping other queued notices.
func dismiss_key(key: String) -> void:
	if key.is_empty():
		return
	for i in range(queued.size() - 1, -1, -1):
		if queued[i].key == key:
			queued.remove_at(i)
	if active.get("key") == key:
		_motion.kill()
		_advance()

func clear() -> void:
	if _motion != null:
		_motion.kill()
	active.clear()
	queued.clear()
	action_button.hide()
	set_process(false)
	hide()

func _render() -> void:
	var caption := str(active["text"])
	if caption.contains("|"):
		caption = caption.get_slice("|", 1 if int(active["count"]) > 1 else 0)
	elif int(active["count"]) > 0:
		if not caption.contains("%d") and int(active["count"]) > 1:
			caption += " (×%d)" % int(active["count"])
	if caption.contains("%d"):
		caption = caption % int(active["count"])
	line.text = "%s  %s" % [active["icon"], caption]
	var goods: Dictionary = active.get("goods", {})
	goods_box.visible = not goods.is_empty()
	if not goods.is_empty():
		Kit.clear(goods_box)
		for good in goods:
			Kit.amount(goods_box, Kit.good_texture(good), "+%d" % int(goods[good]), Kit.TEXT, 16, 24)

func _show_item(item: Dictionary) -> void:
	active = item
	# Danger shows over an open page too; small talk waits below it.
	z_index = 5 if item.get("urgent", false) else 0
	_render()
	var actionable := item.has("action")
	action_button.visible = actionable
	action_button.text = item.get("caption", "")
	set_process(actionable)
	modulate.a = 1.0 if actionable else 0.0
	show()
	_motion = create_tween()
	if not actionable:
		_motion.tween_property(self, "modulate:a", 1.0, FADE_SECONDS)
	_motion.tween_interval(DISPLAY_SECONDS)
	if actionable:
		_motion.tween_callback(action_button.hide)
	_motion.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	_motion.tween_callback(_advance)

func _advance() -> void:
	set_process(false)
	action_button.hide()
	active = {}
	while not queued.is_empty() and queued[0].has("at") and Time.get_ticks_msec() - int(queued[0]["at"]) > STALE_SECONDS * 1000.0:
		queued.pop_front()
	if queued.is_empty():
		hide()
	else:
		_show_item(queued.pop_front())
