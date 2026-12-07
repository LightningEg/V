extends CanvasLayer
## Caravan barter sheet (Phase 2 M6, GDD 5.6). It exists only while the hero stands at the
## wagon: trading is physical participation, never a menu you can open from anywhere.
const SafeArea=preload("res://scripts/ui/safe_area.gd")
signal trade(offer_id: String)
var panel: PanelContainer
var title: Label
var info: Label
var offers_box: VBoxContainer
var _key := ""

func _ready() -> void:
	layer=2
	panel=PanelContainer.new()
	add_child(panel)
	panel.anchor_left=0.0
	panel.anchor_right=1.0
	panel.anchor_top=1.0
	panel.anchor_bottom=1.0
	var skin:=StyleBoxFlat.new()
	skin.bg_color=Color("#172820")
	skin.border_color=Color("#d1b46a")
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(10)
	skin.content_margin_left=12
	skin.content_margin_right=12
	skin.content_margin_top=8
	skin.content_margin_bottom=8
	panel.add_theme_stylebox_override("panel",skin)
	var col:=VBoxContainer.new()
	col.add_theme_constant_override("separation",6)
	panel.add_child(col)
	title=Label.new()
	title.add_theme_font_size_override("font_size",20)
	col.add_child(title)
	info=Label.new()
	info.add_theme_font_size_override("font_size",14)
	info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	col.add_child(info)
	offers_box=VBoxContainer.new()
	offers_box.add_theme_constant_override("separation",4)
	col.add_child(offers_box)
	panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x+8
	panel.offset_right=-m.z-8
	panel.offset_bottom=-m.w-150

static func goods_text(bag: Dictionary) -> String:
	var parts: Array=[]
	for k in bag:
		parts.append("%d %s" % [int(bag[k]),str(k).split(":")[-1].replace("_"," ")])
	return ", ".join(parts)

static func offer_text(offer: Dictionary,left: int) -> String:
	return "%s  →  %s   (%d left)" % [goods_text(offer["give"]),goods_text(offer["get"]),left]

func refresh(world,show_panel: bool) -> void:
	var c=world.sim.caravans
	var visible_now: bool=show_panel and bool(c.at_wagon())
	panel.visible=visible_now
	if not visible_now:
		return
	title.text=c.caravan_def(c.caravan_id).get("name","Caravan")
	info.text="Pay from your backpack first, then storage. Leaves in %d days." % c.days_left(world.sim.clock.day_index())
	var key: String=str(c.caravan_id)+str(c.stock)
	if key != _key:
		_key=key
		for child in offers_box.get_children():
			child.queue_free()
		for offer in c.offers():
			var left: int=int(c.stock.get(offer["id"],0))
			var b:=Button.new()
			b.custom_minimum_size.y=48
			b.add_theme_font_size_override("font_size",15)
			b.text=offer_text(offer,left)
			b.disabled=left < 1
			var id: String=offer["id"]
			b.pressed.connect(func():trade.emit(id))
			offers_box.add_child(b)
	var i:=0
	for offer in c.offers():
		if i < offers_box.get_child_count():
			var b: Button=offers_box.get_child(i)
			b.modulate=Color(1,1,1,1.0) if c.blocked_reason(offer["id"],1).is_empty() else Color(1,1,1,0.55)
		i+=1
