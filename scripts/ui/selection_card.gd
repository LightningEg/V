extends PanelContainer
## The tapped worker, building, field or construction site (M2-07/M2-08). Buildings, people and fields show a
## structured card (components/card.gd, models from card_data.gd); a construction site keeps its text lines.
## A view only: every press emits `action(id)`; the world turns it into exactly one sim command.
const Card = preload("res://scripts/ui/components/card.gd")
signal cancel_requested
signal action(id: String)
var card: Card
var cancel_button: Button
var label: Label
var scroll: ScrollContainer
var column: VBoxContainer
var _content_limit := INF

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("blocks_joystick")
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left = 14
	offset_right = -146
	offset_bottom = -BOTTOM_GAP
	offset_top = -BOTTOM_GAP
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.17, 0.14, 0.92)
	style.border_color = Color("#a9b895")
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.minimum_size_changed.connect(_fit_content)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(column)
	card = Card.new()
	card.action.connect(func(id: String): action.emit(id))
	column.add_child(card)
	label = Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 17)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(label)
	cancel_button = Button.new()
	cancel_button.custom_minimum_size = Vector2(0, 48)
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.add_theme_font_size_override("font_size", 16)
	cancel_button.pressed.connect(func(): cancel_requested.emit())
	cancel_button.visible = false
	column.add_child(cancel_button)
	visible = false

func _fit_content() -> void:
	scroll.custom_minimum_size.y = minf(column.get_combined_minimum_size().y, _content_limit)

## Default bottom edge, measured up from the screen bottom (above the joystick and context buttons).
const BOTTOM_GAP := 374.0
## Room (px) kept clear above the hero's feet so the whole figure shows.
const HERO_CLEAR := 85.0

## Final test pass: the perspective follow camera keeps the hero a little below screen centre, right where a
## card's bottom edge sat, so a card hid the hero. Lift the card to end above the hero when it fits between
## `top_limit` (under the HUD) and the hero; a card too tall for that keeps as much of the hero clear as it can
## without going under the HUD. hero_y < 0: no hero on screen (the Map), the default place.
## Stage 3 test pass: a card taller than the room between `top_limit` and the default bottom (the goal card
## with Ambitions, a station card with its "Why?" chain open) moves down instead of covering the top bar,
## ending no lower than `bottom_limit` (above the bottom bar; < 0 = the screen bottom).
func place_clear_of(hero_y: float, top_limit: float, screen_h: float, bottom_limit: float = -1.0) -> void:
	var lower := bottom_limit if bottom_limit >= 0.0 else screen_h
	_content_limit = maxf(0.0, lower - top_limit - get_theme_stylebox("panel").get_minimum_size().y)
	_fit_content()
	var bottom := screen_h - BOTTOM_GAP
	var h := get_combined_minimum_size().y
	if hero_y >= 0.0 and hero_y <= screen_h:
		bottom = minf(bottom, maxf(hero_y - HERO_CLEAR, top_limit + h))
	if bottom - h < top_limit:
		bottom = minf(top_limit + h, lower)
	offset_bottom = bottom - screen_h
	offset_top = offset_bottom

## A card model (see components/card.gd); an empty model hides the card.
func show_card(model: Dictionary) -> void:
	visible = not model.is_empty()
	if card == null:
		return
	label.text = ""
	label.visible = false
	cancel_button.visible = false
	if model.is_empty():
		card.clear()
	else:
		card.show_model(model)

## Plain text (construction sites): the lines and one cancel button.
func show_text(text: String, cancel_caption: String = "", can_remove: bool = true) -> void:
	visible = not text.is_empty()
	if card == null:
		return
	card.clear()
	label.visible = true
	label.text = text
	cancel_button.visible = not cancel_caption.is_empty()
	cancel_button.text = cancel_caption
	cancel_button.disabled = not can_remove
