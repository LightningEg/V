extends Node3D
const Art=preload("res://scripts/view/field_art.gd")
var _figure: Node3D
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
var settlement: Settlement
var route_revision := -1
var guard_post := ""
var production_target := -1
var target_policy: Dictionary={}
var in_flight_by_kind: Dictionary={}
var in_flight_other := 0
var work_factor := 1.0
var recruit_id := 0
var health_status:="healthy"
var requested_role := "idle"
var role := "idle"
var state := "idle"
var cargo_kind := ""
var cargo := 0
var cap := 8
var speed := 3.5
var interval := 1.0
var elapsed := 0.0
var home := Vector3.ZERO
var guard := Vector3.ZERO
var routes := {}
var route: Array[Vector3] = []
var _label: Label3D
var _body: MeshInstance3D
var _material: StandardMaterial3D
var _cargo_mesh: MeshInstance3D

func configure(id: int, settings: Dictionary) -> void:
	recruit_id = id
	cap = int(settings["cargo"])
	speed = float(settings["speed"])
	interval = float(settings["work_seconds"])
	# Small lane offsets give each recruit a distinct visible approach.
	var lane := float(id % 3 - 1) * 0.32
	home = Vector3(-1.2 + float(id % 3) * 1.2, 0, 4.6 + float(id / 3) * 0.5)
	guard = Vector3(3.0 + float(id % 3) * 0.65, 0, -5.8)
	position = home
	routes = {
		"wood": [Vector3(-6,0,3.3+lane),Vector3(-9.65,0,3.3+lane)],
		"scrap": [Vector3(2.7,0,1.4+lane),Vector3(7,0,1.4+lane),Vector3(11.35,0,0.5+lane)],
		"food": [Vector3(-6,0,3+lane),Vector3(-6,0,-4.7+lane),Vector3(-9.65,0,-4.7+lane)],
		"guard": [Vector3(2.9,0,1.3+lane),Vector3(2.9,0,-5.8),guard]
	}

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
	_label = Label3D.new()
	_label.position.y = 1.48
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 32
	_label.outline_size=7
	_label.pixel_size = 0.009
	add_child(_label)
	_refresh()

func request_role(value: String) -> void:
	if health_status!="healthy" or not ["idle","wood","scrap","food","guard"].has(value):
		return
	requested_role = value
	if requested_role == role:
		return
	if state == "idle" or position.distance_to(home) <= 0.15:
		if cargo == 0:
			_start_role()
		else:
			_begin_return()
	else:
		# Preserve old role and cargo until physical return and deposit.
		_begin_return()

func _start_role() -> void:
	role = requested_role
	elapsed = 0.0
	route.clear()
	if role == "idle":
		if settlement!=null and position.distance_to(home)>0.2:
			route=settlement.worker_path(position,home)
			state="going_home" if not route.is_empty() else "path blocked"
		else:
			state = "idle"
		return
	if role in ["wood","scrap","food"] and int(target_policy.get(role,production_target))==0:
		state="target met"
		return
	if settlement != null:
		route = settlement.worker_path(position,settlement.destination(role,position,guard_post))
		state = "outbound" if not route.is_empty() else "path blocked"
	else:
		route.assign(routes[role])
		state = "outbound"

func _begin_return() -> void:
	if state in ["returning","blocked"]:
		return
	route.clear()
	if settlement != null:
		route = settlement.deposit_route(position) if cargo>0 else settlement.worker_path(position,home)
		state = "returning" if not route.is_empty() else "path blocked"
		elapsed=0.0
		return
	# Find closest safe waypoint on old route and retrace to HQ.
	var old: Array = routes.get(role,[])
	var nearest := -1
	var distance := INF
	for i in range(old.size()):
		var d: float = position.distance_to(old[i])
		if d < distance:
			nearest = i
			distance = d
	for i in range(nearest,-1,-1):
		route.append(old[i])
	route.append(home)
	state = "returning"
	elapsed = 0.0

func _travel(delta: float) -> bool:
	var remaining := speed * delta
	while not route.is_empty() and remaining > 0.00001:
		var distance := position.distance_to(route[0])
		if distance <= remaining:
			position = route.pop_front()
			remaining -= distance
		else:
			position = position.move_toward(route[0],remaining)
			remaining = 0.0
	return route.is_empty()

