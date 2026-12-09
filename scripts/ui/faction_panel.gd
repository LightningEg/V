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
var individual_toggle: Button
var summary: Label
var feedback: Label
var worker_rows: VBoxContainer
var housing_line: Label
var worker_selects := {}
var worker_labels := {}
var _syncing := false
var _last_count := -1
var _post_list: Array=[]
var target_labels: Dictionary={}
var reward_button: Button
## Phase 3: four jobs instead of eight roles. Legacy roles (wood, scrap, food, operator, builder)
## still exist in the sim and in old saves; the panel folds them into these groups.
const Roles = preload("res://scripts/core/roles.gd")
const ROLE_OPTIONS := ["unassigned","gatherer","hauler","maker"]
const JOB_GROUPS := ["gatherer","hauler","maker","unassigned"]
const JOB_NAMES := {"unassigned":"Unassigned","gatherer":"Gatherer","hauler":"Hauler","trader":"Trader","maker":"Maker","guard":"Guard"}
const JOB_HELP := {"gatherer":"collects wood, scrap and food, whatever is lowest","hauler":"carries goods to stations, houses and sites","maker":"builds sites and runs stations","unassigned":"gathers, carries or builds whatever is most needed"}
var balance_button: Button
var all_auto_button: Button
var more_toggle: Button
var more_box: VBoxContainer
var busy_bars: Dictionary={}
var content: VBoxContainer
const JOB_ICONS := {"gatherer":"res://assets/ui/icons/roles/gatherer.svg","hauler":"res://assets/ui/icons/roles/transporter.svg","maker":"res://assets/ui/icons/roles/builder.svg","unassigned":"res://assets/ui/icons/roles/generalist.svg"}

## The job group a sim role belongs to.
static func group_of(role: String) -> String:
	role=Roles.canonical(role)
	if role in ["wood","scrap","food","gatherer"]:
		return "gatherer"
	if role=="trader":
		return "hauler"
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
	column.add_theme_constant_override("separation",8)
	scroll.add_child(column)
	content=column
	# Simple People tab (owner, 2026-12-09): one header line, a picture row per job with − count +,
	# one Balance button. Everything else (each person, targets, guard posts, housing) sits behind More.
	var header:=HBoxContainer.new()
	column.add_child(header)
	var people_icon:=_icon(header,"res://assets/ui/icons/tabs/people.svg",28)
	people_icon.tooltip_text="People"
	summary=_line(header,"",17)
	summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	unassigned_line=summary
	injured_line=_line(column,"",15)
	injured_line.add_theme_color_override("font_color",Color("#efa58b"))
	injured_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for role in JOB_GROUPS:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		column.add_child(row)
		var icon:=_icon(row,str(JOB_ICONS[role]),36)
		icon.tooltip_text="%s · %s" % [JOB_NAMES[role],JOB_HELP[role]]
		var middle:=VBoxContainer.new()
		middle.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		middle.alignment=BoxContainer.ALIGNMENT_CENTER
		middle.add_theme_constant_override("separation",3)
		row.add_child(middle)
		var name_label:=_line(middle,str(JOB_NAMES[role]),16)
		name_label.tooltip_text=str(JOB_HELP[role])
		name_label.mouse_filter=Control.MOUSE_FILTER_PASS
		var busy:=ProgressBar.new()
		busy.show_percentage=false
		busy.max_value=1.0
		busy.custom_minimum_size=Vector2(60,6)
		busy.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var fill:=StyleBoxFlat.new()
		fill.bg_color=Color("#8baf83")
		fill.set_corner_radius_all(3)
		busy.add_theme_stylebox_override("fill",fill)
		var bg:=StyleBoxFlat.new()
		bg.bg_color=Color("#334239")
		bg.set_corner_radius_all(3)
		busy.add_theme_stylebox_override("background",bg)
		busy.tooltip_text="Share of time working"
		middle.add_child(busy)
		busy_bars[role]=busy
		var minus:=_button(row,"−",func():command.emit("role_delta",-1,role,1))
		minus.custom_minimum_size=Vector2(52,48)
		minus.size_flags_horizontal=Control.SIZE_SHRINK_END
		var count_label:=_line(row,"0",22)
		count_label.custom_minimum_size.x=34
		count_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		role_counts[role]=count_label
		var plus:=_button(row,"+",func():command.emit("role_delta",1,role,1))
		plus.custom_minimum_size=Vector2(52,48)
		plus.size_flags_horizontal=Control.SIZE_SHRINK_END
	balance_button=_button(column,"Balance for me",func():command.emit("auto_split",-1,"",1))
	balance_button.tooltip_text="Split everyone by what the town needs now"
	reward_button=_button(column,"Claim training reward · 8 wood",func():command.emit("practice_reward",-1,"",1))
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
	_line(more_box,"Tap a person to look at them",15)
	people_rows=VBoxContainer.new()
	more_box.add_child(people_rows)
	individual_toggle=_button(more_box,"Set each person ▾",func():
		worker_rows.visible=not worker_rows.visible
		individual_toggle.text="Set each person ▴" if worker_rows.visible else "Set each person ▾")
	worker_rows = VBoxContainer.new()
	worker_rows.visible=false
	more_box.add_child(worker_rows)
	all_auto_button=_button(more_box,"Unassigned → Auto",func():command.emit("all_auto",-1,"",1))
	post_summary=_line(more_box,"",15)
	housing_line = _line(more_box,"",15)
	housing_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	facts_line=_line(more_box,"",15)
	facts_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_line(more_box,"Stop gathering at",16)
	for kind in ["wood","scrap","food"]:
		var row:=HBoxContainer.new()
		more_box.add_child(row)
		var good_icon:=_icon(row,"res://assets/ui/icons/goods/%s.svg" % kind,28)
		good_icon.tooltip_text=kind.capitalize()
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

