extends CanvasLayer
signal command(action: String, id: int, value: String, quantity: int)
var panel: PanelContainer
var summary: Label
var feedback: Label
var worker_rows: VBoxContainer
var market_rows: VBoxContainer
var contract_line: Label
var recruit_button: Button
var worker_selects := {}
var worker_labels := {}
var buy_labels := {}
var sell_labels := {}
var _syncing := false
var _last_count := -1

func _ready() -> void:
	panel = PanelContainer.new()
	layer = 2
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(0.09,0.13,0.12,0.94)
	skin.border_color = Color("#748677")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(8)
	skin.content_margin_left = 12
	skin.content_margin_right = 12
	skin.content_margin_top = 10
	skin.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel",skin)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left=12
	panel.offset_right=-12
	panel.offset_top=350
	panel.offset_bottom=-16
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",8)
	scroll.add_child(column)
	_line(column,"FACTION  /  MARKET",18)
	summary = _line(column,"",15)
	worker_rows = VBoxContainer.new()
	column.add_child(worker_rows)
	recruit_button = _button(column,"Recruit",func(): command.emit("recruit",-1,"",1))
	column.add_child(HSeparator.new())
	_line(column,"FINITE MARKET  ·  Buy / sell",15)
	market_rows = VBoxContainer.new()
	column.add_child(market_rows)
	for kind in ["wood","scrap","food"]:
		var row := HBoxContainer.new()
		market_rows.add_child(row)
		var name_label := _line(row,kind.capitalize(),14)
		name_label.custom_minimum_size.x = 62
		buy_labels[kind] = _button(row,"Buy 1",func(): command.emit("buy",-1,kind,1))
		sell_labels[kind] = _button(row,"Sell 1",func(): command.emit("sell",-1,kind,1))
		_button(row,"+5",func(): command.emit("buy",-1,kind,5))
		_button(row,"−5",func(): command.emit("sell",-1,kind,5))
	column.add_child(HSeparator.new())
	contract_line = _line(column,"",14)
	_button(column,"Deliver contract",func(): command.emit("contract",-1,"",1))
	feedback = _line(column,"",14)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size.x = 300
	panel.visible = false

func _line(parent: Control, caption: String, size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color("#e7e7db"))
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.add_theme_font_size_override("font_size",16)
	button.custom_minimum_size.y=44
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func _build_workers(workers: Array) -> void:
	for child in worker_rows.get_children():
		worker_rows.remove_child(child)
		child.queue_free()
	worker_selects.clear()
	worker_labels.clear()
	for worker in workers:
		var id: int = worker.recruit_id
		var row := HBoxContainer.new()
		worker_rows.add_child(row)
		var caption := _line(row,"R%d" % (id+1),14)
		caption.custom_minimum_size.x = 25
		var select := OptionButton.new()
		select.add_theme_font_size_override("font_size",17)
		select.custom_minimum_size=Vector2(108,46)
		select.focus_mode = Control.FOCUS_NONE
		for role in ["idle","wood","scrap","food","guard"]:
			select.add_item(role)
		select.item_selected.connect(func(index: int):
			if not _syncing:
				command.emit("assign",id,select.get_item_text(index),1))
		row.add_child(select)
		worker_selects[id] = select
		var state := _line(row,"",12)
		worker_labels[id] = state
	_last_count = workers.size()

func refresh(economy, workers: Array, can_manage: bool) -> void:
	panel.visible = can_manage
	if not can_manage:
		return
	if _last_count != workers.size():
		_build_workers(workers)
	summary.text = "Gold %d/%d · Recruits %d/%d" % [economy.ledger.gold(),economy.ledger.treasury_capacity,economy.recruited,economy.max_recruits]
	_syncing = true
	for worker in workers:
		var id: int = worker.recruit_id
		var select: OptionButton = worker_selects[id]
		select.select(["idle","wood","scrap","food","guard"].find(worker.requested_role))
		worker_labels[id].text = "%s %d/%d" % [worker.state,worker.cargo,worker.cap]
	_syncing = false
	var prices: Dictionary = economy.config["workers"]["recruit_cost"]
	recruit_button.text = "Recruit · %d food + %d gold" % [prices["food"],prices["gold"]]
	recruit_button.disabled = economy.recruited >= economy.max_recruits
	for kind in ["wood","scrap","food"]:
		buy_labels[kind].text = "B %dg (%d)" % [economy.price(kind,"buy"),economy.buy_left[kind]]
		sell_labels[kind].text = "S %dg (%d)" % [economy.price(kind,"sell"),economy.sell_left[kind]]
		buy_labels[kind].disabled = int(economy.buy_left[kind]) <= 0
		sell_labels[kind].disabled = int(economy.sell_left[kind]) <= 0
	var c: Dictionary = economy.config["market"]["contract"]
	contract_line.text = "Contract: complete" if economy.contract_done else "Contract: %d wood + %d scrap → %d gold" % [c["wood"],c["scrap"],c["gold"]]
	feedback.text = economy.last_result
