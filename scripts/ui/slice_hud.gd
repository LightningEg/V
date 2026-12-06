extends CanvasLayer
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
	panel.custom_minimum_size = Vector2(365, 0)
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
	_line(column, "OUTPOST  /  CORE SLICE  v0.01", 19, Color("#e6b864"))
	health = _bar(column, Color("#8baf83"))
	cargo = _bar(column, Color("#d3ac65"))
	stock_line = _line(column, "", 15)
	objective_line = _line(column, "", 15, Color("#d6c895"))
	combat_line = _line(column, "", 15)
	interaction_line = _line(column, "", 16, Color("#f1dfbb"))
	notice_line = _line(column, "", 15, Color("#b8d0a9"))
	_line(column, "WASD / arrows · Move\nSpace / left click · Melee   E · Engage\nF · Auto-melee in fight   R · Retreat", 13, Color("#b1bdb0"))

func _line(parent: VBoxContainer, caption: String, size: int, color: Color = Color("#e7e7db")) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