func _build_workers(workers: Array,posts: Array) -> void:
	for child in worker_rows.get_children():
		worker_rows.remove_child(child)
		child.queue_free()
	worker_selects.clear()
	worker_labels.clear()
	for child in people_rows.get_children():
		people_rows.remove_child(child)
		child.queue_free()
	people_labels.clear()
	for worker in workers:
		var pid: int = worker.recruit_id
		var look:=_button(people_rows,"",func():command.emit("look",pid,"",1))
		look.alignment=HORIZONTAL_ALIGNMENT_LEFT
		look.custom_minimum_size.y=48
		people_labels[pid]=look
	for worker in workers:
		var id: int = worker.recruit_id
		var row := HBoxContainer.new()
		worker_rows.add_child(row)
		var caption := _line(row,"%s" % (worker.sim.person_name if worker.sim.person_name!="" else "R%d" % (id+1)),14)
		caption.custom_minimum_size.x = 90
		caption.clip_text=true
		caption.tooltip_text = "%s · %s" % [worker.sim.person_name,str(worker.sim.survivor_trait).replace("_"," ") if worker.sim.survivor_trait != "" else "no trait"]
		var select := OptionButton.new()
		select.add_theme_font_size_override("font_size",17)
		select.custom_minimum_size=Vector2(180,46)
		select.fit_to_longest_item=false
		select.focus_mode = Control.FOCUS_NONE
		for role in ROLE_OPTIONS:
			select.add_item(str(JOB_NAMES[role]))
			select.set_item_metadata(select.item_count-1,role)
		for post in posts:
			select.add_item("Guard: "+post)
		select.item_selected.connect(func(index: int):
			if not _syncing:
				var role:=str(select.get_item_metadata(index)) if select.get_item_metadata(index)!=null else select.get_item_text(index)
				if role.begins_with("Guard: "):
					command.emit("guard",id,role.trim_prefix("Guard: "),1)
				else:
					command.emit("assign",id,role,1))
		row.add_child(select)
		worker_selects[id] = select
		var state := _line(row,"",13)
		state.clip_text=true
		state.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		worker_labels[id] = state
	_last_count = workers.size()
	_post_list=posts.duplicate()

func refresh(economy, workers: Array, can_manage: bool, town=null, reward: bool=false, board=null, facts: Dictionary={}, housing_text: String="") -> void:
	panel.visible = can_manage
	if not can_manage:
		return
	var posts: Array=town.post_keys() if town!=null else ["HQ watch"]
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
	var busy_time:={}
	var all_time:={}
	for w in workers:
		if w.sim==null:
			continue
		var g:=group_of(w.requested_role)
		for key in w.sim.time_in:
			all_time[g]=float(all_time.get(g,0.0))+float(w.sim.time_in[key])
		busy_time[g]=float(busy_time.get(g,0.0))+float(w.sim.time_in.get("working",0.0))
	for role in role_counts:
		role_counts[role].text=str(int(tally.get(role,0)))
		var share:=float(busy_time.get(role,0.0))/float(all_time[role]) if float(all_time.get(role,0.0))>0.0 else 0.0
		busy_bars[role].value=share
		busy_bars[role].tooltip_text="%d%% of their time working" % int(round(share*100.0))
	all_auto_button.disabled=int(tally.get("unassigned",0))==0
	var idle_count:=int(tally.get("unassigned",0))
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
	summary.text = "%d people · %d unassigned" % [economy.living_count(),idle_count]
	_syncing = true
	for worker in workers:
		var id: int = worker.recruit_id
		var select: OptionButton = worker_selects[id]
		var index:=ROLE_OPTIONS.find(group_of(worker.requested_role))
		if worker.requested_role=="guard":
			index=ROLE_OPTIONS.size()+posts.find(worker.guard_post)
		select.select(maxi(0,index))
		select.disabled=not economy.is_healthy(id)
		for i in range(posts.size()):
			var blocked:=false
			for other in economy.guard_posts:
				if other!=id and economy.guard_posts[other]==posts[i]:
					blocked=true
			select.set_item_disabled(i+ROLE_OPTIONS.size(),blocked)
		worker_labels[id].text = "%s %d/%d" % [worker.state,worker.cargo,worker.cap] if economy.is_healthy(id) else str(economy.health[id]).to_upper()+(" · treat in Risk" if economy.health[id]=="injured" else " · replace")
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
	feedback.visible = not economy.last_result.is_empty()
	fit_to_content()

## The panel is only as tall as what it shows, so the world stays visible below a short People tab.
func fit_to_content() -> void:
	var view_h: float = get_viewport().get_visible_rect().size.y
	var m:=SafeArea.margins(get_viewport())
	var wanted: float = panel.offset_top + content.get_combined_minimum_size().y + 24.0
	panel.offset_bottom = -maxf(m.w, view_h - wanted)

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
