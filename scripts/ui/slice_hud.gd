extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
var top_panel: PanelContainer
signal cache_command(action: String, kind: String, source: String)
signal pause_command
signal speed_command
signal guide_command
var guide_button: Button
var tab_buttons: Dictionary={}
signal restart_command
signal sound_command
signal display_command
var display_button: Button
signal close_management
var cache_panel: PanelContainer
var cache_line: Label
var kind_select: OptionButton
var source_select: OptionButton
var pause_button: Button
var speed_button: Button
var sound_button: Button
var faction_line: Label
var nav_line: Label
var health: ProgressBar
var cargo: ProgressBar
var stock_line: Label
var objective_line: Label
var interaction_line: Label
var notice_line: Label
var combat_line: Label
var gear_line: Label
var save_line: Label
var risk_line: Label
var activity_bar: ProgressBar
var activity_fill: StyleBoxFlat
var deposits_complete:=false
var management_open := false
var management_tab := "faction"
var tabs: PanelContainer
var faction_tab: Button
var cache_tab: Button

func _ready() -> void:
	layer = 2
	var panel := PanelContainer.new()
	top_panel=panel
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 12
	panel.offset_right = -12
	panel.offset_top = 12
	panel.add_theme_stylebox_override("panel",_skin())
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",4)
	panel.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var brand := _line(top,"OUTPOST",20,Color("#e8c681"))
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_button=_button(top,"1×",func():speed_command.emit(),40)
	pause_button = _button(top,"Pause",func(): pause_command.emit(),40)
	sound_button = _button(top,"Sound",func(): sound_command.emit(),40)
	guide_button=_button(top,"Map",func():guide_command.emit(),40)
	stock_line = _line(column,"",16)
	var bars := HBoxContainer.new()
	column.add_child(bars)
	health = _bar(bars,Color("#8baf83"))
	cargo = _bar(bars,Color("#d3ac65"))
	objective_line = _line(column,"",17,Color("#e8c681"))

	faction_line = _line(column,"",15)
	interaction_line = _line(column,"",16,Color("#e9e0bb"))
	activity_bar=_bar(column,Color("#e2bc78"))
	activity_bar.custom_minimum_size=Vector2(0,5)
	activity_bar.max_value=1.0
	activity_fill=activity_bar.get_theme_stylebox("fill") as StyleBoxFlat
	activity_bar.hide()

	notice_line = _line(column,"",14,Color("#bed4b4"))

	nav_line = _line(column,"",14,Color("#b1bdb0"))
	combat_line = _line(column,"",13)
	combat_line.visible = false
	gear_line = _line(column,"",13,Color("#d7be82"))
	gear_line.hide()
	save_line=_line(column,"",12,Color("#a7b9a3"))
	save_line.hide()
	risk_line=_line(column,"",14,Color("#e1c18a"))
	tabs = PanelContainer.new()
	add_child(tabs)
	tabs.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tabs.offset_left = 12
	tabs.offset_right = -12
	tabs.offset_top = 294
	tabs.add_theme_stylebox_override("panel",_skin())
	var choices:=GridContainer.new()
	choices.columns=4
	tabs.add_child(choices)
	for item in [["faction","Faction"],["build","Build"],["gear","Gear"],["auto","Auto"],["risk","Risk"],["cache","Cache"]]:
		var key: String=item[0]
		var b:=_button(choices,item[1],func():management_tab=key,42)
		b.toggle_mode=true
		tab_buttons[key]=b
	faction_tab=tab_buttons["faction"]
	cache_tab=tab_buttons["cache"]
	_button(choices,"Close",func():close_management.emit(),42)
	tabs.visible = false
	cache_panel = PanelContainer.new()
	add_child(cache_panel)
	cache_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cache_panel.offset_left = 12
	cache_panel.offset_right = -12
	cache_panel.offset_top = 370
	cache_panel.add_theme_stylebox_override("panel",_skin())
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	cache_panel.add_child(scroll)
	var cache_column := VBoxContainer.new()
	cache_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(cache_column)
	cache_line = _line(cache_column,"",18,Color("#e8c681"))
	display_button=_button(cache_column,"Display: balanced",func():display_command.emit(),48)
	_line(cache_column,"Battery: 30 FPS, reduced detail. Balanced: 30 FPS. Detail: 60 FPS.",14)
	kind_select = OptionButton.new()
	kind_select.custom_minimum_size.y=46
	for kind in ["wood","scrap","food"]:
		kind_select.add_item(kind)
	cache_column.add_child(kind_select)
	var moves := HBoxContainer.new()
	cache_column.add_child(moves)
	_button(moves,"Store 10",func(): cache_command.emit("cache",kind_select.get_item_text(kind_select.selected),"stock"),48)
	_button(moves,"Recover 10",func(): cache_command.emit("recover",kind_select.get_item_text(kind_select.selected),"cache"),48)
	source_select = OptionButton.new()
	source_select.custom_minimum_size.y=46
	for source in ["cargo","stock","cache"]:
		source_select.add_item(source)
	cache_column.add_child(source_select)
	_button(cache_column,"Discard surplus 10…",func(): cache_command.emit("discard",kind_select.get_item_text(kind_select.selected),source_select.get_item_text(source_select.selected)),48)
	_button(cache_column,"Restart session…",func(): restart_command.emit(),48)
	cache_panel.visible=false
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _skin() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color=Color(0.06,0.115,0.09,0.96)
	style.border_color=Color("#71856d")
	style.set_border_width_all(1)
	style.set_corner_radius_all(13)
	style.content_margin_left=12
	style.content_margin_right=12
	style.content_margin_top=7
	style.content_margin_bottom=7
	return style

