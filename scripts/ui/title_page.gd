extends CanvasLayer
## The first page (owner, 2026-12-24: "a better logo, a better main page"): your own town behind it, the logo, and three
## buttons: Continue, New town, Settings. The town stands still until you go in. It counts as an open card, so nothing
## below it takes a touch and the back key closes the settings first.
signal go
signal new_town
signal sound
signal display
signal text
signal help
const Kit = preload("res://scripts/ui/kit.gd")
const AskCard = preload("res://scripts/ui/ask_card.gd")
const SafeArea = preload("res://scripts/ui/safe_area.gd")
const TouchSizes = preload("res://scripts/ui/touch_sizes.gd")
const LOGO := "res://assets/ui/logo/outpost_logo.svg"
const DARK := Color("#12302b")
const WIDTH := 330.0
## Where the camera looks from, and how far it wanders (m).
const PITCH := 40.0
const AWAY := 23.0
const DRIFT := 2.6
var world
var logo: TextureRect
var home: VBoxContainer
var settings: VBoxContainer
var _time := 0.0
var _early := 0
var _lines := {}

func _init(owner_world, saved: bool) -> void:
	world = owner_world
	layer = 6
	name = "TitlePage"
	add_to_group(AskCard.GROUP)
	var shade := TextureRect.new()
	shade.name = "Shade"
	shade.add_to_group("blocks_joystick")
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.texture = _dusk()
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	logo = TextureRect.new()
	logo.name = "Logo"
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(logo)
	home = _column()
	if saved:
		_big(home, "Continue", go, true).name = "Continue"
		_line(home, summary(world.sim))
		_big(home, "New town", new_town).name = "NewTown"
	else:
		_big(home, "Start", go, true).name = "Continue"
	var open := _big(home, "Settings", Signal())
	open.name = "Settings"
	open.pressed.connect(func(): _show(settings))
	settings = _column()
	for row in [["sound", sound], ["display", display], ["text", text]]:
		_lines[row[0]] = _big(settings, "", row[1])
	_big(settings, "Help", help)
	_big(settings, "Back", Signal(), true).pressed.connect(back)
	_show(home)

## Dark above for the logo and below for the buttons, clear in the middle where the town is.
static func _dusk() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 0.52, 0.78, 1.0])
	g.colors = PackedColorArray([Color(DARK, 0.82), Color(DARK, 0.18), Color(DARK, 0.0), Color(DARK, 0.6), Color(DARK, 0.92)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_to = Vector2(0, 1)
	t.width = 4
	t.height = 256
	return t

static func summary(sim) -> String:
	return "Day %d · %d people" % [int(sim.clock.day_index()) + 1, int(sim.faction.living_count())]

func _column() -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 12)
	c.alignment = BoxContainer.ALIGNMENT_END
	add_child(c)
	return c

func _big(parent: Control, caption: String, told: Signal, main: bool = false) -> Button:
	var b := Kit.button(parent, caption, func():
		if not told.is_null() and Time.get_ticks_msec() > _early:
			told.emit()
			refresh(), main)
	b.custom_minimum_size = Vector2(WIDTH, 64)
	b.add_theme_font_size_override("font_size", 23 if main else 20)
	return b

func _line(parent: Control, caption: String) -> void:
	var l := Kit.label(parent, caption, 18, Kit.CREAM)
	Kit.over_world(l)
	l.name = "Summary"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _show(page: Control) -> void:
	home.visible = page == home
	settings.visible = page == settings
	refresh()

## The settings say what the menu in the game says.
func refresh() -> void:
	for key in _lines:
		_lines[key].text = str(world.hud.get(key + "_button").text).get_slice(" · ", 0)
	TouchSizes.apply(self, world.text_scale())

func back() -> void:
	if settings.visible:
		_show(home)

func _ready() -> void:
	_early = Time.get_ticks_msec() + 350
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var full := get_viewport().get_visible_rect().size
	var m := SafeArea.margins(get_viewport())
	var wide := minf(full.x - m.x - m.z - 40.0, 420.0)
	logo.size = Vector2(wide, minf(wide * 700.0 / 900.0, full.y * 0.38))
	logo.position = Vector2((full.x - wide) / 2.0, m.y + full.y * 0.05)
	for c in [home, settings]:
		c.size = Vector2(minf(WIDTH, wide), full.y * 0.5)
		c.position = Vector2((full.x - c.size.x) / 2.0, full.y * 0.5 - m.w - full.y * 0.05)

func _process(delta: float) -> void:
	_time += delta

## Called after the camera took its place.
func aim(camera: Camera3D) -> void:
	camera.rotation_degrees = Vector3(-PITCH, 0, 0)
	var at: Vector3 = world.settlement.HQ + Vector3(sin(_time * 0.13) * DRIFT, 0, -7.0 + sin(_time * 0.09) * DRIFT * 0.4)
	camera.position = at + camera.basis.z * AWAY
