extends CanvasLayer
## Trade (owner, 2026-12-22: "the menus are not simple at all, especially trading"). One sheet, pictures first:
##  * your coins and how many trades are running;
##  * the stall, while the hero stands at a village (neighbor_panel.gd);
##  * one card per village: hearts, its big order (goods, gifts, coins) with the one next step, and the trades
##    that go there; "+" makes a new trade with it: tap what to sell and what to buy, start.
## The finer settings (second village, price, coins to keep, which Trader) sit behind More in the editor.
## Everything about an order comes from sim.village_orders.view(id).
## A view only: every change is one sim command (`order`, `route_save`, `route_remove`, `route_trader`, market).
const Roles = preload("res://scripts/core/roles.gd")
const Trader = preload("res://scripts/sim/sim_trader.gd")
const Draft = preload("res://scripts/ui/route_draft.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const TouchSizes=preload("res://scripts/ui/touch_sizes.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const StallView = preload("res://scripts/ui/neighbor_panel.gd")
const SELL_WORDS := {"any": "Any price", "fair": "Fair", "high": "High"}
const BUY_WORDS := {"any": "Any price", "fair": "Fair", "cheap": "Cheap"}
const FLOOR_STEP := 5
const BAND_COLORS := {"cheap": Color("#a5ebc3"), "fair": Color("#f0cd6a"), "high": Color("#ffb08a")}
signal command(cmd: Dictionary)
signal show_trader(worker_id: int)
## The stall's buttons (buy / sell / blueprint); the world runs the sim command.
signal stall_trade(action: String, id: String, good: String, qty: int)
## "Build a Trading post" / "Build a Bakery" / "Open the map": the world opens the tab.
signal open_post
signal open_building(kind: String)
signal open_map
signal open_skill(id: String)
## Select a machine of this kind that stands.
signal show_machine(kind: String)
var panel: PanelContainer
var scroll: ScrollContainer
var stall_view: StallView
var _sim
var header: HBoxContainer
var coins_label: Label
var routes_label: Label
var gifts_box: HBoxContainer
var start_box: VBoxContainer
## One card per opened village: its order and its trades.
var routes_box: VBoxContainer
var editor_box: VBoxContainer
## What the draft trade brings and its Start button: always on screen under the choices.
var footer: VBoxContainer
var message: Label
var floor_stepper
var draft = null
var more_open := false
var _key := ""
var _nb=null
var _kinds: Array = []
var _floor := 0

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Kit.bare(panel)
	scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var page:=Kit.column(panel,8)
	page.add_child(scroll)
	footer=Kit.column(page,8)
	footer.name="TradeFooter"
	var col:=Kit.column(scroll,10)
	header=Kit.row(col,6)
	header.name="TradeHeader"
	coins_label=Kit.coins(header,"0",Kit.COIN,22).get_child(1)
	Kit.space(header)
	gifts_box=Kit.row(header,14)
	gifts_box.name="Gifts"
	Kit.space(header)
	routes_label=Kit.amount(header,load("res://assets/ui/icons/tabs/trade.svg"),"",Kit.QUIET,16).get_child(1)
	message=Kit.label(col,"",16,Kit.WARN,true)
	message.hide()
	stall_view=StallView.new()
	col.add_child(stall_view)
	stall_view.trade.connect(func(action: String,id: String,good: String,qty: int): stall_trade.emit(action,id,good,qty))
	stall_view.order_command.connect(func(cmd: Dictionary): command.emit(cmd))
	stall_view.order_steps=func(card: Control,id: String,view: Dictionary): _order_steps(card,_sim,id,view)
	stall_view.new_trade.connect(func(id: String): _new_route(id))
	routes_box=Kit.column(col,8)
	start_box=Kit.column(col)
	editor_box=Kit.column(col,10)
	editor_box.name="TradeEditor"
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

static func _good(g: String) -> String:
	return g.replace("_"," ")

func _who(sim,id: int) -> String:
	var w=sim.workers[id]
	return w.person_name if w.person_name!="" else "Trader %d" % (id+1)

func say(text: String) -> void:
	message.text=text
	message.visible=text!=""

# --- editor actions (draft edits rebuild the panel on the next refresh) -----------------------
func _open_editor(fresh) -> void:
	draft=fresh
	more_open=false
	say("")
	_key=""
	scroll.scroll_vertical=0

func _new_route(village: String="") -> void:
	var fresh=Draft.fresh(_nb,_kinds)
	if fresh.villages.is_empty():
		say("Visit a village first.")
		return
	if village!="":
		fresh.set_village(0,village,_nb,_kinds)
	fresh.trader=_free_trader(_nb.sim,-1)
	_open_editor(fresh)

func _edit(route: Dictionary) -> void:
	_open_editor(Draft.from_route(route))

func _cancel() -> void:
	_open_editor(null)

func _save() -> void:
	command.emit(draft.command())
	# Keep the editor open until the sim accepts; the world clears it through `saved()`.

## The world calls this with the command result.
func saved(ok: bool) -> void:
	if ok:
		_open_editor(null)
	_key=""

## Phase D: the nest a village's road passes (cached until a nest is cleared).
var _danger_cache: Dictionary = {}
func route_danger(sim,village: String) -> String:
	var key:="%d:%d:%s:%d" % [sim.get_instance_id(),sim.settlement.revision,village,sim.nests.cleared_count()]
	if not _danger_cache.has(key):
		_danger_cache[key]=sim.nests.route_danger(sim.settlement.worker_path(Vector3(0,0,8),sim.neighbors.post(village)))
	return _danger_cache[key]

func _step_floor(d: int) -> void:
	command.emit({"cmd":"market","action":"floor","value":maxi(0,_floor+d*FLOOR_STEP)})

## The command a price button sends: only the rule changes; a list of the other kind becomes a plain rule line.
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

## What a price button changed, in one line (the rule is per good: every trade).
static func rule_message(command: Dictionary) -> String:
	var good:=_good(str(command.get("good","")))
	var words:={"any":"any price","fair":"a fair price or better","high":"high prices only","cheap":"cheap prices only"}
	return "All trades with %s: %s." % [good,words.get(str(command.get("rule","any")),"any price")]

# --- drawing -------------------------------------------------------------------------------------
func refresh(world,show_panel: bool) -> void:
	if panel.visible and not show_panel:
		say("") # an old answer is no news when the sheet opens again
	panel.visible=show_panel
	if not show_panel:
		stall_view.refresh({})
		return
	var sim=world.sim
	var nb=sim.neighbors
	_nb=nb
	_sim=sim
	_kinds=sim.inventory.KINDS
	stall_view.refresh(nb.stall_snapshot(),sim)
	stall_view.visible=stall_view.visible and draft==null
	stall_view.plus.visible=nb.trade_routes_used()<nb.trade_slots()
	_floor=int(sim.trade_post.coin_floor)
	var slots: int=nb.trade_slots()
	coins_label.text=str(int(nb.coins))
	routes_label.text="%d/%d" % [nb.trade_routes_used(),slots]
	routes_label.get_parent().visible=slots>0
	var estimates:={}
	var status:={}
	for r in nb.routes:
		var tid:=int(r["trader_id"])
		estimates[int(r["id"])]=Trader.estimate(sim,r,tid)
		status[int(r["id"])]=sim.job_board.trade_status(sim.workers[tid]) if tid>=0 else ""
	var preview: Dictionary=Trader.estimate(sim,draft.to_route(),draft.trader) if draft!=null else {}
	var crew:=[]
	for worker in sim.workers:
		crew.append([worker.requested_role,worker.health_status])
	var prices:=[]
	if draft!=null:
		for v in draft.villages:
			prices.append(nb.places.get(v,{}).get("stock",{}).duplicate())
	var orders:={}
	for id in Draft.opened_villages(nb):
		orders[id]=sim.village_orders.view(id)
	var key:=str([orders,sim.village_orders.gifts,stall_view.visible,crew,nb.routes,estimates,status,preview,draft.to_route() if draft!=null else null,draft.trader if draft!=null else -1,more_open,sim.settlement.revision,nb.friendship,sim.trade_post.lists,_floor,slots,prices,nb.routes.map(func(r): return nb.route_report(int(r["id"]))),Draft.opened_villages(nb)])
	if key==_key:
		return
	_key=key
	var listing: bool=draft==null
	start_box.visible=listing
	routes_box.visible=listing
	editor_box.visible=not listing
	header.visible=listing
	_build_gifts(sim)
	_build_start(nb,slots)
	_build_villages(sim,nb,orders,estimates,status,nb.trade_routes_used()<slots)
	_build_editor(sim,nb,preview)
	TouchSizes.apply(panel,world.text_scale())

## Before the first trade: the one next step, with a button that goes there.
func _build_start(nb,slots: int) -> void:
	Kit.clear(start_box)
	var no_village:=Draft.opened_villages(nb).is_empty()
	if not no_village and slots>0:
		return
	var card:=Kit.card(start_box)
	var line:=Kit.row(card)
	Kit.picture(line,Kit.texture("house") if no_village else load("res://assets/ui/thumbs/trading_post.png"),44)
	Kit.label(line,"Walk to a village to start trading" if no_village else "A Trading post sends people to trade for you",16,Kit.TEXT,true)
	if no_village:
		Kit.button(card,"Open map",func(): open_map.emit(),true)
	else:
		Kit.button(card,"Build a Trading post",func(): open_post.emit(),true)

## The gifts you own, and those a village you know can give.
func _build_gifts(sim) -> void:
	Kit.clear(gifts_box)
	var orders=sim.village_orders
	var kinds: Array=orders.gifts.keys()
	for id in Draft.opened_villages(sim.neighbors):
		var kind: String=orders.gift_of(id)
		if kind!="" and not kinds.has(kind):
			kinds.append(kind)
	kinds.sort()
	for kind in kinds:
		Kit.amount(gifts_box,gift_art(kind),str(int(orders.gifts.get(kind,0))),Kit.TEXT,18,24,gift_color(sim,kind)).name="Gift_"+str(kind)

static func gift_art(kind: String) -> Texture2D:
	return load("res://assets/ui/icons/gifts/%s.svg" % kind)

static func gift_color(sim,kind: String) -> Color:
	return Color(str(sim.village_orders.gift_def(kind).get("color","#ffffff")))

## One card per opened village: its order on top, then the trades that go there first.
func _build_villages(sim,nb,orders: Dictionary,estimates: Dictionary,status: Dictionary,slot_free: bool) -> void:
	Kit.clear(routes_box)
	var trades:={}
	for route in nb.routes:
		var stops: Array=nb.village_stops(route)
		var first:=str(stops[0]["village"]) if not stops.is_empty() else ""
		trades[first]=trades.get(first,[])+[route]
	for id in Draft.opened_villages(nb):
		var here: Array=trades.get(id,[])
		trades.erase(id)
		# The stall section above already stands for the village the hero is at.
		if stall_view.visible and stall_view.shown_id==id and here.is_empty():
			continue
		var card:=Kit.card(routes_box,6)
		card.name="Card_"+str(id)
		var top:=Kit.row(card,8)
		top.custom_minimum_size.y=40
		Kit.label(top,nb.stop_name(id),19,Kit.TITLE).name="VillageName"
		if nb.is_valley(id):
			Kit.hearts(top,nb.friend_level(id)+1)
		Kit.space(top)
		if slot_free:
			var plus:=Kit.button(top,"",func(): _new_route(id),false,Kit.texture("plus"),48)
			plus.name="NewTrade"
			plus.tooltip_text="New trade"
		if not (stall_view.visible and stall_view.shown_id==id):
			_build_order(card,sim,id,orders.get(id,{}))
		for route in here:
			_trade_row(card,sim,nb,route,estimates[int(route["id"])],str(status[int(route["id"])]))
	if trades.is_empty():
		return
	var far:=Kit.card(routes_box,6)
	far.name="FarAway"
	Kit.label(far,"Far away",19,Kit.TITLE)
	for first in trades:
		for route in trades[first]:
			_trade_row(far,sim,nb,route,estimates[int(route["id"])],str(status[int(route["id"])]))

## The order of a village: what it wants, what it gives, and the one next step.
func _build_order(card: Control,sim,id: String,view: Dictionary) -> void:
	if view.is_empty():
		return
	var send:=func(action: String,more: Dictionary={}):
		var cmd:={"cmd":"order","action":action,"id":id}
		cmd.merge(more)
		command.emit(cmd)
	order_choice(card,sim,view,func(): send.call("pick"))
	_order_steps(card,sim,id,view)

## Accept or pause, what happens now, and another order. Also the last row of the stall's order.
func _order_steps(card: Control,sim,id: String,view: Dictionary) -> void:
	var send:=func(action: String,more: Dictionary={}):
		var cmd:={"cmd":"order","action":action,"id":id}
		cmd.merge(more)
		command.emit(cmd)
	var line:=Kit.row(card,8)
	line.name="OrderAction"
	if view["accepted"]:
		Kit.button(line,"Pause",func(): send.call("accept",{"on":false}),false,null,84).name="Pause"
		_order_status(line,sim,view,send)
	else:
		Kit.button(line,"Accept",func(): send.call("accept",{"on":true}),true).name="Accept"
	var wait:=int(view["swap_in"])
	var swap:=Kit.button(line,str(wait) if wait>0 else "",func(): send.call("swap"),false,Kit.texture("refresh-cw"),64 if wait>0 else 48)
	swap.name="Swap"
	swap.tooltip_text="Another order"
	swap.disabled=wait>0

## The order row, and under it the second offer when there is one: the first has the gold frame, a tap on the
## other makes that one yours. Also used by the stall.
static func order_choice(parent: Control,sim,view: Dictionary,pick: Callable) -> void:
	var other: Dictionary=view.get("alt",{})
	if other.is_empty():
		order_row(parent,sim,view,str(view["gift"]))
		return
	for offered in [view,other]:
		var chosen: bool=offered==view
		var b:=Button.new()
		b.name="OfferShown" if chosen else "OfferOther"
		b.focus_mode=Control.FOCUS_NONE
		b.custom_minimum_size.y=54
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		for state in ["normal","hover","pressed","disabled"]:
			b.add_theme_stylebox_override(state,Kit.skin(Kit.PICKED if chosen else Kit.CARD,Kit.PRIMARY if chosen else Kit.CARD_EDGE,10,3 if chosen else 1,8))
		b.disabled=chosen
		if not chosen:
			b.pressed.connect(pick)
		parent.add_child(b)
		var inside:=order_row(b,sim,offered,str(view["gift"]))
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,8)
		var fit:=func(): b.custom_minimum_size.y=maxf(54,inside.get_combined_minimum_size().y+16)
		inside.minimum_size_changed.connect(fit)
		fit.call()

