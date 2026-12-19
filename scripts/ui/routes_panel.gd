extends CanvasLayer
const Roles = preload("res://scripts/core/roles.gd")
const Trader = preload("res://scripts/sim/sim_trader.gd")
const Draft = preload("res://scripts/ui/route_draft.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
## Trade tab (M4-05): one card per route (sentence, payoff, round trip, Trader), [+ New route] opens the
## stop picker and stop cards. A view only: every change is one sim command (`route_save`, `route_remove`,
## `route_trader`); the sim's reason line comes back into `message`. Tapping a card shows that Trader in the
## world (`show_trader`), which also draws the route line (M4-06).
## Stage 2 (one trade surface, master 4.9): this is the only trading sheet. It shows, top to bottom, the
## stall section while the hero stands at a village stall (StallView, neighbor_panel.gd), the header with
## the coin floor, the villages and their open requests, then the route cards. A stop's goods carry the
## good's price rule (trade_post.lists[good].rule, per good: it holds for every route). The Market sheet
## is gone; its lists, visitors and escorts keep their sim code but have no UI in R1.
const StallView = preload("res://scripts/ui/neighbor_panel.gd")
const SELL_WORDS := {"any": "any", "fair": "fair or better", "high": "high"}
const BUY_WORDS := {"any": "any", "fair": "fair or better", "cheap": "cheap"}
const FLOOR_STEP := 5
signal command(cmd: Dictionary)
signal show_trader(worker_id: int)
## The stall's buttons (buy / sell / blueprint / request); the world runs the sim command.
signal stall_trade(action: String, id: String, good: String, qty: int)
var panel: PanelContainer
var scroll: ScrollContainer
var _reveal_editor := false
var _layout_frames := 0
var stall_view: StallView
var stall_hint: Label
var help_label: Label
var floor_row: HBoxContainer
var floor_stepper
var villages_label: Label
var requests_box: VBoxContainer
var routes_box: VBoxContainer
var editor_box: VBoxContainer
var new_button: Button
var message: Label
var draft = null
var _key := ""
var _inventory_kinds: Array = []

func _ready() -> void:
	set_process(false)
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
	scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",6)
	scroll.add_child(col)
	stall_hint=_label(col,"Walk to a village stall to trade from your backpack.",16)
	stall_hint.add_theme_color_override("font_color",Color("#f0cd86"))
	stall_view=StallView.new()
	col.add_child(stall_view)
	col.move_child(stall_view,0)
	stall_view.trade.connect(func(action: String,id: String,good: String,qty: int): stall_trade.emit(action,id,good,qty))
	help_label=_label(col,"",15)
	help_label.name="TradeHeader"
	floor_row=HBoxContainer.new()
	floor_row.name="CoinFloor"
	col.add_child(floor_row)
	var keep_word:=_label(floor_row,"Traders keep at least",15)
	keep_word.custom_minimum_size.x=120
	floor_stepper=load("res://scripts/ui/components/stepper.gd").new()
	floor_row.add_child(floor_stepper)
	var coins_word:=_label(floor_row,"coins",15)
	coins_word.custom_minimum_size.x=0
	floor_stepper.tooltip_text="Traders never spend the purse below this."
	floor_stepper.stepped.connect(_step_floor)
	villages_label=_label(col,"",15)
	villages_label.name="Villages"
	requests_box=VBoxContainer.new()
	requests_box.add_theme_constant_override("separation",4)
	col.add_child(requests_box)
	_label(col,"Trade routes",21)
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
	_reveal_editor = not draft.villages.is_empty()
	if draft.villages.is_empty():
		message.text="Visit a village stall first."
		draft=null
	_key=""

func _edit(route: Dictionary) -> void:
	draft=Draft.from_route(route)
	_reveal_editor = true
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

var _floor := 0

func _step_floor(d: int) -> void:
	command.emit({"cmd":"market","action":"floor","value":maxi(0,_floor+d*FLOOR_STEP)})

static func post_level(sim) -> int:
	var level:=0
	for b in sim.settlement.buildings:
		if str(b["kind"])=="trading_post":
			level=maxi(level,int(b.get("level",1)))
	return level

## "TRADE · 37 coins · Trading post L1 (2 routes)".
static func header_line(sim) -> String:
	var nb=sim.neighbors
	var level:=post_level(sim)
	if level==0 or nb.trade_slots()==0:
		return "TRADE · %d coins\nFor automatic routes, open Build → Trade and place a Trading post." % nb.coins
	var slots: int=nb.trade_slots()
	return "TRADE · %d coins · Trading post L%d (%d route%s)\nRoutes in use · %d/%d" % [nb.coins,level,slots,"" if slots==1 else "s",nb.trade_routes_used(),slots]

## "VILLAGES Timberhold ●○○ · Greenrow ●●○ · Ashforge ? (not found)" (valley villages only).
static func villages_line(nb) -> String:
	var parts: Array=[]
	for id in nb.order:
		if not nb.is_valley(id):
			continue
		var name: String=str(nb.def(id)["name"])
		parts.append("%s %s" % [name,nb.friend_pips(id)] if nb.found(id) else "%s ? (not found)" % name)
	return "VILLAGES "+" · ".join(parts)

## The command a price-rule button sends: only the rule changes; a list of the other kind becomes a plain rule line.
static func rule_command(post,side: String,good: String,rule: String) -> Dictionary:
	var r: Dictionary=post.rule_of(good)
	var mode:=str(r["mode"])
	if (side=="sell" and mode=="buy") or (side=="buy" and mode=="sell"):
		mode="off"
	return {"cmd":"market","action":"rule","good":good,"mode":mode,"keep":int(r["keep"]),"below":int(r["below"]),"upto":int(r["upto"]),"rule":rule}

## The rule a line shows as chosen ("any" when the good's rule is about the other side).
static func current_rule(post,side: String,good: String) -> String:
	var r: Dictionary=post.rule_of(good)
	var words: Dictionary=SELL_WORDS if side=="sell" else BUY_WORDS
	var other:="buy" if side=="sell" else "sell"
	if str(r["mode"])!=other and words.has(str(r["rule"])):
		return str(r["rule"])
	return "any"

## The reason line after a rule change (the sim's own text speaks of Market lists).
static func rule_message(command: Dictionary) -> String:
	var good:=str(command.get("good","")).replace("_"," ")
	var rule:=str(command.get("rule","any"))
	if rule=="any":
		return "Traders trade %s at any price (every route)." % good
	var words:={"fair":"a fair or better price","high":"a high price only","cheap":"a cheap price only"}
	return "Traders trade %s at %s (every route)." % [good,words.get(rule,rule)]

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		stall_view.refresh({})
		return
	var sim=world.sim
	var nb=sim.neighbors
	_nb=nb
	_kinds=sim.inventory.KINDS
	stall_view.refresh(nb.stall_snapshot())
	stall_hint.visible=not stall_view.visible
	var slots: int=nb.trade_slots()
	help_label.text=header_line(sim)
	_floor=int(sim.trade_post.coin_floor)
	floor_row.visible=slots>0
	floor_stepper.set_value(str(_floor),_floor>0,true)
	villages_label.text=villages_line(nb)
	var no_village := Draft.opened_villages(nb).is_empty()
	new_button.visible=draft==null
	var full: bool = nb.trade_routes_used() >= slots
	new_button.disabled=full or draft!=null or no_village
	new_button.text="Build a Trading post first" if slots==0 else ("Visit a village stall first" if no_village else ("All routes in use · upgrade your post" if full else "+ New route"))
	var traders := []
	for worker in sim.workers:
		if Roles.job_of(worker.requested_role) == "trader":
			traders.append([worker.recruit_id, worker.health_status])
	var key:=str([traders,nb.routes,nb.friendship,nb.coins/5,draft.to_route() if draft!=null else null,draft.trader if draft!=null else -1,sim.settlement.revision,nb.requests,sim.trade_post.lists])
	var reports:=[]
	var estimates:={}
	var preview := Trader.preview(sim,draft.to_route(),draft.trader) if draft!=null else ""
	key+=preview
	for r in nb.routes:
		estimates[r.id]=Trader.preview(sim,r,int(r.trader_id))
		reports.append(estimates[r.id])
		reports.append(nb.route_report(int(r["id"])))
		reports.append(sim.job_board.trade_status(sim.workers[int(r["trader_id"])]) if int(r["trader_id"])>=0 else "")
	key+=str(reports)
	if key==_key:
		return
	_key=key
	_build_requests(nb)
	_build_cards(sim,nb,estimates)
	_build_editor(sim,nb,preview)
	if _reveal_editor and draft != null:
		_reveal_editor = false
		_layout_frames = 2
		set_process(true)

## Give containers time to lay out the new stops. Keep the wait on this
## node so closing the world mid-layout leaves no suspended coroutine.
func _process(_delta: float) -> void:
	_layout_frames -= 1
	if _layout_frames > 0:
		return
	set_process(false)
	if draft != null and panel.is_visible_in_tree():
		scroll.scroll_vertical = roundi(editor_box.position.y)

## One row per open request: "Greenrow wants 10 planks: +40 friendship, +30 coins · give them at the stall".
func _build_requests(nb) -> void:
	for child in requests_box.get_children():
		requests_box.remove_child(child)
		child.queue_free()
	for id in nb.order:
		if nb.opened(id) and nb.requests.has(id) and nb.is_valley(id):
			_label(requests_box,nb.request_short(id)+" · give them at the stall",14)

## "Sell planks only when the price is [any] [fair or better] [high]" (per good: every route).
func _rule_row(parent: Control,sim,side: String,good: String) -> void:
	var post=sim.trade_post
	var words: Dictionary=SELL_WORDS if side=="sell" else BUY_WORDS
	var line:=_label(parent,"%s %s only when the price is" % ["Sell" if side=="sell" else "Buy",_good(good)],14)
	line.tooltip_text="The price rule is per good: it holds for every route."
	line.mouse_filter=Control.MOUSE_FILTER_PASS
	var row:=HBoxContainer.new()
	row.name="Rule_%s_%s" % [side,good]
	parent.add_child(row)
	var current:=current_rule(post,side,good)
	for rule in words:
		var b:=_button(row,str(words[rule]),func():
			_key=""
			command.emit(rule_command(post,side,good,rule)))
		b.toggle_mode=true
		b.set_pressed_no_signal(rule==current)
		b.tooltip_text="For every route: %s %s only at %s prices." % ["sell" if side=="sell" else "buy",_good(good),words[rule]]
		b.add_theme_font_size_override("font_size",14)

func _build_cards(sim,nb,estimates: Dictionary) -> void:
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
				show_trader.emit(tid)
			else:
				_edit(route))
		head.tooltip_text = "Show Trader" if tid >= 0 else "Edit route"
		head.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		head.alignment=HORIZONTAL_ALIGNMENT_LEFT
		_label(card,estimates[route.id],15)
		var rep: Dictionary=nb.route_report(int(route["id"]))
		var payoff:="No trips yet."
		if int(rep["trips"])>0:
			var period := "Last trip" if rep.trips==1 else "Last %d trips" % rep.trips
			payoff="%s · %+.1f net coins/min while traveling\nAverage trip · %+d coins · %d goods · %d s" % [period,rep.net_per_minute,rep.coins,rep.goods,roundi(rep.seconds)]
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
				if danger!="":
					_label(card,"Danger: the road passes the %s. The Trader walks around it; clearing it makes the road safe." % danger,14)
					break
		# Stage 2: the stop goods' price rules (Market's useful field), per good for every route.
		for st in route["stops"]:
			if str(st["village"])=="" or not nb.is_valley(str(st["village"])):
				continue
			for e in st["unload"]:
				_rule_row(card,sim,"sell",str(e["good"]))
			for e in st["load"]:
				_rule_row(card,sim,"buy",str(e["good"]))
		var row:=HBoxContainer.new()
		card.add_child(row)
		var rid: int=int(route["id"])
		var pick:=_button(row,"Trader: "+(_who(sim,tid) if tid>=0 else "none"),func():command.emit({"cmd":"jobs","action":"route_trader","route":rid,"trader":_next_trader(sim,rid,tid)}))
		pick.tooltip_text="Change the Trader on this route"
		if tid < 0 and _next_trader(sim,rid,tid) < 0:
			pick.disabled = true
			_label(card, "Assign a Trader in People or free one from another route.", 15)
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

