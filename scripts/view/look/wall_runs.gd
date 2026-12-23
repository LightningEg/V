extends RefCounted
## The stretches between neighbouring walls, gates and towers, and the gates themselves, drawn as ONE mesh for
## the whole town: made anew only when one of them changes. View only.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Pal := preload("res://scripts/view/outpost_palette.gd")
const Wall := preload("res://scripts/view/look/buildings/wall.gd")
const KINDS := ["wall", "gate", "guard_tower", "fire_tower", "cannon_tower"]
## How far a stretch stays from the middle of the cell it leaves: the thing standing there is that wide.
const EDGE := {"wall": 0.32, "fire_tower": 0.6, "cannon_tower": 0.62}
const CELL := 2.0

## What the picture depends on.
static func key_of(buildings: Array) -> String:
	var parts: PackedStringArray = []
	for b in buildings:
		if KINDS.has(b["kind"]):
			parts.append("%s%s%d" % [str(b["kind"]).left(3), b["anchor"], int(b.get("level", 1))])
	return "".join(parts)

## `only`: the anchor of one piece, for the stretches that go down with it.
static func build(buildings: Array, only: Variant = null) -> Mesh:
	var at := {}
	for b in buildings:
		if KINDS.has(b["kind"]):
			var cells := Vector2i(((b["rect"] as Rect2).size / CELL).ceil())
			for x in cells.x: # a cannon tower fills four cells
				for y in cells.y:
					at[b["anchor"] + Vector2i(x, y)] = b
	if at.is_empty():
		return null
	var k := MeshKit.new()
	for cell in at:
		var b: Dictionary = at[cell]
		var c: Vector2 = b["rect"].get_center()
		if b["kind"] == "cannon_tower":
			c += Vector2(cell - b["anchor"]) * CELL - Vector2(CELL, CELL) * 0.5
		var level := clampi(int(b.get("level", 1)), 1, 3)
		if b["kind"] == "gate" and (only == null or b["anchor"] == only):
			var along_x: bool = at.has(cell + Vector2i(1, 0)) or at.has(cell - Vector2i(1, 0)) or not (at.has(cell + Vector2i(0, 1)) or at.has(cell - Vector2i(0, 1)))
			_gate(k, Vector3(c.x, 0, c.y), 0.0 if along_x else PI * 0.5, level)
		for step in [Vector2i(1, 0), Vector2i(0, 1)]:
			var next: Dictionary = at.get(cell + step, {})
			if only != null and b["anchor"] != only and next.get("anchor") != only:
				continue
			if next.is_empty() or (b["kind"].ends_with("tower") and next["kind"].ends_with("tower")):
				continue
			var way := Vector3(step.x, 0, step.y)
			var from := float(EDGE.get(b["kind"], 0.72))
			var to := CELL - float(EDGE.get(next["kind"], 0.72))
			var low := mini(level if b["kind"] == "wall" else 3, clampi(int(next.get("level", 1)), 1, 3) if next["kind"] == "wall" else 3)
			_run(k, Vector3(c.x, 0, c.y) + way * from, Vector3(c.x, 0, c.y) + way * to, low if b["kind"] == "wall" or next["kind"] == "wall" else mini(level, int(next.get("level", 1))))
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
			var logs := maxi(2, roundi(long / 0.3))
			for i in logs:
				var p := a + way * ((float(i) + 0.5) / logs)
				var tall := h - 0.06 * float((i * 7) % 3)
				k.post(p, 0.15, tall, Pal.color("wood").darkened(0.08 * float(i % 3)))
				k.cylinder(Transform3D(Basis(), p + Vector3(0, tall + 0.1, 0)), 0.15, 0.02, 0.2, Pal.color("wood_light"), 6)
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.62, 0)), Vector3(long, 0.1, 0.4), Pal.color("wood_dark"))
		2:
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.44, 0)), Vector3(long, h * 0.88, 0.44), Wall.BRICK.lightened(0.04))
			k.box(Transform3D(basis, mid + Vector3(0, 0.1, 0)), Vector3(long, 0.2, 0.56), Pal.color("concrete_light").darkened(0.2))
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.9, 0)), Vector3(long, 0.1, 0.56), Pal.color("concrete_light").darkened(0.1))
		_:
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.46, 0)), Vector3(long, h * 0.92, 0.46), Pal.color("concrete").lightened(0.05))
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.94, 0)), Vector3(long, 0.1, 0.58), Pal.color("storage_bluegrey"))
			k.box(Transform3D(basis, mid + Vector3(0, h * 0.5, 0)), Vector3(long, 0.16, 0.54), Pal.color("storage_bluegrey").darkened(0.15))

## Two posts, a beam with a banner and two leaves that stand open. The way through runs along local Z.
static func _gate(k: MeshKit, at: Vector3, yaw: float, level: int) -> void:
	var turn := Transform3D(Basis(Vector3.UP, yaw), at)
	var post: Color = [Pal.color("wood"), Wall.BRICK, Pal.color("concrete")][level - 1]
	var beam: Color = [Pal.color("wood_dark"), Pal.color("concrete_light").darkened(0.12), Pal.color("storage_bluegrey")][level - 1]
	var leaf: Color = [Pal.color("wood_light").darkened(0.08), Pal.color("wood"), Pal.color("storage_bluegrey").darkened(0.12)][level - 1]
	var h: float = [2.0, 2.15, 2.35][level - 1]
	for sx in [-1.0, 1.0]:
		k.box(turn * Transform3D(Basis(), Vector3(sx * 0.76, h * 0.5, 0)), Vector3(0.28, h, 0.34), post)
		k.box(turn * Transform3D(Basis(), Vector3(sx * 0.76, h + 0.08, 0)), Vector3(0.4, 0.16, 0.46), beam)
		# An open leaf, turned outward.
		k.box(turn * Transform3D(Basis(Vector3.UP, sx * 1.15), Vector3(sx * 0.5, 0.72, 0.42)), Vector3(0.66, 1.24, 0.08), leaf)
		k.box(turn * Transform3D(Basis(Vector3.UP, sx * 1.15), Vector3(sx * 0.5, 0.72, 0.42)), Vector3(0.7, 0.1, 0.12), beam)
	k.box(turn * Transform3D(Basis(), Vector3(0, h - 0.06, 0)), Vector3(1.4, 0.2, 0.22), beam)
	k.box(turn * Transform3D(Basis(), Vector3(0, h - 0.32, 0.12)), Vector3(0.36, 0.4, 0.04), Pal.color("lamp_yellow"))