## metal 4/10  tools 0/3  →  3 gifts  315 coins, as pictures; a thin bar under each good.
static func order_row(parent: Control,sim,offered: Dictionary,gift: String) -> HBoxContainer:
	var line:=Kit.row(parent,14)
	line.name="Order"
	for row in offered["lines"]:
		var done:=int(row["done"])
		var need:=int(row["need"])
		var box:=Kit.column(line,2)
		box.name="Wants_"+str(row["good"])
		box.size_flags_horizontal=Control.SIZE_FILL
		box.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		Kit.amount(box,Kit.good_texture(str(row["good"])),"%d/%d" % [done,need],Kit.GOOD if done>=need else Kit.TEXT,18,28)
		var bar:=ProgressBar.new()
		bar.show_percentage=false
		bar.max_value=need
		bar.value=done
		bar.custom_minimum_size.y=4
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background",Kit.skin(Kit.INK,Kit.INK,2,0,0))
		bar.add_theme_stylebox_override("fill",Kit.skin(Kit.GOOD if done>=need else Kit.COIN,Kit.COIN,2,0,0))
		box.add_child(bar)
		Kit.label(box,Kit.words(str(row["good"])),15,Kit.QUIET).name="Name"
	Kit.label(line,"→",20,Kit.QUIET)
	Kit.amount(line,gift_art(gift),str(int(offered["gifts"])),Kit.TEXT,19,28,gift_color(sim,gift)).name="OrderGifts"
	Kit.coins(line,str(int(offered["coins"])),Kit.COIN,18).name="OrderCoins"
	return line

