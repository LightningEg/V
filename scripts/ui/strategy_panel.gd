extends CanvasLayer
const Valley=preload("res://scripts/core/valley.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Content=preload("res://scripts/core/content.gd")
signal command(action: String,id: String,cell: Vector2i,rotated: bool)
var gear_panel: PanelContainer
var build_panel: PanelContainer
var info: Label
var message: Label
var buy_buttons: Dictionary={}
var equip_buttons: Dictionary={}
var build_info: Label
var claim_button: Button
var region_info: Label
var region_buttons: Dictionary={}
var mini_map: GridContainer
var place_button: Button
var demolish_button: Button
var ready_to_build:=false
var section_picker: OptionButton
var type_picker: OptionButton
var rotate_button: CheckButton
var grid: GridContainer
var tiles: Dictionary={}
var selected:=Vector2i(1,1)
var _assigned:=false
var anchor:=Vector2i(8,8)
var settlement: Settlement
var actor_points: Array=[]
var last_revision:=-1
var last_key:=""
var valid_preview:=false
var preview_reason:=""
var preview_elapsed:=0.0
const TITLES={"tool":"Personal tool · 25% shorter swing interval","logistics":"Faction training · 25% shorter work interval","hauler":"Hauler · 32 cargo, slower, 9 reserve ammo","ranged":"Ranged · long reach, finite ammo","armor":"Armor · 25% less damage","guard_training":"Military · +3m guard coverage"}
const SECTIONS=["NW","N","NE","W","Center","E","SW","S","SE"]
const TYPES=["shelter","house","depot","sawmill","well","kiln","farm","herb_garden","workshop","smelter","camp","guard_post","ammo_bench","electronics_lab","trading_post"]
var cards: Dictionary={}
var card_parts: Dictionary={}
var group_grids: Array=[]
## Build groups by production chain: name, the goods it is about (icons, "→" between), buildings.
const CHAIN_GROUPS := [
	{"name":"Homes","goods":["water"],"kinds":["shelter","house","well"]},
	{"name":"Gathering","goods":["wood","scrap","food","medicine"],"kinds":["camp","farm","herb_garden"]},
	{"name":"Wood","goods":["wood","→","planks","fuel"],"kinds":["sawmill","kiln"]},
	{"name":"Metal","goods":["scrap","→","metal","tools","components"],"kinds":["smelter","workshop","electronics_lab"]},
	{"name":"Storage & trade","goods":[],"kinds":["depot","trading_post"]},
	{"name":"Defence","goods":["ammo"],"kinds":["guard_post","ammo_bench"]}]
var build_column: VBoxContainer
var buildings_tab: Button
var land_tab: Button
var buildings_box: VBoxContainer
var land_box: VBoxContainer
var more_toggle: Button
var more_box: VBoxContainer
var build_view:="buildings"
var pave_button: Button
func _ready() -> void:
	layer=2
	gear_panel=_panel()
	build_panel=_panel()
	var gear:=_scroll(gear_panel)
	_label(gear,"INVESTMENT & LOADOUT",21)
	info=_label(gear,"",16)
	for id in TITLES:
		_label(gear,TITLES[id],16)
		buy_buttons[id]=_button(gear,"Unlock",func(): command.emit("upgrade",id,Vector2i.ZERO,false))
	gear.add_child(HSeparator.new())
	for id in ["standard","hauler","melee","ranged","armor","no_armor"]:
		equip_buttons[id]=_button(gear,"Equip "+id,func(): command.emit("equip",id,Vector2i.ZERO,false))
	equip_buttons["craft"]=_button(gear,"Craft ammunition",func(): command.emit("craft","ammo",Vector2i.ZERO,false))
	equip_buttons["store"]=_button(gear,"Store ammo at HQ",func(): command.emit("store_ammo","ammo",Vector2i.ZERO,false))
	equip_buttons["retrieve"]=_button(gear,"Retrieve ammo",func(): command.emit("retrieve_ammo","ammo",Vector2i.ZERO,false))
	message=_label(gear,"",15)
	var build:=_scroll(build_panel)
	build_column=build
	# Simple Build tab (owner, 2026-12-09): a Buildings | Land switch, building cards with cost icons,
	# and the old manual spot grid behind More. Tapping a card still opens the in-world placement.
	var views:=HBoxContainer.new()
	build.add_child(views)
	buildings_tab=_button(views,"Buildings",func(): _show_view("buildings"))
	land_tab=_button(views,"Land",func(): _show_view("land"))
	for b in [buildings_tab,land_tab]:
		b.toggle_mode=true
	buildings_box=VBoxContainer.new()
	buildings_box.add_theme_constant_override("separation",6)
	build.add_child(buildings_box)
	# Cards are grouped by production chain (owner, 2026-12-09); each header shows the chain's goods.
	for group in CHAIN_GROUPS:
		var header:=HBoxContainer.new()
		header.add_theme_constant_override("separation",4)
		buildings_box.add_child(header)
		var title:=Label.new()
		title.text=str(group["name"])
		title.add_theme_font_size_override("font_size",16)
		title.add_theme_color_override("font_color",Color("#e8c681"))
		header.add_child(title)
		var goods: Array=group["goods"]
		for i in range(goods.size()):
			if str(goods[i])=="→":
				var arrow:=Label.new()
				arrow.text="→"
				arrow.add_theme_font_size_override("font_size",16)
				header.add_child(arrow)
				continue
			var gi:=TextureRect.new()
			var path:="res://assets/ui/icons/goods/%s.svg" % goods[i]
			if ResourceLoader.exists(path):
				gi.texture=load(path)
			gi.custom_minimum_size=Vector2(20,20)
			gi.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			gi.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			gi.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			gi.tooltip_text=str(goods[i]).capitalize()
			header.add_child(gi)
		var g_grid:=GridContainer.new()
		g_grid.columns=3
		g_grid.add_theme_constant_override("h_separation",6)
		g_grid.add_theme_constant_override("v_separation",6)
		buildings_box.add_child(g_grid)
		group_grids.append(g_grid)
		for kind in group["kinds"]:
			var card_kind: String=kind
			cards[kind]=_card(g_grid,kind,func(): command.emit("build_mode",card_kind,Vector2i.ZERO,false))
	more_toggle=_button(buildings_box,"More ▾",func():
		more_box.visible=not more_box.visible
		more_toggle.text="Less ▴" if more_box.visible else "More ▾")
	more_box=VBoxContainer.new()
	more_box.add_theme_constant_override("separation",6)
	more_box.visible=false
	buildings_box.add_child(more_box)
	pave_button=_button(more_box,"Pave the selected cell (a road tile)",func(): command.emit("pave","",anchor,false))
	_label(more_box,"Pick a spot by hand",17)
	section_picker=OptionButton.new()
	section_picker.custom_minimum_size.y=46
	# Phase A: the land picker covers the whole valley (6 x 6); unexplored land shows "?".
	var all_sections: Array=Valley.all_sections()
	for section in all_sections:
		section_picker.add_item(str(Settlement.region_info(section)[0]))
	section_picker.select(all_sections.find(Vector2i(1,1)))
	section_picker.item_selected.connect(func(i: int):
		selected=all_sections[i]
		anchor=selected*8
		last_key=""
		_refresh_grid())
	more_box.add_child(section_picker)
	type_picker=OptionButton.new()
	type_picker.custom_minimum_size.y=46
	for kind in TYPES:
		type_picker.add_item(kind.replace("_"," ").capitalize())
	type_picker.item_selected.connect(func(_i: int): last_key=""; _refresh_grid())
	more_box.add_child(type_picker)
	rotate_button=CheckButton.new()
	rotate_button.text="Rotate 90°"
	rotate_button.custom_minimum_size.y=44
	rotate_button.toggled.connect(func(_v: bool): last_key=""; _refresh_grid())
	more_box.add_child(rotate_button)
	_label(more_box,"North ↑ · X protected",15)
	grid=GridContainer.new()
	grid.columns=8
	grid.add_theme_constant_override("h_separation",2)
	grid.add_theme_constant_override("v_separation",2)
	more_box.add_child(grid)
	for y in range(8):
		for x in range(8):
			var c:=Vector2i(x,y)
			var b:=Button.new()
			b.custom_minimum_size=Vector2(40,42)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.focus_mode=Control.FOCUS_NONE
			b.pressed.connect(func(): anchor=selected*8+c; last_key=""; _refresh_grid())
			grid.add_child(b)
			tiles[c]=b
	build_info=_label(more_box,"",15)
	place_button=_button(more_box,"Build selected",func(): command.emit("place",TYPES[type_picker.selected],anchor,rotate_button.button_pressed))
	demolish_button=_button(more_box,"Remove selected building…",_confirm_demolition)
	land_box=VBoxContainer.new()
	land_box.add_theme_constant_override("separation",6)
	build.add_child(land_box)
	_label(land_box,"Gold = yours · + = claim next · ? = walk there first",15)
	mini_map=GridContainer.new()
	mini_map.columns=Valley.MAX_SECTION-Valley.MIN_SECTION+1
	land_box.add_child(mini_map)
	for section in all_sections:
		var tile:=_button(mini_map,"?",func():
			selected=section
			section_picker.select(all_sections.find(section))
			anchor=section*8
			last_key=""
			_refresh_grid())
		tile.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		tile.custom_minimum_size=Vector2(44,40)
		tile.add_theme_font_size_override("font_size",11)
		region_buttons[section]=tile
	region_info=_label(land_box,"",15)
	claim_button=_button(land_box,"Claim section",func(): command.emit("claim","claim",selected,false))
	_show_view("buildings")
	gear_panel.hide()
	build_panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _show_view(view: String) -> void:
	build_view=view
	buildings_box.visible=view=="buildings"
	land_box.visible=view=="land"
	buildings_tab.set_pressed_no_signal(view=="buildings")
	land_tab.set_pressed_no_signal(view=="land")

## A building card: its name, its cost as good icons with numbers, and a short line only when
## something other than goods holds it back. Short goods turn their number red.
func _card(parent: Control, kind: String, callback: Callable) -> Button:
	var b:=Button.new()
	b.custom_minimum_size=Vector2(132,84)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.focus_mode=Control.FOCUS_NONE
	b.tooltip_text=kind.replace("_"," ").capitalize()
	b.pressed.connect(callback)
	parent.add_child(b)
	var box:=VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left=8
	box.offset_right=-6
	box.offset_top=6
	box.offset_bottom=-6
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",2)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var title:=Label.new()
	title.text=kind.replace("_"," ").capitalize()
	title.add_theme_font_size_override("font_size",16)
	title.add_theme_color_override("font_color",Color("#f0e6c8"))
	title.clip_text=true
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(title)
	var chips:=HBoxContainer.new()
	chips.add_theme_constant_override("separation",3)
	chips.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(chips)
	var why:=Label.new()
	why.add_theme_font_size_override("font_size",15)
	why.add_theme_color_override("font_color",Color("#e1c18a"))
	why.clip_text=true
	why.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	why.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(why)
	card_parts[kind]={"chips":chips,"why":why}
	return b

func _panel() -> PanelContainer:
	var panel:=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left=12
	panel.offset_right=-12
	panel.offset_top=370
	panel.offset_bottom=-12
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
	return panel

func _scroll(panel: PanelContainer) -> VBoxContainer:
	var scroll:=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var col:=VBoxContainer.new()
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation",6)
	scroll.add_child(col)
	return col

func _label(parent: Control,caption: String,sz: int) -> Label:
	var label:=Label.new()
	label.text=caption
	label.add_theme_font_size_override("font_size",sz)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x=300
	parent.add_child(label)
	return label

func _button(parent: Control,caption: String,callback: Callable) -> Button:
	var b:=Button.new()
	b.text=caption
	b.clip_text=true
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y=46
	b.add_theme_font_size_override("font_size",16)
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func _cost(costs: Dictionary) -> String:
	var parts: PackedStringArray=[]
	for kind in costs:
		parts.append("%d %s" % [costs[kind],kind])
	return " + ".join(parts)

func refresh(model, town: Settlement, tab: String, can_manage: bool, assigned: bool, actors: Array) -> void:
	settlement=town
	ready_to_build=town.opening_complete(assigned)
	_assigned=assigned
	actor_points=actors
	gear_panel.visible=can_manage and tab=="gear"
	build_panel.visible=can_manage and tab=="build"
	if gear_panel.visible:
		info.text="%s bag · %s weapon · %d/%d + %d/%d ammo" % [model.bag,model.weapon,model.magazine,model.cfg["combat"]["magazine"],model.reserve,model.reserve_cap()]
		for id in buy_buttons:
			var b: Button=buy_buttons[id]
			b.disabled=model.unlocked[id] or not _affordable(model.cost(id)) or (id in ["ranged","armor"] and not town.has_workbench()) or (id=="guard_training" and not town.has_building("guard_post"))
			b.text="Unlocked ✓" if model.unlocked[id] else "Unlock · "+_cost(model.cost(id))
			if not model.unlocked[id] and id in ["ranged","armor"] and not town.has_workbench():
				b.text+=" · Workshop required"
			if not model.unlocked[id] and id=="guard_training" and not town.has_building("guard_post"):
				b.text+=" · Guard post required"
		equip_buttons["standard"].text="Standard · 20 cargo / 18 ammo"+(" ✓" if model.bag=="standard" else "")
		equip_buttons["hauler"].text="Hauler · 32 cargo / 9 ammo"+(" ✓" if model.bag=="hauler" else "")
		equip_buttons["melee"].text="Melee"+(" ✓" if model.weapon=="melee" else "")
		equip_buttons["ranged"].text="Ranged"+(" ✓" if model.weapon=="ranged" else "")
		equip_buttons["hauler"].disabled=not model.unlocked["hauler"]
		equip_buttons["ranged"].disabled=not model.unlocked["ranged"]
		equip_buttons["armor"].disabled=not model.unlocked["armor"]
		equip_buttons["armor"].text="Equip armor"+(" ✓" if model.armored else "")
		equip_buttons["no_armor"].text="Remove armor"
		equip_buttons["craft"].disabled=not town.has_workbench() or not model.unlocked["ranged"]
		equip_buttons["craft"].text="Craft 3 rounds · 2 scrap"
		equip_buttons["store"].disabled=model.magazine+model.reserve==0 or model.ammo_locker>=model.locker_capacity()
		equip_buttons["retrieve"].disabled=model.ammo_locker==0 or model.magazine+model.reserve>=int(model.cfg["combat"]["magazine"])+model.reserve_cap()
		info.text+="\nHQ ammo locker %d/%d" % [model.ammo_locker,model.locker_capacity()]
		message.text=model.last_result
	if build_panel.visible:
		claim_button.text="Owned section ✓" if town.owned.has(selected) else "Claim · "+_cost(town.cost("claim"))
		claim_button.disabled=not town.claim_problems(selected,assigned).is_empty()
		_refresh_cards()
		_refresh_grid()

## Card captions: name, cost chips and why it cannot be placed yet (facts, never auto-fixed).
func _refresh_cards() -> void:
	var ranks:={}
	for kind in cards:
		var b: Button=cards[kind]
		var spec:=settlement.spec(kind)
		var cost:=settlement.cost(kind)
		var reason:=""
		if spec.is_empty():
			reason="not in this build"
		elif not settlement.has_blueprint(kind):
			reason="needs the %s blueprint (caravan)" % kind.replace("_"," ")
		elif settlement.unlock_rank(kind)>Content.tier_rank(settlement.tier):
			reason="unlocks at %s" % Content.TIER_IDS[settlement.unlock_rank(kind)].capitalize()
		elif not _affordable(cost):
			reason="not enough goods"
		elif not ready_to_build:
			reason="finish the opening first"
		var parts: Dictionary=card_parts[kind]
		var chips: HBoxContainer=parts["chips"]
		var chip_key:=str(cost)+str(_affordable(cost))
		if chips.get_meta("key","")!=chip_key:
			chips.set_meta("key",chip_key)
			for child in chips.get_children():
				chips.remove_child(child)
				child.queue_free()
			for good in cost:
				var icon:=TextureRect.new()
				var path:="res://assets/ui/icons/goods/%s.svg" % good
				if ResourceLoader.exists(path):
					icon.texture=load(path)
				icon.custom_minimum_size=Vector2(18,18)
				icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
				icon.tooltip_text=str(good).capitalize()
				chips.add_child(icon)
				var amount:=Label.new()
				amount.text=str(int(cost[good]))
				amount.add_theme_font_size_override("font_size",15)
				var short: bool=settlement.ledger.available(good)<int(cost[good])
				amount.add_theme_color_override("font_color",Color("#ef8f78") if short else Color("#e7e7db"))
				amount.mouse_filter=Control.MOUSE_FILTER_IGNORE
				chips.add_child(amount)
		# Goods show as red numbers; the line names only what goods cannot fix.
		var why: Label=parts["why"]
		why.text="" if reason=="not enough goods" else _short_reason(reason)
		why.visible=why.text!=""
		b.tooltip_text=kind.replace("_"," ").capitalize()+((" · "+reason) if reason!="" else "")
		b.modulate=Color(1,1,1,0.6) if reason!="" else Color(1,1,1,1)
		# Order: ready to build, then short of goods or the opening, then locked (blueprint or tier).
		var rank:=0 if reason=="" else (1 if reason in ["not enough goods","finish the opening first"] else 2)
		ranks[kind]=rank*100+TYPES.find(kind)
	# Three cards a row on a normal phone, two on a narrow one; ready cards lead inside each group.
	var columns:=3 if get_viewport().get_visible_rect().size.x>=500.0 else 2
	for g in range(group_grids.size()):
		var g_grid: GridContainer=group_grids[g]
		g_grid.columns=columns
		var order: Array=CHAIN_GROUPS[g]["kinds"].duplicate()
		order.sort_custom(func(a,b): return int(ranks[a])<int(ranks[b]))
		for i in range(order.size()):
			if cards[order[i]].get_index()!=i:
				g_grid.move_child(cards[order[i]],i)
	var pave_cost:=settlement.cost("paving") if not settlement.spec("paving").is_empty() else {}
	pave_button.text="Pave the selected cell · %s" % _cost(pave_cost) if not pave_cost.is_empty() else "Pave the selected cell"

static func _short_reason(reason: String) -> String:
	if reason.begins_with("needs the"):
		return "needs blueprint"
	if reason.begins_with("unlocks at"):
		return "at "+reason.trim_prefix("unlocks at ")
	if reason=="finish the opening first":
		return "opening first"
	return reason

func _refresh_grid() -> void:
	if settlement==null or not build_panel.visible:
		return
	var kind: String=TYPES[type_picker.selected]
	var turn:=rotate_button.button_pressed
	for section in region_buttons:
		var tile: Button=region_buttons[section]
		var seen: bool=settlement.is_revealed(section)
		tile.modulate=Color("#e6cf8c") if settlement.owned.has(section) else (Color("#a9c99a") if settlement.adjacent(section) else (Color("#777e77") if seen else Color("#3d4541")))
		var short:=4 if settlement.adjacent(section) else 6
		tile.text=("HQ" if section==Vector2i(1,1) else str(Settlement.region_info(section)[0]).get_slice(" ",0).left(short)) if seen else "?"
		if settlement.adjacent(section):
			tile.text+="+"
		tile.set_pressed_no_signal(section==selected)
	region_info.text=claim_text(settlement,selected,_assigned)
	var cost:=settlement.cost("claim")
	claim_button.text="Owned land ✓" if settlement.owned.has(selected) else "Claim this land · "+_cost(cost)
	claim_button.disabled=not settlement.claim_problems(selected,_assigned).is_empty()
	var actor_key:=""
	for point in actor_points:
		actor_key+="%d,%d;" % [floori(point.x),floori(point.z)]
	var key:="%s/%s/%s/%d/%s" % [kind,anchor,turn,settlement.revision,actor_key]
	if key!=last_key:
		last_key=key
		var preview:=settlement.preview(kind,anchor,turn,actor_points)
		valid_preview=preview["ok"]
		var cells:=settlement.footprint(kind,anchor,turn)
		for local in tiles:
			var cell: Vector2i=selected*8+local
			var b: Button=tiles[local]
			b.text=""
			b.modulate=Color("#839879") if settlement.owned.has(selected) else Color("#6d7471")
			if settlement.reserved.has(cell):
				b.text="X"
				b.modulate=Color("#8e8174")
			if settlement.occupied.has(cell):
				b.text=str(settlement.occupied[cell]).left(1).to_upper()
				b.modulate=Color("#c0aa70")
			if cells.has(cell):
				b.modulate=Color("#a8d98b") if valid_preview else Color("#dd8c72")
		preview_reason=preview["reason"]+" · "+_cost(settlement.cost(kind))
	place_button.disabled=not valid_preview or not ready_to_build or not _affordable(settlement.cost(kind))
	var removal:=settlement.demolition_preview(anchor)
	demolish_button.disabled=not removal["ok"]
	demolish_button.text="Remove · refund "+_cost(removal["refund"]) if settlement.building_at(anchor)>=0 else "Remove selected building…"
	build_info.text=("Finish deposit and recruit objectives first.\n" if not ready_to_build else "")+("Insufficient surplus.\n" if not _affordable(settlement.cost(kind)) else "")+preview_reason+("\n"+settlement.last_result if not settlement.last_result.is_empty() else "")

## The claim card: the land's name and what it offers, then either "ready" or every step missing.
static func claim_text(town: Settlement, section: Vector2i, assigned: bool) -> String:
	var info: Array=Settlement.region_info(section) if town.is_revealed(section) else ["Unexplored land","Walk there to lift the fog and see what it holds."]
	var text:="%s · %s" % [info[0],info[1]]
	if town.owned.has(section):
		return text+"\n✓ You own this land: build here."
	var problems: Array=town.claim_problems(section,assigned)
	if problems.is_empty():
		return text+"\n✓ Ready: tap Claim this land."
	var lines: Array=[]
	for p in problems:
		lines.append("✗ "+str(p))
	return text+"\nTo claim it:\n"+"\n".join(lines)

func _affordable(costs: Dictionary) -> bool:
	if settlement==null:
		return false
	for kind in costs:
		if settlement.ledger.available(kind)<int(costs[kind]):
			return false
	return true

func _confirm_demolition() -> void:
	var chosen:=anchor
	var p:=settlement.demolition_preview(chosen)
	if not p["ok"]:
		return
	var dialog:=ConfirmationDialog.new()
	dialog.title="Remove building?"
	dialog.dialog_text=p["reason"]+"\nRefund: "+_cost(p["refund"])+"\nDepot capacity will decrease if applicable."
	add_child(dialog)
	dialog.confirmed.connect(func(): command.emit("demolish","",chosen,false); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.dialog_autowrap=true
	dialog.popup_centered_clamped(Vector2i(410,220),0.85)

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	for panel in [gear_panel,build_panel]:
		panel.offset_left=m.x
		panel.offset_right=-m.z
		panel.offset_top=382+m.y
		panel.offset_bottom=-m.w
