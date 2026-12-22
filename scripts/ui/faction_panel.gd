extends CanvasLayer
const SafeArea=preload("res://scripts/ui/safe_area.gd")
signal command(action: String, id: int, value: String, quantity: int)
signal focus(point: Vector3)
var panel: PanelContainer
var role_counts: Dictionary={}
var people_rows: VBoxContainer
var people_labels: Dictionary={}
var unassigned_line: Label
var injured_line: Label
var summary: Label
var feedback: Label
var housing_line: Label
var _syncing := false
var _last_count := -1
var _workers_seen: Array=[]
var target_labels: Dictionary={}
## Stage 2: the Guards order line under the Guard row ([Home] [Follow me]).
var hire_button: Button
var hire_hint: Label
var guards_order_row: HBoxContainer
var guards_home_button: Button
var guards_follow_button: Button
## M1-12: one row per job. Legacy roles (wood, scrap, food, operator, builder) still exist in old saves and
## fixtures; the panel folds them into these jobs. Guards appear only once a nest has been revealed.
const Roles = preload("res://scripts/core/roles.gd")
const JOB_ROWS := ["unassigned","gatherer","hauler","maker","trader"]
const JOB_NAMES := {"unassigned":"Unassigned","gatherer":"Gatherer","hauler":"Hauler","trader":"Trader","maker":"Maker","guard":"Guard"}
const JOB_HELP := {"unassigned":"gather whatever runs out soonest","gatherer":"bring in wood, scrap and food","hauler":"carry goods to stations, houses and sites","maker":"build sites and run stations","trader":"run trade routes","guard":"gather at home, or follow you and clear nests"}
const BAR_COLORS := {"working":Color("#7fa675"),"walking":Color("#829eab"),"waiting":Color("#c4ac69")}
var job_rows: Dictionary={}
var pin_buttons: Dictionary={}
var pin_targets: Array=[]
var people_toggle: Button
var balance_button: Button
var auto_jobs_button: Button
var more_toggle: Button
var more_box: VBoxContainer
var content: VBoxContainer
## Job pictures (owner, 2026-12-09: icons instead of words).
const JOB_ICONS := {"unassigned":"res://assets/ui/icons/roles/generalist.svg","gatherer":"res://assets/ui/icons/roles/gatherer.svg","hauler":"res://assets/ui/icons/roles/transporter.svg","maker":"res://assets/ui/icons/roles/builder.svg","trader":"res://assets/ui/icons/tabs/trade.svg","guard":"res://assets/ui/icons/roles/fighter.svg"}

## The job group a sim role belongs to.
static func group_of(role: String) -> String:
	role=Roles.canonical(role)
	if role in ["wood","scrap","food","gatherer"]:
		return "gatherer"
	return role

static func job_name(role: String) -> String:
	return str(JOB_NAMES.get(group_of(role),role.capitalize()))
