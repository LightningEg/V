extends PanelContainer
## What the hero picks up outside, one switch each (owner, 2026-12-27: "a button where I can toggle what i dont want to
## mistakengly gather"). Lit: he gathers it. His people are not asked.
signal switched(kind: String, on: bool)
const Kit = preload("res://scripts/ui/kit.gd")
const HeroWork = preload("res://scripts/sim/sim_hero_work.gd")
var buttons: Dictionary = {}

func _init() -> void:
	name = "GatherBar"
	add_theme_stylebox_override("panel", Kit.plate(8, Kit.LIP, Kit.PAPER, 16))
	var column := Kit.column(self, 4)
	Kit.label(column, "You gather", 15, Kit.QUIET)
	var row := Kit.row(column, 6)
	for kind in HeroWork.GATHERS:
		var b := Kit.tile(row, Kit.good_texture(kind), Kit.words(kind), true, func(): _tap(kind))
		b.name = "Gather_" + kind
		b.custom_minimum_size = Vector2(80, 70)
		buttons[kind] = b
	hide()

func _tap(kind: String) -> void:
	switched.emit(kind, buttons[kind].button_pressed)

func refresh(leaves: Dictionary) -> void:
	for kind in buttons:
		var on: bool = not leaves.has(kind)
		buttons[kind].set_pressed_no_signal(on)
		buttons[kind].get_child(0).modulate.a = 1.0 if on else 0.4
