extends CanvasLayer
const Roles = preload("res://scripts/core/roles.gd")
const Draft = preload("res://scripts/ui/route_draft.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
## Trade tab (M4-05): one card per route (sentence, payoff, round trip, Trader), [+ New route] opens the
## stop picker and stop cards. A view only: every change is one sim command (`route_save`, `route_remove`,
## `route_trader`); the sim's reason line comes back into `message`. Tapping a card shows that Trader in the
## world (`show_trader`), which also draws the route line (M4-06).
signal command(cmd: Dictionary)
signal show_trader(worker_id: int)
var panel: PanelContainer
var help_label: Label
var routes_box: VBoxContainer
var editor_box: VBoxContainer
var new_button: Button
var message: Label
var draft = null
var _key := ""
var _inventory_kinds: Array = []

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
	_label(col,"Trade routes",21)
	help_label=_label(col,"",15)
	routes_box=VBoxContainer.new()
	routes_box.add_theme_constant_override("separation",8)
	col.add_child(routes_box)
	new_button=_button(col,"+ New route",_new_route)
	editor_box=VBoxContainer.new()
	editor_box.add_theme_constant_override("separation",6)
	col.add_child(editor_box)
	message=_label(col,"",15)
	message.add_theme_color_override("font_color",Color("#e8c681"))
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
	b.custom_minimum_size=Vector2(0,48)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",16)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

static func _good(g: String) -> String:
	return "nothing" if g=="" else g.replace("_"," ")

func _who(sim,id: int) -> String:
	var w=sim.workers[id]
	return w.person_name if w.person_name!="" else "Trader %d" % (id+1)

# --- editor actions (draft edits rebuild the panel on the next refresh) -----------------------
func _new_route() -> void:
	draft=Draft.fresh(_nb,_kinds)
	if draft.villages.is_empty():
		message.text="Visit a village stall first."
		draft=null
	_key=""

func _edit(route: Dictionary) -> void:
	draft=Draft.from_route(route)
	_key=""

func _cancel() -> void:
	draft=null
	_key=""

func _save() -> void:
	command.emit(draft.command())
	# Keep the editor open until the sim accepts; the world clears it through `saved()`.

## The world calls this with the command result.
func saved(ok: bool) -> void:
	if ok:
		draft=null
	_key=""

var _nb=null
var _kinds: Array = []

## Phase D: the nest a village's road passes (cached until a nest is cleared).
var _danger_cache: Dictionary = {}
func route_danger(sim,village: String) -> String:
	var key:="%d:%d:%s:%d" % [sim.get_instance_id(),sim.settlement.revision,village,sim.nests.cleared_count()]
	if not _danger_cache.has(key):
		_danger_cache[key]=sim.nests.route_danger(sim.settlement.worker_path(Vector3(0,0,8),sim.neighbors.post(village)))
	return _danger_cache[key]

static func _escorted(sim,id: int) -> bool:
	for g in sim.groups.groups():
		var o: Dictionary=sim.groups.orders[g]
		if str(o["order"])=="escort" and str(o["target"])==str(id) and sim.groups.group_size(g)>0:
			return true
	return false

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		return
	var sim=world.sim
	var nb=sim.neighbors
	_nb=nb
	_kinds=sim.inventory.KINDS
	var slots: int=nb.trade_slots()
	var used: int=nb.trade_routes_used()
	if slots==0:
		help_label.text="%d coins. Build a Trading post (Build tab) to send Traders trading with villages you have visited." % nb.coins
	else:
		help_label.text="%d coins · routes %d/%d in use. A Trader walks the route: sells what a stop unloads, buys what it loads, and brings it home." % [nb.coins,used,slots]
	var rows: Array=[]
	for id in nb.order:
		if nb.opened(id):
			rows.append("%s  %s" % [nb.def(id)["name"],nb.friend_line(id)])
	if not rows.is_empty():
		help_label.text+="\n"+"\n".join(rows)
	new_button.disabled=slots==0 or draft!=null or Draft.opened_villages(nb).is_empty()
	var key:=str([nb.routes,nb.friendship,nb.coins/5,draft.to_route() if draft!=null else null,draft.trader if draft!=null else -1,sim.settlement.revision])
	var reports:=[]
	for r in nb.routes:
		reports.append(nb.route_report(int(r["id"])))
		reports.append(sim.job_board.trade_status(sim.workers[int(r["trader_id"])]) if int(r["trader_id"])>=0 else "")
	key+=str(reports)
	if key==_key:
		return
	_key=key
	_build_cards(sim,nb)
	_build_editor(sim,nb)

func _build_cards(sim,nb) -> void:
	for child in routes_box.get_children():
		routes_box.remove_child(child)
		child.queue_free()
	if nb.routes.is_empty():
		_label(routes_box,"No route yet.",15)
		return
	for route in nb.routes:
		var tid: int=int(route["trader_id"])
		var card:=VBoxContainer.new()
		card.add_theme_constant_override("separation",4)
		routes_box.add_child(card)
		var head:=_button(card,nb.route_sentence(route),func():
			if tid>=0:
				show_trader.emit(tid))
		head.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		head.alignment=HORIZONTAL_ALIGNMENT_LEFT
		var rep: Dictionary=nb.route_report(int(route["id"]))
		var payoff:="No trips yet."
		if int(rep["trips"])>0:
			payoff="Last %d trips: %d coins, %d goods each · round trip %d s" % [rep["trips"],rep["coins"],rep["goods"],int(rep["seconds"])]
		_label(card,payoff,14)
		var friends: Array=[]
		for st in route["stops"]:
			if str(st["village"])!="":
				friends.append("%s %s" % [nb.def(str(st["village"]))["name"],nb.friend_pips(str(st["village"]))])
		if not friends.is_empty():
			_label(card,"Friendship: "+", ".join(friends),14)
		if tid>=0:
			_label(card,"%s: %s" % [_who(sim,tid),sim.job_board.trade_status(sim.workers[tid])],14)
		for st in route["stops"]:
			if str(st["village"])!="":
				var danger:=route_danger(sim,str(st["village"]))
				if danger!="" and (tid<0 or not _escorted(sim,tid)):
					_label(card,"Danger: the road passes the %s: send an escort (Guards tab)." % danger,14)
					break
		var row:=HBoxContainer.new()
		card.add_child(row)
		var rid: int=int(route["id"])
		var pick:=_button(row,"Trader: "+(_who(sim,tid) if tid>=0 else "none"),func():command.emit({"cmd":"jobs","action":"route_trader","route":rid,"trader":_next_trader(sim,rid,tid)}))
		pick.tooltip_text="Change the Trader on this route"
		_button(row,"Edit",func():_edit(route))
		_button(row,"Remove",func():command.emit({"cmd":"jobs","action":"route_remove","route":rid}))
		card.add_child(HSeparator.new())

## The next free Trader (or none) after the current one.
func _next_trader(sim,route_id: int,current: int) -> int:
	var options: Array=[-1]
	for w in sim.workers:
		if Roles.job_of(w.requested_role)=="trader" and w.health_status=="healthy":
			var other: Dictionary=sim.neighbors.route_of(w.recruit_id)
			if other.is_empty() or int(other["id"])==route_id:
				options.append(w.recruit_id)
	return Draft.cycle(options,current)

func _build_editor(sim,nb) -> void:
	for child in editor_box.get_children():
		editor_box.remove_child(child)
		child.queue_free()
	if draft==null:
		return
	var open: Array=Draft.opened_villages(nb)
	_label(editor_box,"Route stops",18)
	var two: bool=nb.max_village_stops()>=2
	# Stop picker: first stop and (level 2) an optional second.
	_button(editor_box,"First stop: "+str(nb.def(draft.villages[0])["name"]),func():
		draft.set_village(0,Draft.cycle(open,draft.villages[0]),nb,_kinds)
		_key="")
	if two:
		var second: String=draft.villages[1] if draft.villages.size()>1 else ""
		_button(editor_box,"Second stop: "+(str(nb.def(second)["name"]) if second!="" else "none"),func():
			draft.set_village(1,Draft.cycle([""]+open,second),nb,_kinds)
			_key="")
	# Home stop card.
	_label(editor_box,"Home: load",16)
	_slot_row(editor_box,"Load",draft.home_goods(nb,_kinds),draft.home_good,func(g):draft.home_good=g,
		"up to",draft.home_up_to,func(d):draft.home_up_to=clampi(draft.home_up_to+d,1,sim.workers[0].cap if not sim.workers.is_empty() else 8))
	if draft.home_good!="":
		_stepper_row(editor_box,"leave at home",draft.home_floor,func(d):draft.home_floor=clampi(draft.home_floor+d*5,0,9999))
	for i in range(draft.villages.size()):
		var v: String=draft.villages[i]
		var slot: Dictionary=draft.slots[i]
		_label(editor_box,"%s" % nb.def(v)["name"],16)
		_slot_row(editor_box,"Sell",Draft.sells_to(nb,v,_kinds),slot["sell"],func(g):slot["sell"]=g,
			"keep",slot["keep"],func(d):slot["keep"]=clampi(int(slot["keep"])+d,0,99))
		_slot_row(editor_box,"Buy",Draft.buys_from(nb,v,_kinds),slot["buy"],func(g):slot["buy"]=g,
			"up to",slot["buy_up_to"],func(d):slot["buy_up_to"]=clampi(int(slot["buy_up_to"])+d,1,99))
		if slot["buy"]!="":
			_stepper_row(editor_box,"until home has",int(slot["until"]),func(d):slot["until"]=clampi(int(slot["until"])+d*5,0,9999))
	var tid: int=draft.trader
	_button(editor_box,"Trader: "+(_who(sim,tid) if tid>=0 else "none"),func():
		draft.trader=_next_trader(sim,draft.route_id,tid)
		_key="")
	var row:=HBoxContainer.new()
	editor_box.add_child(row)
	_button(row,"Save route",_save)
	_button(row,"Cancel",_cancel)

func _slot_row(parent: Control,caption: String,options: Array,current: String,set_good: Callable,amount_caption: String,amount: int,step: Callable) -> void:
	_button(parent,"%s: %s" % [caption,_good(current)],func():
		set_good.call(Draft.cycle(options,current))
		_key="")
	if current!="":
		_stepper_row(parent,amount_caption,amount,func(d):step.call(d))

func _stepper_row(parent: Control,caption: String,value: int,change: Callable) -> void:
	var stepper=load("res://scripts/ui/components/stepper.gd").new()
	var row:=HBoxContainer.new()
	parent.add_child(row)
	_label(row,caption,15)
	row.add_child(stepper)
	stepper.set_value(str(value))
	stepper.stepped.connect(func(d):
		change.call(d)
		_key="")