## What happens for an accepted order now; when something is in the way, the button that fixes it.
func _order_status(line: Control,sim,view: Dictionary,send: Callable) -> void:
	var state: Dictionary=view["status"]
	var trader_icon: Texture2D=load("res://assets/ui/icons/roles/trader.svg")
	var words:=""
	var art: Texture2D=Kit.texture("hourglass")
	var fix:=func(caption: String,action: Callable,picture: Texture2D):
		var b:=Kit.button(line,caption,action,true,picture)
		b.name="OrderFix"
		b.clip_text=true
	match str(state["kind"]):
		"on_way":
			words="%d on the way" % int(state["n"])
			art=trader_icon
		"send":
			fix.call("Send %s" % _who(sim,int(state["trader"])),func(): send.call("route",{"trader":int(state["trader"])}),trader_icon)
			return
		"make_trader":
			fix.call("Make %s a Trader" % _who(sim,int(state["trader"])),func(): send.call("route",{"trader":int(state["trader"])}),trader_icon)
			return
		"bring":
			words="Bring it"
			art=Kit.texture("package")
		"limit":
			words="%s limit %d" % [Kit.words(str(state["good"])),int(state["n"])]
			art=Kit.good_texture(str(state["good"]))
		"skill":
			fix.call("Learn %s" % sim.skills._name(str(state["skill"])),func(): open_skill.emit(str(state["skill"])),Kit.good_texture(str(state["good"])))
			return
		"recipe":
			fix.call("Set %s to %s" % [Kit.words(str(state["building"])),Kit.words(str(state["good"])).to_lower()],func(): show_machine.emit(str(state["building"])),Kit.good_texture(str(state["good"])))
			return
		"build":
			fix.call("Build a %s" % Kit.words(str(state["building"])),func(): open_building.emit(str(state["building"])),Kit.good_texture(str(state["good"])))
			return
		_:
			words="Making it"
	var shown:=Kit.amount(line,art,words,Kit.TEXT,16,24)
	shown.name="OrderStatus"
	shown.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if str(state["kind"])=="limit":
		Kit.button(line,"Auto",func(): command.emit({"cmd":"jobs","action":"max_stock","good":str(state["good"]),"amount":-1}),true,null,72).name="Auto"

