extends CanvasLayer
const UiTheme := preload("res://scripts/view/look/ui_theme.gd")
const Valley=preload("res://scripts/core/valley.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Content=preload("res://scripts/core/content.gd")
const ProductionMap=preload("res://scripts/core/production_map.gd")
const Info=preload("res://scripts/ui/building_info.gd")
signal close_hero
signal command(action: String,id: String,cell: Vector2i,rotated: bool)
class PlanDrag extends Button:
	var plan_id: String
	var destination: Vector2i
	var reorder: Callable

	func _get_drag_data(_point: Vector2) -> Variant:
		var preview := Label.new()
		preview.text = text
		preview.add_theme_font_size_override("font_size", 16)
		set_drag_preview(preview)
		return {"plan":plan_id}

	func _can_drop_data(_point: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("plan") and data["plan"] != plan_id

	func _drop_data(_point: Vector2, data: Variant) -> void:
		reorder.call(data["plan"], destination)

var gear_panel: PanelContainer
var build_panel: PanelContainer
var at_hq := false
var trait_buttons := {}
var trait_labels := {}
var trait_hint: Label
var info: Label
var message: Label
var buy_buttons: Dictionary={}
var equip_buttons: Dictionary={}
var build_info: Label
var place_button: Button
var demolish_button: Button
var section_picker: OptionButton
var type_picker: OptionButton
var rotate_button: CheckButton
var grid: GridContainer
var tiles: Dictionary={}
var selected:=Vector2i(1,1)
var anchor:=Vector2i(8,8)
var settlement: Settlement
var actor_points: Array=[]
var last_revision:=-1
var last_key:=""
var valid_preview:=false
var preview_reason:=""
var preview_elapsed:=0.0
const TITLES={"tool":"Personal tool · 25% shorter swing interval","logistics":"Faction training · 25% shorter work interval","hauler":"Hauler · +12 cargo, slower, 9 reserve ammo","ranged":"Ranged · long reach, finite ammo","armor":"Armor · 25% less damage"}
const SECTIONS=["NW","N","NE","W","Center","E","SW","S","SE"]
const TYPES=["shelter","house","depot","warehouse","drop_point","sawmill","well","kiln","farm","herb_garden","workshop","smelter","camp","ammo_bench","electronics_lab","trading_post","quarry","flax_field","loom","bakery","brickworks","tailor"]
## Stage 2 (owner Q3): a card shows only while this says so (ReleaseGate.building_shown, set by the world):
## V2 buildings stay hidden, not greyed, until their tier. Gunsmith, barracks and armoury wait for R2.
var building_shown: Callable = func(_kind: String) -> bool: return true
var cards: Dictionary={}
var card_parts: Dictionary={}
var group_grids: Array=[]
const BUILD_CATEGORIES := [
	{"id": "homes", "name": "Homes", "icon": "tiers/survivors", "kinds": ["shelter", "house", "well"]},
	{"id": "gather", "name": "Gather", "icon": "roles/gatherer", "kinds": ["camp", "farm", "herb_garden", "quarry", "flax_field"]},
	{"id": "make", "name": "Make", "icon": "roles/builder", "kinds": ["sawmill", "kiln", "smelter", "workshop", "electronics_lab", "ammo_bench", "loom", "bakery", "brickworks", "tailor"]},
	{"id": "store", "name": "Store", "icon": "facts/output_full", "kinds": ["warehouse", "drop_point", "depot"]},
	{"id": "trade", "name": "Trade", "icon": "roles/trader", "kinds": ["trading_post"]},
]
## Stage 2: Build > Land is gone; claiming lives on the Map's section card.
var category_buttons: Dictionary = {}
var build_column: VBoxContainer
var buildings_box: VBoxContainer
var more_toggle: Button
var more_box: VBoxContainer
var build_view := "homes"
var pave_button: Button
var plans_toggle: Button
var plans_rows: VBoxContainer
var shown_plans: Array[Dictionary] = []
var plan_labels := {}
func _ready() -> void:
	layer=2
	gear_panel=_panel()
	build_panel=_panel()
	var gear:=_scroll(gear_panel)
	var hero_header:=HBoxContainer.new()
	gear.add_child(hero_header)
	var title:=_label(hero_header,"Hero",22)
	title.custom_minimum_size.x=100
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var done:=_button(hero_header,"Done",func():close_hero.emit())
	done.custom_minimum_size.x=96
	done.size_flags_horizontal=Control.SIZE_SHRINK_END
	info=_label(gear,"",16)
	trait_hint=_label(gear,"",15)
	trait_hint.add_theme_color_override("font_color",Color("#f0cd86"))
	for branch in ["packing","fieldcraft","craftsmanship"]:
		trait_labels[branch]=_label(gear,"",17)
		trait_buttons[branch]=_button(gear,"Train",func(): command.emit("train",branch,Vector2i.ZERO,false))
	gear.add_child(HSeparator.new())
	_label(gear,"Equipment & training",20)
	_label(gear,"Tap an empty Workshop and use Recipe −/+ to craft a hero pack. Equip packs in order here at HQ.",15)
	_label(gear,"At HQ, unlock Ranged after building a Workshop, then equip the rifle. At an Ammo bench, bring 2 scrap for 3 rounds. Without ammo you use the crowbar.",15)
	equip_buttons["hero_pack"]=_button(gear,"Equip crafted pack",func(): command.emit("hero_pack","",Vector2i.ZERO,false))
	for id in TITLES:
		_label(gear,TITLES[id],16)
		buy_buttons[id]=_button(gear,"Unlock",func(): command.emit("upgrade",id,Vector2i.ZERO,false))
	gear.add_child(HSeparator.new())
	for id in ["standard","hauler","melee","ranged","armor","no_armor"]:
		equip_buttons[id]=_button(gear,"Equip "+id,func(): command.emit("equip",id,Vector2i.ZERO,false))
	equip_buttons["store"]=_button(gear,"Store ammo at HQ",func(): command.emit("store_ammo","ammo",Vector2i.ZERO,false))
	equip_buttons["retrieve"]=_button(gear,"Retrieve ammo",func(): command.emit("retrieve_ammo","ammo",Vector2i.ZERO,false))
	message=_label(gear,"",15)
	var build:=_scroll(build_panel)
	build_column=build
	var strip := ScrollContainer.new()
	strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.custom_minimum_size.y = 56
	build.add_child(strip)
	var tabs := HBoxContainer.new()
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_child(tabs)
	plans_toggle = _button(build, "Plans", func():
		plans_rows.visible = not plans_rows.visible
		_update_plans_caption())
	plans_toggle.custom_minimum_size.y = 48
	plans_toggle.hide()
	plans_rows = VBoxContainer.new()
	plans_rows.hide()
	build.add_child(plans_rows)
	buildings_box = VBoxContainer.new()
	buildings_box.add_theme_constant_override("separation", 6)
	build.add_child(buildings_box)
	for category in BUILD_CATEGORIES:
		var key: String = category["id"]
		var button := _button(tabs, category["name"], func(): _show_view(key))
		button.custom_minimum_size = Vector2(56, 54)
		button.toggle_mode = true
		UiTheme.style_tab(button)
		button.icon = load("res://assets/ui/icons/%s.svg" % category["icon"])
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width", 20)
		category_buttons[key] = button
		var category_grid := GridContainer.new()
		category_grid.columns = 1
		category_grid.add_theme_constant_override("h_separation", 6)
		category_grid.add_theme_constant_override("v_separation", 6)
		buildings_box.add_child(category_grid)
		group_grids.append(category_grid)
		for kind in category["kinds"]:
			var card_kind: String = kind
			# Owner (2026-12-20): a card without its blueprint buys the blueprint from storage; then it builds.
			cards[kind] = _card(category_grid, card_kind, func(): command.emit("build_mode" if settlement.has_blueprint(card_kind) else "buy_blueprint", card_kind, Vector2i.ZERO, false))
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
	_show_view("homes")
	gear_panel.hide()
	build_panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _show_view(view: String) -> void:
	if not category_buttons.has(view):
		return
	build_view = view
	for index in range(BUILD_CATEGORIES.size()):
		var key: String = BUILD_CATEGORIES[index]["id"]
		group_grids[index].visible = key == view
		category_buttons[key].set_pressed_no_signal(key == view)
	more_box.hide()
	more_toggle.text = "More ▾"
	var scroll := build_panel.get_child(0) as ScrollContainer
	scroll.scroll_vertical = 0

func focus_building(kind: String) -> void:
	for category in BUILD_CATEGORIES:
		if kind in category["kinds"]:
			_show_view(category["id"])
			return

## One full-width card per building (owner, 2026-12-22: "I have no idea what things does"): picture, name and
## how many stand, one sentence saying what it is for, what goes in and comes out, how fast, what it costs
## (every good by name) and what is still missing. "More" opens where inputs come from and what levels bring.
func _card(parent: Control, kind: String, callback: Callable) -> Button:
	var b:=Button.new()
	b.custom_minimum_size=Vector2(128,150)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.focus_mode=Control.FOCUS_NONE
	b.tooltip_text=kind.replace("_"," ").capitalize()
	b.pressed.connect(callback)
	parent.add_child(b)
	var row:=HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left=10
	row.offset_right=-10
	row.offset_top=8
	row.offset_bottom=-8
	row.add_theme_constant_override("separation",10)
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var side:=VBoxContainer.new()
	side.mouse_filter=Control.MOUSE_FILTER_IGNORE
	side.add_theme_constant_override("separation",6)
	row.add_child(side)
	var thumbnail := TextureRect.new()
	var thumb_path := "res://assets/ui/thumbs/%s.png" % kind
	if ResourceLoader.exists(thumb_path):
		thumbnail.texture = load(thumb_path)
	thumbnail.custom_minimum_size = Vector2(84,72)
	thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumbnail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(thumbnail)
	var more:=Button.new()
	more.text="More ▾"
	more.focus_mode=Control.FOCUS_NONE
	more.custom_minimum_size=Vector2(84,48)
	more.add_theme_font_size_override("font_size",15)
	more.tooltip_text="Where its goods come from, and what each level brings"
	side.add_child(more)
	var box:=VBoxContainer.new()
	box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",4)
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var head:=HBoxContainer.new()
	head.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	var title:=_card_label(head,17,Color("#ffe4a8"))
	title.text=kind.replace("_"," ").capitalize()
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	var count:=_card_label(head,15,Color("#b1bdb0"))
	count.autowrap_mode=TextServer.AUTOWRAP_OFF
	count.size_flags_horizontal=Control.SIZE_SHRINK_END
	var about:=_card_label(box,15,Color("#e7e7db"))
	var recipe:=_card_chips(box)
	recipe.hide()
	var gives:=_card_label(box,15,Color("#bcd3e2"))
	var land:=_card_label(box,15,Color("#ffd3a8"))
	land.hide()
	var chips:=_card_chips(box)
	var why:=_card_label(box,15,Color("#e1c18a"))
	var details:=_card_label(box,15,Color("#c9d3c4"))
	details.hide()
	more.pressed.connect(func():
		details.visible=not details.visible
		more.text="Less ▴" if details.visible else "More ▾")
	# Text scaling and longer lines make the card taller; it always fits what it says.
	row.minimum_size_changed.connect(func():
		b.custom_minimum_size.y = maxf(150, row.get_combined_minimum_size().y + 16))
	card_parts[kind]={"title":title,"chips":chips,"why":why,"count":count,"about":about,"recipe":recipe,"gives":gives,"land":land,"details":details,"more":more}
	return b

func _card_label(parent: Control, size: int, color: Color) -> Label:
	var label:=Label.new()
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _card_chips(parent: Control) -> HFlowContainer:
	var chips:=HFlowContainer.new()
	chips.add_theme_constant_override("h_separation",4)
	chips.add_theme_constant_override("v_separation",2)
	chips.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(chips)
	return chips

## Icon, then "2 Wood" (never a bare picture: every good is named). `short` marks what is missing.
func _good_chip(parent: Control, good: String, amount: int, short: bool = false) -> void:
	var icon:=TextureRect.new()
	var path:="res://assets/ui/icons/goods/%s.svg" % good
	if ResourceLoader.exists(path):
		icon.texture=load(path)
	icon.custom_minimum_size=Vector2(20,20)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)
	_word(parent,"%d %s" % [amount,ProductionMap.good_name(settlement.cfg["content"],good).to_lower()],Color("#ffc1a2") if short else Color("#e7e7db"))

func _word(parent: Control, text: String, color: Color) -> Label:
	var label:=_card_label(parent,15,color)
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	return label

## The parts of a card that only depend on the content files, filled once.
func _fill_card_facts(kind: String) -> void:
	var parts: Dictionary=card_parts[kind]
	if parts.has("filled"):
		return
	parts["filled"]=true
	var content: Dictionary=settlement.cfg["content"]
	parts.about.text=Info.about(content,kind)
	var record:=Info.recipe(content,kind)
	if not record.is_empty():
		for good in record["inputs"]:
			_good_chip(parts.recipe,str(good),int(record["inputs"][good]))
		_word(parts.recipe,"→" if not record["inputs"].is_empty() else "Makes",Color("#ffe4a8"))
		for good in record["outputs"]:
			_good_chip(parts.recipe,str(good),int(record["outputs"][good]))
		parts.recipe.show()
	parts.gives.text=Info.rate_line(content,kind) if not record.is_empty() else Info.gives_line(content,kind)
	parts.gives.visible=parts.gives.text!=""
	parts.details.text="\n".join(PackedStringArray(Info.details(content,kind).map(func(line): return "• "+str(line))))

## "Farmland only": say it on the card, before anyone pays for a blueprint they cannot use yet.
func _land_line(kind: String) -> String:
	var tags: Array=settlement.spec(kind).get("regions",[])
	if tags.is_empty():
		return ""
	var words:=" or ".join(PackedStringArray(tags))
	for tag in tags:
		for section in settlement.region_sections(tag):
			if settlement.owned.has(section):
				return ""
	return "Only on %s. You own none yet: claim some on the Map." % words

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
		parts.append("%d %s" % [costs[kind],"tool" if kind=="tools" and costs[kind]==1 else kind])
	return " + ".join(parts)

func refresh(model, town: Settlement, tab: String, can_manage: bool, actors: Array, plans: Array[Dictionary] = []) -> void:
	settlement=town
	actor_points=actors
	gear_panel.visible=can_manage and tab=="gear"
	build_panel.visible=can_manage and tab=="build"
	if gear_panel.visible:
		info.text="%s bag · %d slots · %s · %d/%d + %d/%d ammo" % [str(model.bag).capitalize(),model.bag_capacity(model.bag),"Rifle" if model.weapon=="ranged" else "Crowbar",model.magazine,model.cfg["combat"]["magazine"],model.reserve,model.reserve_cap()]
		trait_hint.text="Train at HQ with surplus goods." if at_hq else "Return to HQ to train or change equipment."
		for branch in trait_buttons:
			var rank := int(model.traits[branch])
			var button: Button = trait_buttons[branch]
			var effect: String = {"packing":"+5 → +10 bag slots", "fieldcraft":"+10% → +20% gathering speed", "craftsmanship":"+10% → +20% machine speed"}[branch]
			trait_labels[branch].text = "%s   %s   %s" % [branch.capitalize(), ["○ ○","● ○","● ●"][rank], effect]
			var cost: Dictionary = model.TRAIT_COSTS[rank] if rank < 2 else {}
			button.text = "Fully trained" if rank == 2 else "Rank %d · %s" % [rank + 1, _cost(cost)]
			button.disabled = not at_hq or rank == 2 or not _affordable(cost)
		var pack := int(model.hero_pack)+1
		var ready: bool = model.gear_count("hero_pack_%d" % pack)>0
		equip_buttons["hero_pack"].text = "Best crafted pack equipped" if pack>3 else ("Equip hero pack %d" % pack if ready else "Requires crafted hero pack %d" % pack)
		equip_buttons["hero_pack"].disabled = not ready
		for id in buy_buttons:
			var b: Button=buy_buttons[id]
			b.disabled=not at_hq or model.unlocked[id] or not _affordable(model.cost(id)) or (id in ["ranged","armor"] and not town.has_workbench())
			b.text="Unlocked ✓" if model.unlocked[id] else "Unlock · "+_cost(model.cost(id))
			if not model.unlocked[id] and id in ["ranged","armor"] and not town.has_workbench():
				b.text+=" · Workshop required"
		equip_buttons["standard"].text="Standard · %d cargo / 18 ammo" % model.bag_capacity("standard")+(" ✓" if model.bag=="standard" else "")
		equip_buttons["hauler"].text="Hauler · %d cargo / 9 ammo" % model.bag_capacity("hauler")+(" ✓" if model.bag=="hauler" else "")
		equip_buttons["melee"].text="Equip crowbar"+(" ✓" if model.weapon=="melee" else "")
		equip_buttons["ranged"].text="Equip rifle"+(" ✓" if model.weapon=="ranged" else "")
		equip_buttons["hauler"].disabled=not model.unlocked["hauler"]
		equip_buttons["ranged"].disabled=not model.unlocked["ranged"]
		equip_buttons["armor"].disabled=not model.unlocked["armor"]
		equip_buttons["armor"].text="Equip armor"+(" ✓" if model.armored else "")
		equip_buttons["no_armor"].text="Remove armor"
		equip_buttons["standard"].disabled=false
		equip_buttons["melee"].disabled=false
		equip_buttons["no_armor"].disabled=false
		equip_buttons["store"].disabled=model.magazine+model.reserve==0 or model.ammo_locker>=model.locker_capacity()
		equip_buttons["retrieve"].disabled=model.ammo_locker==0 or model.magazine+model.reserve>=int(model.cfg["combat"]["magazine"])+model.reserve_cap()
		info.text+="\nHQ ammo locker %d/%d" % [model.ammo_locker,model.locker_capacity()]
		if not at_hq:
			for b in equip_buttons.values():
				b.disabled=true
		message.text=model.last_result
	if build_panel.visible:
		_refresh_plans(plans)
		if plans_rows.visible:
			for plan in plans:
				plan_labels[plan.id].text=town.plan_status(plan)
		_refresh_cards()
		_refresh_grid()

func _update_plans_caption() -> void:
	plans_toggle.text = "Plans · %d %s" % [shown_plans.size(), "▴" if plans_rows.visible else "▾"]

func _refresh_plans(plans: Array[Dictionary]) -> void:
	if plans == shown_plans:
		return
	shown_plans = plans
	plan_labels.clear()
	for child in plans_rows.get_children():
		plans_rows.remove_child(child)
		child.queue_free()
	plans_toggle.visible = not plans.is_empty()
	if plans.is_empty():
		plans_rows.hide()
		return
	_update_plans_caption()
	for plan in plans:
		var row := HBoxContainer.new()
		plans_rows.add_child(row)
		var drag := PlanDrag.new()
		drag.plan_id = plan["id"]
		drag.destination = plan["anchor"]
		drag.reorder = func(id: String, cell: Vector2i): command.emit("reorder_plan", id, cell, false)
		drag.text = "≡  " + str(settlement.spec(plan["kind"]).get("name", str(plan["kind"]).capitalize()))
		drag.alignment = HORIZONTAL_ALIGNMENT_LEFT
		drag.custom_minimum_size.y = 48
		drag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		drag.add_theme_font_size_override("font_size", 16)
		drag.tooltip_text = "Drag to reorder"
		row.add_child(drag)
		var id: String = plan["id"]
		var cancel := _button(row, "Cancel", func(): command.emit("cancel_plan", id, Vector2i.ZERO, false))
		cancel.custom_minimum_size = Vector2(86, 48)
		cancel.size_flags_horizontal = Control.SIZE_FILL
		plan_labels[id]=_label(plans_rows,"",15)
		plan_labels[id].add_theme_color_override("font_color",Color("#efcf91"))

## Card captions: name, cost chips and why it cannot be placed yet (facts, never auto-fixed).
func _refresh_cards() -> void:
	var ranks:={}
	for kind in cards:
		var b: Button=cards[kind]
		var shown: bool=building_shown.call(kind)
		b.visible=shown
		type_picker.set_item_disabled(TYPES.find(kind),not shown)
		var spec:=settlement.spec(kind)
		var cost:=settlement.cost(kind)
		var reason:=""
		if spec.is_empty():
			reason="not in this build"
		elif not settlement.has_blueprint(kind):
			reason="needs the %s blueprint" % kind.replace("_"," ")

		var parts: Dictionary=card_parts[kind]
		_fill_card_facts(kind)
		var standing:=0
		for item in settlement.buildings:
			if item["kind"]==kind:
				standing+=1
		parts.count.text="You have %d" % standing if standing>0 else ""
		parts.land.text=_land_line(kind)
		parts.land.visible=parts.land.text!=""
		var display_name := str(spec.get("name", kind.capitalize()))
		if parts.title.text != display_name:
			parts.title.text = display_name
			type_picker.set_item_text(TYPES.find(kind), display_name)
		# Without the blueprint, the chips show what the blueprint costs (paid from storage).
		var locked := reason.begins_with("needs the")
		if locked:
			cost = settlement.blueprint_cost(kind)
		var chips: HFlowContainer=parts["chips"]
		var shortages := {}
		var missing := {}
		for good in cost:
			var shortfall := int(cost[good]) - settlement.ledger.available(good)
			shortages[good] = shortfall > 0
			if shortfall > 0:
				missing[good] = shortfall
		if reason == "" and not missing.is_empty():
			reason = "not enough goods"
		var chip_key := str(locked) + str(cost) + str(shortages)
		if chips.get_meta("key","")!=chip_key:
			chips.set_meta("key",chip_key)
			for child in chips.get_children():
				chips.remove_child(child)
				child.queue_free()
			_word(chips,"Blueprint:" if locked else "Cost:",Color("#b1bdb0"))
			for good in cost:
				_good_chip(chips,str(good),int(cost[good]),shortages[good])
		var why: Label = parts.why
		var caption := _short_reason(reason)
		var blueprint_missing := {}
		if reason == "not enough goods":
			caption = "Need " + _cost(missing)
		elif reason.is_empty():
			caption = "Materials ready"
		elif locked:
			blueprint_missing = missing
			caption = "Buy blueprint" if missing.is_empty() else ("Blueprint · need " + _cost(missing))
		why.text = caption
		why.add_theme_color_override("font_color", Color("#a5ebc3") if reason.is_empty() else Color("#ffd3a8"))
		b.tooltip_text = display_name + " · " + caption
		b.disabled = reason not in ["", "not enough goods"] and not (reason.begins_with("needs the") and blueprint_missing.is_empty())
		# Order: ready to build, then short of goods, then locked by blueprint or tier.
		var rank:=0 if reason=="" else (1 if reason=="not enough goods" or not b.disabled else 2)
		ranks[kind]=rank*100+TYPES.find(kind)
	# Ready cards lead within the selected category.
	for g in range(group_grids.size()):
		var g_grid: GridContainer=group_grids[g]
		var order: Array=BUILD_CATEGORIES[g]["kinds"].duplicate()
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
	return reason

func _refresh_grid() -> void:
	if settlement==null or not build_panel.visible:
		return
	var kind: String=TYPES[type_picker.selected]
	var turn:=rotate_button.button_pressed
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
	var funded := settlement.can_fund(kind)
	place_button.disabled=not valid_preview
	place_button.text="Build selected" if funded else "Plan selected"
	var removal:=settlement.demolition_preview(anchor)
	demolish_button.disabled=not removal["ok"]
	demolish_button.text="Remove · refund "+_cost(removal["refund"]) if settlement.building_at(anchor)>=0 else "Remove selected building…"
	build_info.text=("Waits for materials in Plans.\n" if not funded else "")+preview_reason+("\n"+settlement.last_result if not settlement.last_result.is_empty() else "")

## The claim lines (Stage 2: shown on the Map's section card): the land's name and what it offers, then either
## "ready" or every step missing. `saving` (ProductionMap.claim_saving_line, derived) is shown when only goods are
## missing: what the town saves for, or "Saving after houses are stocked" while a built house waits on goods.
static func claim_text(town: Settlement, section: Vector2i, assigned: bool, saving: String = "") -> String:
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
	if saving!="" and town.claim_gates_clear(section,assigned):
		lines.append(saving)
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
	dialog.dialog_text=p["reason"]+"\nRefund: "+_cost(p["refund"])+"\nRemoving a store lowers your storage."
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
