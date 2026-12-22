extends RefCounted
## Phone-size pass (Phase 2.5 WO-22): every button is at least 48 px tall and every text at least 15 px,
## applied to the whole UI tree after layout changes. A helper, not a theme, so existing panels keep their look.
const MIN_BUTTON_HEIGHT := 48.0
const MIN_FONT := 15

## `text_scale` (M2-10: 1.0, 1.15 or 1.3) scales every UI text once from its own base size (kept in the node's
## "base_font" meta, so applying again never compounds); nothing falls below MIN_FONT.
## `seen_only` leaves out what is hidden now.
static func apply(node: Node, text_scale: float = 1.0, seen_only: bool = false) -> void:
	if seen_only and (node is CanvasItem or node is CanvasLayer) and not node.visible:
		return
	if node is Button:
		var b := node as Button
		if b.custom_minimum_size.y < MIN_BUTTON_HEIGHT:
			b.custom_minimum_size.y = MIN_BUTTON_HEIGHT
		_scale_font(b, text_scale)
	elif node is Label:
		_scale_font(node as Label, text_scale)
	for child in node.get_children():
		apply(child, text_scale, seen_only)

static func _scale_font(control: Control, text_scale: float) -> void:
	if not control.has_meta("base_font"):
		control.set_meta("base_font", control.get_theme_font_size("font_size"))
	var size := maxi(MIN_FONT, roundi(float(control.get_meta("base_font")) * text_scale))
	if control.get_theme_font_size("font_size") != size:
		control.add_theme_font_size_override("font_size", size)

## WCAG contrast ratio of two colours (M2-10: chips need at least 4.5).
static func luminance(c: Color) -> float:
	var parts: Array = []
	for v in [c.r, c.g, c.b]:
		parts.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * float(parts[0]) + 0.7152 * float(parts[1]) + 0.0722 * float(parts[2])

static func contrast(a: Color, b: Color) -> float:
	var la := luminance(a)
	var lb := luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

## Counts what is still too small (for tests): [buttons below 48 px, labels below 15 px].
static func audit(node: Node) -> Array:
	var counts := [0, 0]
	if node is Button and (node as Button).custom_minimum_size.y < MIN_BUTTON_HEIGHT:
		counts[0] += 1
	elif node is Label and (node as Label).get_theme_font_size("font_size") < MIN_FONT:
		counts[1] += 1
	for child in node.get_children():
		var sub := audit(child)
		counts[0] += int(sub[0])
		counts[1] += int(sub[1])
	return counts
