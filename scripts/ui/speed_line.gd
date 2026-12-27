extends Label
## A line with the pictures a second (owner, 2026-12-27: "fps drops heavily"): only the phone it is played on can tell
## what is slow there. Menu -> Settings -> Speed line. View only; costs nothing when it is off.
const Kit := preload("res://scripts/ui/kit.gd")
const EVERY := 1.0
var _world
var _time := 0.0
var _frames := 0
var _longest := 0.0
var _game := 0.0
var _draw := 0.0

func bind(world) -> void:
	_world = world
	name = "SpeedLine"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_color_override("font_outline_color", Color("#2b2f36"))
	add_theme_constant_override("outline_size", 6)
	show_line(false)

func show_line(on: bool) -> void:
	visible = on
	set_process(on)
	_forget()
	text = "Measuring" if on else ""
	if is_inside_tree():
		RenderingServer.viewport_set_measure_render_time(get_tree().root.get_viewport_rid(), on)

func _forget() -> void:
	_time = 0.0
	_frames = 0
	_longest = 0.0
	_game = 0.0
	_draw = 0.0

func _process(delta: float) -> void:
	_time += delta
	_frames += 1
	_longest = maxf(_longest, delta)
	_game += Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var view := get_tree().root.get_viewport_rid()
	# What the graphics chip takes is not told by every phone (0 then).
	_draw += RenderingServer.viewport_get_measured_render_time_cpu(view) + RenderingServer.viewport_get_measured_render_time_gpu(view)
	if _time < EVERY:
		return
	text = line(_frames / _time, 1.0 / _longest, _game / _frames * 1000.0, _draw / _frames, _world.get_node_or_null("FramePacer"), _world.settlement.buildings.size(), _world.sim.workers.size())
	_forget()

static func line(fps: float, low: float, game: float, draw: float, pacer: Node, buildings: int, people: int) -> String:
	var picture := ""
	if pacer != null and pacer.on:
		picture = " · picture %d%%%s%s" % [roundi(pacer.scale * 100.0), ", plain" if pacer.plain else "", ", held at %d" % pacer.goal if pacer.goal < pacer.GOAL else ""]
	return "%d FPS, lowest %d · game %.1f ms · drawing %.1f ms\n%d buildings, %d people%s" % [roundi(fps), roundi(low), game, draw, buildings, people, picture]