## One trade in one line: who, what goes out, what comes back, coins a trip. Below it only what is wrong.
func _trade_row(card: Control,sim,nb,route: Dictionary,estimate: Dictionary,doing: String) -> void:
	var rid: int=int(route["id"])
	var tid: int=int(route["trader_id"])
	var box:=Kit.column(card,4)
	box.name="Trade_%d" % rid
	var line:=Kit.row(box,6)
	var orders_only: bool=nb.is_order_route(route)
	var problem:=str(estimate["problem"]) if tid>=0 and not orders_only and sim.workers[tid].trade_leg.is_empty() else ""
	if tid>=0:
		var who:=Kit.button(line,"%s · %s" % [_who(sim,tid),doing] if orders_only else _who(sim,tid),func(): show_trader.emit(tid),false,load("res://assets/ui/icons/roles/trader.svg"),0 if orders_only else 104)
		who.name="Trader"
		who.alignment=HORIZONTAL_ALIGNMENT_LEFT
		who.flat=true
		who.clip_text=true
		who.tooltip_text=doing
	if orders_only:
		if tid<0:
			_trader_line(line,sim,func(id: int): command.emit({"cmd":"jobs","action":"route_trader","route":rid,"trader":id}))
		Kit.button(line,"",func(): command.emit({"cmd":"jobs","action":"route_remove","route":rid}),false,Kit.texture("close"),48).name="Remove"
		return
	var path:=Kit.flow(line,6)
	path.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	path.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	var stops: Array=nb.village_stops(route)
	for i in range(stops.size()):
		if i>0:
			Kit.label(path,"→",18,Kit.QUIET)
			Kit.label(path,nb.stop_name(str(stops[i]["village"])),16,Kit.TITLE)
		for e in stops[i]["unload"]:
			_good_picture(path,str(e["good"])).name="Sells_"+str(e["good"])
		if not (stops[i]["load"] as Array).is_empty():
			Kit.label(path,"→",18,Kit.QUIET)
		for e in stops[i]["load"]:
			_good_picture(path,str(e["good"])).name="Buys_"+str(e["good"])
	var shown: Dictionary=nb.route_report(rid)
	var net:=int(shown["coins"]) if int(shown["trips"])>0 else int(estimate["net"])
	Kit.coins(line,"%+d" % net,Kit.COIN if net>=0 else Kit.WARN,18).name="Net"
	Kit.button(line,"Edit",func():_edit(route),false,null,64)
	if tid<0:
		_trader_line(box,sim,func(id: int): command.emit({"cmd":"jobs","action":"route_trader","route":rid,"trader":id}))
	elif problem!="":
		Kit.amount(box,Kit.texture("triangle-alert"),problem,Kit.WARN,15,18,Kit.WARN).name="Problem"
	for st in stops:
		var danger:=route_danger(sim,str(st["village"])) if nb.is_valley(str(st["village"])) else ""
		if danger!="":
			Kit.amount(box,Kit.texture("triangle-alert"),"Danger on the road: %s" % danger,Kit.WARN,15,18,Kit.WARN).name="Danger"
			break

