extends VBoxContainer
## The Storage page of the Town sheet (owner, 2026-12-26: "set a protection limit … always keeps, let's say 200"). All
## goods of the town in one list, whatever building they lie in: how much is free to use, and what is always kept. A tap
## opens one good, where both limits are set. Reads the job board; every change is one sim command.
const Kit = preload("res://scripts/ui/kit.gd")
const Stepper = preload("res://scripts/ui/components/stepper.gd")
const ProductionMap = preload("res://scripts/core/production_map.gd")
signal command(cmd: Dictionary)
signal build_store
signal look(good: String)
const FIRST := {"n": 50, "share": 10}
## Kept goods that fill more than this of the store leave little room to work with.
const MUCH := 0.8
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
	var board = sim.job_board
	var made := {}
	for id in sim.station_ids():
		for good in sim.stations[id].recipe_out:
			made[good] = true
	var rows: Array = []
	var kept := 0
	for good in ProductionMap.by_chain():
		if not ledger.KINDS.has(good):
			continue
		var stock: int = ledger.stock_of(good)
		var rule: Dictionary = board.safe.get(good, {})
		var used: bool = board.use_per_day(good) > 0.0
		if stock == 0 and rule.is_empty() and not made.has(good) and not used:
			continue
		var safe: int = board.safe_of(good)
		kept += safe
		rows.append({"good": good, "free": ledger.available(good), "sites": ledger.site_reserved_total(good), "reserve": mini(int(ledger.reserves.get(good, 0)), stock),
			"safe": safe, "rule": rule, "made": made.has(good), "limit": board.base_limit(good), "auto": board.is_auto(good)})
	return {"rows": rows, "used": ledger.stock_total(), "capacity": ledger.storage_capacity, "kept": kept}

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
	Kit.space(head)
	if int(data["kept"]) > 0:
		Kit.amount(head, Kit.texture("shield"), "%d kept" % int(data["kept"]), Kit.WARN if float(data["kept"]) > MUCH * float(cap) else Kit.QUIET, 16, 22)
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
	elif float(data["kept"]) > MUCH * float(cap):
		Kit.label(self, "You keep almost all the room there is. Keep less, or build a Warehouse.", 15, Kit.WARN, true)
	else:
		Kit.label(self, "Tap a good to choose how much is always kept. Machines and traders leave that alone." if data["rows"].is_empty() or int(data["kept"]) == 0 else "All stores share these goods", 15, Kit.QUIET, true)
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

## Picture, name, what is free, what is set aside for building, and at the right what is always kept.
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
	var low: bool = int(row["safe"]) > int(row["free"])
	Kit.title(line, str(int(row["free"])), 20, Kit.WARN if low else Kit.TITLE).name = "Free"
	if int(row["sites"]) > 0:
		Kit.amount(line, Kit.texture("hammer"), "+%d" % int(row["sites"]), Kit.QUIET, 15, 20).name = "Sites"
	Kit.space(line)
	if int(row["safe"]) > 0:
		Kit.amount(line, Kit.texture("shield"), "%d" % int(row["safe"]) if not row["rule"].has("share") else "%d%% · %d" % [int(row["rule"]["share"]), int(row["safe"])], Kit.WARN if low else Kit.GOOD, 17, 22).name = "Kept"

