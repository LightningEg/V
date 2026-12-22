extends RefCounted
## WALL: one strong post with a cap. The stretches between neighbouring posts, gates and towers are drawn together by
## wall_runs.gd, so a row of walls reads as one line.
##  L1 a palisade of logs.  L2 brick with a stone cap.  L3 concrete and steel.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const HEIGHT := [1.35, 1.6, 1.85]
const BRICK := Color("#9c5440")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, _size: Vector2) -> Dictionary:
	var h: float = HEIGHT[level - 1]
	match level:
		1:
			for p in [Vector2(-0.2, -0.12), Vector2(0.2, -0.12), Vector2(-0.2, 0.16), Vector2(0.2, 0.16)]:
				var tall: float = h + 0.18 - absf(p.x + p.y) * 0.4
				k.post(Vector3(p.x, 0, p.y), 0.17, tall, Pal.color("wood").darkened(0.1 * absf(p.x - p.y)))
				k.cylinder(Transform3D(Basis(), Vector3(p.x, tall + 0.12, p.y)), 0.17, 0.02, 0.24, Pal.color("wood_light"), 6)
			k.block(Vector3(0, h * 0.62, 0), Vector3(0.82, 0.12, 0.72), Pal.color("wood_dark"))
		2:
			k.block(Vector3(0, h * 0.5, 0), Vector3(0.76, h, 0.76), BRICK)
			k.block(Vector3(0, 0.12, 0), Vector3(0.88, 0.24, 0.88), Pal.color("concrete_light").darkened(0.2))
			k.block(Vector3(0, h + 0.07, 0), Vector3(0.92, 0.14, 0.92), Pal.color("concrete_light").darkened(0.1))
			k.block(Vector3(0, h + 0.2, 0), Vector3(0.5, 0.14, 0.5), Pal.color("concrete_light"))
		_:
			k.block(Vector3(0, h * 0.5, 0), Vector3(0.8, h, 0.8), Pal.color("concrete"))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					k.block(Vector3(sx * 0.38, h * 0.5, sz * 0.38), Vector3(0.14, h + 0.1, 0.14), Pal.color("storage_bluegrey").darkened(0.2))
			k.block(Vector3(0, h + 0.1, 0), Vector3(0.94, 0.14, 0.94), Pal.color("storage_bluegrey"))
	return {"height": h + 0.3}
