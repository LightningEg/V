extends RefCounted
## Project Outpost palette (ASSET_BRIEF §2.1/§2.2) for code-drawn world geometry.
## Mirrors assets/materials/palette.json: base colours plus the derived shades used by the 3D assets
## (_dk = x0.80, _dk2 = x0.64, _lt = +18 % toward white). `snap()` maps any world colour onto the palette
## while keeping its hue family, so placeholder geometry sits in the same world as the models.
## Set ENABLED=false to see the old colours (one switch, no other code changes).
const ENABLED := true

const BASE := {
	"olive_dark": "#4A5638", "olive": "#6B7B4B", "sage": "#8A9A5B", "leaf": "#7E9A4E",
	"wood_dark": "#5C3D26", "wood": "#8B5E3C", "wood_light": "#A9774F", "rust": "#B5562B", "rust_light": "#C9733A",
	"concrete_dark": "#5E5E5A", "concrete": "#8C8C86", "concrete_light": "#B4B2A9", "cream": "#E8DFC8",
	"water": "#4E8FA3", "snow": "#F2F4F5", "lamp_yellow": "#F2C14E", "blight_purple": "#8E3FD1",
	"blight_glow": "#C77DFF", "storage_bluegrey": "#5F7482", "housing_red": "#A8463A", "military_olive": "#5B6B3A",
	"ink": "#2B2B28",
	## M4: winter ground tint for code-drawn terrain (olive ~45 % toward snow); palette.json cell 25.
	"winter_ground": "#A3AD93",
}
const FAMILIES := {
	"green": ["olive_dark", "olive", "sage", "leaf", "military_olive"],
	"brown": ["wood_dark", "wood", "wood_light"],
	"orange": ["rust", "rust_light", "wood_light"],
	"grey": ["concrete_dark", "concrete", "concrete_light", "ink"],
	"blue": ["storage_bluegrey", "water"],
	"red": ["housing_red", "rust"],
	"yellow": ["lamp_yellow", "cream", "wood_light"],
	"light": ["cream", "concrete_light", "snow"],
	"purple": ["blight_purple", "blight_glow"],
}
static var _family_colors: Dictionary = {}
static var _cache: Dictionary = {}

static func color(name: String) -> Color:
	var parts := name.rsplit("_", true, 1)
	if parts.size() == 2 and parts[1] in ["dk", "dk2", "lt"] and BASE.has(parts[0]):
		return shade(Color(BASE[parts[0]]), parts[1])
	return Color(BASE[name])

static func shade(c: Color, level: String) -> Color:
	match level:
		"dk": return Color(c.r * 0.80, c.g * 0.80, c.b * 0.80, c.a)
		"dk2": return Color(c.r * 0.64, c.g * 0.64, c.b * 0.64, c.a)
		"lt": return Color(c.r + (1.0 - c.r) * 0.18, c.g + (1.0 - c.g) * 0.18, c.b + (1.0 - c.b) * 0.18, c.a)
	return c

static func _family(c: Color) -> String:
	var h := c.h * 360.0
	if c.s < 0.13:
		return "light" if c.v > 0.86 else "grey"
	if h >= 255.0 and h < 320.0:
		return "purple"
	if h >= 170.0 and h < 255.0:
		return "blue"
	if h >= 65.0 and h < 170.0:
		return "green"
	if h >= 42.0:
		return "yellow" if c.v > 0.72 else "green"
	if h >= 18.0:
		if c.v > 0.84 and c.s < 0.45:
			return "light"
		return "orange" if c.s > 0.5 and c.v > 0.6 else "brown"
	return "red" if c.s > 0.35 else "brown"

static func _candidates(family: String) -> Array:
	if not _family_colors.has(family):
		var out: Array = []
		for base_name in FAMILIES[family]:
			var base := Color(BASE[base_name])
			for level in ["", "dk", "dk2", "lt"]:
				if level != "" and base_name in ["lamp_yellow", "blight_glow"]:
					continue
				out.append(shade(base, level) if level != "" else base)
		_family_colors[family] = out
	return _family_colors[family]

## Nearest palette colour (base or shade) within the colour's hue family; alpha is preserved.
static func snap(c: Color) -> Color:
	if not ENABLED:
		return c
	var key := c.to_rgba32()
	if _cache.has(key):
		return _cache[key]
	var best: Color = c
	var best_d: float = INF
	for item in _candidates(_family(c)):
		var p: Color = item
		var rm: float = (c.r + p.r) * 0.5
		var d: float = (2.0 + rm) * pow(c.r - p.r, 2) + 4.0 * pow(c.g - p.g, 2) + (3.0 - rm) * pow(c.b - p.b, 2)
		if d < best_d:
			best_d = d
			best = p
	var out: Color = Color(best.r, best.g, best.b, c.a)
	_cache[key] = out
	return out
