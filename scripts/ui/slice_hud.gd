extends CanvasLayer
const UiTheme := preload("res://scripts/view/look/ui_theme.gd")
const Toast = preload("res://scripts/ui/components/toast.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const ReleaseGate=preload("res://scripts/core/release_gate.gd")
const DawnCard=preload("res://scripts/ui/dawn_card.gd")
## Stage 3 (M5-06): the dawn card under the top bar, and its on/off switch in Settings.
var dawn_card: DawnCard
var dawn_button: Button
signal dawn_command
signal free_play_command
var top_panel: PanelContainer
signal inventory_requested
signal discard_requested(kind: String, source: String, amount: int)
var inventory_source := "stock"
var inventory_good := ""
var inventory_items := {}
var inventory_capacity: Label
var inventory_meter: ProgressBar
var inventory_scroll: ScrollContainer
var inventory_grid: GridContainer
var inventory_amount: SpinBox
var inventory_title: Label
var inventory_detail: Label
var inventory_delete: Button
var inventory_tabs := {}
var inventory_max: Button
signal cache_command(action: String, kind: String, source: String)
signal pause_command
signal speed_command
signal guide_command
signal panel_requested(key: String)
signal menu_requested(action: String)
signal storage_requested
signal good_requested(kind: String)
signal goal_requested
## The needs line was tapped: open Facts → Needs.
signal needs_requested
var guide_button: Button
var tab_buttons: Dictionary={}
## M2-11: what the screen has revealed so far; null until the world applies it (then only revealed elements show).
var revealed: Variant = null
var bars_row: HBoxContainer
## M2-12: the one bottom-bar button that pulses softly ("" = none); it stops when tapped or after 10 s.
var pulse_key := ""
var _pulse_tween: Tween
var menu_button: Button
var menu: PanelContainer
var menu_buttons: Dictionary = {}
var more_buttons: Dictionary = {}
var _menu_pages: Dictionary = {}
var _show_legacy := false
var _menu_page := "home"
## Readable top bar (UI audit, GDD 21): every stored good as an icon chip, a storage meter that
## warns before it is full, the day/season clock and a goal bar under the objective.
const GOODS := ["wood", "scrap", "food", "water", "planks", "fuel", "metal", "tools", "medicine", "components", "stone", "bricks", "flax", "cloth", "clothes", "bread"]
const ProductionMap=preload("res://scripts/core/production_map.gd")
const ALWAYS_SHOWN := ["wood", "scrap", "food", "water"]
const MENU_WIDTH := 240.0
var quiet_world := false
## Units per good that cannot be spent (protected reserve + site promises); set by the world.
var held_back: Dictionary = {}
var clock_label: Label
var season_glyph: Control
var _night := false
var resource_strip: HBoxContainer
var hud_rows: VBoxContainer
var status_column: VBoxContainer
var coin_chip: Label
var good_popup: PopupPanel
var good_fact: Label
var _chip_targets: Dictionary = {}
var _chip_tweens: Dictionary = {}
var resource_chips: Dictionary = {}
var storage_chip: Button
var goal_bar: ProgressBar
## The goal row (objective line, bar, details button). Free play hides it unless a fight, walk or run uses it.
var goal_row: HBoxContainer
## One line naming the most urgent thing that is stuck (scripts/ui/town_needs.gd); hidden when nothing is.
var needs_button: Button
var free_play_button: Button
var health_text: Label
var cargo_text: Label
signal restart_command
signal sound_command
signal display_command
signal text_command
var text_button: Button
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
var toast: Toast
var interaction_pill: PanelContainer
var _last_notice := ""
var gear_line: Label
var save_line: Label
var activity_bar: ProgressBar
var activity_fill: StyleBoxFlat
var deposits_complete:=false
var management_open := false
var management_tab := "faction"
## Stage 2: the Map (overview) is open; the Map button shows pressed.
var map_open := false
var tabs: PanelContainer

func _ready() -> void:
	layer = 2
	var panel := PanelContainer.new()
	top_panel=panel
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 12
	panel.offset_right = -12
	panel.offset_top = 12
	# M2-10: the four rows must stay within 190 px at 540x960, so the HUD panel is tighter than the others.
	var hud_skin := _skin()
	hud_skin.content_margin_top = 4
	hud_skin.content_margin_bottom = 4
	panel.add_theme_stylebox_override("panel",hud_skin)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	hud_rows = column
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",2)
	panel.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	season_glyph = Control.new()
	season_glyph.custom_minimum_size = Vector2(24,24)
	season_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	season_glyph.draw.connect(_draw_clock)
	top.add_child(season_glyph)
	clock_label = _line(top,"OUTPOST",17,Color("#e8c681"))
	clock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock_label.size_flags_stretch_ratio = 1.95
	speed_button=_button(top,"1×",func():speed_command.emit(),48)
	pause_button = _button(top,"Pause",func(): pause_command.emit(),48)
	menu_button = _button(top, "Menu", func(): toggle_menu(), 48)
	menu_button.tooltip_text = "Menu"
	var resources := HBoxContainer.new()
	column.add_child(resources)
	var resource_scroll := ScrollContainer.new()
	resource_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resource_scroll.custom_minimum_size.y = 36
	resource_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	resource_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	resources.add_child(resource_scroll)
	resource_strip = HBoxContainer.new()
	resource_strip.add_theme_constant_override("separation", 10)
	resource_scroll.add_child(resource_strip)
	for kind in GOODS:
		resource_chips[kind] = _chip(resource_strip, kind)
	storage_chip = _button(resources, "", func(): storage_requested.emit(), 36)
	storage_chip.flat = true
	storage_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	storage_chip.clip_text = false
	coin_chip = _line(resources, "", 16, Color("#e8c681"))
	coin_chip.hide()
	good_popup = PopupPanel.new()
	add_child(good_popup)
	good_popup.add_theme_stylebox_override("panel", _skin())
	good_fact = Label.new()
	good_fact.add_theme_font_size_override("font_size", 16)
	good_fact.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	good_popup.add_child(good_fact)
	var bars := HBoxContainer.new()
	bars_row = bars
	column.add_child(bars)
	health = _bar(bars,Color("#43785c"))
	cargo = _bar(bars,Color("#946127"))
	health.custom_minimum_size.y = 30
	cargo.custom_minimum_size.y = 30
	health_text = _bar_text(health)
	cargo_text = _bar_text(cargo)
	for bar in [health, cargo]:
		var hero_button := Button.new()
		hero_button.flat = true
		hero_button.focus_mode = Control.FOCUS_NONE
		hero_button.tooltip_text = "Hero"
		bar.add_child(hero_button)
		hero_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hero_button.pressed.connect(func(): panel_requested.emit("gear"))
	goal_row = HBoxContainer.new()
	column.add_child(goal_row)
	var goal_progress := VBoxContainer.new()
	goal_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_row.add_child(goal_progress)
	objective_line = _line(goal_progress, "", 17, Color("#e8c681"))
	var goal_button := _button(goal_row, "▸", func(): goal_requested.emit(), 30)
	goal_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	goal_button.custom_minimum_size.x = 48
	goal_button.tooltip_text = "Goal details"
	goal_bar = _bar(goal_progress,Color("#e2bc78"))
	goal_bar.custom_minimum_size=Vector2(0,6)
	goal_bar.max_value=1.0
	goal_bar.hide()
	needs_button = _button(column, "", func(): needs_requested.emit(), 34)
	needs_button.flat = true
	needs_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	needs_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	needs_button.add_theme_font_size_override("font_size", 15)
	needs_button.add_theme_color_override("font_color", Color("#f0c776"))
	needs_button.hide()

	status_column = VBoxContainer.new()
	add_child(status_column)
	status_column.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	status_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stock_line = _line(status_column, "", 16)
	stock_line.hide()
	faction_line = _line(status_column,"",15)
	faction_line.hide()
	interaction_pill = PanelContainer.new()
	add_child(interaction_pill)
	interaction_pill.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	interaction_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	interaction_pill.add_theme_stylebox_override("panel", _skin())
	interaction_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var interaction_content := VBoxContainer.new()
	interaction_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interaction_pill.add_child(interaction_content)
	interaction_line = _line(interaction_content, "", 16, Color("#e9e0bb"))
	activity_bar = _bar(interaction_content, Color("#e2bc78"))
	activity_bar.custom_minimum_size=Vector2(0,5)
	activity_bar.max_value=1.0
	activity_fill=activity_bar.get_theme_stylebox("fill") as StyleBoxFlat
	activity_bar.hide()

	toast = Toast.new()
	add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	dawn_card = DawnCard.new()
	add_child(dawn_card)
	dawn_card.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	dawn_card.layout_changed.connect(position_tabs)

	nav_line = _line(status_column,"",14,Color("#b1bdb0"))
	gear_line = _line(status_column,"",13,Color("#d7be82"))
	gear_line.hide()
	save_line=_line(status_column,"",12,Color("#a7b9a3"))
	save_line.hide()
	tabs = PanelContainer.new()
	add_child(tabs)
	tabs.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tabs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tabs.add_theme_stylebox_override("panel", _skin())
	var choices := HBoxContainer.new()
	tabs.add_child(choices)
	for item in [["faction", "People", "tabs/people"], ["build", "Build", "tabs/build"], ["routes", "Trade", "tabs/trade"], ["valley", "Map", "tabs/valley"], ["facts", "Facts", "tabs/facts"]]:
		var key: String = item[0]
		var button := _button(choices, item[1], func(): panel_requested.emit(key), 62)
		button.add_theme_font_size_override("font_size", 15)
		button.icon = load("res://assets/ui/icons/%s.svg" % item[2])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width", 24)
		button.toggle_mode = true
		UiTheme.style_tab(button)
		tab_buttons[key] = button
	_build_menu()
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
	cache_panel.visible=false
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _build_menu() -> void:
	menu = PanelContainer.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	# Stage 0 (B1): menu buttons clip their text, so without a width floor reset_size()
	# collapsed the panel to its margins and every button rendered blank.
	menu.custom_minimum_size.x = MENU_WIDTH
	menu.add_to_group("blocks_joystick")
	menu.add_theme_stylebox_override("panel", _skin())
	var pages := VBoxContainer.new()
	menu.add_child(pages)
	for key in ["home", "settings", "more", "inventory"]:
		var page := VBoxContainer.new()
		pages.add_child(page)
		_menu_pages[key] = page
	var home: VBoxContainer = _menu_pages["home"]
	menu_buttons["resume"] = _button(home, "Resume", func(): _menu_action("resume"), 48)
	menu_buttons["hero"] = _button(home, "Hero · Traits & weapons", func(): close_menu(); panel_requested.emit("gear"), 48)
	menu_buttons["inventory"] = _button(home, "Inventory", func():
		_show_menu_page("inventory")
		inventory_requested.emit(), 48)
	_build_inventory(_menu_pages.inventory)
	menu_buttons["settings"] = _button(home, "Settings", func(): _show_menu_page("settings"), 48)
	menu_buttons["save"] = _button(home, "Save", func(): _menu_action("save"), 48)
	guide_button = _button(home, "Help", func(): close_menu(); guide_command.emit(), 48)
	menu_buttons["more"] = _button(home, "More", func(): _show_menu_page("more"), 48)
	# Stage 2: when More would hold nothing but the restart (Relaxed, R1), Home carries it instead.
	menu_buttons["start_over"] = _button(home, "Start over…", func(): close_menu(); restart_command.emit(), 48)
	var settings: VBoxContainer = _menu_pages["settings"]
	sound_button = _button(settings, "Sound", func(): sound_command.emit(), 48)
	display_button = _button(settings, "Display: balanced", func(): display_command.emit(), 48)
	text_button = _button(settings, "Text size: 100%", func(): text_command.emit(), 48)
	dawn_button = _button(settings, "Dawn card: on", func(): dawn_command.emit(), 48)
	free_play_button = _button(settings, "Free play: on", func(): free_play_command.emit(), 48)
	_button(settings, "Back", func(): _show_menu_page("home"), 48)
	var more: VBoxContainer = _menu_pages["more"]
	# Stage 2: only sheets this release shows (ReleaseGate) and, on Standard/Challenge, Cache and Auto.
	for item in [["army", "Army"], ["explore", "Explore"], ["chains", "Chains"], ["cache", "Cache"], ["auto", "Auto"]]:
		var key: String = item[0]
		more_buttons[key] = _button(more, item[1], func(): close_menu(); panel_requested.emit(key), 48)
	_button(more, "Restart session…", func(): close_menu(); restart_command.emit(), 48)
	_button(more, "Back", func(): _show_menu_page("home"), 48)
	set_legacy_tabs(false)
	close_menu()

func _build_inventory(page: VBoxContainer) -> void:
	page.add_theme_constant_override("separation", 6)
	var header := HBoxContainer.new()
	page.add_child(header)
	_line(header, "Inventory", 20, Color("#ffe2a2")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _button(header,"Back",func(): _show_menu_page("home"),48)
	back.custom_minimum_size.x = 96
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	var tabs_row := HBoxContainer.new()
	page.add_child(tabs_row)
	for source in ["stock","cargo"]:
		var tab := _button(tabs_row, "Storage" if source=="stock" else "Backpack", func():
			inventory_source=source
			inventory_good=""
			inventory_scroll.scroll_vertical=0
			inventory_requested.emit(), 48)
		inventory_tabs[source]=tab
		tab.toggle_mode=true
		UiTheme.style_tab(tab)
	inventory_capacity = _line(page, "", 16)
	inventory_meter = _bar(page, Color("#78c7a3"))
	inventory_meter.custom_minimum_size.y = 8
	inventory_scroll = ScrollContainer.new()
	inventory_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inventory_scroll.follow_focus = true
	page.minimum_size_changed.connect(_fit_inventory)
	page.add_child(inventory_scroll)
	inventory_grid = GridContainer.new()
	inventory_grid.columns = 2
	inventory_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_scroll.add_child(inventory_grid)
	inventory_grid.minimum_size_changed.connect(_fit_inventory)
	page.add_child(HSeparator.new())
	inventory_title = _line(page,"",18,Color("#ffe2a2"))
	inventory_detail = _line(page,"",15,Color("#d4e5d9"))
	var amounts := HBoxContainer.new()
	page.add_child(amounts)
	inventory_amount=SpinBox.new()
	inventory_amount.min_value=1
	inventory_amount.step=1
	inventory_amount.custom_minimum_size=Vector2(112,48)
	amounts.add_child(inventory_amount)
	inventory_max=_button(amounts,"Max",func(): inventory_amount.value=inventory_amount.max_value,48)
	inventory_delete=_button(amounts,"Delete…",func():
		if inventory_amount.get_line_edit().has_focus():
			inventory_amount.apply()
		discard_requested.emit(inventory_good,inventory_source,int(inventory_amount.value)),48)
	inventory_delete.add_theme_color_override("font_color",Color("#ffb794"))

func _inventory_item(good: String) -> Button:
	if inventory_items.has(good):
		return inventory_items[good]
	var item := _button(inventory_grid, good.capitalize(), func():
		if inventory_good != good:
			inventory_good = good
			inventory_amount.value = 1
		inventory_requested.emit(), 52)
	item.toggle_mode = true
	UiTheme.style_tab(item)
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.icon = load("res://assets/ui/icons/goods/%s.svg" % good)
	item.add_theme_constant_override("icon_max_width", 24)
	item.add_theme_constant_override("h_separation", 8)
	item.add_theme_font_size_override("font_size", 16)
	inventory_items[good] = item
	return item

func inventory_open() -> bool:
	return menu.visible and _menu_page=="inventory"

func refresh_inventory(ledger, reserved: Dictionary, fighting: bool) -> void:
	var stored := inventory_source=="stock"
	for key in inventory_tabs:
		inventory_tabs[key].set_pressed_no_signal(key==inventory_source)
	var contents: Dictionary = ledger.stock_snapshot() if stored else ledger.cargo_snapshot()
	var used: int = ledger.stock_total() if stored else ledger.cargo_total()
	var cap: int = ledger.storage_capacity if stored else ledger.cargo_capacity
	inventory_capacity.text = "%d / %d slots    ·    %s" % [used, cap, "Full" if used >= cap else "%d empty" % (cap-used)]
	inventory_meter.max_value = maxi(1, cap)
	inventory_meter.value = used
	(inventory_meter.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color("#ff947e") if used >= cap else Color("#78c7a3")
	var first := ""
	for good in ledger.KINDS:
		if contents[good] > 0:
			if first.is_empty():
				first = good
			var item := _inventory_item(good)
			item.show()
			item.text = "%s  ·  %d" % [good.capitalize(), contents[good]]
			item.tooltip_text = item.text
		elif inventory_items.has(good):
			inventory_items[good].hide()
	if contents.get(inventory_good, 0) == 0:
		inventory_good = first
		inventory_amount.value = 1
	for good in inventory_items:
		inventory_items[good].set_pressed_no_signal(good == inventory_good)
	inventory_scroll.visible = used > 0
	var total := int(contents.get(inventory_good,0))
	var free := 0
	if total>0:
		free=ledger.available(inventory_good) if stored else maxi(0,total-int(reserved.get(inventory_good,0)))
	inventory_title.text = "%s  ·  %d available" % [inventory_good.capitalize(),free] if total > 0 else ("Storage is empty" if stored else "Backpack is empty")
	inventory_detail.text = "%d total   ·   %d protected" % [total, total-free]
	if fighting:
		inventory_detail.text = "Finish combat before deleting goods."
	elif total == 0:
		inventory_detail.text = "Deposit goods at HQ, a Drop point or a Warehouse." if stored else "Walk near resources to gather."
	elif free == 0:
		inventory_detail.text = "Reserved for the town or building plans." if stored else "Return supplies at HQ or a Warehouse."
	inventory_amount.get_parent().visible = total > 0
	inventory_delete.disabled=fighting or free==0
	inventory_max.disabled=inventory_delete.disabled
	inventory_amount.editable=not inventory_delete.disabled
	inventory_amount.max_value=maxi(free,1)
	_fit_inventory()

## Measure the fixed rows at the current text scale. Only the goods list scrolls.
func _fit_inventory() -> void:
	if not inventory_open():
		return
	var lower := get_viewport().get_visible_rect().size.y - SafeArea.margins(get_viewport()).w - navigation_height() - 228.0
	var height := menu.get_combined_minimum_size().y
	if inventory_scroll.visible:
		var fixed := height - inventory_scroll.custom_minimum_size.y
		var room := maxf(52, lower - menu.offset_top - fixed)
		var list_height := minf(inventory_grid.get_combined_minimum_size().y, room)
		inventory_scroll.custom_minimum_size.y = list_height
		height = fixed + list_height
	menu.offset_bottom = menu.offset_top + height

func _menu_action(action: String) -> void:
	close_menu()
	menu_requested.emit(action)

func toggle_menu() -> void:
	if menu.visible:
		close_menu()
	else:
		_show_menu_page("home")
		move_child(menu, -1)
		menu.show()

func close_menu() -> void:
	menu.hide()

func _show_menu_page(page: String) -> void:
	_menu_page = page
	for key in _menu_pages:
		_menu_pages[key].visible = key == _menu_page
	menu.reset_size()
	_place_menu_horizontally()

func _place_menu_horizontally() -> void:
	var m := SafeArea.margins(get_viewport())
	menu.offset_right = -m.z
	var width := MENU_WIDTH
	if _menu_page == "inventory":
		width = minf(516.0, get_viewport().get_visible_rect().size.x - m.x - m.z)
		inventory_grid.columns = 2 if width >= 440.0 else 1
	menu.offset_left = -m.z - width

func navigation_height() -> float:
	return tabs.get_combined_minimum_size().y + 8.0 if tabs.visible else 0.0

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

## One resource chip: the good's icon and its stored amount.
func _chip(parent: Control, kind: String) -> HBoxContainer:
	var chip := HBoxContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.custom_minimum_size.y = 30
	chip.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			good_requested.emit(kind))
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
	label.add_theme_color_override("font_color",Color("#fff9e9"))
	label.add_theme_color_override("font_outline_color",Color("#0d201b"))
	label.add_theme_constant_override("outline_size",4)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bar.add_child(label)
	return label

## Stored goods as icon chips: wood, scrap, food and water always, other goods once there are some.
## `held` (Stage 0, B6): units per good that cannot be spent; the chip shows the rest.
func update_resources(stock: Dictionary, stored: int, storage_cap: int, held: Dictionary = {}) -> void:
	for kind in GOODS:
		var chip: HBoxContainer = resource_chips[kind]
		var amount := int(stock.get(kind,0))
		chip.visible = amount > 0 or (revealed == null and ALWAYS_SHOWN.has(kind)) or (revealed != null and revealed.has("goods:" + kind))
		var label := chip.get_child(1) as Label
		# Stage 0 (B6): the number is what you can spend; the protected reserve and goods
		# promised to building sites are held back and named in the tooltip.
		var parts: Dictionary = held.get(kind, {}) if held.get(kind) is Dictionary else {"reserve": int(held.get(kind, 0))}
		var reserve := mini(amount, int(parts.get("reserve", 0)))
		var sites := mini(amount - reserve, int(parts.get("sites", 0)))
		var words := PackedStringArray(["%s %d" % [kind.capitalize(), amount]])
		if reserve > 0:
			words.append("%d kept as reserve" % reserve)
		if sites > 0:
			words.append("%d promised to building sites" % sites)
		if reserve + sites > 0:
			words.append("%d to spend" % (amount - reserve - sites))
		chip.tooltip_text = " · ".join(words)
		amount -= reserve + sites
		if not _chip_targets.has(kind):
			label.text = str(amount)
		elif _chip_targets[kind] != amount:
			if _chip_tweens.has(kind):
				_chip_tweens[kind].kill()
			var tween := create_tween()
			tween.tween_method(func(count: float): label.text = str(roundi(count)), float(label.text), float(amount), 0.2)
			_chip_tweens[kind] = tween
		_chip_targets[kind] = amount
	var share := float(stored) / float(maxi(1,storage_cap))
	storage_chip.text = ("FULL %d/%d" if stored >= storage_cap else "%d/%d") % [stored,storage_cap]
	storage_chip.add_theme_color_override("font_color",Color("#ef8f78") if share >= 1.0 else (Color("#f0c776") if share >= 0.9 else Color("#cfd8c8")))
	storage_chip.tooltip_text = "Storage used. When it is full, gatherers cannot drop off."

## Show what the town has earned (M2-11): bottom-bar buttons, the HP/bag row and the storage meter.
## A button that appears fades in over 200 ms.
func apply_reveal(keys: Dictionary) -> void:
	revealed = keys
	for key in ["routes", "valley", "facts"]:
		var wanted: bool = keys.has("trade" if key == "routes" else key)
		var button: Button = tab_buttons.get(key)
		if button == null:
			continue
		if wanted and not button.visible:
			button.modulate.a = 0.0
			create_tween().tween_property(button, "modulate:a", 1.0, 0.2)
		button.visible = wanted
	bars_row.visible = keys.has("bag")
	storage_chip.visible = keys.has("storage")

func set_pulse(key: String) -> void:
	stop_pulse()
	var button: Button = tab_buttons.get(key)
	if key == "" or button == null or not button.visible:
		return
	pulse_key = key
	button.pressed.connect(stop_pulse, CONNECT_ONE_SHOT)
	_pulse_tween = create_tween().set_loops(5)
	_pulse_tween.tween_property(button, "self_modulate", Color(1.35, 1.2, 0.75), 1.0)
	_pulse_tween.tween_property(button, "self_modulate", Color.WHITE, 1.0)
	_pulse_tween.finished.connect(stop_pulse)

func stop_pulse() -> void:
	if _pulse_tween != null:
		_pulse_tween.kill()
		_pulse_tween = null
	var button: Button = tab_buttons.get(pulse_key)
	if button != null:
		button.self_modulate = Color.WHITE
		if button.pressed.is_connected(stop_pulse):
			button.pressed.disconnect(stop_pulse)
	pulse_key = ""

func update_coins(coins: int, discovered: bool) -> void:
	coin_chip.visible = discovered
	coin_chip.text = "◉ %d" % coins
	coin_chip.tooltip_text = "Coins"

## What a tapped good is: `lines` come from BuildingInfo.good_lines.
func show_good_fact(title: String, lines: Array) -> void:
	good_fact.text = title.to_upper() + "\n" + "\n".join(PackedStringArray(lines))
	var width := minf(440.0, get_viewport().get_visible_rect().size.x - 48.0)
	good_fact.custom_minimum_size.x = width
	good_fact.size = Vector2(width, 0)
	good_popup.popup_centered(Vector2i(int(width), int(good_fact.get_minimum_size().y)) + Vector2i(26, 16))

## The most urgent need and how many more there are; [] hides the line.
func update_needs(rows: Array) -> void:
	needs_button.visible = not rows.is_empty()
	if rows.is_empty():
		return
	var more := " (+%d)" % (rows.size() - 1) if rows.size() > 1 else ""
	needs_button.text = "!%s %s → %s" % [more, rows[0]["text"], rows[0]["fix"]]
	needs_button.tooltip_text = "What your town needs"

func _draw_clock() -> void:
	var center := season_glyph.size * 0.5
	if _night:
		season_glyph.draw_circle(center, 9, Color("#bddafa"), true, -1, true)
		season_glyph.draw_circle(center + Vector2(4,-3), 8, Color("#102019"), true, -1, true)
	else:
		season_glyph.draw_circle(center, 5, Color("#ffda8c"), true, -1, true)
		for i in 8:
			var ray := Vector2.RIGHT.rotated(i * TAU / 8.0)
			season_glyph.draw_line(center + ray * 7.5, center + ray * 11, Color("#ffda8c"), 2, true)

## The clock replaces the old brand text: day, season and night at a glance.
func update_clock(season: String, day: int, night: bool, planning: bool = false) -> void:
	var colors := {"spring": Color("#84dbab"), "summer": Color("#e8c681"), "autumn": Color("#efaa74"), "winter": Color("#9dc9ee")}
	if _night != night:
		_night = night
		season_glyph.queue_redraw()
	clock_label.add_theme_color_override("font_color", Color("#e8c681") if planning else colors.get(season, Color.WHITE))
	season_glyph.visible = not planning
	speed_button.visible = not planning
	clock_label.text = "Planning (paused)" if planning else "%s %d" % [season.capitalize(), day]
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
	bar.custom_minimum_size=Vector2(80,23)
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
	cache_panel.visible=value and management_tab=="cache"

func set_paused_state(value: bool) -> void:
	pause_button.text="Resume" if value else "Pause"
	menu_buttons["hero"].disabled=value
	menu_buttons["hero"].text="Resume for Hero" if value else "Hero · Traits & weapons"

func set_sound_state(value: bool) -> void:
	sound_button.text="Sound" if value else "Muted"

func update_cache(stock: Dictionary,total: int,cap: int,available: bool) -> void:
	cache_panel.visible=management_open and management_tab=="cache"
	(cache_panel.get_child(0) as Control).modulate.a = 1.0 if available else 0.65
	cache_line.text="Cache %d/%d · W %d  S %d  F %d" % [total,cap,stock["wood"],stock["scrap"],stock["food"]]

func update_view(hp: int,max_hp: int,carry: int,cap: int,stock: Dictionary,bag: Dictionary,stored: int,storage_cap: int,progress: Dictionary,goals: Dictionary,combat: String,interaction: String,notice: String) -> void:
	health.max_value=max_hp
	health.value=hp
	(health.get_theme_stylebox("fill") as StyleBoxFlat).bg_color=Color("#dc927b") if hp<=max_hp*0.35 else Color("#43785c")
	cargo.max_value=cap
	cargo.value=carry
	(cargo.get_theme_stylebox("fill") as StyleBoxFlat).bg_color=Color("#f2ce85") if carry>=cap else Color("#946127")
	stock_line.text="Wood %d · Scrap %d · Food %d  |  %d/%d" % [stock["wood"],stock["scrap"],stock["food"],stored,storage_cap]
	var complete := int(progress["wood"]) >= int(goals["wood"]) and int(progress["scrap"]) >= int(goals["scrap"])
	deposits_complete=complete
	objective_line.text="Deliveries complete ✓" if complete else "Optional · HQ delivery  ·  wood %d/%d  ·  scrap %d/%d" % [mini(int(progress["wood"]),int(goals["wood"])),goals["wood"],mini(int(progress["scrap"]),int(goals["scrap"])),goals["scrap"]]
	interaction_line.text=interaction
	interaction_line.visible=not interaction.is_empty()
	interaction_pill.visible = interaction_line.visible and not inventory_open()
	interaction_line.tooltip_text = interaction
	if notice != _last_notice:
		_last_notice = notice
		if not notice.begins_with("Gathered ") and notice != interaction and notice not in ["Resumed.", "Walk near resources to gather."]:
			toast.push(notice)
	health.tooltip_text="Health %d/%d" % [hp,max_hp]
	cargo.tooltip_text="Carry %d/%d (W%d S%d F%d)" % [carry,cap,bag["wood"],bag["scrap"],bag["food"]]
	faction_line.text="HP %d/%d  ·  Bag %d/%d  ·  W%d S%d F%d" % [hp,max_hp,carry,cap,bag["wood"],bag["scrap"],bag["food"]]
	faction_line.visible=false
	health_text.text="HP %d" % hp
	cargo_text.text = ("Bag full  ·  %d/%d" if carry >= cap else "Bag %d/%d  ·  Traits ›") % [carry,cap]
	update_resources(stock,stored,storage_cap,held_back)

## Stage 0: on Relaxed the world carries no floating status text; People lives in the
## People tab and the HQ distance on the Map.
func set_quiet_world(quiet: bool) -> void:
	quiet_world = quiet
	nav_line.visible = not quiet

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
	gear_line.visible=management_open or "ranged" in text

func update_next_goal(opening: bool,first_building: bool,lands: int,assigned: bool) -> void:
	if not deposits_complete:
		return
	if not assigned:
		objective_line.text="Tip · People → Balance for me"
	elif opening and not first_building:
		objective_line.text="Tip · A Depot or Warehouse shortens supply trips"
	elif lands==1:
		objective_line.text="Next · Claim an adjacent section"
	else:
		objective_line.text="Explore regions · specialize your faction"

func update_save_status(value: String) -> void:
	save_line.text=value
	# Stage 0: the save line only appears when something is wrong; normal saves are silent.
	save_line.visible="failed" in value or "invalid" in value or "backup" in value or value.begins_with("Recovered")

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	for panel in [top_panel, tabs, cache_panel, status_column]:
		panel.offset_left = m.x
		panel.offset_right = -m.z
	top_panel.offset_top = m.y
	tabs.offset_bottom = -m.w
	tabs.offset_top = -m.w - tabs.get_combined_minimum_size().y
	cache_panel.offset_bottom = -m.w
	_place_menu_horizontally()
	position_tabs()


func update_observation(speed: int,goal: String,elapsed: float,safe: bool) -> void:
	speed_button.text="Stop" if not goal.is_empty() else "%d×" % speed
	speed_button.disabled=not safe or management_open
	if not goal.is_empty():
		objective_line.text="Advance · %s · %ds/120s" % [goal,int(elapsed)]

func set_legacy_tabs(show_legacy: bool) -> void:
	_show_legacy = show_legacy
	for key in ["cache", "auto"]:
		more_buttons[key].visible = _show_legacy
	more_buttons["army"].visible = ReleaseGate.open("army")
	more_buttons["explore"].visible = ReleaseGate.open("frontier") or ReleaseGate.open("expeditions")
	more_buttons["chains"].visible = ReleaseGate.open("chains")
	var any_more := false
	for key in more_buttons:
		any_more = any_more or more_buttons[key].visible
	menu_buttons["more"].visible = any_more
	menu_buttons["start_over"].visible = not any_more

func position_tabs() -> void:
	menu.offset_top = top_panel.offset_top + top_panel.size.y + 6.0
	status_column.offset_top = menu.offset_top
	toast.offset_top = menu.offset_top + 6.0
	toast.offset_left = 32.0
	toast.offset_right = -32.0
	if dawn_card != null:
		dawn_card.offset_top = menu.offset_top + 6.0
		dawn_card.offset_left = 24.0
		dawn_card.offset_right = -24.0
		dawn_card.offset_bottom = dawn_card.offset_top
		if dawn_card.visible:
			toast.offset_top = dawn_card.offset_top + dawn_card.get_combined_minimum_size().y + 6.0
	var m := SafeArea.margins(get_viewport())
	interaction_pill.offset_left = m.x
	interaction_pill.offset_right = -m.z
	interaction_pill.offset_bottom = -m.w - navigation_height() - 176.0
	interaction_pill.offset_top = interaction_pill.offset_bottom - interaction_pill.get_combined_minimum_size().y
	for key in tab_buttons:
		tab_buttons[key].set_pressed_no_signal((management_open and key == management_tab) or (key == "valley" and map_open))

func update_activity(fraction: float,gathering: bool,fighting: bool,cooldown: float) -> void:
	activity_bar.visible=gathering or (fighting and not management_open and cooldown>0.0)
	activity_bar.value=clampf(fraction,0.0,1.0) if gathering else clampf(1.0-cooldown/0.8,0.0,1.0)
	activity_fill.bg_color=Color("#e2bc78") if gathering else Color("#df9478")

func set_text_size(percent: int) -> void:
	text_button.text = "Text size: %d%%" % percent

func set_dawn_card(on: bool) -> void:
	dawn_button.text = "Dawn card: on" if on else "Dawn card: off"
	if not on and dawn_card.visible:
		dawn_card.dismiss()

func set_free_play(on: bool) -> void:
	free_play_button.text = "Free play: on" if on else "Free play: off (guided start)"

func set_display_mode(value: String) -> void:
	display_button.text="Display: "+value.capitalize()+" · tap to change"