func step(delta: float, ledger: Ledger) -> void:
	if delta <= 0.0 or health_status!="healthy":
		return
	if settlement != null and route_revision != settlement.revision:
		route_revision=settlement.revision
		if state=="outbound" or state=="guarding":
			route=settlement.worker_path(position,settlement.destination(role,position,guard_post))
			state="outbound" if not route.is_empty() else "path blocked"
		elif state=="going_home":
			route=settlement.worker_path(position,home)
			state="going_home" if not route.is_empty() else "path blocked"
		elif state=="blocked" and cargo>0 and not settlement.is_dropoff(position):
			route=settlement.deposit_route(position)
			state="returning" if not route.is_empty() else "path blocked"
		elif state=="returning":
			route=settlement.deposit_route(position) if cargo>0 else settlement.worker_path(position,home)
			state="returning" if not route.is_empty() else "path blocked"
		elif state=="path blocked":
			if cargo>0:
				_begin_return()
			else:
				_start_role()
	if state == "idle":
		if requested_role != role:
			_start_role()
	elif state=="target met":
		if requested_role!=role:
			_start_role()
		elif needs_production(ledger):
			_start_role()
	elif state == "outbound":
		if role in ["wood","scrap","food"] and not needs_production(ledger):
			_begin_return()
		elif _travel(delta):
			state = "guarding" if role == "guard" else "gathering"
			elapsed = 0.0
	elif state == "gathering":
		if requested_role != role:
			_begin_return()
		elif not needs_production(ledger):
			_begin_return()
		else:
			elapsed += delta
			var cadence:=interval*work_factor
			while elapsed >= cadence and cargo < cap and needs_production(ledger):
				elapsed -= cadence
				cargo_kind = role
				cargo += 1
			if cargo >= cap or not needs_production(ledger):
				_begin_return()
	elif state=="going_home":
		if requested_role!="idle":
			_start_role()
		elif _travel(delta):
			state="idle"
	elif state == "returning":
		if _travel(delta):
			state = "blocked"
	elif state == "blocked":
		if cargo > 0:
			if settlement!=null and not settlement.is_dropoff(position):
				route=settlement.deposit_route(position)
				state="returning" if not route.is_empty() else "path blocked"
				return
			cargo -= ledger.receive_worker(cargo_kind,cargo)
		if cargo > 0:
			_refresh()
			return
		cargo_kind = ""
		if requested_role in ["wood","scrap","food"] and not needs_production(ledger,requested_role):
			# Wait at HQ without restarting useless trips. No artificial timer.
			role = requested_role
			if ledger.free_storage()>0:
				state="target met"
			_refresh()
			return
		_start_role()
	elif state == "guarding" and requested_role != role:
		_begin_return()
	_refresh()

func _refresh() -> void:
	if _label == null:
		return
	visible=health_status!="dead"
	Art.pose(_figure,position)
	_label.visible=health_status=="injured" or (role!="idle" and state!="target met")
	var abbrev: String={"wood":"W","scrap":"S","food":"F","guard":"G","idle":"-"}.get(role,"-")
	_label.text="R%d · %s%d" % [recruit_id+1,abbrev,cargo] if health_status=="healthy" else "R%d · INJURED" % (recruit_id+1)
	_label.position.y=1.48+float(recruit_id%3)*0.16
	_cargo_mesh.visible = cargo > 0
	var role_colors: Dictionary={"wood":Color("#7fa675"),"scrap":Color("#829eab"),"food":Color("#c4ac69"),"guard":Color("#d8bc78"),"idle":Color("#95b8a0")}
	_material.albedo_color=Color("#ad796b") if health_status=="injured" else role_colors.get(role,role_colors["idle"])

func description() -> String:
	return "%s · %s · %d/%d" % [requested_role.capitalize(),state,cargo,cap]

func needs_production(ledger: Ledger,kind: String="") -> bool:
	var chosen:=role if kind.is_empty() else kind
	if not ["wood","scrap","food"].has(chosen):
		return false
	if ledger.free_storage()<=0:
		return false
	var target:=int(target_policy.get(chosen,production_target))
	var other:=int(in_flight_by_kind.get(chosen,in_flight_other))
	var held:=cargo if cargo_kind==chosen else 0
	return target<0 or int(ledger.stock_snapshot()[chosen])+other+held<target

func set_guard_post(post: String) -> void:
	if post==guard_post:
		return
	guard_post=post
	if role=="guard" and requested_role=="guard":
		_start_role()
	else:
		request_role("guard")

func ready_guard() -> bool:
	return health_status=="healthy" and settlement!=null and role=="guard" and requested_role=="guard" and state=="guarding" and not guard_post.is_empty() and settlement.post_keys().has(guard_post) and position.distance_to(settlement.post_position(guard_post))<0.25

func casualty(status: String) -> void:
	health_status=status
	role="idle"
	requested_role="idle"
	guard_post=""
	route.clear()
	elapsed=0.0
	state=status
	# Wounded cargo stays attached to its owner. Dead candidates must have no cargo.
	position=home
	_refresh()

func recover_health() -> void:
	health_status="healthy"
	state="idle"
	requested_role="idle"
	role="idle"
	route.clear()
	guard_post=""
	route_revision=-1
	if cargo>0:
		_begin_return()
	_refresh()
