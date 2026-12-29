extends CanvasLayer
const Art = preload("res://scripts/ui/art.gd")
const UiTheme := preload("res://scripts/view/look/ui_theme.gd")
const Valley=preload("res://scripts/core/valley.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
const Settlement=preload("res://scripts/systems/settlement.gd")
const Content=preload("res://scripts/core/content.gd")
const ProductionMap=preload("res://scripts/core/production_map.gd")
const Info=preload("res://scripts/ui/building_info.gd")
const Kit=preload("res://scripts/ui/kit.gd")
const AskCard=preload("res://scripts/ui/ask_card.gd")
const RecentRow=preload("res://scripts/ui/recent_row.gd")
const CARD_HEIGHT := 118.0
signal command(action: String,id: String,cell: Vector2i,rotated: bool)
## The page of a building in Help.
signal look_requested(what: String,id: String)
signal plans_cancelled(ids: Array)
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

var build_panel: PanelContainer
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
const SECTIONS=["NW","N","NE","W","Center","E","SW","S","SE"]
const TYPES=["shelter","house","depot","warehouse","drop_point","lumber_yard","scrap_yard","sawmill","well","kiln","farm","herb_garden","workshop","smelter","camp","ammo_bench","electronics_lab","trading_post","quarry","flax_field","loom","wall","gate","guard_tower","fire_tower","cannon_tower","sulphur_pit","powder_mill","salt_pan","fish_house","mortar_tower"]
## Stage 2 (owner Q3): a card shows only while this says so (ReleaseGate.building_shown, set by the world):
## V2 buildings stay hidden, not greyed, until their tier. Gunsmith, barracks and armoury wait for R2.
var building_shown: Callable = func(_kind: String) -> bool: return true
var cards: Dictionary={}
var card_parts: Dictionary={}
var group_grids: Array=[]
const BUILD_CATEGORIES := [
	{"id": "homes", "name": "Homes", "icon": "house", "kinds": ["shelter", "house"]},
	{"id": "defend", "name": "Defend", "icon": "tower", "kinds": ["guard_tower", "fire_tower", "cannon_tower", "mortar_tower", "wall", "gate"]},
	# Whole chains, each in a frame of its own (ProductionMap.CHAINS); the Camp gathers for all of them.
	{"id": "make", "name": "Make", "icon": "maker", "chains": true, "kinds": ["lumber_yard", "sawmill", "kiln", "scrap_yard", "ammo_bench", "smelter", "workshop", "electronics_lab", "farm", "well", "herb_garden", "quarry", "flax_field", "loom", "sulphur_pit", "powder_mill", "salt_pan", "fish_house", "camp"]},
	{"id": "store", "name": "Store", "icon": "package", "kinds": ["warehouse", "drop_point", "depot"]},
	{"id": "trade", "name": "Trade", "icon": "trade", "kinds": ["trading_post"]},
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
## id -> its coin button; plan_lacks (set by the world): id -> {goods, coins, have}, what neither it nor the store has.
var plan_coins := {}
var plan_lacks: Callable
signal plan_bought(id: String)
## The last few kinds: one tap instead of a tab and a card. The world says which (used_kinds).
var recent: RecentRow
var again_box: VBoxContainer
var used_kinds: Array = []
## Where each tab was left.
var _scrolled := {}
## The order of the cards is settled when a tab opens; they never change places under the finger.
var _sort_due := true
var _cards_of: Array = []
func _ready() -> void:
	layer=2
	build_panel=_panel()
	Kit.bare(build_panel)
	var build:=_scroll(build_panel)
	build_column=build
	recent=RecentRow.new()
	recent.picked.connect(func(kind: String): command.emit("build_mode",kind,Vector2i.ZERO,false))
	# First what kind of building, then the cards. What was built last waits below them, with its name.
	var tabs := Kit.track(build)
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
		button.custom_minimum_size = Vector2(56, 66)
		button.toggle_mode = true
		Kit.tab(button)
		Kit.set_icon(button, Kit.texture(category["icon"]), 32)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("h_separation", 0)
		# All tabs in one row: narrow sides, so their names are whole at the largest text too.
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var skin := button.get_theme_stylebox(state).duplicate() as StyleBox
			skin.content_margin_left = 4
			skin.content_margin_right = 4
			button.add_theme_stylebox_override(state, skin)
		category_buttons[key] = button
		var category_grid := GridContainer.new()
		category_grid.columns = 1
		category_grid.add_theme_constant_override("h_separation", 8)
		category_grid.add_theme_constant_override("v_separation", 8)
		buildings_box.add_child(category_grid)
		group_grids.append(category_grid)
		for kind in category["kinds"]:
			var card_kind: String = kind
			# Owner (2026-12-20): a card without its blueprint buys the blueprint from storage; then it builds.
			cards[kind] = _card(_chain_frame(category_grid, kind) if category.has("chains") else category_grid, card_kind, func(): _open_card(card_kind))
	again_box=Kit.column(buildings_box,4)
	Kit.label(again_box,"Built last",16,Kit.QUIET)
	again_box.add_child(recent)
	more_toggle=_button(buildings_box,"By hand ▾",func():
		more_box.visible=not more_box.visible
		more_toggle.text="By hand ▴" if more_box.visible else "By hand ▾")
	more_box=VBoxContainer.new()
	more_box.add_theme_constant_override("separation",6)
	more_box.visible=false
	buildings_box.add_child(more_box)
	pave_button=_button(more_box,"Pave the selected cell (a road tile)",func(): command.emit("pave","",anchor,false))
	_label(more_box,"Pick a spot by hand",17)
	section_picker=OptionButton.new()
	section_picker.custom_minimum_size.y=46
	# Phase A: the land picker covers the whole valley (8 x 8); unexplored land shows "?".
	var all_sections: Array=Valley.all_sections()
	for section in all_sections:
		section_picker.add_item(str(section))
	section_picker.select(all_sections.find(Vector2i(1,1)))
	section_picker.item_selected.connect(func(i: int):
		selected=all_sections[i]
		anchor=Valley.first_cell(selected)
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
	for y in Valley.SECTION_CELLS.y:
		for x in Valley.SECTION_CELLS.x:
			var c:=Vector2i(x,y)
			var b:=Button.new()
			b.custom_minimum_size=Vector2(40,42)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.focus_mode=Control.FOCUS_NONE
			b.pressed.connect(func(): anchor=Valley.first_cell(selected)+c; last_key=""; _refresh_grid())
			grid.add_child(b)
			tiles[c]=b
	build_info=_label(more_box,"",15)
	place_button=_button(more_box,"Build selected",func(): command.emit("place",TYPES[type_picker.selected],anchor,rotate_button.button_pressed))
	demolish_button=_button(more_box,"Remove selected building…",_confirm_demolition)
	_show_view("homes")
	build_panel.hide()
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

## A wall is built by sides; one piece by hand is a button on that bar.
## The frame of a chain: on top what it starts from and what that becomes, below the buildings in that order.
var chain_frames: Dictionary = {}
func _chain_frame(grid: Control, kind: String) -> Control:
	for chain in ProductionMap.CHAINS:
		if not chain["buildings"].has(kind):
			continue
		var raw: String = chain["raw"]
		if not chain_frames.has(raw):
			var frame := PanelContainer.new()
			frame.name = "Chain_" + raw
			frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			frame.mouse_filter = Control.MOUSE_FILTER_PASS
			frame.add_theme_stylebox_override("panel", Kit.skin(Color("#f3e3bd"), Color("#e2cd98"), 18, 2, 7))
			grid.add_child(frame)
			var col := Kit.column(frame, 6)
			var head := Kit.row(col, 6)
			Kit.picture(head, Kit.good_texture(raw), 32)
			Kit.title(head, Kit.words(raw), 20)
			Kit.label(head, "→", 20, Kit.QUIET)
			var becomes := {}
			for good in chain["goods"]:
				becomes[good] = Kit.picture(head, Kit.good_texture(good), 28)
				becomes[good].tooltip_text = Kit.words(good)
			chain_frames[raw] = {"frame": frame, "cards": col, "becomes": becomes, "buildings": chain["buildings"]}
		return chain_frames[raw]["cards"]
	return grid

## A chain shows once one of its buildings does, and only what can be made of it by now.
func _refresh_chains() -> void:
	for raw in chain_frames:
		var row: Dictionary = chain_frames[raw]
		var seen: Array = row["buildings"].filter(func(kind): return cards[kind].visible)
		row["frame"].visible = not seen.is_empty()
		var made := {}
		for r in settlement.cfg["content"]["recipes"]["recipes"]:
			if seen.any(func(kind): return str(settlement.spec(kind).get("station", "")) == str(r["station"])):
				made.merge(r["outputs"])
		for good in row["becomes"]:
			row["becomes"][good].visible = made.has(good)

func _open_card(kind: String) -> void:
	command.emit("side_mode" if kind == "wall" else ("build_mode" if settlement.has_blueprint(kind) else "buy_blueprint"), kind, Vector2i.ZERO, false)

func _show_view(view: String) -> void:
	if not category_buttons.has(view):
		return
	var scroll := build_panel.get_child(0) as ScrollContainer
	if view != build_view:
		_scrolled[build_view] = scroll.scroll_vertical
	_sort_due = true
	build_view = view
	for index in range(BUILD_CATEGORIES.size()):
		var key: String = BUILD_CATEGORIES[index]["id"]
		group_grids[index].visible = key == view
		category_buttons[key].set_pressed_no_signal(key == view)
	more_box.hide()
	more_toggle.text = "By hand ▾"
	_back_to.call_deferred(view)
	if settlement != null and build_panel.visible:
		_refresh_cards()

## Where this tab was left; the list has its new length only after its cards were laid out.
func _back_to(view: String) -> void:
	await get_tree().process_frame
	if build_view == view:
		(build_panel.get_child(0) as ScrollContainer).scroll_vertical = int(_scrolled.get(view, 0))

func focus_building(kind: String) -> void:
	for category in BUILD_CATEGORIES:
		if kind in category["kinds"]:
			_show_view(category["id"])
			return

## One compact card per building (owner, 2026-12-22: "too much text that explains nothing"): picture, name, what
## goes in and comes out, and the price. A price in red is short: "3/8 planks" = you have 3 of 8. The "?"
## opens its page in Help.
func _card(parent: Control, kind: String, callback: Callable) -> Button:
	var b:=Button.new()
	b.custom_minimum_size=Vector2(128,CARD_HEIGHT)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(callback)
	for state in ["normal","hover"]:
		b.add_theme_stylebox_override(state,Kit.key(Kit.CARD,Kit.LIP,16,8))
	b.add_theme_stylebox_override("pressed",Kit.skin(Kit.PICKED,Kit.PICKED_EDGE,16,3,8))
	b.add_theme_stylebox_override("disabled",Kit.skin(Color("#f3e8cf"),Color("#e2d2a9"),16,2,8))
	parent.add_child(b)
	var page:=Kit.column(b,6)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.offset_left=10
	page.offset_right=-8
	page.offset_top=8
	page.offset_bottom=-12
	var row:=Kit.row(page,10)
	var thumb_path := "res://assets/ui/thumbs/%s.png" % kind
	Kit.picture(row,Art.of(thumb_path) if ResourceLoader.exists(thumb_path) else (Kit.texture("cannon") if kind.ends_with("_tower") else Kit.good_texture("powder" if kind=="powder_mill" else kind.get_slice("_",0))),96)
	var box:=Kit.column(row,3)
	box.alignment=BoxContainer.ALIGNMENT_CENTER
	var head:=Kit.row(box)
	var title:=Kit.title(head,kind.replace("_"," ").capitalize(),20)
	var count:=Kit.label(head,"",16,Kit.QUIET)
	var about:=_card_label(box,15,Kit.QUIET)
	var recipe:=_card_chips(box)
	recipe.hide()
	var gives:=_card_label(box,15,Kit.TEXT)
	var land:=_card_label(box,15,Kit.WARN)
	land.hide()
	var why:=_card_label(box,15,Kit.GOOD)
	var chips:=_card_chips(box)
	var more:=Kit.button(row,"",func(): look_requested.emit("building",kind),false,Kit.texture("circle-help"),48)
	more.flat=true
	more.tooltip_text="More"
	# Text scaling and longer lines make the card taller; it always fits what it says.
	page.minimum_size_changed.connect(func():
		b.custom_minimum_size.y = maxf(CARD_HEIGHT, page.get_combined_minimum_size().y + 20))
	card_parts[kind]={"title":title,"chips":chips,"why":why,"count":count,"about":about,"recipe":recipe,"gives":gives,"land":land,"look":more}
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

## Icon, then "2 wood" (never a bare picture: every good is named). `have` >= 0 marks a price you cannot pay yet.
func _good_chip(parent: Control, good: String, amount: int, have: int = -1) -> void:
	var words: String=ProductionMap.good_name(settlement.cfg["content"],good).to_lower()
	Kit.amount(parent,Kit.good_texture(good),"%s %s" % [str(amount) if have<0 else "%d/%d" % [have,amount],words],Kit.TEXT if have<0 else Kit.WARN,15,24)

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
	var record:=Info.recipe(content,kind)
	if not record.is_empty():
		for good in record["inputs"]:
			_good_chip(parts.recipe,str(good),int(record["inputs"][good]))
		_word(parts.recipe,"→" if not record["inputs"].is_empty() else "Makes",Kit.QUIET)
		for good in record["outputs"]:
			_good_chip(parts.recipe,str(good),int(record["outputs"][good]) if not record.has("alone") else roundi(Info.alone_per_minute(record,1,float(Info.pace["alone"]))))
		if record.has("alone"): # it needs nobody, so what it brings can be told outright
			_word(parts.recipe,"a minute, on its own",Kit.TEXT)
		else:
			_word(parts.recipe,"· %s a minute for each Maker" % Info._number(Info.per_minute(record)*float(Info.pace["machines"])),Kit.TEXT)
		for id in Info.spec(content,kind).get("recipes",[]):
			var further: Dictionary=Content.recipe(content,str(id))
			if further.has("line"): # what a bigger one also makes
				_word(parts.recipe,"· L%d" % int(further["line"]),Kit.QUIET)
				Kit.picture(parts.recipe,Kit.good_texture(str(further["outputs"].keys()[0])),20).tooltip_text=Kit.words(str(further["outputs"].keys()[0]))
		parts.recipe.show()
	var tower:=Info.tower_facts(content,kind)
	for fact in tower: # how far, how hard, whom, and what it uses
		Kit.amount(parts.recipe,Kit.good_texture(fact["good"]) if fact.has("good") else Kit.texture(fact["icon"]),str(fact["text"]),Kit.TEXT,15,24)
	if not tower.is_empty():
		parts.recipe.show()
		parts.recipe.add_theme_constant_override("h_separation",10)
	if record.is_empty() and tower.is_empty(): # a home, a store: beds, room and daily needs as pictures
		for fact in Info.level_facts(content,kind,1):
			Kit.amount(parts.recipe,Kit.good_texture(fact["good"]) if fact.has("good") else Kit.texture(fact["icon"]),str(fact["text"]),Kit.TEXT,15,24)
		parts.recipe.add_theme_constant_override("h_separation",10)
		parts.recipe.show()
	# A wall has no numbers of its own to show.
	parts.gives.text="A whole side in one go" if kind=="wall" else (Info.gives_line(content,kind) if record.is_empty() and Info.level_facts(content,kind,1).is_empty() else "")
	parts.gives.visible=parts.gives.text!=""
	parts.about.text=Info.about(content,kind)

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
	return "Needs %s: claim some on the Map" % words

func _panel() -> PanelContainer:
	var panel:=PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left=12
	panel.offset_right=-12
	panel.offset_top=370
	panel.offset_bottom=-12
	panel.add_theme_stylebox_override("panel",Kit.plate(10))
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

## The names of this run's land in the picker (after a start and a load).
func name_land(town: Settlement) -> void:
	var sections: Array=Valley.all_sections()
	for i in range(sections.size()):
		section_picker.set_item_text(i,str(town.region_info(sections[i])[0]))

func refresh(town: Settlement, tab: String, can_manage: bool, actors: Array, plans: Array[Dictionary] = []) -> void:
	settlement=town
	actor_points=actors
	build_panel.visible=can_manage and tab=="build"
	_sort_due=_sort_due or not build_panel.visible
	if build_panel.visible:
		recent.show_kinds(RecentRow.kinds_of(town,used_kinds,building_shown))
		again_box.visible=recent.visible
		_refresh_plans(plans)
		if plans_rows.visible:
			for plan in plans:
				if plan_labels.has(plan.id):
					plan_labels[plan.id].text=town.plan_status(plan)
				if plan_coins.has(plan.id) and plan_lacks.is_valid():
					var lacks: Dictionary=plan_lacks.call(plan.id)
					var b: Button=plan_coins[plan.id]
					b.visible=not lacks["goods"].is_empty() and int(lacks["have"])>0
					b.text="Buy for %d" % int(lacks["coins"])
					b.disabled=int(lacks["coins"])>int(lacks["have"])
		_refresh_cards()
		_refresh_grid()

func _update_plans_caption() -> void:
	plans_toggle.text = "Plans · %d %s" % [shown_plans.size(), "▴" if plans_rows.visible else "▾"]

func _refresh_plans(plans: Array[Dictionary]) -> void:
	if plans == shown_plans:
		return
	shown_plans = plans
	plan_labels.clear()
	plan_coins.clear()
	for child in plans_rows.get_children():
		plans_rows.remove_child(child)
		child.queue_free()
	plans_toggle.visible = not plans.is_empty()
	if plans.is_empty():
		plans_rows.hide()
		return
	_update_plans_caption()
	var line_row: Array = [] # walls that wait one after the other are one row
	for i in range(plans.size()):
		var plan := plans[i]
		var line: bool = plan["kind"] in Settlement.LINE_KINDS
		if line:
			line_row.append(plan["id"])
			if i + 1 < plans.size() and plans[i + 1]["kind"] in Settlement.LINE_KINDS and plans[i + 1].has("level_to") == plan.has("level_to"):
				continue
		var row := HBoxContainer.new()
		plans_rows.add_child(row)
		# Only the grip drags a plan to another place in line; the rest of the row lets the list scroll.
		var drag := PlanDrag.new()
		drag.plan_id = plan["id"]
		drag.destination = plan["anchor"]
		drag.reorder = func(id: String, cell: Vector2i): command.emit("reorder_plan", id, cell, false)
		drag.text = "≡"
		drag.custom_minimum_size = Vector2(52, 48)
		drag.add_theme_font_size_override("font_size", 20)
		drag.tooltip_text = "Drag to reorder"
		drag.disabled = line_row.size() > 1 or plan.has("level_to")
		row.add_child(drag)
		var thumb := "res://assets/ui/thumbs/%s.png" % plan["kind"]
		if ResourceLoader.exists(thumb):
			Kit.picture(row, Art.of(thumb), 40)
		var words := Kit.column(row, 0)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		Kit.label(words, str(settlement.spec(plan["kind"]).get("name", str(plan["kind"]).capitalize())) + (" ×%d" % line_row.size() if line_row.size() > 1 else "") + (" · level %d" % int(plan["level_to"]) if plan.has("level_to") else ""), 16)
		plan_labels[plan["id"]] = Kit.label(words, "", 15, Kit.QUIET, true)
		if line_row.size() < 2: # coins for what is missing, at once
			var pay := Kit.coin_button(row, 0, true, func(): plan_bought.emit(plan["id"]), 116)
			pay.visible = false
			plan_coins[plan["id"]] = pay
		var ids: Array = line_row.duplicate() if line else [plan["id"]]
		line_row.clear()
		var cancel := _button(row, "Cancel", func(): plans_cancelled.emit(ids))
		cancel.custom_minimum_size = Vector2(86, 48)
		cancel.size_flags_horizontal = Control.SIZE_FILL

## Card captions: name, cost chips and why it cannot be placed yet (facts, never auto-fixed).
func _refresh_cards() -> void:
	# Ten times a second while the page is open: nothing to do unless goods, land, buildings or blueprints changed.
	var made_of:=[settlement.revision,settlement.sites.size(),settlement.blueprints.size(),settlement.Ledger.KINDS.map(func(good): return settlement.ledger.available(good)),building_shown]
	if made_of==_cards_of and not _sort_due:
		return
	_cards_of=made_of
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
		parts.count.text="×%d" % standing if standing>0 else ""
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
		var missing := {}
		for good in cost:
			var shortfall := int(cost[good]) - settlement.ledger.available(good)
			if shortfall > 0:
				missing[good] = shortfall
		if reason == "" and not missing.is_empty():
			reason = "not enough goods"
		var chip_key := str(locked) + str(cost) + str(missing)
		if chips.get_meta("key","")!=chip_key:
			chips.set_meta("key",chip_key)
			for child in chips.get_children():
				chips.remove_child(child)
				child.queue_free()
			for good in cost:
				_good_chip(chips,str(good),int(cost[good]),int(cost[good])-int(missing[good]) if missing.has(good) else -1)
		var why: Label = parts.why
		var blueprint_missing := missing if locked else {}
		# Only what the price does not say: this one is a blueprint first, or cannot be built here at all.
		why.text = "Buy the blueprint first:" if locked else ("" if reason == "not enough goods" else _short_reason(reason))
		why.visible = why.text != ""
		b.tooltip_text = display_name
		b.disabled = reason not in ["", "not enough goods"] and not (reason.begins_with("needs the") and blueprint_missing.is_empty())
		# Order: ready to build, then short of goods, then locked by blueprint or tier.
		var rank:=0 if reason=="" else (1 if reason=="not enough goods" or not b.disabled else 2)
		ranks[kind]=rank*100+TYPES.find(kind)
	# Ready cards lead within the selected category.
	_refresh_chains()
	for g in range(group_grids.size() if _sort_due else 0):
		if BUILD_CATEGORIES[g].has("chains"): # a chain keeps its order
			continue
		var g_grid: GridContainer=group_grids[g]
		var order: Array=BUILD_CATEGORIES[g]["kinds"].duplicate()
		order.sort_custom(func(a,b): return int(ranks[a])<int(ranks[b]))
		for i in range(order.size()):
			if cards[order[i]].get_index()!=i:
				g_grid.move_child(cards[order[i]],i)
	_sort_due=false
	var pave_cost:=settlement.cost("paving") if not settlement.spec("paving").is_empty() else {}
	pave_button.text="Pave the selected cell · %s" % _cost(pave_cost) if not pave_cost.is_empty() else "Pave the selected cell"

static func _short_reason(reason: String) -> String:
	if reason.begins_with("needs the"):
		return "needs blueprint"
	if reason.begins_with("unlocks at"):
		return "at "+reason.trim_prefix("unlocks at ")
	return reason

func _refresh_grid() -> void:
	if settlement==null or not build_panel.visible or not more_box.visible: # every look tries the whole way net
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
			var cell: Vector2i=Valley.first_cell(selected)+local
			var b: Button=tiles[local]
			b.text=""
			b.modulate=Color("#d5edc9") if settlement.owned.has(selected) else Color("#cfcabb")
			if settlement.reserved.has(cell):
				b.text="X"
				b.modulate=Color("#d8bfa4")
			if settlement.occupied.has(cell):
				b.text=str(settlement.occupied[cell]).left(1).to_upper()
				b.modulate=Color("#ffdf8f")
			if cells.has(cell):
				b.modulate=Color("#8fdc9b") if valid_preview else Color("#ff9c86")
		preview_reason=preview["reason"]+" · "+_cost(settlement.price(kind,anchor))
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
	var info: Array=town.region_info(section) if town.is_revealed(section) else ["Unexplored land","Walk there to lift the fog and see what it holds."]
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

func _confirm_demolition() -> void:
	var chosen:=anchor
	var p:=settlement.demolition_preview(chosen)
	if not p["ok"]:
		return
	var dialog:=AskCard.new("Remove %s?" % str(settlement.spec(settlement.buildings[int(p["index"])]["kind"]).get("name","building")),Kit.texture("trash-2"),Kit.WARN,"Remove","Keep")
	add_child(dialog)
	var about:="" if p["refund"].is_empty() else "You get this back"
	if settlement.holder_capacity_of(settlement.buildings[int(p["index"])])>0:
		about+=(". " if about!="" else "")+"Storage gets smaller"
	dialog.about(p["refund"],about,"+")
	dialog.confirmed.connect(func(): command.emit("demolish","",chosen,false); dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)

func _apply_safe_area() -> void:
	var m:=SafeArea.margins(get_viewport())
	build_panel.offset_left=m.x
	build_panel.offset_right=-m.z
	build_panel.offset_top=382+m.y
	build_panel.offset_bottom=-m.w
