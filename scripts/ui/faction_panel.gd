extends CanvasLayer
const Art = preload("res://scripts/ui/art.gd")
const WhyChain=preload("res://scripts/ui/why_chain.gd")
const SafeArea=preload("res://scripts/ui/safe_area.gd")
signal command(action: String, id: int, value: String, quantity: int)
signal focus(point: Vector3)
## Hire needs a bed / food: the world opens Build > Homes, or looks at where food grows.
signal open_homes
signal open_food
var _blocker: Dictionary={}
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
var hire_button: Button
var hire_hint: Label
## M1-12: one row per job. Legacy roles (wood, scrap, food, operator, builder) still exist in old saves and
## fixtures; the panel folds them into these jobs. Guards are no people: they live on the Gear sheet.
const Roles = preload("res://scripts/core/roles.gd")
const JOB_ROWS := ["unassigned","gatherer","hauler","maker","trader"]
const JOB_NAMES := {"unassigned":"Unassigned","gatherer":"Gatherer","hauler":"Hauler","trader":"Trader","maker":"Maker"}
const JOB_HELP := {"unassigned":"Help where needed","gatherer":"Wood, scrap, food","hauler":"Carry goods around","maker":"Run machines, build","trader":"Trade with villages"}
const Kit = preload("res://scripts/ui/kit.gd")
## What the Hire button does while something is missing.
const HIRE_FIX := {"build":"Build a House","look":"Show the house","food":"Find food","wait":"Hire"}
## A row names a wait only once it costs real time (share of the last day).
const WAIT_SHARE := 0.2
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
const JOB_ICONS := {"unassigned":"res://assets/ui/icons/color/unassigned.svg","gatherer":"res://assets/ui/icons/color/gatherer.svg","hauler":"res://assets/ui/icons/color/hauler.svg","maker":"res://assets/ui/icons/color/maker.svg","trader":"res://assets/ui/icons/color/trader.svg"}

## The job group a sim role belongs to.
static func group_of(role: String) -> String:
	role=Roles.canonical(role)
	if role in ["wood","scrap","food","gatherer"]:
		return "gatherer"
	return role

static func job_name(role: String) -> String:
	return str(JOB_NAMES.get(group_of(role),role.capitalize()))
var target_summary: Label
var _jobs_anchor := 0

func _ready() -> void:
	layer = 2
	panel = PanelContainer.new()
	Kit.bare(panel)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	# People (owner, 2026-12-22: simpler menus): how many you are, Balance, Hire, and a line per job with − and +.
	# Everything else (who is who, pins, stock targets) waits behind More.
	content=Kit.column(scroll,8)
	var header:=Kit.row(content)
	Kit.picture(header,Kit.texture("users"),36)
	summary=Kit.title(header,"",22)
	unassigned_line=summary
	Kit.space(header)
	hire_button=Kit.button(header,"Hire",_hire,false,Kit.texture("plus"),190)
	hire_hint=Kit.label(content,"",15,Kit.WARN,true)
	injured_line=Kit.label(content,"",15,Kit.HEART,true)
	feedback=Kit.label(content,"",15,Kit.QUIET,true)
	# One tap does the whole page; the rows below are for those who want to.
	var actions:=Kit.row(content)
	balance_button=Kit.button(actions,"Balance for me",func():command.emit("balance",-1,"",1),true)
	auto_jobs_button=Kit.button(actions,"Auto jobs: off",func():command.emit("auto_jobs",-1,"",1))
	for role in JOB_ROWS:
		_build_job_row(content,role)
	chores_card=Kit.card(content,8)
	chores_card.name="Chores"
	tier_card=Kit.card(content,6)
	tier_card.name="Tier"
	masters_card=Kit.card(content,8)
	masters_card.name="Masters"
	more_toggle=Kit.button(content,"More ▾",func():
		more_box.visible=not more_box.visible
		more_toggle.text="Less ▴" if more_box.visible else "More ▾")
	more_box=Kit.column(content,8)
	more_box.visible=false
	# What is carried first. The highest row always wins, near or far.
	order_toggle=Kit.button(more_box,"Carried first ▾",func():
		order_rows.visible=not order_rows.visible
		order_toggle.text="Carried first ▴" if order_rows.visible else "Carried first ▾")
	order_rows=Kit.column(more_box,6)
	order_rows.visible=false
	people_toggle=Kit.button(more_box,"Everyone ▾",func():
		people_rows.visible=not people_rows.visible
		people_toggle.text="Everyone ▴" if people_rows.visible else "Everyone ▾")
	people_rows=Kit.column(more_box,6)
	people_rows.visible=false
	housing_line=Kit.label(more_box,"",15,Kit.TEXT,true)
	Kit.label(more_box,"Stop gathering at",16,Kit.QUIET)
	for kind in ["wood","scrap","food"]:
		var row:=Kit.row(more_box)
		Kit.picture(row,Kit.good_texture(kind),26)
		Kit.label(row,kind.capitalize(),16)
		Kit.space(row)
		var target:=SpinBox.new()
		target.custom_minimum_size=Vector2(132,48)
		target.get_line_edit().add_theme_font_size_override("font_size",18)
		target.min_value=0
		target.max_value=80
		target.step=1
		target.value_changed.connect(func(value: float):
			if not _syncing:
				command.emit("target",-1,kind,int(value)))
		row.add_child(target)
		target_labels[kind]=target
	target_summary=Kit.label(more_box,"",15,Kit.QUIET,true)
	panel.visible = false
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()

