extends CanvasLayer
## Trade in two taps (owner, 2026-12-22: "Trading is not easy to do at all"). One page:
##  * your coins, and how many people trade for you (- 1 +);
##  * the stall, while the hero stands at a village (neighbor_panel.gd);
##  * Sell: a picture for every good some village buys, with how much you have and the best price. Tap it and it is
##    sold from now on; one row under the pictures says how much to keep. Tap again to stop;
##  * Buy: the same, with how much you want to have;
##  * one card per village with its big order: Accept, and the town makes and brings it.
## Who goes where with what is worked out by the town (sim_dealer.gd). Before any trade: the one next step.
## A view only: every change is one sim command (`deal`, `order`, market floor).
const Roles = preload("res://scripts/core/roles.gd")
const Trader = preload("res://scripts/sim/sim_trader.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const TouchSizes=preload("res://scripts/ui/touch_sizes.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const StallView = preload("res://scripts/ui/neighbor_panel.gd")
const FLOOR_STEP := 5
const TRADER_ICON := "res://assets/ui/icons/roles/trader.svg"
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
var header: HBoxContainer
var coins_label: Label
var crew_box: HBoxContainer
var crew_stepper
var start_box: VBoxContainer
var sell_box: VBoxContainer
var buy_box: VBoxContainer
## The people on the road, and one card per village with its order.
var people_box: VBoxContainer
var orders_box: VBoxContainer
var message: Label
var _sim
var _view: Dictionary = {}
var _key := ""
## Goods the town has none of wait behind one button.
var _show_all := false

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Kit.bare(panel)
	scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col:=Kit.column(scroll,10)
	header=Kit.row(col,8)
	header.name="TradeHeader"
	coins_label=Kit.coins(header,"0",Kit.COIN,22).get_child(1)
	Kit.space(header)
	crew_box=Kit.row(header,6)
	crew_box.name="Crew"
	Kit.amount(crew_box,load(TRADER_ICON),"Traders",Kit.TEXT,16)
	crew_stepper=Stepper.new()
	crew_box.add_child(crew_stepper)
	crew_stepper.stepped.connect(func(d): _deal({"action":"crew","value":maxi(0,int(_view.get("traders",0))+d)}))
	message=Kit.label(col,"",16,Kit.WARN,true)
	message.hide()
	stall_view=StallView.new()
	col.add_child(stall_view)
	stall_view.trade.connect(func(action: String,id: String,good: String,qty: int): stall_trade.emit(action,id,good,qty))
	stall_view.order_command.connect(func(cmd: Dictionary): command.emit(cmd))
	stall_view.order_steps=func(card: Control,id: String,view: Dictionary): _order_steps(card,_sim,id,view)
	start_box=Kit.column(col)
	sell_box=Kit.column(col,6)
	sell_box.name="Sell"
	buy_box=Kit.column(col,6)
	buy_box.name="Buy"
	people_box=Kit.column(col,4)
	people_box.name="People"
	orders_box=Kit.column(col,8)
	orders_box.name="Orders"
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

func _who(sim,id: int) -> String:
	var w=sim.workers[id]
	return w.person_name if w.person_name!="" else "Trader %d" % (id+1)

func say(text: String) -> void:
	message.text=text
	message.visible=text!=""

func _deal(more: Dictionary) -> void:
	command.emit({"cmd":"deal"}.merged(more))

# --- drawing -------------------------------------------------------------------------------------
func refresh(world,show_panel: bool) -> void:
	if panel.visible and not show_panel:
		say("") # an old answer is no news when the sheet opens again
		_show_all=false
	elif show_panel and not panel.visible:
		scroll.set_deferred("scroll_vertical",0)
	panel.visible=show_panel
	if not show_panel:
		stall_view.refresh({})
		return
	var sim=world.sim
	var nb=sim.neighbors
	_sim=sim
	stall_view.refresh(nb.stall_snapshot(),sim)
	_view=sim.dealer.view()
	for side in ["sell","buy"]:
		_view[side]=_view[side].filter(func(row): return row["on"] or ReleaseGate.good_shown(sim,row["good"]))
	var orders:={}
	for id in _view["villages"]:
		orders[id]=sim.village_orders.view(id)
	var road:=[]
	for w in sim.dealer.traders():
		road.append([w.recruit_id,Trader.status(w,sim),w.cargo_kind if w.cargo>0 else "",w.cargo])
	var building: bool=sim.settlement.sites.any(func(site): return site["kind"]=="trading_post")
	var key:=str([_view,orders,road,building,stall_view.visible,stall_view.shown_id,_show_all,sim.trade_post.coin_floor,nb.friendship])
	if key==_key:
		return
	_key=key
	coins_label.text=str(int(_view["coins"]))
	var slots:=int(_view["slots"])
	var ready: bool=slots>0 and not (_view["villages"] as Array).is_empty()
	crew_box.visible=ready
	crew_stepper.set_value(str(int(_view["traders"])),int(_view["traders"])>0,int(_view["traders"])<slots)
	_build_start(slots,building)
	_build_side(sell_box,"sell",ready)
	_build_side(buy_box,"buy",ready)
	_build_people(sim,road if ready else [])
	_build_orders(sim,orders)
	TouchSizes.apply(panel,world.text_scale())

## Before the first trade: the one next step, with a button that does it.
func _build_start(slots: int,building: bool) -> void:
	Kit.clear(start_box)
	if slots>0:
		return
	var card:=Kit.card(start_box)
	var line:=Kit.row(card)
	Kit.picture(line,load("res://assets/ui/thumbs/trading_post.png"),44)
	Kit.label(line,"The Trading post is being built" if building else "A Trading post finds a village and sends people there to sell and buy for you",16,Kit.TEXT,true)
	if not building:
		Kit.button(card,"Build a Trading post",func(): open_post.emit(),true)
		if (_view["villages"] as Array).is_empty():
			Kit.button(card,"Or walk to a village",func(): open_map.emit()).flat=true

## The pictures of one side, and a row for each chosen good.
func _build_side(box: VBoxContainer,side: String,ready: bool) -> void:
	Kit.clear(box)
	box.visible=ready
	if not ready:
		return
	var selling:=side=="sell"
	Kit.label(box,"Tap to sell" if selling else "Tap to buy",17,Kit.QUIET)
	var tiles:=Kit.flow(box)
	tiles.name="Tiles"
	var hidden:=0
	for row in _view[side]:
		if selling and int(row["have"])==0 and not row["on"] and not _show_all:
			hidden+=1
			continue
		_tile(tiles,side,row)
	if hidden>0:
		var more:=Kit.tile(tiles,Kit.texture("plus"),"%d more" % hidden,false,func():
			_show_all=true
			_key="")
		more.name="MoreGoods"
		more.custom_minimum_size=Vector2(100,90)
	for row in _view[side]:
		if row["on"]:
			_amount_row(box,side,row)

## [picture] Planks / 12 at home, 8 coins. Gold frame: chosen.
func _tile(tiles: Control,side: String,row: Dictionary) -> void:
	var good:=str(row["good"])
	var t:=Kit.tile(tiles,Kit.good_texture(good),Kit.words(good),row["on"],func():
		_deal({"action":"good","good":good,"side":"" if row["on"] else side}))
	t.name=good
	t.custom_minimum_size=Vector2(100,90)
	var line:=Kit.row(t.get_child(0),8)
	line.alignment=BoxContainer.ALIGNMENT_CENTER
	Kit.amount(line,Kit.texture("package"),str(int(row["have"])),Kit.TEXT if int(row["have"])>0 else Kit.QUIET,15,16,Kit.QUIET).name="Have"
	Kit.coins(line,str(int(row["price"])),StallView.deal(str(row["deal"]),side=="sell"),15).name="Price"
	# Wide enough for the name at the largest text.
	var words: Control=t.get_child(0)
	words.minimum_size_changed.connect(func(): t.custom_minimum_size.x=maxf(100,words.get_combined_minimum_size().x+8))

## [planks] Keep 5 / [metal] Until we have 10, with - and +.
func _amount_row(box: Control,side: String,row: Dictionary) -> void:
	var good:=str(row["good"])
	var line:=Kit.row(box,6)
	line.name="Amount_"+good
	Kit.picture(line,Kit.good_texture(good),24)
	Kit.label(line,"Sell %s, keep" % good.replace("_"," ") if side=="sell" else "Buy %s until we have" % good.replace("_"," "),16)
	Kit.space(line)
	var stepper=Stepper.new()
	line.add_child(stepper)
	var at:=int(row["at"])
	stepper.set_value(str(at),at>(0 if side=="sell" else 5))
	stepper.stepped.connect(func(d): _deal({"action":"good","good":good,"side":side,"at":maxi(0,at+d*5)}))

## Who is on the road with what; a tap shows them in the world. And the coins never spent.
func _build_people(sim,road: Array) -> void:
	Kit.clear(people_box)
	people_box.visible=not road.is_empty()
	for row in road:
		var id:=int(row[0])
		var line:=Kit.row(people_box,8)
		var b:=Kit.button(line,"%s · %s" % [_who(sim,id),row[1]],func(): show_trader.emit(id),false,load(TRADER_ICON))
		b.name="Trader_%d" % id
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.flat=true
		b.clip_text=true
		if int(row[3])>0:
			Kit.good_amount(line,str(row[2]),str(int(row[3])),Kit.TEXT,16)
	if (_view["buy"] as Array).any(func(row): return row["on"]) and not road.is_empty():
		var line:=Kit.row(people_box,6)
		line.name="Floor"
		Kit.picture(line,Kit.texture("coins"),22,Kit.COIN)
		Kit.label(line,"Always keep",16)
		Kit.space(line)
		var stepper=Stepper.new()
		line.add_child(stepper)
		var at:=int(sim.trade_post.coin_floor)
		stepper.set_value(str(at),at>0)
		stepper.stepped.connect(func(d): command.emit({"cmd":"market","action":"floor","value":maxi(0,at+d*FLOOR_STEP)}))

## One card per village: its order. The stall section above already stands for the village the hero is at.
func _build_orders(sim,orders: Dictionary) -> void:
	Kit.clear(orders_box)
	for id in orders:
		if stall_view.visible and stall_view.shown_id==id:
			continue
		var card:=Kit.card(orders_box,6)
		card.name="Card_"+str(id)
		var top:=Kit.row(card,8)
		Kit.label(top,"%s wants" % sim.neighbors.stop_name(id) if not orders[id].is_empty() else sim.neighbors.stop_name(id),18,Kit.TITLE).name="VillageName"
		Kit.space(top)
		Kit.hearts(top,sim.neighbors.friend_level(id)+1)
		# Friends fight for you: the reason to trade when a wave is coming.
		var help: Dictionary=StallView.defence(sim,id)
		if not help.is_empty():
			Kit.amount(card,Kit.texture(str(help["icon"])),str(help["text"]),Kit.GOOD if help["on"] else Kit.QUIET,15,18,Kit.GOOD if help["on"] else Kit.QUIET).name="Fighters"
		if orders[id].is_empty():
			continue
		order_choice(card,sim,orders[id],func(): command.emit({"cmd":"order","action":"pick","id":id}))
		_order_steps(card,sim,id,orders[id])
	if not _view["all"] and int(_view["slots"])>0:
		Kit.label(orders_box,"A bigger Trading post finds another village",15,Kit.QUIET,true).name="MoreVillages"

## Accept or pause, what happens now, and another order. Also the last row of the stall's order.
func _order_steps(card: Control,sim,id: String,view: Dictionary) -> void:
	var line:=Kit.row(card,8)
	line.name="OrderAction"
	if view["accepted"]:
		Kit.button(line,"Pause",func(): command.emit({"cmd":"order","action":"accept","id":id,"on":false}),false,null,84).name="Pause"
		_order_status(line,sim,view)
	else:
		Kit.button(line,"Accept",func(): _deal({"action":"order","id":id,"on":true}),true).name="Accept"
	var wait:=int(view["swap_in"])
	var swap:=Kit.button(line,str(wait) if wait>0 else "",func(): command.emit({"cmd":"order","action":"swap","id":id}),false,Kit.texture("refresh-cw"),64 if wait>0 else 48)
	swap.name="Swap"
	swap.tooltip_text="Another order"
	swap.disabled=wait>0

## The order row, and under it the second offer when there is one: the first has the gold frame, a tap on the
## other makes that one yours. Also used by the stall.
static func order_choice(parent: Control,sim,view: Dictionary,pick: Callable) -> void:
	var other: Dictionary=view.get("alt",{})
	if other.is_empty():
		order_row(parent,view)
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
		var inside:=order_row(b,offered)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,8)
		var fit:=func(): b.custom_minimum_size.y=maxf(54,inside.get_combined_minimum_size().y+16)
		inside.minimum_size_changed.connect(fit)
		fit.call()

## metal 4/10  tools 0/3  →  315 coins, as pictures; a thin bar under each good.
static func order_row(parent: Control,offered: Dictionary) -> HBoxContainer:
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
	Kit.coins(line,str(int(offered["coins"])),Kit.COIN,18).name="OrderCoins"
	return line

## What happens for an accepted order now; when something is in the way, the button that fixes it.
func _order_status(line: Control,sim,view: Dictionary) -> void:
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
		"send","make_trader":
			fix.call("Send a Trader",func(): _deal({"action":"order","id":str(view["id"]),"on":true}),trader_icon)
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
