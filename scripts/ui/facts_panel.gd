extends CanvasLayer
## Facts sheet (M2-09, U28): Numbers and Storage, facts only. Every row is one line, maps to a snapshot field
## (scripts/ui/facts_data.gd) and can be tapped: a row about a good looks at where it is made, a job row opens People.
## Nothing here changes the game.
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const TouchSizes=preload("res://scripts/ui/touch_sizes.gd")
const FactsData=preload("res://scripts/ui/facts_data.gd")
const StateBar=preload("res://scripts/ui/components/state_bar.gd")
const GoodsChip=preload("res://scripts/ui/components/goods_chip.gd")
const WOOD_ORDER := ["planks","fuel","construction"]
const WOOD_COLORS := {"planks":Color("#c9a45c"),"fuel":Color("#d98c4a"),"construction":Color("#6f93b5")}
const TownNeeds=preload("res://scripts/ui/town_needs.gd")
const MODES := ["Numbers","Storage","Needs"]
const NEEDS_MODE := 2
signal focus(point: Vector3)
signal open_tab(tab: String)
signal mode_changed(index: int)
## "Build more storage" on a full Storage view: the world opens Build on its Store buildings.
signal build_store
var panel: PanelContainer
var mode := 0
var numbers_box: VBoxContainer
var storage_box: VBoxContainer
var needs_box: VBoxContainer
var forecast_label: Label
var _key := ""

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
	numbers_box=VBoxContainer.new()
	numbers_box.add_theme_constant_override("separation",4)
	col.add_child(numbers_box)
	storage_box=VBoxContainer.new()
	storage_box.add_theme_constant_override("separation",4)
	col.add_child(storage_box)
	needs_box=VBoxContainer.new()
	needs_box.add_theme_constant_override("separation",6)
	col.add_child(needs_box)
	panel.hide()
	set_mode(0)

func set_mode(index: int) -> void:
	mode=clampi(index,0,MODES.size()-1)
	numbers_box.visible=mode==0
	storage_box.visible=mode==1
	needs_box.visible=mode==NEEDS_MODE
	_key=""
	mode_changed.emit(mode)

## The storage meter on the HUD opens this sheet on its Storage view.
func focus_storage() -> void:
	_focus_mode(1)

## The needs line on the HUD opens this sheet on its Needs view.
func focus_needs() -> void:
	_focus_mode(NEEDS_MODE)

func _focus_mode(index: int) -> void:
	set_mode(index)
	var scroll := panel.get_child(0) as ScrollContainer
	if scroll != null:
		scroll.set_deferred("scroll_vertical", 0)

static func forecast_text(f: Dictionary) -> String:
	var text: String="%s · %d days left, then %s." % [str(f["season"]).capitalize(),int(f["days_left_in_season"]),f["next_season"]]
	if not bool(f["winter_now"]):
		text+=" Winter in %d days." % int(f["days_until_winter"])
	if int(f["houses"]) > 0:
		text+=" Heating %d fuel/day for %d houses; fuel lasts %s." % [int(f["heating_fuel_per_day"]),int(f["houses"]),"—" if float(f["fuel_days"]) < 0.0 else "%.1f days" % float(f["fuel_days"])]
	return text

func _label(parent: Control,value: String,size: int) -> Label:
	var label:=Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=200
	parent.add_child(label)
	return label

## A one-line tappable row with a good's icon. `source` is the snapshot row it shows.
func _row(parent: Control,good: String,text: String,source: Dictionary) -> Button:
	var b:=Button.new()
	b.custom_minimum_size.y=48
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text=true
	b.add_theme_font_size_override("font_size",15)
	b.text=text
	b.focus_mode=Control.FOCUS_NONE
	if good!="":
		var path:=GoodsChip.icon_path(good)
		if ResourceLoader.exists(path):
			b.icon=load(path)
			b.add_theme_constant_override("icon_max_width",22)
	b.set_meta("source",source)
	b.pressed.connect(func(): _tapped(source))
	parent.add_child(b)
	return b

