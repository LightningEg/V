extends CanvasLayer
## Health bars over whoever is hurt (fighters, the hero, buildings), drawn in one go on the screen, so they stay sharp
## at any zoom and cost next to nothing. View only.
const ENEMY := Color("#e0584a")
const FRIEND := Color("#8fd07a")
const WALL := Color("#e2b85a")
const BACK := Color(0.05, 0.07, 0.06, 0.8)
const STONE := Color("#c3c0b4")
const OPEN := Color("#ffb347")
const SWORD := preload("res://assets/ui/icons/color/sword.svg")
var rows: Array = [] # [world point, 0..1, colour, width, and for a crust: how much of it is left 0..1, is it broken]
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
var _shell: Dictionary = {} # the Warden's: {most, left: plates still whole, open: 1..0 while it is broken}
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
		_shell = row.get("shell", {})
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
	if not _shell.is_empty():
		_draw_shell(box, see)
	for i in [1, 2, 3]: # quarters
		_paper.draw_rect(Rect2(box.position.x + wide * 0.25 * i - 1.0, box.position.y, 2.0, box.size.y), Color(0.05, 0.07, 0.06, 0.55 * _shown))
	_paper.draw_circle(Vector2(box.position.x - 14.0, box.get_center().y - 2.0), 17.0, Color(0.05, 0.07, 0.06, 0.9 * _shown))
	_paper.draw_texture_rect(SKULL, Rect2(box.position.x - 26.0, box.get_center().y - 14.0, 24.0, 24.0), false, Color("#ff9a86") * see)

const SHIELD := preload("res://assets/ui/icons/ui/shield.svg")
## A shield for each blow the shell still takes; while it is broken, how long that lasts.
func _draw_shell(box: Rect2, see: Color) -> void:
	var y := box.end.y + 8.0
	if float(_shell["open"]) > 0.0:
		var wide := box.size.x * clampf(float(_shell["open"]), 0.0, 1.0)
		_paper.draw_rect(Rect2(box.position.x - 2.0, y - 2.0, box.size.x + 4.0, 10.0), BACK * see)
		_paper.draw_rect(Rect2(box.position.x, y, wide, 6.0), Color("#ffb347") * see)
		return
	for i in int(_shell["most"]):
		var whole: bool = i < int(_shell["left"])
		_paper.draw_circle(Vector2(box.position.x + 12.0 + 28.0 * i, y + 12.0), 13.0, BACK * see)
		_paper.draw_texture_rect(SHIELD, Rect2(box.position.x + 2.0 + 28.0 * i, y + 2.0, 20.0, 20.0), false, (Color("#b8c6ce") if whole else Color(1, 1, 1, 0.22)) * see)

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
		if row.size() > 4: # stone: what is left of it over the health; broken: how long it stands open
			box.position.y -= 11.0
			_paper.draw_rect(box.grow(1.5), BACK)
			_paper.draw_rect(Rect2(box.position, Vector2(wide * clampf(row[4], 0.0, 1.0), 7.0)), OPEN if row[5] else STONE)
			_paper.draw_circle(box.position + Vector2(-9.0, 7.0), 12.0, BACK)
			_paper.draw_texture_rect(SWORD, Rect2(box.position + Vector2(-18.0, -2.0), Vector2(18.0, 18.0)), false)
