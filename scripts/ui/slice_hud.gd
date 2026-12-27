extends CanvasLayer
## The screen over the world: the mini map, a few small chips, one stack for what happens now, the bottom bar
## and the pop-ups. Icons and numbers first; everything else opens on a tap.
const Art = preload("res://scripts/ui/art.gd")
const UiTheme := preload("res://scripts/view/look/ui_theme.gd")
const Toast = preload("res://scripts/ui/components/toast.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const ReleaseGate=preload("res://scripts/core/release_gate.gd")
const DawnCard=preload("res://scripts/ui/dawn_card.gd")
const MiniMap=preload("res://scripts/ui/mini_map.gd")
const SpeedLine=preload("res://scripts/ui/speed_line.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const Kit=preload("res://scripts/ui/kit.gd")
const QuickStrip=preload("res://scripts/ui/quick_strip.gd")
const GoodsStrip=preload("res://scripts/ui/goods_strip.gd")
const GatherBar=preload("res://scripts/ui/gather_bar.gd")
const AttackPage=preload("res://scripts/ui/attack_page.gd")
const WonMoment=preload("res://scripts/ui/won_moment.gd")
## Stage 3 (M5-06): the dawn card, and its on/off switch in Settings.
var dawn_card: DawnCard
var dawn_button: Button
## A button of the attack page: "bring", "pay", "help" or "ammo".
signal raid_requested(action: String)
signal plan_requested
## The quick strip: take this weapon in hand, or open Gear on a slot.
signal weapon_requested(item: int)
signal gear_requested(slot: String)
signal dawn_command
signal free_play_command
signal speed_line_command
signal map_requested
## "Build it" on a good nobody makes yet.
signal build_requested(kind: String)
## A tile of the menu: "map", "gear", "trips" or "storage".
signal place_requested(key: String)
## The page of a good in Help: {what, id}.
signal look_requested(what: String, id: String)
## The chips, right-aligned beside the mini map.
var top_panel: HBoxContainer
var mini_map: MiniMap
## Health, goal, Resume, dawn card, toast, save line: what is not there takes no room.
var right_stack: VBoxContainer
var resume_button: Button
var clock_chip: Button
var needs_chip: Button
## In the hand's reach above the bottom bar: weapons, wear, backpack and storage.
var strip: QuickStrip
var gather_bar: GatherBar
## What the town and the backpack have, under the chips: also there while a sheet is open.
var goods: GoodsStrip
## A big wave is beaten: picture and coins, under everything that can be tapped.
var won: WonMoment
var _clock_text: Label
var _needs_text: Label
var _pause_picture: TextureRect
var _paused := false
var _top: Dictionary = {}
## The next attack: when, from where, how strong; a tap opens its page.
var attack_button: Button
var _attack: Dictionary = {}
var _attack_labels: Dictionary = {}
var _attack_key: Array = []
var attack_page: AttackPage
var _text_percent := 100
## Close to the mini map's right edge.
const STACK_LEFT := 132.0
signal inventory_requested
## "Always keep" on the storage pop-up: the Storage page, on this good.
signal keep_requested(good: String)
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
var inventory_bin: Button
var inventory_build: Button
var inventory_card: VBoxContainer
var inventory_coins: Label
## What a tapped good is: from where, for what.
var inventory_fact: Label
## To the pages of Help: how the picked good is made, and the list of all goods, also those you have none of.
var inventory_look: Button
var inventory_goods: Button
var inventory_keep: Button
## good -> {lines, build}: set by the world (BuildingInfo).
var good_info: Callable
var _inventory_key := ""
var _deleting := false
signal cache_command(action: String, kind: String, source: String)
signal pause_command
signal speed_command
signal guide_command
signal panel_requested(key: String)
signal menu_requested(action: String)
signal goal_requested
## The needs line was tapped: open Town → Needs.
signal needs_requested
var guide_button: Button
## Out of the Map without reaching for the corner.
var map_back: Button
var tab_buttons: Dictionary={}
## A dot on the Skills tab while one can be learned.
var skills_badge: Label
## M2-11: what the screen has revealed so far; null until the world applies it (then only revealed elements show).
var revealed: Variant = null
## M2-12: the one bottom-bar button that pulses softly ("" = none); it stops when tapped or after 10 s.
var pulse_key := ""
var _pulse_tween: Tween
var menu_button: Button
var menu: PanelContainer
## A tap beside a pop-up closes it.
var menu_shade: Control
var menu_buttons: Dictionary = {}
var more_buttons: Dictionary = {}
var _menu_pages: Dictionary = {}
var _show_legacy := false
var _menu_page := "home"
const MENU_WIDTH := 344.0
var clock_label: Label
var forecast_label: Label
var season_glyph: Control
var _night := false
var goal_bar: ProgressBar
## The goal row (objective line, bar, details button). Free play hides it unless a fight, walk or run uses it.
var goal_row: Button
var free_play_button: Button
var speed_line_button: Button
var speed_line: SpeedLine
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
var health: ProgressBar
var health_row: HBoxContainer
var objective_line: Label
var interaction_line: Label
var toast: Toast
## Holds a danger message below an open page, so it does not lie on what the page says.
var _toast_room: Control
var interaction_pill: PanelContainer
## Buttons stand at the right edge: the line over the joystick ends before them.
var side_buttons := false
var _last_notice := ""
var save_line: Label
var deposits_complete:=false
var management_open := false
var management_tab := "faction"
## The Map (overview) is open.
var map_open := false
var tabs: PanelContainer

func _ready() -> void:
	layer = 2
	mini_map = MiniMap.new()
	add_child(mini_map)
	speed_line = SpeedLine.new()
	add_child(speed_line)
	mini_map.tapped.connect(func(): map_requested.emit())
	_build_chips()
	_build_stack()
	interaction_pill = PanelContainer.new()
	add_child(interaction_pill)
	interaction_pill.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	interaction_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	interaction_pill.add_theme_stylebox_override("panel", _skin())
	interaction_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var interaction_content := VBoxContainer.new()
	interaction_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	interaction_pill.add_child(interaction_content)
	interaction_line = _line(interaction_content, "", 16, Kit.TITLE)

	tabs = PanelContainer.new()
	add_child(tabs)
	tabs.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tabs.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tabs.add_theme_stylebox_override("panel", Kit.plate(6, Kit.LIP, Kit.PAPER, 20))
	var choices := HBoxContainer.new()
	tabs.add_child(choices)
	for item in [["faction", "People"], ["build", "Build"], ["routes", "Trade"], ["skills", "Skills"], ["facts", "Town"]]:
		var key: String = item[0]
		# Pictures only (owner, 2026-12-24): the name is on the head of the page it opens, and on a long press.
		var button := _button(choices, "", func(): panel_requested.emit(key), 60)
		button.tooltip_text = item[1]
		Kit.set_icon(button, Kit.texture(Kit.SECTION[key][1]), 46)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.toggle_mode = true
		var plain := StyleBoxEmpty.new() # the bar itself is the plate
		plain.set_content_margin_all(5)
		for state in ["normal", "hover"]:
			button.add_theme_stylebox_override(state, plain)
		# The open one wears the colour of its sheet.
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, Kit.skin(Kit.SECTION[key][0], Kit.SECTION[key][0].darkened(0.25), 15, 2, 5))
			button.add_theme_color_override("font_%s_color" % state, Color.WHITE)
		tab_buttons[key] = button
	won = WonMoment.new()
	add_child(won)
	move_child(won, 0)
	won.purse = func() -> Vector2: return _purse().get_global_rect().get_center()
	won.landed.connect(_coins_in)
	strip = QuickStrip.new()
	strip.name = "QuickStrip"
	add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip.weapon_picked.connect(func(item: int): close_menu(); weapon_requested.emit(item))
	strip.gear_requested.connect(func(slot: String): close_menu(); gear_requested.emit(slot))
	strip.store_requested.connect(func(source: String):
		if inventory_open() and inventory_source == source:
			close_menu()
		else:
			open_inventory(source))
	gather_bar = GatherBar.new()
	add_child(gather_bar)
	gather_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	gather_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	gather_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	strip.gather_requested.connect(func(): gather_bar.visible = not gather_bar.visible)
	goods = GoodsStrip.new()
	goods.name = "GoodsStrip"
	add_child(goods)
	goods.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	goods.resized.connect(position_tabs)
	goods.tapped.connect(func():
		if inventory_open():
			close_menu()
		else:
			open_inventory("stock" if strip.storage_shown else "cargo"))
	skills_badge = Label.new()
	skills_badge.add_theme_font_size_override("font_size", 15)
	skills_badge.add_theme_color_override("font_color", Color.WHITE)
	skills_badge.add_theme_stylebox_override("normal", Kit.skin(Kit.BAD, Color.WHITE, 11, 2, 0))
	skills_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skills_badge.custom_minimum_size = Vector2(22, 0)
	skills_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_buttons["skills"].add_child(skills_badge)
	skills_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 3)
	skills_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	skills_badge.hide()
	map_back = Kit.button(self, "Back to town", func(): map_requested.emit(), true, Kit.texture("house"), 200)
	map_back.name = "MapBack"
	map_back.custom_minimum_size.y = 60
	map_back.add_theme_font_size_override("font_size", 20)
	map_back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	map_back.grow_horizontal = Control.GROW_DIRECTION_BOTH
	map_back.grow_vertical = Control.GROW_DIRECTION_BEGIN
	map_back.hide()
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
	cache_line = _line(cache_column,"",18,Kit.TITLE)
	display_button=_button(cache_column,"Display: balanced",func():display_command.emit(),48)
	_line(cache_column,"Battery: 30 FPS, reduced detail. Balanced: up to 60 FPS, adapts to the phone. Detail: 60 FPS, everything drawn.",14)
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

