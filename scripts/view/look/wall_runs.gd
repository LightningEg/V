extends RefCounted
## The stretches between neighbouring walls, gates and towers, and the gates themselves, drawn as ONE mesh for
## each square of land: made anew only when a piece on it or right beside it changes. View only.
const MeshKit := preload("res://scripts/view/look/mesh_kit.gd")
const Round := preload("res://scripts/view/look/round_kit.gd")
const Things := preload("res://scripts/view/look/soft_things.gd")
const Wall := preload("res://scripts/view/look/buildings/wall.gd")
const KINDS := ["wall", "gate", "guard_tower", "fire_tower", "cannon_tower", "mortar_tower"]
## How far a stretch stays from the middle of the cell it leaves: the thing standing there is that wide.
const EDGE := {"wall": 0.32, "guard_tower": 0.8, "fire_tower": 0.8, "cannon_tower": 0.8, "mortar_tower": 0.8}
const CELL := 2.0
const SQUARE := 8 # cells of a square of land along one side (settlement.SECTION)

## Every piece by its cell.
static func pieces(buildings: Array) -> Dictionary:
	var at := {}
	for b in buildings:
		if KINDS.has(b["kind"]):
			at[b["anchor"]] = b
	return at

static func square_of(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / SQUARE), floori(float(cell.y) / SQUARE))

## What the picture of each square depends on: its own pieces and the ones right beside it. square -> key.
static func keys_of(at: Dictionary) -> Dictionary:
	var parts := {}
	for cell in at:
		var b: Dictionary = at[cell]
		var one := hash([b["kind"], cell, int(b.get("level", 1)), int(b.get("base", 0))])
		var own := square_of(cell)
		var seen := [own]
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var s := square_of(cell + step)
			if not seen.has(s):
				seen.append(s)
		for s in seen:
			if not parts.has(s):
				parts[s] = PackedInt64Array()
			parts[s].append(one)
	return parts

## What a piece is made of, 1 to 3: a tower is as good as the wall below it, a gate goes with whatever is beside it.
static func _made_of(b: Dictionary) -> int:
	if b["kind"] == "gate":
		return 3
	return clampi(int(b.get("level", 1) if b["kind"] == "wall" else b.get("base", 1)), 1, 3)

## `only`: the anchor of one piece, for the stretches that go down with it. `square`: only what begins on that land.
static func build(at: Dictionary, only: Variant = null, square: Variant = null) -> Mesh:
	if at.is_empty():
		return null
	var k := SurfaceTool.new()
	k.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for cell in at:
		if square != null and square_of(cell) != square:
			continue
		var b: Dictionary = at[cell]
		var c: Vector2 = b["rect"].get_center()
		var level := clampi(int(b.get("level", 1)), 1, 3)
		if b["kind"] == "gate" and (only == null or b["anchor"] == only):
			var along_x: bool = at.has(cell + Vector2i(1, 0)) or at.has(cell - Vector2i(1, 0)) or not (at.has(cell + Vector2i(0, 1)) or at.has(cell - Vector2i(0, 1)))
			k.append_from(_part(["gate", level]), 0, Transform3D(Basis(Vector3.UP, 0.0 if along_x else PI * 0.5), Vector3(c.x, 0, c.y)))
			count += 1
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
			k.append_from(_part(["run", low, snappedf(to - from, 0.01)]), 0, Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), Vector3(c.x, 0, c.y) + way * from))
			count += 1
	return k.commit() if count > 0 else null

## The few shapes all of it is put together from, each drawn once: a gate, or a stretch of that length along X.
static var _parts := {}
static func _part(what: Array) -> Mesh:
	if not _parts.has(what):
		var k := MeshKit.new()
		if what[0] == "gate":
			_gate(k, Vector3.ZERO, 0.0, what[1])
		else:
			_run(k, Vector3.ZERO, Vector3(what[2], 0, 0), what[1])
		_parts[what] = k.commit()
	return _parts[what]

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
			Round.box(k, Transform3D(basis, mid + Vector3(0, h * 0.44, 0)), Vector3(long, h * 0.88, 0.44), 0.05, Round.paint("#b0604a"))
			Round.box(k, Transform3D(basis, mid + Vector3(0, 0.1, 0)), Vector3(long, 0.22, 0.58), 0.05, Round.paint("#a59c8d"))
			Round.box(k, Transform3D(basis, mid + Vector3(0, h * 0.9, 0)), Vector3(long, 0.13, 0.58), 0.05, Round.paint("#c6bca9"))
		_:
			Round.box(k, Transform3D(basis, mid + Vector3(0, h * 0.46, 0)), Vector3(long, h * 0.92, 0.46), 0.05, Round.paint("#d9dbd6"))
			Round.box(k, Transform3D(basis, mid + Vector3(0, h * 0.94, 0)), Vector3(long, 0.14, 0.6), 0.05, Round.paint("#5f7f94"))
			Round.box(k, Transform3D(basis, mid + Vector3(0, h * 0.5, 0)), Vector3(long, 0.17, 0.54), 0.05, Round.paint("#5f7f94"))

## The way through runs along local Z.
static func _gate(k: MeshKit, at: Vector3, yaw: float, level: int) -> void:
	k.frame = Transform3D(Basis(Vector3.UP, yaw), at)
	Things.gate(k, level, [2.0, 2.15, 2.35][level - 1])
	k.frame = Transform3D.IDENTITY
