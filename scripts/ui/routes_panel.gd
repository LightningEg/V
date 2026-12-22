extends CanvasLayer
## Trade (owner, 2026-12-22: "the menus are not simple at all, especially trading"). One sheet, pictures first:
##  * your coins and how many trades are running;
##  * the stall, while the hero stands at a village (neighbor_panel.gd);
##  * one card per trade: what goes out, where, what comes back, coins a trip, and the one thing that stops it;
##  * "New trade": tap a village, tap what to sell and what to buy, start. A free Trader is picked for you.
## The finer settings (second village, price, coins to keep, which Trader) sit behind More in the editor.
## A view only: every change is one sim command (`route_save`, `route_remove`, `route_trader`, market floor/rule).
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
## The stall's buttons (buy / sell / blueprint / request); the world runs the sim command.
signal stall_trade(action: String, id: String, good: String, qty: int)
## "Build a Trading post" / "Open the map": the world opens the tab.
signal open_post
signal open_map
var panel: PanelContainer
var scroll: ScrollContainer
var stall_view: StallView
var header: HBoxContainer
var coins_label: Label
var routes_label: Label
var start_box: VBoxContainer
var requests_box: VBoxContainer
var routes_box: VBoxContainer
var editor_box: VBoxContainer
## What the draft trade brings and its Start button: always on screen under the choices.
var footer: VBoxContainer
var new_button: Button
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
	routes_label=Kit.amount(header,load("res://assets/ui/icons/tabs/trade.svg"),"",Kit.QUIET,16).get_child(1)
	message=Kit.label(col,"",16,Kit.WARN,true)
	message.hide()
	stall_view=StallView.new()
	col.add_child(stall_view)
	stall_view.trade.connect(func(action: String,id: String,good: String,qty: int): stall_trade.emit(action,id,good,qty))
	start_box=Kit.column(col)
	routes_box=Kit.column(col,8)
	new_button=Kit.button(col,"New trade",_new_route,true,Kit.texture("plus"))
	requests_box=Kit.column(col,8)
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

func _new_route() -> void:
	var fresh=Draft.fresh(_nb,_kinds)
	if fresh.villages.is_empty():
		say("Visit a village first.")
		return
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
	panel.visible=show_panel
	if not show_panel:
		stall_view.refresh({})
		return
	var sim=world.sim
	var nb=sim.neighbors
	_nb=nb
	_kinds=sim.inventory.KINDS
	stall_view.refresh(nb.stall_snapshot())
	stall_view.visible=stall_view.visible and draft==null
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
	var key:=str([crew,nb.routes,estimates,status,preview,draft.to_route() if draft!=null else null,draft.trader if draft!=null else -1,more_open,sim.settlement.revision,nb.requests,nb.friendship,sim.trade_post.lists,_floor,slots,prices,nb.routes.map(func(r): return nb.route_report(int(r["id"]))),Draft.opened_villages(nb)])
	if key==_key:
		return
	_key=key
	var listing: bool=draft==null
	start_box.visible=listing
	routes_box.visible=listing
	requests_box.visible=listing
	editor_box.visible=not listing
	header.visible=listing
	_build_start(nb,slots)
	_build_cards(sim,nb,estimates,status)
	_build_requests(nb)
	new_button.visible=listing and slots>0 and not Draft.opened_villages(nb).is_empty() and nb.trade_routes_used()<slots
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

## "Greenrow wants 10 planks → 30 coins, 40 friendship" as pictures.
func _build_requests(nb) -> void:
	Kit.clear(requests_box)
	for id in nb.order:
		if not (nb.opened(id) and nb.requests.has(id) and nb.is_valley(id)):
			continue
		if stall_view.visible and stall_view.shown_id==id:
			continue
		var req: Dictionary=nb.requests[id]
		var reward: Dictionary=nb.request_reward(id)
		var card:=Kit.card(requests_box,4)
		card.name="Request_"+str(id)
		var line:=Kit.flow(card,8)
		Kit.label(line,"%s wants" % nb.def(id)["name"],16)
		Kit.amount(line,Kit.good_texture(str(req["good"])),str(int(req["qty"])))
		Kit.label(line,"→",16,Kit.QUIET)
		Kit.coins(line,"+%d" % int(reward["coins"]))
		Kit.amount(line,Kit.texture("heart"),"+%d" % int(reward["friendship"]),Kit.HEART,17,18,Kit.HEART)

## One trade as pictures: home → goods out → village → goods back, coins a trip, and what stops it.
func _build_cards(sim,nb,estimates: Dictionary,status: Dictionary) -> void:
	Kit.clear(routes_box)
	for route in nb.routes:
		var rid: int=int(route["id"])
		var tid: int=int(route["trader_id"])
		var estimate: Dictionary=estimates[rid]
		var card:=Kit.card(routes_box,6)
		card.name="Trade_%d" % rid
		var top:=Kit.row(card,8)
		var path:=Kit.flow(top,6)
		path.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		path.size_flags_vertical=Control.SIZE_SHRINK_CENTER
		for st in nb.village_stops(route):
			for e in st["unload"]:
				Kit.picture(path,Kit.good_texture(str(e["good"])),26).name="Sells_"+str(e["good"])
			Kit.label(path,"→",18,Kit.QUIET)
			Kit.label(path,nb.stop_name(str(st["village"])),18,Kit.TITLE)
			for e in st["load"]:
				Kit.label(path,"→",18,Kit.QUIET)
				Kit.picture(path,Kit.good_texture(str(e["good"])),26).name="Buys_"+str(e["good"])
		var shown: Dictionary=nb.route_report(rid)
		var net:=int(shown["coins"]) if int(shown["trips"])>0 else int(estimate["net"])
		Kit.coins(top,"%+d" % net,Kit.COIN if net>=0 else Kit.WARN,18).name="Net"
		Kit.button(top,"Edit",func():_edit(route),false,null,64)
		if tid<0:
			_trader_line(card,sim,func(id: int): command.emit({"cmd":"jobs","action":"route_trader","route":rid,"trader":id}))
		else:
			var problem:=str(estimate["problem"]) if sim.workers[tid].trade_leg.is_empty() else ""
			var doing:=Kit.button(card,"%s · %s" % [_who(sim,tid),problem if problem!="" else str(status[rid])],func(): show_trader.emit(tid),false,load("res://assets/ui/icons/roles/trader.svg"))
			doing.name="Trader"
			doing.alignment=HORIZONTAL_ALIGNMENT_LEFT
			doing.flat=true
			doing.clip_text=true
			if problem!="":
				doing.add_theme_color_override("font_color",Kit.WARN)
		for st in nb.village_stops(route):
			var danger:=route_danger(sim,str(st["village"])) if nb.is_valley(str(st["village"])) else ""
			if danger!="":
				Kit.amount(card,Kit.texture("triangle-alert"),"Danger on the road: %s" % danger,Kit.WARN,15,18,Kit.WARN).name="Danger"
				break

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
