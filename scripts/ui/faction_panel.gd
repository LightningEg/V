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
var _post_list: Array=[]
var _workers_seen: Array=[]
var target_labels: Dictionary={}
var reward_button: Button
## M1-12: one row per job. Legacy roles (wood, scrap, food, operator, builder) still exist in old saves and
## fixtures; the panel folds them into these jobs. Guards appear only once a nest has been revealed.
const Roles = preload("res://scripts/core/roles.gd")
const JOB_ROWS := ["unassigned","gatherer","hauler","maker","trader"]
const JOB_NAMES := {"unassigned":"Unassigned","gatherer":"Gatherer","hauler":"Hauler","trader":"Trader","maker":"Maker","guard":"Guard"}
const JOB_HELP := {"unassigned":"gather whatever runs out soonest","gatherer":"bring in wood, scrap and food","hauler":"carry goods to stations, houses and sites","maker":"build sites and run stations","trader":"run trade routes","guard":"keep watch"}
const BAR_COLORS := {"working":Color("#7fa675"),"walking":Color("#829eab"),"waiting":Color("#c4ac69")}
var job_rows: Dictionary={}
var pin_buttons: Dictionary={}
var pin_targets: Array=[]
var people_toggle: Button
var balance_button: Button

## The job group a sim role belongs to.
static func group_of(role: String) -> String:
	role=Roles.canonical(role)
	if role in ["wood","scrap","food","gatherer"]:
		return "gatherer"
	return role

static func job_name(role: String) -> String:
	return str(JOB_NAMES.get(group_of(role),role.capitalize()))
var post_summary: Label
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
	var column := VBoxContainer.new()
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",3)
	scroll.add_child(column)
	_line(column,"PEOPLE & JOBS",18)
	summary = _line(column,"",15)
	post_summary=_line(column,"",14)
	unassigned_line=_line(column,"",15)
	injured_line=_line(column,"",14)
	injured_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	balance_button=_button(column,"Balance for me",func():command.emit("balance",-1,"",1))
	_line(column,"+ takes an Unassigned person first",13).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for role in JOB_ROWS+["guard"]:
		_build_job_row(column,role)
	people_toggle=_button(column,"People ▾ · tap one to look at them",func():
		people_rows.visible=not people_rows.visible
		people_toggle.text="People ▴ · tap one to look at them" if people_rows.visible else "People ▾ · tap one to look at them")
	people_rows=VBoxContainer.new()
	people_rows.visible=false
	column.add_child(people_rows)
	housing_line = _line(column,"",14)
	housing_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	facts_line=_line(column,"",13)
	facts_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_line(column,"Production targets · stop once enough",16)
	target_summary=_line(column,"",14)
	target_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for kind in ["wood","scrap","food"]:
		var row:=HBoxContainer.new()
		column.add_child(row)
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
	column.add_child(HSeparator.new())
	reward_button=_button(column,"Claim training reward · 8 wood",func():command.emit("practice_reward",-1,"",1))
	feedback = _line(column,"",14)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size.x = 300
	# The job rows carry these numbers now; the labels stay (hidden) for readers that still want the text.
	summary.visible=false
	post_summary.visible=false
	unassigned_line.visible=false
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

## One job row: name and count with - / +, capacity, the last day's activity bar and top reason, "N pinned".
func _build_job_row(column: VBoxContainer, role: String) -> void:
	var holder:=VBoxContainer.new()
	holder.add_theme_constant_override("separation",2)
	column.add_child(holder)
	var top:=HBoxContainer.new()
	holder.add_child(top)
	var name_label:=_line(top,str(JOB_NAMES[role]),16)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	name_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var pinned_label:=_line(top,"",13)
	var minus:=_button(top,"−",func():command.emit("role_delta",-1,role,1))
	var plus:=_button(top,"+",func():command.emit("role_delta",1,role,1))
	for b in [minus,plus]:
		b.custom_minimum_size=Vector2(56,48)
		b.size_flags_horizontal=Control.SIZE_SHRINK_END
	var capacity:=_line(holder,"",13)
	capacity.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var bar:=HBoxContainer.new()
	bar.custom_minimum_size=Vector2(0,8)
	bar.add_theme_constant_override("separation",0)
	holder.add_child(bar)
	var rects:={}
	for key in BAR_COLORS:
		var rect:=ColorRect.new()
		rect.color=BAR_COLORS[key]
		rect.custom_minimum_size=Vector2(1,8)
		rect.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		rect.size_flags_stretch_ratio=0.001
		bar.add_child(rect)
		rects[key]=rect
	var reason:=_line(holder,"",13)
	reason.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	role_counts[role]=name_label
	job_rows[role]={"root":holder,"pinned":pinned_label,"minus":minus,"plus":plus,"capacity":capacity,"bar":rects,"bar_box":bar,"reason":reason}
	if role=="unassigned":
		minus.visible=false
		plus.visible=false
	if role=="guard":
		holder.visible=false

