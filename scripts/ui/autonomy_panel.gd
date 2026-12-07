extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Model=preload("res://scripts/systems/autonomy.gd")
signal command(action: String,kind: String,value: int)
var panel: PanelContainer
var enabled: CheckButton
var modes: Dictionary={}
var keeps: Dictionary={}
var gold_floor: SpinBox
var budget: SpinBox
var repair: OptionButton
var retreat: OptionButton
var objective: OptionButton
var amount: SpinBox
var start_button: Button
var summary: Label
var workers_line: Label
var help: Label
var _sync:=false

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
	col.add_theme_constant_override("separation",8)
	scroll.add_child(col)
	_label(col,"AUTONOMY / SAFE OBSERVATION",21)
	_label(col,"Trade and repair only at HQ while safe and menus closed. No automatic raids, building, recruitment or disposal.",15)
	enabled=CheckButton.new()
	enabled.text="Enable trade and repair policies"
	enabled.custom_minimum_size.y=48
	enabled.toggled.connect(func(on: bool):
		if not _sync:
			command.emit("enabled","",int(on)))
	col.add_child(enabled)
	for kind in ["wood","scrap","food"]:
		_label(col,kind.capitalize()+" · keep level",16)
		var row:=HBoxContainer.new()
		col.add_child(row)
		var mode:=_options(row,["Off","Buy shortage","Sell surplus"])
		mode.item_selected.connect(func(index: int):
			if not _sync:
				command.emit("mode",kind,index))
		modes[kind]=mode
		var keep:=_number(row,0,300)
		keep.value_changed.connect(func(value: float):
			if not _sync:
				command.emit("keep",kind,int(value)))
		keeps[kind]=keep
	_label(col,"Gold floor · never spend below",16)
	gold_floor=_number(col,0,100)
	gold_floor.value_changed.connect(func(value: float):
		if not _sync:
			command.emit("gold_floor","",int(value)))
	_label(col,"Remaining purchase budget · set explicitly",16)
	budget=_number(col,0,100)
	budget.value_changed.connect(func(value: float):
		if not _sync:
			command.emit("budget","",int(value)))
	_label(col,"Repair gate using surplus above keep level",16)
	repair=_options(col,["Manual only","Use wood","Use scrap"])
	repair.item_selected.connect(func(index: int):
		if not _sync:
			command.emit("repair","",index))
	_label(col,"Optional guard retreat · ends accepted raid; losses may apply",16)
	retreat=_options(col,["Manual retreat","Withdraw at 2s pressure","Withdraw at 4s pressure","Withdraw at 6s pressure"])
	retreat.item_selected.connect(func(index: int):
		if not _sync:
			command.emit("retreat","",index))
	summary=_label(col,"",15)
	workers_line=_label(col,"",14)
	col.add_child(HSeparator.new())
	_label(col,"ADVANCE TO OBJECTIVE",20)
	_label(col,"4× worker simulation. Stops and pauses at goal, blockage, decision, or 120 simulation seconds. Move or tap speed to cancel.",15)
	objective=_options(col,["Wood stock","Scrap stock","Food stock","Gold treasury","All production targets","Repair gate"])
	amount=_number(col,1,300)
	amount.value=30
	objective.item_selected.connect(func(index: int):
		amount.visible=index<4)
	start_button=_button(col,"Advance at 4×",func():command.emit("advance",Model.GOALS[objective.selected],int(amount.value)))
	help=_label(col,"",15)
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _label(parent: Control,value: String,size: int) -> Label:
	var label:=Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=260
	parent.add_child(label)
	return label

func _options(parent: Control,items: Array) -> OptionButton:
	var pick:=OptionButton.new()
	pick.fit_to_longest_item=false
	pick.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pick.custom_minimum_size=Vector2(160,46)
	for item in items:
		pick.add_item(item)
	parent.add_child(pick)
	return pick

func _number(parent: Control,lo: int,hi: int) -> SpinBox:
	var input:=SpinBox.new()
	input.min_value=lo
	input.max_value=hi
	input.step=1
	input.custom_minimum_size=Vector2(130,46)
	input.get_line_edit().add_theme_font_size_override("font_size",18)
	parent.add_child(input)
	return input

func _button(parent: Control,value: String,callback: Callable) -> Button:
	var b:=Button.new()
	b.text=value
	b.clip_text=true
	b.custom_minimum_size.y=48
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		return
	var model: Model=world.autonomy
	var ledger=world.inventory
	_sync=true
	enabled.set_pressed_no_signal(model.enabled)
	for kind in modes:
		modes[kind].select(Model.MODES.find(model.modes[kind]))
		var keep: SpinBox=keeps[kind]
		keep.max_value=ledger.storage_capacity
		if not keep.get_line_edit().has_focus():
			keep.set_value_no_signal(model.keep[kind])
	if not gold_floor.get_line_edit().has_focus():
		gold_floor.set_value_no_signal(model.gold_floor)
	if not budget.get_line_edit().has_focus():
		budget.set_value_no_signal(model.spend_budget)
	repair.select(["off","wood","scrap"].find(model.repair_kind))
	retreat.select(int(model.retreat_pressure/2.0))
	amount.max_value=ledger.treasury_capacity if objective.selected==3 else ledger.storage_capacity
	_sync=false
	summary.text="Auto transactions %d · earned %d gold · spent %d gold\n%s" % [model.actions,model.earned,model.spent,model.diagnostic(world.faction,world.risk,world.recruits)]
	var counts: Dictionary={}
	for worker in world.recruits:
		var state: String=worker.state
		counts[state]=int(counts.get(state,0))+1
	var parts: PackedStringArray=[]
	for state in counts:
		parts.append("%d %s" % [counts[state],state])
	workers_line.text="Workers: "+" · ".join(parts)+"\nIn transit: %d units · Free storage %d" % [model.incoming(world.recruits),ledger.free_storage()]
	help.text=model.stop_reason if not model.stop_reason.is_empty() else "Set worker targets in Faction. Purchases count incoming cargo and reserve backpack space."

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w