func _button(parent: Control, caption: String, callback: Callable, h: int) -> Button:
	var button := Button.new()
	button.text=caption
	button.custom_minimum_size.y=h
	button.add_theme_font_size_override("font_size",17)
	button.focus_mode=Control.FOCUS_NONE
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.clip_text=true
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _line(parent: Control, caption: String, font_size: int, color: Color = Color("#e7e7db")) -> Label:
	var label := Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text=true
	parent.add_child(label)
	return label

func _bar(parent: Control, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size=Vector2(80,19)
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.show_percentage=false
	var fill := StyleBoxFlat.new()
	fill.bg_color=color
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill",fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color=Color("#334239")
	bg.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background",bg)
	parent.add_child(bar)
	return bar

func set_management(value: bool) -> void:
	management_open=value
	if value:
		management_tab="faction"
	tabs.visible=value
	cache_panel.visible=value and management_tab=="cache"

func set_paused_state(value: bool) -> void:
	pause_button.text="Resume" if value else "Pause"

func set_sound_state(value: bool) -> void:
	sound_button.text="Sound" if value else "Muted"

func update_cache(stock: Dictionary,total: int,cap: int,available: bool) -> void:
	cache_panel.visible=available and management_open and management_tab=="cache"
	cache_line.text="Cache %d/%d · W %d  S %d  F %d" % [total,cap,stock["wood"],stock["scrap"],stock["food"]]

func update_view(hp: int,max_hp: int,carry: int,cap: int,stock: Dictionary,bag: Dictionary,stored: int,storage_cap: int,progress: Dictionary,goals: Dictionary,combat: String,interaction: String,notice: String) -> void:
	health.max_value=max_hp
	health.value=hp
	(health.get_theme_stylebox("fill") as StyleBoxFlat).bg_color=Color("#dc927b") if hp<=max_hp*0.35 else Color("#8baf83")
	cargo.max_value=cap
	cargo.value=carry
	(cargo.get_theme_stylebox("fill") as StyleBoxFlat).bg_color=Color("#f2ce85") if carry>=cap else Color("#d3ac65")
	stock_line.text="Wood %d · Scrap %d · Food %d  |  %d/%d" % [stock["wood"],stock["scrap"],stock["food"],stored,storage_cap]
	var complete := int(progress["wood"]) >= int(goals["wood"]) and int(progress["scrap"]) >= int(goals["scrap"])
	deposits_complete=complete
	objective_line.text="Deliveries complete ✓" if complete else "01 / DELIVER · Wood %d/%d  Scrap %d/%d" % [mini(int(progress["wood"]),int(goals["wood"])),goals["wood"],mini(int(progress["scrap"]),int(goals["scrap"])),goals["scrap"]]
	combat_line.text=combat
	interaction_line.text=interaction
	interaction_line.visible=not interaction.is_empty()
	notice_line.text=notice
	notice_line.visible=not notice.is_empty() and notice!=interaction and (interaction.is_empty() or notice not in ["Resumed.","Explore; stop near resources."])
	interaction_line.tooltip_text=interaction
	notice_line.tooltip_text=notice
	health.tooltip_text="Health %d/%d" % [hp,max_hp]
	cargo.tooltip_text="Carry %d/%d (W%d S%d F%d)" % [carry,cap,bag["wood"],bag["scrap"],bag["food"]]
	faction_line.text="HP %d/%d  ·  Bag %d/%d  ·  W%d S%d F%d" % [hp,max_hp,carry,cap,bag["wood"],bag["scrap"],bag["food"]]

func update_faction_status(assigned: bool,population: int,gold: int,offset: Vector3,safe: bool) -> void:
	if safe:
		nav_line.text="Gold %d · Recruits %d · %s" % [gold,population,"HQ ready" if assigned else "Assign a recruit"]
	else:
		var direction := ""
		if absf(offset.z)>1.0:
			direction+="N" if offset.z<0 else "S"
		if absf(offset.x)>1.0:
			direction+="W" if offset.x<0 else "E"
		nav_line.text="Gold %d · Recruits %d · HQ %s %.0fm" % [gold,population,direction,offset.length()]

func update_gear(text: String) -> void:
	gear_line.text=text
	gear_line.visible=management_open or "ranged" in text

func update_next_goal(opening: bool,first_building: bool,lands: int,assigned: bool) -> void:
	if not deposits_complete:
		return
	if not assigned:
		objective_line.text="Next · Manage HQ → assign a recruit"
	elif opening and not first_building:
		objective_line.text="Next · Build a depot or guard post"
	elif lands==1:
		objective_line.text="Next · Claim an adjacent section"
	else:
		objective_line.text="Explore regions · specialize your faction"

func update_save_status(value: String) -> void:
	save_line.text=value
	save_line.visible=management_open or "failed" in value or "invalid" in value or "backup" in value

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	for panel in [top_panel,tabs,cache_panel]:
		panel.offset_left=m.x
		panel.offset_right=-m.z
	top_panel.offset_top=m.y
	position_tabs()
	cache_panel.offset_top=tabs.offset_top+tabs.size.y+8.0
	cache_panel.offset_bottom=-m.w

func update_risk_status(value: String) -> void:
	risk_line.text=value
	risk_line.add_theme_color_override("font_color",Color("#b9c6b5") if value.ends_with("SAFE") else (Color("#e4c081") if value.ends_with("RECOVER") else Color("#efa58b")))

func update_observation(speed: int,goal: String,elapsed: float,safe: bool) -> void:
	speed_button.text="Stop" if not goal.is_empty() else "%d×" % speed
	speed_button.disabled=not safe or management_open
	if not goal.is_empty():
		objective_line.text="Advance · %s · %ds/120s" % [goal,int(elapsed)]

func position_tabs() -> void:
	var start:=top_panel.offset_top+top_panel.size.y+6.0
	tabs.offset_top=start
	tabs.offset_bottom=start+tabs.get_combined_minimum_size().y
	for key in tab_buttons:
		tab_buttons[key].set_pressed_no_signal(key==management_tab)

func update_activity(fraction: float,gathering: bool,fighting: bool,cooldown: float) -> void:
	activity_bar.visible=gathering or (fighting and not management_open and cooldown>0.0)
	activity_bar.value=clampf(fraction,0.0,1.0) if gathering else clampf(1.0-cooldown/0.8,0.0,1.0)
	activity_fill.bg_color=Color("#e2bc78") if gathering else Color("#df9478")

func set_display_mode(value: String) -> void:
	display_button.text="Display: "+value.capitalize()+" · tap to change"
