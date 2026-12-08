extends CanvasLayer
## Phase B trading sheet for a neighbor settlement. It exists only while the hero stands at the
## settlement's trading post (trading is a real trip): sell from the backpack for coins, buy
## goods into the backpack and blueprints with coins. Every button goes through the sim command.
const SafeArea=preload("res://scripts/ui/safe_area.gd")
signal trade(action: String, id: String, good: String, qty: int)
var panel: PanelContainer
var title: Label
var info: Label
var rows: VBoxContainer
var message: Label
var shown_id := ""
var _key := ""

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.anchor_left=0.0
	panel.anchor_right=1.0
	panel.anchor_top=0.0
	panel.anchor_bottom=0.0
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#172820")
	skin.border_color=Color("#d1b46a")
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(10)
	skin.content_margin_left=12
	skin.content_margin_right=12
	skin.content_margin_top=8
	skin.content_margin_bottom=8
	panel.add_theme_stylebox_override("panel",skin)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",5)
	panel.add_child(col)
	title=Label.new()
	title.add_theme_font_size_override("font_size",20)
	col.add_child(title)
	info=Label.new()
	info.add_theme_font_size_override("font_size",14)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(info)
	rows=VBoxContainer.new()
	rows.add_theme_constant_override("separation",4)
	col.add_child(rows)
	message=Label.new()
	message.add_theme_font_size_override("font_size",14)
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	message.modulate=Color("#e8d29a")
	col.add_child(message)
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x+8
	panel.offset_right=-m.z-8
	# Under the top bar, clear of the move stick and the Return/Manage buttons at the bottom.
	panel.offset_top=m.y+212
	panel.grow_vertical=Control.GROW_DIRECTION_END

func _row(text: String, buttons: Array) -> void:
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",4)
	var label:=Label.new()
	label.text=text
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size",14)
	line.add_child(label)
	for spec in buttons:
		var b:=Button.new()
		b.text=spec[0]
		b.custom_minimum_size=Vector2(70,40)
		b.add_theme_font_size_override("font_size",14)
		b.disabled=not bool(spec[2])
		var call: Array=spec[1]
		b.pressed.connect(func():trade.emit(call[0],call[1],call[2],call[3]))
		line.add_child(b)
	rows.add_child(line)

func refresh(world,show_panel: bool) -> void:
	var n=world.sim.neighbors
	var id: String=n.at_post() if show_panel else ""
	panel.visible=id!=""
	if id=="":
		shown_id=""
		return
	var d: Dictionary=n.def(id)
	var cargo: Dictionary=world.sim.inventory.cargo_snapshot()
	var key:="%s/%s/%d/%s/%s" % [id,str(n.places[id]["stock"]),n.coins,str(cargo),str(world.settlement.blueprints.keys())]
	if id!=shown_id:
		message.text=""
	shown_id=id
	title.text="%s · %s" % [d["name"],d["trait"]]
	info.text="Coins %d · Backpack %d/%d · sell what you carry, buys go in your backpack" % [n.coins,world.sim.inventory.cargo_total(),world.sim.inventory.cargo_capacity]
	if key==_key:
		return
	_key=key
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	for good in d["sells"]:
		var have: int=int(n.places[id]["stock"][good])
		_row("Buy %s · %d coins · they have %d" % [str(good).capitalize(),n.buy_price(id,good),have],[
			["Buy 1",["buy",id,good,1],n.buy_problem(id,good,1)==""],
			["Buy 5",["buy",id,good,5],n.buy_problem(id,good,5)==""]])
	for good in d["wants"]:
		var carry: int=int(cargo.get(good,0))
		_row("Sell %s · pays %d · you carry %d" % [str(good).capitalize(),n.sell_price(id,good),carry],[
			["Sell 1",["sell",id,good,1],n.sell_problem(id,good,1)==""],
			["Sell all",["sell",id,good,maxi(1,carry)],carry>0 and n.sell_problem(id,good,carry)==""]])
	for building in d["blueprints"]:
		var owned: bool=world.settlement.blueprints.has(building)
		_row("%s blueprint · %d coins%s" % [str(building).replace("_"," ").capitalize(),int(d["blueprints"][building])," · owned" if owned else ""],[
			["Buy",["blueprint",id,building,1],n.blueprint_problem(id,building)==""]])
