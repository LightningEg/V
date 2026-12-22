extends CanvasLayer
## Health bars over whoever is hurt (fighters, the hero, buildings), drawn in one go on the screen, so they stay sharp
## at any zoom and cost next to nothing. View only.
const ENEMY := Color("#e0584a")
const FRIEND := Color("#8fd07a")
const WALL := Color("#e2b85a")
const BACK := Color(0.05, 0.07, 0.06, 0.8)
var rows: Array = [] # [world point, 0..1, colour, width]
var _paper: Control
var camera: Camera3D

func _init() -> void:
	layer = 0

func _ready() -> void:
	_paper = Control.new()
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_paper)
	_paper.draw.connect(_draw_bars)

var _had := false
func show_rows(list: Array, view: Camera3D) -> void:
	rows = list
	camera = view
	if not rows.is_empty() or _had:
		_paper.queue_redraw()
	_had = not rows.is_empty()

func _draw_bars() -> void:
	if camera == null:
		return
	for row in rows:
		if camera.is_position_behind(row[0]):
			continue
		var p := camera.unproject_position(row[0])
		var wide: float = row[3]
		var box := Rect2(p.x - wide * 0.5, p.y - 4.0, wide, 7.0)
		_paper.draw_rect(box.grow(1.5), BACK)
		_paper.draw_rect(Rect2(box.position, Vector2(wide * clampf(row[1], 0.0, 1.0), 7.0)), row[2])
