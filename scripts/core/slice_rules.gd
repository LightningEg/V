extends RefCounted
## Pure planar geometry. Y never contributes to gathering or melee reach.

static func planar_delta(origin: Vector3, target: Vector3) -> Vector3:
	var delta := target - origin
	delta.y = 0.0
	return delta

static func nearby(origin: Vector3, records: Array, radius: float, maximum: int, fields = null) -> Array:
	var candidates: Array = []
	if radius <= 0.0 or maximum <= 0:
		return candidates
	for record in records:
		var distance_sq := planar_delta(origin, record["position"]).length_squared()
		if distance_sq <= radius * radius and (fields == null or fields.units_of(str(record["id"])) > 0):
			candidates.append({"record": record, "distance": distance_sq})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["distance"] == b["distance"]:
			return str(a["record"]["id"]) < str(b["record"]["id"])
		return a["distance"] < b["distance"])
	var selected: Array = []
	var ids := {}
	for candidate in candidates:
		var record: Dictionary = candidate["record"]
		if ids.has(record["id"]):
			continue
		ids[record["id"]] = true
		selected.append(record)
		if selected.size() == maximum:
			break
	return selected

static func in_arc(origin: Vector3, facing: Vector3, target: Vector3, reach: float, degrees: float) -> bool:
	var offset := planar_delta(origin, target)
	var heading := Vector3(facing.x, 0, facing.z)
	if reach <= 0.0 or degrees <= 0.0 or heading.length_squared() < 0.000001:
		return false
	if offset.length_squared() > reach * reach + 0.00001:
		return false
	if offset.length_squared() < 0.000001:
		return false
	return heading.normalized().dot(offset.normalized()) >= cos(deg_to_rad(degrees * 0.5)) - 0.00001
