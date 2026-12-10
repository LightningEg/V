extends CanvasLayer
## V2: shared look and helpers for the Market, Army and Explore sheets (same skin and touch sizes as
## the Trade/Guards tabs). A sheet emits `command` with a sim command; bootstrap_world applies it,
## shows the reason in `message`, saves, and refreshes. Sheets rebuild their lists only when the
## data behind them changes (a key string), so refresh() is cheap every frame.
signal command(cmd: Dictionary)
var panel: PanelContainer
var column: VBoxContainer
var message: Label

func _build(title: String) -> void:
	layer = 2
	panel = PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#172820")
	skin.border_color = Color("#798b73")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(10)
	skin.content_margin_left = 12
	skin.content_margin_right = 12
	skin.content_margin_top = 10
	skin.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", skin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroll.add_child(column)
	# Hosted in the management sheet, which shows the title and handles safe areas.
	panel.hide()

func _make_message() -> void:
	message = _label(column, "", 15)
	message.add_theme_color_override("font_color", Color("#e8c681"))

func _label(parent: Control, value: String, size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 200
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _heading(parent: Control, value: String) -> Label:
	parent.add_child(HSeparator.new())
	return _label(parent, value, 17)

func _button(parent: Control, value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size = Vector2(0, 46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## A small fixed-width button for rows.
func _small(parent: Control, value: String, action: Callable, width: float = 64.0) -> Button:
	var b := _button(parent, value, action)
	b.size_flags_horizontal = Control.SIZE_FILL
	b.custom_minimum_size.x = width
	return b

## [−step] label [+step] row; returns the label.
func _stepper(parent: Control, change: Callable, step: int) -> Label:
	var row := HBoxContainer.new()
	parent.add_child(row)
	_small(row, "−%d" % step, func(): change.call(-step))
	var label := _label(row, "", 15)
	label.custom_minimum_size.x = 140
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_small(row, "+%d" % step, func(): change.call(step))
	return label

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	return row

static func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

static func _good(g: String) -> String:
	return "nothing" if g == "" else g.replace("_", " ")

static func _goods_text(goods: Dictionary) -> String:
	var parts: Array = []
	for g in goods:
		parts.append("%d %s" % [int(goods[g]), _good(str(g))])
	return ", ".join(parts) if not parts.is_empty() else "nothing"

static func _pct(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)


## The last lines of a log, newest first.
static func _tail(lines: Array, count: int) -> String:
	var out: Array = []
	for i in range(lines.size() - 1, maxi(-1, lines.size() - 1 - count), -1):
		out.append(str(lines[i]))
	return "\n".join(out)
