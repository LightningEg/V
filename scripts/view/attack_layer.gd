extends SkeletonModifier3D
## The upper half of a figure on top of whatever its legs do: a blow, a shot, a tool swing, a flinch. So a fighter
## keeps running while the arms strike, and every blow starts from where the arms are now (no jumps between clips).
## The clip is stretched so that its striking moment falls exactly when the sim lands the hit. View only.
const HandTools := preload("res://scripts/view/look/hand_tools.gd")
const UPPER := ["spine", "chest", "head", "upperarm.l", "lowerarm.l", "hand.l", "upperarm.r", "lowerarm.r", "hand.r", "hand_r"]
## Clip -> where it strikes, where the raised pose begins, where the follow-through ends (seconds in the clip).
const BEATS := {
	"attack_melee": [0.3, 0.42, 0.86],
	"attack_ranged": [0.16, 0.3, 1.0],
	"gather_chop": [0.2, 0.55, 0.95],
	"gather_pick": [0.2, 0.62, 1.1],
}
const BLEND := 0.07
## A wind-up longer than this is a threat to be seen (infected), not a flick.
const LONG := 0.38
## Long weapons are held in both hands: the arms reach for the weapon instead of following a clip.
## A pose is [x, y, z of the right hand from the chest, how far the weapon points to the left and how far up
## (degrees), how far up the shaft the left hand is, the chest's turn, the bend of the back]. +Z is ahead.
##   carry  how it is walked with    wound  drawn back, reached after `draw` of the wind-up
##   hit    where the blow lands     after  the follow-through, held until `hold` of the recovery
const STANCES := {
	"spear": {"draw": 0.62, "hold": 0.3,
		"carry": [-0.24, -0.4, 0.14, 48.0, 32.0, 0.46, 0.0, 0.0],
		"wound": [-0.34, -0.14, -0.34, 8.0, 0.0, 0.5, -0.75, -0.1],
		"hit": [-0.06, -0.12, 0.56, 0.0, -4.0, 0.1, 0.55, 0.26],
		"after": [-0.08, -0.14, 0.46, 0.0, -3.0, 0.16, 0.4, 0.18]},
	"war_hammer": {"draw": 0.6, "hold": 0.45,
		"carry": [-0.24, -0.26, 0.24, 25.0, 118.0, -0.26, 0.0, 0.0],
		"wound": [-0.12, 0.46, 0.1, 8.0, 172.0, -0.26, -0.35, -0.32],
		"hit": [-0.02, -0.34, 0.52, 0.0, -38.0, -0.24, 0.25, 0.62],
		"after": [-0.02, -0.4, 0.5, 0.0, -44.0, -0.24, 0.2, 0.66]},
	"sniper": {"draw": 0.55, "hold": 0.4,
		"carry": [-0.22, -0.32, 0.18, 52.0, 24.0, 0.44, 0.0, 0.0],
		"wound": [-0.13, 0.06, 0.3, 0.0, 0.0, 0.4, -0.5, 0.06],
		"hit": [-0.13, 0.06, 0.3, 0.0, 0.0, 0.4, -0.5, 0.06],
		"after": [-0.13, 0.1, 0.16, 0.0, 13.0, 0.4, -0.6, -0.14]},
	"rifle": {"draw": 0.8, "hold": 0.4,
		"carry": [-0.2, -0.34, 0.2, 46.0, 14.0, 0.36, 0.0, 0.0],
		"wound": [-0.13, 0.06, 0.26, 0.0, 0.0, 0.34, -0.4, 0.05],
		"hit": [-0.13, 0.06, 0.26, 0.0, 0.0, 0.34, -0.4, 0.05],
		"after": [-0.13, 0.08, 0.16, 0.0, 9.0, 0.34, -0.5, -0.05]},
	"shotgun": {"draw": 0.8, "hold": 0.35,
		"carry": [-0.2, -0.34, 0.2, 46.0, 14.0, 0.32, 0.0, 0.0],
		"wound": [-0.14, -0.04, 0.24, 0.0, 0.0, 0.32, -0.4, 0.08],
		"hit": [-0.14, -0.04, 0.24, 0.0, 0.0, 0.32, -0.4, 0.08],
		"after": [-0.14, 0.02, 0.06, 0.0, 22.0, 0.32, -0.6, -0.12]},
	"launcher": {"draw": 0.8, "hold": 0.35,
		"carry": [-0.2, -0.34, 0.2, 46.0, 14.0, 0.36, 0.0, 0.0],
		"wound": [-0.14, -0.06, 0.24, 0.0, 26.0, 0.36, -0.4, -0.06],
		"hit": [-0.14, -0.06, 0.24, 0.0, 26.0, 0.36, -0.4, -0.06],
		"after": [-0.14, -0.02, 0.08, 0.0, 44.0, 0.36, -0.55, -0.16]},
}
const REACH_EASE := 8.0
## Standing for a picture (the Gear sheet): the weapon upright beside the hero, all of it to be seen.
const UPRIGHT := {
	"spear": [-0.36, -0.3, 0.2, 0.0, 86.0, 0.12, 0.0, 0.0],
	"sniper": [-0.24, -0.42, 0.24, 35.0, 74.0, 0.42, 0.0, 0.0],
	"rifle": [-0.2, -0.36, 0.24, 42.0, 62.0, 0.36, 0.0, 0.0],
	"shotgun": [-0.18, -0.34, 0.24, 48.0, 48.0, 0.32, 0.0, 0.0],
	"launcher": [-0.18, -0.34, 0.24, 48.0, 48.0, 0.36, 0.0, 0.0],
}
var for_picture := false
## The shooting clip aims 28 degrees to the side of where the feet point; half of what puts it straight.
const SQUARE_UP := 0.25
var player: AnimationPlayer
var _bones: Dictionary = {}   # name -> bone
var _tracks: Dictionary = {}  # clip -> [[bone, track], ...]
var _last: Dictionary = {}    # bone -> rotation shown last
var _from: Dictionary = {}
var _clip := ""
var _time := 0.0
var _windup := 0.1
var _recover := 0.4
var _stopped := -1.0          # seconds since the blow was broken off, -1 while it goes on
var _back := false            # the clip runs backward: a blow from the other side
var _twist := 0.0
var _flinch := 0.0
var _flinch_axis := Vector3.RIGHT
## Yaw of the upper body away from where the legs go (radians): running one way, fighting another.
var aim := 0.0:
	set(value):
		aim = value
		if absf(value) > 0.01:
			_wake()
