extends VBoxContainer
## The goods of the Trade page. Every good is one bar: what is here, below which number it is bought, above which it is
## sold, and what a unit costs and brings now, with one of five words for the price (owner, 2026-12-28: "Relook at ui / I
## want celing and floor to set up", "u ahow me quotes from diff villages", "Put 5 level of price", "buy at any point this
## item when it is below this level of number and also matches this price range or better"). A tap opens a good: the two
## rules, and buying by hand with the price of every village. Reads sim_dealer.gd; every change is one sim command.
const Kit = preload("res://scripts/ui/kit.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
signal command(cmd: Dictionary)
signal changed
const AMAZING := Color("#6d3bb3")
const TINTS := [Kit.QUIET, Kit.BAD, Kit.WARN, Kit.TEXT, Kit.GOOD, AMAZING]
var open := ""
var _show_all := false
## The order of the list stays as it is while the page is open.
var _places: Array = []
var _many := 10
var _sim

static func tint(level: int) -> Color:
	return TINTS[clampi(level, 0, 5)]

func forget() -> void:
	open = ""
	_show_all = false
	_places = []

## Plain figures: the page is drawn anew when they differ.
func facts(sim) -> Dictionary:
	_sim = sim
	var rows: Array = sim.dealer.rows().filter(func(row): return ReleaseGate.good_shown(sim, row["good"]))
	var out := {"rows": rows, "open": open, "all": _show_all, "many": _many, "keep": int(sim.trade_post.coin_floor)}
	if open != "":
		out["quotes"] = sim.dealer.quotes(open, _many)
		out["offers"] = sim.dealer.offers(open)
		out["now"] = sim.dealer.now_price(open, _many)
		out["now_problem"] = sim.dealer.now_problem(open, _many)
	return out

func show_facts(data: Dictionary) -> void:
	Kit.clear(self)
	var rows := {}
	for row in data["rows"]:
		rows[row["good"]] = row
	# What the player set comes first, then what lies here, the most worth on top.
	var rank := func(row: Dictionary) -> int:
		return 0 if int(row["buy_at"]) > 0 or row["own_top"] else (1 if int(row["have"]) > 0 else 2)
	var worth := func(row: Dictionary) -> int: return int(row["have"]) * _sim.neighbors.base(row["good"])
	var sorted: Array = data["rows"].duplicate()
	sorted.sort_custom(func(a, b): return [rank.call(a), -worth.call(a), a["good"]] < [rank.call(b), -worth.call(b), b["good"]])
	for row in sorted:
		if not _places.has(row["good"]):
			_places.append(row["good"])
	var hidden := 0
	for good in _places:
		if not rows.has(good):
			continue
		if rank.call(rows[good]) == 2 and rows[good]["buy"].is_empty() and good != open and not _show_all:
			hidden += 1
			continue
		_good(rows[good], data)
	if hidden > 0:
		Kit.button(self, "%d more" % hidden, func():
			_show_all = true
			changed.emit(), false, Kit.texture("plus")).name = "MoreGoods"
	var card := Kit.card(self)
	card.get_parent().name = "Purse"
	var line := Kit.row(card)
	Kit.picture(line, Kit.texture("coins"), 26)
	Kit.label(line, "Traders never spend the last", 16)
	Kit.space(line)
	var keep := int(data["keep"])
	_stepper(line, "Keep", keep, func(value): command.emit({"cmd": "market", "action": "floor", "value": value}), 5)

func _good(row: Dictionary, data: Dictionary) -> void:
	var good := str(row["good"])
	var wide := good == open
	var box := Kit.card(self, 8)
	var frame: PanelContainer = box.get_parent()
	frame.name = "Good_" + good
	if wide:
		frame.add_theme_stylebox_override("panel", Kit.skin(Kit.CARD, Color("#2f7fd1"), 14, 3, 9))
	var b := Button.new()
	b.name = "Open"
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.pressed.connect(func():
		open = "" if wide else good
		changed.emit())
	box.add_child(b)
	var line := Kit.row(b, 10)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Kit.picture(line, Kit.good_texture(good), 44)
	var col := Kit.column(line, 4)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := Kit.row(col, 8)
	Kit.title(top, Kit.words(good), 18).name = "Name"
	Kit.label(top, str(int(row["have"])), 18).name = "Have"
	Kit.space(top)
	var state := str(row["state"])
	var good_news := state.begins_with("Bringing") or state.begins_with("Selling")
	Kit.label(top, state, 15, Kit.GOOD if good_news else (Kit.QUIET if state in ["Fine", "Goes next", "Comes next"] else Kit.WARN)).name = "State"
	var bar := Bar.new()
	bar.name = "Bar"
	bar.row = row
	col.add_child(bar)
	var under := Kit.row(col, 6)
	_price(under, "Buy", row["buy"], "Buy")
	if int(row["buy_at"]) > 0:
		Kit.label(under, "below %d" % int(row["floor"]), 14, Kit.QUIET).name = "Below"
	Kit.space(under)
	if int(row["sell_at"]) > 0 and int(row["top"]) >= 0 and not row["sale"].is_empty():
		Kit.label(under, "above %d" % int(row["top"]), 14, Kit.QUIET).name = "Above"
	_price(under, "Sell", row["sale"], "Sell")
	var fit := func(): b.custom_minimum_size.y = maxf(76, line.get_combined_minimum_size().y)
	line.minimum_size_changed.connect(fit)
	fit.call()
	if wide:
		_rules(box, row, data)
		_by_hand(box, row, data)

## "Sell 17 High": what the best village asks or pays now.
func _price(line: Control, words: String, deal: Dictionary, name_: String) -> void:
	if deal.is_empty():
		return
	var r := Kit.row(line, 4)
	r.name = name_
	Kit.label(r, words, 15, Kit.QUIET)
	Kit.picture(r, Kit.texture("coins"), 18)
	Kit.label(r, "%d %s" % [int(deal["price"]), _sim.neighbors.level_word(int(deal["level"]), name_ == "Sell")], 15, tint(int(deal["level"])))

func _line(box: Control) -> void:
	var l := HSeparator.new()
	l.add_theme_stylebox_override("separator", Kit.skin(Kit.CARD_EDGE, Kit.CARD_EDGE, 1, 0, 0))
	l.add_theme_constant_override("separation", 6)
	box.add_child(l)

func _rules(box: Control, row: Dictionary, data: Dictionary) -> void:
	_line(box)
	if row["buy"].is_empty():
		Kit.label(box, "No village sells it", 15, Kit.QUIET)
	else:
		_rule(box, row, "buy", "Buy", "when below", int(row["floor"]), "floor")
	_line(box)
	if row["sale"].is_empty():
		Kit.label(box, "No village buys it", 15, Kit.QUIET)
	else:
		_rule(box, row, "sell", "Sell", "when above", int(row["top"]), "top")
		if int(row.get("fine", 0)) > 0:
			Kit.amount(box, Kit.texture("gem"), "%d fine: double price%s" % [int(row["fine"]), ". %d kept for a weapon" % mini(int(row["fine"]), int(row["fine_kept"])) if int(row["fine_kept"]) > 0 else ""], Kit.GOOD, 15, 22).name = "Fine"
		var pays := Kit.flow(box, 10)
		pays.name = "Offers"
		for r in data["offers"]:
			var one := Kit.row(pays, 4)
			Kit.label(one, str(r["name"]), 14, Kit.QUIET)
			Kit.label(one, "%d %s" % [int(r["price"]), _sim.neighbors.level_word(int(r["level"]), true)], 14, tint(int(r["level"])))
	if row["own_floor"] or row["own_top"]:
		Kit.button(box, "Automatic numbers", func():
			_deal({"action": "mark", "good": row["good"], "mark": "top", "value": -1})
			_deal({"action": "mark", "good": row["good"], "mark": "floor", "value": -1})).name = "Automatic"

## Buy  when below   [-] 15 [+]   [On]
## [Very high] [High] [Normal] [Low] [Amazing]   the picked one and all better ones are lit
func _rule(box: Control, row: Dictionary, side: String, title: String, words: String, number: int, mark: String) -> void:
	var good := str(row["good"])
	var at := int(row[side + "_at"])
	var part := Kit.column(box, 6)
	part.name = title + "Rule"
	var line := Kit.row(part, 8)
	Kit.title(line, title, 18)
	if at > 0:
		Kit.label(line, words, 15, Kit.QUIET)
	Kit.space(line)
	if at > 0:
		_stepper(line, "Number", maxi(0, number), func(value): _deal({"action": "mark", "good": good, "mark": mark, "value": value}), 1)
	Kit.button(line, "On" if at > 0 else "Off", func(): _deal({"action": "say", "good": good, "side": side, "value": 0 if at > 0 else (3 if side == "buy" else 1)}), at > 0, null, 64).name = "Switch"
	if at == 0:
		return
	var levels := Kit.row(part, 4)
	levels.name = "Levels"
	for level in range(1, 6):
		var b := Kit.button(levels, _sim.neighbors.level_word(level, side == "sell"), func(): _deal({"action": "say", "good": good, "side": side, "value": level}))
		b.name = "Level_%d" % level
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_font_size_override("font_size", 14)
		b.clip_text = true
		b.size_flags_stretch_ratio = 1.25 if level in [1, 5] else 1.0
		var lit := level >= at
		for look in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(look, Kit.skin(Color("#fff0c4"), tint(level), 12, 3 if level == at else 2, 4) if lit else Kit.skin(Kit.CARD, Kit.CARD_EDGE, 12, 2, 4))
		for color in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(color, tint(level) if lit else Kit.QUIET)
	Kit.label(part, "at any price" if at == 1 else "at this price or better", 14, Kit.QUIET).name = "Words"

func _by_hand(box: Control, row: Dictionary, data: Dictionary) -> void:
	var good := str(row["good"])
	_line(box)
	var part := Kit.column(box, 8)
	part.name = "ByHand"
	var head := Kit.row(part, 8)
	Kit.title(head, "Buy now", 18)
	Kit.space(head)
	_stepper(head, "Many", _many, func(value):
		_many = clampi(value, 1, 200)
		changed.emit(), 1)
	for q in data["quotes"]:
		_quote(part, "From_" + str(q["id"]), str(q["name"]), str(q["problem"]) if str(q["problem"]) != "" else "here in about %d s" % int(q["seconds"]), int(q["each"]), int(q["level"]), int(q["sum"]), str(q["problem"]),
			func(): _deal({"action": "buy_at", "id": q["id"], "good": good, "qty": _many}))
	var problem := str(data["now_problem"])
	_quote(part, "RightNow", "Right now", problem if problem != "" else "no waiting", ceili(float(data["now"]) / float(_many)), 0, int(data["now"]), problem,
		func(): _deal({"action": "buy_now", "good": good, "qty": _many}))

func _quote(box: Control, name_: String, who: String, words: String, each: int, level: int, sum: int, problem: String, action: Callable) -> void:
	var line := Kit.row(box, 8)
	line.name = name_
	var col := Kit.column(line, 0)
	Kit.label(col, who, 16)
	Kit.label(col, words, 14, Kit.WARN if problem != "" else Kit.QUIET).name = "Words"
	var price := Kit.column(line, 0)
	price.size_flags_horizontal = Control.SIZE_SHRINK_END
	Kit.label(price, "%d each" % each, 16).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if level > 0:
		Kit.label(price, _sim.neighbors.level_word(level, false), 14, tint(level)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var b := Kit.button(line, str(sum), action, level > 0, Kit.texture("coins"), 116)
	b.name = "Pay"
	b.disabled = problem != ""

func _deal(more: Dictionary) -> void:
	command.emit({"cmd": "deal"}.merged(more))

func _stepper(line: Control, name_: String, now: int, change: Callable, least: int) -> void:
	var st := Stepper.new()
	st.name = name_
	st.set_value(str(now), now > 0 and (least == 0 or now > (0 if name_ != "Many" else 1)))
	st.value_label.custom_minimum_size.x = 48
	st.minus.custom_minimum_size.x = 48
	st.plus.custom_minimum_size.x = 48
	st.stepped.connect(func(way: int): change.call(next(now, way)))
	line.add_child(st)

## Small steps while it is little, bigger ones later; always onto round numbers.
static func next(now: int, way: int) -> int:
	var from := now if way > 0 else now - 1
	var step := 1 if from < 10 else (5 if from < 50 else (10 if from < 200 else (50 if from < 1000 else 250)))
	return (floori(float(now) / step) + 1) * step if way > 0 else floori(float(maxi(0, now - 1)) / step) * step

## Yellow below the one number, green above the other, a dark mark where the store stands. A rule that is off has no colour.
class Bar extends Control:
	var row: Dictionary = {}

	func _init() -> void:
		custom_minimum_size = Vector2(120, 14)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var low := int(row["floor"]) if int(row["buy_at"]) > 0 else 0
		var high := int(row["top"]) if int(row["sell_at"]) > 0 and int(row["top"]) >= 0 and not row["sale"].is_empty() else -1
		var have := int(row["have"])
		var most := maxf(10.0, maxf(1.5 * maxf(low, high), 1.1 * have))
		var h := size.y
		_part(0.0, size.x, Kit.WELL)
		if low > 0:
			_part(0.0, size.x * low / most, Kit.PRIMARY)
		if high >= 0:
			_part(size.x * high / most, size.x, Kit.FINE_FILL)
		var x := clampf(size.x * have / most, 4.0, size.x - 4.0)
		draw_style_box(Kit.skin(Kit.TITLE, Kit.CARD, 5, 2, 0), Rect2(x - 6.0, -2.0, 12.0, h + 4.0))

	func _part(from: float, to: float, fill: Color) -> void:
		draw_style_box(Kit.skin(fill, fill, 5, 0, 0), Rect2(from, 2.0, maxf(0.0, to - from), size.y - 4.0))
