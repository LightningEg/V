extends VBoxContainer
## U7 card: renders one data model (built by scripts/ui/card_data.gd from sim snapshots) with the
## U1 stepper, U2 state bar and U3 goods chip. A view only: every press emits `action(id)`; the world
## turns it into one sim command. The model:
## {title, badge, friend:{level,name,points,next}, facts:[{icon,text,tint}] (a row of pictures with a number), lines:[str or {text,id}] (a line with an id can be tapped),
##  products:[{id,name,in,out,state,text}] (one row for each line of a machine), bag:{id,text,chips,locked}, order:{lines:[{good,text}],coins}, recipe:{in,out,seconds}, bars:[{label,value,max,text}], state:{label,shares},
##  more_facts (facts of the second page), refund:[{good,text}] (what comes back, over an armed Demolish),
##  tiles:[{id, good or icon, title, text, picked}] (tap to pick), steppers:[{id,label,good,text,can_minus,can_plus,picks:[{id,caption,picked}]}], chips:[{good,text}], chips_more, buttons:[{id,caption,primary,disabled}]}
## Rare things carry `more: true` (bars, steppers, buttons) or sit in `more_lines`: they are on a second page behind
## one More button, so a card never grows over the thumb stick.
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const StateBar = preload("res://scripts/ui/components/state_bar.gd")
const GoodsChip = preload("res://scripts/ui/components/goods_chip.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const InOut = preload("res://scripts/ui/in_out.gd")
const TouchScroll = preload("res://scripts/ui/touch_scroll.gd")
signal action(id: String)
var model: Dictionary = {}
var _key := ""
## The title of the card whose More is open ("" = none): another card starts folded.
var _open := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 5)

## Rebuilds only when the model changed, and never the same card under a finger, so a refresh never eats a tap.
func show_model(data: Dictionary) -> void:
	var key := var_to_str(data)
	if key == _key or (str(data.get("title", "")) == str(model.get("title", "")) and TouchScroll.finger_on(self)):
		return
	_key = key
	model = data
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_build()