## Hire, or go to the one thing that stops it (Growth.hire_blocker): the button never just says no.
func _hire() -> void:
	match str(_blocker.get("act","")):
		"":
			command.emit("recruit",-1,"",1)
		"build":
			open_homes.emit()
		"look":
			focus.emit(_blocker["point"])
		"food":
			open_food.emit()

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

var order_toggle: Button
var order_rows: VBoxContainer
var _order_shown: Array=[]
const LOAD_NAMES:={"homes":["house","Homes that miss something"],"machines":["cog","Machines that stand still"],"sites":["hammer","Building sites"],"rest":["package","Filling up"]}

func _show_order(order: Array) -> void:
	if order==_order_shown:
		return
	_order_shown=order.duplicate()
	Kit.clear(order_rows)
	for i in order.size():
		var what:=str(order[i])
		var row:=Kit.row(order_rows,10)
		Kit.title(row,str(i+1),20)
		Kit.picture(row,Kit.texture(LOAD_NAMES[what][0]),32)
		Kit.label(row,LOAD_NAMES[what][1],17)
		Kit.space(row)
		var up:=Kit.button(row,"↑",func():command.emit("load_first",-1,what,1),false,null,64)
		up.name="Up_"+what
		up.disabled=i==0

const SkillsPanel = preload("res://scripts/ui/skills_panel.gd")
const Chores = preload("res://scripts/sim/sim_chores.gd")
signal learn(id: String,coins: bool)
signal list_skill(id: String,on: bool)
var _level_open:=""
var _level_key:=""
func _show_levels(levels: Dictionary) -> void:
	var key:=str(levels.keys().map(func(job): return [levels[job]["level"],levels[job]["block"],levels[job]["have"],levels[job]["cost"]]))+_level_open
	if key==_level_key:
		return
	_level_key=key
	for job in levels:
		var p: Dictionary=levels[job]
		var row: Dictionary=job_rows[job]
		var ready: bool=not p["done"] and p["block"]==""
		row["level"].text="Level %d" % (int(p["level"])+1)
		# Green when the next one can be paid for now; gold stays for the one main button of the sheet.
		if ready:
			Kit.painted(row["level"],Kit.PICKED,Kit.PICKED_EDGE,Kit.GOOD)
		else:
			Kit.painted(row["level"],Kit.CARD,Kit.LIP,Kit.QUIET)
		row["level"].tooltip_text=str(p["text"])
		Kit.clear(row["next"])
		row["next"].visible=_level_open==job
		if _level_open!=job:
			continue
		Kit.label(row["next"],str(p["text"]),16,Kit.QUIET)
		var gains:=Kit.flow(row["next"],18)
		for g in p["gains"]:
			var one:=Kit.row(gains,6)
			Kit.picture(one,SkillsPanel.art(g["icon"]),22)
			Kit.label(one,_written(g,g["now"]),17,Kit.QUIET)
			if not p["done"]:
				Kit.label(one,"→ "+_written(g,g["next"]),18,Kit.GOOD)
		var there:=int(p["level"])>=int(p["new_at"])
		Kit.label(row["next"],str(p["new"]) if there else "Level %d: %s" % [int(p["new_at"])+1,p["new"]],16,Kit.GOOD if there else Kit.TEXT,true)
		for pair in p["pairs"]:
			Kit.label(row["next"],"With %s: %s" % [pair["with"],str(pair["text"]).left(1).to_lower()+str(pair["text"]).substr(1)],16,Kit.GOOD if pair["on"] else Kit.TEXT,true)
		if p["done"]:
			continue
		var pay:=Kit.row(row["next"],10)
		var price:=Kit.flow(pay,10)
		price.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		for good in p["cost"]:
			var have:=int(p["have"].get(good,0))
			var need:=int(p["cost"][good])
			Kit.amount(price,Kit.good_texture(good),str(need) if have>=need else "%d/%d" % [have,need],Kit.TEXT if have>=need else Kit.WARN,17,26).tooltip_text=Kit.words(good)
		var go:=Kit.button(pay,"Level %d" % (int(p["level"])+2),func(): learn.emit(str(p["id"]),false),ready and int(p["coins"])==0,null,104)
		go.name="Raise_"+str(job)
		go.disabled=not ready or int(p["coins"])>0
		if int(p["coins"])>0 and not p["short"]:
			Kit.coin_button(pay,int(p["coins"]),ready,func(): learn.emit(str(p["id"]),true))
		if int(p["listed"])>0 or (p["can_list"] and not ready):
			var on:=int(p["listed"])>0
			var later:=Kit.button(pay,"On the list" if on else "Buy for me",func(): list_skill.emit(str(p["id"]),not on),false,null,120)
			if on:
				Kit.painted(later,Kit.PICKED,Kit.PICKED_EDGE,Kit.GOOD)