## A chip: a button that is as wide as its picture and number.
func _chip(width: float, tip: String, callback: Callable) -> HBoxContainer:
	var chip := _button(top_panel, "", callback, 48)
	chip.tooltip_text = tip
	chip.custom_minimum_size.x = width
	chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	Kit.picks(chip, 6)
	var line := Kit.row(chip, 5)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_bottom = -4 # the thick edge below
	line.minimum_size_changed.connect(func(): chip.custom_minimum_size.x = maxf(width, ceilf(line.get_combined_minimum_size().x) + 18.0))
	return line

func _build_chips() -> void:
	top_panel = HBoxContainer.new()
	add_child(top_panel)
	top_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top_panel.alignment = BoxContainer.ALIGNMENT_END
	top_panel.add_theme_constant_override("separation", 6)
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clock := _chip(60, "Day", func(): _open_page("clock"))
	clock_chip = clock.get_parent()
	season_glyph = Control.new()
	season_glyph.custom_minimum_size = Vector2(24, 24)
	season_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	season_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	season_glyph.draw.connect(_draw_clock)
	clock.add_child(season_glyph)
	_pause_picture = Kit.picture(clock, Kit.texture("pause"), 22, Kit.WARN)
	_pause_picture.hide()
	_clock_text = Kit.label(clock, "1", 18)
	attack_button = _chip(48, "The next attack", func(): _open_page("attack")).get_parent()
	attack_button.name = "Attack"
	var threat: HBoxContainer = attack_button.get_child(0)
	_attack_labels["icon"] = Kit.picture(threat, Kit.texture("skull"), 28)
	_attack_labels["when"] = Kit.label(threat, "", 18, Color.WHITE)
	attack_button.hide()
	var needs := _chip(64, "What your town needs", func(): needs_requested.emit())
	needs_chip = needs.get_parent()
	Kit.picture(needs, Kit.texture("triangle-alert"), 26)
	_needs_text = Kit.label(needs, "", 18)
	var more := _chip(48, "Menu", toggle_menu)
	menu_button = more.get_parent()
	Kit.picture(more, Kit.texture("menu"), 26)
	needs_chip.hide()

