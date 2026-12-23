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

## A boss has one wide bar under the chips and the mini map: {name, left, top}. {}: no boss.
const BOSS := Color("#d8483a")
var _name := ""
var _boss_left := 1.0
var _trail := 1.0  # what was just lost stays bright for a moment
var _top := 0.0
var _shown := 0.0  # 0..1, comes and goes softly
var _font: Font
const SKULL := preload("res://assets/ui/icons/ui/skull.svg")

func show_boss(row: Dictionary, delta: float) -> void:
	if row.is_empty() and _shown <= 0.0:
		return
	if not row.is_empty():
		if _shown <= 0.0:
			_top = row["top"]
			_trail = row["left"]
		_name = row["name"]
		_boss_left = row["left"]
		_top = lerpf(_top, row["top"], 1.0 - exp(-delta * 10.0))
	elif _boss_left < 0.05:
		_boss_left = 0.0
	_trail = maxf(_boss_left, _trail - delta * 0.35)
	_shown = move_toward(_shown, 0.0 if row.is_empty() else 1.0, delta * (1.6 if row.is_empty() else 4.0))
	_paper.queue_redraw()

func boss_shown() -> bool:
	return _shown > 0.0

func _draw_boss() -> void:
	if _font == null:
		_font = _paper.get_theme_default_font()
	var screen := _paper.size.x
	var wide := minf(screen - 96.0, 420.0)
	var box := Rect2((screen - wide) * 0.5 + 14.0, _top + 20.0, wide, 13.0)
	var see := Color(1, 1, 1, _shown)
	_paper.draw_string_outline(_font, Vector2(box.position.x + 4.0, _top + 14.0), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0.05, 0.07, 0.06, 0.9 * _shown))
	_paper.draw_string(_font, Vector2(box.position.x + 4.0, _top + 14.0), _name, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#ffd9c4") * see)
	_paper.draw_rect(box.grow(3.0), BACK * see)
	_paper.draw_rect(Rect2(box.position, Vector2(wide * clampf(_trail, 0.0, 1.0), box.size.y)), Color("#ffd9a0") * see)
	_paper.draw_rect(Rect2(box.position, Vector2(wide * clampf(_boss_left, 0.0, 1.0), box.size.y)), BOSS * see)
	_paper.draw_rect(Rect2(box.position, Vector2(wide * clampf(_boss_left, 0.0, 1.0), 4.0)), Color(1, 1, 1, 0.18 * _shown))
	for i in [1, 2, 3]: # quarters
		_paper.draw_rect(Rect2(box.position.x + wide * 0.25 * i - 1.0, box.position.y, 2.0, box.size.y), Color(0.05, 0.07, 0.06, 0.55 * _shown))
	_paper.draw_circle(Vector2(box.position.x - 14.0, box.get_center().y - 2.0), 17.0, Color(0.05, 0.07, 0.06, 0.9 * _shown))
	_paper.draw_texture_rect(SKULL, Rect2(box.position.x - 26.0, box.get_center().y - 14.0, 24.0, 24.0), false, Color("#ff9a86") * see)

## Marks at the edge for attackers off the picture, and the dark moment between falling and waking at HQ.
const EdgeMarks := preload("res://scripts/world/edge_marks.gd")
var marks := EdgeMarks.new()
var _dark := 0.0
func show_dark(value: float) -> void:
	if value != _dark:
		_dark = value
		_paper.queue_redraw()

var _had := false
func show_rows(list: Array, view: Camera3D, always: bool = false) -> void:
	rows = list
	camera = view
	if not rows.is_empty() or _had or always:
		_paper.queue_redraw()
	_had = not rows.is_empty() or always

func _draw_bars() -> void:
	_draw_rows()
	if _dark > 0.0:
		_paper.draw_rect(Rect2(Vector2.ZERO, _paper.size), Color(0.02, 0.03, 0.03, _dark))
	if _shown > 0.0:
		_draw_boss()
	marks.draw(_paper)

func _draw_rows() -> void:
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
