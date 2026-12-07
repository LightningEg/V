extends Node3D
const Art=preload("res://scripts/view/field_art.gd")
var _figure: Node3D
const Rules = preload("res://scripts/core/slice_rules.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
var home := Vector3.ZERO
var hp := 40
var max_hp := 40
var speed := 2.2
var reach := 1.35
var windup := 0.65
var recovery := 0.9
var state := "idle"
var remaining := 0.0
var active := false
var _material: StandardMaterial3D
var _ring: MeshInstance3D
var _caption: Label3D
var _flash := 0.0
var stagger := 0.0

func configure(values: Dictionary, start: Vector3) -> void:
	home = start
	position = home
	max_hp = int(values["walker_hp"])
	hp = max_hp
	speed = float(values["walker_speed"])
	reach = float(values["walker_range"])
	windup = float(values["walker_windup"])
	recovery = float(values["walker_recovery"])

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
	_figure=Art.figure(self,_material,1.35,0.0,true)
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
	_caption.font_size = 34
	_caption.outline_size=7
	_caption.pixel_size = 0.009
	add_child(_caption)
	_refresh()

func is_alive() -> bool:
	return hp > 0

func set_engaged(value: bool) -> void:
	active = value and is_alive()
	if not is_alive():
		state = "dead"
	elif active:
		state = "recover" if stagger > 0.0 else "chase"
		remaining = stagger
	else:
		state = "return" if position.distance_to(home) > 0.08 else "idle"
		remaining = 0.0
	_refresh()

func returning() -> bool:
	return is_alive() and state == "return"

func return_step(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	if returning():
		position = position.move_toward(home, speed * delta)
		if position.distance_to(home) <= 0.08:
			position = home
			state = "idle"
	_refresh()

func damage(amount: int) -> bool:
	if not is_alive() or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	_flash = 0.16
	if not is_alive():
		active = false
		state = "dead"
	_refresh()
	return true

func step(delta: float, target: Vector3, neighbors: Array) -> bool:
	# Returns a strike request once per completed telegraph. Session checks consent and safety.
	_flash = maxf(0.0, _flash - delta)
	if not active or not is_alive():
		_refresh()
		return false
	var offset := Rules.planar_delta(global_position, target)
	var distance := offset.length()
	# Soft separation avoids trapping the player; coincident positions get a stable direction.
	if distance < 0.62:
		var away := -offset.normalized() if distance > 0.0001 else Vector3.RIGHT
		global_position += away * minf(0.62 - distance, speed * delta)
		position=Layout.clamp_arena(position)
		offset = Rules.planar_delta(global_position, target)
		distance = offset.length()
	if state == "windup":
		remaining -= delta
		if remaining <= 0.0:
			state = "recover"
			remaining = recovery
			_refresh()
			return distance <= reach
	elif state == "recover":
		remaining -= delta
		if remaining <= 0.0:
			state = "chase"
	elif distance <= reach:
		state = "windup"
		remaining = windup
	else:
		var heading := offset.normalized()
		var separation := Vector3.ZERO
		for neighbor in neighbors:
			if neighbor == self or not neighbor.is_alive():
				continue
			var away := Rules.planar_delta(neighbor.global_position, global_position)
			if away.length_squared() <= 0.0001:
				separation += Vector3.RIGHT if str(name) < str(neighbor.name) else Vector3.LEFT
			elif away.length_squared() < 0.8 * 0.8:
				separation += away.normalized() * (0.8 - away.length())
		var direction := (heading + separation * 1.2).normalized()
		var travel := minf(speed * delta, maxf(0.0, distance - reach * 0.8))
		global_position += direction * travel
		# The fixed arena contains no solid obstacles and cannot be left by walkers.
		position = Layout.clamp_arena(position)
	_refresh()
	return false

func _refresh() -> void:
	if _material == null:
		return
	visible = is_alive()
	Art.pose(_figure,position)
	_ring.visible = active and state == "windup" and is_alive()
	_material.albedo_color = Color("#f7dfb4") if _flash > 0.0 else (Color("#efad63") if state == "windup" else Color("#ae6b56"))
	_caption.text = "STRIKE!  %d/%d" % [hp, max_hp] if state == "windup" else "WALKER  %d/%d" % [hp, max_hp]

func reset_practice() -> void:
	hp=max_hp
	position=home
	state="idle"
	active=false
	remaining=0.0
	_flash=0.0
	show()
	_refresh()

func restore_health(value: int) -> void:
	hp=clampi(value,0,max_hp)
	if hp==0:
		state="dead"
		active=false
		hide()
	else:
		show()
	_refresh()
