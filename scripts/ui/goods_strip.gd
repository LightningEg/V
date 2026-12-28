extends ScrollContainer
## Every good at a glance beside the mini map (owner, 2026-12-23: "a strip that just tells me how much is in the city
## stock and how much is in my inventory without me clicking"): a picture, under it what the town can spend (the number
## every price goes by; a small +N is there too, but kept for sites or as reserve), and on an amber mark what the backpack holds. Goods nobody has take no room; what does not fit is a swipe away.
## Made once per good; a refresh that finds nothing changed costs one comparison.
signal tapped

const Kit = preload("res://scripts/ui/kit.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
const TouchSizes = preload("res://scripts/ui/touch_sizes.gd")
const BAG := Color("#ffc13d")
const PICTURE := 28
var _row: HBoxContainer
var _cells: Dictionary = {}
var _key: Array = []
var _scale := 1.0

func _init() -> void:
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_theme_stylebox_override("panel", Kit.plate(4, Kit.LIP, Kit.PAPER, 14))
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 5)
	_row.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_row)

func _make(good: String) -> Dictionary:
	var both := HBoxContainer.new()
	both.name = "Good_" + good
	both.add_theme_constant_override("separation", 5)
	both.mouse_filter = Control.MOUSE_FILTER_PASS
	var line := ColorRect.new()
	line.color = Kit.LIP
	line.custom_minimum_size = Vector2(2, 0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	both.add_child(line)
	var box := VBoxContainer.new()
	both.add_child(box)
	box.add_theme_constant_override("separation", -3)
	box.custom_minimum_size.x = 38
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.tooltip_text = preload("res://scripts/ui/kit.gd").words(good)
	var top := Kit.row(box, 1)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.picture(top, Kit.good_texture(good), PICTURE)
	var bag := Kit.label(top, "", 15, Kit.INK)
	bag.add_theme_stylebox_override("normal", Kit.skin(BAG, BAG, 7, 0, 3))
	bag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var under := Kit.row(box, 2)
	under.alignment = BoxContainer.ALIGNMENT_CENTER
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var town := Kit.label(under, "", 16)
	var kept := Kit.label(under, "", 15, Kit.QUIET)
	_row.add_child(both)
	TouchSizes.apply(both, _scale)
	return {"box": both, "line": line, "bag": bag, "town": town, "kept": kept}

func refresh(sim, text: float) -> void:
	var stock: Dictionary = sim.inventory.stock_snapshot()
	var cargo: Dictionary = sim.inventory.cargo_snapshot()
	var free := {}
	for good in stock:
		free[good] = sim.inventory.available(good)
	var key := [stock, free, cargo, text]
	if key == _key:
		return
	_key = key
	if text != _scale:
		_scale = text
		TouchSizes.apply(self, text)
	var place := 0
	var chain := -1
	for good in ProductionMap.by_chain():
		var has := int(stock.get(good, 0))
		var mine := int(cargo.get(good, 0))
		var spend := int(free.get(good, 0))
		if has + mine <= 0:
			if _cells.has(good):
				_cells[good]["box"].hide()
			continue
		if not _cells.has(good):
			_cells[good] = _make(good)
			_row.move_child(_cells[good]["box"], place)
		place = _cells[good]["box"].get_index() + 1
		var c: Dictionary = _cells[good]
		c["box"].show()
		# A thin line where the next chain begins: wood and what it becomes, scrap and what it becomes.
		var mine_is := ProductionMap.chain_of(good)
		c["line"].visible = chain >= 0 and mine_is != chain
		chain = mine_is
		if c.get("shows") == [has, spend, mine]: # only the numbers that changed
			continue
		c["shows"] = [has, spend, mine]
		c["town"].text = str(spend)
		c["kept"].text = "+%d" % (has - spend)
		c["kept"].visible = has > spend
		c["town"].add_theme_color_override("font_color", Kit.TEXT if spend > 0 else Kit.QUIET)
		c["bag"].text = str(mine)
		c["bag"].visible = mine > 0

## [what the town can spend, backpack] as shown, for tests.
func shown(good: String) -> Array:
	if not _cells.has(good) or not _cells[good]["box"].visible:
		return [0, 0]
	return [int(_cells[good]["town"].text), int(_cells[good]["bag"].text) if _cells[good]["bag"].visible else 0]

var _down := Vector2.INF
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = event.position
		elif _down.is_finite() and event.position.distance_to(_down) < 12.0:
			tapped.emit()
			_down = Vector2.INF
