extends CanvasLayer
## Trade by itself (owner, 2026-12-23: "I just build trading post, set how many traders, and when to buy or sell in
## terms of price fair or not"). One page:
##  * your coins, how many people trade for you (- 1 +), what trading brought today and what they do now;
##  * the stall, while the hero stands at a village (neighbor_panel.gd);
##  * one list of goods: picture, name, how much you have, and Sell / Buy with the present price. A lit one runs until
##    it is tapped again, and asks one thing more: any price, a fair or only a good one;
##  * one card per village with its big order: Accept, and the town makes and brings it;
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
const FLOOR_STEP := 5
const TRADER_ICON := "res://assets/ui/icons/color/trader.svg"
const WISHES := [["any","Any price"],["fair","Fair"],["good","Good only"]]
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
var goods_box: VBoxContainer
## The people on the road, and one card per village with its order.
var people_box: VBoxContainer
## One line per town: how dangerous the road is, what it pays, and how many Guards walk it (also on the Map).
var roads_box: VBoxContainer
## What Traders always leave in town, for every good villages want; a tap on one opens its number.
var floors_box: VBoxContainer
var _floor_of := ""
var orders_box: VBoxContainer
var message: Label
var _sim
var _view: Dictionary = {}
var _key := ""
## Goods the town has none of wait behind one button.
var _show_all := false
## The good whose amounts are open, and the order of the list: it stays as it is while the page is open.
var _more := ""
var _places: Array = []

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
	roads_box=Kit.column(col,4)
	roads_box.name="Roads"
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
	convoy_view.turned.connect(func(): _key="")
	floors_box=Kit.column(col,6)
	floors_box.name="Floors"
	goods_box=Kit.column(col,6)
	goods_box.name="Goods"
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
		_more=""
		_floor_of=""
		_places=[]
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
	for side in ["sell","buy"]:
		_view[side]=_view[side].filter(func(row): return row["on"] or ReleaseGate.good_shown(sim,row["good"]))
	var orders:={}
	for id in _view["villages"]:
		orders[id]=sim.village_orders.view(id)
	var road:=[]
	for w in sim.dealer.traders():
		road.append([w.recruit_id,_doing(w,sim),w.cargo_kind if w.cargo>0 else "",w.cargo])
	var ways: Array=sim.roads.view()
	var building: bool=sim.settlement.sites.any(func(site): return site["kind"]=="trading_post")
	var key:=str([_view,orders,road,ways,building,stall_view.visible,stall_view.shown_id,_show_all,_more,_floor_of,sim.trade_post.coin_floor,nb.friendship,ConvoyView.key(sim)])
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
	_build_goods(ready)
	_build_floors(ready)
	_build_people(sim,road if ready else [])
	_build_roads(ways if ready else [])
	_build_orders(sim,orders)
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

## Keep in town: [wood 15] [planks 4] ...; the picked one has - n + under them. Orders and sales both stop there.
func _build_floors(ready: bool) -> void:
	Kit.clear(floors_box)
	floors_box.visible=ready
	if not ready:
		return
	var card:=Kit.card(floors_box,6)
	var top:=Kit.row(card,8)
	Kit.picture(top,Kit.texture("house"),28)
	Kit.title(top,"Keep in town",18)
	Kit.space(top)
	# One number for everything; a single good can still have its own.
	var all:=int(_view["floor_all"])
	Kit.label(top,"All",16,Kit.QUIET)
	var every=Stepper.new()
	every.name="All"
	top.add_child(every)
	every.value_label.custom_minimum_size.x=40
	every.set_value(str(all) if all>=0 else "–",all>0)
	every.stepped.connect(func(d): _deal({"action":"floor","good":"","value":maxi(0,maxi(all,0)+d*FLOOR_STEP)}))
	var chips:=Kit.flow(card,6)
	for row in _view["floors"]:
		var good:=str(row["good"])
		if not ReleaseGate.good_shown(_sim,good):
			continue
		var picked:=_floor_of==good
		var b:=Kit.button(chips,"",func():
			_floor_of="" if _floor_of==good else good
			_key="",false,null,66)
		b.name="Floor_"+good
		b.mouse_filter=Control.MOUSE_FILTER_PASS
		for look in ["normal","hover","pressed"]:
			b.add_theme_stylebox_override(look,Kit.skin(Kit.PICKED,Kit.PICKED_EDGE,13,3,4) if picked else Kit.key(Kit.CARD,Kit.LIP,13,4))
		var inside:=Kit.row(b,4)
		inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inside.alignment=BoxContainer.ALIGNMENT_CENTER
		# Red: there is less than that now, so nobody takes any.
		Kit.amount(inside,Kit.good_texture(good),str(int(row["floor"])),Kit.TEXT if int(row["have"])>int(row["floor"]) else Kit.WARN,16,26)
		if picked:
			_number(card,"Keep",Kit.good_texture(good),Kit.words(good),int(row["floor"]),func(value): _deal({"action":"floor","good":good,"value":value}),0)

