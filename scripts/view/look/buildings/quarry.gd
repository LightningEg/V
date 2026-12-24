extends RefCounted
## QUARRY: round grey rocks with grass on top, sawn blocks in front, a crane with a big wheel that turns.
##  L1 a small cut and a tripod.  L2 more rock and a mast crane.  L3 a taller one, a cart on rails and a lamp.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")

static func build(k: MeshKit, _glow: MeshKit, _panes: MeshKit, level: int, size: Vector2) -> Dictionary:
	var rock := Round.paint("#8f8c88")
	var cut := Round.paint("#d8cdb4")
	var grass := Round.paint("#7fae4e")
	var wood := Round.paint("#b57f4c")
	var iron := Round.paint("#565d66")
	var rope := Round.paint("#e0cf9c")
	var hz := size.y * 0.5
	Round.pad(k, size - Vector2(0.06, 0.06), 0.1, 0.55, Round.paint("#b09a74"))
	var up := 0.28 * (level - 1)
	for row in [[-1.05, -1.1, 0.66, 0.58, 1.5 + up, 1.0], [0.05, -1.25, 0.7, 0.46, 1.15 + up, 4.0], [1.15, -1.2, 0.55, 0.5, 0.7 + up, 7.0], [-1.3, 0.05, 0.42, 0.62, 0.8 + up * 0.5, 2.5]]:
		_rock(k, Vector3(row[0], 0.04, row[1]), Vector2(row[2], row[3]), row[4], rock.darkened(0.05 * fmod(row[5], 3.0)), grass, row[5])
	# steps where stone was sawn out, blocks ready to go
	Round.block(k, Vector3(-0.35, 0.48, -0.55), Vector3(1.15, 0.86, 0.6), 0.08, cut.darkened(0.08))
	Round.block(k, Vector3(0.38, 0.3, -0.42), Vector3(0.7, 0.5, 0.62), 0.08, cut)
	for row in [[-1.2, 0.3, 1.2, 0.1], [-0.62, 0.3, 1.32, -0.08], [-0.92, 0.72, 1.26, 0.25]]:
		if level > 1 or row[1] < 0.5:
			Round.block(k, Vector3(row[0], row[1], row[2]), Vector3(0.52, 0.4, 0.46), 0.06, cut.lightened(0.05), row[3])
	for i in 5:
		Things.ball(k, Vector3(0.1 + 0.27 * i, 0.12, 0.5 + 0.2 * sin(i * 2.0)), 0.1 + 0.03 * (i % 2), rock.lightened(0.05 * (i % 3)), 6, 4)
	# the crane
	var info := {"work": Vector3(-0.45, 0.55, 0.62)}
	var wheel := MeshKit.new()
	wheel.grounded = false
	var foot := Vector3(1.15, 0.05, 0.62)
	var high: float = [1.85, 2.3, 2.75][level - 1]
	var hook := Vector3(0.0, high - 0.1, 0.15)
	if level == 1:
		for a in [0.3, 2.4, 4.5]:
			Round.beam(k, Vector3(0.45 + cos(a) * 0.75, 0.05, 0.2 + sin(a) * 0.65), Vector3(0.45, high, 0.2), 0.06, wood, 7)
		hook = Vector3(0.45, high - 0.05, 0.2)
		foot = Vector3(1.0, 0.0, 0.0)
	else:
		Round.beam(k, foot, foot + Vector3(0, high, 0), 0.1, wood, 8)
		Round.beam(k, foot + Vector3(0.25, high - 0.35, 0.1), hook + Vector3(0, 0.12, 0), 0.08, wood, 8)
		Round.beam(k, foot + Vector3(0, high * 0.55, 0), foot.lerp(hook, 0.5) + Vector3(0, high * 0.46, 0), 0.05, wood, 6)
		for sx in [-0.5, 0.4]:
			Round.beam(k, foot + Vector3(sx, 0, -0.3), foot + Vector3(0, high * 0.45, 0), 0.05, wood.darkened(0.15), 6)
	Round.beam(k, hook, Vector3(hook.x, 1.15 if level == 1 else 1.42, hook.z), 0.022, rope, 5)
	Round.block(k, Vector3(hook.x, 0.98 if level == 1 else 1.25, hook.z), Vector3(0.44, 0.32, 0.38), 0.05, cut.lightened(0.05), 0.3)
	Round.bar(k, Vector3(hook.x, 0.8 if level == 1 else 1.07, hook.z), Vector3(hook.x, 1.17 if level == 1 else 1.44, hook.z), 0.05, iron)
	var r: float = [0.34, 0.52, 0.6][level - 1]
	var hub := foot + Vector3(0.12, 0.72 if level == 1 else 0.8, 0.42)
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		Round.beam(wheel, Vector3(cos(a), sin(a), 0) * r, Vector3(cos(b), sin(b), 0) * r, 0.05, wood.lightened(0.1), 6)
		if i % 2 == 0:
			Round.beam(wheel, Vector3.ZERO, Vector3(cos(a), sin(a), 0) * r, 0.035, wood, 5)
	Things.ball(wheel, Vector3.ZERO, 0.09, iron, 8, 4)
	for sx in [-0.22, 0.22]:
		Round.beam(k, Vector3(hub.x + sx, 0.05, hub.z - 0.1), hub - Vector3(0, 0, 0.1), 0.05, wood.darkened(0.2), 6)
	info["spin"] = {"kit": wheel, "at": hub, "axis": Vector3(0, 0, 1), "speed": [1.6, 1.0, 0.9][level - 1]}
	if level >= 3:
		for sz in [1.42, 1.66]:
			Round.beam(k, Vector3(-0.3, 0.13, sz), Vector3(1.6, 0.13, sz), 0.03, iron, 5)
		Round.block(k, Vector3(0.35, 0.42, 1.54), Vector3(0.62, 0.34, 0.42), 0.07, Round.paint("#c8452f"))
		for sx in [0.16, 0.54]:
			Round.tyre(k, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx, 0.22, 1.76)), 0.11, 0.06, iron, Round.paint("#a9b3ba"))
		Round.pile(k, Vector3(0.35, 0.56, 1.54), Vector2(0.27, 0.17), 0.2, rock, cut, 1.0, 0.25, 9, 3)
		Things.lantern(k, foot + Vector3(-0.02, high + 0.02, 0), 1.3)
	info["height"] = maxf(high + 0.3, 1.6 + up)
	info["flag"] = Vector3(1.5, 0.6, -0.7)
	return info

## A round rock with a cap of grass. `half` = half its width and depth.
static func _rock(k: MeshKit, at: Vector3, half: Vector2, tall: float, color: Color, grass: Color, salt: float) -> void:
	Round.lathe(k, Transform3D(Basis(Vector3.UP, salt).scaled(Vector3(half.x, 1.0, half.y)), at), [[1.08, 0.0], [1.1, tall * 0.25], [0.98, tall * 0.62], [1.0, tall * 0.66], [0.92, tall * 0.92], [0.92, tall * 0.92], [0.84, tall], [0.0, tall + 0.1]], [color.darkened(0.12), color, color, color.lightened(0.05), color, grass, grass, grass.lightened(0.08)], 9)
