extends Node
## Replaces the world's floating CAPS words (WOOD, FOOD, SCRAP, DEPOSIT, "INFECTED / OPTIONAL FIGHT")
## with small round icon bubbles. The text is hidden; a bubble shows only where the old label
## was visible AND it names a resource or danger. DEPOSIT gets no bubble (the crate pile says it).
## Add a word → icon pair to ICONS to cover a new label.
const UiTheme := preload("res://scripts/view/look/ui_theme.gd")
const ICONS := {
	"WOOD": "tree-pine", "FOOD": "apple", "SCRAP": "cog", "WATER": "droplet",
	"INFECTED": "biohazard", "NEST": "biohazard", "BLOCKED": "triangle-alert", "WAITING": "hourglass",
}
const BUBBLE_PIXEL := 0.011
var _labels: Array = []
var _refresh := 0.0
var _textures: Dictionary = {}

func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 1.5
		# Only the world's own fixed words (WOOD, SCRAP, FOOD, DEPOSIT, INFECTED...): building names,
		# construction labels, region names and the +gain pop keep working as before.
		_labels = []
		var world := get_parent()
		var gain = world.get("_gain_label")
		for child in world.get_children():
			if child is Label3D and child != gain:
				_labels.append(child)
	for node in _labels:
		var label := node as Label3D
		if label == null or not is_instance_valid(label):
			continue
		label.modulate.a = 0.0
		label.outline_modulate.a = 0.0
		var icon := _icon_for(label.text)
		var bubble := label.get_node_or_null("LookBubble") as Sprite3D
		if icon.is_empty():
			if bubble:
				bubble.visible = false
			continue
		if bubble == null:
			bubble = Sprite3D.new()
			bubble.name = "LookBubble"
			bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			bubble.no_depth_test = true
			bubble.pixel_size = BUBBLE_PIXEL
			bubble.render_priority = 10
			bubble.texture = _texture(icon)
			label.add_child(bubble)
		bubble.visible = label.visible

func _icon_for(text: String) -> String:
	var t := text.to_upper()
	for word in ICONS:
		if t.contains(word):
			return ICONS[word]
	return ""

func _texture(icon: String) -> Texture2D:
	if not _textures.has(icon):
		_textures[icon] = UiTheme.bubble(icon)
	return _textures[icon]
