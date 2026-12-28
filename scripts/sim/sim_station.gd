extends RefCounted
## A machine has product lines (owner, 2026-12-23: "as if it has an extended product line ... it can produce both
## planks and furniture"). Every line is a station of its own with its own goods and batch; all lines of a machine
## stand in one building, share its Makers and run side by side. The first line carries the building's id, the others
## "<id>+<recipe>" and `line_of` = the id of the first. sim_world.lines() lists them.
## A production station: input buffer, output buffer, 1-3 operator spots, a recipe.
## Level 1 works only while operated (an NPC operator or the hero standing at it). From level 2 the machine
## also runs by itself (owner, 2026-12-22): `auto_rate` counts as that many Makers, and people add to it.
## A line that only brings in a raw good (wood, scrap, food, water, stone, flax) needs no goods and no people from
## level 1 on (owner, 2026-12-23): it has no places, its recipe's `alone` says what it is worth at each level.
## It always needs its inputs present and room for the output. Output is the number of work cycles
## performed. States are facts, never auto-fixed.
const Content = preload("res://scripts/core/content.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const STATES := ["working", "waiting_input", "output_full", "no_operator", "stock_reached"]
var id := ""
var kind := "ammo_bench"
## "" for the first line of a machine, else the id of the first line.
var line_of := ""
## Switched off by the player: it takes no goods and makes nothing.
var paused := false
const LINE_MARK := "+"
var recipe_id := ""
## Legacy recipe tier for reference. All worker tiers can operate an available recipe.
var min_tier := "survivors"
var anchor := Vector2i.ZERO
## Where operators stand and goods are delivered/collected (the building's access point).
var point := Vector3.ZERO
var footprint := Rect2()
var spots := 1
## How many Makers this machine is worth with nobody there (0, 0.5, 1). From the building's level.
var base_auto := 0.0
## The building's level, and what the recipe is worth alone at each level ([] = it needs people).
var level_now := 1
var alone: Array = []
## The same with the skills Self-starters and Big works. Ask base_auto for "does it go on without people".
var auto_rate := 0.0
## Some level of this building runs by itself (only those get the skill rates).
var can_run_alone := false
## Skills (set by sim_skills, not saved here): Self-starters and Big works (Makers it is worth on top), Careful work
## (every so many batches one uses no goods), Fine works (every so many batches one more), 0 = not learned; and how
## fast machines run in this town.
var early := 0.0
var mass := 0.0
var careful := 0
var extra := 0
var pace := 1.0
## Goods Fine works makes more of.
const FINE_GOODS := ["tools", "components", "clothes", "steel", "furniture"]
var work_seconds := 2.0
## A part Guards brought home (sim_trips; not saved here): faster, an extra person's work, or more from every n-th batch.
var part := ""
var part_speed := 1.0
## Levels past the fifth (data: "speed"): everything in the machine runs this much faster, its people's work too.
var level_speed := 1.0
var part_own := 0.0
## Spare fuel makes it run hotter (sim_heat.gd; not saved here).
var heat := 1.0
var part_every := 0
var part_many := 1
## Every so many batches give double (sim_styles.gd "fine"), 0 = none.
var fine_every := 0
## Batches paid for since the last free one (Careful work).
var spared := 0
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
var facts := {"working": 0.0, "waiting_input": 0.0, "output_full": 0.0, "no_operator": 0.0, "stock_reached": 0.0}
## Set by the world each tick: storage holds the player's limit of this station's product (M1-03).
var at_limit := false
var cycles := 0
## Yesterday's time per state (M2-07 card bar). Not saved: `day_base` is the facts at the start of today,
## empty until the first midnight after load, so the bar shows nothing until a whole day has been seen.
var day_base: Dictionary = {}
var yesterday: Dictionary = {}
## Units made per output good, over every recipe this machine ever ran.
var produced: Dictionary = {}
## Scrap-like goods turned into products (audit: inputs consumed by recipes).
var consumed: Dictionary = {}

## Build a station from content: `level` is the building level record (spots, buffers),
## `recipe` the recipe record (inputs, outputs, work_seconds, min_tier).
## The station for a built building (null when its kind has no station).
static func for_building(config: Dictionary, settlement, building: Dictionary, recipe_id: String = "", line: bool = false):
	var spec: Dictionary = settlement.spec(building["kind"])
	if spec.is_empty() or not spec.has("station"):
		return null
	var number := int(building.get("level", 1))
	var level: Dictionary = settlement.level_spec(building["kind"], number)
	var chosen: String = recipe_id if not recipe_id.is_empty() and spec["recipes"].has(recipe_id) else str(spec["recipes"][0])
	var recipe: Dictionary = Content.recipe(config["content"], chosen)
	var station = load("res://scripts/sim/sim_station.gd").new()
	station.configure("%s_%d_%d" % [building["kind"], building["anchor"].x, building["anchor"].y], building["kind"], building["anchor"], building["access"], level, recipe, float(config["stations"]["reach"]))
	if line:
		station.line_of = station.id
		station.id += LINE_MARK + chosen
	station.footprint = building["rect"]
	station.can_run_alone = recipe.has("alone") or spec["levels"].any(func(row): return float(row.get("auto", 0.0)) > 0.0)
	station.apply_level(level, number)
	return station

## The id of the machine this line belongs to (its own for the first line).
func machine() -> String:
	return line_of if line_of != "" else id

static func machine_of(station_id: String) -> String:
	return station_id.get_slice(LINE_MARK, 0)

## It could work now if somebody stood here.
func can_work() -> bool:
	return not paused and has_inputs() and output_fits()

## The skills that change how a machine runs. What lies in it and the batch in work stay as they are.
func set_skills(self_starters: float, big_works: float, careful_work: int, fine_works: int, town_pace: float = 1.0) -> void:
	early = self_starters
	mass = big_works
	careful = careful_work
	extra = fine_works
	pace = town_pace
	_refresh_auto()

## Each Maker counts as this many (the Maker levels of the People page).
var hands := 1.0
## Skills: every so many batches give double (Skilled hands 3; not for yards that need nobody), and so many more of each batch.
var double_every := 0
var one_more := 0

func _refresh_auto() -> void:
	auto_rate = base_auto
	if can_run_alone:
		auto_rate += (early if level_now == 1 and alone.is_empty() else 0.0) + mass

func set_part(id: String, rule: Dictionary) -> void:
	part = id
	part_speed = float(rule.get("speed", 1.0))
	part_own = float(rule.get("own", 0.0))
	part_every = int(rule.get("every", 0))
	part_many = int(rule.get("many", 1))

func speed() -> float:
	return part_speed * level_speed * pace * heat

func batch_seconds() -> float:
	return work_seconds / speed()

## How many Makers it is worth with nobody there, its part counted.
func own_rate() -> float:
	return auto_rate + part_own

## The share of its goods it really uses.
func input_share() -> float:
	return float(careful - 1) / float(careful) if careful > 0 else 1.0

func configure(station_id: String, building_kind: String, building_anchor: Vector2i, access: Vector3, level: Dictionary, recipe: Dictionary, reach_distance: float) -> void:
	id = station_id
	kind = building_kind
	anchor = building_anchor
	point = Vector3(access.x, 0.0, access.z)
	reach = reach_distance
	recipe_id = str(recipe["id"])
	min_tier = str(recipe.get("min_tier", "survivors"))
	work_seconds = float(recipe["work_seconds"])
	alone = recipe.get("alone", [])
	recipe_in = {}
	recipe_out = {}
	_caps_of = -1
	input = {}
	output = {}
	for good in recipe["inputs"]:
		recipe_in[good] = int(recipe["inputs"][good])
		input[good] = 0
		consumed[good] = int(consumed.get(good, 0)) # what it used and made before stays counted
	for good in recipe["outputs"]:
		recipe_out[good] = int(recipe["outputs"][good])
		output[good] = 0
	apply_level(level)

## Everything was taken out (sim_world.switch_machines put it away); the batch in work is given up.
func empty() -> void:
	for pile in [input, output]:
		for good in pile:
			pile[good] = 0
	progress = 0.0

## The same machine with a better recipe for the same goods (Slow burn): nothing leaves it, and the batch in
## work keeps its share.
func replace_recipe(recipe: Dictionary) -> void:
	var share := progress / work_seconds
	recipe_id = str(recipe["id"])
	min_tier = str(recipe.get("min_tier", "survivors"))
	work_seconds = float(recipe["work_seconds"])
	progress = share * work_seconds
	_caps_of = -1
	for good in recipe["inputs"]:
		recipe_in[good] = int(recipe["inputs"][good])
	for good in recipe["outputs"]:
		recipe_out[good] = int(recipe["outputs"][good])

## Upgrade (or initial) level data. Buffers and spots only ever grow, contents are kept.
func apply_level(level: Dictionary, number: int = 0) -> void:
	level_now = number if number > 0 else level_now
	spots = int(level["spots"]) if alone.is_empty() else 0
	input_capacity = int(level["input_capacity"])
	output_capacity = int(level["output_capacity"])
	level_speed = float(level.get("speed", 1.0))
	base_auto = float(level.get("auto", 0.0)) if alone.is_empty() else float(alone[clampi(level_now, 1, alone.size()) - 1])
	_refresh_auto()
	_never_waits()

## A line that runs alone waits for nobody and for nothing: a new one, and one from an older save, is at work.
func _never_waits() -> void:
	if not alone.is_empty() and state in ["no_operator", "waiting_input"]:
		state = "working"

## Share of the input buffer one good may fill, so a multi-input recipe can never be
## starved by one good filling the whole buffer.
func input_cap(good: String) -> int:
	if _caps_of != input_capacity or _caps.size() != recipe_in.size():
		_caps_of = input_capacity
		_caps = {}
		var need_total := 0
		for g in recipe_in:
			need_total += int(recipe_in[g])
		for g in recipe_in:
			_caps[g] = maxi(int(recipe_in[g]), int(floor(float(input_capacity) * float(recipe_in[g]) / float(need_total))))
	return _caps.get(good, 0)
var _caps := {} # kept until the level or the recipe changes
var _caps_of := -1

func input_room_for(good: String) -> int:
	return maxi(0, mini(input_cap(good) - int(input.get(good, 0)), input_capacity - input_total()))

func eligible(tier: String) -> bool:
	return Content.tier_rank(tier) >= 0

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
	var moved := mini(amount, input_room_for(good))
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

## One more of a fine good from every so many batches (Fine works), and one more of anything from every n-th batch
## with a Fine gauge; `batch` counts from 0.
func _bonus(good: String, batch: int) -> int:
	var fine := 1 if extra > 0 and batch % extra == extra - 1 and FINE_GOODS.has(good) else 0
	return fine + (part_many if part_every > 0 and batch % part_every == part_every - 1 else 0) + (int(recipe_out[good]) if fine_every > 0 and recipe_out.has(good) and batch % fine_every == fine_every - 1 else 0) + (int(recipe_out[good]) if double_every > 0 and alone.is_empty() and recipe_out.has(good) and batch % double_every == double_every - 1 else 0) + (one_more if recipe_out.has(good) else 0)

## Units of a good made by the batches from number `from` on.
func made_since(from: int, good: String) -> int:
	var total := (cycles - from) * int(recipe_out.get(good, 0))
	for batch in range(from, cycles):
		total += _bonus(good, batch)
	return total

func output_fits() -> bool:
	var add := 0
	for good in recipe_out:
		add += int(recipe_out[good]) + _bonus(good, cycles)
	return output_total() + add <= output_capacity

## Advance by dt with `operators` people present (each spot works its own cycle), plus the machine's own
## work (`season` slows a self-running farm the way it slows its people). `treats`: what good homes add, also when
## every spot is taken.
func step(dt: float, operators: float, hero: float = 0.0, season: float = 1.0, treats: float = 0.0) -> void:
	var active := minf(operators, float(spots)) * hands + treats + own_rate() * season + hero
	if active <= 0.0 and not paused:
		state = "no_operator"
	elif at_limit or paused:
		state = "stock_reached"
	elif not has_inputs():
		state = "waiting_input"
	elif not output_fits():
		state = "output_full"
	else:
		state = "working"
		progress += dt * active * speed()
		var free_at := maxi(0, careful - 1)
		while progress >= work_seconds and has_inputs() and output_fits():
			progress -= work_seconds
			if free_at > 0 and spared >= free_at:
				spared = 0
			else:
				spared += 1 if free_at > 0 else 0
				for good in recipe_in:
					input[good] = int(input[good]) - int(recipe_in[good])
					consumed[good] = int(consumed.get(good, 0)) + int(recipe_in[good])
			for good in recipe_out:
				var made: int = int(recipe_out[good]) + _bonus(good, cycles)
				output[good] = int(output[good]) + made
				produced[good] = int(produced.get(good, 0)) + made
			cycles += 1
	facts[state] = float(facts[state]) + dt

## Share of observed time in each fact state (0..1).
## Midnight: yesterday is what accrued since the last midnight (empty when there is no earlier midnight).
func on_day() -> void:
	yesterday = {}
	if not day_base.is_empty():
		for key in facts:
			yesterday[key] = maxf(0.0, float(facts[key]) - float(day_base.get(key, 0.0)))
	day_base = facts.duplicate()

func fact_shares() -> Dictionary:
	var total := 0.0
	for key in facts:
		total += float(facts[key])
	var shares := {}
	for key in facts:
		shares[key] = float(facts[key]) / total if total > 0.0 else 0.0
	return shares

func snapshot() -> Dictionary:
	var out := {"input": input.duplicate(), "output": output.duplicate(), "progress": progress, "state": state, "facts": facts.duplicate(), "cycles": cycles, "consumed": consumed.duplicate(), "produced": produced.duplicate(), "recipe": recipe_id}
	if spared > 0:
		out["spared"] = spared
	if paused:
		out["paused"] = true
	return out

func restore(data: Dictionary) -> bool:
	if data.has("recipe") and str(data["recipe"]) != recipe_id:
		return false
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
		var seconds: Variant = data["facts"].get(key, 0.0 if key == "stock_reached" else null)
		if not (seconds is float or seconds is int) or not is_finite(float(seconds)) or float(seconds) < 0.0:
			return false
	var cycle_count: Variant = data.get("cycles")
	var progress_value: Variant = data.get("progress")
	if not cycle_count is int or int(cycle_count) < 0 or not (progress_value is float or progress_value is int) or float(progress_value) < 0.0 or float(progress_value) > work_seconds:
		return false
	if not STATES.has(str(data.get("state"))):
		return false
	var paid: Variant = data.get("spared", 0)
	if not paid is int or int(paid) < 0 or int(paid) > 100:
		return false
	spared = int(paid)
	if not data.get("paused", false) is bool:
		return false
	paused = data.get("paused", false)
	for key in ["consumed", "produced"]:
		var totals: Variant = data.get(key, {})
		if not totals is Dictionary:
			return false
		for good in totals:
			if not good is String or not totals[good] is int or int(totals[good]) < 0:
				return false
	for good in recipe_in:
		input[good] = int(data["input"][good])
	consumed = data["consumed"].duplicate()
	for good in recipe_out:
		output[good] = int(data["output"][good])
	progress = float(progress_value)
	state = str(data["state"])
	for key in STATES:
		facts[key] = float(data["facts"].get(key, 0.0))
	cycles = int(cycle_count)
	if data.has("produced"):
		produced = data["produced"].duplicate()
	else:
		for good in recipe_out:
			produced[good] = cycles * int(recipe_out[good])
	_never_waits()
	return true