## Tapping a row reaches its source: a point to look at, or the tab that owns it.
func _tapped(source: Dictionary) -> void:
	if str(source.get("act","")) == "store":
		build_store.emit()
	elif str(source.get("open","")) != "":
		open_tab.emit(str(source["open"]))
	elif source.has("point"):
		focus.emit(source["point"])

func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _build_numbers(world) -> void:
	_clear(numbers_box)
	var data:=FactsData.numbers(world.sim)
	forecast_label=_label(numbers_box,forecast_text(world.sim.facts.forecast()),15)
	for g in data["goods"]:
		_row(numbers_box,str(g["good"]),"%s %d · %s" % [str(g["good"]).capitalize(),int(g["stock"]),FactsData.good_line(g)],g)
	var split: Dictionary=data["wood_split"]
	if not split.is_empty():
		_label(numbers_box,"Wood used yesterday: planks %d%% · fuel %d%% · building %d%%" % [roundi(float(split["planks"])*100.0),roundi(float(split["fuel"])*100.0),roundi(float(split["construction"])*100.0)],15)
		var bar:=StateBar.new()
		bar.name="WoodSplit"
		bar.set_shares({"planks":split["planks"],"fuel":split["fuel"],"construction":split["construction"]},WOOD_ORDER,WOOD_COLORS)
		numbers_box.add_child(bar)
	for j in data["jobs"]:
		_row(numbers_box,"","%s ×%d · %s" % [str(j["job"]).capitalize(),int(j["people"]),FactsData.job_line(j)],j)

func _build_storage(world) -> void:
	_clear(storage_box)
	var data:=FactsData.storage(world.sim)
	var meter:=ProgressBar.new()
	meter.name="StorageMeter"
	meter.show_percentage=false
	meter.max_value=maxf(1.0,float(data["capacity"]))
	meter.value=float(data["used"])
	meter.custom_minimum_size=Vector2(0,18)
	storage_box.add_child(meter)
	_label(storage_box,"Storage %d/%d" % [int(data["used"]),int(data["capacity"])],17)
	if bool(data["full"]):
		_label(storage_box,"FULL: gatherers cannot drop off",16)
		var more:=Button.new()
		more.name="BuildStorage"
		more.text="Build more storage"
		more.custom_minimum_size=Vector2(0,48)
		more.pressed.connect(func(): build_store.emit())
		storage_box.add_child(more)
	for t in data["top"]:
		_row(storage_box,str(t["good"]),"%s %d" % [str(t["good"]).capitalize(),int(t["amount"])],t)
	for l in data["limits"]:
		if int(l["limit"])<0:
			_row(storage_box,str(l["good"]),"Keep %s: no limit · now %d" % [str(l["good"]),int(l["stock"])],l)
		else:
			_row(storage_box,str(l["good"]),"Keep %s at %d · now %d%s" % [str(l["good"]),int(l["limit"]),int(l["stock"])," · paused" if bool(l["reached"]) else ""],l)

## Needs (owner, 2026-12-22): what is stuck and one way out of each. Tapping goes to where it can be fixed.
func _build_needs(rows: Array) -> void:
	_clear(needs_box)
	if rows.is_empty():
		_label(needs_box,TownNeeds.ALL_WELL,17)
		return
	for need in rows:
		var row:=_row(needs_box,str(need.get("good","")),"%s\n→ %s" % [need["text"],need["fix"]],need)
		row.clip_text=false
		row.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		row.custom_minimum_size.y=60

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		return
	var needs: Array=world.town_needs.rows(world.sim) if mode==NEEDS_MODE else []
	var key:=var_to_str([mode,needs]) if mode==NEEDS_MODE else var_to_str([mode,world.sim.clock.ticks/50,world.sim.inventory.stock_total()])
	if key==_key:
		return
	_key=key
	if mode==NEEDS_MODE:
		_build_needs(needs)
	elif mode==0:
		_build_numbers(world)
	else:
		_build_storage(world)
	TouchSizes.apply(panel,world.text_scale())
