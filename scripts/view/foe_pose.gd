extends SkeletonModifier3D
## The special moves of infected, on top of whatever clip runs below: rearing back and spitting, arms and foot up and
## down for a stomp, a hand on the sack. fighter_view.gd sets the wanted shape every frame; at rest it is off and costs
## nothing. View only.
## Bend of the back and of the head, radians forward (negative: back).
var bow := 0.0
var nod := 0.0
## 0..1: both arms out of the clip and up over the head; `down` 0..1 brings them to the ground in front.
var arms := 0.0
var down := 0.0
## 0..1: the right foot raised.
var leg := 0.0
## 0..1: the right hand holds the sack on the shoulder.
var haul := 0.0
var _bones: Dictionary = {}

func at_rest() -> bool:
	return absf(bow) < 0.004 and absf(nod) < 0.004 and arms < 0.004 and leg < 0.004 and haul < 0.004

func _bone(name: String) -> int:
	if not _bones.has(name):
		_bones[name] = get_skeleton().find_bone(name)
	return _bones[name]

func _tilt(skeleton: Skeleton3D, name: String, angle: float) -> void:
	var bone := _bone(name)
	skeleton.set_bone_pose_rotation(bone, Quaternion(Vector3.RIGHT, angle) * skeleton.get_bone_pose_rotation(bone))

func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if absf(bow) > 0.004:
		_tilt(skeleton, "spine", bow * 0.6)
		_tilt(skeleton, "chest", bow * 0.4)
	if absf(nod) > 0.004:
		_tilt(skeleton, "head", nod)
	if arms > 0.004:
		for side in [1.0, -1.0]:
			_arm(skeleton, side, Vector3(side * 0.42, 0.88, 0.1).slerp(Vector3(side * 0.3, -0.55, 0.78), down),
				Vector3(-side * 0.22, 0.95, 0.2).slerp(Vector3(-side * 0.05, -0.75, 0.66), down), arms)
	if haul > 0.004:
		_arm(skeleton, -1.0, Vector3(-0.72, -0.35, 0.6), Vector3(0.45, 0.85, -0.25), haul)
	if leg > 0.004:
		_tilt(skeleton, "upperleg.r", -1.15 * leg)
		_tilt(skeleton, "lowerleg.r", 1.25 * leg)

## Upper and lower arm along two ways given in the space of the chest.
func _arm(skeleton: Skeleton3D, side: float, upper: Vector3, lower: Vector3, weight: float) -> void:
	var tag := ".l" if side > 0.0 else ".r"
	var first := _bone("upperarm" + tag)
	var second := _bone("lowerarm" + tag)
	var rest_first := skeleton.get_bone_rest(first).basis.get_rotation_quaternion()
	var rest_second := rest_first * skeleton.get_bone_rest(second).basis.get_rotation_quaternion()
	var out := Vector3(side, 0, 0)
	var a := _to(out, upper) * rest_first
	var b := _to(out, lower) * rest_second
	skeleton.set_bone_pose_rotation(first, skeleton.get_bone_pose_rotation(first).slerp(a, weight))
	skeleton.set_bone_pose_rotation(second, skeleton.get_bone_pose_rotation(second).slerp(a.inverse() * b, weight))

static func _to(from: Vector3, way: Vector3) -> Quaternion:
	return Quaternion(from, way.normalized())
