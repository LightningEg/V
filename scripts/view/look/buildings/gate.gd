extends RefCounted
## GATE: the ground of the passage. Posts, beam and the two open door leaves stand across the way of the wall it is
## part of, so wall_runs.gd draws them (it knows the neighbours).
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var stone: Color = [Pal.color("wood_dark"), Pal.color("concrete_light").darkened(0.25), Pal.color("concrete")][level - 1]
	k.block(Vector3(0, 0.03, 0), Vector3(size.x - 0.1, 0.06, size.y - 0.1), stone)
	return {"height": 2.4}
