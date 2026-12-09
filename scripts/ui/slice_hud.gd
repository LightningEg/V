extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
var top_panel: PanelContainer
signal cache_command(action: String, kind: String, source: String)
signal pause_command
signal speed_command
signal guide_command
var guide_button: Button
var tab_buttons: Dictionary={}
## Readable top bar (UI audit, GDD 21): every stored good as an icon chip, a storage meter that
## warns before it is full, the day/season clock and a goal bar under the objective.
const GOODS := ["wood", "scrap", "food", "water", "planks", "fuel", "metal", "tools", "medicine", "components"]
const ALWAYS_SHOWN := ["wood", "scrap", "food", "water"]
var clock_label: Label
var resource_strip: HFlowContainer
var resource_chips: Dictionary = {}
var storage_chip: Label
var goal_bar: ProgressBar
var health_text: Label
var cargo_text: Label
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
var tab_grid: GridContainer
var bar_row: HBoxContainer
var tab_title: Label
var close_button: Button
## Management tabs: key, name, icon (assets/ui/icons/tabs).
const TABS := [["faction","People","people"],["build","Build","build"],["facts","Facts","facts"],["chains","Chains","chains"],["routes","Trade","trade"],["groups","Guards","guards"],["gear","Hero","hero"],["auto","Auto","auto"],["risk","Risk","risk"],["cache","Cache","cache"]]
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
	clock_label = _line(top,"OUTPOST",17,Color("#e8c681"))
	clock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock_label.size_flags_stretch_ratio = 1.6
	speed_button=_button(top,"1×",func():speed_command.emit(),40)
	pause_button = _button(top,"Pause",func(): pause_command.emit(),40)
	sound_button = _button(top,"Sound",func(): sound_command.emit(),40)
	guide_button=_button(top,"Map",func():guide_command.emit(),40)
	stock_line = _line(column,"",16)
	stock_line.hide()
	var resources := HBoxContainer.new()
	resources.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(resources)
	resource_strip = HFlowContainer.new()
	resource_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resource_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resource_strip.add_theme_constant_override("h_separation",10)
	resource_strip.add_theme_constant_override("v_separation",2)
	resources.add_child(resource_strip)
	for kind in GOODS:
		resource_chips[kind] = _chip(resource_strip, kind)
	storage_chip = _line(resources,"",15,Color("#cfd8c8"))
	storage_chip.clip_text=false
	storage_chip.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	var bars := HBoxContainer.new()
	bar_row=bars
	column.add_child(bars)
	health = _bar(bars,Color("#8baf83"))
	cargo = _bar(bars,Color("#d3ac65"))
	health_text = _bar_text(health)
	cargo_text = _bar_text(cargo)
	objective_line = _line(column,"",17,Color("#e8c681"))
	goal_bar = _bar(column,Color("#e2bc78"))
	goal_bar.custom_minimum_size=Vector2(0,6)
	goal_bar.max_value=1.0
	goal_bar.hide()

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
	# Icon tabs (owner, 2026-12-09): one row of pictures instead of three rows of words. The name of
	# the open tab shows under the row; every icon keeps its name as a tooltip.
	var tab_column:=VBoxContainer.new()
	tab_column.add_theme_constant_override("separation",2)
	tabs.add_child(tab_column)
	tab_grid=GridContainer.new()
	tab_grid.columns=TABS.size()+1
	tab_grid.add_theme_constant_override("h_separation",4)
	tab_grid.add_theme_constant_override("v_separation",4)
	tab_column.add_child(tab_grid)
	for item in TABS:
		var key: String=item[0]
		var b:=_icon_button(tab_grid,str(item[2]),str(item[1]),func():management_tab=key)
		b.toggle_mode=true
		tab_buttons[key]=b
	faction_tab=tab_buttons["faction"]
	cache_tab=tab_buttons["cache"]
	close_button=_icon_button(tab_grid,"close","Close",func():close_management.emit())
	tab_title=_line(tab_column,"",15,Color("#e8c681"))
	tab_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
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

