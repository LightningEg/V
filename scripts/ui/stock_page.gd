extends VBoxContainer
## The Storage page of the Town sheet. All goods of the town in one list, whatever building they lie in: how much is free
## to use, and between which floor and ceiling the town keeps it (owner, 2026-12-27: "50 floor and 200 ceiling. I would
## rather the game calculates this as a %"). Both work by themselves; a tap opens one good, where they can be changed.
## Reads sim_shelf.gd; every change is one sim command.
const Kit = preload("res://scripts/ui/kit.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
signal command(cmd: Dictionary)
signal build_store
signal look(good: String)
var open := ""
var changed := true

## A good was just opened: its card is brought into view, the lower rows open below the edge of the sheet.
var _bring := false

func pick(good: String) -> void:
	open = good
	_bring = good != ""
	changed = true

## What is drawn; the page is made anew when it differs.
static func facts(sim) -> Dictionary:
	var ledger = sim.inventory
	var shelf = sim.shelf
	var used: Dictionary = shelf.used()
	var rows: Array = []
	for good in ProductionMap.by_chain():
		if not ledger.KINDS.has(good):
			continue
		var stock: int = ledger.stock_of(good)
		if stock == 0 and not used.has(good) and not shelf.own.has(good) and not sim.job_board.safe.has(good):
			continue
		rows.append({"good": good, "free": ledger.available(good), "sites": ledger.site_reserved_total(good), "reserve": mini(int(ledger.reserves.get(good, 0)), stock),
			"floor": shelf.floor_of(good), "ceiling": shelf.top(good), "auto_floor": shelf.is_auto(good, "floor"), "auto_ceiling": shelf.is_auto(good, "ceiling"),
			"lock": sim.job_board.safe.has(good), "over": sim.dealer.spare(good) if sim.dealer.can_sell(good) else 0, "wanted": sim.dealer.villages().any(func(id): return sim.neighbors.def(id)["wants"].has(good))})
	return {"rows": rows, "used": ledger.stock_total(), "capacity": ledger.storage_capacity, "sells": shelf.sells, "post": sim.neighbors.trade_slots() > 0}

func show_facts(data: Dictionary) -> void:
	Kit.clear(self)
	var used := int(data["used"])
	var cap := int(data["capacity"])
	var full := used >= cap
	var head := Kit.row(self)
	Kit.picture(head, Kit.texture("package"), 36)
	Kit.title(head, "%d/%d" % [used, cap], 24, Kit.BAD if full else Kit.TITLE)
	if full:
		Kit.title(head, "FULL", 20, Kit.BAD)
	var meter := ProgressBar.new()
	meter.name = "StorageMeter"
	meter.show_percentage = false
	meter.max_value = maxf(1.0, float(cap))
	meter.value = float(used)
	meter.custom_minimum_size = Vector2(0, 18)
	meter.add_theme_stylebox_override("background", Kit.skin(Kit.WELL, Kit.LIP, 8, 1, 0))
	meter.add_theme_stylebox_override("fill", Kit.skin(Kit.BAD_FILL if full else Kit.FINE_FILL, Kit.LIP, 8, 0, 0))
	add_child(meter)
	if full:
		Kit.button(self, "Build more storage", func(): build_store.emit(), true).name = "BuildStorage"
	var line := Kit.row(self, 8)
	Kit.label(line, "Sell above the ceiling", 17)
	Kit.space(line)
	var on := bool(data["sells"])
	var b := Kit.button(line, "On" if on else "Off", func():
		command.emit({"cmd": "jobs", "action": "sell_over", "on": not on})
		changed = true, on, Kit.texture("coins"), 96)
	b.name = "SellOver"
	Kit.label(self, "Never sold below the floor. Building and machines may use all of it." if bool(data["post"]) else "Needs a Trading post. Never sold below the floor.", 15, Kit.QUIET, true)
	for row in data["rows"]:
		_row(row)
		if row["good"] == open:
			_card(row, cap)
			if _bring:
				_show_card.call_deferred(get_child(get_child_count() - 1))
	_bring = false

func _show_card(card: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(card) or not card.is_inside_tree():
		return
	var up: Node = get_parent()
	while up != null and not up is ScrollContainer:
		up = up.get_parent()
	if up != null:
		up.ensure_control_visible(card)

## Picture, name, what is free, what is set aside for building, and at the right floor - ceiling.
func _row(row: Dictionary) -> void:
	var good := str(row["good"])
	var b := Button.new()
	b.name = "Stock_" + good
	b.toggle_mode = true
	b.set_pressed_no_signal(good == open)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 58
	Kit.picks(b, 6)
	b.pressed.connect(func(): pick("" if open == good else good))
	add_child(b)
	var line := Kit.row(b, 10)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 10
	line.offset_right = -10
	line.offset_bottom = -4
	Kit.picture(line, Kit.good_texture(good), 36)
	Kit.label(line, Kit.words(good), 17)
	var low: bool = int(row["floor"]) > int(row["free"])
	Kit.title(line, str(int(row["free"])), 20, Kit.WARN if low else Kit.TITLE).name = "Free"
	if int(row["sites"]) > 0:
		Kit.amount(line, Kit.texture("hammer"), "+%d" % int(row["sites"]), Kit.QUIET, 15, 20).name = "Sites"
	Kit.space(line)
	if int(row["over"]) > 0:
		Kit.amount(line, Kit.texture("coins"), str(int(row["over"])), Kit.GOOD, 15, 20).name = "Over"
	if bool(row["lock"]):
		Kit.picture(line, Kit.texture("shield"), 20).name = "Locked"
	Kit.label(line, "%d – %s" % [int(row["floor"]), "all" if int(row["ceiling"]) < 0 else str(int(row["ceiling"]))], 16, Kit.QUIET if bool(row["auto_floor"]) and bool(row["auto_ceiling"]) else Kit.INK).name = "Marks"

func _card(row: Dictionary, cap: int) -> void:
	var good := str(row["good"])
	var c := Kit.card(self, 8)
	c.get_parent().name = "Keep"
	_mark(c, row, "floor", "Floor", cap)
	_mark(c, row, "ceiling", "Ceiling", cap)
	var line := Kit.row(c, 8)
	Kit.label(line, "Machines leave the floor", 16)
	Kit.space(line)
	var on := bool(row["lock"])
	Kit.button(line, "On" if on else "Off", func(): _send({"action": "lock", "good": good, "on": not on}), on, Kit.texture("shield"), 96).name = "Lock"
	var words: PackedStringArray = []
	if int(row["sites"]) > 0:
		words.append("%d more set aside for building" % int(row["sites"]))
	if int(row["reserve"]) > 0:
		words.append("%d reserve" % int(row["reserve"]))
	if not bool(row["wanted"]):
		words.append("No village buys it yet")
	if not words.is_empty():
		Kit.label(c, " · ".join(words), 15, Kit.QUIET, true).name = "Facts"
	var last := Kit.row(c, 8)
	if not bool(row["auto_floor"]) or not bool(row["auto_ceiling"]):
		Kit.button(last, "Automatic", func(): _send({"action": "auto_marks", "good": good}), true, null, 120).name = "Automatic"
	Kit.button(last, "How to get it", func(): look.emit(good), false, Kit.texture("circle-help"))

## Floor   - 49 +   2 % of storage
func _mark(c: Control, row: Dictionary, mark: String, words: String, cap: int) -> void:
	var good := str(row["good"])
	var now := int(row[mark])
	var share := 100 if now < 0 else roundi(100.0 * float(now) / maxf(1.0, float(cap)))
	var line := Kit.row(c, 8)
	Kit.title(line, words, 18)
	Kit.label(line, "Automatic" if bool(row["auto_" + mark]) else "%d %%" % share, 15, Kit.QUIET).name = "Share"
	Kit.space(line)
	var st := Stepper.new()
	st.name = mark.capitalize()
	st.set_value("All" if now < 0 else str(now), share > 0, now >= 0 and share < 100)
	st.value_label.custom_minimum_size.x = 76
	st.stepped.connect(func(way: int): _send({"action": "mark", "good": good, "mark": mark, "value": _next(share, way)}))
	line.add_child(st)

func _send(more: Dictionary) -> void:
	command.emit({"cmd": "jobs"}.merged(more))
	changed = true

## Percent of all storage: small steps while it is little, bigger ones later.
static func _next(now: int, way: int) -> int:
	var from := now if way > 0 else now - 1
	var step := 1 if from < 10 else 5
	return clampi((floori(float(now) / step) + 1) * step if way > 0 else floori(float(maxi(0, now - 1)) / step) * step, 0, 100)