var facts_line: Label
var target_summary: Label
var _jobs_anchor := 0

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
	panel.offset_top=370
	panel.offset_bottom=-16
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",3)
	scroll.add_child(column)
	content=column
	column.add_theme_constant_override("separation",8)
	# Simple People tab (owner, 2026-12-09) on the M1-12 data: a header line, a picture row per job
	# (name, activity bar, one short status, − count +), Balance; people, pins, housing, targets behind More.
	var header:=HBoxContainer.new()
	column.add_child(header)
	_icon(header,"res://assets/ui/icons/tabs/people.svg",28).tooltip_text="People"
	summary=_line(header,"",17)
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	unassigned_line=summary
	# Stage 1 (owner, 2026-12-17): Balance for me is the first, always-visible, primary control.
	var actions:=HBoxContainer.new()
	column.add_child(actions)
	balance_button=_button(actions,"Balance for me",func():command.emit("balance",-1,"",1))
	balance_button.tooltip_text="Split everyone by what the town needs now"
	balance_button.custom_minimum_size.y=52
	balance_button.add_theme_font_size_override("font_size",18)
	_primary(balance_button)
	auto_jobs_button=_button(actions,"Automatic jobs: OFF",func():command.emit("auto_jobs",-1,"",1))
	auto_jobs_button.tooltip_text="ON: people re-balance their jobs by themselves. OFF: jobs change only when you set them."
	hire_button=_button(column,"Hire settler · 4 food",func(): command.emit("recruit",-1,"",1))
	hire_hint=_line(column,"",15)
	hire_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hire_hint.add_theme_color_override("font_color",Color("#efcf91"))
	injured_line=_line(column,"",15)
	injured_line.add_theme_color_override("font_color",Color("#efa58b"))
	injured_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_build_job_row(column,"guard")
	# Stage 2 (M5-04): one Guards set with one order. Home: they gather. Follow me: up to 6 walk with you.
	guards_order_row=HBoxContainer.new()
	guards_order_row.add_theme_constant_override("separation",8)
	column.add_child(guards_order_row)
	_line(guards_order_row,"Guards",15)
	guards_home_button=_button(guards_order_row,"Home",func():command.emit("guards_order",-1,"home",1))
	guards_home_button.tooltip_text="Guards gather at home like Unassigned"
	guards_follow_button=_button(guards_order_row,"Follow me",func():command.emit("guards_order",-1,"follow",1))
	guards_follow_button.tooltip_text="Up to 6 follow you; the rest stay home"
	for b in [guards_home_button,guards_follow_button]:
		b.toggle_mode=true
		b.custom_minimum_size=Vector2(110,48)
	guards_order_row.visible=false
	for role in JOB_ROWS:
		_build_job_row(column,role)
	feedback = _line(column,"",15)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size.x = 300
	more_toggle=_button(column,"More ▾",func():
		more_box.visible=not more_box.visible
		more_toggle.text="Less ▴" if more_box.visible else "More ▾")
	more_box=VBoxContainer.new()
	more_box.add_theme_constant_override("separation",8)
	more_box.visible=false
	column.add_child(more_box)
	# Advanced: automatic jobs (off in new games). Changing a job by hand switches them off again.
	_line(more_box,"Advanced",16)
	var auto_help:=_line(more_box,"ON: people re-balance their jobs by themselves at dawn and whenever a building, site or person is added or lost. Setting a job by hand turns it OFF.",14)
	auto_help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	auto_help.add_theme_color_override("font_color",Color("#b1bdb0"))
	people_toggle=_button(more_box,"People ▾ · tap one to look, Pin to keep them at a building",func():
		people_rows.visible=not people_rows.visible
		people_toggle.text=("People ▴" if people_rows.visible else "People ▾")+" · tap one to look, Pin to keep them at a building")
	people_rows=VBoxContainer.new()
	people_rows.visible=false
	more_box.add_child(people_rows)
	housing_line = _line(more_box,"",15)
	housing_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	facts_line=_line(more_box,"",15)
	facts_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_line(more_box,"Stop gathering at",16)
	for kind in ["wood","scrap","food"]:
		var row:=HBoxContainer.new()
		more_box.add_child(row)
		_icon(row,"res://assets/ui/icons/goods/%s.svg" % kind,28).tooltip_text=kind.capitalize()
		var label:=_line(row,kind.capitalize(),15)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var target:=SpinBox.new()
		target.custom_minimum_size=Vector2(132,46)
		target.get_line_edit().add_theme_font_size_override("font_size",18)
		target.min_value=0
		target.max_value=80
		target.step=1
		target.value_changed.connect(func(value: float):
			if not _syncing:
				command.emit("target",-1,kind,int(value)))
		row.add_child(target)
		target_labels[kind]=target
	target_summary=_line(more_box,"",15)
	target_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	panel.visible = false
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

func _line(parent: Control, caption: String, size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color("#e7e7db"))
	parent.add_child(label)
	return label