# --- goods ---------------------------------------------------------------------------------------
func _build_goods(ready: bool) -> void:
	Kit.clear(goods_box)
	goods_box.visible=ready
	if not ready:
		return
	var rows:={}
	for side in ["sell","buy"]:
		for row in _view[side]:
			var good:=str(row["good"])
			if not rows.has(good):
				rows[good]={"good":good,"have":int(row["have"]),"value":int(row["price"])}
			rows[good][side]=row
	# What runs comes first, then what can be sold now, the dearest on top.
	var rank:=func(row: Dictionary) -> int:
		if ["sell","buy"].any(func(side): return row.has(side) and row[side]["on"]):
			return 0
		return 1 if row.has("sell") and int(row["have"])>0 else 2
	var sorted: Array=rows.values()
	sorted.sort_custom(func(a,b): return [rank.call(a),-a["value"],a["good"]]<[rank.call(b),-b["value"],b["good"]])
	for row in sorted:
		if not _places.has(row["good"]):
			_places.append(row["good"])
	var hidden:=0
	for good in _places:
		if not rows.has(good):
			continue
		var row: Dictionary=rows[good]
		if rank.call(row)==2 and not row.has("buy") and not _show_all:
			hidden+=1
			continue
		_good_row(row)
	if hidden>0:
		Kit.button(goods_box,"%d more" % hidden,func():
			_show_all=true
			_key="",false,Kit.texture("plus")).name="MoreGoods"

## [planks] Planks 30  [Sell 9] [Buy 12]; when it runs, what happens now and the price wish under it.
func _good_row(row: Dictionary) -> void:
	var good:=str(row["good"])
	var on:={}
	for side in ["sell","buy"]:
		if row.has(side) and row[side]["on"]:
			on=row[side]
	var box:=Kit.card(goods_box,6)
	var frame: PanelContainer=box.get_parent()
	frame.name="Good_"+good
	frame.add_theme_stylebox_override("panel",Kit.skin(Kit.CARD if on.is_empty() else Kit.PICKED,Kit.CARD_EDGE if on.is_empty() else Kit.PICKED_EDGE,14,2,8))
	var line:=Kit.row(box,8)
	Kit.picture(line,Kit.good_texture(good),40)
	var words:=Kit.column(line,0)
	words.alignment=BoxContainer.ALIGNMENT_CENTER
	var name_line:=Kit.row(words,8)
	Kit.label(name_line,Kit.words(good),17).name="Name"
	Kit.amount(name_line,Kit.texture("package"),str(int(row["have"])),Kit.TEXT if int(row["have"])>0 else Kit.QUIET,16,22).name="Have"
	if not on.is_empty():
		var state:=Kit.label(words,str(on["state"]),15,Kit.QUIET)
		state.name="State"
		state.clip_text=true
		state.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	for side in ["sell","buy"]:
		_side_button(line,good,side,row.get(side,{}))
	if not on.is_empty():
		_wish_line(box,good,"sell" if on==row.get("sell",{}) else "buy",on)

