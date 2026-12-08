extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Threats=preload("res://scripts/systems/threats.gd")
signal command(action: String,index: int)
var panel: PanelContainer
var summary: Label
var report: Label
var raids: Array[Button]=[]
var raid_rewards: Array[Button]=[]
var repair_wood: Button
var repair_scrap: Button
var release: Button
var retry: Button
var site_rows: Array[Label]=[]
var site_buttons: Array[Button]=[]
var track_buttons: Array[Button]=[]
var clear_track: Button
var heal_rows: Array[HBoxContainer]=[]
var heal_food: Array[Button]=[]
var heal_wood: Array[Button]=[]
func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color(0.09,0.15,0.11,0.97)
	skin.border_color=Color("#798b73")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(10)
	skin.content_margin_left=10
	skin.content_margin_right=10
	skin.content_margin_top=10
	skin.content_margin_bottom=10
	panel.add_theme_stylebox_override("panel",skin)
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var column:=VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",8)
	scroll.add_child(column)
	_label(column,"THREATS & RECOVERY",21)
	summary=_label(column,"",16)
	_label(column,"No attacks while idle, paused or offline. Raids are optional and permanently finite.",15)
	for i in range(3):
		raids.append(_button(column,"Raid",func():command.emit("raid",i)))
		raid_rewards.append(_button(column,"Claim raid reward",func():command.emit("raid_reward",i)))
	column.add_child(HSeparator.new())
	_label(column,"RECOVERY",18)
	report=_label(column,"",15)
	repair_wood=_button(column,"Repair with wood",func():command.emit("repair_wood",0))
	repair_scrap=_button(column,"Repair with scrap",func():command.emit("repair_scrap",0))
	for i in range(6):
		var row:=HBoxContainer.new()
		column.add_child(row)
		heal_rows.append(row)
		heal_food.append(_button(row,"Treat R%d · food" % (i+1),func():command.emit("heal_food",i)))
		heal_wood.append(_button(row,"Treat · wood",func():command.emit("heal_wood",i)))
	release=_button(column,"Finish recovery",func():command.emit("recover",0))
	retry=_button(column,"Retry checkpoint",func():command.emit("retry_save",0))
	column.add_child(HSeparator.new())
	_label(column,"FIELD OPPORTUNITIES",18)
	for i in range(4):
		site_rows.append(_label(column,"",15))
		site_buttons.append(_button(column,"Complete",func():command.emit("site_reward",i)))
		track_buttons.append(_button(column,"Track",func():command.emit("track",i)))
	clear_track=_button(column,"Clear waypoint",func():command.emit("track",-1))
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()
func _label(parent: Control,value: String,size: int) -> Label:
	var result:=Label.new()
	result.text=value
	result.add_theme_font_size_override("font_size",size)
	result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result.custom_minimum_size.x=280
	parent.add_child(result)
	return result
func _button(parent: Control,value: String,callback: Callable) -> Button:
	var b:=Button.new()
	b.text=value
	b.clip_text=true
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y=46
	b.add_theme_font_size_override("font_size",16)
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(callback)
	parent.add_child(b)
	return b
