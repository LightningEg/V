extends Node
## Figures nobody can see stand still: off the screen, or inside a house. An animated figure costs the same whether
## it is seen or not, and a town under attack has up to ninety. View only.
const ActorModel := preload("res://scripts/view/actor_model.gd")
## How far outside the picture a figure already moves again (metres), so none is caught standing.
const MARGIN := 2.5
## Every figure is looked at once in this many frames.
const SHARE := 6
var _turn := 0

func _process(_delta: float) -> void:
	look(false)

## `all`: every figure now (fixtures, a jump of the camera).
func look(all: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var planes := camera.get_frustum()
	var figures := get_tree().get_nodes_in_group(ActorModel.CROWD)
	_turn = (_turn + 1) % SHARE
	for i in range(0 if all else _turn, figures.size(), 1 if all else SHARE):
		var figure: ActorModel = figures[i]
		figure.set_awake(figure.is_visible_in_tree() and _in_sight(planes, figure.global_position))

static func _in_sight(planes: Array[Plane], at: Vector3) -> bool:
	for plane in planes:
		if plane.distance_to(at) > MARGIN:
			return false
	return true
