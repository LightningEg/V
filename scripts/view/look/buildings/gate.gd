extends RefCounted
## GATE: the ground of the passage. Posts, beam and the two open door leaves stand across the way of the wall it is
## part of, so wall_runs.gd draws them (it knows the neighbours).
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	Round.pad(k, size - Vector2(0.1, 0.1), 0.05, 0.3, Round.paint(["#94815f", "#a59c8d", "#a9aeb0"][level - 1]))
	return {"height": 2.4}
