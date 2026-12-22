extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Teaching=preload("res://scripts/ui/ui_teaching.gd")
signal command(action: String,target: String)
var panel: PanelContainer
var title: Label
var subtitle: Label
var progress: Label
var context: Label
var next_action: Label
var recommended:=""
var start_button: Button
var first_launch:=false
func _ready() -> void:
	layer=8
	var shade:=ColorRect.new()
	shade.color=Color(0.035,0.065,0.052,0.86)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.name="Backdrop"
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#172921")
	skin.border_color=Color("#9aaa8f")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(15)
	skin.content_margin_left=16
	skin.content_margin_right=16
	skin.content_margin_top=12
	skin.content_margin_bottom=12
	panel.add_theme_stylebox_override("panel",skin)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",8)
	scroll.add_child(col)
	_label(col,"PROJECT OUTPOST",15,Color("#dac18d"))
	title=_label(col,"BUILD. DELEGATE. EXPAND.",26,Color("#f1e4c8"))
	subtitle=_label(col,"A small settlement. A large set of choices. No mandatory danger.",16)
	start_button=_button(col,"Enter outpost",func():command.emit("close",""))
	next_action=_label(col,"",18,Color("#e9ce98"))
	# Stage 2 (one map): the valley map is the Map button's overview; the guide has no second map.
	context=_label(col,"",15,Color("#b7c9ac"))
	col.add_child(HSeparator.new())
	_label(col,"OPTIONAL PROJECTS",19,Color("#dec18a"))
	progress=_label(col,"",16)
	col.add_child(HSeparator.new())
	_label(col,"HOW TO PLAY",19,Color("#dec18a"))
	_label(col,"Steer through clusters to gather from every nearby node each swing. Deposit at HQ or any store. A Drop point is a small landing near your work: leave goods there and its cart takes them to your Warehouse, which can stand far away. Tap your bag or open Hero in the menu to train with surplus resources at HQ.",16)
	_label(col,"Build shows for every building what goes in, what comes out, how fast and what it costs; More tells you where the inputs come from. The yellow line at the top names what is stuck; tap it for the list (Facts → Needs). Tap a good at the top to see where it comes from and what it is for.",16)
	_label(col,"Menu → Inventory shows what you can use and what is protected. Tap a workplace: Refill up to makes workers replace goods as you spend them; Keep is the amount at which it rests.",16)
	_label(col,"People → Hire costs 4 surplus food and needs a free bed in a supplied home. Use Balance for me once, or Auto jobs to keep staffing the town.",16)
	_label(col,"Walk to a village stall to trade from your pack. For automatic deliveries, build a Trading post, visit a stall, assign a Trader and create a route in Trade.",16)
	_label(col,"People → Guards → + forms your squad. Choose Follow me. For a rifle, build a Workshop and unlock Ranged at HQ. Equip the rifle and operate an Ammo bench with scrap.",16)
	_label(col,"Nests are optional. Nothing attacks while you wait or explore. Walk to a nest and lead a clearing with your Guards when you are ready; the card tells you the result before you start, and Retreat ends a fight at any time. Nobody dies: the hurt rest a night in bed. Protected stock and a minimum healthy population remain.",16,Color("#dfc18e"))
	_label(col,"Progress is saved locally. Resume after loading. No offline losses or income.",15)
	_button(col,"Close guide",func():command.emit("close",""))
	get_viewport().size_changed.connect(_safe)
	_safe()
	hide()
func _label(parent: Control,value: String,sz: int,color: Color=Color("#e4e8d9")) -> Label:
	var l:=Label.new()
	l.text=value
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l
func _button(parent: Control,value: String,cb: Callable) -> Button:
	var b:=Button.new()
	b.text=value
	b.clip_text=true
	b.custom_minimum_size.y=48
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
func open(world,intro: bool=false) -> void:
	first_launch=intro
	title.text="Build. Delegate. Expand." if intro else "Field guide and map"
	subtitle.text="Build a self-sustaining outpost, at your own pace." if intro else "Plan your next move. The world is paused while this guide is open."
	start_button.text="Enter outpost" if intro else "Back to outpost"
	refresh(world)
	show()
func refresh(world) -> void:
	var stock: Dictionary=world.inventory.deposited_snapshot()
	var goals: Dictionary=world.config["objectives"]["first_deposit"]
	var deposited: bool=int(stock["wood"])>=int(goals["wood"]) and int(stock["scrap"])>=int(goals["scrap"])
	var build: bool=world.settlement.has_store()
	# Stage 2: the checklist is the teaching steps (ui_teaching.STEPS), ticked as the teaching ticks them.
	var teach=world.get("ui_teaching")
	var lines: PackedStringArray=[]
	for step in Teaching.STEPS:
		var ticked: bool=teach!=null and teach.done.has(step["id"])
		lines.append(("✓  " if ticked else "○  ")+str(step["text"]))
	progress.text="\n".join(lines)
	recommended=""
	if not deposited:
		var bag: Dictionary=world.inventory.cargo_snapshot()
		var wood_need:=maxi(0,int(goals["wood"])-int(stock["wood"])-int(bag["wood"]))
		var scrap_need:=maxi(0,int(goals["scrap"])-int(stock["scrap"])-int(bag["scrap"]))
		if world.inventory.free_storage()==0:
			recommended="" if world.in_safe_zone() else "hq"
			next_action.text="TIP · Trade surplus or open Menu → Inventory"
		elif world.inventory.cargo_total()>=world.inventory.cargo_capacity or (wood_need==0 and scrap_need==0):
			recommended="" if world.in_safe_zone() else "hq"
			next_action.text="NEXT · Walk to the HQ pad and tap Deposit"
		elif wood_need>0:
			recommended="wood"
			next_action.text="NEXT · Gather %d more wood" % wood_need
		else:
			recommended="scrap"
			next_action.text="NEXT · Gather %d more scrap" % scrap_need
	elif not world.faction.first_assigned:
		next_action.text="TIP · People → Balance for me"
		recommended="" if world.in_safe_zone() else "hq"
	elif not build:
		next_action.text="TIP · A Depot or Warehouse shortens deliveries"
		recommended="" if world.in_safe_zone() else "hq"
	elif world.settlement.owned.size()==1:
		next_action.text="NEXT · Map → tap land next to yours and claim it"
		recommended="" if world.in_safe_zone() else "hq"
	else:
		next_action.text="NEXT · Specialize, automate or explore at your own pace"
	context.text="Tap Map at the bottom to see the valley: your land, what you can claim, villages and nests. Walk with the thumbstick; nothing walks you there."
func _safe() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=m.y
	panel.offset_bottom=-m.w