func _icon(parent: Control, path: String, size: int) -> TextureRect:
	var icon := TextureRect.new()
	if ResourceLoader.exists(path):
		icon.texture = load(path)
	icon.custom_minimum_size = Vector2(size,size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(icon)
	return icon

func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.add_theme_font_size_override("font_size",16)
	button.custom_minimum_size.y=44
	button.clip_text=true
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

## The accent "primary" look of the card buttons (scripts/ui/components/card.gd).
static func _primary(button: Button) -> void:
	for state in ["normal","hover","pressed"]:
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("#d6b04a") if state=="normal" else (Color("#e2c260") if state=="hover" else Color("#b8953a"))
		skin.set_corner_radius_all(8)
		skin.content_margin_left = 10
		skin.content_margin_right = 10
		button.add_theme_stylebox_override(state, skin)
	for key in ["font_color","font_hover_color","font_pressed_color"]:
		button.add_theme_color_override(key, Color("#16241c"))

## One job row: picture, name (+ "N pinned"), the last day's activity bar, one short status line
## (the top waiting reason, else the capacity), and − count +.
func _build_job_row(column: VBoxContainer, role: String) -> void:
	var holder:=HBoxContainer.new()
	holder.add_theme_constant_override("separation",8)
	column.add_child(holder)
	_icon(holder,str(JOB_ICONS[role]),36).tooltip_text="%s · %s" % [JOB_NAMES[role],JOB_HELP[role]]
	var middle:=VBoxContainer.new()
	middle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	middle.alignment=BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation",3)
	holder.add_child(middle)
	var top:=HBoxContainer.new()
	middle.add_child(top)
	var name_label:=_line(top,str(JOB_NAMES[role]),16)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name_label.tooltip_text=str(JOB_HELP[role])
	name_label.mouse_filter=Control.MOUSE_FILTER_PASS
	var pinned_label:=_line(top,"",15)
	pinned_label.add_theme_color_override("font_color",Color("#b1bdb0"))
	var bar:=HBoxContainer.new()
	bar.custom_minimum_size=Vector2(0,6)
	bar.add_theme_constant_override("separation",0)
	bar.mouse_filter=Control.MOUSE_FILTER_PASS
	middle.add_child(bar)
	var rects:={}
	for key in BAR_COLORS:
		var rect:=ColorRect.new()
		rect.color=BAR_COLORS[key]
		rect.custom_minimum_size=Vector2(1,6)
		rect.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rect.size_flags_stretch_ratio=0.001
		rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.add_child(rect)
		rects[key]=rect
	# Owner, 2026-12-22: what a job does is on the screen, not in a tooltip a phone never shows.
	var help:=_line(middle,str(JOB_HELP[role]).left(1).to_upper()+str(JOB_HELP[role]).substr(1),14)
	help.name="Help"
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x=60
	var status:=_line(middle,"",15)
	status.add_theme_color_override("font_color",Color("#b1bdb0"))
	status.clip_text=true
	status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	status.custom_minimum_size.x=60
	var minus:=_button(holder,"−",func():command.emit("role_delta",-1,role,1))
	var count_label:=_line(holder,"0",22)
	count_label.custom_minimum_size.x=34
	count_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var plus:=_button(holder,"+",func():command.emit("role_delta",1,role,1))
	for b in [minus,plus]:
		b.custom_minimum_size=Vector2(52,48)
		b.size_flags_horizontal=Control.SIZE_SHRINK_END
	role_counts[role]=count_label
	# "capacity" and "reason" both point at the one status line; refresh decides which text it shows.
	job_rows[role]={"root":holder,"name":name_label,"pinned":pinned_label,"minus":minus,"plus":plus,"capacity":status,"bar":rects,"bar_box":bar,"reason":status}
	if role=="unassigned":
		# Unassigned is whoever is left: no buttons, but keep the space so the counts line up.
		minus.modulate=Color(1,1,1,0)
		plus.modulate=Color(1,1,1,0)
		minus.disabled=true
		plus.disabled=true
	if role=="guard":
		name_label.text="⚔ Guards"
		holder.visible=true

func _build_workers(workers: Array) -> void:
	for child in people_rows.get_children():
		people_rows.remove_child(child)
		child.queue_free()
	people_labels.clear()
	pin_buttons.clear()
	for worker in workers:
		var pid: int = worker.recruit_id
		var row:=HBoxContainer.new()
		people_rows.add_child(row)
		var look:=_button(row,"",func():command.emit("look",pid,"",1))
		look.alignment=HORIZONTAL_ALIGNMENT_LEFT
		look.custom_minimum_size.y=48
		people_labels[pid]=look
		var pin:=_button(row,"Pin",func():_cycle_pin(pid))
		pin.custom_minimum_size=Vector2(120,48)
		pin.size_flags_horizontal=Control.SIZE_SHRINK_END
		pin_buttons[pid]=pin
	_last_count = workers.size()

## Pin to building: the person's [Pin] button steps through the stations and Camps, then back to automatic.
func _cycle_pin(id: int) -> void:
	var current:=""
	for w in _workers_seen:
		if w.recruit_id==id:
			current=str(w.sim.workplace)
	var index:=pin_targets.find(current)
	var next:=""
	if current=="" and not pin_targets.is_empty():
		next=str(pin_targets[0])
	elif index>=0 and index+1<pin_targets.size():
		next=str(pin_targets[index+1])
	command.emit("pin",id,next,1)

func refresh(economy, workers: Array, can_manage: bool, _town=null, _unused: bool=false, board=null, facts: Dictionary={}, housing_text: String="", jobs: Dictionary={}) -> void:
	panel.visible = can_manage
	if not can_manage:
		return
	_workers_seen=workers
	if _last_count != workers.size():
		_build_workers(workers)
	if board!=null:
		var lines: PackedStringArray=[]
		for role in facts:
			var f: Dictionary=facts[role]
			lines.append("%s: %d%% working · %d%% walking · %d%% waiting" % [str(role),int(round(float(f["working"])*100.0)),int(round((float(f["walking_loaded"])+float(f["walking_empty"]))*100.0)),int(round((float(f["waiting"])+float(f["idle"]))*100.0))])
		facts_line.text="\n".join(lines)
	var tally:={}
	for w in workers:
		if economy.is_healthy(w.recruit_id):
			var g:=group_of(w.requested_role)
			tally[g]=int(tally.get(g,0))+1
	var counts: Dictionary=jobs.get("counts",tally)
	var capacity: Dictionary=jobs.get("capacity",{})
	var pins: Dictionary=jobs.get("pins",{})
	var activity: Dictionary=jobs.get("activity",{})
	pin_targets=jobs.get("pin_targets",[])
	var problem := str(jobs.get("hire_problem", ""))
	hire_button.disabled = not problem.is_empty()
	hire_hint.text = problem if hire_button.disabled else "A bed is ready. Hiring leaves dawn arrivals available."
	var guards_row: bool=bool(jobs.get("guards_visible",true))
	job_rows["guard"]["root"].visible=guards_row
	guards_order_row.visible=guards_row and int(counts.get("guard",0))>0
	var following: bool=str(jobs.get("guards",{}).get("order","home"))=="follow"
	guards_home_button.set_pressed_no_signal(not following)
	guards_follow_button.set_pressed_no_signal(following)
	for role in job_rows:
		var row: Dictionary=job_rows[role]
		var n:=int(counts.get(role,tally.get(role,0)))
		role_counts[role].text=str(n)
		var pinned:=int(pins.get(role,0))
		row["pinned"].text=("%d pinned" % pinned) if pinned>0 else ""
		var info: Dictionary=activity.get(role,{})
		var shares:={"working":float(info.get("working",0.0)),"walking":float(info.get("walking",0.0)),"waiting":float(info.get("waiting",0.0))}
		for key in shares:
			row["bar"][key].size_flags_stretch_ratio=maxf(0.001,float(shares[key]))
		row["bar_box"].visible=float(shares["working"])+float(shares["walking"])+float(shares["waiting"])>0.0
		row["bar_box"].tooltip_text=_activity_text(role,info,n)
		var status: Label=row["capacity"]
		# A short pause between two jobs is no news: name a reason only once it costs real time.
		var reason:=str(info.get("top_reason","")) if n>0 and float(shares["waiting"])>=0.2 else ""
		if reason!="":
			status.text="%d%% of the day waiting: %s" % [roundi(float(shares["waiting"])*100.0),reason]
			status.add_theme_color_override("font_color",Color("#e1c18a"))
		else:
			status.text=_short_capacity(role,capacity.get(role,{}))
			status.add_theme_color_override("font_color",Color("#b1bdb0"))
		status.tooltip_text=_capacity_text(role,capacity.get(role,{}))
		if role=="guard" and n==0:
			status.text="Tap + to form a squad"
		if role=="guard" and n>0:
			# '⚔ Guards 4 · 2 home · 2 with you'
			var guards: Dictionary=jobs.get("guards",{})
			status.text="%d home · %d with you" % [int(guards.get("home",n)),int(guards.get("with_you",0))]
			status.add_theme_color_override("font_color",Color("#b1bdb0"))
		status.visible=status.text!=""
	balance_button.disabled=false

	var hurt: PackedStringArray=[]
	for w in workers:
		if not economy.is_healthy(w.recruit_id):
			hurt.append("%s (%s)" % [w.sim.person_name if w.sim.person_name!="" else "R%d" % (w.recruit_id+1),str(economy.health[w.recruit_id])])
	injured_line.text="Hurt: "+", ".join(hurt)
	injured_line.visible=not hurt.is_empty()
	for w in workers:
		if people_labels.has(w.recruit_id):
			var trait_text:=str(w.sim.survivor_trait).replace("_"," ")
			people_labels[w.recruit_id].text="%s · %s%s · %s" % [w.sim.person_name if w.sim.person_name!="" else "R%d" % (w.recruit_id+1),job_name(w.requested_role),(" · "+trait_text) if trait_text!="" else "",str(w.state).replace("_"," ")]
	summary.text = "%d people · %d unassigned" % [economy.living_count(),int(counts.get("unassigned",0))]
	_syncing = true
	for worker in workers:
		var id: int = worker.recruit_id
		if pin_buttons.has(id):
			var workplace:=str(worker.sim.workplace)
			pin_buttons[id].text=("@ "+workplace.replace("_"," ").get_slice(" ",0).capitalize()) if workplace!="" else "Pin"
			pin_buttons[id].disabled=not economy.is_healthy(id) or pin_targets.is_empty() and workplace==""
	for kind in target_labels:
		var target: SpinBox=target_labels[kind]
		target.max_value=economy.ledger.storage_capacity
		if not target.get_line_edit().has_focus():
			target.set_value_no_signal(mini(int(economy.targets[kind]),economy.ledger.storage_capacity))
	_syncing = false
	var target_total:=0
	for kind in economy.targets:
		target_total+=int(economy.targets[kind])
	var headroom: int=economy.ledger.storage_capacity-target_total
	target_summary.text="Targets total %d/%d · %d space for deliveries" % [target_total,economy.ledger.storage_capacity,maxi(0,headroom)]
	if headroom<economy.ledger.cargo_capacity:
		target_summary.text+="\nTargets may leave too little room for your backpack."
	housing_line.text = housing_text
	feedback.text = economy.last_result
	feedback.visible = not economy.last_result.is_empty()
	fit_to_content()

## The panel is only as tall as what it shows, so the world stays visible below a short People tab.
func fit_to_content() -> void:
	# Inside the bottom sheet the sheet sizes the panel; offsets here would shrink it to one line.
	if panel.get_parent() is Container:
		return
	var view_h: float = get_viewport().get_visible_rect().size.y
	var m:=SafeArea.margins(get_viewport())
	var wanted: float = panel.offset_top + content.get_combined_minimum_size().y + 24.0
	panel.offset_bottom = -maxf(m.w, view_h - wanted)

## "Makers 6 · 5 spots (1 waiting)"-style capacity text from the sim snapshot.
static func _capacity_text(role: String, cap: Dictionary) -> String:
	match role:
		"maker":
			if cap.is_empty():
				return ""
			var text:="%d spots (%d at stations, %d open sites)" % [int(cap.get("spots",0)),int(cap.get("stations",0)),int(cap.get("sites",0))]
			if int(cap.get("waiting",0))>0:
				text+=" · %d waiting" % int(cap["waiting"])
			return text
		"gatherer":
			if cap.is_empty():
				return ""
			return "%d Camp slots (%d in Camps) · %d gathering freely" % [int(cap.get("camp_slots",0)),int(cap.get("slotted",0)),int(cap.get("free",0))]
		"trader":
			if cap.is_empty():
				return ""
			return "%d route slots%s" % [int(cap.get("slots",0))," · %d waiting" % int(cap["waiting"]) if int(cap.get("waiting",0))>0 else ""]
	return str(JOB_HELP.get(role,""))

## One short status for the row: "3 spots · 1 waiting", "2 Camp slots", "1 route slot".
static func _short_capacity(role: String, cap: Dictionary) -> String:
	if cap.is_empty():
		return ""
	match role:
		"maker":
			if int(cap.get("spots",0))==0:
				return ""
			return "%d %s%s" % [int(cap.get("spots",0)),"spot" if int(cap.get("spots",0))==1 else "spots"," · %d waiting" % int(cap["waiting"]) if int(cap.get("waiting",0))>0 else ""]
		"gatherer":
			return "%d Camp slots" % int(cap.get("camp_slots",0)) if int(cap.get("camp_slots",0))>0 else ""
		"trader":
			if int(cap.get("slots",0))==0:
				return ""
			return "%d route slots%s" % [int(cap.get("slots",0))," · %d waiting" % int(cap["waiting"]) if int(cap.get("waiting",0))>0 else ""]
	return ""

## "55% working · 25% waiting for no input" from the last day's activity (M1-09).
static func _activity_text(role: String, info: Dictionary, people: int) -> String:
	if people==0 or info.is_empty() or str(info.get("top_reason",""))=="" and float(info.get("working",0.0))+float(info.get("walking",0.0))<=0.0:
		return ""
	var text:="%d%% working · %d%% walking · %d%% waiting" % [int(round(float(info.get("working",0.0))*100.0)),int(round(float(info.get("walking",0.0))*100.0)),int(round(float(info.get("waiting",0.0))*100.0))]
	if str(info.get("top_reason",""))!="":
		text+=" (%s)" % str(info["top_reason"])
	return text

func _apply_safe_area() -> void:
	if panel.get_parent() is Container:
		return
	var m:=SafeArea.margins(get_viewport())
	panel.offset_left=m.x
	panel.offset_right=-m.z
	panel.offset_top=382+m.y
	panel.offset_bottom=-m.w

static func _cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray=[]
	for kind in cost:
		parts.append("%d %s" % [int(cost[kind]),kind])
	return " + ".join(parts)

static func _affordable(ledger,cost: Dictionary) -> bool:
	for kind in cost:
		if ledger.available(kind)<int(cost[kind]):
			return false
	return true

func show_auto_jobs(enabled: bool) -> void:
	auto_jobs_button.text="Auto jobs · ON" if enabled else "Auto jobs · OFF"
