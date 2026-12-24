extends Node3D
## Thin view of a SimWorker. All state lives in the sim; fields forward to it.
## Standalone use (tests) still works: a recruit creates its own SimWorker.
const Pictures = preload("res://scripts/ui/art.gd")
const Art=preload("res://scripts/view/field_art.gd")
const Roles = preload("res://scripts/core/roles.gd")
const SimWorker=preload("res://scripts/sim/sim_worker.gd")
const ActorModel=preload("res://scripts/view/actor_model.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const CrowdView = preload("res://scripts/view/crowd_view.gd")
const RISE := 1.0 # as in sim_combat.gd
var sim: SimWorker = SimWorker.new()
var settlement: Settlement:
	get: return sim.settlement
	set(value): sim.settlement = value
var route: Array[Vector3]:
	get: return sim.route
	set(value): sim.route = value
var production_target: int:
	get: return sim.production_target
	set(value): sim.production_target = value
var target_policy: Dictionary:
	get: return sim.target_policy
	set(value): sim.target_policy = value
var in_flight_by_kind: Dictionary:
	get: return sim.in_flight_by_kind
	set(value): sim.in_flight_by_kind = value
var in_flight_other: int:
	get: return sim.in_flight_other
	set(value): sim.in_flight_other = value
var work_factor: float:
	get: return sim.work_factor
	set(value): sim.work_factor = value
var recruit_id: int:
	get: return sim.recruit_id
	set(value): sim.recruit_id = value
var health_status: String:
	get: return sim.health_status
	set(value): sim.health_status = value
var requested_role: String:
	get: return sim.requested_role
	set(value): sim.requested_role = value
var role: String:
	get: return sim.role
	set(value): sim.role = value
var state: String:
	get: return sim.state
	set(value): sim.state = value
var cargo_kind: String:
	get: return sim.cargo_kind
	set(value): sim.cargo_kind = value
var cargo: int:
	get: return sim.cargo
	set(value): sim.cargo = value
var cap: int:
	get: return sim.cap
	set(value): sim.cap = value
var speed: float:
	get: return sim.speed
	set(value): sim.speed = value
var interval: float:
	get: return sim.interval
	set(value): sim.interval = value
var elapsed: float:
	get: return sim.elapsed
	set(value): sim.elapsed = value
var home: Vector3:
	get: return sim.home
	set(value): sim.home = value
var routes: Dictionary:
	get: return sim.routes
	set(value): sim.routes = value
var route_revision: int:
	get: return sim.route_revision
	set(value): sim.route_revision = value
var _figure: Node3D
## The name, made when somebody is picked or hurt for the first time.
var _label: Label3D:
	get:
		if _name_tag==null:
			_name_tag=_make_label()
		return _name_tag
var _name_tag: Label3D
## The capsule and the crate of the drawn figure without a model.
var _material: StandardMaterial3D
var _cargo_mesh: MeshInstance3D
## Readability (UI audit): a small role icon over the head instead of "R4 · W0" debug text, and the
## carried good itself on the back (the carried-goods props), so every number has a person carrying it.
var _role_icon := CrowdView.Sign.new()
var _shown_icon := ""
var _shown_cargo := "-"
const ROLE_ICONS := {
	"hauler": "roles/transporter",
	"trader": "roles/trader",
	"maker": "roles/builder",
	"gatherer": "roles/gatherer",
	"unassigned": "roles/generalist",
}
const WALL_GAP := 0.4
## Building anchor -> where its model really stands (filled by the world view).
static var seen_rects: Dictionary = {}
## All trees, heaps and bushes (the simulation's own list), so a gatherer can stand beside one.
static var nodes: Array = []
var _selected := false
var _shown := Vector3.ZERO

func bind(worker: SimWorker) -> void:
	sim = worker
	_stand_here()
	_refresh()

func configure(id: int, settings: Dictionary) -> void:
	sim.configure(id, settings)
	_stand_here()

func _ready() -> void:
	var model: Node3D=ActorModel.create(self,"survivor_a" if recruit_id%2==0 else "survivor_b",1.35,0.0)
	_figure=model
	if model==null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color("#95b8a0")
		_figure=Art.figure(self,_material,1.18,0.0)
		_cargo_mesh = MeshInstance3D.new()
		var crate := BoxMesh.new()
		crate.size = Vector3(0.42,0.32,0.4)
		_cargo_mesh.mesh = crate
		_cargo_mesh.position = Vector3(0,0.75,0.29)
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color("#d8ad68")
		_cargo_mesh.material_override = cm
		add_child(_cargo_mesh)
	_refresh()

func _make_label() -> Label3D:
	var label := Label3D.new()
	label.position.y = 1.9
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test=true
	label.font_size = 32
	label.outline_size=7
	label.pixel_size = 0.009
	label.visible = false
	add_child(label)
	return label

## The crowd takes the sign over the head into its common picture (crowd_view.gd).
func join(crowd: Node) -> void:
	_role_icon.crowd=crowd
	_role_icon.show_at(Vector3(_shown.x,position.y+1.62,_shown.z))
	_role_icon.changed()

func _exit_tree() -> void:
	_role_icon.drop()

func request_role(value: String) -> void:
	sim.request_role(value)
	_sync()

func step(delta: float, ledger: Ledger) -> void:
	sim.step(delta, ledger)
	_sync()

func casualty(status: String) -> void:
	sim.casualty(status)
	_sync()

func recover_health() -> void:
	sim.recover_health()
	_sync()

func description() -> String:
	return sim.description()

func needs_production(ledger: Ledger,kind: String="") -> bool:
	return sim.needs_production(ledger,kind)

## Copy authoritative sim position to the node and refresh visuals.
func _sync() -> void:
	if position!=sim.position:
		position = sim.position
	_refresh()

## Clips of a figure on its way.
const ON_THE_WAY:={"outbound":true,"returning":true,"going_home":true,"to_source":true,"to_dest":true,"to_station":true,"to_site":true}
const AT_WORK:={"sleeping":"sleep","operating":"operate","building":"build"}
var _yaw:=0.0
var _pace:=0.0
## Nothing about this figure changes before the next step of the simulation.
var _calm:=false
## It was off the screen and did not follow what it does: back in the picture it has to, in a pause too.
var _dozed:=false
var _waited:=0.0
## The model plays a clip chosen from sim state. Clip speed follows actual ground speed so feet don't slide.
## `way` is what it moved in this frame.
func _pose_figure(delta: float,way: Vector3) -> void:
	var view:=_figure as ActorModel
	var health: String=sim.health_status
	if health!="healthy" and _figure_lies(delta):
		_calm=false
		return
	var moved:=Vector2(way.x,way.z).length()
	var ground_speed: float=moved/delta if delta>0.0 else 0.0
	_pace=lerpf(_pace,ground_speed,1.0-exp(-delta*20.0)) if absf(ground_speed-_pace)>0.02 else ground_speed
	var carrying: bool=sim.cargo>0
	var state_now: String=sim.state
	var name:="idle"
	var speed_now:=1.0
	var wanted:=_yaw
	if moved>0.0001 and moved<1.0:
		wanted=atan2(way.x,way.z)
	if (moved>0.0001 and (_at_wall==Vector3.INF or ground_speed>0.35)) or ON_THE_WAY.has(state_now):
		var loco: Array=view.locomotion(_pace,carrying)
		name=loco[0]
		speed_now=loco[1]
	elif state_now=="gathering":
		name="gather_chop" if sim.role=="wood" else "gather_pick"
	elif AT_WORK.has(state_now):
		name=AT_WORK[state_now]
	elif carrying:
		name="carry_idle"
	elif _cheer>0.0:
		name="cheer"
	else:
		name=_idle(_waited)
		if _idle_way!=Vector3.INF and moved<=0.002 and _at_wall==Vector3.INF:
			wanted=atan2(_idle_way.x,_idle_way.z)
	_cheer=maxf(0.0,_cheer-_waited)
	if _at_wall!=Vector3.INF and moved<=0.002:
		wanted=atan2(_at_wall.x,_at_wall.z)
	if _lies>=0.0:
		_stands_again()
	# Turns instead of snapping round, and leans a little into the way and the turn.
	var turn: float=angle_difference(_yaw,wanted)
	if delta>0.0 and absf(turn)>0.001:
		turn*=1.0-exp(-delta*12.0)
	_yaw+=turn
	var lean:=clampf(ground_speed*0.03,0.0,0.12) if moved>0.0001 else 0.0
	if delta>0.0:
		_lean=lerpf(_lean,lean,1.0-exp(-delta*8.0))
		_roll=lerpf(_roll,clampf(-turn/delta*0.02,-0.14,0.14) if _lean>0.02 else 0.0,1.0-exp(-delta*8.0))
		_jolt=maxf(0.0,_jolt-delta*5.0)
	_calm=moved<=0.0001 and absf(turn)<0.001 and _jolt==0.0 and _cheer<=0.0 and absf(_lean-lean)<0.002 and absf(_roll)<0.002
	if _calm:
		_lean=lean
		_roll=0.0
	if view.awake:
		var hit:=_jolt*_jolt
		if _calm and _posed==Vector3.ZERO:
			pass # it stands upright already
		else:
			view.pose_body(_lean-hit*0.16,_roll,-hit*0.08,hit*0.12)
			_posed=Vector3(_lean,_roll,hit)
	view.play(name,speed_now)
var _posed:=Vector3.INF

## Struck down: falls away from the blow, lies there and gets up in the same place in the last second (sim_combat.gd).
## `down_left` is kept by world_combat.gd, INF when nobody knows how long (then they just lie there).
var down_left:=INF
var _lies:=-1.0 # 0..1 on the way down, -1 on the feet
var _up_again:=false
var _from:=Vector3.INF
func _figure_lies(delta: float) -> bool:
	var view:=_figure as ActorModel
	_posed=Vector3.INF
	if _lies<0.0:
		_lies=0.0
		_up_again=false
		_lean=0.0
		_roll=0.0
		view.stop_rising()
		view.pose_body(0.0,0.0)
		view.arms().stop()
		if _from!=Vector3.INF:
			_yaw=atan2(_from.x-_shown.x,_from.z-_shown.z)
			view.rotation.y=_yaw
		else: # a loaded game: it happened long ago
			view.lie_at_once()
			_lies=1.0
	if down_left<=RISE and not _up_again:
		_up_again=true
		view.get_up(maxf(0.2,down_left))
	if not _up_again:
		_lies=minf(1.0,_lies+delta*3.0)
		view.play("knocked_out")
	else:
		_lies=maxf(0.0,_lies-delta/RISE)
		if view.rising():
			view.pose_body(0.0,0.0,view.rise_step(delta))
	view.spot_under(_lies)
	return true

func _stands_again() -> void:
	_lies=-1.0
	_from=Vector3.INF
	down_left=INF
	var view:=_figure as ActorModel
	view.stop_rising()
	view.spot_under(0.0)

## A blow: gives way to it, white for a blink. `from` INF: nobody knows from where.
func hurt(from: Vector3) -> void:
	_from=from
	if not _figure is ActorModel or not visible:
		return
	var view:=_figure as ActorModel
	var way:=sim.position-from if from.is_finite() else Vector3.BACK
	if health_status=="healthy" and view.arms()!=null:
		view.arms().flinch(way.rotated(Vector3.UP,-view.rotation.y),1.0)
	_jolt=1.0
	_calm=false
	_flash=0.1
	view.flash(true)

## Dead out there: the sim has let go of them, the picture lies there for a moment and then goes into the ground.
var _dying:=-1.0
const LIES_DEAD:=2.4
func dies(at: Vector3) -> void:
	if not _figure is ActorModel:
		return
	_dying=0.0
	_shown=at
	_offset=Vector3.ZERO
	_seen_key=[]
	_refresh()

var _jolt:=0.0
var _flash:=0.0
var _lean:=0.0
var _roll:=0.0
var _cheer:=0.0
## Whoever has nothing in hand throws the arms up (a beaten attack).
func cheer(seconds: float) -> void:
	_cheer=seconds
	_calm=false

## Ten steps a second, drawn as one even way: the figure walks from the place of the last step to the place of this
## one, and is there when the next one comes. The world says how far time is between the two (`parts`, 0..1).
## People take their steps in groups, one picture after the other (SimWorld.CREWS): each group has its own.
static var ticks: Array[int]=[0,0,0]
static var parts: Array[float]=[1.0,1.0,1.0]
var _tick:=-1
var _state:=""
var _start:=Vector3.ZERO
var _end:=Vector3.ZERO
## What the picture stands away from the place in the simulation: at the wall, beside the tree. It goes there evenly.
var _offset:=Vector3.ZERO
var _goal:=Vector3.ZERO
const STEPS_ASIDE:=2.4
const JUMP:=4.0

func _stand_here() -> void:
	position=sim.position
	_start=sim.position
	_end=sim.position
	_offset=Vector3.ZERO
	_goal=Vector3.ZERO
	_shown=sim.position
	_calm=false

func _take_step(at: Vector3) -> void:
	var tick:=ticks[recruit_id%ticks.size()]
	if tick==_tick+1:
		_start=_end
	elif tick!=_tick: # more than one at a time (a slow phone, fast time): on from where it is seen
		_start=_shown-_offset
	_tick=tick
	_state=sim.state
	_end=at
	_calm=false
	_goal=_work_spot()-at
	if _start.distance_to(_end)>JUMP:
		_stand_here()
		_goal=_work_spot()-at

func _process(delta: float) -> void:
	if _figure == null:
		return
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			(_figure as ActorModel).flash(false)
	if _dying >= 0.0:
		_die_on(delta)
		return
	if not visible: # inside a house
		if _end!=sim.position or _offset!=Vector3.ZERO:
			_stand_here()
		return
	_waited+=delta
	var at: Vector3=sim.position
	if ticks[recruit_id%ticks.size()]!=_tick or at!=_end or sim.state!=_state:
		_take_step(at)
	elif _calm and not (_dozed and (_figure as ActorModel).awake):
		return
	var view:=_figure as ActorModel
	if view!=null and not view.awake and sim.health_status=="healthy": # off the screen: it only has to be in the right place
		_offset=_goal
		_shown=_end+_offset
		_stand(view)
		_calm=true
		_dozed=true
		_waited=0.0
		return
	if _dozed:
		_dozed=false
		if _calm: # it was drawn where the step ends
			_start=_end
	var was:=_shown
	if _offset!=_goal:
		var left:=_offset.distance_to(_goal)
		_offset=_offset.move_toward(_goal,clampf(left*8.0,0.4,STEPS_ASIDE)*delta)
	var spot:=_start.lerp(_end,parts[recruit_id%parts.size()])
	_shown=spot+_offset
	if view!=null:
		_pose_figure(delta,_shown-was)
		# Until the last bit of the way is walked it is not at rest.
		if _calm and (_shown!=_end+_goal or _start!=_end):
			_calm=false
		_stand(view)
		_waited=0.0
	else:
		_figure.position=_shown-position
		Art.pose(_figure,_shown)

## Where it stands and how it is turned, told to the engine once.
func _stand(view: ActorModel) -> void:
	var stands:=Transform3D(Basis(Vector3.UP,_yaw),Vector3(_shown.x-position.x,view.position.y,_shown.z-position.z))
	if view.transform!=stands:
		view.transform=stands
	if view.crowd!=null:
		view.place_spot()
		_role_icon.show_at(Vector3(_shown.x,position.y+1.62,_shown.z))
	if _named:
		_label.position=Vector3(stands.origin.x,1.9,stands.origin.z)

func _die_on(delta: float) -> void:
	_dying += delta
	if _dying > LIES_DEAD or health_status != "dead":
		_dying = -1.0
		_figure.position.y = 0.0
		_stands_again()
		_stand_here()
		_seen_key=[]
		_refresh()
		return
	_figure.position = Vector3(_shown.x - position.x, -maxf(0.0, _dying - LIES_DEAD + 0.6) * 1.2, _shown.z - position.z)
	_figure_lies(delta)
	(_figure as ActorModel).spot_under(_lies, clampf((_dying - LIES_DEAD + 0.6) / 0.6, 0.0, 0.98), -_figure.position.y)

## Someone at work stands right at the wall and faces it. Picture only: the authoritative spot stays the
## entrance, which can be two metres off. People at the same machine stand side by side.
var _at_wall := Vector3.INF
var _wall_key: Array = []
var _wall_spot := Vector3.ZERO
func _work_spot() -> Vector3:
	if sim.state == "gathering":
		return _gather_spot()
	if not sim.state in ["operating", "building"] or sim.settlement == null:
		_at_wall = Vector3.INF
		return sim.position
	var key: Array = [sim.position, sim.settlement.revision, sim.state]
	if key != _wall_key:
		_wall_key = key
		_wall_spot = sim.position
		_at_wall = Vector3.INF
		for b in sim.settlement.buildings + sim.settlement.sites:
			if Vector2(b["access"].x - sim.position.x, b["access"].z - sim.position.z).length() > 0.4:
				continue
			# The plot can be much wider than the machine on it: stand at what the player sees.
			var rect: Rect2 = seen_rects.get(b["anchor"], b["rect"])
			var here := Vector2(sim.position.x, sim.position.z)
			var out := here - here.clamp(rect.position, rect.end)
			if out.length() < 0.05:
				continue
			out = out.normalized()
			var side := Vector2(-out.y, out.x) * (float(recruit_id % 3) - 1.0) * 0.55
			var wall := (here + side).clamp(rect.position, rect.end) + out * WALL_GAP
			_wall_spot = Vector3(wall.x, sim.position.y, wall.y)
			_at_wall = Vector3(-out.x, 0.0, -out.y)
			break
	return _wall_spot

## Beside the tree or the heap, not in the middle of it, and everyone on a side of their own.
const BESIDE := {"wood": 0.75, "scrap": 1.15, "food": 0.85}
func _gather_spot() -> Vector3:
	var key: Array = [sim.position, "gathering"]
	if key != _wall_key:
		_wall_key = key
		_wall_spot = sim.position
		_at_wall = Vector3.INF
		var best := 1.5
		var node: Dictionary = {}
		for n in nodes:
			var far := Vector2(n["position"].x - sim.position.x, n["position"].z - sim.position.z).length()
			if far < best:
				best = far
				node = n
		if not node.is_empty():
			var middle: Vector3 = node["position"]
			var out := Vector3(_shown.x - middle.x, 0.0, _shown.z - middle.z)
			if out.length() < 0.15:
				out = Vector3.BACK
			out = out.normalized().rotated(Vector3.UP, (float(recruit_id % 3) - 1.0) * 0.7)
			_wall_spot = Vector3(middle.x, sim.position.y, middle.z) + out * float(BESIDE.get(str(node["kind"]), 0.8))
			_at_wall = -out
	return _wall_spot

## Whoever stands about looks round now and then and shifts to another side.
var _idle_left := 0.0
var _idle_clip := "idle"
var _idle_way := Vector3.INF
func _idle(delta: float) -> String:
	_idle_left -= delta
	if _idle_left <= 0.0:
		_idle_left = randf_range(3.5, 8.0)
		_idle_clip = "idle_2" if randf() < 0.45 else "idle"
		_idle_way = Vector3.INF if randf() < 0.4 else Vector3.BACK.rotated(Vector3.UP, _yaw + randf_range(-1.1, 1.1))
	return _idle_clip

func set_selected(selected: bool) -> void:
	if _selected != selected:
		_selected = selected
		_refresh()

func _activity_icon() -> String:
	if health_status == "injured":
		return "facts/injured"
	if state == "sleeping":
		return "facts/night"
	var job := Roles.job_of(role)
	var good := sim.work_kind()
	if job == "gatherer" and Roles.DIRECTED.has(good):
		return "goods/" + good
	return ROLE_ICONS.get(job, "facts/idle")

## What the picture shows besides the movement; looked at again only when one of these changed.
var _seen_key: Array=[]
var _named:=false
func _refresh() -> void:
	if _figure == null:
		return
	var key:=[sim.health_status,sim.away,sim.sheltered,sim.state=="sleeping",sim.role,sim.task,sim.cargo_kind if sim.cargo>0 else "",_selected,sim.person_name]
	if key==_seen_key:
		return
	_seen_key=key
	_calm=false
	# In a fight people run into the nearest house or the HQ: nobody sees them there.
	var here: bool=(health_status!="dead" or _dying>=0.0) and not sim.away and not sim.sheltered
	if visible!=here:
		visible=here
		if _figure is ActorModel:
			(_figure as ActorModel).place_spot()
	_named=_selected or health_status=="injured"
	if _named or _name_tag!=null:
		_label.visible=_named
		var display_name := sim.person_name if not sim.person_name.is_empty() else "R%d" % (recruit_id + 1)
		_label.text = "%s · injured" % display_name if health_status == "injured" else display_name
	var icon_key := _activity_icon()
	if icon_key!=_shown_icon:
		_shown_icon=icon_key
		var path:="res://assets/ui/icons/%s.svg" % icon_key
		_role_icon.texture=Pictures.of(path)
	_role_icon.visible=here and _role_icon.texture!=null and health_status!="dead"
	_role_icon.changed()
	var carried: String=cargo_kind if cargo>0 else ""
	if _figure is ActorModel:
		if carried!=_shown_cargo:
			_shown_cargo=carried
			var prop_path:="res://assets/models/carry/%s.glb" % carried
			(_figure as ActorModel).attach(prop_path if carried!="" and FileAccess.file_exists(prop_path) else "", "back")
	else:
		_cargo_mesh.visible = cargo > 0
		var role_colors: Dictionary={"wood":Color("#7fa675"),"scrap":Color("#829eab"),"food":Color("#c4ac69"),"idle":Color("#95b8a0"),"unassigned":Color("#95b8a0")}
		_material.albedo_color=Color("#ad796b") if health_status=="injured" else role_colors.get(role,role_colors["idle"])