func clear() -> void:
	_key = ""
	model = {}
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _label(text: String, size: int = 16, parent: Control = self, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.add_theme_font_size_override("font_size", size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func _row(parent: Control = self) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", 6)
	parent.add_child(r)
	return r

func _shown(items: Array) -> Array:
	return items.filter(func(i): return bool(i.get("more", false)) == _second_page())

func _second_page() -> bool:
	return _open != "" and _open == str(model.get("title", "")) and _has_more()

func _has_more() -> bool:
	if not model.get("more_lines", []).is_empty():
		return true
	for part in ["bars", "tiles", "steppers", "buttons"]:
		for item in model.get(part, []):
			if bool(item.get("more", false)):
				return true
	return bool(model.get("chips_more", false))

## "Why?" may be asked from the second page; its answer is on the first.
func _press(id: String) -> void:
	if id == "why":
		_open = ""
	if id == "parts": # they lie on the second page
		_toggle_more()
		return
	action.emit(id)

func _toggle_more() -> void:
	_open = "" if _open == str(model.get("title", "")) else str(model.get("title", ""))
	var data := model
	_key = ""
	show_model(data)

## Pictures to tap: the picked ones are lit. Three in a row for goods, two for choices with a name.
func _tiles(items: Array) -> void:
	if items.is_empty():
		return
	var grid := GridContainer.new()
	grid.name = "Tiles"
	var named := items.any(func(i): return str(i.get("title", "")) != "")
	grid.columns = 2 if named else 3
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	add_child(grid)
	for item in items:
		var id := str(item["id"])
		var art: Texture2D = Kit.good_texture(str(item["good"])) if item.has("good") else Kit.texture(str(item["icon"]))
		var picked := bool(item.get("picked", false))
		var b: Button
		var me: Array = [] # the button comes after this function, and a function keeps what a variable held when it was made
		var tapped := func():
			me[0].set_pressed_no_signal(picked) # lit only once the game says so
			action.emit(id)
		if named:
			b = Kit.choice(grid, art, str(item["title"]), str(item["text"]), picked, tapped)
		else:
			b = Kit.tile(grid, art, str(item["text"]), picked, tapped)
			b.custom_minimum_size = Vector2(98, 66)
			if item.has("good"):
				var words: VBoxContainer = b.get_child(0)
				words.add_theme_constant_override("separation", 0)
				Kit.label(words, Kit.words(str(item["good"])), 15, Kit.QUIET).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				_fit(b, words, Vector2(98, 78))
		me.append(b)
		b.name = "Tile_" + id
		b.set_meta("id", id)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if item.has("good"):
			b.tooltip_text = Kit.words(str(item["good"]))
			b.set_meta("caption", b.tooltip_text)

## The button is as large as what is in it, at every text size.
func _fit(b: Button, inside: Control, least: Vector2) -> void:
	var fit := func(): b.custom_minimum_size = least.max(inside.get_combined_minimum_size() + Vector2(12, 10))
	inside.minimum_size_changed.connect(fit)
	fit.call()

## What it is for, always in sight, and a "?" to its page in Help (owner, 2026-12-24: "I also want a description of what a
## thing does").
func _about(text: String, look: String) -> void:
	if text == "":
		return
	var r := _row()
	r.name = "About"
	var said := _label(text, 15, r)
	said.add_theme_color_override("font_color", Kit.QUIET)
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if look != "":
		Kit.button(r, "", func(): action.emit("look:" + look), false, Kit.texture("circle-help"), 48).name = "Look"

## Beds 2/4, a heart +10%: a picture and a number each.
func _facts(items: Array) -> void:
	if items.is_empty():
		return
	var r := _flow("Facts", 14)
	for f in items:
		if f.has("pale"): # only the picture: bright = there, pale = not yet
			var art := Kit.picture(r, Kit.good_texture(str(f["good"])), 26)
			art.modulate.a = 0.28 if bool(f["pale"]) else 1.0
			art.tooltip_text = Kit.words(str(f["good"]))
		elif f.has("good"):
			Kit.good_amount(r, str(f["good"]), str(f["text"]))
		else:
			# "count" shows the picture that many times (skulls: how dangerous).
			for i in int(f.get("count", 1)) - 1:
				Kit.picture(r, Kit.texture(str(f["icon"])), 24, f.get("tint", Color.WHITE))
			var fact := Kit.amount(r, Kit.texture(str(f["icon"])), str(f["text"]), Kit.TEXT, 17, 26, f.get("tint", Color.WHITE))
			if str(f["text"]).length() > 24:
				# Many names: they wrap instead of pushing the card wide.
				fact.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				fact.custom_minimum_size.x = 260
				(fact.get_child(1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				(fact.get_child(1) as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL

## A face, how many, and the weapons made for it (fit_lines.gd).
func _fits(rows: Array) -> void:
	for one in rows:
		var r := _flow("Fit_" + str(one["kind"]), 8)
		Kit.picture(r, Kit.enemy_texture(str(one["kind"])), 30)
		Kit.label(r, "%s ×%d" % [one["name"], int(one["n"])], 16)
		for art in one["weapons"]:
			Kit.picture(r, Kit.item_texture(str(art)), 28)
		Kit.label(r, str(one["more"]), 16, Kit.GOOD)

func _flow(id: String, gap: int) -> HFlowContainer:
	var r := Kit.flow(self, gap)
	r.name = id
	return r

## What a village asks for, and what it gives.
func _order(order: Dictionary) -> void:
	if order.is_empty():
		return
	var r := _flow("Order", 12)
	for l in order["lines"]:
		Kit.good_amount(r, str(l["good"]), str(l["text"]))
	Kit.label(r, "→", 17)
	Kit.coins(r, str(order["coins"]))

## The product lines of a machine, one under the other: what goes in, what comes out, how it runs.
const DOT := {"on": Kit.GOOD, "waits": Kit.WARN, "off": Kit.QUIET, "closed": Kit.QUIET}
func _products(items: Array) -> void:
	if items.is_empty():
		return
	var box := Kit.column(self, 5)
	box.name = "Products"
	for item in items:
		var id := str(item["id"])
		var state := str(item["state"])
		var b := _small_tile(box, state in ["on", "waits"] and id != "")
		b.name = "Line_" + str(item["name"]).replace(" ", "_").to_lower()
		b.set_meta("id", id)
		b.tooltip_text = str(item["name"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_PASS if id != "" else Control.MOUSE_FILTER_IGNORE
		b.pressed.connect(func():
			b.set_pressed_no_signal(state in ["on", "waits"]) # changes only once the game says so
			if not TouchScroll.dragged:
				action.emit(id))
		var row := Kit.row(b, 5)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		row.modulate.a = 0.5 if state in ["off", "closed"] else 1.0
		for pair in item["in"]:
			Kit.amount(row, Kit.good_texture(str(pair[0])), str(pair[1]), Kit.TEXT, 15, 22)
		if not item["in"].is_empty():
			Kit.label(row, "→", 16, Kit.QUIET)
		for pair in item["out"]:
			Kit.amount(row, Kit.good_texture(str(pair[0])), str(pair[1]) if str(pair[1]) != "1" else "", Kit.TEXT, 16, 28)
		Kit.label(row, str(item["name"]), 16)
		var said := Kit.label(row, str(item["text"]), 14, DOT[state])
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		said.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		said.clip_text = true
		said.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_fit(b, row, Vector2(0, 46))

## What goes in and out a minute with the people there now, and one level higher.
func _minute(figures: Dictionary, title: String) -> void:
	if figures.is_empty():
		return
	var r := _flow(title.replace(" ", ""), 6)
	Kit.label(r, title, 15, Kit.QUIET).custom_minimum_size.x = 66
	for good in figures["in"]:
		Kit.amount(r, Kit.good_texture(str(good)), "−" + InOut.number(float(figures["in"][good])), Kit.WARN, 16, 24)
	if not figures["in"].is_empty():
		Kit.label(r, "→", 16, Kit.QUIET)
	for good in figures["out"]:
		Kit.amount(r, Kit.good_texture(str(good)), "+" + InOut.number(float(figures["out"][good])), Kit.GOOD, 16, 24)

## The next bigger bag, one tap.
func _bag(bag: Dictionary) -> void:
	if bag.is_empty():
		return
	var b := _small_tile(self, false)
	b.name = "Bag"
	b.set_meta("id", str(bag["id"]))
	b.toggle_mode = false
	b.disabled = str(bag["locked"]) != "" or bag["chips"].any(func(c): return bool(c["short"]))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func(): action.emit(str(bag["id"])))
	var row := Kit.row(b, 8)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	Kit.picture(row, Kit.texture("backpack"), 30)
	var said := Kit.label(row, str(bag["text"]), 16)
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if str(bag["locked"]) != "":
		row.modulate.a = 0.5
		Kit.label(row, str(bag["locked"]), 14, Kit.QUIET)
	else:
		for c in bag["chips"]:
			Kit.good_amount(row, str(c["good"]), str(c["text"]), Kit.WARN if bool(c["short"]) else Kit.TEXT, 15, 20)
	_fit(b, row, Vector2(0, 46))

func _small_tile(parent: Control, picked: bool) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.set_pressed_no_signal(picked)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(64, 56)
	for state in ["normal", "hover"]:
		b.add_theme_stylebox_override(state, Kit.key(Kit.CARD, Kit.LIP, 13, 6))
	for state in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(state, Kit.skin(Kit.PICKED, Kit.PICKED_EDGE, 13, 3, 6))
	parent.add_child(b)
	return b

## What a land gives, each with what it counts for: [{icon, who, text}].
func _gives(items: Array) -> void:
	if items.is_empty():
		return
	var box := Kit.column(self, 4)
	box.name = "Gives"
	for item in items:
		var r := Kit.row(box, 8)
		Kit.picture(r, Kit.texture(str(item["icon"])), 24).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var who := Kit.label(r, str(item["who"]), 16, Kit.QUIET)
		who.custom_minimum_size.x = 112
		who.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var what := Kit.label(r, str(item["text"]), 16, Kit.TEXT, true)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL

## A line that answers a tap (the reason a machine stands still); without an id it is only orange.
func _line_button(text: String, id: String, color: Color) -> void:
	var l := _label(text, 16)
	l.name = "Line_" + id
	if id == "":
		l.name = "Stuck"
		l.add_theme_color_override("font_color", color)
		return
	l.mouse_filter = Control.MOUSE_FILTER_PASS # the finger may also drag the card's list
	l.add_theme_color_override("font_color", color)
	l.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not TouchScroll.dragged:
			_press(id))
	# The dotted underline of a link, under the whole line.
	l.draw.connect(func():
		l.draw_dashed_line(Vector2(0, l.size.y - 1.0), Vector2(minf(l.size.x, l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x), l.size.y - 1.0), Color(color, 0.6), 1.0, 4.0))

## Small switches under a stepper, the one in force is lit.
func _picks(items: Array, art: String = "", words: String = "") -> void:
	var r := _row()
	if art != "":
		Kit.picture(r, Kit.texture(art), 26)
	if words != "":
		_label(words, 15, r)
	r.name = "Picks"
	r.alignment = BoxContainer.ALIGNMENT_END
	for item in items:
		var b := _small_tile(r, bool(item["picked"]))
		b.custom_minimum_size = Vector2(84, 48)
		b.text = str(item["caption"])
		b.add_theme_font_size_override("font_size", 16)
		for part in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(part, Kit.TITLE if bool(item["picked"]) else Kit.TEXT)
		b.set_meta("id", str(item["id"]))
		b.pressed.connect(func():
			b.set_pressed_no_signal(bool(item["picked"]))
			if not bool(item["picked"]):
				action.emit(str(item["id"])))

func _build() -> void:
	var head := _row()
	if model.get("art") is Texture2D or str(model.get("art", "")) != "":
		Kit.picture(head, model["art"] if model["art"] is Texture2D else Kit.texture(str(model["art"])), 44)
	var title := _label(str(model.get("title", "")), 21, head)
	title.name = "Title"
	Kit.head(title, 21)
	if str(model.get("badge", "")) != "":
		var badge := Label.new()
		badge.name = "Badge"
		badge.text = str(model["badge"])
		badge.add_theme_font_size_override("font_size", 16)
		badge.add_theme_color_override("font_color", Kit.INK)
		var skin := Kit.skin(Color("#ffdf8f"), Kit.PRIMARY_LIP, 10, 0, 2)
		if model.has("badge_color"): # a colour that says something: how strong a nest is
			skin = Kit.skin(model["badge_color"], model["badge_color"], 10, 0, 2)
			badge.add_theme_color_override("font_color", Color.WHITE)
		skin.content_margin_left = 9
		skin.content_margin_right = 9
		badge.add_theme_stylebox_override("normal", skin)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(badge)
	if model.has("friend"):
		Kit.friend(head, model["friend"])
	# Room for the red button of the selection card.
	var corner := Control.new()
	corner.custom_minimum_size = Vector2(44, 44)
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(corner)
	var second := _second_page()
	if not second:
		_about(str(model.get("about", "")), str(model.get("look", "")))
	_facts(model.get("more_facts" if second else "facts", []))
	if not second:
		_fits(model.get("fits", []))
		_gives(model.get("gives", []))
	if not second:
		_order(model.get("order", {}))
		_products(model.get("products", []))
		_minute(model.get("minute", {}), "A minute")
		_minute(model.get("minute_next", {}), "Level %d" % int(model.get("minute_next", {}).get("level", 0)))
		_bag(model.get("bag", {}))
	var recipe: Dictionary = model.get("recipe", {}) if not second else {}
	if not recipe.is_empty():
		var r := _flow("Recipe", 7)
		for pair in recipe.get("in", []):
			var chip := GoodsChip.new()
			chip.setup(str(pair[0]), str(pair[1]))
			r.add_child(chip)
		if not recipe.get("in", []).is_empty():
			_label("→", 17, r, false).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for pair in recipe.get("out", []):
			var chip := GoodsChip.new()
			chip.setup(str(pair[0]), str(pair[1]))
			r.add_child(chip)
		if float(recipe.get("seconds", 0.0)) > 0.0:
			_label("every %.0f s" % float(recipe["seconds"]), 15, r, false)
	for line in model.get("more_lines" if second else "lines", []):
		if line is Dictionary:
			_line_button(str(line["text"]), str(line["id"]), Kit.QUIET if bool(line.get("calm", false)) else Kit.WARN)
		elif str(line) != "":
			_label(str(line), 16)
	_tiles(_shown(model.get("tiles", [])))
	for bar in _shown(model.get("bars", [])):
		var r := _row()
		r.name = "Bar"
		var name_label := _label(str(bar["label"]), 15, r, false)
		name_label.custom_minimum_size.x = 84
		name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var p := ProgressBar.new()
		p.show_percentage = false
		for part in ["background", "fill"]:
			var skin := StyleBoxFlat.new()
			skin.set_corner_radius_all(8)
			skin.bg_color = Kit.WELL if part == "background" else Kit.FINE_FILL
			p.add_theme_stylebox_override(part, skin)
		p.max_value = maxf(1.0, float(bar["max"]))
		p.value = float(bar["value"])
		p.custom_minimum_size = Vector2(80, 16)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_child(p)
		var t := _label(str(bar.get("text", "")), 15, r, false)
		t.size_flags_horizontal = Control.SIZE_SHRINK_END
	var state: Dictionary = model.get("state", {})
	if not state.is_empty() and second:
		var r := _row()
		r.name = "State"
		var name_label := _label(str(state.get("label", "")), 15, r, false)
		name_label.custom_minimum_size.x = 84
		name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var bar := StateBar.new()
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.set_shares(state.get("shares", {}))
		r.add_child(bar)
	for s in _shown(model.get("steppers", [])):
		var r := _row()
		r.name = "Stepper"
		var said := _label(str(s["label"]), 16, r, false)
		if s.has("good"):
			said.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			Kit.picture(r, Kit.good_texture(str(s["good"])), 22)
			_label(Kit.words(str(s["good"])), 16, r, false)
		var st := Stepper.new()
		st.set_value(str(s["text"]), bool(s.get("can_minus", true)), bool(s.get("can_plus", true)))
		var id := str(s["id"])
		st.stepped.connect(func(d: int): action.emit(id + ("_up" if d > 0 else "_down")))
		r.add_child(st)
		if s.has("picks"):
			_picks(s["picks"])
	if not second and not model.get("ranks", []).is_empty():
		_picks(model["ranks"], "users", "Come")
	# What is in storage, the same on every store.
	if not second and not model.get("stock", []).is_empty():
		var r := _flow("Stock", 10)
		for c in model["stock"]:
			Kit.good_amount(r, str(c["good"]), str(c["text"]), Kit.TEXT, 16, 24)
	# The price stands right over the Upgrade button.
	var chips: Array = model.get("chips", []) if second == bool(model.get("chips_more", false)) else []
	if not chips.is_empty():
		var r := _flow("Chips", 10)
		if str(model.get("chips_label", "")) != "":
			var cl := _label(str(model["chips_label"]), 15, r, false)
			cl.custom_minimum_size.x = 84
			cl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for c in chips:
			var chip := GoodsChip.new()
			chip.setup(str(c["good"]), str(c["text"]))
			if bool(c.get("short", false)):
				chip.value.add_theme_color_override("font_color", Kit.WARN)
			r.add_child(chip)
	var refund: Array = model.get("refund", [])
	if not refund.is_empty() and (second or not _has_more()):
		var r := _flow("Refund", 10)
		Kit.picture(r, Kit.texture("undo-2"), 20, Kit.GOOD)
		for c in refund:
			Kit.good_amount(r, str(c["good"]), "+" + str(c["text"]), Kit.GOOD)
	var buttons: Array = _shown(model.get("buttons", []))
	if _has_more():
		buttons = buttons + [{"id": "", "caption": "◂ Back" if second else "More ▸"}]
	if not buttons.is_empty():
		var r := HFlowContainer.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add_theme_constant_override("h_separation", 6)
		r.add_theme_constant_override("v_separation", 6)
		add_child(r)
		for item in buttons:
			var b := Button.new()
			b.text = str(item["caption"])
			b.disabled = bool(item.get("disabled", false))
			b.custom_minimum_size = Vector2(98, 48)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 16)
			b.set_meta("primary", bool(item.get("primary", false)))
			if bool(item.get("primary", false)):
				Kit.primary(b)
			var id := str(item["id"])
			if id == "":
				b.name = "More"
				b.pressed.connect(_toggle_more)
			else:
				b.pressed.connect(func(): _press(id))
			r.add_child(b)
