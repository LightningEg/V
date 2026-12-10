extends CanvasLayer
const Roles = preload("res://scripts/core/roles.gd")
## Phase C "Trade" tab: trade routes run by Haulers. Shows coins and route slots (from Trading
## posts), each Hauler on a route with what it is doing now, and a small form: pick a Hauler, a
## found village, one good to sell above a line and one good to buy below a line, then Start.
## Every change goes through the sim command `jobs/trade_route` (or `jobs/route_clear`).
const SafeArea=preload("res://scripts/ui/safe_area.gd")
signal command(cmd: Dictionary)
var panel: PanelContainer
var help_label: Label
var routes_box: VBoxContainer
var message: Label
var hauler_button: Button
var village_button: Button
var sell_button: Button
var above_label: Label
var buy_button: Button
var below_label: Label
var start_button: Button
## Form state (indexes into the current option lists, and the two lines).
var hauler_pick := 0
var village_pick := 0
var sell_pick := 0
var buy_pick := 0
var sell_above := 10
var buy_below := 10
var _haulers: Array = []
var _villages: Array = []
var _sells: Array = [""]
var _buys: Array = [""]
var _routes_key := ""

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
	routes_box.add_theme_constant_override("separation",4)
	col.add_child(routes_box)
	col.add_child(HSeparator.new())
	_label(col,"New route",17)
	hauler_button=_button(col,"",func():hauler_pick+=1)
	village_button=_button(col,"",_next_village)
	sell_button=_button(col,"",func():sell_pick+=1)
	above_label=_stepper(col,func(d):sell_above=clampi(sell_above+d,0,9999))
	buy_button=_button(col,"",func():buy_pick+=1)
	below_label=_stepper(col,func(d):buy_below=clampi(buy_below+d,0,9999))
	start_button=_button(col,"Start route",_start)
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
	label.custom_minimum_size.x=260
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label

func _button(parent: Control,value: String,action: Callable) -> Button:
	var b:=Button.new()
	b.text=value
	b.custom_minimum_size=Vector2(0,46)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",15)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## [−5] label [+5] row; returns the label.
func _stepper(parent: Control,change: Callable) -> Label:
	var row:=HBoxContainer.new()
	parent.add_child(row)
	var minus:=_button(row,"−5",func():change.call(-5))
	minus.size_flags_horizontal=Control.SIZE_FILL
	minus.custom_minimum_size.x=64
	var label:=_label(row,"",15)
	label.custom_minimum_size.x=160
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var plus:=_button(row,"+5",func():change.call(5))
	plus.size_flags_horizontal=Control.SIZE_FILL
	plus.custom_minimum_size.x=64
	return label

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

func _next_village() -> void:
	village_pick+=1
	sell_pick=0
	buy_pick=0

func _start() -> void:
	if _haulers.is_empty() or _villages.is_empty():
		return
	command.emit({"cmd":"jobs","action":"trade_route","id":_haulers[hauler_pick%_haulers.size()],"village":_villages[village_pick%_villages.size()],"sell":_sells[sell_pick%_sells.size()],"sell_above":sell_above,"buy":_buys[buy_pick%_buys.size()],"buy_below":buy_below})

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
	var slots: int=nb.trade_slots()
	var used: int=nb.trade_routes_used()
	if slots==0:
		help_label.text="%d coins. Build a Trading post (Build tab) to send Haulers trading with villages you have visited." % nb.coins
	else:
		help_label.text="%d coins · routes %d/%d in use. A Hauler on a route walks to the village, sells what is above your line and buys what is below it." % [nb.coins,used,slots]
	# Active routes.
	var rows: Array=[]
	for route in nb.routes:
		var tid: int=int(route["trader_id"])
		var line: String=nb.route_sentence(route)
		if tid>=0:
			line=_who(sim,tid)+": "+line+"\n"+sim.job_board.trade_status(sim.workers[tid])
		var rep: Dictionary=nb.route_report(int(route["id"]))
		if int(rep["trips"])>0:
			line+="\nLast %d trips: %d coins, %d goods, %d s round trip" % [rep["trips"],rep["coins"],rep["goods"],int(rep["seconds"])]
		for st in route["stops"]:
			if str(st["village"])!="":
				var danger:=route_danger(sim,str(st["village"]))
				if danger!="" and (tid<0 or not _escorted(sim,tid)):
					line+="\nDanger: the road passes the %s: send an escort (Guards tab)." % danger
					break
		rows.append([tid if tid>=0 else -1000-int(route["id"]),line])
	var key:=str(rows)
	if key!=_routes_key:
		_routes_key=key
		for child in routes_box.get_children():
			routes_box.remove_child(child)
			child.queue_free()
		if rows.is_empty():
			_label(routes_box,"No Trader is trading yet.",14)
		for row in rows:
			var line:=HBoxContainer.new()
			routes_box.add_child(line)
			_label(line,row[1],14)
			var rid: int=row[0]
			var stop:=_button(line,"Stop",func():command.emit({"cmd":"jobs","action":"route_remove","route":(-1000-rid) if rid<=-1000 else int(nb.route_of(rid).get("id",-1))}))
			stop.size_flags_horizontal=Control.SIZE_FILL
			stop.custom_minimum_size.x=80
	# Form options.
	_haulers=[]
	for w in sim.workers:
		if Roles.job_of(w.requested_role)=="trader" and w.health_status=="healthy":
			_haulers.append(w.recruit_id)
	_villages=[]
	for id in nb.order:
		if nb.opened(id):
			_villages.append(id)
	hauler_button.text="Trader: "+(_who(sim,_haulers[hauler_pick%_haulers.size()]) if not _haulers.is_empty() else "none (People tab: set someone to Trader)")
	if _villages.is_empty():
		village_button.text="Village: visit a stall first"
		_sells=[""]
		_buys=[""]
	else:
		var vid: String=_villages[village_pick%_villages.size()]
		var danger:=route_danger(sim,vid)
		if danger!="":
			help_label.text+=" The road from town passes %s. Infected can injure the Hauler and take its load." % danger
		var d: Dictionary=nb.def(vid)
		village_button.text="Village: %s" % d["name"]
		_sells=[""]+(d["wants"] as Dictionary).keys()
		_buys=[""]
		for g in d["sells"]:
			if sim.inventory.KINDS.has(g):
				_buys.append(g)
	var sell: String=_sells[sell_pick%_sells.size()]
	var buy: String=_buys[buy_pick%_buys.size()]
	sell_button.text="Sell: %s" % _good(sell)
	above_label.text="keep at least %d" % sell_above if sell!="" else "—"
	buy_button.text="Buy: %s" % _good(buy)
	below_label.text="until storage has %d" % buy_below if buy!="" else "—"
	start_button.disabled=_haulers.is_empty() or _villages.is_empty() or (sell=="" and buy=="")
