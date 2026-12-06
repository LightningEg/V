extends CanvasLayer
signal cache_command(action: String, kind: String, source: String)
signal pause_command
signal restart_command
signal sound_command
var cache_panel: VBoxContainer
var cache_line: Label
var kind_select: OptionButton
var source_select: OptionButton
var pause_button: Button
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

func _ready() -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(340, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.13, 0.12, 0.92)
	style.border_color = Color("#748677")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	_line(column, "OUTPOST  /  FACTION SLICE  v0.02", 19, Color("#e6b864"))
	health = _bar(column, Color("#8baf83"))
	cargo = _bar(column, Color("#d3ac65"))
	stock_line = _line(column, "", 15)
	objective_line = _line(column, "", 15, Color("#d6c895"))
	combat_line = _line(column, "", 15)
	faction_line = _line(column, "", 14, Color("#d6c895"))
	nav_line = _line(column, "", 13, Color("#b1bdb0"))
	interaction_line = _line(column, "", 16, Color("#f1dfbb"))
	notice_line = _line(column, "", 15, Color("#b8d0a9"))
	_line(column, "WASD / arrows · Move\nSpace / left click · Melee   E · Engage\nF · Auto-melee in fight   R · Safe return   Esc · Pause", 13, Color("#b1bdb0"))

	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	pause_button = _button(buttons, "Pause", func(): pause_command.emit())
	_button(buttons, "Restart", func(): restart_command.emit())
	sound_button = _button(buttons,"Sound on",func(): sound_command.emit())
	cache_panel = VBoxContainer.new()
	column.add_child(cache_panel)
	cache_line = _line(cache_panel, "", 14, Color("#cbd9c0"))
	kind_select = OptionButton.new()
	for kind in ["wood", "scrap", "food"]:
		kind_select.add_item(kind)
	cache_panel.add_child(kind_select)
	var moves := HBoxContainer.new()
	cache_panel.add_child(moves)
	_button(moves, "Cache 10", func(): cache_command.emit("cache", kind_select.get_item_text(kind_select.selected), "stock"))
	_button(moves, "Recover 10", func(): cache_command.emit("recover", kind_select.get_item_text(kind_select.selected), "cache"))
	source_select = OptionButton.new()
	for source in ["cargo", "stock", "cache"]:
		source_select.add_item(source)
	cache_panel.add_child(source_select)
	_button(cache_panel, "Discard surplus 10…", func(): cache_command.emit("discard", kind_select.get_item_text(kind_select.selected), source_select.get_item_text(source_select.selected)))

func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(callback)
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func set_paused_state(value: bool) -> void:
	pause_button.text = "Resume" if value else "Pause"

func update_cache(stock: Dictionary, total: int, cap: int, available: bool) -> void:
	cache_panel.visible = available
	cache_line.text = "CACHE %d/%d · W%d S%d F%d" % [total, cap, stock["wood"], stock["scrap"], stock["food"]]

func _line(parent: VBoxContainer, caption: String, size: int, color: Color = Color("#e7e7db")) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 300
	parent.add_child(label)
	return label

func _bar(parent: VBoxContainer, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 20
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#34423b")
	bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_color_override("font_color", Color("#ffffff"))
	bar.add_theme_font_size_override("font_size", 13)
	parent.add_child(bar)
	return bar

func update_view(hp: int, max_hp: int, carry: int, cap: int, stock: Dictionary, bag: Dictionary, stored: int, storage_cap: int, progress: Dictionary, goals: Dictionary, combat: String, interaction: String, notice: String) -> void:
	health.max_value = max_hp
	health.value = hp
	cargo.max_value = cap
	cargo.value = carry
	stock_line.text = "HP %d/%d   Backpack %d/%d\nCarry  W %d  S %d  F %d\nHQ %d/%d  ·  W %d  S %d  F %d" % [hp, max_hp, carry, cap, bag["wood"], bag["scrap"], bag["food"], stored, storage_cap, stock["wood"], stock["scrap"], stock["food"]]
	var complete := int(progress["wood"]) >= int(goals["wood"]) and int(progress["scrap"]) >= int(goals["scrap"])
	objective_line.text = ("DEPOSIT OBJECTIVE  ✓" if complete else "DEPOSIT OBJECTIVE") + "\nWood %d/%d  ·  Scrap %d/%d" % [mini(int(progress["wood"]), int(goals["wood"])), goals["wood"], mini(int(progress["scrap"]), int(goals["scrap"])), goals["scrap"]]
	combat_line.text = combat
	interaction_line.text = interaction
	notice_line.text = notice

func update_faction_status(assigned: bool, population: int, gold: int, offset: Vector3, safe: bool) -> void:
	faction_line.text = "Recruits %d · Gold %d\n%s" % [population,gold,"Worker assigned ✓" if assigned else "Next: assign a gathering recruit at HQ"]
	if safe:
		nav_line.text = "HQ · Manage workers, trade and cache"
	else:
		var direction := ""
		if absf(offset.z) > 1.0:
			direction += "N" if offset.z < 0 else "S"
		if absf(offset.x) > 1.0:
			direction += "W" if offset.x < 0 else "E"
		nav_line.text = "HQ %s · %.1fm" % [direction,offset.length()]

func set_sound_state(value: bool) -> void:
	sound_button.text = "Sound on" if value else "Sound off"