func _build_stack() -> void:
	right_stack = VBoxContainer.new()
	add_child(right_stack)
	right_stack.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	right_stack.add_theme_constant_override("separation", 6)
	right_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_row = Kit.row(right_stack, 6)
	health_row.alignment = BoxContainer.ALIGNMENT_END
	Kit.picture(health_row, Kit.texture("heart"), 28)
	health = _bar(health_row, Kit.FINE_FILL)
	health.custom_minimum_size = Vector2(200, 20)
	health.size_flags_horizontal = Control.SIZE_SHRINK_END
	health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health_row.hide()
	# The whole goal row is the button.
	goal_row = _button(right_stack, "", func(): goal_requested.emit(), 48)
	goal_row.tooltip_text = "Goal details"
	var goal_progress := Kit.column(goal_row, 3)
	goal_progress.alignment = BoxContainer.ALIGNMENT_CENTER
	goal_progress.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	goal_progress.offset_left = 12
	goal_progress.offset_right = -12
	objective_line = _line(goal_progress, "", 17, Kit.TITLE)
	goal_bar = _bar(goal_progress,Kit.WARN_FILL)
	goal_bar.custom_minimum_size=Vector2(0,9)
	goal_bar.max_value=1.0
	goal_bar.hide()
	resume_button = Kit.button(right_stack, "Resume", func(): pause_command.emit(), true, Kit.texture("play"), 160)
	resume_button.custom_minimum_size.y = 56
	resume_button.add_theme_font_size_override("font_size", 20)
	resume_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	resume_button.hide()
	dawn_card = DawnCard.new()
	right_stack.add_child(dawn_card)
	_toast_room = Control.new()
	_toast_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_room.hide()
	right_stack.add_child(_toast_room)
	toast = Toast.new()
	right_stack.add_child(toast)
	save_line=_line(right_stack,"",15,Kit.GOLD)
	save_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Kit.over_world(save_line, Kit.GOLD)
	save_line.hide()

## Cards and side panels start below this.
func hud_bottom() -> float:
	return SafeArea.margins(get_viewport()).y + MiniMap.SIDE

func _build_menu() -> void:
	menu_shade = Control.new()
	menu_shade.name = "MenuShade"
	add_child(menu_shade)
	menu_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_shade.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			close_menu())
	menu = PanelContainer.new()
	add_child(menu)
	menu.visibility_changed.connect(func(): menu_shade.visible = menu.visible)
	menu.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	# Stage 0 (B1): menu buttons clip their text, so without a width floor reset_size()
	# collapsed the panel to its margins and every button rendered blank.
	menu.custom_minimum_size.x = MENU_WIDTH
	menu.add_to_group("blocks_joystick")
	menu.add_theme_stylebox_override("panel", Kit.plate(12))
	var pages := VBoxContainer.new()
	menu.add_child(pages)
	for key in ["home", "settings", "more", "inventory", "clock", "attack"]:
		var page := VBoxContainer.new()
		pages.add_child(page)
		_menu_pages[key] = page
	var home: VBoxContainer = _menu_pages["home"]
	home.add_theme_constant_override("separation", 10)
	_page_head(home, "Menu")
	# Every place that has no button in the bottom bar, as tiles: nothing hides behind another page.
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	home.add_child(grid)
	for item in [["map", "Map", "map"], ["gear", "Gear", "gear"], ["trips", "Trips", "trips"], ["storage", "Storage", "package"]]:
		var key: String = item[0]
		menu_buttons[key] = _menu_tile(grid, item[1], item[2], func(): close_menu(); place_requested.emit(key))
	menu_buttons["trips"].hide()
	guide_button = _menu_tile(grid, "Help", "circle-help", func(): close_menu(); guide_command.emit())
	menu_buttons["settings"] = _menu_tile(grid, "Settings", "cog", func(): _show_menu_page("settings"))
	menu_buttons["more"] = _menu_tile(grid, "More", "plus", func(): _show_menu_page("more"))
	menu_buttons["start_over"] = _button(home, "Start over", func(): close_menu(); restart_command.emit(), 48)
	menu_buttons["start_over"].add_theme_color_override("font_color", Kit.BAD)
	menu_buttons["start_over"].add_theme_color_override("font_hover_color", Kit.BAD)
	_build_inventory(_menu_pages.inventory)
	_build_clock(_menu_pages.clock)
	attack_page = AttackPage.new()
	_menu_pages.attack.add_child(attack_page)
	attack_page.closed.connect(close_menu)
	attack_page.plan.connect(func(): plan_requested.emit())
	attack_page.asked.connect(func(action: String): raid_requested.emit(action))
	attack_page.minimum_size_changed.connect(_fit_attack)
	var settings: VBoxContainer = _menu_pages["settings"]
	_page_head(settings, "Settings", func(): _show_menu_page("home"))
	sound_button = _button(settings, "Sound: on", func(): sound_command.emit(), 48)
	display_button = _button(settings, "Display: balanced", func(): display_command.emit(), 48)
	text_button = _button(settings, "Text size: 100%", func(): text_command.emit(), 48)
	dawn_button = _button(settings, "Morning report: on", func(): dawn_command.emit(), 48)
	free_play_button = _button(settings, "Free play: on", func(): free_play_command.emit(), 48)
	speed_line_button = _button(settings, "Speed line: off", func(): speed_line_command.emit(), 48)
	menu_buttons["save"] = _button(settings, "Save", func(): _menu_action("save"), 48)
	for item in [[sound_button, "bell"], [display_button, "sun"], [text_button, "search"], [dawn_button, "clock"], [free_play_button, "play"], [speed_line_button, "hourglass"], [menu_buttons["save"], "download"]]:
		Kit.set_icon(item[0], Kit.texture(item[1]), 28, Kit.TITLE)
		item[0].alignment = HORIZONTAL_ALIGNMENT_LEFT
	var more: VBoxContainer = _menu_pages["more"]
	_page_head(more, "More", func(): _show_menu_page("home"))
	# Stage 2: only sheets this release shows (ReleaseGate) and, on Standard/Challenge, Cache and Auto.
	for item in [["army", "Army"], ["explore", "Explore"], ["chains", "Chains"], ["cache", "Cache"], ["auto", "Auto"]]:
		var key: String = item[0]
		more_buttons[key] = _button(more, item[1], func(): close_menu(); panel_requested.emit(key), 48)
	set_legacy_tabs(false)
	close_menu()