## The good and its name under it.
static func _good_picture(parent: Control,good: String) -> VBoxContainer:
	var box:=Kit.column(parent,0)
	box.size_flags_horizontal=Control.SIZE_FILL
	Kit.picture(box,Kit.good_texture(good),24).size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	Kit.label(box,Kit.words(good),15,Kit.QUIET).name="Name"
	return box

## No Trader yet: one button that fixes it, whoever is free.
func _trader_line(parent: Control,sim,choose: Callable) -> void:
	var free:=_free_trader(sim,-1)
	if free>=0:
		Kit.button(parent,"Send %s" % _who(sim,free),func(): choose.call(free),true,load("res://assets/ui/icons/roles/trader.svg")).name="SendTrader"
		return
	var pick:=_next_recruit(sim)
	var b:=Kit.button(parent,"Make %s a Trader" % _who(sim,pick) if pick>=0 else "No one is free to trade",func():
		command.emit({"cmd":"faction","action":"assign","id":pick,"value":"trader","quantity":1})
		choose.call(pick),true,load("res://assets/ui/icons/roles/trader.svg"))
	b.name="MakeTrader"
	b.disabled=pick<0

## Someone healthy to turn into a Trader: a person without a job first, then a Gatherer.
static func _next_recruit(sim) -> int:
	for job in ["unassigned","gatherer"]:
		for w in sim.workers:
			if w.health_status=="healthy" and w.workplace=="" and Roles.job_of(w.requested_role)==job:
				return w.recruit_id
	return -1

