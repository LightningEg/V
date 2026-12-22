extends VBoxContainer
## The village stall: a section of the Trade sheet while the hero stands there. One line per good: picture,
## name, price, and buttons to buy or sell. A view only: every button emits `trade`, which the world turns into
## the existing sim command (neighbor buy / sell / blueprint / request) through `neighbor_trade`.
const Kit = preload("res://scripts/ui/kit.gd")

signal trade(action: String, id: String, good: String, qty: int)

var title: Label
var pips: HBoxContainer
var bag: Label
var sells: VBoxContainer
var buys: VBoxContainer
var blueprints: VBoxContainer
var request_box: VBoxContainer
var message: Label
var shown_id := ""
var _snapshot: Dictionary = {}
## Stage 2 (owner Q3): a V2 good shows only once its tier is reached (ReleaseGate.good_shown, set by the world).
var good_shown: Callable = Callable()

func _init() -> void:
	name = "StallView"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var head := Kit.row(self)
	title = Kit.label(head, "", 20, Kit.TITLE)
	title.name = "StallTitle"
	pips = Kit.row(head, 2)
	Kit.space(head)
	bag = Kit.amount(head, Kit.texture("package"), "", Kit.TEXT, 16).get_child(1)
	bag.name = "StallPack"
	message = Kit.label(self, "", 16, Kit.WARN, true)
	message.hide()
	request_box = Kit.column(self)
	sells = _section("Buy")
	buys = _section("Sell")
	blueprints = Kit.column(self)
	hide()

func _section(caption: String) -> VBoxContainer:
	Kit.label(self, caption, 17, Kit.QUIET)
	return Kit.column(self, 6)

func set_message(text: String) -> void:
	message.text = text
	message.visible = not text.is_empty()

## One good: [picture] Food  4 [coin]  [Buy 1] [Buy 5]. The price is green when it is a good deal for you.
func _line(parent: Control, art: Texture2D, caption: String, price: int, color: Color) -> HBoxContainer:
	var card := Kit.card(parent, 0)
	var line := Kit.row(card, 8)
	Kit.picture(line, art, 30)
	var name_label := Kit.label(line, caption, 16)
	name_label.name = "Good"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Kit.coins(line, str(price), color).name = "Price"
	return line

func _button(line: Control, caption: String, problem: String, action: Callable) -> void:
	var b := Kit.button(line, caption, action, false, null, 74)
	b.disabled = problem != ""
	b.tooltip_text = problem

static func deal(band: String, selling: bool) -> Color:
	if band == ("high" if selling else "cheap"):
		return Kit.GOOD
	return Kit.WARN if band == ("cheap" if selling else "high") else Kit.COIN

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
	title.text = str(snapshot["name"])
	Kit.clear(pips)
	Kit.hearts(pips, str(snapshot["friend"]).count("●"))
	bag.text = "%d/%d" % [snapshot["pack"], snapshot["capacity"]]
	for box in [sells, buys, blueprints, request_box]:
		Kit.clear(box)
	for row in snapshot["sells"]:
		var good: String = row["good"]
		if good_shown.is_valid() and not good_shown.call(good):
			continue
		var line := _line(sells, Kit.good_texture(good), Kit.words(good), row["price"], deal(row["band"], false))
		_button(line, "Buy 1", row["buy_one"], func(): trade.emit("buy", id, good, 1))
		_button(line, "Buy 5", row["buy_five"], func(): trade.emit("buy", id, good, 5))
	for row in snapshot["buys"]:
		var good: String = row["good"]
		if good_shown.is_valid() and not good_shown.call(good):
			continue
		var carried: int = row["carried"]
		var line := _line(buys, Kit.good_texture(good), Kit.words(good) + (" ×%d" % carried if carried > 0 else ""), row["price"], deal(row["band"], true))
		if carried > 0:
			_button(line, "Sell 1", row["sell_one"], func(): trade.emit("sell", id, good, 1))
			_button(line, "Sell all", row["sell_all"], func(): trade.emit("sell", id, good, carried))
		else:
			Kit.label(line, "none in bag", 15, Kit.QUIET)
	for offer in snapshot["blueprints"]:
		var kind: String = offer["kind"]
		if offer["owned"]:
			continue
		var thumb := "res://assets/ui/thumbs/%s.png" % kind
		var line := _line(blueprints, load(thumb) if ResourceLoader.exists(thumb) else Kit.texture("house"), "%s blueprint" % Kit.words(kind), offer["price"], Kit.COIN)
		_button(line, "Buy", offer["problem"], func(): trade.emit("blueprint", id, kind, 1))
	var request: Dictionary = snapshot.get("request", {})
	if not request.is_empty():
		var card := Kit.card(request_box, 0)
		var line := Kit.row(card, 8)
		line.name = "RequestRow"
		Kit.label(line, "Wants", 16)
		Kit.amount(line, Kit.good_texture(str(request["good"])), str(int(request["qty"])))
		Kit.label(line, "→", 16, Kit.QUIET)
		Kit.coins(line, "+%d" % int(request["coins"]))
		Kit.amount(line, Kit.texture("heart"), "+%d" % int(request["friendship"]), Kit.HEART, 17, 18, Kit.HEART)
		Kit.space(line)
		_button(line, "Give", request["problem"], func(): trade.emit("request", id, "", 1))