## The long weapon in both hands ("" = none), how far the arms have taken it, and the pose shown last.
var stance := ""
var _grip := 0.0
var _held := PackedFloat32Array()
var _begun := PackedFloat32Array()
## Extra lean of the whole upper body, for heavy blows (degrees forward at the strike).
var lean := 0.0

func setup(animation_player: AnimationPlayer) -> void:
	player = animation_player
	active = false
	set_process(false)

func _bone(name: String) -> int:
	if not _bones.has(name):
		_bones[name] = get_skeleton().find_bone(name)
	return _bones[name]

func _tracks_of(clip: String) -> Array:
	if not _tracks.has(clip):
		var rows: Array = []
		var animation := player.get_animation(clip)
		for t in animation.get_track_count():
			if animation.track_get_type(t) != Animation.TYPE_ROTATION_3D:
				continue
			var name := str(animation.track_get_path(t)).get_slice(":", 1)
			if UPPER.has(name):
				rows.append([_bone(name), t])
		_tracks[clip] = rows
	return _tracks[clip]

## Strike `windup` seconds from now, then `recover` seconds back to normal.
func strike(clip: String, windup: float, recover: float, back: bool = false, twist: float = 0.0) -> void:
	if player == null or not player.has_animation(clip):
		return
	_from = _last.duplicate() if striking() else {}
	_begun = _held.duplicate()
	_clip = clip
	_time = 0.0
	_windup = maxf(windup, 0.05)
	_recover = maxf(recover, 0.12)
	_back = back
	_twist = twist
	_stopped = -1.0
	_wake()

## Broken off (a heavy hit, a dead mark): the arms sink back to the clip instead of striking the air.
func stop() -> void:
	if striking() and _stopped < 0.0:
		_stopped = 0.0

## Takes a long weapon in both hands, or (any other name) lets go of it.
func stand(weapon: String) -> void:
	var wanted := weapon if STANCES.has(weapon) else ""
	if stance == wanted:
		return
	stance = wanted
	_clip = ""
	_last = {}
	if stance != "":
		_held = PackedFloat32Array(STANCES[stance]["carry"])
		_begun = _held.duplicate()
		_grip = 0.0
		_wake()

func striking() -> bool:
	return _clip != ""

## Knocked by a hit coming along `direction` (in the figure's own space).
func flinch(direction: Vector3, strength: float = 1.0) -> void:
	_flinch = minf(1.4, strength)
	_flinch_axis = Vector3.UP.cross(direction).normalized() if direction.length_squared() > 0.001 else Vector3.RIGHT
	if not _flinch_axis.is_normalized():
		_flinch_axis = Vector3.RIGHT
	_wake()

func _wake() -> void:
	active = true
	set_process(true)

