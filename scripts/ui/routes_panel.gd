extends CanvasLayer
## Trade by itself (owner, 2026-12-23: "I just build trading post, set how many traders", 2026-12-28: "buy at any point
## this item when it is below this level of number and also matches this price range or better"). One page:
##  * your coins, how many people trade for you (- 1 +), what trading brought today and what they do now;
##  * the stall, while the hero stands at a village (neighbor_panel.gd);
##  * Goods: one bar for each, with its two rules and the prices of all villages (trade_goods.gd);
##  * Villages: the roads, and one card per village with its big order: Accept, and the town makes and brings it;
##  * once there is a second city, the convoy between the two (convoy_view.gd).
## Who goes where with what is worked out by the town (sim_dealer.gd). Before any trade: the one next step.
## A view only: every change is one sim command (`deal`, `order`, market floor).
const Art = preload("res://scripts/ui/art.gd")
const Roles = preload("res://scripts/core/roles.gd")
const ReleaseGate = preload("res://scripts/core/release_gate.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const TouchSizes=preload("res://scripts/ui/touch_sizes.gd")
const Kit = preload("res://scripts/ui/kit.gd")
const RoadCard = preload("res://scripts/ui/road_card.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const StallView = preload("res://scripts/ui/neighbor_panel.gd")
const ConvoyView = preload("res://scripts/ui/convoy_view.gd")
const TRADER_ICON := "res://assets/ui/icons/color/trader.svg"
const TradeGoods = preload("res://scripts/ui/trade_goods.gd")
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
## The cart between the two cities (convoy_view.gd), once there are two.
var convoy_view: ConvoyView
## Goods and their two rules (trade_goods.gd) on the first tab, roads and orders of the villages on the second.
var goods_box: TradeGoods
var tabs: HBoxContainer
var tab := "goods"
## The people on the road, and one card per village with its order.
var people_box: VBoxContainer
## One line per town: how dangerous the road is, what it pays, and how many Guards walk it (also on the Map).
var roads_box: VBoxContainer
var orders_box: VBoxContainer
var message: Label
var _sim
var _view: Dictionary = {}
var _key := ""

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Kit.bare(panel)
	scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone=12 # a tap that trembles is still a tap
	panel.add_child(scroll)
	var col:=Kit.column(scroll,10)
	header=Kit.row(col,8)
	header.name="TradeHeader"
	coins_label=Kit.coins(header,"0",Kit.COIN,24).get_child(1)
	Kit.head(coins_label,24,Kit.COIN)
	Kit.space(header)
	crew_box=Kit.row(header,6)
	crew_box.name="Crew"
	Kit.amount(crew_box,Art.of(TRADER_ICON),"Traders",Kit.TEXT,17,34)
	crew_stepper=Stepper.new()
	crew_box.add_child(crew_stepper)
	crew_stepper.stepped.connect(func(d): _deal({"action":"crew","value":maxi(0,int(_view.get("traders",0))+d)}))
	crew_stepper.value_label.custom_minimum_size.x=44
	people_box=Kit.column(col,4)
	people_box.name="People"
	message=Kit.label(col,"",16,Kit.WARN,true)
	message.hide()
	stall_view=StallView.new()
	col.add_child(stall_view)
	stall_view.trade.connect(func(action: String,id: String,good: String,qty: int): stall_trade.emit(action,id,good,qty))
	stall_view.order_command.connect(func(cmd: Dictionary): command.emit(cmd))
	stall_view.order_steps=func(card: Control,id: String,view: Dictionary): _order_steps(card,_sim,id,view)
	start_box=Kit.column(col)
	convoy_view=ConvoyView.new()
	col.add_child(convoy_view)
	convoy_view.send.connect(func(city: String,good: String,keep: int): command.emit({"cmd":"city","action":"send","city":city,"good":good,"keep":keep}))
	convoy_view.auto.connect(func(good: String): command.emit({"cmd":"city","action":"auto","good":good}))
	convoy_view.turned.connect(func(): _key="")
	tabs=Kit.track(col)
	tabs.name="Tabs"
	for row in [["goods","Goods"],["villages","Villages"]]:
		var b:=Kit.button(tabs,row[1],func():
			tab=row[0]
			_key="")
		b.name="Tab_"+row[0]
		b.toggle_mode=true
		Kit.tab(b)
	goods_box=TradeGoods.new()
	goods_box.name="Goods"
	goods_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	goods_box.add_theme_constant_override("separation",8)
	col.add_child(goods_box)
	goods_box.command.connect(func(cmd: Dictionary): command.emit(cmd))
	goods_box.changed.connect(func(): _key="")
	roads_box=Kit.column(col,4)
	roads_box.name="Roads"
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
		goods_box.forget()
		convoy_view.forget()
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
	var goods: Dictionary=goods_box.facts(sim)
	var orders:={}
	for id in _view["villages"]:
		orders[id]=sim.village_orders.view(id)
	var road:=[]
	for w in sim.dealer.traders():
		road.append([w.recruit_id,_doing(w,sim),w.cargo_kind if w.cargo>0 else "",w.cargo])
	var ways: Array=sim.roads.view()
	var at_home: Dictionary=sim.home.view()
	var building: bool=sim.settlement.sites.any(func(site): return site["kind"]=="trading_post")
	var key:=str([_view,orders,road,ways,at_home,building,stall_view.visible,stall_view.shown_id,goods,tab,nb.friendship,ConvoyView.key(sim)])
	# Never under a finger: the button it is on would be gone, and with it the tap or the scrolling.
	if key==_key or (_key!="" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		return
	_key=key
	coins_label.text=str(int(_view["coins"]))
	var slots:=int(_view["slots"])
	var ready: bool=slots>0 and not (_view["villages"] as Array).is_empty()
	crew_box.visible=ready
	crew_stepper.set_value("%d/%d" % [int(_view["traders"]),slots],int(_view["traders"])>0,_view["more"])
	_build_start(slots,building)
	convoy_view.build(sim)
	tabs.get_parent().visible=ready
	for b in tabs.get_children():
		b.set_pressed_no_signal(b.name=="Tab_"+tab)
	goods_box.visible=ready and tab=="goods"
	if goods_box.visible:
		goods_box.show_facts(goods)
	_build_people(sim,road if ready else [])
	_build_roads(ways if ready else [])
	_build_orders(sim,orders)
	roads_box.visible=ready and tab=="villages"
	orders_box.visible=not ready or tab=="villages"
	TouchSizes.apply(panel,world.text_scale())

## Before the first trade: the one next step, with a button that does it.
func _build_start(slots: int,building: bool) -> void:
	Kit.clear(start_box)
	if slots>0 or _sim.settlement.land.never("trading_post"): # beyond the pass nobody trades but the convoy
		return
	var card:=Kit.card(start_box)
	var line:=Kit.row(card)
	Kit.picture(line,Art.of("res://assets/ui/thumbs/trading_post.png"),72)
	Kit.label(line,"The Trading post is being built" if building else "A Trading post finds a village and sends people there to sell and buy for you",16,Kit.TEXT,true)
	if not building:
		Kit.button(card,"Build a Trading post",func(): open_post.emit(),true)
		if (_view["villages"] as Array).is_empty():
			Kit.button(card,"Or walk to a village",func(): open_map.emit()).flat=true

## What trading brought today, and who is on the road with what; a tap shows them in the world.
func _build_people(sim,road: Array) -> void:
	Kit.clear(people_box)
	people_box.visible=not road.is_empty()
	var today: Dictionary=_view["today"]
	if not today["goods"].is_empty():
		var line:=Kit.flow(people_box,10)
		line.name="Today"
		Kit.label(line,"Today",16,Kit.QUIET)
		Kit.coins(line,"%+d" % int(today["coins"]),Kit.GOOD if int(today["coins"])>=0 else Kit.COIN,16).name="TodayCoins"
		for good in today["goods"]:
			Kit.amount(line,Kit.good_texture(good),"%+d" % int(today["goods"][good]),Kit.TEXT,16,20)
	var chips:=Kit.flow(people_box,6)
	for row in road:
		var id:=int(row[0])
		var b:=Kit.button(chips,"",func(): show_trader.emit(id))
		b.name="Trader_%d" % id
		b.mouse_filter=Control.MOUSE_FILTER_PASS
		var inside:=Kit.row(b,6)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,8)
		Kit.picture(inside,Art.of(TRADER_ICON),28)
		Kit.label(inside,"%s %s" % [_who(sim,id),row[1]],16).name="Doing"
		if int(row[3])>0:
			Kit.space(inside)
			Kit.amount(inside,Kit.good_texture(str(row[2])),str(int(row[3])),Kit.TEXT,16,24)
		var fit:=func(): b.custom_minimum_size=Vector2(maxf(228,inside.get_combined_minimum_size().x+16),48)
		inside.minimum_size_changed.connect(fit)
		fit.call()

func _build_roads(ways: Array) -> void:
	Kit.clear(roads_box)
	if not ways.is_empty():
		var at_home:=RoadCard.home(_sim)
		var top:=Kit.row(Kit.card(roads_box,4),8)
		top.name="AtHome"
		Kit.picture(top,Kit.texture(at_home["icon"]),26)
		Kit.label(top,str(at_home["text"]),15,Kit.TEXT,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for row in ways:
		var id:=str(row["id"])
		var box:=Kit.card(roads_box,4)
		var frame: PanelContainer=box.get_parent()
		frame.name="Road_"+id
		if row["closed"]:
			frame.add_theme_stylebox_override("panel",Kit.skin(Color("#ffe1d6"),Kit.BAD_FILL,14,2,8))
		var line:=Kit.row(box,6)
		var words:=Kit.column(line,0)
		words.alignment=BoxContainer.ALIGNMENT_CENTER
		Kit.title(words,str(row["name"]),18)
		var facts:=Kit.row(words,3)
		for i in int(row["danger"]):
			Kit.picture(facts,Kit.texture("skull"),20)
		if float(row["pay"])>1.0:
			Kit.space(facts).custom_minimum_size.x=4
			facts.get_child(-1).size_flags_horizontal=Control.SIZE_FILL
			Kit.coins(facts,"×%s" % str(row["pay"]),Kit.COIN,15)
		var loved: String=_sim.neighbors.eager_for(id)
		if loved!="" and _sim.neighbors.found(id): # it cannot get enough of that
			Kit.space(facts).custom_minimum_size.x=4
			facts.get_child(-1).size_flags_horizontal=Control.SIZE_FILL
			Kit.amount(facts,Kit.good_texture(loved),"+%d%%" % roundi((_sim.neighbors.eager_pay(id,loved)-1.0)*100.0),Kit.GOOD,15,22).name="Loved"
		if not row["short"]:
			Kit.space(facts).custom_minimum_size.x=4
			facts.get_child(-1).size_flags_horizontal=Control.SIZE_FILL
			Kit.amount(facts,Kit.texture("tower"),"%d%%" % RoadCard.percent(row),Kit.GOOD if int(row["kept"])==2 else Kit.QUIET,15,20).name="Watched"
		if row["closed"]:
			Kit.amount(line,Kit.texture("swords"),str(int(row["raiders"])),Kit.WARN,17,26).name="Raiders"
			for good in row["loot"]:
				Kit.amount(line,Kit.good_texture(good),str(int(row["loot"][good])),Kit.TEXT,16,20)
		# How well it is kept: the shield is pale without anybody, a word says the rest.
		Kit.picture(line,Kit.texture("shield"),30).modulate.a=[0.45,0.8,1.0][int(row["kept"])]
		var stepper=Stepper.new()
		stepper.name="Guards"
		line.add_child(stepper)
		stepper.value_label.custom_minimum_size.x=30
		stepper.set_value(str(int(row["guards"])),int(row["guards"])>0,row["more"])
		stepper.stepped.connect(func(d): command.emit({"cmd":"road","id":id,"guards":int(row["guards"])+d}))

## Where somebody who trades is now: "to Greenrow", "comes home", "at home".
static func _doing(w,sim) -> String:
	var leg: Dictionary=w.trade_leg
	match str(leg.get("phase","")):
		"load_home":
			return "packs"
		"village","away":
			return "to "+sim.neighbors.stop_name(str(leg["stops"][int(leg["stop"])]["village"]))
		"deposit":
			return "comes home"
	return "at home"

## One card per village: its order. The stall section above already stands for the village the hero is at.
func _build_orders(sim,orders: Dictionary) -> void:
	Kit.clear(orders_box)
	for id in orders:
		if stall_view.visible and stall_view.shown_id==id:
			continue
		var card:=Kit.card(orders_box,6)
		card.name="Card_"+str(id)
		var top:=Kit.row(card,8)
		Kit.title(top,"%s wants" % sim.neighbors.stop_name(id) if not orders[id].is_empty() else sim.neighbors.stop_name(id),20,Kit.TITLE).name="VillageName"
		Kit.space(top)
		Kit.friend(top,sim.neighbors.friend_view(id))
		# Friends fight for you: the reason to trade when a wave is coming.
		var help: Dictionary=StallView.defence(sim,id)
		if not help.is_empty():
			Kit.amount(card,Kit.texture(str(help["icon"])),str(help["text"]),Kit.GOOD if help["on"] else Kit.QUIET,15,18,Kit.GOOD if help["on"] else Kit.QUIET).name="Fighters"
		var love: String=StallView.loves(sim,id)
		if love!="":
			Kit.amount(card,Kit.good_texture(sim.neighbors.eager_for(id)),love,Kit.GOOD,15,22).name="Loves"
		var deal: String=StallView.swaps(sim,id)
		if deal!="":
			var line:=Kit.row(card,8)
			Kit.amount(line,Kit.good_texture(sim.neighbors.swap_of(id)["gives"]),deal,Kit.GOOD,15,22).name="Swap"
			Kit.space(line)
			if sim.dealer.swapping(id):
				Kit.label(line,"✓ On",15,Kit.GOOD)
			else:
				Kit.button(line,"Swap",func(): command.emit({"cmd":"deal","action":"swap","id":id}),false,null,84).name="StartSwap"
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
		Kit.button(line,"Accept",func(): _deal({"action":"order","id":id,"on":true}),view["lines"].all(func(l): return sim.inventory.stock_of(str(l["good"]))>=int(l["need"])-int(l["done"]))).name="Accept"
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
			b.add_theme_stylebox_override(state,Kit.skin(Kit.PICKED,Kit.PICKED_EDGE,14,3,8) if chosen else Kit.key(Kit.CARD,Kit.LIP,14,8))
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
		Kit.amount(box,Kit.good_texture(str(row["good"])),"%d/%d" % [done,need],Kit.GOOD if done>=need else Kit.TEXT,20,38)
		var bar:=ProgressBar.new()
		bar.show_percentage=false
		bar.max_value=need
		bar.value=done
		bar.custom_minimum_size.y=8
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background",Kit.skin(Kit.WELL,Kit.WELL,4,0,0))
		bar.add_theme_stylebox_override("fill",Kit.skin(Kit.FINE_FILL if done>=need else Kit.WARN_FILL,Kit.COIN,4,0,0))
		box.add_child(bar)
		Kit.label(box,Kit.words(str(row["good"])),15,Kit.QUIET).name="Name"
	Kit.label(line,"→",20,Kit.QUIET)
	Kit.coins(line,str(int(offered["coins"])),Kit.COIN,18).name="OrderCoins"
	return line

## What happens for an accepted order now; when something is in the way, the button that fixes it.
func _order_status(line: Control,sim,view: Dictionary) -> void:
	var state: Dictionary=view["status"]
	var trader_icon: Texture2D=Art.of("res://assets/ui/icons/color/trader.svg")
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
		"kept":
			words="Keeps %d here" % int(state["n"])
			art=Kit.good_texture(str(state["good"]))
		"limit":
			words="%s limit %d" % [Kit.words(str(state["good"])),int(state["n"])]
			art=Kit.good_texture(str(state["good"]))
		"skill":
			fix.call("Learn %s" % sim.skills.asks(str(state["skill"])),func(): open_skill.emit(str(state["skill"])),Kit.good_texture(str(state["good"])))
			return
		"upgrade":
			fix.call("%s: level %d" % [Kit.words(str(state["building"])),int(state["level"])] if int(state["level"])>1 else "Switch it on",func(): show_machine.emit(str(state["building"])),Kit.good_texture(str(state["good"])))
			return
		"build":
			fix.call("Build a %s" % Kit.words(str(state["building"])),func(): open_building.emit(str(state["building"])),Kit.good_texture(str(state["good"])))
			return
		_:
			words="Making it"
	var shown:=Kit.amount(line,art,words,Kit.TEXT,16,28)
	shown.name="OrderStatus"
	shown.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if str(state["kind"])=="limit":
		Kit.button(line,"Auto",func(): command.emit({"cmd":"jobs","action":"max_stock","good":str(state["good"]),"amount":-1}),true,null,72).name="Auto"