static func _traders(sim,route_id: int) -> Array:
	var out: Array=[]
	for w in sim.workers:
		if Roles.job_of(w.requested_role)=="trader" and w.health_status=="healthy":
			var other: Dictionary=sim.neighbors.route_of(w.recruit_id)
			if other.is_empty() or int(other["id"])==route_id:
				out.append(w.recruit_id)
	return out

static func _free_trader(sim,route_id: int) -> int:
	var free:=_traders(sim,route_id)
	return int(free[0]) if not free.is_empty() else -1

func _change(edit: Callable) -> void:
	edit.call()
	say("")
	_key=""

func _build_editor(sim,nb,preview: Dictionary) -> void:
	Kit.clear(editor_box)
	Kit.clear(footer)
	footer.visible=draft!=null
	floor_stepper=null
	if draft==null:
		return
	var open: Array=Draft.opened_villages(nb)
	var head:=Kit.row(editor_box)
	Kit.label(head,"New trade" if draft.route_id<0 else "Change trade",20,Kit.TITLE)
	Kit.space(head)
	Kit.button(head,"Cancel",_cancel,false,null,84)
	# 1. Where to.
	var places:=Kit.flow(editor_box)
	places.name="Villages"
	for id in open:
		var village:=str(id)
		var t:=Kit.tile(places,Kit.texture("house"),str(nb.def(village).get("name",nb.stop_name(village))),draft.villages[0]==village,func():
			_change(func(): draft.set_village(0,village,nb,_kinds)))
		t.name="Village_"+village
	for i in range(draft.villages.size()):
		if i>0:
			Kit.label(editor_box,"Then %s" % nb.stop_name(draft.villages[i]),18,Kit.TITLE)
		_goods(sim,nb,i)
	# 2. What it brings, or the one thing that holds it back.
	var result:=Kit.row(footer)
	result.name="Result"
	var problem:=str(preview.get("problem",""))
	var idle:=int(preview.get("sold",0))+int(preview.get("bought",0))==0
	if not idle:
		Kit.coins(result,"%+d a trip" % int(preview["net"]),Kit.COIN if int(preview["net"])>=0 else Kit.WARN,19)
	if problem!="" and draft.trades_something():
		Kit.label(result,problem,16,Kit.WARN,true)
	var tid: int=draft.trader
	if tid<0 and draft.trades_something():
		_trader_line(footer,sim,func(id: int): _change(func(): draft.trader=id))
	# 3. Go.
	var go:=Kit.row(footer)
	result.visible=draft.trades_something()
	var caption:="Start trading" if draft.route_id<0 else "Save"
	var start:=Kit.button(go,caption if draft.trades_something() else "Pick something to sell or buy",_save,true)
	start.name="Save"
	start.disabled=not draft.trades_something()
	if draft.route_id>=0:
		var rid: int=draft.route_id
		Kit.button(go,"Stop this trade",func():
			command.emit({"cmd":"jobs","action":"route_remove","route":rid})
			_cancel()).name="Remove"
	var more:=Kit.button(editor_box,"Less ▴" if more_open else "More ▾",func(): _change(func(): more_open=not more_open))
	more.name="More"
	more.flat=true
	if more_open:
		_build_more(sim,nb,open)

