extends CharacterBody3D
## P0 movement probe; combat and inventory deliberately absent.
var move_speed: float = 5.0
var spawn_position := Vector3(0, 0.8, 4)
var facing := Vector3(0, 0, -1)

func _ready() -> void:
	position = spawn_position
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.5
	collider.shape = capsule
	add_child(collider)
	var visual := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.5
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#e6b864")
	visual.material_override = material
	add_child(visual)
	var nose := MeshInstance3D.new()
	var nose_mesh := BoxMesh.new()
	nose_mesh.size = Vector3(0.16, 0.14, 0.30)
	nose.mesh = nose_mesh
	nose.position = Vector3(0, 0.15, -0.38)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#28382e")
	nose.material_override = dark
	add_child(nose)

static func planar_direction(input: Vector2) -> Vector3:
	return Vector3(input.x, 0, input.y).limit_length(1.0)

func reset_position() -> void:
	global_position = spawn_position
	velocity = Vector3.ZERO
	facing = Vector3(0, 0, -1)
	rotation.y = 0.0

func _physics_process(delta: float) -> void:
	if Input.is_physical_key_pressed(KEY_R):
		reset_position()
		return
	var input := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		input.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		input.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		input.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		input.y += 1.0
	var direction := planar_direction(input)
	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0
	if direction.length_squared() > 0.001:
		facing = direction.normalized()
		rotation.y = atan2(-facing.x, -facing.z)
	move_and_slide()
