extends Control
## A bottom sheet hosts a management view and keeps the world visible above it.
signal dismissed
signal segment_selected(index: int)

const Kit = preload("res://scripts/ui/kit.gd")
const ANIMATION_SECONDS := 0.15
const DRAG_THRESHOLD := 48.0
## Stage 2: the Map is the overview (no sheet); Army and Explore stay hosted behind ReleaseGate. The
## village stall is a section of the Trade sheet (routes_panel.stall_view).
const TITLE := {"faction": "People", "build": "Build", "routes": "Trade", "skills": "Skills", "facts": "Town", "trips": "Trips", "gear": "Gear", "army": "Army", "explore": "Explore"}
## These need the whole height: a half sheet cannot show a skill tree.
const TALL := ["skills"]

var frame: PanelContainer
var content: VBoxContainer
var title: Label
## The coloured head and its picture.
var band: PanelContainer
var badge: TextureRect
var expand_button: Button
var close_button: Button
## Room between the title and the buttons for what the open view counts (coins); cleared with every view.
var header_right: HBoxContainer
var segments: HBoxContainer
var world_hit_area: Control
var shade: ColorRect
var views: Dictionary = {}
var active_view := ""
var expanded := false
var _motion: Tween
var _drag_origin := 0.0
var _dragging := false
var _margins := Vector4.ZERO
var _bottom_inset := 0.0
## Empty state: when the hosted view has nothing to show, one plain line says why and what to do.
const EMPTY_HINTS := {
	"faction": "No one to manage yet.",
	"build": "Nothing to build here yet.",
	"routes": "No trade yet.",
	"facts": "Nothing to report yet.",
}
const PAUSED_HINT := "Paused. Tap Resume."
var paused_hint := false
var empty_hint: Label

## How much of the screen a sheet takes before it is pulled up.
const HALF := 0.62
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade = ColorRect.new()
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.1)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.hide()
	visibility_changed.connect(func(): _cover(expanded and shade.visible)) # hidden with everything else: the world is back
	world_hit_area = Control.new()
	add_child(world_hit_area)
	world_hit_area.gui_input.connect(_world_input)
	world_hit_area.hide()
	frame = PanelContainer.new()
	add_child(frame)
	# A frame that grew for a long text does not shrink by itself: measure again once the view settled.
	frame.minimum_size_changed.connect(func(): _refit.call_deferred())
	frame.add_theme_stylebox_override("panel", Kit.plate(12, Kit.LIP, Kit.PAPER, 22))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	frame.add_child(column)
	# The head wears the colour and the picture of its button in the bottom bar, so it is clear where you are.
	band = PanelContainer.new()
	band.mouse_filter = Control.MOUSE_FILTER_STOP
	band.gui_input.connect(_handle_input)
	column.add_child(band)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(header)
	badge = Kit.picture(header, Kit.texture("house"), 36)
	title = Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_STOP
	title.tooltip_text = "Drag up or down to resize"
	title.gui_input.connect(_handle_input)
	title.clip_text = true
	title.custom_minimum_size.x = 60
	Kit.head(title, 26, Color.WHITE)
	title.add_theme_constant_override("outline_size", 6)
	header.add_child(title)
	header_right = Kit.row(header, 6)
	header_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	expand_button = _header_button(header, "Expand", "taller")
	expand_button.pressed.connect(func():
		expanded = not expanded
		_layout(true))
	close_button = Kit.close_button(header, func(): dismissed.emit())
	segments = Kit.track(column)
	(segments.get_parent() as Control).hide()
	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(content)
	empty_hint = Label.new()
	empty_hint.name = "EmptyHint"
	empty_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_hint.add_theme_font_size_override("font_size", 17)
	empty_hint.add_theme_color_override("font_color", Kit.QUIET)
	empty_hint.hide()
	content.add_child(empty_hint)
	frame.hide()

func _header_button(header: Control, caption: String, picture: String) -> Button:
	var button := Button.new()
	button.tooltip_text = caption
	Kit.set_icon(button, Kit.texture(picture), 24)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.custom_minimum_size = Vector2(52,52)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	header.add_child(button)
	return button

func host(key: String, view: Control) -> void:
	view.reparent(content, false)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	views[key] = view

