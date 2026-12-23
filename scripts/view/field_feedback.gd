extends Node3D
# Pure presentation, reusable labels. Never changes the simulation or save data.
# Floating values ("+6 wood", "Shelter built") are screen labels that follow a world point: 3D text drew
# with a dark fill under the GL Compatibility look pass, and screen text stays crisp at any zoom. They sit
# on the default canvas, so every HUD layer stays above them.
const POOL_SIZE:=10
const LIFE:=0.85
## A reward stays long enough to be read.
const REWARD:=1.6
const RISE_PX:=46.0
var labels: Array[Label]=[]
var remaining: Array[float]=[]
var lives: Array[float]=[]
var bases: Array[Vector3]=[]
var colors: Array[Color]=[]
var cursor:=0
func _ready() -> void:
	for i in range(POOL_SIZE):
		var label:=Label.new()
		label.add_theme_font_size_override("font_size",22)
		label.add_theme_constant_override("outline_size",7)
		label.add_theme_color_override("font_outline_color",Color(0.08,0.1,0.08,0.9))
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter=Control.MOUSE_FILTER_IGNORE
		label.hide()
		add_child(label)
		labels.append(label)
		remaining.append(0.0)
		lives.append(LIFE)
		bases.append(Vector3.ZERO)
		colors.append(Color.WHITE)
func show_value(value: String,at: Vector3,color: Color,life: float=LIFE) -> int:
	if labels.is_empty():
		return -1
	var slot:=cursor
	for i in range(POOL_SIZE):
		if remaining[i]<=0.0:
			slot=i
			break
	cursor=(slot+1)%POOL_SIZE
	var label:=labels[slot]
	bases[slot]=at+Vector3(0,1.55+float(slot%3)*0.16,0)
	colors[slot]=color
	remaining[slot]=life
	lives[slot]=life
	label.text=value
	if label.get_child_count()>0:
		(label.get_child(0) as TextureRect).hide()
	label.add_theme_color_override("font_color",color)
	label.modulate=Color.WHITE
	label.show()
	_place(slot)
	return slot
## The same with a picture of the good (or a heart) instead of its name.
func show_picture(value: String,art: Texture2D,at: Vector3,color: Color,tint: Color=Color.WHITE,life: float=LIFE) -> void:
	var slot:=show_value(value,at,color,life)
	if slot<0:
		return
	var icon:=_icon(slot)
	icon.texture=art
	icon.self_modulate=tint
	icon.show()
func _icon(slot: int) -> TextureRect:
	if labels[slot].get_child_count()>0:
		return labels[slot].get_child(0)
	var icon:=TextureRect.new()
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size=Vector2(30,30)
	icon.position=Vector2(-33,0)
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	labels[slot].add_child(icon)
	return icon
func _place(i: int) -> void:
	var label:=labels[i]
	var camera:=get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera==null or camera.is_position_behind(bases[i]):
		label.visible=false
		return
	var progress:=1.0-remaining[i]/lives[i]
	var point:=camera.unproject_position(bases[i])-Vector2(0,progress*RISE_PX)
	label.reset_size()
	label.position=point-Vector2(label.size.x*0.5,label.size.y)
func tick(delta: float) -> void:
	for i in range(labels.size()):
		if remaining[i]<=0.0:
			continue
		remaining[i]=maxf(0.0,remaining[i]-delta)
		var label:=labels[i]
		label.visible=remaining[i]>0.0
		if label.visible:
			_place(i)
			label.modulate.a=clampf(remaining[i]/0.25,0.0,1.0)
func clear() -> void:
	for i in range(labels.size()):
		remaining[i]=0.0
		labels[i].hide()
