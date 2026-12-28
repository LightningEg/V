extends VBoxContainer
## The village stall: a section of the Trade sheet while the hero stands there. The village's big order on top
## (Give hands over all that fits), then one line per good: picture, name, price, and buttons to buy or sell.
## A view only: every button emits `trade`, which the world turns into the existing sim command (neighbor buy /
## sell / blueprint) through `neighbor_trade`, or `order_command` with the command itself.
const Art = preload("res://scripts/ui/art.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const TradeGoods = preload("res://scripts/ui/trade_goods.gd")

signal trade(action: String, id: String, good: String, qty: int)
signal order_command(command: Dictionary)
## Draws the order's last row, the same as on the village card: (card, id, view). Set by the Trade sheet.
var order_steps: Callable = Callable()

var title: Label
var pips: HBoxContainer
var bag: Label
## What its friendship brings when a wave comes.
var fighters: HBoxContainer
var likes: HBoxContainer
var sells: VBoxContainer
var buys: VBoxContainer
var blueprints: VBoxContainer
var order_box: VBoxContainer
var message: Label
var shown_id := ""
var _snapshot: Dictionary = {}
var _sim
## Stage 2 (owner Q3): a V2 good shows only once its tier is reached (ReleaseGate.good_shown, set by the world).
var good_shown: Callable = Callable()

func _init() -> void:
	name = "StallView"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var head := Kit.row(self)
	title = Kit.title(head, "", 22)
	title.name = "StallTitle"
	pips = Kit.row(head, 2)
	Kit.space(head)
	bag = Kit.amount(head, Kit.texture("package"), "", Kit.TEXT, 16).get_child(1)
	bag.name = "StallPack"
	fighters = Kit.row(self, 6)
	fighters.name = "Fighters"
	likes = Kit.row(self, 6)
	likes.name = "Likes"
	message = Kit.label(self, "", 16, Kit.WARN, true)
	message.hide()
	order_box = Kit.column(self, 8)
	sells = _section("Buy")
	buys = _section("Sell")
	blueprints = Kit.column(self)
	hide()

func _section(caption: String) -> VBoxContainer:
	Kit.title(self, caption, 18)
	return Kit.column(self, 6)

func set_message(text: String) -> void:
	message.text = text
	message.visible = not text.is_empty()

## Friends fight for you: {icon, text, on}, {} for a village that sends nobody. Also on the village's card.
static func defence(sim, id: String) -> Dictionary:
	if sim == null or not sim.raids.enabled or not sim.raids.rules()["friends"].has(id):
		return {}
	var rule: Dictionary = sim.guards.rule(str(sim.raids.rules()["friends"][id]))
	var many: int = sim.neighbors.friend_level(id)
	if many == 0:
		return {"icon": str(rule["icon"]), "text": "Friendly: 1 %s in every attack" % rule["name"], "on": false}
	return {"icon": str(rule["icon"]), "text": "Sends %d %s%s in every attack" % [many, rule["name"], "" if many == 1 else "s"], "on": true}

## "Loves planks: pays 30% more" ("" = a village like any other).
static func loves(sim, id: String) -> String:
	var good: String = sim.neighbors.eager_for(id) if sim != null else ""
	return "Loves %s: pays %d%% more" % [Kit.words(good).to_lower(), roundi((sim.neighbors.eager_pay(id, good) - 1.0) * 100.0)] if good != "" else ""

## "Takes planks, gives metal cheap" ("" = no such deal).
static func swaps(sim, id: String) -> String:
	var deal: Dictionary = sim.neighbors.swap_of(id) if sim != null else {}
	return "Takes much %s, gives cheap %s" % [Kit.words(deal["takes"]).to_lower(), Kit.words(deal["gives"]).to_lower()] if not deal.is_empty() else ""

## One good: [picture] Food  4 [coin]  [Buy 1] [Buy 5]. The price is green when it is a good deal for you.
func _line(parent: Control, art: Texture2D, caption: String, price: int, color: Color) -> HBoxContainer:
	var card := Kit.card(parent, 0)
	var line := Kit.row(card, 8)
	Kit.picture(line, art, 38)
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

## The word for a price in its colour (sim_neighbors.deal_level).
func _word(line: Control, level: int, selling: bool) -> void:
	var l := Kit.label(line.get_node("Price"), _sim.neighbors.level_word(level, selling), 14, TradeGoods.tint(level))
	l.name = "Level"

## An empty snapshot (not at a stall) hides the section.
func refresh(snapshot: Dictionary, sim = null) -> void:
	if sim != null:
		_sim = sim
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
	Kit.friend(pips, _sim.neighbors.friend_view(id))
	var help := defence(_sim, id)
	Kit.clear(fighters)
	fighters.visible = not help.is_empty()
	if not help.is_empty():
		Kit.picture(fighters, Kit.texture(help["icon"]), 26)
		Kit.label(fighters, help["text"], 15, Kit.TEXT if help["on"] else Kit.QUIET)
	Kit.clear(likes)
	var love := loves(_sim, id)
	likes.visible = love != ""
	if love != "":
		Kit.amount(likes, Kit.good_texture(_sim.neighbors.eager_for(id)), love, Kit.GOOD, 15, 22)
	var deal := swaps(_sim, id)
	if deal != "":
		likes.visible = true
		Kit.amount(likes, Kit.good_texture(_sim.neighbors.swap_of(id)["gives"]), deal, Kit.GOOD, 15, 22).name = "Swap"
	bag.text = "%d/%d" % [snapshot["pack"], snapshot["capacity"]]
	for box in [sells, buys, blueprints, order_box]:
		Kit.clear(box)
	for row in snapshot["sells"]:
		var good: String = row["good"]
		if good_shown.is_valid() and not good_shown.call(good):
			continue
		var line := _line(sells, Kit.good_texture(good), Kit.words(good), row["price"], TradeGoods.tint(int(row["level"])))
		_word(line, int(row["level"]), false)
		_button(line, "Buy 1", row["buy_one"], func(): trade.emit("buy", id, good, 1))
		_button(line, "Buy 5", row["buy_five"], func(): trade.emit("buy", id, good, 5))
	for row in snapshot["buys"]:
		var good: String = row["good"]
		if good_shown.is_valid() and not good_shown.call(good):
			continue
		var carried: int = row["carried"]
		var line := _line(buys, Kit.good_texture(good), Kit.words(good) + (" ×%d" % carried if carried > 0 else ""), row["price"], TradeGoods.tint(int(row["level"])))
		_word(line, int(row["level"]), true)
		if carried > 0:
			_button(line, "Sell 1", row["sell_one"], func(): trade.emit("sell", id, good, 1))
			_button(line, "Sell all", row["sell_all"], func(): trade.emit("sell", id, good, int(row["to_sell"])))
		else:
			Kit.label(line, "none in bag", 15, Kit.QUIET)
	for offer in snapshot["blueprints"]:
		var kind: String = offer["kind"]
		if offer["owned"]:
			continue
		var thumb := "res://assets/ui/thumbs/%s.png" % kind
		var line := _line(blueprints, Art.of(thumb) if ResourceLoader.exists(thumb) else Kit.texture("house"), "%s blueprint" % Kit.words(kind), offer["price"], Kit.COIN)
		_button(line, "Buy", offer["problem"], func(): trade.emit("blueprint", id, kind, 1))
	_build_order(id, snapshot.get("order", {}))

func _build_order(id: String, view: Dictionary) -> void:
	if view.is_empty() or _sim == null:
		return
	var card := Kit.card(order_box, 8)
	var send := func(action: String, more: Dictionary = {}):
		var command := {"cmd": "order", "action": action, "id": id}
		command.merge(more)
		order_command.emit(command)
	# Loaded by path: the Trade sheet holds this section, so a preload would go round in a circle.
	load("res://scripts/ui/routes_panel.gd").order_choice(card, _sim, view, func(): send.call("pick"))
	var line := Kit.row(card, 8)
	var give := Kit.button(line, "Give", func(): send.call("give"), true)
	give.name = "Give"
	give.disabled = not view["can_give"]
	# Accept lets the town make and bring the rest; after that the row tells what happens now.
	if order_steps.is_valid():
		order_steps.call(card, id, view)
