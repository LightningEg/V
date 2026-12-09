extends CanvasLayer
const Roles = preload("res://scripts/core/roles.gd")
## Phase D "Guards" tab: guard groups (as many as you like). Each group shows its Guards and one
## order: Guard town, Follow me, Patrol a region (tap again for the next explored region) or
## Escort a Hauler (tap again for the next Hauler). Every Guard can be moved between groups.
## Changes go through sim commands jobs/group, group_add, group_remove, group_order.
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Valley=preload("res://scripts/core/valley.gd")
signal command(cmd: Dictionary)
var panel: PanelContainer
var help_label: Label
var groups_box: VBoxContainer
var guards_box: VBoxContainer
var message: Label
var count_label: Label
var number_label: Label
var less_button: Button
var more_button: Button
var guards_title: Label
## Order key, name, picture (assets/ui/icons/orders).
const ORDERS := [["guard","Guard town"],["follow","Follow me"],["patrol","Patrol a region (tap again: next region)"],["escort","Escort a Hauler (tap again: next Hauler)"]]
var _key := ""
var _world

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#172820")
	skin.border_color=Color("#798b73")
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
	# Simple Guards tab (owner, 2026-12-09): a guard count with − / + at the top (it picks a person
	# and a free post), each group as one line of names and a row of order pictures, no help text.
	var top:=HBoxContainer.new()
	top.add_theme_constant_override("separation",8)
	col.add_child(top)
	var shield:=_icon(top,"res://assets/ui/icons/tabs/guards.svg",32)
	shield.tooltip_text="Guards"
	count_label=_label(top,"",17)
	count_label.custom_minimum_size.x=80
	less_button=_button(top,"−",_guard_minus)
	less_button.custom_minimum_size=Vector2(52,48)
	less_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	less_button.tooltip_text="One Guard back to Unassigned"
	number_label=_label(top,"0",22)
	number_label.custom_minimum_size.x=34
	number_label.size_flags_horizontal=Control.SIZE_SHRINK_END
	number_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	more_button=_button(top,"+",_guard_plus)
	more_button.custom_minimum_size=Vector2(52,48)
	more_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	more_button.tooltip_text="Make one more Guard (needs a free guard post)"
	help_label=_label(col,"",15)
	help_label.add_theme_color_override("font_color",Color("#e1c18a"))
	message=_label(col,"",15)
	message.add_theme_color_override("font_color",Color("#e8c681"))
	groups_box=VBoxContainer.new()
	groups_box.add_theme_constant_override("separation",6)
	col.add_child(groups_box)
	_button(col,"+ New group",func():command.emit({"cmd":"jobs","action":"group_add"}))
	guards_title=_label(col,"Tap a Guard to move them to the next group",15)
	guards_box=VBoxContainer.new()
	guards_box.add_theme_constant_override("separation",4)
	col.add_child(guards_box)
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _label(parent: Control,value: String,size: int) -> Label:
	var label:=Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=200
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _button(parent: Control,value: String,action: Callable) -> Button:
	var b:=Button.new()
	b.text=value
	b.custom_minimum_size=Vector2(0,46)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",16)
	b.clip_text=true
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _icon(parent: Control,path: String,size: int) -> TextureRect:
	var icon:=TextureRect.new()
	if ResourceLoader.exists(path):
		icon.texture=load(path)
	icon.custom_minimum_size=Vector2(size,size)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	parent.add_child(icon)
	return icon

func _picture_button(parent: Control,path: String,caption: String,action: Callable) -> Button:
	var b:=Button.new()
	if ResourceLoader.exists(path):
		b.icon=load(path)
	else:
		b.text=caption
	b.tooltip_text=caption
	b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width",30)
	b.custom_minimum_size=Vector2(48,48)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## Guard posts nobody holds yet (HQ watch first).
static func free_posts(world) -> Array:
	var out: Array=[]
	for key in world.settlement.post_keys():
		if not world.faction.guard_posts.values().has(key):
			out.append(key)
	return out

## (+): the person to make a Guard: Unassigned first, then someone from the largest other job.
static func guard_candidate(world) -> int:
	var tally:={}
	for w in world.sim.workers:
		if w.health_status=="healthy" and w.requested_role!="guard":
			var g: String=Roles.job_of(w.requested_role)
			tally[g]=int(tally.get(g,0))+1
	var best:=-1
	var best_rank:=-1
	for w in world.sim.workers:
		if w.health_status!="healthy" or w.requested_role=="guard":
			continue
		var g: String=Roles.job_of(w.requested_role)
		var rank:=3000 if g=="unassigned" else 1000+int(tally[g])
		if rank>best_rank:
			best_rank=rank
			best=w.recruit_id
	return best