## The head of a pop-up: its name and a big way out; `back` leads to the page before it.
func _page_head(page: VBoxContainer, title: String, back: Callable = Callable()) -> Label:
	var line := Kit.row(page, 8)
	if back.is_valid():
		Kit.button(line, "", back, false, Kit.texture("undo-2"), 52).tooltip_text = "Back"
	var name_label := Kit.title(line, title, 24)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.close_button(line, close_menu)
	return name_label

func _menu_tile(parent: Control, caption: String, art: String, action: Callable) -> Button:
	var b := _button(parent, caption, action, 92)
	Kit.set_icon(b, Kit.texture(art), 44)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("h_separation", 2)
	return b

## Time: the date, the winter, pause and speed.
func _build_clock(page: VBoxContainer) -> void:
	page.add_theme_constant_override("separation", 8)
	clock_label = _page_head(page, "")
	forecast_label = Kit.label(page, "", 16, Kit.QUIET, true)
	var row := Kit.row(page, 6)
	pause_button = Kit.button(row, "", func(): close_menu(); pause_command.emit(), false, Kit.texture("pause"))
	pause_button.tooltip_text = "Pause"
	speed_button = Kit.button(row, "1×", func(): speed_command.emit())
	speed_button.tooltip_text = "Speed"

## The skull chip: how many are left while they are here, else only a quiet skull. Its page is attack_page.gd.
func update_attack(view: Dictionary) -> void:
	_attack = view
	if attack_open():
		attack_page.refresh(view)
	var here: bool = view["here"]
	var boss := str(view["boss"]) if here and view["party"].has(view["boss"]) else ""
	var key := [view["on"], here, view["left"], boss]
	if key == _attack_key:
		return
	_attack_key = key
	attack_button.visible = view["on"]
	_attack_labels["when"].visible = here
	_attack_labels["when"].text = "%d left" % int(view["left"])
	var look := "%s%s" % [here, boss]
	if str(attack_button.get_meta("state", "")) != look:
		attack_button.set_meta("state", look)
		if here:
			for kind in ["normal", "hover", "pressed"]:
				attack_button.add_theme_stylebox_override(kind, Kit.key(Kit.BAD, Kit.BAD.darkened(0.35), 14, 6))
		else:
			Kit.picks(attack_button, 6)
		Kit.repaint(_attack_labels["icon"], Kit.enemy_texture(boss) if boss != "" else Kit.texture("skull"))

## Where the coins are: behind the storage tile (the backpack while there is none yet).
func _purse() -> Button:
	return strip.store if strip.store.visible else strip.bag

func _coins_in() -> void:
	var tile := _purse()
	tile.pivot_offset = tile.size * 0.5
	var bump := tile.create_tween()
	bump.tween_property(tile, "scale", Vector2.ONE * 1.22, 0.08)
	bump.tween_property(tile, "scale", Vector2.ONE, 0.2)

func attack_open() -> bool:
	return menu.visible and _menu_page == "attack"

func _fit_attack() -> void:
	if attack_open():
		menu.reset_size()
		_place_menu_horizontally()

