extends VBoxContainer
## U7 card: renders one data model (built by scripts/ui/card_data.gd from sim snapshots) with the
## U1 stepper, U2 state bar and U3 goods chip. A view only: every press emits `action(id)`; the world
## turns it into one sim command. The model:
## {title, badge, lines:[str], recipe:{in,out,seconds}, bars:[{label,value,max,text}], state:{label,shares},
##  steppers:[{id,label,text,can_minus,can_plus}], chips:[{good,text}], chips_note (a line above them), buttons:[{id,caption,primary,disabled}]}
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const StateBar = preload("res://scripts/ui/components/state_bar.gd")
const GoodsChip = preload("res://scripts/ui/components/goods_chip.gd")
signal action(id: String)
var model: Dictionary = {}
var _key := ""

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 5)

## Rebuilds only when the model changed, so a refresh never eats a tap.
func show_model(data: Dictionary) -> void:
	var key := var_to_str(data)
	if key == _key:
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

func _build() -> void:
	var head := _row()
	var title := _label(str(model.get("title", "")), 19, head)
	title.name = "Title"
	title.add_theme_color_override("font_color", Color("#ffe4a8"))
	if str(model.get("badge", "")) != "":
		var badge := Label.new()
		badge.name = "Badge"
		badge.text = str(model["badge"])
		badge.add_theme_font_size_override("font_size", 16)
		badge.add_theme_color_override("font_color", Color("#16241c"))
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("#e0c872")
		skin.set_corner_radius_all(8)
		skin.content_margin_left = 8
		skin.content_margin_right = 8
		badge.add_theme_stylebox_override("normal", skin)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(badge)
	var recipe: Dictionary = model.get("recipe", {})
	if not recipe.is_empty():
		var r := _row()
		r.name = "Recipe"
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
			_label("%.0f s" % float(recipe["seconds"]), 15, r, false)
	for line in model.get("lines", []):
		_label(str(line), 16)
	for bar in model.get("bars", []):
		var r := _row()
		r.name = "Bar"
		var name_label := _label(str(bar["label"]), 15, r, false)
		name_label.custom_minimum_size.x = 84
		name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var p := ProgressBar.new()
		p.show_percentage = false
		for part in ["background", "fill"]:
			var skin := StyleBoxFlat.new()
			skin.set_corner_radius_all(5)
			skin.bg_color = Color("#394d43") if part == "background" else Color("#80c9a3")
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
	if not state.is_empty():
		var r := _row()
		r.name = "State"
		var name_label := _label(str(state.get("label", "")), 15, r, false)
		name_label.custom_minimum_size.x = 84
		name_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var bar := StateBar.new()
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.set_shares(state.get("shares", {}))
		r.add_child(bar)
	var chips: Array = model.get("chips", [])
	if not chips.is_empty():
		if str(model.get("chips_note", "")) != "":
			_label(str(model["chips_note"]), 15).add_theme_color_override("font_color", Color("#bcd3e2"))
		var r := _row()
		r.name = "Chips"
		if str(model.get("chips_label", "")) != "":
			var cl := _label(str(model["chips_label"]), 15, r, false)
			cl.custom_minimum_size.x = 84
			cl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for c in chips:
			var chip := GoodsChip.new()
			chip.setup(str(c["good"]), str(c["text"]))
			r.add_child(chip)
	for s in model.get("steppers", []):
		var r := _row()
		r.name = "Stepper"
		_label(str(s["label"]), 16, r, false)
		var st := Stepper.new()
		st.set_value(str(s["text"]), bool(s.get("can_minus", true)), bool(s.get("can_plus", true)))
		var id := str(s["id"])
		st.stepped.connect(func(d: int): action.emit(id + ("_up" if d > 0 else "_down")))
		r.add_child(st)
	var buttons: Array = model.get("buttons", [])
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
			b.custom_minimum_size = Vector2(120, 48)
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 16)
			b.set_meta("primary", bool(item.get("primary", false)))
			if bool(item.get("primary", false)):
				var skin := StyleBoxFlat.new()
				skin.bg_color = Color("#d6b04a")
				skin.set_corner_radius_all(8)
				skin.content_margin_left = 10
				skin.content_margin_right = 10
				b.add_theme_stylebox_override("normal", skin)
				b.add_theme_color_override("font_color", Color("#16241c"))
				b.add_theme_color_override("font_hover_color", Color("#16241c"))
				b.add_theme_color_override("font_pressed_color", Color("#16241c"))
			var id := str(item["id"])
			b.pressed.connect(func(): action.emit(id))
			r.add_child(b)