func _guard_plus() -> void:
	var posts:=free_posts(_world)
	var id:=guard_candidate(_world)
	if posts.is_empty():
		message.text="Every guard post is taken: build a guard post for another Guard."
		return
	if id<0:
		message.text="No one free to become a Guard."
		return
	command.emit({"cmd":"faction","action":"guard","id":id,"value":posts[0]})

func _guard_minus() -> void:
	var last:=-1
	for w in _world.sim.workers:
		if w.requested_role=="guard":
			last=w.recruit_id
	if last<0:
		message.text="No Guards yet."
		return
	command.emit({"cmd":"faction","action":"assign","id":last,"value":"unassigned"})

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

func _who(sim,id: int) -> String:
	var w=sim.workers[id]
	return w.person_name if w.person_name!="" else "Person %d" % (id+1)

## Explored valley/town sections in a stable order (patrol targets).
static func patrol_targets(sim) -> Array:
	var out: Array=[]
	for s in Valley.all_sections():
		if sim.settlement.is_revealed(s):
			out.append(s)
	return out

static func hauler_targets(sim) -> Array:
	var out: Array=[]
	for w in sim.workers:
		if Roles.hauls(w.requested_role) and w.health_status=="healthy":
			out.append(w.recruit_id)
	return out

## The next patrol region after the group's current one.
func next_patrol(g: int) -> String:
	var sim=_world.sim
	var list:=patrol_targets(sim)
	if list.is_empty():
		return ""
	var o: Dictionary=sim.groups.orders[g]
	var i:=-1
	if str(o["order"])=="patrol":
		i=list.find(sim.groups.parse_section(str(o["target"])))
	return sim.groups.section_key(list[(i+1)%list.size()])

func next_escort(g: int) -> String:
	var sim=_world.sim
	var list:=hauler_targets(sim)
	if list.is_empty():
		return ""
	var o: Dictionary=sim.groups.orders[g]
	var i:=-1
	if str(o["order"])=="escort":
		i=list.find(int(o["target"]))
	return str(list[(i+1)%list.size()])

func _order(g: int,order: String) -> void:
	var target:=""
	if order=="patrol":
		target=next_patrol(g)
	elif order=="escort":
		target=next_escort(g)
	command.emit({"cmd":"jobs","action":"group_order","group":g,"order":order,"target":target})

func _next_group(id: int) -> void:
	var sim=_world.sim
	var list: Array=[0]+sim.groups.groups()
	var now: int=int(sim.groups.members.get(id,0))
	command.emit({"cmd":"jobs","action":"group","id":id,"group":list[(list.find(now)+1)%list.size()]})

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	_world=world
	if not show_panel:
		return
	var sim=world.sim
	var guards: Array=[]
	for w in sim.workers:
		if w.requested_role=="guard":
			guards.append(w.recruit_id)
	var free:=free_posts(world)
	count_label.text="Guards"
	number_label.text=str(guards.size())
	less_button.disabled=guards.is_empty()
	more_button.disabled=free.is_empty()
	help_label.text="" if not free.is_empty() else "Build a guard post for more Guards."
	help_label.visible=help_label.text!=""
	message.visible=message.text!=""
	var rows: Array=[]
	for g in sim.groups.groups():
		rows.append([g,sim.groups.order_of(g),sim.groups.describe(g),sim.groups.group_size(g)])
	var key:=str(rows)+str(guards)+str(sim.groups.members)
	if key==_key:
		return
	_key=key
	for box in [groups_box,guards_box]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for row in rows:
		var g: int=row[0]
		var names: Array=[]
		for id in sim.groups.members:
			if int(sim.groups.members[id])==g:
				names.append(_who(sim,id))
		_label(groups_box,"Group %d · %s · %s" % [g,str(row[2]),", ".join(names) if not names.is_empty() else "empty"],15)
		var line:=HBoxContainer.new()
		line.add_theme_constant_override("separation",4)
		groups_box.add_child(line)
		var order: String=row[1]
		for item in ORDERS:
			var b:=_picture_button(line,"res://assets/ui/icons/orders/%s.svg" % item[0],item[1],_order.bind(g,item[0]))
			b.toggle_mode=true
			b.set_pressed_no_signal(order==item[0])
		var drop:=_picture_button(line,"res://assets/ui/icons/tabs/close.svg","Remove group %d" % g,func():command.emit({"cmd":"jobs","action":"group_remove","group":g}))
		drop.size_flags_horizontal=Control.SIZE_SHRINK_END
	guards_title.visible=not guards.is_empty() and not rows.is_empty()
	guards_box.visible=guards_title.visible
	for id in guards:
		var g: int=int(sim.groups.members.get(id,0))
		_button(guards_box,"%s · %s" % [_who(sim,id),"Group %d" % g if g>0 else "no group"],_next_group.bind(id))
