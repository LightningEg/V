extends Node
## Per-figure helper (added by PeopleLook.setup): idle variety and small effects. View only.
const Fx := preload("res://scripts/view/look/fx.gd")
var infected := false
var _clip := ""
var _idle_timer := 0.0
var _dust_timer := 0.0
var _last_pos := 0.0

## Only these clips have something to do here; the others cost nothing.
const BUSY := {"run": true, "carry_run": true, "gather_chop": true, "gather_pick": true, "build": true}
var _awake := true
func awake(on: bool) -> void:
	_awake = on
	set_process(on and (BUSY.has(_clip) or (_clip.begins_with("idle") and not infected)))

func clip_changed(name: String) -> void:
	_clip = name
	awake(_awake)
	_idle_timer = randf_range(5.0, 11.0)
	if name == "hit" and _awake:
		Fx.puff(_world(), _figure().global_position + Vector3(0, 0.9 * _figure().scale_factor, 0), Fx.HIT, 7, 0.06, 1.0, 0.35)

func _process(delta: float) -> void:
	var view: Node3D = _figure()
	if view == null or view.get("player") == null:
		return
	var player: AnimationPlayer = view.get("player")
	if not BUSY.has(_clip):
		_idle_timer -= delta
		if _idle_timer <= 0.0:
			_idle_timer = randf_range(6.0, 12.0)
			var alt := "idle_2" if player.current_animation == "idle" else "idle"
			if player.has_animation(alt):
				player.play(alt, 0.35)
	elif _clip.ends_with("run"):
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = 0.28
			Fx.puff(_world(), view.global_position + Vector3(0, 0.05, 0), Fx.DUST, 3, 0.05, 0.35, 0.45)
	else:
		var pos := player.current_animation_position
		if pos < _last_pos:
			var colour := Fx.CHIPS_WOOD if _clip == "gather_chop" else (Fx.CHIPS_STONE if _clip == "gather_pick" else Fx.DUST)
			var forward: Vector3 = -view.global_transform.basis.z * 0.35 * float(view.scale_factor)
			Fx.puff(_world(), view.global_position + forward + Vector3(0, 0.25 * float(view.scale_factor), 0), colour, 5, 0.04, 0.9, 0.4)
			var person = view.get_parent().get("sim")
			if person != null and str(person.get("gather_node")) != "":
				get_tree().call_group("resource_view", "hit", str(person.gather_node))
		_last_pos = pos

func _figure():
	return get_parent()

func _world() -> Node:
	var w := get_tree().current_scene if get_tree() else null
	return w if w else get_parent().get_parent()
