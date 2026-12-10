extends CanvasLayer
const Roles = preload("res://scripts/core/roles.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const GoodsChip = preload("res://scripts/ui/components/goods_chip.gd")
## Trade sheet (M4-05, master 3d, U6-lite, U25): one card per trade route and a route builder. A route card shows
## its sentence, the payoff line (what the Trader earns per trip and the round trip) and what the Trader is doing;
## tapping it shows the Trader in the world. [+ New route] opens the stop picker: a list of the villages you have
## opened, the first stop and, with a level 2 Trading post, a second stop. Each stop card has two load and two
## unload slots (a good picker and a keep / up-to stepper). A view only: every change is the sim command
## `jobs/trade_route`, and the sim's reason line is shown as it came.
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const SLOTS := 2
signal command(cmd: Dictionary)
signal focus(point: Vector3)
var panel: PanelContainer
var help_label: Label
var routes_box: VBoxContainer
var message: Label
var new_button: Button
var builder_box: VBoxContainer
var make_button: Button
var cancel_button: Button
var add_stop_button: Button
## The route being built or edited: {edit: route id or -1, stops: [{village, load:[{good,up_to}x2], unload:[{good,keep}x2]}]}.
var draft: Dictionary = {}
## Widgets of the open builder, for tests and for the commands: stop index -> {village, load:[{good, stepper}], unload:[...]}.
var stop_widgets: Array = []
var _villages: Array = []
var _routes_key := ""
var _builder_key := ""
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
	help_label=_label(col,"",15)
	routes_box=VBoxContainer.new()
	routes_box.add_theme_constant_override("separation",6)
	col.add_child(routes_box)
	new_button=_button(col,"+ New route",_open_new)
	builder_box=VBoxContainer.new()
	builder_box.add_theme_constant_override("separation",6)
	col.add_child(builder_box)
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
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",15)
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _primary(b: Button) -> void:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#d6b04a")
	skin.set_corner_radius_all(8)
	skin.content_margin_left=10
	skin.content_margin_right=10
	b.add_theme_stylebox_override("normal",skin)
	b.add_theme_color_override("font_color",Color("#16241c"))
	b.add_theme_color_override("font_hover_color",Color("#16241c"))
	b.add_theme_color_override("font_pressed_color",Color("#16241c"))
	b.set_meta("primary",true)

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

static func _good(g: String) -> String:
	return "nothing" if g=="" else g.replace("_"," ")

# --- the route builder (stop picker, stop cards) ---------------------------------------------------
func _empty_stop(village: String) -> Dictionary:
	var stop:={"village":village,"load":[],"unload":[]}
	for i in range(SLOTS):
		stop["load"].append({"good":"","up_to":10})
		stop["unload"].append({"good":"","keep":10})
	return stop

func _open_new() -> void:
	if _villages.is_empty():
		message.text="Visit a stall first: walk to a village and tap its stall."
		return
	draft={"edit":-1,"stops":[_empty_stop(_villages[0])]}
	message.text=""
	_builder_key=""

func _open_edit(route: Dictionary) -> void:
	var stops: Array=[]
	for s in route["stops"]:
		var stop:=_empty_stop(str(s["village"]))
		for i in range(mini(SLOTS,s["load"].size())):
			stop["load"][i]={"good":str(s["load"][i]["good"]),"up_to":int(s["load"][i]["up_to"])}
		for i in range(mini(SLOTS,s["unload"].size())):
			stop["unload"][i]={"good":str(s["unload"][i]["good"]),"keep":int(s["unload"][i]["keep"])}
		stops.append(stop)
	draft={"edit":int(route["id"]),"stops":stops}
	message.text=""
	_builder_key=""

func _close_builder() -> void:
	draft={}
	_builder_key=""

## Tap the village button of a stop: the next opened village (and its slots start empty).
func cycle_village(index: int) -> void:
	if draft.is_empty() or _villages.is_empty():
		return
	var stop: Dictionary=draft["stops"][index]
	var at: int=_villages.find(stop["village"])
	draft["stops"][index]=_empty_stop(_villages[(at+1)%_villages.size()])
	_builder_key=""

func _options(village: String,side: String) -> Array:
	var out: Array=[""]
	if _world==null or village=="":
		return out
	var d: Dictionary=_world.sim.neighbors.def(village)
	var table: Dictionary=d["sells"] if side=="load" else d["wants"]
	for g in table:
		if _world.sim.inventory.KINDS.has(g):
			out.append(g)
	return out

## Tap a good picker: the next good the village sells (load) or buys (unload), then empty.
func cycle_good(index: int,side: String,slot: int) -> void:
	if draft.is_empty():
		return
	var stop: Dictionary=draft["stops"][index]
	var options: Array=_options(str(stop["village"]),side)
	var row: Dictionary=stop[side][slot]
	row["good"]=options[(options.find(str(row["good"]))+1)%options.size()]
	_builder_key=""

## The keep / up-to stepper of a slot.
func step_amount(index: int,side: String,slot: int,delta: int) -> void:
	if draft.is_empty():
		return
	var row: Dictionary=draft["stops"][index][side][slot]
	var key:="up_to" if side=="load" else "keep"
	row[key]=clampi(int(row[key])+delta*5,0,9999)
	_builder_key=""

func _add_stop() -> void:
	if draft.is_empty() or _villages.is_empty():
		return
	var used: Array=draft["stops"].map(func(s): return s["village"])
	var next: String=_villages[0]
	for v in _villages:
		if not v in used:
			next=v
			break
	draft["stops"].append(_empty_stop(next))
	_builder_key=""

func _remove_stop(index: int) -> void:
	if draft.is_empty() or draft["stops"].size()<=1:
		return
	draft["stops"].remove_at(index)
	_builder_key=""

## The draft as the sim command's stops (empty slots left out).
func draft_stops() -> Array:
	var out: Array=[]
	for s in draft.get("stops",[]):
		var loads: Array=[]
		var unloads: Array=[]
		for slot in s["load"]:
			if str(slot["good"])!="":
				loads.append({"good":str(slot["good"]),"up_to":int(slot["up_to"])})
		for slot in s["unload"]:
			if str(slot["good"])!="":
				unloads.append({"good":str(slot["good"]),"keep":int(slot["keep"])})
		out.append({"village":str(s["village"]),"load":loads,"unload":unloads})
	return out

func make_route() -> void:
	if draft.is_empty():
		return
	var cmd:={"cmd":"jobs","action":"trade_route","op":"new" if int(draft["edit"])<0 else "edit","stops":draft_stops()}
	if int(draft["edit"])>=0:
		cmd["route"]=int(draft["edit"])
	command.emit(cmd)

## Called by the world when the sim accepted the command: the builder closes.
func accepted() -> void:
	_close_builder()

func _stepper_row(parent: Control,label: String,value_text: String,change: Callable) -> Stepper:
	var row:=HBoxContainer.new()
	parent.add_child(row)
	var l:=_label(row,label,15)
	l.custom_minimum_size.x=110
	var st:=Stepper.new()
	st.set_value(value_text)
	st.stepped.connect(func(d: int): change.call(d))
	row.add_child(st)
	return st

func _build_builder(world) -> void:
	for child in builder_box.get_children():
		builder_box.remove_child(child)
		child.queue_free()
	stop_widgets=[]
	if draft.is_empty():
		return
	var nb=world.sim.neighbors
	var title:="Edit route" if int(draft["edit"])>=0 else "New route"
	_label(builder_box,"%s · first stop, then an optional second stop" % title if nb.max_stops()>=2 else title,17)
	for i in range(draft["stops"].size()):
		var stop: Dictionary=draft["stops"][i]
		var card:=PanelContainer.new()
		var skin:=StyleBoxFlat.new()
		skin.bg_color=Color("#1f3328")
		skin.set_corner_radius_all(8)
		skin.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel",skin)
		builder_box.add_child(card)
		var col:=VBoxContainer.new()
		col.add_theme_constant_override("separation",4)
		card.add_child(col)
		var widgets:={"load":[],"unload":[]}
		var d: Dictionary=nb.def(str(stop["village"]))
		var vb:=_button(col,"Stop %d: %s" % [i+1,str(d.get("name",stop["village"]))],func():cycle_village(i))
		vb.set_meta("stop",i)
		widgets["village"]=vb
		var danger:String=route_danger(world.sim,str(stop["village"]))
		if danger!="":
			_label(col,"The road passes the %s: send an escort (Guards)." % danger,14)
		for side in ["unload","load"]:
			for slot in range(SLOTS):
				var row: Dictionary=stop[side][slot]
				var picker:=_button(col,("Sell: %s" if side=="unload" else "Buy: %s") % _good(str(row["good"])),func():cycle_good(i,side,slot))
				var st: Stepper=null
				if str(row["good"])!="":
					var key:="keep" if side=="unload" else "up_to"
					st=_stepper_row(col,"keep at least" if side=="unload" else "up to",str(int(row[key])),func(delta: int): step_amount(i,side,slot,delta))
				widgets[side].append({"good":picker,"stepper":st})
		if draft["stops"].size()>1:
			_button(col,"Remove this stop",func():_remove_stop(i))
		stop_widgets.append(widgets)
	add_stop_button=null
	if draft["stops"].size()<nb.max_stops() and draft["stops"].size()<_villages.size():
		add_stop_button=_button(builder_box,"+ Second stop",_add_stop)
	var row:=HBoxContainer.new()
	builder_box.add_child(row)
	make_button=_button(row,"Save changes" if int(draft["edit"])>=0 else "Make route",make_route)
	_primary(make_button)
	cancel_button=_button(row,"Cancel",_close_builder)

# --- route cards ---------------------------------------------------------------------------------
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

## The payoff line: what the Trader brought per trip and how long a round trip takes (last 3 trips).
static func payoff_line(out: Dictionary) -> String:
	if int(out["trips"])==0:
		return "No trips yet"
	var coins: float=float(out["coins_per_trip"])
	return "Last %d trip%s: %s%d coins, %.0f goods each · round trip %.0f s" % [int(out["trips"]),"" if int(out["trips"])==1 else "s","+" if coins>=0.0 else "",roundi(coins),float(out["goods_per_trip"]),float(out["round_trip_seconds"])]

func _route_card(world,route: Dictionary) -> void:
	var sim=world.sim
	var nb=sim.neighbors
	var out: Dictionary=nb.route_readout(route)
	var card:=PanelContainer.new()
	card.name="Route%d" % int(route["id"])
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#1f3328")
	skin.set_corner_radius_all(8)
	skin.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel",skin)
	routes_box.add_child(card)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",4)
	card.add_child(col)
	var sentence:=_button(col,str(out["sentence"]),func():
		var tid: int=int(route["trader"])
		if tid>=0 and tid<sim.workers.size():
			focus.emit(sim.workers[tid].position))
	sentence.name="Sentence"
	sentence.alignment=HORIZONTAL_ALIGNMENT_LEFT
	sentence.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	sentence.flat=true
	var tid: int=int(route["trader"])
	_label(col,payoff_line(out),14).name="Payoff"
	var who:=_label(col,("Trader: %s · %s" % [out["trader_line"],sim.job_board.trade_status(sim.workers[tid])]) if tid>=0 else "no Trader",14)
	who.name="Trader"
	for stop in route["stops"]:
		var danger:=route_danger(sim,str(stop["village"]))
		if danger!="" and (tid<0 or not _escorted(sim,tid)):
			_label(col,"Danger: the road passes the %s: send an escort (Guards tab)." % danger,14)
			break
	var st:=_stepper_row(col,"Trader",str(1 if tid>=0 else 0),func(delta: int):
		command.emit({"cmd":"jobs","action":"trade_route","op":"add_trader" if delta>0 else "remove_trader","route":int(route["id"])}))
	st.name="TraderStepper"
	st.minus.disabled=tid<0
	st.plus.disabled=tid>=0
	var row:=HBoxContainer.new()
	col.add_child(row)
	_button(row,"Edit",func():_open_edit(route)).name="Edit"
	_button(row,"Remove route",func():command.emit({"cmd":"jobs","action":"trade_route","op":"remove","route":int(route["id"])})).name="Remove"

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		return
	_world=world
	var sim=world.sim
	var nb=sim.neighbors
	var slots: int=nb.trade_slots()
	var used: int=nb.routes.size()
	if slots==0:
		help_label.text="%d coins. Build a Trading post (Build) to send Traders to villages you have visited." % nb.coins
	else:
		help_label.text="%d coins · routes %d/%d. A Trader walks the stops in order, sells what is above your line and buys what is below it, then comes home." % [nb.coins,used,slots]
	_villages=[]
	for id in nb.order:
		if nb.opened(id):
			_villages.append(id)
	# Route cards.
	var rows: Array=[]
	for id in nb.route_ids():
		var route: Dictionary=nb.routes[id]
		var tid: int=int(route["trader"])
		rows.append([route,sim.job_board.trade_status(sim.workers[tid]) if tid>=0 and tid<sim.workers.size() else "",nb.route_readout(route)["trips"],nb.coins>=0])
	var key:=str(nb.snapshot()["routes"])+str(rows.map(func(r): return r[1]))
	if key!=_routes_key:
		_routes_key=key
		for child in routes_box.get_children():
			routes_box.remove_child(child)
			child.queue_free()
		for id in nb.route_ids():
			_route_card(world,nb.routes[id])
	new_button.visible=draft.is_empty() and slots>0 and nb.routes.size()<slots
	new_button.disabled=false
	# The builder only rebuilds when the draft changed.
	var bkey:=var_to_str(draft)+str(_villages)+str(nb.max_stops())
	if bkey!=_builder_key:
		_builder_key=bkey
		_build_builder(world)
