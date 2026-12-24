extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Kit=preload("res://scripts/ui/kit.gd")
const TouchSizes=preload("res://scripts/ui/touch_sizes.gd")
const Teaching=preload("res://scripts/ui/ui_teaching.gd")
const LookUp=preload("res://scripts/ui/look_up.gd")
signal command(action: String,target: String)
## The pages about every building and good, over the topics; `trail` is the way back.
var look: LookUp
var trail: Array=[]
var back_button: Button
var picture: TextureRect
var home_scroll: ScrollContainer
var look_scroll: ScrollContainer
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
## One topic open at a time: a page of pictures to pick from, not a wall of words (owner, 2026-12-24).
var topics: Dictionary = {} # caption -> {button, body}
## [caption, picture, [[picture, line]...]]
const TOPICS := [
	["Getting goods","wood",[["axe","Walk up to trees, scrap or bushes: you gather by yourself. You start slow; tools and Skills make you faster."],["package","Store goods at HQ, a Warehouse or a Drop point. A Drop point's cart takes the goods on."]]],
	["Making things","cog",[["build","Build shows what goes in, what comes out and the price."],["maker","Buildings that bring in wood, scrap, food, water, stone or flax run on their own. Most others need a Maker, or you, until level 2."],["hauler","What they make goes into storage by itself. Haulers bring what they need."]]],
	["People","people",[["users","People, then Hire: it takes food and a free bed. The button says what is missing."],["target","Balance for me gives everybody a job once. Auto jobs keeps doing it."]]],
	["Your gear","backpack",[["sword","The row above the bottom bar is what you have: weapon, armour, shoes, backpack, storage. Tap one to use or open it."],["wrench","Goods repair what is worn."]]],
	["Trade","trade",[["flag","Build a Trading post: it finds a village. Then open Trade and pick what to sell and what to buy."],["footprints","Your people do the walking. At a village you can also trade from your bag."],["handshake","Villages ask for a big order. Accept it and your people bring it: you get coins and friendship. Orders never run out."]]],
	["Skills","skills",[["star","Skills are bought with goods; coins can pay for half. Higher levels need goods from longer chains, and some open new things to make."]]],
	["Land and map","map",[["map","Tap the small map to see the valley: your land, what you can claim, villages and nests."],["flag","Tap a land next to yours to claim it. A tap beside a card, or its red button, puts the card away."]]],
	["Attacks","swords",[["shield","Now and then one to five drop by. One Guard or one tower is enough."],["skull","The more land you own, the more of them come. New land draws them most. The big wave comes unannounced; every second one has a boss."],["coins","No wish to fight? Tap the skull: pay them off, hire fighters or buy ammo."],["handshake","A Friendly village sends a fighter to every wave, a Trusted one two."],["brick-wall","Walls hold them, gates let only your people through, towers shoot. Claim land and that side moves out with it."],["sword","You swing by yourself when something is in reach: step in, hit, step back."],["heart","Outside your land people and guards can die. Inside it everybody heals. If you fall, you wake up at HQ."]]],
]
func _ready() -> void:
	layer=8
	var shade:=ColorRect.new()
	shade.color=Color(0.05,0.12,0.11,0.8)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.name="Backdrop"
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel",Kit.plate(14,Kit.LIP,Kit.PAPER,24))
	var all:=Kit.column(panel,10)
	var head:=Kit.row(all,10)
	back_button=Kit.button(head,"◂",back,false,null,52)
	back_button.name="Back"
	back_button.add_theme_font_size_override("font_size",24)
	picture=Kit.picture(head,Kit.texture("circle-help"),44)
	title=Kit.title(head,"Help",26,Kit.TITLE,true)
	Kit.close_button(head,func():command.emit("close",""))
	subtitle=Kit.label(all,"",16,Kit.QUIET,true)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	all.add_child(scroll)
	home_scroll=scroll
	look_scroll=ScrollContainer.new()
	look_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	look_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	all.add_child(look_scroll)
	look=LookUp.new()
	look.name="LookUp"
	look.turned.connect(turn_to)
	look.build.connect(func(kind: String):command.emit("build",kind))
	look_scroll.add_child(look)
	var col:=Kit.column(scroll,8)
	Kit.title(col,"What does it do? How do I make it?",19,Kit.TITLE,true)
	var doors:=Kit.row(col,8)
	for door in [["buildings","house"],["goods","bricks"]]:
		var page:=str(door[0])
		var b:=Kit.button(doors,LookUp.LISTS[page],func():turn_to(page,""),true,Kit.texture(door[1]))
		Kit.set_icon(b,b.icon,36)
		b.name="Door_"+page
		b.custom_minimum_size.y=66
		b.add_theme_font_size_override("font_size",18)
	next_action=Kit.label(col,"",18,Kit.WARN,true)
	# Stage 2 (one map): the valley map opens from the mini map; the guide has no second map.
	context=Kit.label(col,"",16,Kit.QUIET,true)
	# The checklist and the next step belong to the guided start; free play has none.
	guided=Kit.card(col,6)
	Kit.title(guided,"First steps",20)
	progress=Kit.label(guided,"",16,Kit.TEXT,true)
	for topic in TOPICS:
		_topic(col,topic)
	enemies=Kit.column(topics["Attacks"]["body"],8)
	enemies.name="Enemies"
	Kit.label(col,"The game is saved on this phone. Nothing happens while it is closed.",15,Kit.QUIET,true)
	start_button=Kit.button(all,"Back to the game",func():command.emit("close",""),true)
	start_button.custom_minimum_size.y=60
	start_button.add_theme_font_size_override("font_size",20)
	get_viewport().size_changed.connect(_safe)
	_safe()
	hide()
