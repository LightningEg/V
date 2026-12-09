extends Node3D
## Thin view of a SimWorker. All state lives in the sim; fields forward to it.
## Standalone use (tests) still works: a recruit creates its own SimWorker.
const Art=preload("res://scripts/view/field_art.gd")
const Roles = preload("res://scripts/core/roles.gd")
const SimWorker=preload("res://scripts/sim/sim_worker.gd")
const ActorModel=preload("res://scripts/view/actor_model.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
var sim: SimWorker = SimWorker.new()
var settlement: Settlement:
	get: return sim.settlement
	set(value): sim.settlement = value
var route: Array[Vector3]:
	get: return sim.route
	set(value): sim.route = value
var guard_post: String:
	get: return sim.guard_post
	set(value): sim.guard_post = value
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
var guard: Vector3:
	get: return sim.guard
	set(value): sim.guard = value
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
	"guard": "roles/fighter",
}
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

func set_guard_post(post: String) -> void:
	sim.set_guard_post(post)
	_sync()

func ready_guard() -> bool:
	return sim.ready_guard()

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
		var moved: float=view.face_movement(_shown)
		var ground_speed: float=moved/delta if delta>0.0 else 0.0
		var carrying: bool=cargo>0
		var name:="idle_2" if recruit_id%3==1 else "idle"
		var speed:=1.0
		if health_status!="healthy":
			name="knocked_out"
		elif moved>0.0001 or state in ["outbound","returning","going_home","to_source","to_dest","to_station","to_site"]:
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
		view.play(name,speed)
	else:
		Art.pose(_figure, _shown)

func _process(delta: float) -> void:
	if _figure == null:
		return
	# Interpolate the figure toward the 10 Hz sim position; the node itself
	# always sits at the authoritative position.
	if _shown.distance_to(sim.position) > 2.0:
		_shown = sim.position
	else:
		_shown = _shown.lerp(sim.position, 1.0 - exp(-delta * 14.0))
	_figure.position.x = _shown.x - position.x
	_figure.position.z = _shown.z - position.z
	_pose_figure(delta)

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
	visible=health_status!="dead"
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
	var role_colors: Dictionary={"wood":Color("#7fa675"),"scrap":Color("#829eab"),"food":Color("#c4ac69"),"guard":Color("#d8bc78"),"idle":Color("#95b8a0"),"unassigned":Color("#95b8a0")}
	_material.albedo_color=Color("#ad796b") if health_status=="injured" else role_colors.get(role,role_colors["idle"])