## Storage and backpack: pictures and numbers; one card below for the tapped good.
func _build_inventory(page: VBoxContainer) -> void:
	page.add_theme_constant_override("separation", 6)
	var header := Kit.row(page, 6)
	for source in ["stock","cargo"]:
		var tab := _button(header, "Storage" if source=="stock" else "Backpack", func(): open_inventory(source), 48)
		Kit.set_icon(tab, Kit.texture("package" if source=="stock" else "backpack"), 28)
		inventory_tabs[source]=tab
		tab.toggle_mode=true
		UiTheme.style_tab(tab)
		tab.add_theme_font_size_override("font_size", 16)
	inventory_coins = Kit.coins(header, "0").get_child(1)
	Kit.close_button(header, close_menu)
	var amount_row := Kit.row(page, 10)
	inventory_capacity = Kit.label(amount_row, "", 17)
	inventory_meter = _bar(amount_row, Kit.FINE_FILL)
	inventory_meter.custom_minimum_size.y = 16
	inventory_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inventory_scroll = ScrollContainer.new()
	inventory_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.minimum_size_changed.connect(_fit_inventory)
	page.add_child(inventory_scroll)
	inventory_grid = GridContainer.new()
	inventory_grid.columns = 5
	inventory_grid.add_theme_constant_override("h_separation", 5)
	inventory_grid.add_theme_constant_override("v_separation", 5)
	inventory_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inventory_scroll.add_child(inventory_grid)
	inventory_grid.minimum_size_changed.connect(_fit_inventory)
	inventory_card = Kit.card(page, 6)
	var title_row := Kit.row(inventory_card, 8)
	var words := Kit.column(title_row, 2)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	inventory_title = _line(words,"",20,Kit.TITLE)
	Kit.head(inventory_title, 20)
	inventory_detail = _line(words,"",15,Kit.QUIET)
	inventory_build = Kit.button(title_row, "Build it", func():
		var kind := str(inventory_build.get_meta("kind", ""))
		close_menu()
		build_requested.emit(kind), true, null, 96)
	inventory_bin = Kit.button(title_row, "", func():
		_deleting = not _deleting
		inventory_requested.emit(), false, Kit.texture("trash-2"), 48)
	inventory_bin.tooltip_text = "Delete"
	inventory_fact = Kit.label(inventory_card, "", 15, Kit.QUIET, true)
	inventory_look = Kit.button(inventory_card, "How to get it", func(): look_requested.emit("good", inventory_good), false, Kit.texture("circle-help"))
	inventory_keep = Kit.button(page, "Choose what is always kept", func(): keep_requested.emit(inventory_good), true, Kit.texture("shield"))
	inventory_goods = Kit.button(page, "All goods and how to get them", func(): look_requested.emit("goods", ""), false, Kit.texture("circle-help"))
	var amounts := HBoxContainer.new()
	inventory_card.add_child(amounts)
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
	inventory_delete.add_theme_color_override("font_color",Kit.BAD)

func _inventory_item(good: String) -> Button:
	if inventory_items.has(good):
		return inventory_items[good]
	var item: Button = Kit.tile(inventory_grid, Kit.good_texture(good), "0", false, func():
		# A second tap puts the card away.
		inventory_good = "" if inventory_good == good else good
		inventory_amount.value = 1
		_deleting = false
		inventory_requested.emit())
	item.name = "Good_" + good
	var words: VBoxContainer = item.get_child(0)
	words.add_theme_constant_override("separation", 0)
	Kit.label(words, Kit.words(good), 15, Kit.QUIET).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.minimum_size_changed.connect(_fit_inventory)
	item.tooltip_text = Kit.words(good)
	inventory_items[good] = item
	return item

func item_label(good: String) -> Label:
	return inventory_items[good].get_child(0).get_child(1)

## The stock and bag chips, and a short good on another sheet ("good" already picked).
func open_inventory(source: String, good: String = "") -> void:
	inventory_source = source
	inventory_good = good
	_deleting = false
	inventory_scroll.scroll_vertical = 0
	if not inventory_open():
		_open_page("inventory")
	inventory_requested.emit()

func inventory_open() -> bool:
	return menu.visible and _menu_page=="inventory"

