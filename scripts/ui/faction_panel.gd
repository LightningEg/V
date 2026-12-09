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
var priority_rows: VBoxContainer
var priority_labels: Dictionary={}
var _priority_shown: Array=[]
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
	_line(column,"PEOPLE & JOBS",18)
	summary = _line(column,"",15)
	post_summary=_line(column,"",14)
	unassigned_line=_line(column,"",15)
	injured_line=_line(column,"",14)
	injured_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_line(column,"JOBS · + takes someone from Unassigned/Auto first, − sends them to Auto",14).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var quick:=HBoxContainer.new()
	column.add_child(quick)
	balance_button=_button(quick,"Balance for me",func():command.emit("auto_split",-1,"",1))
	all_auto_button=_button(quick,"Unassigned → Auto",func():command.emit("all_auto",-1,"",1))
	_jobs_anchor=column.get_child_count()
	_line(column,"PEOPLE · tap a person to look at them",16)
	people_rows=VBoxContainer.new()
	column.add_child(people_rows)
	individual_toggle=_button(column,"Individual assignments ▾",func():
		worker_rows.visible=not worker_rows.visible
		individual_toggle.text="Individual assignments ▴" if worker_rows.visible else "Individual assignments ▾")
	worker_rows = VBoxContainer.new()
	worker_rows.visible=false
	column.add_child(worker_rows)
	for role in JOB_GROUPS:
		var count_row:=HBoxContainer.new()
		column.add_child(count_row)
		var count_label:=_line(count_row,str(JOB_NAMES[role]),15)
		count_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		count_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		role_counts[role]=count_label
		var minus:=_button(count_row,"−",func():command.emit("role_delta",-1,role,1))
		minus.custom_minimum_size=Vector2(56,48)
		minus.size_flags_horizontal=Control.SIZE_SHRINK_END
		var plus:=_button(count_row,"+",func():command.emit("role_delta",1,role,1))
		plus.custom_minimum_size=Vector2(56,48)
		plus.size_flags_horizontal=Control.SIZE_SHRINK_END
	# Show the four job rows right under the quick buttons (above the people list).
	var rows_made: Array=[]
	for role in JOB_GROUPS:
		rows_made.append(role_counts[role].get_parent())
	for i in range(rows_made.size()):
		column.move_child(rows_made[i],_jobs_anchor+i)
	housing_line = _line(column,"",14)
	housing_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line(column,"Job priority · first is most important",16)
	priority_rows=VBoxContainer.new()
	column.add_child(priority_rows)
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

func _refresh_priorities(order: Array) -> void:
	if order==_priority_shown:
		return
	_priority_shown=order.duplicate()
	for child in priority_rows.get_children():
		priority_rows.remove_child(child)
		child.queue_free()
	for i in range(order.size()):
		var row:=HBoxContainer.new()
		priority_rows.add_child(row)
		var label:=_line(row,"%d. %s" % [i+1,str(order[i]).capitalize()],15)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var up:=_button(row,"▲",func():command.emit("job_move",i,"up",1))
		up.disabled=i==0
		up.size_flags_horizontal=Control.SIZE_SHRINK_END
		up.custom_minimum_size=Vector2(56,48)
		var down:=_button(row,"▼",func():command.emit("job_move",i,"down",1))
		down.disabled=i==order.size()-1
		down.size_flags_horizontal=Control.SIZE_SHRINK_END
		down.custom_minimum_size=Vector2(56,48)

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
		_refresh_priorities(board.priority_order)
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
	for role in role_counts:
		role_counts[role].text="%s ×%d · %s" % [str(JOB_NAMES[role]),int(tally.get(role,0)),str(JOB_HELP[role])]
	all_auto_button.disabled=int(tally.get("unassigned",0))==0
	var idle_count:=int(tally.get("unassigned",0))
	unassigned_line.text="Unassigned: %d" % idle_count
	var hurt: PackedStringArray=[]
	for w in workers:
		if not economy.is_healthy(w.recruit_id):
			hurt.append("%s (%s)" % [w.sim.person_name if w.sim.person_name!="" else "R%d" % (w.recruit_id+1),str(economy.health[w.recruit_id])])
	injured_line.text="Injured: "+(", ".join(hurt) if not hurt.is_empty() else "none")
	for w in workers:
		if people_labels.has(w.recruit_id):
			var trait_text:=str(w.sim.survivor_trait).replace("_"," ")
			people_labels[w.recruit_id].text="%s · %s%s · %s" % [w.sim.person_name if w.sim.person_name!="" else "R%d" % (w.recruit_id+1),job_name(w.requested_role),(" · "+trait_text) if trait_text!="" else "",str(w.state).replace("_"," ")]
	summary.text = "Recruits %d" % economy.living_count()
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
