extends VBoxContainer
## Stage 2 (one trade surface): the village stall is a section of the Trade sheet, not a sheet of its own.
## routes_panel hosts this view first while the hero stands at a stall; walking away hides it (the sheet
## stays open on the routes). A view only: every button emits `trade`, which the world turns into the
## existing sim command (neighbor buy / sell / blueprint / request) through `neighbor_trade`.
const PORTRAIT = preload("res://assets/ui/icons/roles/trader.svg")
const BAND_DOTS := {"cheap": "○", "fair": "◐", "high": "●"}
const BAND_COLORS := {"cheap": Color("#b4d49b"), "fair": Color("#e8d29a"), "high": Color("#f0b49a")}

signal trade(action: String, id: String, good: String, qty: int)

var title: Label
var trader_trait: Label
var sells: VBoxContainer
var buys: VBoxContainer
var blueprints: VBoxContainer
var request_box: VBoxContainer
var message: Label
var summary: Label
var shown_id := ""
var _snapshot: Dictionary = {}
## Stage 2 (owner Q3): a V2 good shows only once its tier is reached (ReleaseGate.good_shown, set by the world).
var good_shown: Callable = Callable()

func _init() -> void:
	name = "StallView"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	add_child(header)
	var portrait := TextureRect.new()
	portrait.texture = PORTRAIT
	portrait.custom_minimum_size = Vector2(40, 40)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	header.add_child(portrait)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(names)
	title = _label(names, "", 18)
	title.name = "StallTitle"
	trader_trait = _label(names, "", 14)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	add_child(columns)
	for side in ["Buy for your pack", "Sell from your pack"]:
		var group := VBoxContainer.new()
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.add_theme_constant_override("separation", 8)
		columns.add_child(group)
		_label(group, side, 16)
		var offers := VBoxContainer.new()
		offers.add_theme_constant_override("separation", 8)
		group.add_child(offers)
		if side == "Buy for your pack":
			sells = offers
		else:
			buys = offers
	blueprints = VBoxContainer.new()
	blueprints.add_theme_constant_override("separation", 6)
	add_child(blueprints)
	request_box = VBoxContainer.new()
	request_box.add_theme_constant_override("separation", 6)
	add_child(request_box)
	# Playtest: the pack and coins line sits under the title, where a first look lands (buttons are
	# disabled with an empty pack or no coins, and a phone shows no tooltips).
	summary = _label(names, "", 15)
	summary.name = "StallPack"
	message = _label(self, "", 15)
	message.add_theme_color_override("font_color", Color("#e8d29a"))
	message.hide()
	add_child(HSeparator.new())
	hide()

func _label(parent: Control, caption: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 120
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, problem: String, action: Callable, hint: String = "") -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(48, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 15)
	button.disabled = not problem.is_empty()
	button.tooltip_text = problem if not problem.is_empty() else hint
	button.pressed.connect(action)
	parent.add_child(button)
	return button

## One price pill: "● Food 4 · cheap" with its action buttons on the row below.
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
	# No wrapping: a wrapping label may shrink to 0 width and draw over the good's name.
	dot.autowrap_mode = TextServer.AUTOWRAP_OFF
	dot.custom_minimum_size.x = 0
	dot.size_flags_horizontal = Control.SIZE_FILL
	dot.add_theme_color_override("font_color", BAND_COLORS[band])
	var quote := _label(line, "%s %d coins · %s" % [str(row["good"]).replace("_", " ").capitalize(), row["price"], band], 15)
	quote.name = "Quote"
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

static func pack_line(snapshot: Dictionary) -> String:
	var parts: Array = []
	var cargo: Dictionary = snapshot.get("cargo", {})
	var goods: Array = cargo.keys()
	goods.sort()
	for good in goods:
		if int(cargo[good]) > 0:
			parts.append("%s %d" % [str(good).replace("_", " "), int(cargo[good])])
	return "Your pack: %s · %d coins" % [", ".join(parts) if not parts.is_empty() else "empty (carry goods here to sell)", int(snapshot["coins"])]

## An empty snapshot (not at a stall) hides the section.
func refresh(snapshot: Dictionary) -> void:
	visible = not snapshot.is_empty()
	var id: String = snapshot.get("id", "")
	if id != shown_id:
		set_message("")
		shown_id = id
	if snapshot == _snapshot or snapshot.is_empty():
		if snapshot.is_empty():
			_snapshot = {}
		return
	_snapshot = snapshot
	title.text = "AT %s · %s · %s" % [str(snapshot["name"]).to_upper(), snapshot["trait"], snapshot.get("friend_short", snapshot.get("friend", ""))]
	trader_trait.text = "Pack %d/%d" % [snapshot["pack"], snapshot["capacity"]]
	summary.text = pack_line(snapshot)
	for box in [sells, buys, blueprints, request_box]:
		_clear_rows(box)
	for row in snapshot["sells"]:
		if good_shown.is_valid() and not good_shown.call(str(row["good"])): continue
		var actions := _price_card(sells, row)
		var problem := str(row["buy_one"])
		var detail := "5 for %d coins" % row["five_total"]
		if problem.is_empty() and not str(row["buy_five"]).is_empty():
			problem = "Buy 5 · " + str(row["buy_five"])
		var hint := _label(actions.get_parent(), detail if problem.is_empty() else problem, 14)
		if not problem.is_empty():
			hint.add_theme_color_override("font_color",Color("#f0cd86"))
		var good: String = row["good"]
		_button(actions, "Buy 1", row["buy_one"], func(): trade.emit("buy", id, good, 1), "Buy 1")
		_button(actions, "Buy 5", row["buy_five"], func(): trade.emit("buy", id, good, 5), "Buy 5")
	for row in snapshot["buys"]:
		if good_shown.is_valid() and not good_shown.call(str(row["good"])): continue
		var actions := _price_card(buys, row)
		var carried: int = row["carried"]
		actions.visible = carried > 0
		var detail := "None to sell"
		if carried > 0:
			detail = "%d for %d coins" % [carried,row["all_total"]] if str(row["sell_all"]).is_empty() else "Sell all · " + str(row["sell_all"])
		elif int(snapshot.cargo.get(row.good,0)) > 0:
			detail = "Reserved for stations"
		_label(actions.get_parent(),detail,14)
		if carried > 0:
			var good: String = row["good"]
			_button(actions, "Sell 1", row["sell_one"], func(): trade.emit("sell", id, good, 1), "Sell 1")
			_button(actions, "Sell all", row["sell_all"], func(): trade.emit("sell", id, good, carried), "Sell all %d" % carried)
	for offer in snapshot["blueprints"]:
		var kind: String = offer["kind"]
		var row := HBoxContainer.new()
		blueprints.add_child(row)
		var caption := "%s blueprint · %d coins" % [kind.replace("_", " ").capitalize(), offer["price"]]
		if offer["owned"]:
			caption += " · owned"
		_label(row, caption, 15)
		var buy := _button(row, "Buy", offer["problem"], func(): trade.emit("blueprint", id, kind, 1))
		buy.size_flags_horizontal = Control.SIZE_FILL
		buy.custom_minimum_size.x = 72
	var request: Dictionary = snapshot.get("request", {})
	if not request.is_empty():
		var row := HBoxContainer.new()
		row.name = "RequestRow"
		request_box.add_child(row)
		_label(row, request["text"], 15)
		var give := _button(row, "Give", request["problem"], func(): trade.emit("request", id, "", 1))
		give.size_flags_horizontal = Control.SIZE_FILL
		give.custom_minimum_size.x = 72
