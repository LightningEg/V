extends CanvasLayer
## The Town sheet (M2-09, U28; internal key "facts"): what is needed, the goods and the storage, facts only. Every row is one line, maps to a snapshot field
## (scripts/ui/facts_data.gd) and can be tapped: a row about a good looks at where it is made, a job row opens People.
## Nothing here changes the game.
const Art = preload("res://scripts/ui/art.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const TouchSizes=preload("res://scripts/ui/touch_sizes.gd")
const FactsData=preload("res://scripts/ui/facts_data.gd")
const Kit=preload("res://scripts/ui/kit.gd")
const JOB_ICONS=preload("res://scripts/ui/faction_panel.gd").JOB_ICONS
const TownNeeds=preload("res://scripts/ui/town_needs.gd")
const MODES := ["Needs","Goods","Storage"]
const NEEDS_MODE := 0
const GOODS_MODE := 1
const STORAGE_MODE := 2
signal focus(point: Vector3)
signal open_tab(tab: String)
signal mode_changed(index: int)
## "Build more storage" on a full Storage view: the world opens Build on its Store buildings.
signal build_store
## Guided start only: the goal card.
signal open_goals
## "+15 ammo" in the row about dry towers.
signal buy_ammo
var _raids
var panel: PanelContainer
var mode := 0
var numbers_box: VBoxContainer
var storage_box: VBoxContainer
var needs_box: VBoxContainer
var forecast_label: Label
var _key := ""
var _was_shown := false
## The "+ made − used" line is read once; later openings leave it out.
var _goods_seen := 0

## Mode -> what its page was last made of: it is only made anew when that changed.
var _made:={}
var _opened:=true

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Kit.bare(panel)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col:=Kit.column(scroll)
	numbers_box=Kit.column(col)
	storage_box=Kit.column(col)
	needs_box=Kit.column(col)
	panel.hide()
	set_mode(GOODS_MODE)

func set_mode(index: int) -> void:
	mode=clampi(index,0,MODES.size()-1)
	numbers_box.visible=mode==GOODS_MODE
	storage_box.visible=mode==STORAGE_MODE
	needs_box.visible=mode==NEEDS_MODE
	_key=""
	_opened=true
	mode_changed.emit(mode)

## A row about storage opens this sheet on its Storage view.
func focus_storage() -> void:
	_focus_mode(STORAGE_MODE)

## The needs chip on the HUD opens this sheet on its Needs view.
func focus_needs() -> void:
	_focus_mode(NEEDS_MODE)

func _focus_mode(index: int) -> void:
	# Asked for by name: the opening rule below must not change it.
	_was_shown=true
	set_mode(index)
	var scroll := panel.get_child(0) as ScrollContainer
	if scroll != null:
		scroll.set_deferred("scroll_vertical", 0)

## "Winter in 8 days", and how long the heating fuel lasts once homes need it.
static func forecast_text(f: Dictionary) -> String:
	var text: String="Winter: %d days left" % int(f["days_left_in_season"]) if bool(f["winter_now"]) else "Winter in %d days" % int(f["days_until_winter"])
	if int(f["houses"]) > 0 and float(f["fuel_days"]) >= 0.0 and (bool(f["winter_now"]) or int(f["days_until_winter"]) <= TownNeeds.WINTER_DAYS):
		text+=" · fuel for %d days" % int(f["fuel_days"])
	return text

## A tappable card: picture, name, amount, and on the right whatever `tail` adds. `source` is the snapshot row.
func _row(parent: Control,art: Texture2D,title: String,amount: String,source: Dictionary) -> HBoxContainer:
	var b:=Button.new()
	b.custom_minimum_size.y=58
	b.focus_mode=Control.FOCUS_NONE
	for state in ["normal","hover"]:
		b.add_theme_stylebox_override(state,Kit.key(Kit.CARD,Kit.LIP,14,6))
	b.set_meta("source",source)
	b.pressed.connect(func(): _tapped(source))
	parent.add_child(b)
	var line:=Kit.row(b,10)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left=10
	line.offset_right=-10
	line.offset_bottom=-4
	if art!=null:
		Kit.picture(line,art,36)
	Kit.label(line,title,17)
	if amount!="":
		Kit.title(line,amount,20)
	Kit.space(line)
	line.minimum_size_changed.connect(func(): b.custom_minimum_size.y=maxf(58,line.get_combined_minimum_size().y+16))
	return line

## Tapping a row reaches its source: a point to look at, or the tab that owns it.
func _tapped(source: Dictionary) -> void:
	if str(source.get("act","")) == "store":
		build_store.emit()
	elif str(source.get("act",""))=="goals":
		open_goals.emit()
	elif str(source.get("open","")) != "":
		open_tab.emit(str(source["open"]))
	elif source.has("point"):
		focus.emit(source["point"])

func _build_numbers(world) -> void:
	Kit.clear(numbers_box)
	var data:=FactsData.numbers(world.sim)
	forecast_label=Kit.label(numbers_box,forecast_text(world.sim.facts.forecast()),16,Kit.QUIET)
	for g in data["goods"]:
		var line:=_row(numbers_box,Kit.good_texture(str(g["good"])),Kit.words(str(g["good"])),str(int(g["stock"])),g)
		var low:=FactsData.short_line(g)
		if low!="":
			Kit.label(line,low,15,Kit.WARN).name="Low"
		if float(g["made"])>=0.5:
			Kit.label(line,"+%.0f" % float(g["made"]),16,Kit.GOOD).name="Made"
		if float(g["used"])>=0.5:
			Kit.label(line,"−%.0f" % float(g["used"]),16,Kit.WARN).name="Used"
	if not data["goods"].is_empty() and _goods_seen<=1:
		Kit.label(numbers_box,"+ made  − used, each day",15,Kit.QUIET)
	for j in data["jobs"]:
		var text:=FactsData.job_line(j)
		var line:=_row(numbers_box,Art.of(str(JOB_ICONS[str(j["job"])])),str(j["job"]).capitalize(),str(int(j["people"])),j)
		var words:=Kit.label(line,text,15,Kit.WARN if text.contains("waits") else Kit.QUIET)
		words.clip_text=true
		words.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		words.size_flags_stretch_ratio=6.0
		words.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func _build_storage(world) -> void:
	Kit.clear(storage_box)
	var data:=FactsData.storage(world.sim)
	var full:=bool(data["full"])
	var head:=Kit.row(storage_box)
	Kit.picture(head,Kit.texture("package"),36)
	Kit.title(head,"%d/%d" % [int(data["used"]),int(data["capacity"])],24,Kit.BAD if full else Kit.TITLE)
	if full:
		Kit.title(head,"FULL",20,Kit.BAD)
	var meter:=ProgressBar.new()
	meter.name="StorageMeter"
	meter.show_percentage=false
	meter.max_value=maxf(1.0,float(data["capacity"]))
	meter.value=float(data["used"])
	meter.custom_minimum_size=Vector2(0,18)
	meter.add_theme_stylebox_override("background",Kit.skin(Kit.WELL,Kit.LIP,8,1,0))
	meter.add_theme_stylebox_override("fill",Kit.skin(Kit.BAD_FILL if full else Kit.FINE_FILL,Kit.LIP,8,0,0))
	storage_box.add_child(meter)
	if full:
		Kit.button(storage_box,"Build more storage",func(): build_store.emit(),true).name="BuildStorage"
	var shown:={}
	for l in data["limits"]:
		shown[l["good"]]=true
		var line:=_row(storage_box,Kit.good_texture(str(l["good"])),Kit.words(str(l["good"])),str(int(l["stock"])),l)
		Kit.label(line,"no limit" if int(l["limit"])<0 else ("enough" if bool(l["reached"]) else "keep %d" % int(l["limit"])),15,Kit.GOOD if bool(l["reached"]) else Kit.QUIET)
	for t in data["top"]:
		if not shown.has(t["good"]):
			_row(storage_box,Kit.good_texture(str(t["good"])),Kit.words(str(t["good"])),str(int(t["amount"])),t)

## Needs (owner, 2026-12-22): what is stuck and one way out of each. Tapping goes to where it can be fixed.
## The guided start keeps its goal card one tap away as the first row.
func _build_needs(rows: Array,with_goals: bool=false,short: bool=false) -> void:
	Kit.clear(needs_box)
	if with_goals:
		_row(needs_box,Kit.texture("flag"),"Goals","",{"act":"goals"}).name="Goals"
	if rows.is_empty():
		if not short: # a red number below says it already
			Kit.label(needs_box,TownNeeds.ALL_WELL,17,Kit.GOOD,true)
		return
	for need in rows:
		var good:=str(need.get("good",""))
		var line:=_row(needs_box,Kit.good_texture(good) if good!="" else Kit.texture("triangle-alert"),"","",need)
		line.get_child(1).queue_free()
		line.get_child(2).queue_free()
		var words:=Kit.column(line,2)
		words.alignment=BoxContainer.ALIGNMENT_CENTER
		Kit.label(words,str(need["text"]),16,Kit.TEXT,true)
		Kit.label(words,("" if str(need.get("act",""))=="ammo" else "→ ")+str(need["fix"]),15,Kit.GOOD,true)
		if str(need.get("act",""))=="ammo":
			_ammo_button(line)

## Ammo for coins, right in its row (the same lot and price as on the attack page).
func _ammo_button(line: HBoxContainer) -> void:
	var lot: int=_raids.ammo_lot()
	var price: int=_raids.ammo_price()
	var b:=Kit.button(line,"",func(): buy_ammo.emit(),true,null,116)
	b.name="BuyAmmo"
	b.disabled=int(_raids.sim.neighbors.coins)<price
	var words:=Kit.row(b,4)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	words.alignment=BoxContainer.ALIGNMENT_CENTER
	var ink:=Kit.QUIET if b.disabled else Kit.INK
	Kit.label(words,"+%d" % lot,17,ink)
	Kit.picture(words,Kit.good_texture("ammo"),24)
	Kit.label(words,str(price),17,Kit.WARN if b.disabled else ink)
	Kit.picture(words,Kit.texture("coins"),24)
	var fit:=func(): b.custom_minimum_size.x=maxf(116.0,words.get_combined_minimum_size().x+22.0)
	words.minimum_size_changed.connect(fit)
	fit.call()

## The town in six pictures under what is stuck: people and beds, food, storage, machines at work, coins, guards.
func _build_glance(world,rows: Array) -> void:
	var tiles:=GridContainer.new()
	tiles.columns=3
	for side in ["h_separation","v_separation"]:
		tiles.add_theme_constant_override(side,8)
	needs_box.add_child(tiles)
	tiles.name="Glance"
	for row in rows:
		var t:=Kit.tile(tiles,row["art"],str(row["title"]),false,func():
			if row.has("mode"):
				set_mode(int(row["mode"]))
			else:
				open_tab.emit(str(row["open"])))
		t.toggle_mode=false
		t.name=str(row["title"])
		t.custom_minimum_size=Vector2(120,124)
		t.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var ink: Color=Kit.BAD if row["bad"] else Kit.TITLE
		if str(row.get("days",""))=="":
			Kit.label(t.get_child(0),str(row["text"]),19,ink).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			continue
		# How much there is, and beside a clock how long it lasts.
		var line:=Kit.row(t.get_child(0),6)
		line.alignment=BoxContainer.ALIGNMENT_CENTER
		line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		Kit.label(line,str(row["text"]),19,ink)
		Kit.amount(line,Kit.texture("clock"),str(row["days"]),ink,15,20).mouse_filter=Control.MOUSE_FILTER_IGNORE

static func glance(sim) -> Array:
	var people: int=sim.workers.filter(func(w): return w.health_status!="dead").size()
	var beds: int=sim.housing.total_beds()
	var food_days: float=sim.facts.food_days()
	var food: int=sim.inventory.stock_of("food")
	var used: int=sim.inventory.stock_total()
	var cap: int=sim.inventory.storage_capacity
	var busy:=0
	var machines: Array=sim.machine_ids()
	for id in machines:
		busy+=1 if sim.machine_state(id)=="working" else 0
	var guards: int=sim.guards.own().size()
	return [
		{"title":"People","art":Kit.texture("users"),"text":"%d · %d beds" % [people,beds],"bad":beds<people,"open":"faction"},
		{"title":"Food","art":Kit.good_texture("food"),"text":str(food),"days":"" if food_days<0.0 else ("<1 day" if food_days<1.0 else ("1 day" if food_days<2.0 else "%d days" % mini(99,int(food_days)))),"bad":food==0 or (food_days>=0.0 and food_days<1.0),"mode":GOODS_MODE},
		{"title":"Storage","art":Kit.texture("package"),"text":"%d/%d" % [used,cap],"bad":used>=cap,"mode":STORAGE_MODE},
		{"title":"Machines","art":Kit.texture("cog"),"text":"%d of %d run" % [busy,machines.size()],"bad":false,"open":"faction"},
		{"title":"Coins","art":Kit.texture("coins"),"text":str(int(sim.neighbors.coins)),"bad":false,"open":"routes"},
		{"title":"Guards","art":Kit.texture("shield"),"text":str(guards),"bad":guards==0,"open":"gear"}]

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		_was_shown=false
		return
	if not _was_shown:
		_was_shown=true
		# The bar opens it on what is stuck and the town at a glance.
		set_mode(NEEDS_MODE)
	var needs: Array=world.town_needs.rows(world.sim,5) if mode==NEEDS_MODE else []
	var numbers: Array=glance(world.sim) if mode==NEEDS_MODE else []
	if mode==GOODS_MODE and _key=="":
		_goods_seen+=1
	_raids=world.sim.raids
	var key:=str([mode,needs,_raids.sim.neighbors.coins>=_raids.ammo_price(),numbers.map(func(row): return [row["text"],row.get("days",""),row["bad"]])]) if mode==NEEDS_MODE else var_to_str([mode,world.sim.clock.ticks/50,world.sim.inventory.stock_total()])
	if key==_key or (_opened and key==_made.get(mode,"")): # what was made the last time is still right
		_key=key
		_opened=false
		return
	_key=key
	_opened=false
	_made[mode]=key
	if mode==NEEDS_MODE:
		_build_needs(needs,not world.free_play,numbers.any(func(row): return row["bad"]))
		_build_glance(world,numbers)
	elif mode==GOODS_MODE:
		_build_numbers(world)
	else:
		_build_storage(world)
	TouchSizes.apply(panel,world.text_scale())
