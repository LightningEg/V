extends CanvasLayer
## Phase 0 (clarity) "Chains" tab: every good with its stock and live made/used per minute, and,
## for the good you tap, who makes it from what, what it is used for, the whole chain from raw
## goods, and the stations making it right now with their one-line reason. Read only: tapping a
## station row looks at it (camera jump), nothing else changes the game.
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const ProductionMap=preload("res://scripts/core/production_map.gd")
signal focus(point: Vector3)
var panel: PanelContainer
var goods_box: GridContainer
var detail_label: Label
var stations_box: VBoxContainer
var selected := "planks"
var _good_buttons: Dictionary = {}
var _stations_key := ""

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#fbf1dc")
	skin.border_color=Color("#d9c391")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(10)
	skin.content_margin_left=12
	skin.content_margin_right=12
	skin.content_margin_top=10
	skin.content_margin_bottom=10
	panel.add_theme_stylebox_override("panel",skin)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",6)
	scroll.add_child(col)
	_label(col,"Production chains",21)
	_label(col,"Tap a good: who makes it, from what, and what it is for. Rates are per minute of play.",14)
	goods_box=GridContainer.new()
	goods_box.columns=2
	goods_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_child(goods_box)
	col.add_child(HSeparator.new())
	detail_label=_label(col,"",16)
	_label(col,"MAKING IT NOW · tap to look",17)
	stations_box=VBoxContainer.new()
	stations_box.add_theme_constant_override("separation",4)
	col.add_child(stations_box)
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _label(parent: Control,value: String,size: int) -> Label:
	var label:=Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=260
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

## "+1.5 / −0.5" or "measuring…" while fewer than one sample interval has passed.
static func rate_text(rate: Dictionary, ready: bool) -> String:
	if not ready:
		return "measuring…"
	return "+%.1f / −%.1f" % [float(rate.get("made",0.0)),float(rate.get("used",0.0))]

## The detail text for one good (pure: content and numbers in, text out; tests read it).
static func detail_text(content: Dictionary, good: String, stock: int, rate: Dictionary, ready: bool, sim = null) -> String:
	var lines: Array=[]
	lines.append("%s · in storage %d · per min %s" % [ProductionMap.good_name(content,good).capitalize(),stock,rate_text(rate,ready)])
	var made: Array=[]
	for m in ProductionMap.makers(content,good,sim):
		if m["type"]=="gather":
			made.append("• Gathered from %s (Gatherer job, or the hero)" % m["from"])
		else:
			var tier:String=str(m["min_tier"])
			made.append("• %s%s" % [ProductionMap.recipe_text(content,m)," · needs %s operator" % tier.capitalize() if tier!="survivors" else ""])
	lines.append("MADE BY\n"+("\n".join(made) if not made.is_empty() else "• Not made here (found or traded)"))
	var used: Array=[]
	for u in ProductionMap.users(content,good,sim):
		used.append("• "+str(u["label"]))
	lines.append("USED FOR\n"+("\n".join(used) if not used.is_empty() else "• Nothing yet (sell it at a village stall)"))
	var steps: Array=ProductionMap.chain_steps(content,good,sim)
	if steps.size()>1:
		var numbered: Array=[]
		for i in range(steps.size()):
			numbered.append("%d. %s" % [i+1,steps[i]])
		lines.append("FULL CHAIN (raw goods first)\n"+"\n".join(numbered))
	return "\n\n".join(lines)

func select(good: String) -> void:
	selected=good
	_stations_key=""

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		return
	var sim=world.sim
	var content: Dictionary=sim.config["content"]
	var goods: Array=ProductionMap.goods(content)
	var order:=ProductionMap.by_chain()
	goods.sort_custom(func(a,b): return order.find(a["id"])<order.find(b["id"]))
	var stock: Dictionary=sim.inventory.stock_snapshot()
	var rates: Dictionary=sim.flow.rates(sim)
	var ready: bool=sim.flow.ready()
	if _good_buttons.size()!=goods.size():
		for child in goods_box.get_children():
			goods_box.remove_child(child)
			child.queue_free()
		_good_buttons.clear()
		for g in goods:
			var id:String=g["id"]
			var b:=Button.new()
			b.toggle_mode=true
			b.custom_minimum_size=Vector2(150,46)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size",14)
			b.pressed.connect(func():select(id))
			goods_box.add_child(b)
			_good_buttons[id]=b
	for g in goods:
		var id:String=g["id"]
		var b: Button=_good_buttons[id]
		b.text="%s %d\n%s" % [g["name"],int(stock.get(id,0)),rate_text(rates.get(id,{}),ready)]
		b.set_pressed_no_signal(id==selected)
		# Clean UI rule 1 (M2-13): a good with nothing stored and nothing made or used gets no row.
		var rate: Dictionary=rates.get(id,{})
		b.visible=id==selected or int(stock.get(id,0))>0 or float(rate.get("made",0.0))>0.0 or float(rate.get("used",0.0))>0.0
	detail_label.text=detail_text(content,selected,int(stock.get(selected,0)),rates.get(selected,{}),ready,sim)
	var making: Array=[]
	for sid in sim.station_ids():
		var st=sim.stations[sid]
		if st.recipe_out.has(selected) or st.recipe_in.has(selected):
			making.append(st)
	var key:="%s:%d" % [selected,making.size()]
	if key!=_stations_key:
		_stations_key=key
		for child in stations_box.get_children():
			stations_box.remove_child(child)
			child.queue_free()
		for st in making:
			var b:=Button.new()
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.y=60
			b.add_theme_font_size_override("font_size",14)
			var point: Vector3=st.point
			b.pressed.connect(func():focus.emit(point))
			stations_box.add_child(b)
		if making.is_empty():
			var none:=Label.new()
			none.text="No station uses or makes this yet."
			none.add_theme_font_size_override("font_size",14)
			stations_box.add_child(none)
	var i:=0
	for st in making:
		if i>=stations_box.get_child_count():
			break
		var row=stations_box.get_child(i)
		if row is Button:
			var role:="makes" if st.recipe_out.has(selected) else "uses"
			row.text="%s (%s it)\n%s" % [ProductionMap.building_name(content,str(st.kind)),role,ProductionMap.station_reason(sim,st)]
		i+=1
