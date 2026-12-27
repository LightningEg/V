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
const INK := Color("#17403a")
const BUBBLE_PIXEL := 0.011
var _labels: Array = []
var _refresh := 0.0
var _turn := 0
var _textures: Dictionary = {}

func _ready() -> void:
	# A rebuilt opted-in sign (after a load) gets its bubble on the next frame, not up to 1.5 s later.
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if node is Label3D and node.is_in_group("look_bubble_labels"):
		_refresh = 0.0

func _process(delta: float) -> void:
	_refresh -= delta
	if _refresh <= 0.0:
		_refresh = 1.5
		# Only the world's own fixed words (WOOD, SCRAP, FOOD, DEPOSIT, INFECTED...): building names,
		# construction labels and region names keep working as before.
		_labels = []
		var world := get_parent()
		for child in world.get_children():
			if child is Label3D:
				_labels.append(child)
		# Nested signs that opt in (Stage 0: the valley nest signs), on Relaxed only; elsewhere
		# they keep their words.
		var relaxed: bool = world.get("sim") != null and str(world.sim.difficulty) == "relaxed"
		for child in get_tree().get_nodes_in_group("look_bubble_labels"):
			if not (child is Label3D) or _labels.has(child):
				continue
			if relaxed:
				_labels.append(child)
			else:
				_restore(child as Label3D)
	# A quarter of them in each frame, all of them after a new look round.
	_turn = (_turn + 1) % 4
	var all := _refresh == 1.5
	for i in range(0 if all else _turn, _labels.size(), 1 if all else 4):
		var node = _labels[i]
		# Check before casting: a rebuilt sign (nest views after a load) may already be freed.
		if not is_instance_valid(node):
			continue
		var label := node as Label3D
		if label == null or label.is_queued_for_deletion():
			continue
		if label.modulate.a > 0.0 or label.outline_modulate.a > 0.0:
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
			bubble.texture = _texture(icon, label.get_meta("tint", INK))
			label.add_child(bubble)
		if bubble.visible != label.visible:
			bubble.visible = label.visible

func _restore(label: Label3D) -> void:
	label.modulate.a = 1.0
	label.outline_modulate.a = 1.0
	var bubble := label.get_node_or_null("LookBubble") as Sprite3D
	if bubble:
		bubble.visible = false

var _icons: Dictionary = {} # text -> icon
func _icon_for(text: String) -> String:
	if not _icons.has(text):
		if _icons.size() > 200:
			_icons.clear()
		_icons[text] = _find_icon(text)
	return _icons[text]

func _find_icon(text: String) -> String:
	var t := text.to_upper()
	for word in ICONS:
		if t.contains(word):
			return ICONS[word]
	return ""

func _texture(icon: String, tint: Color) -> Texture2D:
	var key := icon + tint.to_html()
	if not _textures.has(key):
		_textures[key] = UiTheme.bubble(icon, tint)
	return _textures[key]
