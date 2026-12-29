extends SubViewport
## The ground of the valley as ONE picture, made on the graphics chip when the land is laid out or claimed and only read
## afterwards. The ground fills most of the screen: working its patches out for every pixel of every frame took eleven
## looks into pictures, now it takes five, the trodden trails included (they were a see-through layer nearly three deep).
## Winter, the clouds' shadows and the finest grain stay alive in the shader (look_pass.gd). Without a screen (tests)
## there is no picture and the ground is drawn as before. View only.
const Valley := preload("res://scripts/core/valley.gd")
## Points to a metre: 1792 x 2016 for the whole valley (every phone can do 2048).
const FINE := 14
## Trails: one point for each cell of 2 x 2 m.
const CELL := 2.0
const STRENGTH := [0.22, 0.42] # quiet: they come by themselves and must not hide what lies about (owner, 2026-12-26)
var _paint: ShaderMaterial
var _trails: Image
var trails: ImageTexture

func setup(shader: Shader) -> void:
	name = "GroundPicture"
	size = Vector2i(Valley.size() * FINE)
	own_world_3d = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	var middle := Valley.center()
	_paint = ShaderMaterial.new()
	_paint.shader = shader
	var plane := PlaneMesh.new()
	plane.size = Valley.size()
	var sheet := MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = _paint
	sheet.position = middle
	add_child(sheet)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = Valley.size().y
	eye.near = 1.0
	eye.far = 20.0
	eye.rotation_degrees = Vector3(-90, 0, 0)
	eye.position = middle + Vector3(0, 10, 0)
	add_child(eye)
	eye.current = true
	var many := Vector2i(Valley.size() / CELL)
	_trails = Image.create(many.x, many.y, false, Image.FORMAT_R8)
	trails = ImageTexture.create_from_image(_trails)

## `pictures`: name -> texture of one point per section.
func paint(pictures: Dictionary, across: float) -> void:
	for what in pictures:
		_paint.set_shader_parameter(what, pictures[what])
	_paint.set_shader_parameter("land_from", -Valley.LOW)
	_paint.set_shader_parameter("land_across", across)
	render_target_update_mode = SubViewport.UPDATE_ONCE

## `cells`: the middle of each trodden cell -> 0 a trail, 1 a worn one.
func tread(cells: Dictionary) -> void:
	_trails.fill(Color.BLACK)
	for at in cells:
		var x := floori((at.x - Valley.LOW.x) / CELL)
		var y := floori((at.z - Valley.LOW.y) / CELL)
		if x >= 0 and y >= 0 and x < _trails.get_width() and y < _trails.get_height():
			_trails.set_pixel(x, y, Color(STRENGTH[cells[at]], 0, 0))
	trails.update(_trails)