## The two choices at a village: what it buys from you, what it sells to you, with today's price each.
func _goods(sim,nb,index: int) -> void:
	var village: String=draft.villages[index]
	var slot: Dictionary=draft.slots[index]
	for side in ["sell","buy"]:
		var goods: Array=(Draft.sells_to(nb,village,_kinds) if side=="sell" else Draft.buys_from(nb,village,_kinds)).filter(func(g): return g!="")
		if goods.is_empty():
			continue
		Kit.label(editor_box,"Sell" if side=="sell" else "Buy",17,Kit.QUIET)
		var tiles:=Kit.flow(editor_box)
		tiles.name="%s_%d" % [side.capitalize(),index]
		for g in goods:
			var good:=str(g)
			var price:=""
			var band:="fair"
			if nb.is_valley(village):
				price=str(nb.sell_price(village,good) if side=="sell" else nb.buy_price(village,good))
				band=nb.sell_word(village,good) if side=="sell" else nb.buy_word(village,good)
			# Green is a good deal for you: they pay a high price, or ask a cheap one.
			var deal: Color=Kit.GOOD if band==("high" if side=="sell" else "cheap") else (Kit.WARN if band==("cheap" if side=="sell" else "high") else Kit.COIN)
			var t:=Kit.tile(tiles,Kit.good_texture(good),Kit.words(good),str(slot[side])==good,func():
				_change(func(): draft.call("pick_"+side,index,good)),price,deal)
			t.name="%s_%s" % [side.capitalize(),good]
		if side=="sell" and str(slot["sell"])!="" and str(slot["sell"])==draft.home_good:
			_step(editor_box,"Keep at home",draft.home_floor,draft.home_good,func(d): draft.home_floor=clampi(draft.home_floor+d*5,0,9999)).name="KeepHome"
		if side=="buy" and str(slot["buy"])!="":
			_step(editor_box,"Buy until home has",int(slot["until"]),str(slot["buy"]),func(d): slot["until"]=clampi(int(slot["until"])+d*5,0,9999)).name="BuyUntil"

