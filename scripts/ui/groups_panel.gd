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
	_label(col,"GUARD GROUPS",21)
	help_label=_label(col,"",14)
	message=_label(col,"",15)
	message.add_theme_color_override("font_color",Color("#e8c681"))
	groups_box=VBoxContainer.new()
	groups_box.add_theme_constant_override("separation",6)
	col.add_child(groups_box)
	_button(col,"+ New group",func():command.emit({"cmd":"jobs","action":"group_add"}))
	col.add_child(HSeparator.new())
	_label(col,"GUARDS · tap to change group",17)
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
	b.add_theme_font_size_override("font_size",14)
	b.clip_text=true
	b.pressed.connect(action)
	parent.add_child(b)
	return b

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
	help_label.text="Put Guards in groups and give each group an order. Follow: they walk with you and fight infected. Patrol: they walk a region. Escort: they protect a Hauler on a trade route. %d Guards (People tab: set someone to Guard)." % guards.size()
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
		_label(groups_box,"GROUP %d · %s\n%s" % [g,str(row[2]),", ".join(names) if not names.is_empty() else "no Guards yet"],15)
		var grid:=GridContainer.new()
		grid.columns=2
		grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		groups_box.add_child(grid)
		var order: String=row[1]
		for item in [["guard","Guard town"],["follow","Follow me"],["patrol","Patrol >" if order=="patrol" else "Patrol"],["escort","Escort >" if order=="escort" else "Escort"]]:
			var b:=_button(grid,item[1],_order.bind(g,item[0]))
			b.toggle_mode=true
			b.set_pressed_no_signal(order==item[0])
		_button(grid,"Remove group %d" % g,func():command.emit({"cmd":"jobs","action":"group_remove","group":g}))
		groups_box.add_child(HSeparator.new())
	if guards.is_empty():
		_label(guards_box,"No Guards yet.",14)
	for id in guards:
		var g: int=int(sim.groups.members.get(id,0))
		_button(guards_box,"%s · %s" % [_who(sim,id),"Group %d" % g if g>0 else "no group"],_next_group.bind(id))
