extends RefCounted
## The stretches between neighbouring walls, gates and towers, and the gates themselves, drawn as ONE mesh for
## the whole town: made anew only when one of them changes. View only.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const Wall := preload("res://scripts/view/look/buildings/wall.gd")
const KINDS := ["wall", "gate", "guard_tower", "fire_tower", "cannon_tower"]
## How far a stretch stays from the middle of the cell it leaves: the thing standing there is that wide.
const EDGE := {"wall": 0.32, "guard_tower": 0.8, "fire_tower": 0.8, "cannon_tower": 0.8}
const CELL := 2.0

## What the picture depends on.
static func key_of(buildings: Array) -> String:
	var parts: PackedStringArray = []
	for b in buildings:
		if KINDS.has(b["kind"]):
			parts.append("%s%s%d.%d" % [str(b["kind"]).left(3), b["anchor"], int(b.get("level", 1)), int(b.get("base", 0))])
	return "".join(parts)

## What a piece is made of, 1 to 3: a tower is as good as the wall below it, a gate goes with whatever is beside it.
static func _made_of(b: Dictionary) -> int:
	if b["kind"] == "gate":
		return 3
	return clampi(int(b.get("level", 1) if b["kind"] == "wall" else b.get("base", 1)), 1, 3)

## `only`: the anchor of one piece, for the stretches that go down with it.
static func build(buildings: Array, only: Variant = null) -> Mesh:
	var at := {}
	for b in buildings:
		if KINDS.has(b["kind"]):
			at[b["anchor"]] = b
	if at.is_empty():
		return null
	var k := MeshKit.new()
	for cell in at:
		var b: Dictionary = at[cell]
		var c: Vector2 = b["rect"].get_center()
		var level := clampi(int(b.get("level", 1)), 1, 3)
		if b["kind"] == "gate" and (only == null or b["anchor"] == only):
			var along_x: bool = at.has(cell + Vector2i(1, 0)) or at.has(cell - Vector2i(1, 0)) or not (at.has(cell + Vector2i(0, 1)) or at.has(cell - Vector2i(0, 1)))
			_gate(k, Vector3(c.x, 0, c.y), 0.0 if along_x else PI * 0.5, level)
		for step in [Vector2i(1, 0), Vector2i(0, 1)]:
			var next: Dictionary = at.get(cell + step, {})
			if only != null and b["anchor"] != only and next.get("anchor") != only:
				continue
			if next.is_empty():
				continue
			var way := Vector3(step.x, 0, step.y)
			var from := float(EDGE.get(b["kind"], 0.72))
			var to := CELL - float(EDGE.get(next["kind"], 0.72))
			var low := mini(_made_of(b), _made_of(next))
			if b["kind"] == "gate" and next["kind"] == "gate":
				low = mini(level, clampi(int(next.get("level", 1)), 1, 3))
			_run(k, Vector3(c.x, 0, c.y) + way * from, Vector3(c.x, 0, c.y) + way * to, low)
	return k.commit() if k.count > 0 else null

static func _run(k: MeshKit, a: Vector3, b: Vector3, level: int) -> void:
	var way := b - a
	var long := way.length()
	var yaw := atan2(-way.z, way.x)
	var basis := Basis(Vector3.UP, yaw)
	var mid := (a + b) * 0.5
	var h: float = Wall.HEIGHT[level - 1]
	match level:
		1:
			var logs := maxi(2, roundi(long / 0.34))
			for i in logs:
				var p := a + way * ((float(i) + 0.5) / logs)
				Things.pale(k, p, 0.18, h - 0.05 * float((i * 7) % 3), 0.09 * float(i % 3))
			var side := way.normalized().cross(Vector3.UP) * 0.17
			for y in [0.42, 0.95]:
				for s in [-1.0, 1.0]:
					Round.beam(k, a + Vector3(0, y, 0) + side * s, b + Vector3(0, y, 0) + side * s, 0.045, Round.paint("#d8c08a"), 5)
		2:
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.44, 0)), Vector3(long, h * 0.88, 0.44), Wall.BRICK.lightened(0.04))
			k.box(Transform3D(basis, mid + Vector3(0, 0.1, 0)), Vector3(long, 0.2, 0.56), Pal.color("concrete_light").darkened(0.2))
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.9, 0)), Vector3(long, 0.1, 0.56), Pal.color("concrete_light").darkened(0.1))
		_:
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.46, 0)), Vector3(long, h * 0.92, 0.46), Pal.color("concrete").lightened(0.05))
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.94, 0)), Vector3(long, 0.1, 0.58), Pal.color("storage_bluegrey"))
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.5, 0)), Vector3(long, 0.16, 0.54), Pal.color("storage_bluegrey").darkened(0.15))

## The way through runs along local Z.
static func _gate(k: MeshKit, at: Vector3, yaw: float, level: int) -> void:
	k.frame = Transform3D(Basis(Vector3.UP, yaw), at)
	Things.gate(k, level, [2.0, 2.15, 2.35][level - 1])
	k.frame = Transform3D.IDENTITY