## Sell and Buy are one switch: one of them is lit, or none. An empty place where no village takes part.
func _side_button(line: Control,good: String,side: String,row: Dictionary) -> void:
	if row.is_empty():
		Kit.space(line).size_flags_horizontal=Control.SIZE_FILL
		line.get_child(-1).custom_minimum_size.x=94
		return
	var on: bool=row["on"]
	var b:=Kit.button(line,"",func(): _deal({"action":"good","good":good,"side":"" if on else side}),on,null,94)
	b.name="Sell" if side=="sell" else "Buy"
	b.mouse_filter=Control.MOUSE_FILTER_PASS
	var inside:=Kit.column(b,0)
	inside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inside.alignment=BoxContainer.ALIGNMENT_CENTER
	Kit.label(inside,b.name,16,Kit.INK if on else Kit.TEXT).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var price:=Kit.row(inside,3)
	price.name="Price"
	price.alignment=BoxContainer.ALIGNMENT_CENTER
	var tint:=StallView.deal(str(row["deal"]),side=="sell")
	if on: # on gold
		tint={Kit.GOOD:Color("#0b4a2a"),Kit.WARN:Color("#7d2108")}.get(tint,Kit.INK)
	Kit.picture(price,Kit.texture("coins"),20)
	Kit.label(price,str(int(row["price"]))+price_mark(str(row["deal"])),16,tint)
	var fit:=func(): b.custom_minimum_size=Vector2(maxf(94,inside.get_combined_minimum_size().x+12),maxf(48,inside.get_combined_minimum_size().y+6))
	inside.minimum_size_changed.connect(fit)
	fit.call()

## Above or below the usual price.
static func price_mark(band: String) -> String:
	return {"high":" ▲","cheap":" ▼"}.get(band,"")

## [Any price | Fair | Good only] [...]: the three amounts behind the last button work by themselves.
func _wish_line(box: Control,good: String,side: String,row: Dictionary) -> void:
	var line:=Kit.row(box,4)
	line.name="Wish"
	for wish in WISHES:
		var picked: bool=str(row["wish"])==wish[0]
		var b:=Kit.button(line,wish[1],func(): _deal({"action":"good","good":good,"side":side,"wish":wish[0]}))
		b.name="Wish_"+str(wish[0])
		b.mouse_filter=Control.MOUSE_FILTER_PASS
		for look in ["normal","hover","pressed"]:
			b.add_theme_stylebox_override(look,Kit.skin(Color("#ffe7a6"),Kit.PRIMARY_LIP,13,3,6) if picked else Kit.key(Kit.CARD,Kit.LIP,13,6))
		b.add_theme_color_override("font_color",Kit.INK if picked else Kit.QUIET)
	if side=="sell":
		return
	var more:=Kit.button(line,"",func():
		_more="" if _more==good else good
		_key="",false,Kit.texture("cog"),48)
	more.name="More"
	more.mouse_filter=Control.MOUSE_FILTER_PASS
	if _more!=good:
		return
	var at:=int(row["at"])
	_number(box,"Keep",Kit.good_texture(good),"Buy until we have",at,func(value): _deal({"action":"good","good":good,"side":side,"at":value}),5)
	_number(box,"Floor",Kit.texture("coins"),"Never spend the last",int(_sim.trade_post.coin_floor),func(value): command.emit({"cmd":"market","action":"floor","value":value}),0)

func _number(box: Control,title: String,art: Texture2D,words: String,at: int,change: Callable,least: int) -> void:
	var line:=Kit.row(box,6)
	line.name=title
	Kit.picture(line,art,26)
	Kit.label(line,words,16)
	Kit.space(line)
	var stepper=Stepper.new()
	line.add_child(stepper)
	stepper.set_value(str(at),at>least)
	stepper.stepped.connect(func(d): change.call(maxi(least,at+d*FLOOR_STEP)))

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
			fix.call("Learn %s" % sim.skills._name(str(state["skill"])),func(): open_skill.emit(str(state["skill"])),Kit.good_texture(str(state["good"])))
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
