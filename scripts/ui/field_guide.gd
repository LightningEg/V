extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Map=preload("res://scripts/ui/field_map.gd")
signal command(action: String,target: String)
var panel: PanelContainer
var map: Map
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
	# The map is a picture: you walk the hero yourself (owner, 2026-12-17: no walk-to buttons).
	map=Map.new()
	col.add_child(map)
	context=_label(col,"",15,Color("#b7c9ac"))
	col.add_child(HSeparator.new())
	_label(col,"YOUR FIRST EXPEDITION",19,Color("#dec18a"))
	progress=_label(col,"",16)
	col.add_child(HSeparator.new())
	_label(col,"HOW TO PLAY",19,Color("#dec18a"))
	_label(col,"Move with the thumbstick (WASD on PC). Stop beside resource clusters to collect. On the green HQ pad or at a depot, tap Deposit (Q on PC) to store what you carry. Assign recruits in Faction, choose a building in Build, then claim adjacent land. Your backpack, stockroom are limited.",16)
	_label(col,"At HQ, use Auto to set trade and repair policies. Tap the speed button to observe at 2× or 4×. Advance to a goal stops and pauses on completion or blockage.",16)
	_label(col,"Orange zones and patrols are optional. Nothing attacks while you wait or explore peacefully. Accept a raid only when ready; retreat may cost materials or recruits. Protected stock and a minimum healthy population remain. Repair and recover before the next challenge.",16,Color("#dfc18e"))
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
	map.refresh(world,world.guide_destination)
	var stock: Dictionary=world.inventory.deposited_snapshot()
	var goals: Dictionary=world.config["objectives"]["first_deposit"]
	var deposited: bool=int(stock["wood"])>=int(goals["wood"]) and int(stock["scrap"])>=int(goals["scrap"])
	var build: bool=world.settlement.has_building("depot") or world.settlement.has_building("guard_post")
	var stages:Array=[
		[deposited,"Deliver %d/%d wood and %d/%d scrap" % [mini(int(stock["wood"]),int(goals["wood"])),goals["wood"],mini(int(stock["scrap"]),int(goals["scrap"])),goals["scrap"]]],
		[world.faction.first_assigned,"Assign a recruit to gather"],
		[build,"Build a depot or guard post"],
		[world.settlement.owned.size()>1,"Claim an adjacent region"],
		[world.autonomy.enabled,"Enable an economic policy (optional)"],
		[world.nest_cleared,"Clear the nest (optional)"]]
	var lines: PackedStringArray=[]
	for stage in stages:
		lines.append(("✓  " if stage[0] else "○  ")+str(stage[1]))
	progress.text="\n".join(lines)
	recommended=""
	if not deposited:
		var bag: Dictionary=world.inventory.cargo_snapshot()
		var wood_need:=maxi(0,int(goals["wood"])-int(stock["wood"])-int(bag["wood"]))
		var scrap_need:=maxi(0,int(goals["scrap"])-int(stock["scrap"])-int(bag["scrap"]))
		if world.inventory.free_storage()==0:
			recommended="" if world.in_safe_zone() else "hq"
			next_action.text="NEXT · Free HQ storage using Cache or trade"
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
		next_action.text="NEXT · Manage → People → assign a recruit"
		recommended="" if world.in_safe_zone() else "hq"
	elif not build:
		next_action.text="NEXT · Manage → Build → choose a depot or guard post"
		recommended="" if world.in_safe_zone() else "hq"
	elif world.settlement.owned.size()==1:
		next_action.text="NEXT · Build → choose an adjacent region and claim it"
		recommended="" if world.in_safe_zone() else "hq"
	elif world.risk.recovery_lock:
		next_action.text="NEXT · HQ → Risk → repair and recover"
		recommended="" if world.in_safe_zone() else "hq"
	else:
		next_action.text="NEXT · Specialize, automate or explore at your own pace"
	context.text="The map shows HQ, resources, the nest and you. Walk with the thumbstick; nothing walks you there."
func _safe() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=m.y
	panel.offset_bottom=-m.w
