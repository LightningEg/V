extends Control
## U2 state bar: one coloured segment per state share (working, waiting, ...). Facts only.
const COLORS := {"working": Color("#7fb069"), "waiting_input": Color("#e0b44c"), "output_full": Color("#d98c4a"), "no_operator": Color("#c0584a"), "stock_reached": Color("#6f93b5")}
const ORDER := ["working", "waiting_input", "output_full", "no_operator", "stock_reached"]
var shares: Dictionary = {}
var order: Array = ORDER
var colors: Dictionary = COLORS

func _init() -> void:
	custom_minimum_size = Vector2(0, 16)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

## shares: state -> 0..1 (any scale; it is normalised). Empty = no bar. `new_order` and `new_colors` let the
## same bar show other splits (the wood split).
func set_shares(value: Dictionary, new_order: Array = ORDER, new_colors: Dictionary = COLORS) -> void:
	shares = value.duplicate()
	order = new_order
	colors = new_colors
	visible = not segments().is_empty()
	queue_redraw()

## [{state, share}] for the states that take time, in a fixed order.
func segments() -> Array:
	var total := 0.0
	for key in order:
		total += maxf(0.0, float(shares.get(key, 0.0)))
	var out: Array = []
	if total <= 0.0:
		return out
	for key in order:
		var part := maxf(0.0, float(shares.get(key, 0.0))) / total
		if part >= 0.005:
			out.append({"state": key, "share": part})
	return out

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.09, 0.07, 0.9))
	var x := 0.0
	for seg in segments():
		var w := size.x * float(seg["share"])
		draw_rect(Rect2(x, 0.0, w, size.y), colors[seg["state"]])
		x += w
