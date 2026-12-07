extends Node3D
# Pure presentation, reusable labels. Never changes the simulation or save data.
const POOL_SIZE:=10
const LIFE:=0.85
var labels: Array[Label3D]=[]
var remaining: Array[float]=[]
var bases: Array[Vector3]=[]
var colors: Array[Color]=[]
var cursor:=0
func _ready() -> void:
	for i in range(POOL_SIZE):
		var label:=Label3D.new()
		label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size=48
		label.outline_size=10
		label.pixel_size=0.010
		label.no_depth_test=true
		label.hide()
		add_child(label)
		labels.append(label)
		remaining.append(0.0)
		bases.append(Vector3.ZERO)
		colors.append(Color.WHITE)
func show_value(value: String,at: Vector3,color: Color) -> void:
	if labels.is_empty():
		return
	var slot:=cursor
	for i in range(POOL_SIZE):
		if remaining[i]<=0.0:
			slot=i
			break
	cursor=(slot+1)%POOL_SIZE
	var label:=labels[slot]
	bases[slot]=at+Vector3(0,1.55+float(slot%3)*0.16,0)
	colors[slot]=color
	remaining[slot]=LIFE
	label.text=value
	label.global_position=bases[slot]
	label.modulate=color
	label.show()
func tick(delta: float) -> void:
	for i in range(labels.size()):
		if remaining[i]<=0.0:
			continue
		remaining[i]=maxf(0.0,remaining[i]-delta)
		var label:=labels[i]
		label.visible=remaining[i]>0.0
		if label.visible:
			var progress:=1.0-remaining[i]/LIFE
			label.global_position=bases[i]+Vector3(0,progress*0.9,0)
			var color:=colors[i]
			color.a=clampf(remaining[i]/0.25,0.0,1.0)
			label.modulate=color
func clear() -> void:
	for i in range(labels.size()):
		remaining[i]=0.0
		labels[i].hide()