func _topic(parent: Control,topic: Array) -> void:
	var caption:=str(topic[0])
	var b:=Kit.button(parent,caption,func():_open(caption),false,Kit.texture(topic[1]))
	Kit.set_icon(b,b.icon,36)
	Kit.picks(b)
	b.name="Topic_"+caption.replace(" ","_")
	b.toggle_mode=true
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y=58
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_constant_override("h_separation",12)
	b.mouse_filter=Control.MOUSE_FILTER_PASS
	var body:=Kit.card(parent,10)
	for line in topic[2]:
		_picture_line(body,line[0],line[1])
	body.get_parent().hide()
	topics[caption]={"button":b,"body":body}
## The page of one building or good, or a list of them.
func turn_to(what: String,id: String) -> void:
	if trail.is_empty() or trail[-1]!=[what,id]:
		trail.append([what,id])
	_show_trail()
func back() -> void:
	trail.pop_back()
	_show_trail()
func _show_trail() -> void:
	var inside:=not trail.is_empty()
	back_button.visible=inside
	picture.visible=not inside
	home_scroll.visible=not inside
	look_scroll.visible=inside
	subtitle.visible=not inside
	if not inside:
		title.text="Help"
		return
	var page: Array=trail[-1]
	title.text=look.caption(page[0],page[1])
	look.show_page(page[0],page[1])
	TouchSizes.apply(look,look.world.text_scale())
	look_scroll.scroll_vertical=0
## A tap on the open one closes it.
func _open(caption: String) -> void:
	for id in topics:
		var on: bool=id==caption and not topics[id]["body"].get_parent().visible
		topics[id]["body"].get_parent().visible=on
		topics[id]["button"].set_pressed_no_signal(on)
## A picture and one line beside it.
func _picture_line(parent: Control,art: String,value: String) -> void:
	var row:=Kit.row(parent,10)
	Kit.picture(row,Kit.texture(art),34)
	Kit.label(row,value,16,Kit.TEXT,true)
func _fill_enemies(all: Dictionary) -> void:
	for kind in all:
		var row:=Kit.row(enemies,10)
		Kit.picture(row,Kit.enemy_texture(kind),46)
		var words:=Kit.column(row,0)
		Kit.label(words,str(all[kind]["name"])+(" · boss" if all[kind].get("boss",false) else ""),17,Kit.TITLE)
		Kit.label(words,str(all[kind].get("text","")),15,Kit.QUIET,true)
func open(world,intro: bool=false) -> void:
	first_launch=intro
	look.world=world
	look.content=world.config["content"]
	trail.clear()
	_show_trail()
	title.text="Build. Delegate. Expand." if intro else "Help"
	subtitle.text="Build a self-sustaining outpost, at your own pace." if intro else "The game is paused while you read."
	start_button.text="Enter outpost" if intro else "Back to the game"
	_open("") # all closed
	if enemies.get_child_count()==0:
		_fill_enemies(world.config["content"]["combat"]["enemies"])
	refresh(world)
	show()
func refresh(world) -> void:
	guided.get_parent().visible=not world.free_play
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
	context.text="Walk with the round stick. Tap a topic to read about it."
func _safe() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=m.y
	panel.offset_bottom=-m.w
