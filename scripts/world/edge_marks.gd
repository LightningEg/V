extends RefCounted
## Small red marks at the edge of the picture for attackers off it who are about to strike or shoot the hero, and a
## skull for a boss who is not to be seen. world_combat.gd says every frame who that is; they come and go softly and
## stay clear of the HUD. Drawn by combat_bars.gd on the screen. View only.
const RED := Color("#e8503a")
const DARK := Color(0.05, 0.07, 0.06, 0.85)
const SKULL := preload("res://assets/ui/icons/ui/skull.svg")
const MOST := 6
## Marks this close to each other become one.
const APART := 30.0
const HALF := 12.0
## What can be seen of the world, the part marks stand in, and HUD parts inside it that they keep off.
var picture := Rect2()
var free := Rect2()
var avoid: Array = []
var _rows: Dictionary = {} # unit -> {at, way, seen, hot, boss, said}

## `at` is a place in the world. `hot` 0..1: how near the blow is.
func say(unit, at: Vector3, hot: float, boss: bool, camera: Camera3D) -> void:
	if not picture.has_area() or camera.is_position_behind(at):
		return
	var p := camera.unproject_position(at)
	if picture.grow(-6.0).has_point(p):
		return
	var row: Dictionary = _rows.get(unit, {})
	if row.is_empty():
		if _rows.size() >= MOST and not boss:
			return
		row = {"seen": 0.0}
		_rows[unit] = row
	var from := free.get_center()
	var way := (p - from).normalized()
	# Where the line to it leaves the free part of the screen.
	var tx := INF if absf(way.x) < 0.001 else (free.size.x * 0.5) / absf(way.x)
	var ty := INF if absf(way.y) < 0.001 else (free.size.y * 0.5) / absf(way.y)
	var spot := from + way * minf(tx, ty)
	for i in 40: # toward the middle until it stands beside whatever is in the way
		if not avoid.any(func(r): return r.has_point(spot)):
			break
		spot -= way * 8.0
	row["at"] = spot
	row["way"] = way
	row["hot"] = hot
	row["boss"] = boss
	row["said"] = true

## True while there is something to draw.
func finish(delta: float) -> bool:
	for unit in _rows.keys():
		var row: Dictionary = _rows[unit]
		row["seen"] = move_toward(row["seen"], 1.0 if row["said"] else 0.0, delta * (7.0 if row["said"] else 4.0))
		row["said"] = false
		if row["seen"] <= 0.0:
			_rows.erase(unit)
	return not _rows.is_empty()

func clear() -> void:
	_rows = {}

func draw(paper: Control) -> void:
	var done: Array[Vector2] = []
	for skulls in [true, false]:
		for unit in _rows:
			var row: Dictionary = _rows[unit]
			if row["boss"] != skulls or not row.has("at"):
				continue
			var at: Vector2 = row["at"]
			if done.any(func(p): return p.distance_to(at) < APART):
				continue
			done.append(at)
			_mark(paper, at, row["way"], float(row["seen"]), float(row["hot"]), skulls)

func _mark(paper: Control, at: Vector2, way: Vector2, seen: float, hot: float, boss: bool) -> void:
	var side := Vector2(-way.y, way.x)
	var size := (HALF + 4.0 * hot) * (0.6 + 0.4 * seen)
	var tone := RED.lerp(Color("#ffd2a0"), hot * 0.55)
	tone.a = seen
	var dark := Color(DARK, DARK.a * seen)
	if boss:
		var middle := at - way * 22.0
		paper.draw_circle(middle, 19.0, dark)
		paper.draw_arc(middle, 17.5, 0.0, TAU, 24, tone, 2.5)
		paper.draw_texture_rect(SKULL, Rect2(middle - Vector2(12, 12), Vector2(24, 24)), false, Color(1.0, 0.72, 0.64, seen))
		size = 9.0 + 3.0 * hot
	for out: float in [3.5, 0.0]:
		var tip := at + way * (size * 0.8 + out * 1.7)
		var back := at - way * (size * 1.0 + out)
		var wing := side * (size * 0.8 + out * 1.4)
		paper.draw_colored_polygon(PackedVector2Array([tip, back + wing, at - way * size * 0.55, back - wing]), dark if out > 0.0 else tone)
