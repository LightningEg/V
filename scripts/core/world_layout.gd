extends RefCounted
# Fixed town layout points shared by the session and the actors. Stage 2: the practice arena is gone.
const HQ_PAD := Vector3(0,0.8,4)


## Horizontal distance to an interaction target, or INF beyond its footprint and entrance.
## How far the point is from the wall itself: of two machines in reach, the hero works the closer one.
static func wall_distance(point: Vector3, rect: Rect2, access: Vector3) -> float:
	var position := Vector2(point.x, point.z)
	return position.distance_to(position.clamp(rect.position, rect.end)) if rect.has_area() else position.distance_to(Vector2(access.x, access.z))

static func footprint_distance(point: Vector3, rect: Rect2, access: Vector3, reach: float) -> float:
	var position := Vector2(point.x, point.z)
	var distance := position.distance_to(Vector2(access.x, access.z))
	if rect.has_area():
		var edge := position.clamp(rect.position, rect.end)
		distance = minf(distance, position.distance_to(edge))
	return distance if distance <= reach else INF