func refresh(world,show_panel: bool) -> void:
	panel.visible=show_panel
	if not show_panel:
		return
	var risk: Threats=world.risk
	var faction=world.faction
	var ledger=world.inventory
	summary.text="Gate %d/100 · Healthy %d/%d · Gate guards %d\nLoss budget %d/2 deaths since full recovery" % [risk.gate_hp,faction.healthy_count(),faction.living_count(),world.ready_coverage(Threats.GATE),risk.deaths_cycle]
	for i in range(3):
		var required: int=int(risk.cfg["raid_land"][i])
		raids[i].text="Raid %d · %d infected · %d land" % [i+1,risk.cfg["raid_units"][i],required] if risk.raids[i]=="open" else "Raid %d · %s" % [i+1,risk.raids[i].capitalize()]
		if not world.nest_cleared and risk.raids[i]=="open":
			raids[i].text+=" · Clear nest first"
		raids[i].disabled=not world.nest_cleared or not risk.raid_available(i,world.settlement.owned.size(),faction.healthy_count()) or world.risk_save_pending or world.save_blocked
		raid_rewards[i].visible=risk.raids[i]=="won" and not risk.raid_paid[i]
		raid_rewards[i].text="Claim raid %d · %s" % [i+1,_goods_text(risk.cfg["raid_rewards"][i])]
		raid_rewards[i].disabled=ledger.free_storage()<_goods_count(risk.cfg["raid_rewards"][i])
	report.text=risk.last_result
	if not risk.last_loss.is_empty():
		var last: Dictionary=risk.last_loss
		report.text+="\nLast challenge: gate -%d" % last.get("gate",0)
		for kind in last.get("stock",{}):
			report.text+=" · %s -%d" % [kind,last["stock"][kind]]
		if int(last.get("casualty",-1))>=0:
			report.text+=" · R%d %s" % [int(last["casualty"])+1,last["status"]]
	var wood:=risk.repair_cost("wood")
	var scrap:=risk.repair_cost("scrap")
	repair_wood.visible=not wood.is_empty()
	repair_wood.text="Repair gate · %d wood" % int(wood.get("wood",0))
	repair_wood.disabled=ledger.available("wood")<int(wood.get("wood",0))
	repair_scrap.visible=not scrap.is_empty()
	repair_scrap.text="Repair gate · %d scrap" % int(scrap.get("scrap",0))
	repair_scrap.disabled=ledger.available("scrap")<int(scrap.get("scrap",0))
	for i in range(6):
		heal_rows[i].visible=faction.health.get(i,"")=="injured"
		heal_food[i].text="R%d · %d food" % [i+1,risk.cfg["heal_food"]]
		heal_wood[i].text="%d wood" % risk.cfg["heal_wood"]
		heal_food[i].disabled=ledger.available("food")<int(risk.cfg["heal_food"])
		heal_wood[i].disabled=ledger.available("wood")<int(risk.cfg["heal_wood"])
	release.visible=risk.recovery_lock or (risk.deaths_cycle>0 and faction.healthy_count()>=risk.cycle_peak)
	release.disabled=risk.gate_hp<100 or faction.injured_count()>0 or faction.healthy_count()<2
	retry.visible=world.risk_save_pending
	for i in range(4):
		var p: Vector3=risk.sites[i]
		var direction: String=("N" if p.z<4 else "S")+("W" if p.x<0 else "E")
		site_rows[i].text="%s · %s · %s %.0fm from HQ" % [Threats.SITE_NAMES[i],risk.site_state[i].capitalize(),direction,p.distance_to(Threats.GATE+Vector3(0,0,11.5))]
		track_buttons[i].visible=risk.site_state[i]=="open"
		track_buttons[i].text="Track "+Threats.SITE_NAMES[i]
		site_buttons[i].visible=i>0 and risk.site_state[i]=="earned"
		site_buttons[i].text=["","Recruit survivor · 4 food","Trade · %s → %s" % [_goods_text(risk.cfg["trade_cost"]),_goods_text(risk.cfg["trade_reward"])],"Claim patrol · "+_goods_text(risk.cfg["patrol_reward"])][i]
		clear_track.visible=world.tracked_site>=0
		site_buttons[i].disabled=(i==1 and (faction.living_count()>=faction.max_recruits or ledger.available("food")<int(risk.cfg["rescue_food"]))) or (i==2 and (not _has(ledger,risk.cfg["trade_cost"]) or ledger.free_storage()+_goods_count(risk.cfg["trade_cost"])<_goods_count(risk.cfg["trade_reward"]))) or (i==3 and ledger.free_storage()<_goods_count(risk.cfg["patrol_reward"]))
func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

static func _goods_text(goods: Dictionary) -> String:
	var parts: PackedStringArray=[]
	for kind in goods:
		parts.append("%d %s" % [int(goods[kind]),kind])
	return " + ".join(parts)

static func _goods_count(goods: Dictionary) -> int:
	var total:=0
	for kind in goods:
		total+=int(goods[kind])
	return total

static func _has(ledger,goods: Dictionary) -> bool:
	for kind in goods:
		if ledger.available(kind)<int(goods[kind]):
			return false
	return true
