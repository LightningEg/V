extends RefCounted
## Phone-size pass (Phase 2.5 WO-22): every button is at least 48 px tall and every text at least 15 px,
## applied to the whole UI tree after layout changes. A helper, not a theme, so existing panels keep their look.
const MIN_BUTTON_HEIGHT := 48.0
const MIN_FONT := 15

static func apply(node: Node) -> void:
	if node is Button:
		var b := node as Button
		if b.custom_minimum_size.y < MIN_BUTTON_HEIGHT:
			b.custom_minimum_size.y = MIN_BUTTON_HEIGHT
		if b.get_theme_font_size("font_size") < MIN_FONT:
			b.add_theme_font_size_override("font_size", MIN_FONT)
	elif node is Label:
		var l := node as Label
		if l.get_theme_font_size("font_size") < MIN_FONT:
			l.add_theme_font_size_override("font_size", MIN_FONT)
	for child in node.get_children():
		apply(child)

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
