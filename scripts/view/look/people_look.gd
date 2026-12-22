extends RefCounted
## People look: tools in hands, idle variety and small effects, all driven by the clip being played.
## Hooks (actor_model.gd):
##   in create(), after view.play("idle"):   PeopleLook.setup(view, kind)
##   in play(), right after `clip = name`:   PeopleLook.on_clip(self, name)
## A fighter carries its weapon in the hand all the time: view.set_meta("weapon", "machete") and refresh(view).
const Tools := preload("res://scripts/view/look/hand_tools.gd")
const Runtime := preload("res://scripts/view/look/people_runtime.gd")
const AttackLayer := preload("res://scripts/view/attack_layer.gd")
const CLIP_TOOL := {
	"gather_chop": "axe", "gather_pick": "pick", "build": "hammer", "operate": "wrench",
	"attack_melee": "crowbar", "attack_ranged": "rifle",
}
const SOCKET := "hand_r"

static func setup(view: Node3D, kind: String) -> void:
	if view.get_node_or_null("LookRuntime") != null:
		return
	var rt := Runtime.new()
	rt.name = "LookRuntime"
	rt.infected = kind.begins_with("shambler")
	view.add_child(rt)

static func on_clip(view: Node3D, name: String) -> void:
	var tool: String = CLIP_TOOL.get(name, "")
	if view.has_meta("weapon") and (not CLIP_TOOL.has(name) or name.begins_with("attack")) and not name in ["knocked_out", "sleep"]:
		tool = str(Tools.WEAPON.get(str(view.get_meta("weapon")), view.get_meta("weapon")))
	var rt := view.get_node_or_null("LookRuntime")
	if rt and rt.infected:
		tool = ""
	_hold(view, tool)
	# The hero takes long weapons in both hands (a guard's gun stays in one: there are many of them).
	if (AttackLayer.STANCES.has(tool) or view._layer != null) and not view.is_in_group("crowd_figures") and view.arms() != null:
		view.arms().stand(tool)
	if rt:
		rt.clip_changed(name)

static func refresh(view: Node3D) -> void:
	on_clip(view, str(view.get("clip")))

static func _hold(view: Node3D, tool: String) -> void:
	var skeleton: Skeleton3D = view.skeleton_of()
	if skeleton == null or skeleton.find_bone(SOCKET) < 0:
		return
	var holder := skeleton.get_node_or_null("LookHand") as BoneAttachment3D
	if holder == null:
		holder = BoneAttachment3D.new()
		holder.name = "LookHand"
		holder.bone_name = SOCKET
		skeleton.add_child(holder)
	var current := holder.get_child(0) if holder.get_child_count() > 0 else null
	if current and current.name == "Tool_" + tool:
		return
	for child in holder.get_children():
		holder.remove_child(child)
		child.queue_free()
	if tool.is_empty():
		return
	var t := Tools.make(tool)
	t.rotation_degrees = Tools.GUN_GRIP if Tools.GUNS.has(tool) else Tools.GRIP
	t.position = Tools.GRIP_OFFSET
	holder.add_child(t)
	if view.has_method("shade"):
		view.shade(t)