func _card(row: Dictionary, cap: int) -> void:
	var good := str(row["good"])
	var rule: Dictionary = row["rule"]
	var share := rule.has("share")
	var c := Kit.card(self, 8)
	c.get_parent().name = "Keep"
	var top := Kit.row(c, 8)
	Kit.title(top, "Always keep", 18)
	Kit.space(top)
	var units := Kit.track(top)
	for unit in ["n", "share"]:
		var b := Kit.button(units, "Number" if unit == "n" else "% of storage", func(): _keep(good, unit, _same(unit, row, cap)), false, null, 92)
		b.name = "Unit_" + unit
		b.toggle_mode = true
		b.set_pressed_no_signal((unit == "share") == share)
		Kit.tab(b)
	var now := int(rule.get("share" if share else "n", 0))
	var most := 100 if share else 9999
	var line := Kit.row(c, 8)
	var st := Stepper.new()
	st.name = "Safe"
	st.set_value("Off" if now == 0 else ("%d%%" % now if share else str(now)), now > 0, now < most)
	st.value_label.custom_minimum_size.x = 76
	st.stepped.connect(func(way: int): _keep(good, "share" if share else "n", _next(now, way, share)))
	line.add_child(st)
	for quick in ([5, 10, 20] if share else [50, 100, 200]):
		var b := Kit.button(line, "%d%%" % quick if share else str(quick), func(): _keep(good, "share" if share else "n", quick), false, null, 0)
		b.name = "Quick_%d" % quick
		b.disabled = quick == now
	var words: PackedStringArray = []
	if int(row["safe"]) > 0:
		words.append("%d of %d there" % [mini(int(row["free"]), int(row["safe"])), int(row["safe"])])
	if int(row["sites"]) > 0:
		words.append("%d more set aside for building" % int(row["sites"]))
	if int(row["reserve"]) > 0:
		words.append("%d reserve" % int(row["reserve"]))
	words.append("Building may still use it")
	Kit.label(c, " · ".join(words), 15, Kit.QUIET, true).name = "Facts"
	if bool(row["made"]):
		_limit(c, row, cap)
	Kit.button(c, "How to get it", func(): look.emit(good), false, Kit.texture("circle-help"))

## Where the machines stop (the Keep limit of the machine cards).
func _limit(c: Control, row: Dictionary, cap: int) -> void:
	var good := str(row["good"])
	var now := int(row["limit"])
	if now >= 0 and int(row["safe"]) + int(row["sites"]) + int(row["reserve"]) >= now and int(row["safe"]) > 0:
		Kit.label(c, "Machines go on until %d are free" % int(row["safe"]), 17, Kit.INK, true).name = "Limit"
		return # what is kept is the higher number: a lower stop would do nothing
	var line := Kit.row(c, 8)
	Kit.label(line, "Machines stop at", 17)
	Kit.space(line)
	var st := Stepper.new()
	st.name = "Limit"
	st.set_value("No limit" if now < 0 else str(now), now != 0, now >= 0)
	st.value_label.custom_minimum_size.x = 76
	st.stepped.connect(func(way: int):
		var next := (cap if now < 0 else _next(now, way, false))
		command.emit({"cmd": "jobs", "action": "max_stock", "good": good, "amount": -2 if way > 0 and next > cap else mini(next, cap)}))
	line.add_child(st)
	if bool(row["auto"]):
		Kit.label(line, "Auto", 15, Kit.QUIET)
	else:
		Kit.button(line, "Auto", func(): command.emit({"cmd": "jobs", "action": "max_stock", "good": good, "amount": -1}), false, null, 64).name = "Auto"

func _keep(good: String, unit: String, value: int) -> void:
	command.emit({"cmd": "jobs", "action": "safe", "good": good, ("share" if unit == "share" else "amount"): value})
	changed = true

## The same amount said the other way (a first idea when nothing is kept yet).
static func _same(unit: String, row: Dictionary, cap: int) -> int:
	if row["rule"].has(unit):
		return int(row["rule"][unit])
	if int(row["safe"]) == 0:
		return FIRST[unit]
	return int(row["safe"]) if unit == "n" else clampi(roundi(100.0 * float(row["safe"]) / maxf(1.0, float(cap))), 1, 100)

## Small steps while it is little, bigger ones later, always on round numbers.
static func _next(now: int, way: int, share: bool) -> int:
	var from := now if way > 0 else now - 1
	var step := (1 if from < 10 else 5) if share else (5 if from < 50 else (10 if from < 200 else 50))
	return clampi((floori(float(now) / step) + 1) * step if way > 0 else floori(float(maxi(0, now - 1)) / step) * step, 0, 100 if share else 9999)
