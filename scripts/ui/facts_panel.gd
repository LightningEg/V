extends CanvasLayer
## Quartermaster tab (Phase 2 M6, GDD 15): facts only. Stock made/used per day with a trend and
## days until a good runs out, station states, role shares, season and winter heating. Nothing
## here changes the game except tapping a row to look at where it is (camera jump).
const SafeArea=preload("res://scripts/ui/safe_area.gd")
signal focus(point: Vector3)
var panel: PanelContainer
var goods_label: Label
var forecast_label: Label
var roles_label: Label
var fields_label: Label
var stations_box: VBoxContainer
var _stations_key := ""

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#172820")
	skin.border_color=Color("#798b73")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(10)
	skin.content_margin_left=12
	skin.content_margin_right=12
	skin.content_margin_top=10
	skin.content_margin_bottom=10
	panel.add_theme_stylebox_override("panel",skin)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",6)
	scroll.add_child(col)
	_label(col,"QUARTERMASTER · FACTS",21)
	_label(col,"Numbers only. Tap a station to look at it.",14)
	forecast_label=_label(col,"",16)
	col.add_child(HSeparator.new())
	_label(col,"STOCK · made / used per day (last days)",17)
	goods_label=_label(col,"",15)
	col.add_child(HSeparator.new())
	_label(col,"FIELDS · units left (regrowth per day)",17)
	fields_label=_label(col,"",15)
	col.add_child(HSeparator.new())
	_label(col,"PEOPLE · working / walking / idle",17)
	roles_label=_label(col,"",15)
	col.add_child(HSeparator.new())
	_label(col,"STATIONS",17)
	stations_box=VBoxContainer.new()
	stations_box.add_theme_constant_override("separation",4)
	col.add_child(stations_box)
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _label(parent: Control,value: String,size: int) -> Label:
	var label:=Label.new()
	label.text=value
	label.add_theme_font_size_override("font_size",size)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=260
	parent.add_child(label)
	return label

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

static func trend_mark(trend: float) -> String:
	if trend > 0.05:
		return "▲"
	if trend < -0.05:
		return "▼"
	return "="

static func forecast_text(f: Dictionary) -> String:
	var text: String="%s · %d days left, then %s." % [str(f["season"]).capitalize(),int(f["days_left_in_season"]),f["next_season"]]
	if not bool(f["winter_now"]):
		text+=" Winter in %d days." % int(f["days_until_winter"])
	if int(f["houses"]) > 0:
		text+=" Heating %d fuel/day for %d houses; fuel lasts %s." % [int(f["heating_fuel_per_day"]),int(f["houses"]),"—" if float(f["fuel_days"]) < 0.0 else "%.1f days" % float(f["fuel_days"])]
	return text

## Storage at a glance (economy audit): how full it is, what fills it, and the stock limits that
## stop stations from flooding it. Facts only; the player changes limits.
static func storage_text(sim) -> String:
	var ledger=sim.inventory
	var stock: Dictionary=ledger.stock_snapshot()
	var stored: int=ledger.stock_total()
	var cap: int=ledger.storage_capacity
	var goods: Array=stock.keys()
	goods.sort_custom(func(a,b): return int(stock[a])>int(stock[b]))
	var top: Array=[]
	for g in goods.slice(0,3):
		if int(stock[g])>0:
			top.append("%s %d" % [str(g),int(stock[g])])
	var text: String="Storage %d/%d%s · most: %s." % [stored,cap," — FULL: gatherers cannot drop off" if stored>=cap else "",", ".join(top)]
	var limited: Array=[]
	for g in sim.job_board.max_stock:
		if int(stock.get(g,0))>=int(sim.job_board.max_stock[g]):
			limited.append("%s (limit %d)" % [str(g),int(sim.job_board.max_stock[g])])
	if not limited.is_empty():
		text+=" Stations paused at their stock limit: %s." % ", ".join(limited)
	return text

static func goods_text(rows: Array) -> String:
	var lines: Array = []
	for r in rows:
		var out_days := "" if float(r["runs_out_days"]) < 0.0 else "  · runs out %.1fd" % float(r["runs_out_days"])
		lines.append("%s %d  made %.1f / used %.1f %s%s" % [str(r["good"]).capitalize(),int(r["stock"]),float(r["made_per_day"]),float(r["used_per_day"]),trend_mark(float(r["trend"])),out_days])
	return "\n".join(lines)

static func roles_text(rows: Array) -> String:
	var lines: Array = []
	for r in rows:
		lines.append("%s ×%d  %d%% / %d%% / %d%%" % [str(r["role"]).capitalize(),int(r["count"]),roundi(float(r["working"])*100.0),roundi(float(r["walking"])*100.0),roundi(float(r["idle"])*100.0)])
	return "\n".join(lines)

func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		return
	var facts=world.sim.facts
	forecast_label.text=storage_text(world.sim)+"\n"+forecast_text(facts.forecast())
	goods_label.text=goods_text(facts.rows())
	roles_label.text=roles_text(facts.role_rows())
	var field_lines: Array=[]
	for f in facts.field_rows():
		field_lines.append("%s field: %d/%d%s" % [str(f["kind"]).capitalize(),int(f["left"]),int(f["max"]),(" · regrows %d/day" % int(f["regrow"])) if int(f["regrow"])>0 else " · never regrows"])
	fields_label.text="\n".join(field_lines)
	var rows: Array=facts.station_rows()
	var key: String=str(rows.size())
	if key != _stations_key:
		_stations_key=key
		for child in stations_box.get_children():
			child.queue_free()
		for r in rows:
			var b:=Button.new()
			b.custom_minimum_size.y=46
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size",15)
			b.set_meta("id",r["id"])
			var point: Vector3=r["point"]
			b.pressed.connect(func():focus.emit(point))
			stations_box.add_child(b)
	var i:=0
	for r in rows:
		if i >= stations_box.get_child_count():
			break
		var b: Button=stations_box.get_child(i)
		var shares: Dictionary=r["shares"]
		var parts: Array=[]
		for k in shares:
			if float(shares[k]) >= 0.005:
				parts.append("%s %d%%" % [str(k).replace("_"," "),roundi(float(shares[k])*100.0)])
		b.text="%s · %s · %s" % [str(r["kind"]).capitalize(),str(r["recipe"]).replace("_"," "),", ".join(parts) if not parts.is_empty() else str(r["state"])]
		if str(r.get("why","")) != "":
			b.text+="\n"+str(r["why"])
			b.custom_minimum_size.y=72
		else:
			b.custom_minimum_size.y=46
		i+=1

func focus_storage() -> void:
	var scroll := panel.get_child(0) as ScrollContainer
	if scroll != null:
		scroll.set_deferred("scroll_vertical", 0)
