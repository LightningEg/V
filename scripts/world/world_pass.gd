extends Node3D
## The pass on the screen: rocks, the gate that opens when the Warden falls, the two holes, and the Warden's shell. No
## rule lives here (scripts/sim/sim_warden.gd).
const Look = preload("res://scripts/view/look/pass_look.gd")
const FoeLook = preload("res://scripts/view/look/foe_look.gd")
const Valley = preload("res://scripts/core/valley.gd")
const STONE := Color("#8d9aa2")
const OPENS := 1.8
## How far the wings swing.
const SWING := 1.75
var world
var _wings: Array = []
var _holes: Array = []
## 0 shut .. 1 open.
var _open := 0.0
var _view = null
var _shell_on := true

func setup(owner_world) -> void:
	world = owner_world
	name = "WorldPass"

## Anew after a load.
func reset() -> void:
	for child in get_children():
		child.free()
	_wings = []
	_holes = []
	_view = null
	_shell_on = true
	var s: Vector2i = world.settlement.land.pass_at()
	position = Valley.section_center(s)
	rotation.y = 0.0 if position.z > 0.0 else PI # the way out is always at the edge of the land
	Look.rocks(self)
	for side in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(side * Look.WIDE, 0, Look.GATE)
		hinge.rotation.y = 0.0 if side < 0.0 else PI
		add_child(hinge)
		_wings.append([hinge, hinge.rotation.y, -side])
		Look.wing(hinge)
	for at in world.sim.warden.holes(Vector3.ZERO):
		var hole := Look.hole(self)
		hole.position = at.rotated(Vector3.UP, rotation.y)
		_holes.append(hole)
	_open = 1.0 if world.sim.warden.is_open() else 0.0
	_turn()
	refresh()

func refresh() -> void:
	visible = world.settlement.is_revealed(world.settlement.land.pass_at())
	for hole in _holes:
		hole.visible = not world.sim.warden.is_open()

func _turn() -> void:
	for row in _wings:
		row[0].rotation.y = row[1] + row[2] * SWING * smoothstep(0.0, 1.0, _open)

func frame(delta: float) -> void:
	if not visible:
		return
	if world.sim.warden.is_open() and _open < 1.0:
		_open = minf(1.0, _open + delta / OPENS)
		_turn()
	if world.sim.warden.boss == null:
		return
	if _view == null or not is_instance_valid(_view):
		_view = world.combat.view_of(world.sim.warden.boss)
		_shell_on = true
		if _view == null:
			return
	if _view.figure != null and _shell_on != world.sim.warden.whole():
		_shell_on = not _shell_on
		FoeLook.shell(_view.figure, _shell_on)

func apply_event(event: Dictionary) -> bool:
	match str(event["type"]):
		"shell_cracked":
			world.combat.fx.chips(event["position"] + Vector3(0, 2.2, 0), STONE, 12, 0.14, 3.0, 0.7)
			world.sound.feedback("step", event["position"])
			world.camera_kick(0.05)
		"shell_broken":
			for i in 6:
				world.combat.fx.chips(event["position"] + Vector3(sin(i * 1.05) * 0.9, 1.2 + 0.3 * i, cos(i * 1.05) * 0.9), STONE, 12, 0.22, 4.0, 1.0)
			world.sound.feedback("boom", event["position"])
			world.camera_kick(0.14)
			world.hud.toast.push("Its shell is broken: now!", "⚔", "shell")
		"shell_whole":
			world.combat.fx.chips(event["position"] + Vector3(0, 1.6, 0), STONE, 14, 0.16, 1.4, 0.8)
			world.sound.feedback("step", event["position"])
		"pass_open":
			refresh()
			world.combat.refresh_nest_views()
			world.hud.toast.push_urgent("The Warden fell. The pass is open", "★")
			world.sound.feedback("won_boss")
			world._save_soon()
		_:
			return false
	return true
