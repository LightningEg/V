extends Node3D
## Thin view of a SimEnemy. State lives in the sim; the node mirrors position.
const Art=preload("res://scripts/view/field_art.gd")
const SimEnemy=preload("res://scripts/sim/sim_enemy.gd")
const ActorModel=preload("res://scripts/view/actor_model.gd")
var sim: SimEnemy = SimEnemy.new()
var home: Vector3:
	get: return sim.home
	set(value): sim.home = value
var hp: int:
	get: return sim.hp
	set(value): sim.hp = value
var max_hp: int:
	get: return sim.max_hp
	set(value): sim.max_hp = value
var speed: float:
	get: return sim.speed
	set(value): sim.speed = value
var reach: float:
	get: return sim.reach
	set(value): sim.reach = value
var windup: float:
	get: return sim.windup
	set(value): sim.windup = value
var recovery: float:
	get: return sim.recovery
	set(value): sim.recovery = value
var state: String:
	get: return sim.state
	set(value): sim.state = value
var remaining: float:
	get: return sim.remaining
	set(value): sim.remaining = value
var active: bool:
	get: return sim.active
	set(value): sim.active = value
var stagger: float:
	get: return sim.stagger
	set(value): sim.stagger = value
var _figure: Node3D
var _material: StandardMaterial3D
var _ring: MeshInstance3D
var _caption: Label3D

func bind(enemy: SimEnemy) -> void:
	sim = enemy
	position = sim.position
	_refresh()

func configure(values: Dictionary, start: Vector3) -> void:
	sim.configure(sim.id, values, start)
	position = sim.position

## Teleport helper for fixtures: moves sim and node together.
func place(point: Vector3) -> void:
	sim.position = point
	position = point

func _ready() -> void:
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.36
	mesh.height = 1.35
	body.mesh = mesh
	body.position.y = 0.675
	_material = StandardMaterial3D.new()
	_material.albedo_color = Color("#ae6b56")
	body.material_override = _material
	add_child(body)
	body.hide()
	var model: Node3D=ActorModel.create(self,"shambler",1.5,0.0)
	_figure=model if model!=null else Art.figure(self,_material,1.35,0.0,true)
	_ring = MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = reach
	disk.bottom_radius = reach
	disk.height = 0.025
	_ring.mesh = disk
	_ring.position.y = 0.045
	var warning := StandardMaterial3D.new()
	warning.albedo_color = Color(1.0, 0.35, 0.12, 0.42)
	warning.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warning.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = warning
	_ring.visible = false
	add_child(_ring)
	_caption = Label3D.new()
	_caption.position.y = 1.75
	_caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_caption.no_depth_test=true
	_caption.font_size = 34
	_caption.outline_size=7
	_caption.pixel_size = 0.009
	add_child(_caption)
	_refresh()

func is_alive() -> bool:
	return sim.is_alive()

func set_engaged(value: bool) -> void:
	sim.set_engaged(value)
	_sync()

func returning() -> bool:
	return sim.returning()

func return_step(delta: float) -> void:
	sim.return_step(delta)
	_sync()

func damage(amount: int) -> bool:
	var changed := sim.damage(amount)
	_sync()
	return changed

func step(delta: float, target: Vector3, neighbors: Array) -> bool:
	var peers: Array = []
	for neighbor in neighbors:
		peers.append(neighbor.sim)
	var strike := sim.step(delta, target, peers)
	_sync()
	return strike

func reset_practice() -> void:
	sim.reset_practice()
	_sync()

func restore_health(value: int) -> void:
	sim.restore_health(value)
	_sync()

func _sync() -> void:
	position = sim.position
	_refresh()

func _refresh() -> void:
	if _material == null:
		return
	visible = is_alive()
	_pose_figure()
	_ring.visible = active and state == "windup" and is_alive()
	_material.albedo_color = Color("#f7dfb4") if sim.flash > 0.0 else (Color("#efad63") if state == "windup" else Color("#ae6b56"))
	_caption.text = "! %d" % hp if state == "windup" else "%d" % hp
	_caption.visible=active

func _pose_figure() -> void:
	if _figure is ActorModel:
		var view:=_figure as ActorModel
		var moved:=view.face_movement(position)
		if not sim.is_alive():
			view.play("knocked_out")
		elif sim.flash>0.0:
			view.play("hit",1.3)
		elif sim.state=="windup" or sim.state=="recover":
			view.play("attack_melee",1.0)
		elif moved>0.0001 or sim.state in ["chase","return"]:
			view.play("walk_shamble")
		else:
			view.play("idle_shamble")
	else:
		Art.pose(_figure,position)