func _build_workers(workers: Array,posts: Array) -> void:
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
	_post_list=posts.duplicate()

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

func refresh(economy, workers: Array, can_manage: bool, town=null, reward: bool=false, board=null, facts: Dictionary={}, housing_text: String="", jobs: Dictionary={}) -> void:
	panel.visible = can_manage
	if not can_manage:
		return
	var posts: Array=town.post_keys() if town!=null else ["HQ watch"]
	_workers_seen=workers
	if _last_count != workers.size() or _post_list!=posts:
		_build_workers(workers,posts)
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
	var guards_row: bool=bool(jobs.get("guards_visible",false)) or int(counts.get("guard",0))>0
	job_rows["guard"]["root"].visible=guards_row
	for role in job_rows:
		var row: Dictionary=job_rows[role]
		var n:=int(counts.get(role,tally.get(role,0)))
		role_counts[role].text="%s ×%d" % [str(JOB_NAMES[role]),n]
		var pinned:=int(pins.get(role,0))
		row["pinned"].text=("%d pinned" % pinned) if pinned>0 else ""
		row["capacity"].text=_capacity_text(role,capacity.get(role,{}))
		var info: Dictionary=activity.get(role,{})
		var shares:={"working":float(info.get("working",0.0)),"walking":float(info.get("walking",0.0)),"waiting":float(info.get("waiting",0.0))}
		for key in shares:
			row["bar"][key].size_flags_stretch_ratio=maxf(0.001,float(shares[key]))
		row["bar_box"].visible=float(shares["working"])+float(shares["walking"])+float(shares["waiting"])>0.0
		row["reason"].text=_activity_text(role,info,n)
		row["reason"].visible=row["reason"].text!=""
	balance_button.disabled=false
	unassigned_line.text="Unassigned: %d" % int(counts.get("unassigned",0))
	var hurt: PackedStringArray=[]
	for w in workers:
		if not economy.is_healthy(w.recruit_id):
			hurt.append("%s (%s)" % [w.sim.person_name if w.sim.person_name!="" else "R%d" % (w.recruit_id+1),str(economy.health[w.recruit_id])])
	injured_line.text="Injured: "+(", ".join(hurt) if not hurt.is_empty() else "none")
	injured_line.visible=not hurt.is_empty()
	for w in workers:
		if people_labels.has(w.recruit_id):
			var trait_text:=str(w.sim.survivor_trait).replace("_"," ")
			people_labels[w.recruit_id].text="%s · %s%s · %s" % [w.sim.person_name if w.sim.person_name!="" else "R%d" % (w.recruit_id+1),job_name(w.requested_role),(" · "+trait_text) if trait_text!="" else "",str(w.state).replace("_"," ")]
	summary.text = "Recruits %d" % economy.living_count()
	_syncing = true
	for worker in workers:
		var id: int = worker.recruit_id
		if pin_buttons.has(id):
			var workplace:=str(worker.sim.workplace)
			pin_buttons[id].text=("📌 "+workplace.replace("_"," ").get_slice(" ",0).capitalize()) if workplace!="" else "Pin"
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
	var ready:=0
	for worker in workers:
		if worker.ready_guard():
			ready+=1
	post_summary.text="Guard posts %d · Ready %d · Assigned %d" % [posts.size(),ready,economy.guard_posts.size()]
	housing_line.text = housing_text
	reward_button.visible=reward
	feedback.text = economy.last_result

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

## "55% working · 25% waiting for no input" from the last day's activity (M1-09).
static func _activity_text(role: String, info: Dictionary, people: int) -> String:
	if people==0 or info.is_empty() or str(info.get("top_reason",""))=="" and float(info.get("working",0.0))+float(info.get("walking",0.0))<=0.0:
		return ""
	var text:="%d%% working · %d%% walking · %d%% waiting" % [int(round(float(info.get("working",0.0))*100.0)),int(round(float(info.get("walking",0.0))*100.0)),int(round(float(info.get("waiting",0.0))*100.0))]
	if str(info.get("top_reason",""))!="":
		text+=" (%s)" % str(info["top_reason"])
	return text

func _apply_safe_area() -> void:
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
