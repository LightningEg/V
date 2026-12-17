extends CanvasLayer
## The village stall uses the same bottom sheet as the town views.
const Sheet = preload("res://scripts/ui/components/sheet.gd")
const PORTRAIT = preload("res://assets/ui/icons/roles/trader.svg")
const BAND_DOTS := {"cheap": "○", "fair": "◐", "high": "●"}
const BAND_COLORS := {"cheap": Color("#b4d49b"), "fair": Color("#e8d29a"), "high": Color("#f0b49a")}

signal trade(action: String, id: String, good: String, qty: int)
signal dismissed

var sheet: Sheet
var panel: PanelContainer
var title: Label
var trader_trait: Label
var scroll: ScrollContainer
var sells: VBoxContainer
var buys: VBoxContainer
var blueprints: VBoxContainer
var message: Label
var summary: Label
var shown_id := ""
var _snapshot: Dictionary = {}
## Stage 2 (owner Q3): a V2 good shows only once its tier is reached (ReleaseGate.good_shown, set by the world).
var good_shown: Callable = Callable()

func _ready() -> void:
	layer = 2
	sheet = Sheet.new()
	add_child(sheet)
	sheet.dismissed.connect(func(): dismissed.emit())
	sheet.resized.connect(sheet.layout_changed)
	sheet.title.hide()
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(panel)
	sheet.host("stall", panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	panel.add_child(body)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	body.add_child(header)
	var portrait := TextureRect.new()
	portrait.texture = PORTRAIT
	portrait.custom_minimum_size = Vector2(48, 48)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(portrait)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(names)
	title = _label(names, "", 20)
	trader_trait = _label(names, "", 15)
	var close := _button(header, "×", "", func(): dismissed.emit())
	close.tooltip_text = "Close stall"
	close.size_flags_horizontal = Control.SIZE_FILL

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var goods := VBoxContainer.new()
	goods.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(goods)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	goods.add_child(columns)
	for side in ["They sell", "They buy"]:
		var group := VBoxContainer.new()
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.add_theme_constant_override("separation", 8)
		columns.add_child(group)
		_label(group, side, 17)
		var offers := VBoxContainer.new()
		offers.add_theme_constant_override("separation", 8)
		group.add_child(offers)
		if side == "They sell":
			sells = offers
		else:
			buys = offers
	blueprints = VBoxContainer.new()
	goods.add_child(blueprints)
	summary = _label(body, "", 15)
	message = _label(body, "", 15)
	message.add_theme_color_override("font_color", Color("#e8d29a"))
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.hide()
	panel.hide()

func _label(parent: Control, caption: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, problem: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(48, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 15)
	button.disabled = not problem.is_empty()
	button.tooltip_text = problem
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _price_card(parent: VBoxContainer, row: Dictionary) -> HBoxContainer:
	var card := VBoxContainer.new()
	parent.add_child(card)
	var pill := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#25372c")
	skin.set_corner_radius_all(8)
	skin.set_content_margin_all(4)
	pill.add_theme_stylebox_override("panel", skin)
	card.add_child(pill)
	var line := HBoxContainer.new()
	pill.add_child(line)
	var band: String = row["band"]
	var dot := _label(line, BAND_DOTS[band], 15)
	dot.add_theme_color_override("font_color", BAND_COLORS[band])
	var quote := _label(line, "%s · %s · %d" % [str(row["good"]).capitalize(), band, row["price"]], 15)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var actions := HBoxContainer.new()
	card.add_child(actions)
	return actions

func _clear_rows(box: VBoxContainer) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func set_message(text: String) -> void:
	message.text = text
	message.visible = not text.is_empty()

func refresh(snapshot: Dictionary, margins: Vector4, bottom_inset: float, hud_bottom: float) -> void:
	sheet.world_hit_area.position.y = hud_bottom
	panel.visible = not snapshot.is_empty()
	sheet.show_view("stall" if panel.visible else "", margins, bottom_inset)
	var id: String = snapshot.get("id", "")
	if id != shown_id:
		set_message("")
		scroll.set_deferred("scroll_vertical", 0)
		shown_id = id
	if snapshot == _snapshot or snapshot.is_empty():
		return
	_snapshot = snapshot
	title.text = snapshot["name"]
	trader_trait.text = "%s\n%s" % [snapshot["trait"], snapshot.get("friend", "")]
	summary.text = "%d coins · Pack %d/%d" % [snapshot["coins"], snapshot["pack"], snapshot["capacity"]]
	for box in [sells, buys, blueprints]:
		_clear_rows(box)
	for row in snapshot["sells"]:
		if good_shown.is_valid() and not good_shown.call(str(row["good"])): continue
		var actions := _price_card(sells, row)
		var good: String = row["good"]
		_button(actions, "Buy 1", row["buy_one"], func(): trade.emit("buy", id, good, 1))
		_button(actions, "Buy 5", row["buy_five"], func(): trade.emit("buy", id, good, 5))
	for row in snapshot["buys"]:
		if good_shown.is_valid() and not good_shown.call(str(row["good"])): continue
		var actions := _price_card(buys, row)
		var carried: int = row["carried"]
		actions.visible = carried > 0
		if carried > 0:
			var good: String = row["good"]
			_button(actions, "Sell 1", row["sell_one"], func(): trade.emit("sell", id, good, 1))
			_button(actions, "Sell all", row["sell_all"], func(): trade.emit("sell", id, good, carried))
	var request: Dictionary = snapshot.get("request", {})
	if not request.is_empty():
		var ask := _label(blueprints, "Request", 17)
		ask.name = "RequestTitle"
		var line := _label(blueprints, request["text"], 15)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_button(blueprints, "Hand over", request["problem"], func(): trade.emit("request", id, "", 1))
	if not snapshot["blueprints"].is_empty():
		_label(blueprints, "Blueprints", 17)
		for offer in snapshot["blueprints"]:
			var kind: String = offer["kind"]
			var caption := "%s · %d coins" % [kind.replace("_", " ").capitalize(), offer["price"]]
			if offer["owned"]:
				caption += " · owned"
			_button(blueprints, caption, offer["problem"], func(): trade.emit("blueprint", id, kind, 1))