func _step(parent: Control,caption: String,value: int,good: String,change: Callable) -> HBoxContainer:
	var line:=Kit.row(parent)
	if good!="":
		Kit.picture(line,Kit.good_texture(good),22)
	Kit.label(line,caption,16)
	Kit.space(line)
	var stepper=Stepper.new()
	line.add_child(stepper)
	stepper.set_value(str(value),value>0)
	stepper.stepped.connect(func(d): _change(func(): change.call(d)))
	return line

## The fine settings, out of the way: second village, price, coins to keep, which Trader.
func _build_more(sim,nb,open: Array) -> void:
	var box:=Kit.card(editor_box,8)
	box.name="MoreBox"
	if nb.max_village_stops()>=2 and open.size()>1:
		Kit.label(box,"Second village",16,Kit.QUIET)
		var second: String=draft.villages[1] if draft.villages.size()>1 else ""
		var tiles:=Kit.flow(box)
		tiles.name="Second"
		for id in open:
			var village:=str(id)
			if village==draft.villages[0]:
				continue
			Kit.tile(tiles,Kit.texture("house"),nb.stop_name(village),second==village,func():
				_change(func(): draft.set_village(1,"" if second==village else village,nb,_kinds))).name="Village_"+village
	var seen:={}
	for slot in draft.slots:
		for side in ["sell","buy"]:
			var good:=str(slot[side])
			if good!="" and not seen.has(good):
				seen[good]=true
				_rule_row(box,sim,side,good)
	var traders:=_traders(sim,draft.route_id)
	if traders.size()>1:
		Kit.button(box,"Trader: %s" % (_who(sim,draft.trader) if draft.trader>=0 else "none"),func():
			_change(func(): draft.trader=Draft.cycle(traders,draft.trader)),false,load("res://assets/ui/icons/roles/trader.svg")).name="PickTrader"
	var line:=Kit.row(box)
	Kit.picture(line,Kit.texture("coins"),22,Kit.COIN)
	Kit.label(line,"Never spend below",16)
	Kit.space(line)
	floor_stepper=Stepper.new()
	line.add_child(floor_stepper)
	floor_stepper.set_value(str(_floor),_floor>0)
	floor_stepper.stepped.connect(_step_floor)

## [planks] Sell at: [Any price] [Fair] [High] (per good: every trade).
func _rule_row(parent: Control,sim,side: String,good: String) -> void:
	var post=sim.trade_post
	var words: Dictionary=SELL_WORDS if side=="sell" else BUY_WORDS
	var line:=Kit.row(parent,6)
	line.name="Rule_%s_%s" % [side,good]
	Kit.picture(line,Kit.good_texture(good),24)
	var current:=current_rule(post,side,good)
	for rule in words:
		var b:=Kit.button(line,str(words[rule]),func():
			_key=""
			command.emit(rule_command(post,side,good,rule)))
		b.toggle_mode=true
		b.set_pressed_no_signal(rule==current)