## What one person carries, in units; everything else as in the Skills tree.
func _written(g: Dictionary,value: float) -> String:
	return str(8+int(value)) if g["form"]=="plus" else SkillsPanel.written(g["form"],value)

## BETTER PEOPLE (owner, 2026-12-24: "what does each tier do for me?"): what the town needs for the next tier and what
## it gets for it, in pictures. Under it the Masters: one Engineer for each kind of machine.
var tier_card: VBoxContainer
var masters_card: VBoxContainer
signal master(kind: String,action: String)
var _tier_key:=""
var _masters_key:=""
func _show_tier(t: Dictionary) -> void:
	tier_card.get_parent().visible=str(t.get("next",""))!=""
	var key:=str(t)
	if key==_tier_key:
		return
	_tier_key=key
	Kit.clear(tier_card)
	if str(t.get("next",""))=="":
		return
	var head:=Kit.row(tier_card,10)
	Kit.picture(head,Art.of("res://assets/ui/icons/tiers/%s.svg" % t["next"]),40)
	Kit.title(head,"Next: %s" % t["name"],20)
	for need in t["needs"]:
		var line:=Kit.row(tier_card,8)
		Kit.picture(line,Kit.good_texture(str(need["good"])) if need.has("good") else Kit.texture(str(need["icon"])),26)
		Kit.label(line,str(need["text"]),16,Kit.GOOD if need["done"] else Kit.TEXT,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if need["done"]:
			Kit.picture(line,Kit.texture("check"),22,Kit.GOOD)
	Kit.label(tier_card,"You get",15,Kit.QUIET)
	for gift in t["gives"]:
		var line:=Kit.row(tier_card,8)
		Kit.picture(line,Kit.texture(str(gift["icon"])),26)
		Kit.label(line,str(gift["text"]),16,Kit.TEXT,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL

# --- the player's own tools (owner, 2026-12-28) -------------------------------------------------
var chores_card: VBoxContainer
var raw_row: HBoxContainer
var _chores_key:=""
var _raw_key:=""
const CHORES:={"repair":["wrench","Repair worn gear"],"arm":["sword","Best guns to the Guards"],"grow":["people","The town grows","Hires, makes homes better and builds new ones beside them"],"upgrade":["hammer","Upgrade machines"],"walls":["brick-wall","New land gets its walls","Stands in line until the goods are there"],"engineers":["cog","Free Engineers find a place"],"trips":["backpack","Guards go on trips","Only safe ones. Who is away does not defend"],"parts":["fan","Machine parts find a place","Two equal ones join to a better one"],"fuel":["flame","Fuel heats Smelters and Kilns","Half as fast again, with fuel to spare"],"settle":["house","Settlers live on far land","They bring 4 loads at once"],"raise":["map","Engineers raise your land","Only with goods to spare"],"ahead":["flag","Pioneers go ahead","New land 30% cheaper, its nest weaker"]}
const MARK_NAMES:={"high":"First","normal":"Normal","low":"Last"}
const MARKS_ROUND:=["high","normal","low"]

## What a job is there for, or what waits for it right now.
func _held_up(role: String,auto: Dictionary) -> String:
	match role:
		"gatherer":
			var waits: Dictionary=auto.get("raw",{})
			if not waits.is_empty():
				return ", ".join(waits.keys().map(func(good): return "%d wait for %s" % [int(waits[good]),good]))
		"hauler":
			if int(auto.get("carry",0))>0:
				return "%d wait for goods in town" % int(auto["carry"])
		"maker":
			if int(auto.get("hands",0))>0:
				return "%d free places" % int(auto["hands"])
	return str(JOB_HELP[role])

func _show_raw(marks: Dictionary) -> void:
	var key:=str(marks)
	if raw_row==null or (key==_raw_key and raw_row.get_child_count()>0):
		return
	_raw_key=key
	Kit.clear(raw_row)
	for good in ["wood","scrap","food"]:
		var mark:=str(marks.get(good,"normal"))
		# One tap: Normal, First, Last, Normal.
		var to: int={"normal":0,"high":2,"low":1}[mark]
		var b:=Kit.button(raw_row,MARK_NAMES[mark],func(): command.emit("gather",to,good,1),false,Kit.good_texture(good))
		b.name="Raw_"+good
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.tooltip_text="Gatherers: %s %s" % [good,MARK_NAMES[mark].to_lower()]
		if mark!="normal":
			Kit.painted(b,Kit.PICKED,Kit.PICKED_EDGE,Kit.GOOD if mark=="high" else Kit.QUIET)

func _show_chores(now: Dictionary) -> void:
	chores_card.get_parent().visible=not now.is_empty()
	var key:=str(now)
	if key==_chores_key or now.is_empty():
		return
	_chores_key=key
	Kit.clear(chores_card)
	Kit.title(chores_card,"By itself",20)
	for what in CHORES:
		var on: bool=now["on"].has(what)
		var line:=Kit.row(chores_card,10)
		Kit.picture(line,Kit.texture(CHORES[what][0]),32)
		var words:=Kit.column(line,0)
		words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		Kit.label(words,CHORES[what][1],17,Kit.TEXT,true)
		if CHORES[what].size()>2:
			Kit.label(words,CHORES[what][2],15,Kit.QUIET,true)
		var b:=Kit.button(line,"On" if on else "Off",func(): command.emit("chore",0 if on else 1,what,1),false,null,96)
		b.name="Chore_"+what
		if on:
			Kit.painted(b,Kit.PICKED,Kit.PICKED_EDGE,Kit.GOOD)
		if what=="grow" and on:
			if str(now["grow"])!="":
				Kit.label(words,str(now["grow"]),15,Kit.GOOD,true).name="GrowSays"
			_chore_steps("bed","Up to so many people","most",Chores.MOSTS,int(now["most"]),"Most")
	_chore_steps("package","Always leave of each good","leave",Chores.LEAVES,int(now["leave"]),"Leave")

## A number the player sets for all of it: [-] 20 [+].
func _chore_steps(icon: String,text: String,what: String,steps: Array,value: int,id: String) -> void:
	var row:=Kit.row(chores_card,10)
	Kit.picture(row,Kit.texture(icon),32)
	Kit.label(row,text,17,Kit.TEXT,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var at:=steps.find(value)
	var less:=Kit.button(row,"−",func(): command.emit("chore_"+what,-1,"",int(steps[at-1])),false,null,56)
	less.name=id+"Less"
	less.disabled=at<=0
	var n:=Kit.title(row,str(value),20)
	n.custom_minimum_size.x=40
	n.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var more:=Kit.button(row,"+",func(): command.emit("chore_"+what,-1,"",int(steps[at+1])),false,null,56)
	more.name=id+"More"
	more.disabled=at>=steps.size()-1

func _show_masters(rows: Array) -> void:
	masters_card.get_parent().visible=not rows.is_empty()
	var key:=str(rows)
	if key==_masters_key:
		return
	_masters_key=key
	Kit.clear(masters_card)
	if rows.is_empty():
		return
	var head:=Kit.row(masters_card,10)
	Kit.picture(head,Kit.texture("star"),36)
	Kit.title(head,"Masters",20)
	Kit.label(masters_card,"The first Engineer is the Master. More keep improving it, with no end",15,Kit.QUIET,true)
	Kit.amount(masters_card,Kit.texture("users"),"%d free" % int(rows[0]["free"]),Kit.GOOD if int(rows[0]["free"])>0 else Kit.QUIET,17,24)
	for r in rows:
		var kind:=str(r["kind"])
		var line:=Kit.row(masters_card,10)
		var thumb:="res://assets/ui/thumbs/%s.png" % kind
		Kit.picture(line,Art.of(thumb) if ResourceLoader.exists(thumb) else Kit.texture("cog"),44)
		var words:=Kit.column(line,0)
		words.alignment=BoxContainer.ALIGNMENT_CENTER
		var top:=Kit.row(words,8)
		Kit.title(top,kind.capitalize(),18)
		if int(r["faster"])>0:
			Kit.label(top,"+%d%%" % int(r["faster"]),17,Kit.GOOD)
		if r.get("gone",false):
			Kit.label(words,"None stands in town",15,Kit.WARN,true)
		if r["name"]!="":
			Kit.label(words,"Master: "+str(r["name"]),15,Kit.QUIET,true)
		if str(r["text"])!="":
			Kit.label(words,str(r["text"]),15,Kit.GOOD if r["name"]!="" else Kit.QUIET,true)
		var minus:=Kit.button(line,"−",func(): master.emit(kind,"free"),false,null,56)
		minus.name="Free_"+kind
		minus.disabled=int(r["team"])==0
		var count:=Kit.title(line,str(int(r["team"])),20)
		count.custom_minimum_size.x=30
		count.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		var plus:=Kit.button(line,"+",func(): master.emit(kind,"choose"),false,null,56)
		plus.name="Choose_"+kind
		plus.disabled=int(r["free"])==0 or r.get("gone",false)
		plus.tooltip_text="" if int(r["free"])>0 else "No free Engineer"
		if float(r["done"])<0.0:
			continue
		# What the further Engineers are at: how far the next improvement is, or the goods it waits for.
		var work:=Kit.row(masters_card,10)
		Kit.label(work,"Improved %d" % int(r["improved"]),15,Kit.QUIET)
		if r.get("gone",false):
			continue
		if r["waits"]:
			Kit.label(work,"next needs",15,Kit.QUIET)
			for good in r["cost"]:
				Kit.good_amount(work,good,str(int(r["cost"][good])),Kit.TEXT,16,22)
		else:
			var bar:=ProgressBar.new()
			bar.show_percentage=false
			bar.max_value=1.0
			bar.value=float(r["done"])
			bar.custom_minimum_size=Vector2(60,14)
			bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			Kit.bar_look(bar,Kit.GOOD)
			work.add_child(bar)

## One job row: picture, name, the one thing that holds it back (if any), and − count +.
func _build_job_row(column: VBoxContainer, role: String) -> void:
	var plate:=Kit.card(column,8)
	var holder:=Kit.row(plate,8)
	Kit.picture(holder,Art.of(str(JOB_ICONS[role])),44)
	var middle:=Kit.column(holder,0)
	middle.alignment=BoxContainer.ALIGNMENT_CENTER
	var top:=Kit.row(middle)
	var name_label:=Kit.title(top,str(JOB_NAMES[role]),19)
	var pinned_label:=Kit.label(top,"",15,Kit.QUIET)
	# With automatic jobs on: whose number this is. A tap changes it, + and - make it yours too.
	var own:=_button(top,"Auto",func(): command.emit("role_delta" if job_rows[role]["own"].text=="Auto" else "let_go",0,role,1))
	own.name="Own_"+role
	own.custom_minimum_size=Vector2(62,48)
	own.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	own.hide()
	# What the job does, in a few words, while nothing holds it back.
	var help:=Kit.label(middle,str(JOB_HELP[role]),15,Kit.QUIET)
	help.name="Help"
	holder.tooltip_text=str(JOB_HELP[role])
	var why:=Kit.row(middle,6)
	var status_art:=Kit.picture(why,Kit.texture("package"),20)
	var status:=Kit.label(why,"",15,Kit.WARN)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	# Two short lines rather than half a word: the letters may be large.
	help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_constant_override("line_spacing",-3)
	status.clip_text=true
	for line in [help,status]:
		line.custom_minimum_size.x=60
	status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	# The level of a job counts for everybody who does it. A tap opens the price of the next one.
	var level:=_button(holder,"",func():
		_level_open="" if _level_open==role else role
		_level_key="")
	level.name="Level_"+role
	level.custom_minimum_size=Vector2(80,52)
	level.clip_text=false
	level.size_flags_horizontal=Control.SIZE_SHRINK_END
	var next:=Kit.column(plate,6)
	next.hide()
	if role=="gatherer":
		raw_row=Kit.row(plate,8)
		raw_row.name="RawFirst"
	var minus:=_button(holder,"−",func():command.emit("role_delta",-1,role,1))
	var count_label:=Kit.title(holder,"0",24)
	count_label.custom_minimum_size.x=32
	count_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var plus:=_button(holder,"+",func():command.emit("role_delta",1,role,1))
	for b in [minus,plus]:
		Kit.head(b,24)
		b.custom_minimum_size=Vector2(60,52)
		b.size_flags_horizontal=Control.SIZE_SHRINK_END
	role_counts[role]=count_label
	job_rows[role]={"root":holder,"name":name_label,"pinned":pinned_label,"minus":minus,"plus":plus,"help":help,"status":status,"status_art":status_art,"level":level,"next":next,"own":own}
	if role=="unassigned":
		# Unassigned is whoever is left: no buttons, but keep the space so the counts line up.
		level.modulate=Color(1,1,1,0)
		level.disabled=true
		minus.modulate=Color(1,1,1,0)
		plus.modulate=Color(1,1,1,0)
		minus.disabled=true
		plus.disabled=true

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

## Why most of those who stand and wait right now do, by job. Yesterday they may have had another job.
func _reasons_now(workers: Array) -> Dictionary:
	var seen:={}
	for w in workers:
		if WhyChain.waiting(w.sim) and w.sim.board!=null and w.sim.board.sim()!=null:
			var of: Dictionary=seen.get_or_add(group_of(w.requested_role),{})
			var reason: String=w.sim.board.sim()._wait_reason(w.sim)
			of[reason]=int(of.get(reason,0))+1
	var out:={}
	for job in seen:
		var most:=0
		for reason in seen[job]:
			if int(seen[job][reason])>most:
				most=int(seen[job][reason])
				out[job]=reason
	return out

func refresh(economy, workers: Array, can_manage: bool, _town=null, _unused: bool=false, board=null, facts: Dictionary={}, housing_text: String="", jobs: Dictionary={}) -> void:
	panel.visible = can_manage
	if not can_manage:
		return
	_workers_seen=workers
	if board!=null:
		_show_order(board.load_order)
	if _last_count != workers.size():
		_build_workers(workers)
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
	_blocker=jobs.get("hire_blocker",{})
	hire_button.text="Hire · 4 food" if _blocker.is_empty() else str(HIRE_FIX.get(_blocker["act"],"Hire"))
	if _blocker.is_empty():
		Kit.set_icon(hire_button,Kit.texture("plus"),22)
	else:
		hire_button.icon=null
	hire_button.disabled=str(_blocker.get("act",""))=="wait"
	# The button already says "Build a House"; the line only says why.
	hire_hint.text=str(_blocker.get("text","")).get_slice(": ",1) if str(_blocker.get("act",""))=="build" else str(_blocker.get("text",""))
	hire_hint.text=hire_hint.text.left(1).to_upper()+hire_hint.text.substr(1)
	hire_hint.visible=not _blocker.is_empty()
	_show_levels(jobs.get("levels",{}))
	_show_tier(jobs.get("tier",{}))
	_show_masters(jobs.get("masters",[]))
	_show_chores(jobs.get("chores",{}))
	var auto: Dictionary=jobs.get("auto",{})
	_show_raw(auto.get("marks",{}))
	var reasons:=_reasons_now(workers)
	for role in job_rows:
		var row: Dictionary=job_rows[role]
		var n:=int(counts.get(role,tally.get(role,0)))
		role_counts[role].text=str(n)
		var pinned:=int(pins.get(role,0))
		row["pinned"].text=("%d pinned" % pinned) if pinned>0 else ""
		var info: Dictionary=activity.get(role,{})
		var waiting:=float(info.get("waiting",0.0))
		var cap: Dictionary=capacity.get(role,{})
		var status:=""
		var reason: String=str(reasons.get(role,info.get("top_reason",""))) if n>0 and waiting>=WAIT_SHARE else ""
		if reason!="":
			status=_first_up(WhyChain.reason_words(reason))
		elif int(cap.get("waiting",0))>0 and role in ["maker","trader"]:
			status="%d with nothing to do" % int(cap["waiting"])
		row["status"].text=status
		row["status"].get_parent().visible=status!=""
		row["status"].visible=status!=""
		row["help"].visible=status==""
		row["help"].text=_held_up(role,auto)
		var set_by_you: bool=auto.get("fixed",{}).has(role)
		row["own"].visible=bool(auto.get("on",false)) and role in ["gatherer","hauler","maker"]
		row["own"].text="Yours" if set_by_you else "Auto"
		row["own"].tooltip_text="You set this number. Tap: the town picks it again." if set_by_you else "The town picks this number. Tap: keep it as it is."
		Kit.painted(row["own"],Kit.PICKED if set_by_you else Kit.CARD,Kit.PICKED_EDGE if set_by_you else Kit.LIP,Kit.GOOD if set_by_you else Kit.QUIET)
		var art:=WhyChain.reason_art(reason)
		Kit.repaint(row["status_art"],art)
		row["status_art"].visible=art!=null
		# Enough of it is no trouble.
		row["status"].add_theme_color_override("font_color",Kit.QUIET if art!=null and reason!="storage full" else Kit.WARN)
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
			people_labels[w.recruit_id].text="%s · %s%s · %s" % [w.sim.person_name if w.sim.person_name!="" else "R%d" % (w.recruit_id+1),job_name(w.requested_role),(" · "+trait_text) if trait_text!="" else "",WhyChain.doing(w.sim)]
	summary.text = "%d people" % economy.living_count()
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
	target_summary.text="These fill your storage: no room for your bag" if headroom<economy.ledger.cargo_capacity else ""
	target_summary.visible=target_summary.text!=""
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
	auto_jobs_button.text="Auto jobs: on" if enabled else "Auto jobs: off"
	if not auto_jobs_button.has_meta("on") or auto_jobs_button.get_meta("on")!=enabled:
		auto_jobs_button.set_meta("on",enabled)
		Kit.painted(auto_jobs_button,Kit.FINE_FILL if enabled else Kit.CARD,Color("#258053") if enabled else Kit.LIP,Kit.INK if enabled else Kit.TEXT)

static func _first_up(words: String) -> String:
	return words.left(1).to_upper()+words.substr(1)
