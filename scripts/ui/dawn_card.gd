extends PanelContainer
## U31 dawn card (M5-06): one calm line at the top of the screen, "Yesterday: +2 people · 34 planks made".
## It hides itself after SHOW_SECONDS; a tap opens the details (made, used, people, coins, what's new, the
## season), and a second tap closes it. A view only: the lines come from scripts/ui/day_rhythm.gd.
signal layout_changed
const SHOW_SECONDS := 6.0
var line: Label
var details_box: VBoxContainer
var card: Dictionary = {}
var expanded := false
## Seconds the collapsed line has been on screen.
var shown_for := 0.0

func _ready() -> void:
	name = "DawnCard"
	add_to_group("blocks_joystick")
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#1f2f27ee")
	skin.border_color = Color("#e0c872")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(12)
	skin.set_content_margin_all(8)
	add_theme_stylebox_override("panel", skin)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 3)
	add_child(column)
	line = Label.new()
	line.name = "Line"
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override("font_size", 16)
	line.add_theme_color_override("font_color", Color("#f0e2b6"))
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.clip_text = true
	column.add_child(line)
	details_box = VBoxContainer.new()
	details_box.name = "Details"
	details_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(details_box)
	# The whole card is one tap target (a flat, empty button over it). The button sits in a plain
	# Control so the theme's 48 px button height never makes the one-line card taller.
	var cover := Control.new()
	cover.name = "TapCover"
	cover.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(cover)
	var tap := Button.new()
	tap.name = "Tap"
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.tooltip_text = "Yesterday in detail"
	tap.pressed.connect(toggle)
	cover.add_child(tap)
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

## Show a card {line, details}; it starts collapsed and hides itself after SHOW_SECONDS.
func show_card(data: Dictionary) -> void:
	if data.is_empty() or line == null:
		return
	card = data
	expanded = false
	shown_for = 0.0
	line.text = "☀  " + str(data.get("line", ""))
	_fill_details()
	details_box.visible = false
	show()
	set_process(true)
	layout_changed.emit()

func _fill_details() -> void:
	for child in details_box.get_children():
		details_box.remove_child(child)
		child.queue_free()
	for text in card.get("details", []):
		var l := Label.new()
		l.text = str(text)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 15)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		details_box.add_child(l)

## A tap: open the details; a tap on the open card closes it.
func toggle() -> void:
	if not visible:
		return
	if expanded:
		dismiss()
		return
	expanded = true
	details_box.visible = true
	line.clip_text = false
	# A trimmed label has no height of its own; the open card shows the whole line, wrapped.
	line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fit_height()
	layout_changed.emit()

func dismiss() -> void:
	expanded = false
	details_box.visible = false
	line.clip_text = true
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	hide()
	set_process(false)
	_fit_height()
	layout_changed.emit()

## Shrink to the content's height only. (reset_size() would also shrink the width of this top-wide card
## to its minimum, and the wrapped lines then collapse: the opened card lost its first line.)
func _fit_height() -> void:
	offset_bottom = offset_top

## Real (wall) time on screen; the collapsed line goes after SHOW_SECONDS, the open card stays until tapped.
func tick(delta: float) -> void:
	if not visible or expanded:
		return
	shown_for += delta
	if shown_for >= SHOW_SECONDS:
		dismiss()

func _process(delta: float) -> void:
	tick(delta)