func _process(delta: float) -> void:
	_time += delta
	_flinch = maxf(0.0, _flinch - delta * 5.5)
	if _stopped >= 0.0:
		_stopped += delta
	_grip = minf(1.0, _grip + delta * REACH_EASE)
	if striking() and (_time >= _windup + _recover or _stopped >= 0.18):
		_clip = ""
		_last = {}
	if stance == "" and not striking() and _flinch <= 0.0 and absf(aim) <= 0.01:
		active = false
		set_process(false)

func _process_modification() -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	if stance != "":
		_held = _moment()
		_bend(skeleton, _held)
	elif striking():
		_pose(skeleton)
	if absf(aim) > 0.01:
		var half := Quaternion(Vector3.UP, aim * 0.5)
		for name in ["spine", "chest"]:
			skeleton.set_bone_pose_rotation(_bone(name), half * skeleton.get_bone_pose_rotation(_bone(name)))
	if _flinch > 0.0:
		var bone := _bone("spine")
		var bend := sin(clampf(_flinch, 0.0, 1.0) * PI * 0.85) * 0.55
		skeleton.set_bone_pose_rotation(bone, Quaternion(_flinch_axis, bend) * skeleton.get_bone_pose_rotation(bone))
	if stance != "":
		_take(skeleton, _held)

## Where the weapon is now: drawn back, brought down exactly at the end of the wind-up, then slowly home.
func _moment() -> PackedFloat32Array:
	var way: Dictionary = STANCES[stance]
	if for_picture:
		_grip = 1.0
		return PackedFloat32Array(UPRIGHT.get(stance, way["carry"]))
	if not striking():
		return PackedFloat32Array(way["carry"])
	if _time < _windup:
		var u := _time / _windup
		var draw: float = way["draw"]
		if u < draw:
			return _between(_begun, way["wound"], 1.0 - pow(1.0 - u / draw, 2.0))
		return _between(way["wound"], way["hit"], pow((u - draw) / (1.0 - draw), 1.7))
	var out := _time - _windup
	if out < 0.12:
		# A blow is stopped at once; a gun's kick swells first, so the flash is still at its muzzle.
		return _between(way["hit"], way["after"], smoothstep(0.0, 1.0, out / 0.12) if HandTools.GUNS.has(stance) else 1.0 - pow(1.0 - out / 0.12, 2.0))
	return _between(way["after"], way["carry"], smoothstep(float(way["hold"]), 1.0, (out - 0.12) / maxf(0.1, _recover - 0.12)))

static func _between(a, b, u: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(8)
	for i in 8:
		out[i] = lerpf(a[i], b[i], u)
	return out

## The back goes with the blow.
func _bend(skeleton: Skeleton3D, pose: PackedFloat32Array) -> void:
	var share := Quaternion(Vector3.UP, pose[6] * 0.5 * _grip) * Quaternion(Vector3.RIGHT, pose[7] * 0.5 * _grip)
	for name in ["spine", "chest"]:
		skeleton.set_bone_pose_rotation(_bone(name), share * skeleton.get_bone_pose_rotation(_bone(name)))

## Both arms reach for the weapon, which points where it should whatever the legs and the back do.
func _take(skeleton: Skeleton3D, pose: PackedFloat32Array) -> void:
	var chest := skeleton.get_bone_global_pose(_bone("chest"))
	var turn := Basis(Vector3.UP, aim)
	var side := Basis(Vector3.UP, aim + deg_to_rad(pose[3]))
	var up := deg_to_rad(pose[4])
	var way := side * Vector3(0.0, sin(up), cos(up))
	# The weapon's own axes: Y along it, Z on top (guns) or to the side (the hammer strikes with its X).
	var top := side * (Vector3.LEFT if stance == "war_hammer" else Vector3(0.0, cos(up), -sin(up)))
	var weapon := Basis(way.cross(top), way, top)
	var at := chest.origin + turn * Vector3(pose[0], pose[1], pose[2])
	var hand := _arm(skeleton, "r", chest, at)
	var grip := Basis.from_euler((HandTools.GUN_GRIP if HandTools.GUNS.has(stance) else HandTools.GRIP) * PI / 180.0)
	var socket := _bone("hand_r")
	skeleton.set_bone_pose_rotation(socket, skeleton.get_bone_pose_rotation(socket).slerp((hand.inverse() * weapon * grip.inverse()).get_rotation_quaternion(), _grip))
	_arm(skeleton, "l", chest, at + way * pose[5])

const PALM := 0.05
## Two bones reach for a point, the elbow down and out. Returns how the hand lies.
func _arm(skeleton: Skeleton3D, hand: String, chest: Transform3D, target: Vector3) -> Basis:
	var upper := _bone("upperarm." + hand)
	var lower := _bone("lowerarm." + hand)
	var wrist := _bone("wrist." + hand)
	var palm := _bone("hand." + hand)
	var from := chest * skeleton.get_bone_pose_position(upper)
	var one := skeleton.get_bone_pose_position(lower).length()
	var two := skeleton.get_bone_pose_position(wrist).length() + skeleton.get_bone_pose_position(palm).length() + PALM
	var to := target - from
	var far := clampf(to.length(), 0.16, one + two - 0.004)
	var way := to.normalized()
	var out := chest.basis * Vector3(-0.7 if hand == "r" else 0.7, -1.0, -0.35)
	out = (out - way * out.dot(way)).normalized()
	var near := clampf((one * one + far * far - two * two) / (2.0 * one * far), -1.0, 1.0)
	var elbow := way * one * near + out * one * sqrt(1.0 - near * near)
	var rest := chest.basis * Basis(skeleton.get_bone_rest(upper).basis)
	var first := Basis(Quaternion(rest.y.normalized(), elbow.normalized())) * rest
	rest = first * skeleton.get_bone_rest(lower).basis
	var second := Basis(Quaternion(rest.y.normalized(), (way * far - elbow).normalized())) * rest
	_turn_to(skeleton, upper, chest.basis.inverse() * first)
	_turn_to(skeleton, lower, first.inverse() * second)
	_turn_to(skeleton, wrist, skeleton.get_bone_rest(wrist).basis)
	_turn_to(skeleton, palm, skeleton.get_bone_rest(palm).basis)
	return second * skeleton.get_bone_rest(wrist).basis * skeleton.get_bone_rest(palm).basis

func _turn_to(skeleton: Skeleton3D, bone: int, wanted: Basis) -> void:
	skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(wanted.get_rotation_quaternion(), _grip))