func set_segments(labels: Array, selected: int) -> void:
	for child in segments.get_children():
		segments.remove_child(child)
		child.queue_free()
	for index in range(labels.size()):
		var button := Button.new()
		button.text = str(labels[index])
		button.custom_minimum_size.y = 48
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_pressed = index == selected
		Kit.tab(button)
		button.pressed.connect(func(): segment_selected.emit(index))
		segments.add_child(button)
	segments.visible = not labels.is_empty()
	segments.get_parent().visible = segments.visible

func show_view(key: String, margins: Vector4, bottom_inset: float) -> void:
	var changed := key != active_view
	var resized := margins != _margins or bottom_inset != _bottom_inset
	_margins = margins
	_bottom_inset = bottom_inset
	if not changed:
		# A closing sheet (no view) keeps sliding out: re-laying it out here would kill that
		# tween and park an empty sheet on screen (seen when build mode hides the bottom bar).
		if resized and frame.visible and views.has(active_view):
			_layout(false)
		return
	_dragging = false
	active_view = key
	expanded = key in TALL
	shade.hide()
	Kit.clear(header_right)
	if not views.has(key):
		world_hit_area.hide()
		_animate_out()
		return
	title.text = str(TITLE.get(key, key.capitalize()))
	var own: Array = Kit.SECTION.get(key, Kit.SECTION["facts"])
	var skin := Kit.skin(own[0], (own[0] as Color).darkened(0.22), 16, 0, 5)
	skin.border_width_bottom = 4
	skin.content_margin_left = 10
	band.add_theme_stylebox_override("panel", skin)
	badge.texture = Kit.texture(own[1])
	title.add_theme_color_override("font_outline_color", (own[0] as Color).darkened(0.4))
	if not frame.visible:
		frame.position.y = size.y
	frame.show()
	world_hit_area.show()
	_layout(true)

func layout_changed() -> void:
	if frame.visible and views.has(active_view):
		_layout(false)

func _refit() -> void:
	var room := size.y - _margins.w - _bottom_inset - _margins.y
	if frame.visible and expanded and frame.size.y > room and frame.get_combined_minimum_size().y <= room:
		_layout(false)

## A sheet over the whole screen: the world behind it is not drawn at all until the sheet moves again.
const DARK := Color("#16241c")
var _covers := false
func _cover(on: bool) -> void:
	on = on and is_visible_in_tree()
	if on == _covers or not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	_covers = on
	get_viewport().disable_3d = on
	shade.color = DARK if on else Color(0, 0, 0, 0.1)

func _layout(animated: bool) -> void:
	_cover(false)
	if _motion != null:
		_motion.kill()
	expand_button.visible = active_view not in TALL
	expand_button.tooltip_text = "Collapse" if expanded else "Expand"
	Kit.set_icon(expand_button, Kit.texture("shorter" if expanded else "taller"), 24)
	var top := _margins.y
	var bottom := size.y - _margins.w - _bottom_inset
	var height := bottom - top if expanded else minf(size.y * HALF, bottom - top)
	frame.position.x = _margins.x
	frame.size = Vector2(size.x - _margins.x - _margins.z, height)
	var target_y := bottom - height
	world_hit_area.size = Vector2(size.x, maxf(0.0, target_y - world_hit_area.position.y))
	if animated:
		_motion = create_tween()
		_motion.tween_property(frame, "position:y", target_y, ANIMATION_SECONDS)
		_motion.tween_callback(_cover.bind(expanded))
	else:
		frame.position.y = target_y
	shade.visible = expanded
	if not animated:
		_cover(expanded)

func _animate_out() -> void:
	_cover(false)
	if _motion != null:
		_motion.kill()
	if not frame.visible:
		return
	_motion = create_tween()
	_motion.tween_property(frame, "position:y", size.y, ANIMATION_SECONDS)
	_motion.tween_callback(frame.hide)

func _world_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		dismissed.emit()

func _handle_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_drag_origin = event.global_position.y
		_dragging = true
	elif _dragging:
		_dragging = false
		var delta: float = event.global_position.y - _drag_origin
		if delta >= DRAG_THRESHOLD and (not expanded or active_view in TALL):
			dismissed.emit()
		elif absf(delta) >= DRAG_THRESHOLD:
			expanded = delta < 0.0
			_layout(true)

func _process(_delta: float) -> void:
	if empty_hint == null or not frame.visible:
		return
	var view: Control = views.get(active_view)
	var empty := view == null or not view.visible
	empty_hint.visible = empty
	if empty:
		empty_hint.text = PAUSED_HINT if paused_hint else str(EMPTY_HINTS.get(active_view, "Nothing here yet."))
