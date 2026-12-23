extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Kit=preload("res://scripts/ui/kit.gd")
const Teaching=preload("res://scripts/ui/ui_teaching.gd")
signal command(action: String,target: String)
var panel: PanelContainer
var title: Label
var subtitle: Label
var progress: Label
var guided: VBoxContainer
var context: Label
var next_action: Label
var recommended:=""
var start_button: Button
var first_launch:=false
## Everyone who may come, with a face and one line each; filled at the first opening.
var enemies: VBoxContainer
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
	title=_label(col,"BUILD. DELEGATE. EXPAND.",26,Color("#f1e4c8"))
	subtitle=_label(col,"A small settlement. A large set of choices.",16)
	start_button=_button(col,"Enter outpost",func():command.emit("close",""))
	next_action=_label(col,"",18,Color("#e9ce98"))
	# Stage 2 (one map): the valley map opens from the mini map; the guide has no second map.
	context=_label(col,"",15,Color("#b7c9ac"))
	# The checklist and the next step belong to the guided start; free play has none.
	guided=Kit.column(col,8)
	guided.add_child(HSeparator.new())
	_label(guided,"FIRST STEPS",19,Color("#dec18a"))
	progress=_label(guided,"",16)
	col.add_child(HSeparator.new())
	_label(col,"HOW TO PLAY",19,Color("#dec18a"))
	_label(col,"Walk to trees, scrap or bushes: you gather by yourself. Store goods at HQ, a Warehouse or a Drop point; a Drop point's cart takes the goods on. You start slow; tools and Skills make you faster.",16)
	_label(col,"Build shows what goes in, what comes out and the price. A level 1 machine needs a Maker, or you. Level 2 runs by itself at half speed, level 3 at full speed. Tap a picture on its card to make something else. What it makes goes into storage by itself; Haulers bring what it needs.",16)
	_label(col,"The row above the bottom bar is what you have: weapons, armour, shoes, backpack, storage. Tap one to use or open it. On a workplace, Keep under More is the amount at which it rests.",16)
	_label(col,"People → Hire takes 4 food and a free bed; the button says what is missing. Balance for me gives everybody a job once, Auto jobs keeps doing it.",16)
	_label(col,"Build a Trading post: it finds a village. Then open Trade and tap what to sell and what to buy. Your people do the walking. At a village you can also trade from your bag.",16)
	_label(col,"Villages ask for a big order. Accept it and your people bring it. You get coins and friendship. Orders never run out.",16)
	_label(col,"Skills are bought with goods; coins pay for what is short. Deeper skills need goods from longer chains, and some open new things to make.",16)
	col.add_child(HSeparator.new())
	_label(col,"ATTACKS",19,Color("#dec18a"))
	_picture_line(col,"users","Now and then one to five drop by. One Guard or one tower is enough.")
	_picture_line(col,"skull","The more land you own, the more of them come. New land draws them most. The big wave comes unannounced: look at the Map. Every second one has a boss.")
	_picture_line(col,"coins","No wish to fight? Tap the skull: pay them off, hire fighters or buy ammo.")
	_picture_line(col,"handshake","A Friendly village sends a fighter to every wave, a Trusted one two.")
	_picture_line(col,"brick-wall","Walls hold them, gates let only your people through, towers shoot. Claim land and that side moves out with it.")
	_picture_line(col,"sword","You swing by yourself when something is in reach: step in, hit, step back. Tap another weapon above the bottom bar to change. Goods repair what is worn.")
	_picture_line(col,"heart","Outside your land people and guards can die. Inside it everybody heals. If you fall, you wake up at HQ.")
	enemies=Kit.column(col,8)
	enemies.name="Enemies"
	_label(col,"The game is saved on this phone. Nothing happens while it is closed.",15)
	_button(col,"Close",func():command.emit("close",""))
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
## A picture and one line beside it.
func _picture_line(parent: Control,art: String,value: String) -> void:
	var row:=Kit.row(parent,10)
	Kit.picture(row,Kit.texture(art),24,Color("#dfc18e"))
	Kit.label(row,value,16,Color("#e4e8d9"),true)
func _fill_enemies(all: Dictionary) -> void:
	for kind in all:
		var row:=Kit.row(enemies,10)
		Kit.picture(row,Kit.enemy_texture(kind),40)
		var words:=Kit.column(row,0)
		Kit.label(words,str(all[kind]["name"])+(" · boss" if all[kind].get("boss",false) else ""),17,Color("#f1e4c8"))
		Kit.label(words,str(all[kind].get("text","")),15,Color("#b7c9ac"),true)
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
	title.text="Build. Delegate. Expand." if intro else "Help"
	subtitle.text="Build a self-sustaining outpost, at your own pace." if intro else "The game is paused while you read."
	start_button.text="Enter outpost" if intro else "Back to the game"
	if enemies.get_child_count()==0:
		_fill_enemies(world.config["content"]["combat"]["enemies"])
	refresh(world)
	show()
func refresh(world) -> void:
	guided.visible=not world.free_play
	next_action.visible=not world.free_play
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
			next_action.text="TIP · Trade surplus or build a Warehouse"
		elif world.inventory.cargo_total()>=world.inventory.cargo_capacity or (wood_need==0 and scrap_need==0):
			recommended="" if world.in_safe_zone() else "hq"
			next_action.text="NEXT · Walk to the HQ pad and tap Store"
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
	context.text="Tap the small map to see the valley: your land, what you can claim, villages and nests. Walk with the thumbstick; nothing walks you there."
func _safe() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=m.y
	panel.offset_bottom=-m.w
