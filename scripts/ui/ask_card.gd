extends CanvasLayer
## One question over a dark screen in the game's own look (never the engine's grey window): a title, pictures or a
## line, a gold button that does it and a quiet one that leaves everything as it was. Touches do not go through it.
signal confirmed
signal canceled
const Kit = preload("res://scripts/ui/kit.gd")
const SafeArea = preload("res://scripts/ui/safe_area.gd")
const TouchSizes = preload("res://scripts/ui/touch_sizes.gd")
const GROUP := "ask_card"
## A second tap of the finger that opened it does nothing.
const EARLY_MSEC := 350
const WIDTH := 500.0
var shade: ColorRect
var frame: PanelContainer
var scroll: ScrollContainer
## What the card shows goes in here.
var body: VBoxContainer
var title: Label
var yes: Button
var no: Button
## Stands at the lower edge, so what happened stays in sight above it.
var low := false
var _head: HBoxContainer
var _buttons: HBoxContainer
var _since := 0

## `gold_first`: the gold button on the left. It is never where the button stood that opened the card.
func _init(caption: String, art: Texture2D, tint: Color, yes_text: String, no_text: String, gold_first: bool = false) -> void:
	layer = 6
	add_to_group(GROUP)
	shade = ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0.05, 0.12, 0.11, 0.62)
	shade.add_to_group("blocks_joystick")
	add_child(shade)
	# A tap beside the card leaves everything as it was, the same as the back key.
	shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and Time.get_ticks_msec() - _since >= EARLY_MSEC:
			back())
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame = PanelContainer.new()
	frame.name = "Card"
	var skin := Kit.plate(16, Kit.LIP, Kit.PAPER, 22)
	frame.add_theme_stylebox_override("panel", skin)
	add_child(frame)
	var column := Kit.column(frame, 12)
	_head = Kit.row(column, 10)
	Kit.picture(_head, art, 48, tint)
	title = Kit.title(_head, caption, 26, Kit.TITLE, true)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	body = Kit.column(scroll, 8)
	_buttons = Kit.row(column, 10)
	yes = _big(yes_text, true, func(): confirmed.emit())
	no = _big(no_text, false, func(): canceled.emit())
	if not gold_first:
		_buttons.move_child(yes, -1)

func _big(caption: String, main: bool, action: Callable) -> Button:
	var b := Kit.button(_buttons, caption, func():
		if Time.get_ticks_msec() - _since >= EARLY_MSEC:
			action.call(), main)
	b.custom_minimum_size.y = 60
	b.add_theme_font_size_override("font_size", 20)
	return b

func _ready() -> void:
	_since = Time.get_ticks_msec()
	get_viewport().size_changed.connect(fit)
	frame.minimum_size_changed.connect(fit)
	body.minimum_size_changed.connect(fit)
	frame.modulate.a = 0.0
	create_tween().tween_property(frame, "modulate:a", 1.0, 0.15)
	fit()

func text_size(scale: float) -> void:
	TouchSizes.apply(self, scale)
	fit()

## As high as what it shows; only that part scrolls when the screen is too small for it.
func fit() -> void:
	if not is_inside_tree():
		return
	var screen := get_viewport().get_visible_rect().size
	var m := SafeArea.margins(get_viewport())
	var wide := minf(WIDTH, screen.x - m.x - m.z)
	var wanted := body.get_combined_minimum_size().y
	var rest := frame.get_combined_minimum_size().y - scroll.custom_minimum_size.y
	scroll.custom_minimum_size.y = minf(wanted, screen.y - m.y - m.w - rest)
	var high := rest + scroll.custom_minimum_size.y
	frame.size = Vector2(wide, high)
	frame.position = Vector2((screen.x - wide) * 0.5, screen.y - m.w - high - 12.0 if low else (screen.y - high) * 0.5)

## The back key: the same as the quiet button, unless that one leads on to something else.
var back_is_yes := false
func back() -> void:
	(confirmed if back_is_yes else canceled).emit()

## The card that is open now, null when none.
static func front(tree: SceneTree):
	for card in tree.get_nodes_in_group(GROUP):
		if not card.is_queued_for_deletion() and card.visible:
			return card
	return null

## A plain question about goods: "Delete?" with what it is about as a picture, and one line.
func about(goods: Dictionary, text: String, sign: String = "") -> void:
	var row := Kit.flow(body, 16)
	for good in goods:
		Kit.good_amount(row, good, "%s%d" % [sign, int(goods[good])], Kit.TEXT, 18, 28)
	row.visible = not goods.is_empty()
	if text != "":
		Kit.label(body, text, 16, Kit.QUIET, true)
