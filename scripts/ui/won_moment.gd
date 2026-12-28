extends Control
## The big wave is beaten (owner, 2026-12-23: "Do all"): one large picture, what it paid, coins that fly into the
## storage tile, a warm light. No words. It lies under all the buttons, takes no taps and is over in a moment.
const Kit = preload("res://scripts/ui/kit.gd")
const Skills = preload("res://scripts/ui/skills_panel.gd")
const SECONDS := 1.9
const COINS := 10
## A page lies over the screen: it waits so long for it to close, then it is old news.
const PATIENCE := 20.0
const CREAM := Color("#fff2cb")
const GOLD := Color("#f0cd6a")
const DARK := Color("#16241c")
const RADIUS := 58.0
## Where the coins go: gives a point on the screen.
var purse: Callable
## True while a page or a sheet covers the screen.
var covered: Callable
var _waited := 0.0
## The coins are in.
signal landed
var _age := INF
var _face: Texture2D
var _boss := false
var _text := ""
var _goods: Array = [] # [picture, "+3"]
var _in := false

func _init() -> void:
	name = "WonMoment"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	hide()

## `things`: [picture, words] of what else they left.
func play(coins: int, boss: String, goods: Dictionary, things: Array = []) -> void:
	_boss = boss != ""
	_face = Kit.enemy_texture(boss) if _boss else Kit.texture("swords")
	_text = "+%d" % coins if coins > 0 else ""
	_goods = (things.map(func(t): return [t[0], "+%d" % int(t[2])]) + goods.keys().map(func(good): return [Kit.good_texture(str(good)), "+%d" % int(goods[good])])).slice(0, 4)
	_age = 0.0
	_waited = 0.0
	_in = coins <= 0
	show()
	set_process(true)

func playing() -> bool:
	return _age < SECONDS

func stop() -> void:
	_age = INF
	hide()
	set_process(false)

func _process(delta: float) -> void:
	if _age == 0.0 and covered.is_valid() and covered.call():
		_waited += delta
		if _waited > PATIENCE:
			stop()
		return
	_age += minf(delta, 0.05) # one slow frame does not swallow it
	if not _in and _age >= 1.25:
		_in = true
		landed.emit()
	if _age >= SECONDS:
		stop()
	queue_redraw()

func _draw() -> void:
	if not playing() or _age <= 0.0:
		return
	var c := Vector2(size.x * 0.5, size.y * 0.36)
	var gone := clampf((_age - 1.55) / 0.35, 0.0, 1.0)
	var shown := clampf(_age / 0.12, 0.0, 1.0) * (1.0 - gone)
	# The light: over everything for a blink, then only behind the picture.
	var blink := maxf(0.0, 1.0 - _age / 0.45)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.82, 0.45, 0.42 * blink * blink))
	_light(c, lerpf(120.0, 210.0, minf(1.0, _age * 3.0)), Color(1.0, 0.8, 0.42, 0.6 * shown))
	# Two rings run outwards, as on the skill page.
	for i in 2 if _boss else 1:
		var t := clampf((_age - 0.08 - 0.22 * i) / 0.6, 0.0, 1.0)
		if t > 0.0 and t < 1.0:
			draw_circle(c, lerpf(RADIUS, 170.0, sqrt(t)), Color(CREAM, 1.0 - t), false, 5.0 * (1.0 - t) + 1.0, true)
	for k in 12:
		var t := clampf((_age - 0.05) / 0.55, 0.0, 1.0)
		if t < 1.0:
			_light(c + Vector2.from_angle(TAU * k / 12.0 + 0.2) * lerpf(RADIUS, 150.0, sqrt(t)), 9.0, Color(CREAM, 1.0 - t))
	# The picture jumps in.
	var grow := _pop(_age)
	var r := RADIUS * grow
	draw_circle(c, r + 5.0 * grow, Color(GOLD, shown), true, -1.0, true)
	draw_circle(c, r, Color(DARK, shown), true, -1.0, true)
	var half := r * (0.8 if _boss else 0.62)
	draw_texture_rect(_face, Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0), false, Color(Color.WHITE if _boss else GOLD, shown))
	var below := c.y + RADIUS + 14.0
	if _text != "":
		below += _line(Vector2(c.x, below), [[null, _text]], 46, _pop(_age - 0.12), shown) + 6.0
	if not _goods.is_empty():
		_line(Vector2(c.x, below), _goods, 34, _pop(_age - 0.3), shown)
	_draw_coins(c)

