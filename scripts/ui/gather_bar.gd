extends VBoxContainer
## What the hero picks up outside: three buttons at the right edge, always in sight, one tap each (owner, 2026-12-27: "a
## button where I can toggle what i dont want to mistakengly gather"; 2026-12-28, when it lay behind an axe: "I want a
## toggle where I can basically limit what I can gather"). Struck through: he walks past it. His people are not asked.
signal switched(kind: String, on: bool)
const Kit = preload("res://scripts/ui/kit.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
const SIDE := Vector2(54, 54)
var buttons: Dictionary = {}
var _seen: Variant = null

func _init() -> void:
	name = "GatherBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	var plain := Kit.key(Kit.CARD, Kit.LIP, 14, 4)
	var off := Kit.key(Color(Kit.PAPER, 0.8), Color(Kit.LIP, 0.6), 14, 4)
	for kind in HeroWork.GATHERS:
		var b := Button.new()
		b.name = "Gather_" + kind
		b.toggle_mode = true
		b.button_pressed = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = SIDE
		for state in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, plain)
		for state in ["normal", "hover"]:
			b.add_theme_stylebox_override(state, off)
		var art := Kit.picture(b, Kit.good_texture(kind), 34)
		art.position = (SIDE - Vector2(34, 34)) * 0.5 - Vector2(0, 2)
		art.size = Vector2(34, 34)
		var line := Control.new()
		line.name = "Struck"
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		line.draw.connect(func():
			line.draw_line(line.size * 0.2, line.size * 0.76, Color.WHITE, 8.0, true)
			line.draw_line(line.size * 0.2, line.size * 0.76, Kit.BAD, 4.0, true))
		b.set_meta("art", art)
		b.set_meta("struck", line)
		b.pressed.connect(func(): switched.emit(kind, b.button_pressed))
		add_child(b)
		buttons[kind] = b
	refresh({})

func refresh(leaves: Dictionary) -> void:
	if leaves.keys() == _seen:
		return
	_seen = leaves.keys()
	for kind in buttons:
		var on: bool = not leaves.has(kind)
		var b: Button = buttons[kind]
		b.set_pressed_no_signal(on)
		b.get_meta("art").modulate.a = 1.0 if on else 0.4
		b.get_meta("struck").visible = not on
		b.tooltip_text = "You gather %s" % Kit.words(kind).to_lower() if on else "You leave %s" % Kit.words(kind).to_lower()
