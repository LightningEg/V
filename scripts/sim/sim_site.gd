extends RefCounted
## Dynamic state of one construction site. Materials are delivered physically (by
## transporters, or by the hero from the backpack); work is performed in short work
## actions by builders or the hero standing at the site. There is no timer: progress
## only comes from work actions, and work can never run ahead of delivered materials.
const Layout = preload("res://scripts/core/world_layout.gd")
const STATES := ["building", "waiting_materials", "no_builder"]
var id := ""
var kind := ""
var anchor := Vector2i.ZERO
var point := Vector3.ZERO
var footprint := Rect2()
var needs: Dictionary = {}
var delivered: Dictionary = {}
var work_total := 1
## Completed work units, and seconds accumulated toward the next one.
var work_done := 0
var progress := 0.0
var unit_seconds := 2.0
var reach := 1.6
var max_builders := 3
var state := "no_builder"
var facts := {"building": 0.0, "waiting_materials": 0.0, "no_builder": 0.0}

func configure(site: Dictionary, cost: Dictionary, work_units: int, construction: Dictionary) -> void:
	id = site["id"]
	kind = site["kind"]
	anchor = site["anchor"]
	footprint = site["rect"]
	point = Vector3(site["access"].x, 0.0, site["access"].z)
	needs = cost.duplicate()
	for good in needs:
		delivered[good] = 0
	work_total = work_units
	unit_seconds = float(construction["work_unit_seconds"])
	reach = float(construction["reach"])
	max_builders = int(construction["max_builders"])

func within_reach(p: Vector3) -> bool:
	return Vector3(p.x - point.x, 0.0, p.z - point.z).length() <= reach

func hero_in_reach(p: Vector3) -> bool:
	return Layout.footprint_distance(p, footprint, point, reach) < INF

func missing(good: String) -> int:
	return maxi(0, int(needs.get(good, 0)) - int(delivered.get(good, 0)))

func missing_total() -> int:
	var total := 0
	for good in needs:
		total += missing(good)
	return total

func delivered_total() -> int:
	var total := 0
	for good in delivered:
		total += int(delivered[good])
	return total

func accept(good: String, amount: int) -> int:
	if not needs.has(good) or amount <= 0:
		return 0
	var moved := mini(amount, missing(good))
	delivered[good] = int(delivered.get(good, 0)) + moved
	return moved

## The next work unit needs a proportional share of every material delivered.
func materials_allow_next_unit() -> bool:
	for good in needs:
		var need := int(needs[good])
		if need > 0 and int(delivered[good]) * work_total < need * (work_done + 1):
			return false
	return true

func complete() -> bool:
	return work_done >= work_total and missing_total() == 0

func percent() -> int:
	return int(round(100.0 * float(work_done) / float(work_total)))

## `builders` is the effective number of people working here (the hero counts extra).
## `pace`: the Town skills make everybody quicker.
func step(dt: float, builders: float, pace: float = 1.0) -> void:
	if complete():
		return
	if builders <= 0.0:
		state = "no_builder"
	elif work_done >= work_total or not materials_allow_next_unit():
		state = "waiting_materials"
	else:
		state = "building"
		progress += dt * minf(builders, float(max_builders) * 1.5) * pace
		while progress >= unit_seconds and work_done < work_total and materials_allow_next_unit():
			progress -= unit_seconds
			work_done += 1
	if state != "building":
		progress = 0.0
	facts[state] = float(facts[state]) + dt

func fact_shares() -> Dictionary:
	var total := 0.0
	for key in facts:
		total += float(facts[key])
	var shares := {}
	for key in facts:
		shares[key] = float(facts[key]) / total if total > 0.0 else 0.0
	return shares

func snapshot() -> Dictionary:
	return {"id": id, "delivered": delivered.duplicate(), "work_done": work_done, "progress": progress, "state": state, "facts": facts.duplicate()}

func restore(data: Dictionary) -> bool:
	if not data.get("delivered") is Dictionary or not data.get("facts") is Dictionary:
		return false
	for good in needs:
		var amount: Variant = data["delivered"].get(good)
		if not amount is int or int(amount) < 0 or int(amount) > int(needs[good]):
			return false
	var done: Variant = data.get("work_done")
	var seconds: Variant = data.get("progress")
	if not done is int or int(done) < 0 or int(done) > work_total or not (seconds is float or seconds is int) or float(seconds) < 0.0 or float(seconds) > unit_seconds:
		return false
	if not STATES.has(str(data.get("state"))):
		return false
	for key in STATES:
		var f: Variant = data["facts"].get(key)
		if not (f is float or f is int) or not is_finite(float(f)) or float(f) < 0.0:
			return false
	for good in needs:
		delivered[good] = int(data["delivered"][good])
	work_done = int(done)
	progress = float(seconds)
	state = str(data["state"])
	for key in STATES:
		facts[key] = float(data["facts"][key])
	return true