## Pictures with their numbers beside each other round the middle. A row without a picture shows a coin.
func _line(top: Vector2, row: Array, font_size: int, grow: float, shown: float) -> float:
	var font := get_theme_font("font", "Label")
	var side := font_size * 1.1
	var wide := 0.0
	for part in row:
		wide += side + 6.0 + font.get_string_size(part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 18.0
	var middle := top + Vector2(0, side * 0.5)
	draw_set_transform(middle, 0.0, Vector2.ONE * grow)
	var x := -(wide - 18.0) * 0.5
	for part in row:
		if part[0] == null:
			_coin(Vector2(x + side * 0.5, 0), side * 0.44, shown)
		else:
			draw_circle(Vector2(x + side * 0.5, 0), side * 0.62, Color(DARK, 0.75 * shown), true, -1.0, true)
			draw_texture_rect(part[0], Rect2(x, -side * 0.5, side, side), false, Color(1, 1, 1, shown))
		x += side + 6.0
		var at := Vector2(x, font.get_ascent(font_size) * 0.5 - font.get_descent(font_size) * 0.5 + 2.0)
		draw_string_outline(font, at, part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 10, Color(0.08, 0.1, 0.08, 0.9 * shown))
		draw_string(font, at, part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(GOLD if part[0] == null else CREAM, shown))
		x += font.get_string_size(part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 18.0
	draw_set_transform(Vector2.ZERO)
	return side

## They jump out of the picture, hang for a blink and are pulled into the storage tile, one after the other.
func _draw_coins(c: Vector2) -> void:
	if _text == "":
		return
	var goal: Vector2 = purse.call() if purse.is_valid() else Vector2(size.x - 36.0, size.y - 130.0)
	for i in COINS:
		var way := Vector2.from_angle(lerpf(-1.12, 0.12, float(i) / (COINS - 1)) * PI) # over the picture, never over the number
		var out := clampf((_age - 0.15) / 0.3, 0.0, 1.0)
		if out <= 0.0:
			continue
		var from := c + way * (RADIUS + 46.0 * sqrt(out))
		var pull := clampf((_age - 0.6 - 0.035 * i) / 0.5, 0.0, 1.0)
		if pull >= 1.0:
			continue
		var bend := Vector2(goal.x - 30.0 + 8.0 * i, lerpf(from.y, goal.y, 0.25))
		var eased := pull * pull
		_coin(from.lerp(bend, eased).lerp(bend.lerp(goal, eased), eased), lerpf(11.0, 8.0, eased), 1.0)

func _coin(at: Vector2, radius: float, shown: float) -> void:
	draw_circle(at, radius + 1.5, Color("#7a5520", shown), true, -1.0, true)
	draw_circle(at, radius, Color(GOLD, shown), true, -1.0, true)
	draw_circle(at, radius * 0.66, Color("#c99632", shown), false, maxf(1.5, radius * 0.16), true)

## 0 -> a little too large -> 1.
static func _pop(age: float) -> float:
	var t := clampf(age / 0.28, 0.0, 1.0)
	return sin(t * PI * 0.72) / sin(PI * 0.72) if t < 1.0 else 1.0

func _light(c: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(Skills._halo(), Rect2(c - Vector2(radius, radius), Vector2(radius, radius) * 2.0), false, color)