## A square picture button; the name is the tooltip (and the tab title when it is open).
func _icon_button(parent: Control, icon_name: String, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	var path := "res://assets/ui/icons/tabs/%s.svg" % icon_name
	if ResourceLoader.exists(path):
		button.icon = load(path)
	else:
		button.text = caption
	button.tooltip_text = caption
	button.set_meta("caption", caption)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 30)
	button.custom_minimum_size = Vector2(44, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

## One resource chip: the good's icon and its stored amount.
func _chip(parent: Control, kind: String) -> HBoxContainer:
	var chip := HBoxContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_constant_override("separation",3)
	var icon := TextureRect.new()
	var path := "res://assets/ui/icons/goods/%s.svg" % kind
	if ResourceLoader.exists(path):
		icon.texture = load(path)
	icon.custom_minimum_size = Vector2(22,22)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(icon)
	var value := _line(chip,"0",16)
	value.clip_text=false
	value.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	value.custom_minimum_size.x=18
	chip.tooltip_text = kind.capitalize()
	parent.add_child(chip)
	return chip

func _bar_text(bar: ProgressBar) -> Label:
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",13)
	label.add_theme_color_override("font_color",Color("#16241c"))
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.add_child(label)
	return label

## Stored goods as icon chips: wood, scrap, food and water always, other goods once there are some.
func update_resources(stock: Dictionary, stored: int, storage_cap: int) -> void:
	for kind in GOODS:
		var chip: HBoxContainer = resource_chips[kind]
		var amount := int(stock.get(kind,0))
		chip.visible = ALWAYS_SHOWN.has(kind) or amount > 0
		(chip.get_child(1) as Label).text = str(amount)
	var share := float(stored) / float(maxi(1,storage_cap))
	storage_chip.text = ("FULL %d/%d" if stored >= storage_cap else "%d/%d") % [stored,storage_cap]
	storage_chip.add_theme_color_override("font_color",Color("#ef8f78") if share >= 1.0 else (Color("#f0c776") if share >= 0.9 else Color("#cfd8c8")))
	storage_chip.tooltip_text = "Storage used. When it is full, gatherers cannot drop off."

## The clock replaces the old brand text: day, season and night at a glance.
func update_clock(season: String, day: int, night: bool) -> void:
	clock_label.text = "%s %d%s" % [season.capitalize(), day, " ☾" if night else ""]
	clock_label.tooltip_text = "%s, day %d%s" % [season.capitalize(), day, ", night" if night else ""]

## Goal ribbon progress (0..1); a negative value hides the bar.
func update_goal_progress(fraction: float) -> void:
	goal_bar.visible = fraction >= 0.0
	goal_bar.value = clampf(fraction,0.0,1.0)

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
	faction_line.visible=false
	health_text.text="HP %d" % hp
	cargo_text.text="Bag %d/%d" % [carry,cap]
	update_resources(stock,stored,storage_cap)

func update_faction_status(assigned: bool,population: int,offset: Vector3,safe: bool) -> void:
	if safe:
		nav_line.text="People %d · %s" % [population,"at HQ" if assigned else "Manage HQ → give someone a job"]
	else:
		var direction := ""
		if absf(offset.z)>1.0:
			direction+="N" if offset.z<0 else "S"
		if absf(offset.x)>1.0:
			direction+="W" if offset.x<0 else "E"
		nav_line.text="People %d · HQ %s %.0fm" % [population,direction,offset.length()]

func update_gear(text: String) -> void:
	gear_line.text=text
	gear_line.visible="ranged" in text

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
	save_line.visible="failed" in value or "invalid" in value or "backup" in value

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
	# Phase 1 raid status: only worth a line when something is actually wrong.
	risk_line.visible=not (value.ends_with("SAFE") and value.contains("Gate 100/100"))
	risk_line.add_theme_color_override("font_color",Color("#b9c6b5") if value.ends_with("SAFE") else (Color("#e4c081") if value.ends_with("RECOVER") else Color("#efa58b")))

func update_observation(speed: int,goal: String,elapsed: float,safe: bool) -> void:
	speed_button.text="Stop" if not goal.is_empty() else "%d×" % speed
	speed_button.disabled=not safe or management_open
	if not goal.is_empty():
		objective_line.text="Advance · %s · %ds/120s" % [goal,int(elapsed)]

## WO-14: on Relaxed (no raids) the v0.20 Risk, Auto and Cache tabs stay out of the way; the sim code
## and its tests are unchanged and they show again on Standard and Challenge.
func set_legacy_tabs(show_legacy: bool) -> void:
	# The Risk tab (raids, the nest: all opt-in combat) shows on every difficulty: there is no
	# difficulty picker, so hiding it on Relaxed made combat unreachable (owner, 2026-12-08).
	if tab_buttons.has("risk"):
		tab_buttons["risk"].visible=true
	for key in ["auto","cache"]:
		if tab_buttons.has(key):
			tab_buttons[key].visible=show_legacy
	# One row while the icons stay at least 48 px wide on a 540 px screen; two even rows past that.
	var shown:=1
	for key in tab_buttons:
		if tab_buttons[key].visible:
			shown+=1
	tab_grid.columns=shown if shown<=9 else int(ceil(shown/2.0))

func position_tabs() -> void:
	var start:=top_panel.offset_top+top_panel.size.y+6.0
	tabs.offset_top=start
	tabs.offset_bottom=start+tabs.get_combined_minimum_size().y
	for key in tab_buttons:
		tab_buttons[key].set_pressed_no_signal(key==management_tab)
	if tab_buttons.has(management_tab):
		tab_title.text=str(tab_buttons[management_tab].get_meta("caption"))

func update_activity(fraction: float,gathering: bool,fighting: bool,cooldown: float) -> void:
	activity_bar.visible=gathering or (fighting and not management_open and cooldown>0.0)
	activity_bar.value=clampf(fraction,0.0,1.0) if gathering else clampf(1.0-cooldown/0.8,0.0,1.0)
	activity_fill.bg_color=Color("#e2bc78") if gathering else Color("#df9478")

func set_display_mode(value: String) -> void:
	display_button.text="Display: "+value.capitalize()+" · tap to change"

## While the management screen is open the top bar keeps only the clock, the goods and the goal:
## HP/bag, directions, gear and the save line come back when it closes (failures still show).
func apply_management_compact() -> void:
	bar_row.visible=not management_open
	nav_line.visible=not management_open
	if not management_open:
		return
	gear_line.visible=management_tab=="gear"
	interaction_line.visible=false
	save_line.visible="failed" in save_line.text or "invalid" in save_line.text
