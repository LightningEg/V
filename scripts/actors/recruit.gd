extends Node3D
## Thin view of a SimWorker. All state lives in the sim; fields forward to it.
## Standalone use (tests) still works: a recruit creates its own SimWorker.
const Art=preload("res://scripts/view/field_art.gd")
const Roles = preload("res://scripts/core/roles.gd")
const SimWorker=preload("res://scripts/sim/sim_worker.gd")
const ActorModel=preload("res://scripts/view/actor_model.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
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
var _label: Label3D
var _body: MeshInstance3D
var _material: StandardMaterial3D
var _cargo_mesh: MeshInstance3D
## Readability (UI audit): a small role icon over the head instead of "R4 · W0" debug text, and the
## carried good itself on the back (the carried-goods props), so every number has a person carrying it.
var _role_icon: Sprite3D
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
	position = sim.position
	_shown = sim.position
	_refresh()

func configure(id: int, settings: Dictionary) -> void:
	sim.configure(id, settings)
	position = sim.position
	_shown = sim.position

func _ready() -> void:
	_body = MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.25
	mesh.height = 1.1
	_body.mesh = mesh
	_body.position.y = 0.55
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color("#95b8a0")
	_body.material_override = _material
	add_child(_body)
	_body.hide()
	var model: Node3D=ActorModel.create(self,"survivor_a" if recruit_id%2==0 else "survivor_b",1.35,0.0)
	_figure=model if model!=null else Art.figure(self,_material,1.18,0.0)
	_cargo_mesh = MeshInstance3D.new()
	var crate := BoxMesh.new()
	crate.size = Vector3(0.42,0.32,0.4)
	_cargo_mesh.mesh = crate
	_cargo_mesh.position = Vector3(0,0.75,0.29)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color("#d8ad68")
	_cargo_mesh.material_override = cm
	add_child(_cargo_mesh)
	_label = Label3D.new()
	_label.position.y = 1.48
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test=true
	_label.font_size = 32
	_label.outline_size=7
	_label.pixel_size = 0.009
	add_child(_label)
	_role_icon = Sprite3D.new()
	_role_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_role_icon.no_depth_test = true
	_role_icon.pixel_size = 0.0055
	_role_icon.position.y = 1.62
	_role_icon.render_priority = 2
	add_child(_role_icon)
	_refresh()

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
	position = sim.position
	_refresh()

## Procedural rigs pose limbs from motion; the model plays a clip chosen from sim state.
## Clip speed follows actual ground speed so feet don't slide; every third recruit idles with
## the look-around variant so groups don't breathe in sync.
func _pose_figure(delta: float=0.0) -> void:
	if _figure is ActorModel:
		var view:=_figure as ActorModel
		var was: float=view.rotation.y
		var moved: float=view.face_movement(_shown)
		_cheer=maxf(0.0,_cheer-delta)
		var ground_speed: float=moved/delta if delta>0.0 else 0.0
		var carrying: bool=cargo>0
		var name:="idle"
		var speed:=1.0
		if health_status!="healthy":
			if _figure_lies(delta):
				return
			name="knocked_out"
		elif (moved>0.0001 and (_at_wall==Vector3.INF or ground_speed>0.35)) or state in ["outbound","returning","going_home","to_source","to_dest","to_station","to_site"]:
			var loco: Array=view.locomotion(ground_speed,carrying)
			name=loco[0]
			speed=loco[1]
		elif state=="gathering":
			name="gather_chop" if role=="wood" else "gather_pick"
		elif state=="sleeping":
			name="sleep"
		elif state=="operating":
			name="operate"
		elif state=="building":
			name="build"
		elif carrying:
			name="carry_idle"
		elif _cheer>0.0 and name.begins_with("idle"):
			name="cheer"
		elif name=="idle":
			name=_idle(delta)
			if _idle_way!=Vector3.INF and moved<=0.002 and _at_wall==Vector3.INF:
				view.face_direction(_idle_way)
		if _at_wall != Vector3.INF and moved<=0.002:
			view.face_direction(_at_wall)
		if _lies>=0.0:
			_stands_again()
		if delta>0.0: # turns instead of snapping round, and leans a little into the way and the turn
			var turn: float=angle_difference(was,view.rotation.y)*(1.0-exp(-delta*12.0))
			view.rotation.y=was+turn
			_lean=lerpf(_lean,clampf(ground_speed*0.03,0.0,0.12) if name.contains("walk") or name.contains("run") else 0.0,1.0-exp(-delta*8.0))
			_roll=lerpf(_roll,clampf(-turn/delta*0.02,-0.14,0.14) if _lean>0.02 else 0.0,1.0-exp(-delta*8.0))
			_jolt=maxf(0.0,_jolt-delta*5.0)
			if view.awake:
				var hit:=_jolt*_jolt
				view.pose_body(_lean-hit*0.16,_roll,-hit*0.08,hit*0.12)
		view.play(name,speed)
	else:
		Art.pose(_figure, _shown)

## Struck down: falls away from the blow, lies there and gets up in the same place in the last second (sim_combat.gd).
## `down_left` is kept by world_combat.gd, INF when nobody knows how long (then they just lie there).
var down_left:=INF
var _lies:=-1.0 # 0..1 on the way down, -1 on the feet
var _up_again:=false
var _from:=Vector3.INF
func _figure_lies(delta: float) -> bool:
	var view:=_figure as ActorModel
	if _lies<0.0:
		_lies=0.0
		_up_again=false
		_lean=0.0
		_roll=0.0
		view.stop_rising()
		view.pose_body(0.0,0.0)
		view.arms().stop()
		if _from!=Vector3.INF:
			view.face_direction(_from-_shown)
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
	_refresh()

var _jolt:=0.0
var _flash:=0.0
var _lean:=0.0
var _roll:=0.0
var _cheer:=0.0
## Whoever has nothing in hand throws the arms up (a beaten attack).
func cheer(seconds: float) -> void:
	_cheer=seconds

func _process(delta: float) -> void:
	if _figure == null:
		return
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			(_figure as ActorModel).flash(false)
	if _dying >= 0.0:
		_dying += delta
		if _dying > LIES_DEAD or health_status != "dead":
			_dying = -1.0
			_figure.position.y = 0.0
			_stands_again()
			_refresh()
			return
		_figure.position = Vector3(_shown.x - position.x, -maxf(0.0, _dying - LIES_DEAD + 0.6) * 1.2, _shown.z - position.z)
		_figure_lies(delta)
		(_figure as ActorModel).spot_under(_lies, clampf((_dying - LIES_DEAD + 0.6) / 0.6, 0.0, 0.98), -_figure.position.y)
		return
	if not visible: # inside a house
		_shown = sim.position
		return
	# Interpolate the figure toward the 10 Hz sim position; the node itself
	# always sits at the authoritative position.
	var spot := _work_spot()
	if _shown.distance_to(spot) > 4.0:
		_shown = spot
	else:
		_shown = _shown.lerp(spot, 1.0 - exp(-delta * (14.0 if spot == sim.position else 6.0)))
	_figure.position.x = _shown.x - position.x
	_figure.position.z = _shown.z - position.z
	# The icon and the name stay over the head.
	for sign in [_role_icon, _label]:
		if sign != null:
			sign.position.x = _figure.position.x
			sign.position.z = _figure.position.z
	_pose_figure(delta)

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
		_idle_way = Vector3.INF if randf() < 0.4 else Vector3.BACK.rotated(Vector3.UP, _figure.rotation.y - (_figure as ActorModel).yaw_offset + PI + randf_range(-1.1, 1.1))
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

func _refresh() -> void:
	if _label == null:
		return
	# In a fight people run into the nearest house or the HQ: nobody sees them there.
	visible=(health_status!="dead" or _dying>=0.0) and not sim.away and not sim.sheltered
	_label.visible = _selected or health_status == "injured"
	var display_name := sim.person_name if not sim.person_name.is_empty() else "R%d" % (recruit_id + 1)
	_label.text = "%s · injured" % display_name if health_status == "injured" else display_name
	_label.position.y = 1.9
	var icon_key := _activity_icon()
	if icon_key!=_shown_icon:
		_shown_icon=icon_key
		var path:="res://assets/ui/icons/%s.svg" % icon_key
		_role_icon.texture=load(path) if ResourceLoader.exists(path) else null
	_role_icon.visible=_role_icon.texture!=null and health_status!="dead"
	var carried: String=cargo_kind if cargo>0 else ""
	if _figure is ActorModel:
		_cargo_mesh.visible=false
		if carried!=_shown_cargo:
			_shown_cargo=carried
			var prop_path:="res://assets/models/carry/%s.glb" % carried
			(_figure as ActorModel).attach(prop_path if carried!="" and FileAccess.file_exists(prop_path) else "", "back")
	else:
		_cargo_mesh.visible = cargo > 0
	var role_colors: Dictionary={"wood":Color("#7fa675"),"scrap":Color("#829eab"),"food":Color("#c4ac69"),"idle":Color("#95b8a0"),"unassigned":Color("#95b8a0")}
	_material.albedo_color=Color("#ad796b") if health_status=="injured" else role_colors.get(role,role_colors["idle"])

