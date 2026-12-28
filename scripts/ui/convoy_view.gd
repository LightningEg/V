extends VBoxContainer
## The convoy between the two cities: a part of the Trade page once the second one is founded. On top the cart: where it
## is and what lies on it. It carries by itself what one city has too much of and the other lacks. Then one line for each
## good with the two cities as buttons, each with what it has: a tap on one fixes the good by hand, it goes there, and one
## thing more is asked: how much stays behind. A tap on the lit one stops it. "By itself" gives it back to the cart.
## A view only: every change is one sim command (`city send`).
const Kit = preload("res://scripts/ui/kit.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const STEP := 10
## What stays behind when a good is sent for the first time.
const KEEP := 20
signal send(city: String, good: String, keep: int)
signal auto(good: String)
## The page has to be drawn anew (something was opened).
signal turned
## The order of the list: it stays as it is while the page is open.
var _places: Array = []
var _all := false

func _init() -> void:
	name = "Convoy"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	hide()

## The page was closed.
func forget() -> void:
	_places = []
	_all = false

## What the page looks like depends on this.
static func key(sim) -> Array:
	return [sim.cities.rows(), sim.cities.convoy_line(), sim.cities.convoy.get("goods", {}).duplicate(), sim.cities.far_line()] if sim.cities.founded() else []

func build(sim) -> void:
	Kit.clear(self)
	var cities = sim.cities
	visible = cities.founded()
	if not visible:
		return
	var card := Kit.card(self, 6)
	var head := Kit.row(card, 8)
	Kit.picture(head, Kit.texture("truck"), 34)
	Kit.title(head, "Convoy", 20)
	Kit.space(head)
	Kit.label(head, cities.convoy_line(), 15, Kit.QUIET).name = "State"
	var goods: Dictionary = cities.convoy["goods"]
	if not goods.is_empty():
		var load := Kit.flow(card, 10)
		load.name = "Load"
		for good in goods:
			Kit.good_amount(load, str(good), str(int(goods[good])), Kit.TEXT, 16, 22)
	var far: String = cities.far_line()
	if far != "":
		Kit.label(card, far, 15, Kit.QUIET, true).name = "Far"
	Kit.label(self, "It carries what one city has too much of and the other lacks. Tap a city to fix a good by hand", 15, Kit.QUIET, true)
	var rows := {}
	for row in cities.rows():
		rows[row["good"]] = row
	var rank := func(row: Dictionary) -> int:
		if int(row["keep_here"]) >= 0 or int(row["keep_there"]) >= 0 or row["held"]:
			return 0
		return 1 if int(row["here"]) + int(row["there"]) > 0 else 2
	var sorted: Array = rows.values()
	sorted.sort_custom(func(a, b): return [rank.call(a), -int(a["here"]) - int(a["there"]), str(a["good"])] < [rank.call(b), -int(b["here"]) - int(b["there"]), str(b["good"])])
	for row in sorted:
		if not _places.has(row["good"]):
			_places.append(row["good"])
	var hidden := 0
	for good in _places:
		if not ReleaseGate.good_shown(sim, good):
			continue
		if rank.call(rows[good]) == 2 and not _all:
			hidden += 1
			continue
		_good_row(cities, rows[good])
	if hidden > 0:
		Kit.button(self, "%d more" % hidden, func():
			_all = true
			turned.emit(), false, Kit.texture("plus")).name = "MoreGoods"

## [planks] Planks  [Home 120] [Saltmarsh 14]; under a lit one: "Home keeps - 40 +".
func _good_row(cities, row: Dictionary) -> void:
	var good := str(row["good"])
	var here: String = cities.here()
	var there: String = cities.other()
	var keep := {here: int(row["keep_here"]), there: int(row["keep_there"])}
	var stock := {here: int(row["here"]), there: int(row["there"])}
	var runs: bool = keep.values().any(func(n): return n >= 0)
	var fixed: bool = runs or row["held"]
	var box := Kit.card(self, 6)
	var frame: PanelContainer = box.get_parent()
	frame.name = "Convoy_" + good
	frame.add_theme_stylebox_override("panel", Kit.skin(Kit.PICKED if runs else Kit.CARD, Kit.PICKED_EDGE if runs else Kit.CARD_EDGE, 14, 2, 8))
	var line := Kit.row(box, 8)
	Kit.picture(line, Kit.good_texture(good), 36)
	var said := Kit.label(line, Kit.words(good), 17)
	said.name = "Name"
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.clip_text = true
	said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# Home always stands on the left, wherever the hero is.
	var towns := [here, there] if here == "" else [there, here]
	for to in towns:
		var from: String = there if to == here else here
		_town_button(line, cities.name_of(to), stock[to], keep[from] >= 0, func():
			if keep[from] >= 0:
				send.emit(from, good, -1)
				return
			send.emit(from, good, KEEP)).name = "To_" + (to if to != "" else "home")
	if fixed:
		var by_hand := Kit.row(box, 6)
		by_hand.name = "ByHand"
		Kit.label(by_hand, "Set by hand" if runs else "Stays where it is", 15, Kit.QUIET)
		Kit.space(by_hand)
		Kit.button(by_hand, "By itself", func(): auto.emit(good), false, null, 110).name = "Auto"
	for from in towns:
		if keep[from] < 0:
			continue
		var more := Kit.row(box, 6)
		more.name = "Keep"
		Kit.label(more, "%s keeps" % cities.name_of(from), 16)
		Kit.space(more)
		var stepper = Stepper.new()
		more.add_child(stepper)
		stepper.set_value(str(keep[from]), keep[from] > 0)
		stepper.stepped.connect(func(d): send.emit(from, good, maxi(0, int(keep[from]) + d * STEP)))

func _town_button(line: Control, caption: String, many: int, lit: bool, action: Callable) -> Button:
	var b := Kit.button(line, "", action, lit, null, 96)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	var inside := Kit.column(b, 0)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.label(inside, caption, 15, Kit.INK if lit else Kit.TEXT).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Kit.label(inside, str(many), 16, Kit.INK if lit else (Kit.TEXT if many > 0 else Kit.QUIET)).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fit := func(): b.custom_minimum_size = Vector2(maxf(96, inside.get_combined_minimum_size().x + 12), maxf(50, inside.get_combined_minimum_size().y + 6))
	inside.minimum_size_changed.connect(fit)
	fit.call()
	return b