func _build_editor(sim,nb,preview: String) -> void:
	for child in editor_box.get_children():
		editor_box.remove_child(child)
		child.queue_free()
	if draft==null:
		return
	var open: Array=Draft.opened_villages(nb)
	_label(editor_box,"Route stops",18)
	_label(editor_box,preview,15).add_theme_color_override("font_color",Color("#efcf91"))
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
		"up to",draft.home_up_to,func(d):draft.home_up_to=clampi(draft.home_up_to+d,1,nb.trader_pack(draft.to_route(),sim.workers[draft.trader].cap if draft.trader>=0 else sim.config.workers.cargo)))
	if draft.home_good!="":
		_stepper_row(editor_box,"leave at home",draft.home_floor,func(d):draft.home_floor=clampi(draft.home_floor+d*5,0,9999))
	for i in range(draft.villages.size()):
		var v: String=draft.villages[i]
		var slot: Dictionary=draft.slots[i]
		_label(editor_box,"%s" % nb.def(v)["name"],16)
		_slot_row(editor_box,"Sell",Draft.sells_to(nb,v,_kinds),slot["sell"],func(g):slot["sell"]=g,
			"keep",slot["keep"],func(d):slot["keep"]=clampi(int(slot["keep"])+d,0,99))
		if slot["sell"]!="":
			_rule_row(editor_box,sim,"sell",str(slot["sell"]))
		_slot_row(editor_box,"Buy",Draft.buys_from(nb,v,_kinds),slot["buy"],func(g):slot["buy"]=g,
			"up to",slot["buy_up_to"],func(d):slot["buy_up_to"]=clampi(int(slot["buy_up_to"])+d,1,99))
		if slot["buy"]!="":
			_stepper_row(editor_box,"until home has",int(slot["until"]),func(d):slot["until"]=clampi(int(slot["until"])+d*5,0,9999))
			_rule_row(editor_box,sim,"buy",str(slot["buy"]))
	var tid: int=draft.trader
	var pick := _button(editor_box,"Trader: "+(_who(sim,tid) if tid>=0 else "none"),func():
		draft.trader=_next_trader(sim,draft.route_id,tid)
		_key="")
	if tid < 0 and _next_trader(sim,draft.route_id,tid) < 0:
		pick.disabled = true
		_label(editor_box,"Save the route. In People, assign a Trader, then select them here.",15)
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