## `stock`: stored goods; `held`: per good what is kept as reserve and for sites.
## Tiles and the big number say what can be spent.
func refresh_inventory(ledger, reserved: Dictionary, fighting: bool, stock: Dictionary = {}, held: Dictionary = {}, coins: int = 0) -> void:
	var stored := inventory_source=="stock"
	for key in inventory_tabs:
		inventory_tabs[key].set_pressed_no_signal(key==inventory_source)
	var contents: Dictionary = ledger.cargo_snapshot() if not stored else (ledger.stock_snapshot() if stock.is_empty() else stock)
	var used: int = ledger.stock_total() if stored else ledger.cargo_total()
	var cap: int = ledger.storage_capacity if stored else ledger.cargo_capacity
	if int(contents.get(inventory_good, 0)) == 0:
		inventory_good = ""
	var key := var_to_str([stored, contents, int(ledger.cargo_snapshot().get(inventory_good, 0)), used, cap, reserved, held, fighting, coins, inventory_good, _deleting])
	if key == _inventory_key:
		for good in inventory_items:
			inventory_items[good].set_pressed_no_signal(good == inventory_good)
		return
	_inventory_key = key
	inventory_coins.text = str(coins)
	inventory_capacity.text = "%d/%d" % [used, cap]
	inventory_meter.max_value = maxi(1, cap)
	inventory_meter.value = used
	(inventory_meter.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = _fill_color(used, cap)
	var kept := {}
	var place := 0
	for good in ProductionMap.by_chain():
		var total := int(contents.get(good, 0))
		if total > 0:
			var parts: Dictionary = held.get(good, {}) if stored else {"reserve": int(reserved.get(good, 0))}
			# Of the stock everything that a price cannot use: the same number as on the prices.
			kept[good] = total - mini(total, ledger.available(good)) if stored else mini(total, int(parts.get("reserve", 0)))
			var item := _inventory_item(good)
			item.show()
			if item.get_index() != place:
				item.get_parent().move_child(item, place)
			place += 1
			item_label(good).text = str(total - kept[good])
			item_label(good).add_theme_color_override("font_color", Kit.TEXT if total > kept[good] else Kit.WARN)
		elif inventory_items.has(good):
			inventory_items[good].hide()
	for good in inventory_items:
		inventory_items[good].set_pressed_no_signal(good == inventory_good)
	inventory_scroll.visible = not kept.is_empty()
	var picked := inventory_good != ""
	inventory_card.get_parent().visible = picked or kept.is_empty()
	inventory_detail.visible = picked
	inventory_bin.visible = picked and not fighting
	inventory_fact.visible = picked
	inventory_look.visible = picked
	inventory_goods.visible = not picked
	inventory_keep.visible = stored
	inventory_amount.get_parent().visible = picked and _deleting
	inventory_build.visible = false
	if not picked:
		inventory_title.text = "Empty"
	else:
		var total := int(contents[inventory_good])
		inventory_title.text = "%s  %d" % [Kit.words(inventory_good), total - kept[inventory_good]]
		var in_bag := int(ledger.cargo_snapshot().get(inventory_good, 0)) if stored else 0
		var said := _kept_words(kept[inventory_good], held.get(inventory_good, {}) if stored else {})
		if in_bag > 0:
			said.append("%d in your backpack: Deposit to use" % in_bag)
		inventory_detail.text = "\n".join(said)
		inventory_detail.visible = not said.is_empty()
		var info: Dictionary = good_info.call(inventory_good) if good_info.is_valid() else {}
		inventory_fact.text = "\n".join(PackedStringArray(info.get("lines", [])))
		inventory_build.visible = str(info.get("build", "")) != ""
		inventory_build.set_meta("kind", str(info.get("build", "")))
		var free: int = ledger.available(inventory_good) if stored else total - kept[inventory_good]
		inventory_delete.disabled=fighting or free<=0
		inventory_max.disabled=inventory_delete.disabled
		inventory_amount.editable=not inventory_delete.disabled
		inventory_amount.max_value=maxi(free,1)
	_fit_inventory()

## Why a price cannot use all that is there.
static func _kept_words(kept: int, parts: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	if kept <= 0:
		return out
	var sites := mini(kept, int(parts.get("sites", 0)))
	var reserve := mini(kept - sites, int(parts.get("reserve", 0)))
	if parts.is_empty() or sites + reserve == 0:
		out.append("%d kept" % kept)
		return out
	if sites > 0:
		out.append("%d kept for building sites" % sites)
	if reserve > 0:
		out.append("%d kept as reserve" % reserve)
	if kept - sites - reserve > 0:
		out.append("%d on the way" % (kept - sites - reserve))
	return out

static func _fill_color(used: int, cap: int) -> Color:
	return Kit.BAD_FILL if used >= cap else (Kit.WARN_FILL if used * 10 >= cap * 9 else Kit.FINE_FILL)

## Measure the fixed rows at the current text scale. Only the goods list scrolls.
func _fit_inventory() -> void:
	if not inventory_open():
		return
	var lower := get_viewport().get_visible_rect().size.y - SafeArea.margins(get_viewport()).w - navigation_height() - 178.0
	var height := menu.get_combined_minimum_size().y
	if inventory_scroll.visible:
		_fit_tiles()
		var fixed := height - inventory_scroll.custom_minimum_size.y
		var room := maxf(52, lower - menu.offset_top - fixed)
		var list_height := minf(inventory_grid.get_combined_minimum_size().y, room)
		inventory_scroll.custom_minimum_size.y = list_height
		height = fixed + list_height
	menu.offset_bottom = menu.offset_top + height

## As many tiles in a row as the longest name leaves room for; at a larger text size they are fewer and taller.
func _fit_tiles() -> void:
	var need := Vector2(94, 76)
	for good in inventory_items:
		if inventory_items[good].visible:
			need = need.max((inventory_items[good].get_child(0) as Control).get_combined_minimum_size() + Vector2(4, 12))
	var room := menu.offset_right - menu.offset_left - 28.0
	inventory_grid.columns = clampi(int((room + 5.0) / (need.x + 5.0)), 2, 5)
	var side := Vector2(floorf((room + 5.0) / inventory_grid.columns) - 5.0, need.y)
	for good in inventory_items:
		if inventory_items[good].custom_minimum_size != side:
			inventory_items[good].custom_minimum_size = side

func _menu_action(action: String) -> void:
	close_menu()
	menu_requested.emit(action)

func toggle_menu() -> void:
	if menu.visible:
		close_menu()
	else:
		_open_page("home")

## Every pop-up opens on top of everything else, with the closing shade right below it.
func _open_page(page: String) -> void:
	if page == "attack" and not _attack.is_empty():
		attack_page.open(_attack)
	_show_menu_page(page)
	move_child(menu_shade, -1)
	# The strip stays in reach: from the backpack to the storage is one tap too.
	move_child(strip, -1)
	move_child(menu, -1)
	menu.show()

func clock_open() -> bool:
	return menu.visible and _menu_page == "clock"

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
	elif _menu_page == "attack":
		width = minf(420.0 if _text_percent <= 115 else 516.0, get_viewport().get_visible_rect().size.x - m.x - m.z)
	menu.offset_left = -m.z - width

func navigation_height() -> float:
	if not tabs.visible:
		return 0.0
	return tabs.get_combined_minimum_size().y + 8.0 + (strip.get_combined_minimum_size().y + STRIP_GAP if strip.visible else 0.0)

const STRIP_GAP := 6.0
const GOODS_GAP := 6.0

func _skin() -> StyleBoxFlat:
	var style := Kit.plate(12)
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

## Show what the town has earned (M2-11): bottom-bar buttons and the storage on the strip.
## A button that appears fades in over 200 ms.
func apply_reveal(keys: Dictionary) -> void:
	revealed = keys
	strip.storage_shown = keys.has("storage")
	for key in ["routes", "skills", "facts"]:
		var wanted: bool = keys.has("trade" if key == "routes" else key)
		var button: Button = tab_buttons.get(key)
		if button == null:
			continue
		if wanted and not button.visible:
			button.modulate.a = 0.0
			create_tween().tween_property(button, "modulate:a", 1.0, 0.2)
		button.visible = wanted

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

## The chips and the health bar: {hp, max_hp, fighting, needs: int, building}. Nothing happens when nothing changed, so the HUD tick costs nothing.
func update_top(state: Dictionary) -> void:
	if state == _top:
		return
	_top = state.duplicate()
	var calm: bool = not state["building"]
	health_row.visible = state["fighting"] or int(state["hp"]) < int(state["max_hp"])
	health.max_value = int(state["max_hp"])
	health.value = int(state["hp"])
	health.tooltip_text = "Health %d/%d" % [state["hp"], state["max_hp"]]
	(health.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Kit.BAD_FILL if int(state["hp"]) <= int(state["max_hp"]) * 0.35 else Kit.FINE_FILL
	needs_chip.visible = calm and int(state["needs"]) > 0
	_needs_text.text = str(state["needs"])

## A skill can be learned now.
func update_skills_badge(on: bool) -> void:
	skills_badge.visible = on
	skills_badge.text = "!"

func _draw_clock() -> void:
	var center := season_glyph.size * 0.5
	if _night:
		season_glyph.draw_circle(center, 10, Color("#5a7fc0"), true, -1, true)
		season_glyph.draw_circle(center + Vector2(4,-3), 8, Kit.CARD, true, -1, true)
	else:
		season_glyph.draw_circle(center, 6, Color("#f0a31c"), true, -1, true)
		for i in 8:
			var ray := Vector2.RIGHT.rotated(i * TAU / 8.0)
			season_glyph.draw_line(center + ray * 8, center + ray * 12, Color("#f0a31c"), 2.5, true)

## Day and season on the chip; the words are on the clock page.
func update_clock(season: String, day: int, night: bool) -> void:
	if _night != night:
		_night = night
		season_glyph.queue_redraw()
	var colors := {"spring": Kit.GOOD, "summer": Kit.COIN, "autumn": Kit.WARN, "winter": Color("#1f5fa8")}
	var text := "%s %d" % [season.capitalize(), day]
	if clock_label.text != text:
		clock_label.text = text
		_clock_text.text = str(day)
		clock_chip.tooltip_text = text
		for label in [clock_label, _clock_text]:
			label.add_theme_color_override("font_color", colors.get(season, Color.WHITE))

## Goal ribbon progress (0..1); a negative value hides the bar.
func update_goal_progress(fraction: float) -> void:
	goal_bar.visible = fraction >= 0.0
	goal_bar.value = clampf(fraction,0.0,1.0)

func _line(parent: Control, caption: String, font_size: int, color: Color = Kit.TEXT) -> Label:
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
	fill.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("fill",fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color=Kit.WELL
	bg.border_color=Kit.LIP
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(8)
	bar.add_theme_stylebox_override("background",bg)
	parent.add_child(bar)
	return bar

func set_management(value: bool) -> void:
	management_open=value
	cache_panel.visible=value and management_tab=="cache"

## Paused: a big Resume button stands beside the mini map, and the clock shows the pause sign.
func set_paused_state(value: bool) -> void:
	_paused = value
	resume_button.visible = value
	season_glyph.visible = not value
	_pause_picture.visible = value
	Kit.set_icon(pause_button, Kit.texture("play" if value else "pause"))
	pause_button.tooltip_text = "Resume" if value else "Pause"

func set_sound_state(value: bool) -> void:
	sound_button.text="Sound: on" if value else "Sound: off"

func update_cache(stock: Dictionary,total: int,cap: int,available: bool) -> void:
	cache_panel.visible=management_open and management_tab=="cache"
	(cache_panel.get_child(0) as Control).modulate.a = 1.0 if available else 0.65
	cache_line.text="Cache %d/%d · W %d  S %d  F %d" % [total,cap,stock["wood"],stock["scrap"],stock["food"]]

## The next notice is said even when it is the same as the last one: a button that refuses twice answers twice.
func say_again() -> void:
	_last_notice = ""

## The goal row's delivery text, the line over the joystick, and a new notice as a toast.
func update_notice(progress: Dictionary,goals: Dictionary,interaction: String,notice: String) -> void:
	var complete := int(progress["wood"]) >= int(goals["wood"]) and int(progress["scrap"]) >= int(goals["scrap"])
	deposits_complete=complete
	objective_line.text="Deliveries complete ✓" if complete else "HQ delivery · wood %d/%d · scrap %d/%d" % [mini(int(progress["wood"]),int(goals["wood"])),goals["wood"],mini(int(progress["scrap"]),int(goals["scrap"])),goals["scrap"]]
	if interaction_line.text!=interaction:
		interaction_line.text=interaction
		_fit_pill()
	interaction_line.visible=not interaction.is_empty()
	interaction_pill.visible = interaction_line.visible and not menu.visible
	interaction_line.tooltip_text = interaction
	if notice != _last_notice:
		_last_notice = notice
		if not notice.begins_with("Gathered ") and notice != interaction and notice not in ["Resumed.", "Walk near resources to gather."]:
			toast.push(notice)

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
	save_line.visible="failed" in value or "invalid" in value or "backup" in value or value.begins_with("Recovered") or value.begins_with("Not saved:")

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	for panel in [top_panel, right_stack, tabs, cache_panel]:
		panel.offset_left = m.x
		panel.offset_right = -m.z
	mini_map.position = Vector2(m.x, m.y)
	speed_line.position = Vector2(m.x, m.y + mini_map.size.y + 6.0)
	top_panel.offset_left = m.x + STACK_LEFT
	right_stack.offset_left = m.x + STACK_LEFT
	top_panel.offset_top = m.y
	top_panel.offset_bottom = m.y + 48.0
	right_stack.offset_top = m.y + 54.0
	tabs.offset_bottom = -m.w
	tabs.offset_top = -m.w - tabs.get_combined_minimum_size().y
	cache_panel.offset_bottom = -m.w
	goods.offset_left = m.x + STACK_LEFT
	goods.offset_right = -m.z
	goods.offset_top = m.y + 48.0 + GOODS_GAP
	strip.offset_left = m.x
	strip.offset_right = -m.z
	strip.room = get_viewport().get_visible_rect().size.x - m.x - m.z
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

func position_tabs() -> void:
	menu.offset_top = top_panel.offset_top + 56.0
	var m := SafeArea.margins(get_viewport())
	tabs.offset_top = -m.w - tabs.get_combined_minimum_size().y
	strip.offset_bottom = -m.w - tabs.get_combined_minimum_size().y - STRIP_GAP
	strip.offset_top = strip.offset_bottom - strip.get_combined_minimum_size().y
	gather_bar.offset_right = -m.z
	gather_bar.offset_bottom = strip.offset_top - 6.0
	gather_bar.offset_top = gather_bar.offset_bottom - gather_bar.get_combined_minimum_size().y
	gather_bar.offset_left = gather_bar.offset_right - gather_bar.get_combined_minimum_size().x
	goods.offset_bottom = goods.offset_top + goods.get_combined_minimum_size().y
	right_stack.offset_top = goods.offset_top + (goods.get_combined_minimum_size().y + GOODS_GAP if goods.visible else 0.0)
	map_back.offset_bottom = -m.w - navigation_height() - 10.0
	map_back.offset_top = map_back.offset_bottom - map_back.get_combined_minimum_size().y
	map_back.visible = map_open and not menu.visible
	interaction_pill.offset_left = m.x
	_fit_pill()
	interaction_pill.offset_bottom = -m.w - navigation_height() - 176.0
	interaction_pill.offset_top = interaction_pill.offset_bottom - interaction_pill.get_combined_minimum_size().y
	_toast_room.visible = menu.visible and toast.visible and toast.active.get("urgent", false)
	if _toast_room.visible:
		_toast_room.custom_minimum_size.y = maxf(0.0, menu.offset_top + menu.size.y - right_stack.offset_top - _toast_room.position.y)
	for key in tab_buttons:
		tab_buttons[key].set_pressed_no_signal(management_open and key == management_tab)

## The line over the joystick is as wide as its words, so it does not lie over the hero.
func _fit_pill() -> void:
	var m := SafeArea.margins(get_viewport())
	var words := interaction_line.get_theme_font("font").get_string_size(interaction_line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, interaction_line.get_theme_font_size("font_size")).x
	var room := get_viewport().get_visible_rect().size.x - m.x - m.z - (128.0 if side_buttons else 0.0)
	var wide := words + interaction_pill.get_theme_stylebox("panel").get_minimum_size().x + 6.0
	var beside := get_viewport().get_visible_rect().size.x * 0.5 - 34.0 - m.x
	# Large letters: two lines beside the hero instead of one across him.
	var two := wide > beside
	if two:
		wide = maxf(beside, wide * 0.5 + 40.0)
	interaction_line.clip_text = not two
	interaction_line.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if two else TextServer.OVERRUN_TRIM_ELLIPSIS
	interaction_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if two else TextServer.AUTOWRAP_OFF
	interaction_pill.anchor_right = 0.0
	interaction_pill.offset_right = m.x + minf(room, wide)

func set_text_size(percent: int) -> void:
	_text_percent = percent
	text_button.text = "Text size: %d%%" % percent

func set_dawn_card(on: bool) -> void:
	dawn_button.text = "Morning report: on" if on else "Morning report: off"
	if not on and dawn_card.visible:
		dawn_card.dismiss()

func set_free_play(on: bool) -> void:
	free_play_button.text = "Free play: on" if on else "Free play: off (guided start)"

func set_speed_line(on: bool) -> void:
	speed_line_button.text = "Speed line: on" if on else "Speed line: off"
	speed_line.show_line(on)

func set_display_mode(value: String) -> void:
	display_button.text="Display: "+value.capitalize()+" · tap to change"
