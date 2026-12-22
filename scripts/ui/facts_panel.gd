extends CanvasLayer
## Facts sheet (M2-09, U28): Numbers and Storage, facts only. Every row is one line, maps to a snapshot field
## (scripts/ui/facts_data.gd) and can be tapped: a row about a good looks at where it is made, a job row opens People.
## Nothing here changes the game.
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const TouchSizes=preload("res://scripts/ui/touch_sizes.gd")
const FactsData=preload("res://scripts/ui/facts_data.gd")
const Kit=preload("res://scripts/ui/kit.gd")
const JOB_ICONS=preload("res://scripts/ui/faction_panel.gd").JOB_ICONS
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
	Kit.bare(panel)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col:=Kit.column(scroll)
	numbers_box=Kit.column(col)
	storage_box=Kit.column(col)
	needs_box=Kit.column(col)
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

## "Winter in 8 days", and how long the heating fuel lasts once homes need it.
static func forecast_text(f: Dictionary) -> String:
	var text: String="Winter: %d days left" % int(f["days_left_in_season"]) if bool(f["winter_now"]) else "Winter in %d days" % int(f["days_until_winter"])
	if int(f["houses"]) > 0 and float(f["fuel_days"]) >= 0.0 and (bool(f["winter_now"]) or int(f["days_until_winter"]) <= TownNeeds.WINTER_DAYS):
		text+=" · fuel for %d days" % int(f["fuel_days"])
	return text

## A tappable card: picture, name, amount, and on the right whatever `tail` adds. `source` is the snapshot row.
func _row(parent: Control,art: Texture2D,title: String,amount: String,source: Dictionary) -> HBoxContainer:
	var b:=Button.new()
	b.custom_minimum_size.y=50
	b.focus_mode=Control.FOCUS_NONE
	for state in ["normal","hover"]:
		b.add_theme_stylebox_override(state,Kit.skin(Kit.CARD,Kit.CARD_EDGE))
	b.set_meta("source",source)
	b.pressed.connect(func(): _tapped(source))
	parent.add_child(b)
	var line:=Kit.row(b,10)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left=10
	line.offset_right=-10
	if art!=null:
		Kit.picture(line,art,26)
	Kit.label(line,title,16)
	if amount!="":
		Kit.label(line,amount,18,Kit.TITLE)
	Kit.space(line)
	line.minimum_size_changed.connect(func(): b.custom_minimum_size.y=maxf(50,line.get_combined_minimum_size().y+12))
	return line

## Tapping a row reaches its source: a point to look at, or the tab that owns it.
func _tapped(source: Dictionary) -> void:
	if str(source.get("act","")) == "store":
		build_store.emit()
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
	if not data["goods"].is_empty():
		Kit.label(numbers_box,"+ made  − used, each day",15,Kit.QUIET)
	for j in data["jobs"]:
		var text:=FactsData.job_line(j)
		var line:=_row(numbers_box,load(str(JOB_ICONS[str(j["job"])])),str(j["job"]).capitalize(),str(int(j["people"])),j)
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
	Kit.picture(head,Kit.texture("package"),26)
	Kit.label(head,"%d/%d" % [int(data["used"]),int(data["capacity"])],20,Kit.WARN if full else Kit.TITLE)
	if full:
		Kit.label(head,"FULL",18,Kit.WARN)
	var meter:=ProgressBar.new()
	meter.name="StorageMeter"
	meter.show_percentage=false
	meter.max_value=maxf(1.0,float(data["capacity"]))
	meter.value=float(data["used"])
	meter.custom_minimum_size=Vector2(0,14)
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
func _build_needs(rows: Array) -> void:
	Kit.clear(needs_box)
	if rows.is_empty():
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
		Kit.label(words,"→ "+str(need["fix"]),15,Kit.GOOD,true)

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
