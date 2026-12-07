extends RefCounted
## A production station: input buffer, output buffer, 1-3 operator spots, a recipe.
## It works ONLY while operated (an NPC operator or the hero standing at it) and while
## inputs are present and the output has room. No fixed production rates exist: output
## is the number of work cycles performed. States are facts, never auto-fixed.
const STATES := ["working", "waiting_input", "output_full", "no_operator"]
var id := ""
var kind := "ammo_bench"
var anchor := Vector2i.ZERO
## Where operators stand and goods are delivered/collected (the building's access point).
var point := Vector3.ZERO
var spots := 1
var work_seconds := 2.0
var reach := 1.3
var input_capacity := 10
var output_capacity := 12
var recipe_in: Dictionary = {}
var recipe_out: Dictionary = {}
var input: Dictionary = {}
var output: Dictionary = {}
var progress := 0.0
var state := "no_operator"
## Seconds spent in each fact state, and completed work cycles.
var facts := {"working": 0.0, "waiting_input": 0.0, "output_full": 0.0, "no_operator": 0.0}
var cycles := 0
## Scrap-like goods turned into products (audit: inputs consumed by recipes).
var consumed: Dictionary = {}

func configure(station_id: String, building_anchor: Vector2i, access: Vector3, spec: Dictionary, recipe: Dictionary) -> void:
	id = station_id
	anchor = building_anchor
	point = Vector3(access.x, 0.0, access.z)
	spots = int(spec["spots"])
	work_seconds = float(spec["work_seconds"])
	reach = float(spec["reach"])
	input_capacity = int(spec["input_capacity"])
	output_capacity = int(spec["output_capacity"])
	recipe_in = {"scrap": int(recipe["scrap"])}
	recipe_out = {"ammo": int(recipe["rounds"])}
	input = {"scrap": 0}
	output = {"ammo": 0}
	consumed = {"scrap": 0}

func input_total() -> int:
	var total := 0
	for good in input:
		total += int(input[good])
	return total

func output_total() -> int:
	var total := 0
	for good in output:
		total += int(output[good])
	return total

func input_room() -> int:
	return maxi(0, input_capacity - input_total())

## Take as many units as fit; returns the amount accepted (the rest stays with the carrier).
func accept_input(good: String, amount: int) -> int:
	if not recipe_in.has(good) or amount <= 0:
		return 0
	var moved := mini(amount, input_room())
	input[good] = int(input[good]) + moved
	return moved

func take_output(good: String, amount: int) -> int:
	if not output.has(good) or amount <= 0:
		return 0
	var moved := mini(amount, int(output[good]))
	output[good] = int(output[good]) - moved
	return moved

func within_reach(p: Vector3) -> bool:
	return Vector3(p.x - point.x, 0.0, p.z - point.z).length() <= reach

func has_inputs() -> bool:
	for good in recipe_in:
		if int(input[good]) < int(recipe_in[good]):
			return false
	return true

func output_fits() -> bool:
	var add := 0
	for good in recipe_out:
		add += int(recipe_out[good])
	return output_total() + add <= output_capacity

## Advance by dt with `operators` people present (each spot works its own cycle).
func step(dt: float, operators: int) -> void:
	var active := mini(operators, spots)
	if active <= 0:
		state = "no_operator"
	elif not has_inputs():
		state = "waiting_input"
	elif not output_fits():
		state = "output_full"
	else:
		state = "working"
		progress += dt * float(active)
		while progress >= work_seconds and has_inputs() and output_fits():
			progress -= work_seconds
			for good in recipe_in:
				input[good] = int(input[good]) - int(recipe_in[good])
				consumed[good] = int(consumed.get(good, 0)) + int(recipe_in[good])
			for good in recipe_out:
				output[good] = int(output[good]) + int(recipe_out[good])
			cycles += 1
	if state != "working":
		progress = 0.0
	facts[state] = float(facts[state]) + dt

## Share of observed time in each fact state (0..1).
func fact_shares() -> Dictionary:
	var total := 0.0
	for key in facts:
		total += float(facts[key])
	var shares := {}
	for key in facts:
		shares[key] = float(facts[key]) / total if total > 0.0 else 0.0
	return shares

func snapshot() -> Dictionary:
	return {"input": input.duplicate(), "output": output.duplicate(), "progress": progress, "state": state, "facts": facts.duplicate(), "cycles": cycles, "consumed": consumed.duplicate()}

func restore(data: Dictionary) -> bool:
	for key in ["input", "output", "facts", "consumed"]:
		if not data.get(key) is Dictionary:
			return false
	for good in recipe_in:
		if not data["input"].get(good) is int or int(data["input"][good]) < 0 or not data["consumed"].get(good) is int or int(data["consumed"][good]) < 0:
			return false
	for good in recipe_out:
		if not data["output"].get(good) is int or int(data["output"][good]) < 0:
			return false
	var in_sum := 0
	for good in recipe_in:
		in_sum += int(data["input"][good])
	var out_sum := 0
	for good in recipe_out:
		out_sum += int(data["output"][good])
	if in_sum > input_capacity or out_sum > output_capacity:
		return false
	for key in STATES:
		var seconds: Variant = data["facts"].get(key)
		if not (seconds is float or seconds is int) or not is_finite(float(seconds)) or float(seconds) < 0.0:
			return false
	var cycle_count: Variant = data.get("cycles")
	var progress_value: Variant = data.get("progress")
	if not cycle_count is int or int(cycle_count) < 0 or not (progress_value is float or progress_value is int) or float(progress_value) < 0.0 or float(progress_value) > work_seconds:
		return false
	if not STATES.has(str(data.get("state"))):
		return false
	input = {"scrap": int(data["input"]["scrap"])}
	output = {"ammo": int(data["output"]["ammo"])}
	progress = float(progress_value)
	state = str(data["state"])
	for key in STATES:
		facts[key] = float(data["facts"][key])
	cycles = int(cycle_count)
	consumed = {"scrap": int(data["consumed"]["scrap"])}
	return true
