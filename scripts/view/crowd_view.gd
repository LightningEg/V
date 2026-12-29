extends Node
## Everything about a crowd that is cheaper together than one by one. View only.
## Figures nobody can see stand still: off the screen, or inside a house. An animated figure costs the same whether
## it is seen or not, and a town under attack has up to ninety. Small and calm ones move their limbs in every second
## frame. The spots under the feet and the signs over the heads are one draw call each for all of them.
const ActorModel := preload("res://scripts/view/actor_model.gd")
const Marks := preload("res://scripts/view/crowd_marks.gd")
## How far outside the picture a figure already moves again (metres), so none is caught standing.
const MARGIN := 2.5
## Every figure is looked at once in this many frames.
const SHARE := 6
## A figure lower than this share of the picture's width is small: a man in the follow camera is about 0.12.
const SMALL := 0.1
## With fewer pictures a second than this, everybody gets every one of them.
const SLOW_FRAME := 1.0 / 44.0
var spots: Marks
var signs: Marks
var _turn := 0
var _figures: Array = []
var _at_half: Array = []
## Guards, infected and guests: moved by others, so their spots are looked after here. A recruit tells its own.
var _others: Array = []
var _odd := false
var _frame := 1.0 / 60.0

func _init() -> void:
	spots = Marks.new()
	spots.name = "Spots"
	add_child(spots)
	signs = Marks.new()
	signs.name = "Signs"
	add_child(signs)
	var quad := QuadMesh.new()
	signs.setup(quad, _sign_material(), true)
	for marks in [spots, signs]:
		marks.sorting_offset = 200.0 # after everything else of the same priority

func _process(delta: float) -> void:
	_frame = lerpf(_frame, delta, 0.1)
	look(false)
	_odd = not _odd
	for i in _at_half.size():
		var figure = _at_half[i]
		if is_instance_valid(figure) and figure.pace == 2:
			figure.limbs(delta, (i % 2 == 0) == _odd)
	for figure in _others:
		if is_instance_valid(figure) and figure.awake:
			figure.place_spot()

## `all`: every figure now (fixtures, a jump of the camera).
func look(all: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	_turn = (_turn + 1) % SHARE
	if all or _turn == 0:
		_figures = get_tree().get_nodes_in_group(ActorModel.CROWD)
		_at_half = _figures.filter(func(f): return f.pace == 2)
		_others = _figures.filter(func(f): return not f.get_parent().has_method("join"))
	if spots.material_override != _spot_look:
		spots.material_override = _spot_look
	var planes := camera.get_frustum()
	var wide: float = camera.get_viewport().get_visible_rect().size.x
	for i in range(0 if all else _turn, _figures.size(), 1 if all else SHARE):
		if not is_instance_valid(_figures[i]):
			continue
		var figure: ActorModel = _figures[i]
		if not figure.is_inside_tree():
			continue
		if spots.multimesh == null:
			_setup_spots(figure)
		if figure.crowd != self:
			figure.share_spot(self)
			if figure.get_parent().has_method("join"):
				figure.get_parent().join(self) # the sign over the head
		var seen := figure.is_visible_in_tree() and _in_sight(planes, figure.global_position)
		figure.set_awake(seen)
		if not seen:
			continue
		figure.place_spot()
		_set_pace(figure, camera, wide)

func _set_pace(figure: ActorModel, camera: Camera3D, wide: float) -> void:
	var half := false
	if _frame < SLOW_FRAME and figure.plain():
		half = ActorModel.CALM.has(figure.clip)
		if not half:
			var at := figure.global_position
			var tall := ActorModel.RIG_HEIGHT * figure.scale_factor
			half = camera.unproject_position(at).distance_to(camera.unproject_position(at + camera.global_basis.y * tall)) < SMALL * wide
	figure.set_pace(2 if half else 1)
	if half and not _at_half.has(figure):
		_at_half.append(figure)

static func _in_sight(planes: Array[Plane], at: Vector3, margin: float = MARGIN) -> bool:
	for plane in planes:
		if plane.distance_to(at) > margin:
			return false
	return true

# --- spots ------------------------------------------------------------------------------------
var _spot_look: Material:
	get:
		return ActorModel.crowd_spot_material()

func _setup_spots(figure: ActorModel) -> void:
	var own := figure._own_spots()
	if not own.is_empty():
		spots.setup(own[0].mesh, _spot_look)

# --- signs ------------------------------------------------------------------------------------
## The sign over one head (recruit.gd): what it shows and where. It has a place in the common picture as long as it
## is kept.
class Sign extends RefCounted:
	var texture: Texture2D
	var visible := false
	var crowd: Node
	var _place := -1
	var _stands := Vector3.INF
	func show_at(at: Vector3) -> void:
		if at != _stands:
			_stands = at
			if _place >= 0 and visible:
				crowd.signs.put(_place, Transform3D(Basis(), at))
	## After another texture, or when it comes or goes.
	func changed() -> void:
		if _place < 0:
			if not is_instance_valid(crowd) or not visible:
				return
			_place = crowd.signs.take()
		if visible and texture != null:
			crowd.signs.tell(_place, crowd.cell_of(texture))
		if visible and texture != null and _stands.is_finite():
			crowd.signs.put(_place, Transform3D(Basis(), _stands))
		else:
			crowd.signs.clear(_place)
	func drop() -> void:
		if _place >= 0 and is_instance_valid(crowd):
			crowd.signs.give_back(_place)
		_place = -1

## All signs are put into one picture as they are needed, side by side with a free pixel round each.
const CELL := 64
const ACROSS := 8
const EDGE := 1
const PIXEL := 0.0055 # metres
const SIGN_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;
uniform sampler2D pictures : source_color, filter_linear, repeat_disable;
varying flat vec2 corner;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= INSTANCE_CUSTOM.z;
	corner = INSTANCE_CUSTOM.xy;
}
void fragment() {
	vec4 c = texture(pictures, corner + UV * SPAN);
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
"""
var _cells: Dictionary = {} # texture -> [cell, size in metres]
var _sheet: Image
var _sheet_texture: ImageTexture

func _sign_material() -> ShaderMaterial:
	var side := (CELL + EDGE * 2) * ACROSS
	_sheet = Image.create(side, side, false, Image.FORMAT_RGBA8)
	_sheet_texture = ImageTexture.create_from_image(_sheet)
	var shader := Shader.new()
	shader.code = SIGN_SHADER.replace("SPAN", "%.8f" % (float(CELL) / float(side)))
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = 2
	material.set_shader_parameter("pictures", _sheet_texture)
	return material

func cell_of(texture: Texture2D) -> Color:
	if not _cells.has(texture):
		if _cells.size() >= ACROSS * ACROSS:
			return Color(0, 0, 0) # no more room: nothing is drawn
		var place := Vector2i(_cells.size() % ACROSS, _cells.size() / ACROSS) * (CELL + EDGE * 2) + Vector2i(EDGE, EDGE)
		var image := texture.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			image.convert(Image.FORMAT_RGBA8)
			if image.get_size() != Vector2i(CELL, CELL):
				image.resize(CELL, CELL)
			_sheet.blit_rect(image, Rect2i(0, 0, CELL, CELL), place)
			_sheet_texture.update(_sheet)
		var side := float(_sheet.get_width())
		_cells[texture] = Color(place.x / side, place.y / side, texture.get_width() * PIXEL, 0.0)
	return _cells[texture]
