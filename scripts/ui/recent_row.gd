extends HBoxContainer
## The last few kinds you built, as pictures: one tap and it is placed again, without looking for its card.
const Art = preload("res://scripts/ui/art.gd")
signal picked(kind: String)
const Kit = preload("res://scripts/ui/kit.gd")
const MOST := 6
var _shown: Array = []

func _init() -> void:
	name = "Recent"
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()

func show_kinds(kinds: Array, now: String = "") -> void:
	visible = not kinds.is_empty()
	if [kinds, now] == _shown:
		return
	_shown = [kinds.duplicate(), now]
	Kit.clear(self)
	for kind in kinds:
		var b := Kit.button(self, "", func(): picked.emit(kind), false, Art.of("res://assets/ui/thumbs/%s.png" % kind), 60)
		b.name = "Again_" + kind
		b.tooltip_text = Kit.words(kind)
		b.custom_minimum_size.y = 56
		b.add_theme_constant_override("icon_max_width", 44)
		for state in ["normal", "hover"]:
			b.add_theme_stylebox_override(state, Kit.skin(Kit.PICKED if kind == now else Kit.CARD, Kit.PICKED_EDGE if kind == now else Kit.CARD_EDGE, 10, 3 if kind == now else 1, 4))

## What was used last comes first; after a load, what was built last.
static func kinds_of(town, used: Array, shown: Callable) -> Array:
	var out: Array = []
	var rows: Array = town.buildings + town.sites
	rows.reverse()
	for kind in used + rows.map(func(b): return b["kind"]):
		if out.size() < MOST and not out.has(kind) and shown.call(kind) and town.has_blueprint(kind) and ResourceLoader.exists("res://assets/ui/thumbs/%s.png" % kind):
			out.append(kind)
	return out