func _pose(skeleton: Skeleton3D) -> void:
	var beat: Array = BEATS.get(_clip, [0.2, 0.4, 0.9])
	var raised: float = beat[0]
	var hit: float = beat[1]
	var done: float = beat[2]
	var at := 0.0
	var turn := 0.0 # -1 wound up, +1 followed through
	if _time < _windup:
		var u := _time / _windup
		at = lerpf(raised, hit, u * u) if not _back else lerpf(hit + 0.1, hit, u * u)
		if _windup > LONG and not _back: # a slow blow is still being drawn while it threatens, then comes down fast
			var late := clampf((u - 0.6) / 0.4, 0.0, 1.0)
			at = lerpf(raised * 0.45, raised, smoothstep(0.0, 0.6, u)) if late <= 0.0 else lerpf(raised, hit, late * late)
		turn = lerpf(-1.0, 0.1, u * u * u)
	else:
		# The follow-through is quick whatever the weapon, then the arms come down slowly.
		var v := clampf((_time - _windup) / _recover, 0.0, 1.0)
		var quick := 1.0 - pow(1.0 - minf(1.0, (_time - _windup) / 0.16), 2.0)
		if _back:
			at = lerpf(hit, raised - 0.02, quick)
		else:
			at = lerpf(hit, minf(done, hit + 0.12), quick) + maxf(0.0, done - hit - 0.12) * v * v
		turn = lerpf(0.1, 1.0, quick) * (1.0 - smoothstep(0.45, 1.0, v))
	var left := _windup + _recover - _time
	var weight := smoothstep(0.0, 1.0, clampf(_time / clampf(_windup * 0.4, BLEND, 0.26), 0.0, 1.0))
	var out := smoothstep(0.0, 1.0, clampf(left / maxf(0.12, _recover * 0.4), 0.0, 1.0))
	if _stopped >= 0.0:
		out *= 1.0 - smoothstep(0.0, 0.18, _stopped)
	var animation := player.get_animation(_clip)
	var spine := _bone("spine")
	var chest := _bone("chest")
	for row in _tracks_of(_clip):
		var bone: int = row[0]
		var under := skeleton.get_bone_pose_rotation(bone)
		var pose := animation.rotation_track_interpolate(row[1], clampf(at, 0.0, animation.length))
		if bone == spine or bone == chest:
			pose = Quaternion(Vector3.UP, _twist * turn * 0.5 + (SQUARE_UP if _clip == "attack_ranged" else 0.0)) * pose
			if lean != 0.0 and bone == spine:
				pose = Quaternion(Vector3.RIGHT, deg_to_rad(lean) * maxf(0.0, turn)) * pose
		var start: Quaternion = _from.get(bone, under)
		var shown := under.slerp(start.slerp(pose, weight), out)
		_last[bone] = shown
		skeleton.set_bone_pose_rotation(bone, shown)
