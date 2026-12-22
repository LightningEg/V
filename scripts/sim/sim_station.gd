extends RefCounted
## A production station: input buffer, output buffer, 1-3 operator spots, a recipe.
## Level 1 works only while operated (an NPC operator or the hero standing at it). From level 2 the machine
## also runs by itself (owner, 2026-12-22): `auto_rate` counts as that many Makers, and people add to it.
## It always needs its inputs present and room for the output. Output is the number of work cycles
## performed. States are facts, never auto-fixed.
const Content = preload("res://scripts/core/content.gd")
const Layout = preload("res://scripts/core/world_layout.gd")
const STATES := ["working", "waiting_input", "output_full", "no_operator", "stock_reached"]
var id := ""
var kind := "ammo_bench"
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
## The same with the skills Self-starters and Big works. Ask base_auto for "is it a level 2 machine".
var auto_rate := 0.0
## Some level of this building runs by itself (only those get the skill rates).
var can_run_alone := false
## Skills (set by sim_skills, not saved here): Self-starters, Big works, Both ways, Fine works.
var early := false
var mass := false
var both := false
var extra := false
const EARLY_RATE := 0.25
const MASS_RATE := 0.5
## Goods Fine works makes more of.
const FINE_GOODS := ["tools", "components", "clothes", "steel", "furniture"]
var work_seconds := 2.0
## A part Guards brought home (sim_trips; not saved here): faster, an extra person's work, or more from every n-th batch.
var part := ""
var part_speed := 1.0
var part_own := 0.0
var part_every := 0
## The player's choice for this machine from level 2 on (buildings.json `specials`): "fast" works quicker,
## "thrifty" needs no goods for every third batch, "alone" does twice as much by itself. "" = none.
## `work_seconds` and `auto_rate` stay the plain figures; use batch_seconds() and own_rate().
var special := ""
var specials: Array = []
var special_rules: Dictionary = {}
## Batches paid for since the last free one (thrifty).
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
static func for_building(config: Dictionary, settlement, building: Dictionary, recipe_id: String = ""):
	var spec: Dictionary = settlement.spec(building["kind"])
	if spec.is_empty() or not spec.has("station"):
		return null
	var level: Dictionary = settlement.level_spec(building["kind"], int(building.get("level", 1)))
	var chosen: String = recipe_id if not recipe_id.is_empty() and spec["recipes"].has(recipe_id) else str(spec["recipes"][0])
	var recipe: Dictionary = Content.recipe(config["content"], chosen)
	var station = load("res://scripts/sim/sim_station.gd").new()
	station.configure("%s_%d_%d" % [building["kind"], building["anchor"].x, building["anchor"].y], building["kind"], building["anchor"], building["access"], level, recipe, float(config["stations"]["reach"]))
	station.footprint = building["rect"]
	station.specials = spec.get("specials", [])
	station.special_rules = config["content"]["buildings"].get("specials", {})
	station.can_run_alone = spec["levels"].any(func(row): return float(row.get("auto", 0.0)) > 0.0)
	return station

static func specials_problem(content: Dictionary) -> String:
	var rules: Variant = content["buildings"].get("specials", {})
	if not rules is Dictionary:
		return "buildings: bad specials"
	for id in rules:
		var rule: Variant = rules[id]
		if not rule is Dictionary or not rule.get("name") is String or not rule.get("icon") is String or not rule.get("text") is String:
			return "buildings.specials.%s: name, icon and text" % id
		if float(rule.get("speed", 1.0)) < 1.0 or float(rule.get("speed", 1.0)) > 3.0 or float(rule.get("own", 1.0)) < 1.0 or float(rule.get("own", 1.0)) > 3.0 or (rule.has("every") and int(rule["every"]) < 2):
			return "buildings.specials.%s: bad figures" % id
	for b in content["buildings"]["buildings"]:
		if not b.has("specials"):
			continue
		var offers: Variant = b["specials"]
		if not offers is Array or offers.size() != 2 or offers[0] == offers[1] or not rules.has(offers[0]) or not rules.has(offers[1]) or not b.has("station"):
			return "buildings.%s: a machine offers two different specials" % b["id"]
		if b["levels"].size() < 2 or float(b["levels"][1].get("auto", 0.0)) <= 0.0:
			return "buildings.%s: specials need a level 2 that runs by itself" % b["id"]
	return ""

func _rule(key: String, usual: float) -> float:
	if both and can_specialise():
		for choice in specials:
			if special_rules[choice].has(key):
				return float(special_rules[choice][key])
		return usual
	return float(special_rules[special].get(key, usual)) if special != "" else usual

## The skills that change how a machine runs. What lies in it and the batch in work stay as they are.
func set_skills(self_starters: bool, big_works: bool, both_ways: bool, fine_works: bool) -> void:
	early = self_starters
	mass = big_works
	both = both_ways
	extra = fine_works
	_refresh_auto()

func _refresh_auto() -> void:
	auto_rate = base_auto
	if can_run_alone:
		auto_rate += (EARLY_RATE if early and base_auto <= 0.0 else 0.0) + (MASS_RATE if mass else 0.0)

func set_part(id: String, rule: Dictionary) -> void:
	part = id
	part_speed = float(rule.get("speed", 1.0))
	part_own = float(rule.get("own", 0.0))
	part_every = int(rule.get("every", 0))

func speed() -> float:
	return _rule("speed", 1.0) * part_speed

func batch_seconds() -> float:
	return work_seconds / speed()

## How many Makers it is worth with nobody there, the choice counted.
func own_rate() -> float:
	return auto_rate * _rule("own", 1.0) + part_own

## The share of its goods it really uses (thrifty: two batches of three are paid for).
func input_share() -> float:
	var every := _rule("every", 0.0)
	return (every - 1.0) / every if every > 0.0 else 1.0

func can_specialise() -> bool:
	return not specials.is_empty() and base_auto > 0.0

## Free and any time. What lies in the machine and the batch in work stay as they are.
func set_special(choice: String) -> bool:
	if choice != "" and not (can_specialise() and specials.has(choice)):
		return false
	if choice != special:
		special = choice
		if not both:
			spared = 0
	return true

func configure(station_id: String, building_kind: String, building_anchor: Vector2i, access: Vector3, level: Dictionary, recipe: Dictionary, reach_distance: float) -> void:
	id = station_id
	kind = building_kind
	anchor = building_anchor
	point = Vector3(access.x, 0.0, access.z)
	reach = reach_distance
	recipe_id = str(recipe["id"])
	min_tier = str(recipe.get("min_tier", "survivors"))
	work_seconds = float(recipe["work_seconds"])
	recipe_in = {}
	recipe_out = {}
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

## Switch to another recipe of the same station. Only allowed while the station is completely
## empty and idle, so no good is ever stranded or converted by the switch.
func change_recipe(recipe: Dictionary) -> bool:
	if input_total() > 0 or output_total() > 0 or progress > 0.0:
		return false
	var level := {"spots": spots, "input_capacity": input_capacity, "output_capacity": output_capacity, "auto": base_auto}
	var keep_facts := facts.duplicate()
	var keep_cycles := cycles
	configure(id, kind, anchor, point, level, recipe, reach)
	spared = 0 # a cheap recipe never pays for a free batch of a dear one
	facts = keep_facts
	cycles = keep_cycles
	return true

## The same machine with a better recipe for the same goods (Slow burn): nothing leaves it, and the batch in
## work keeps its share.
func replace_recipe(recipe: Dictionary) -> void:
	var share := progress / work_seconds
	recipe_id = str(recipe["id"])
	min_tier = str(recipe.get("min_tier", "survivors"))
	work_seconds = float(recipe["work_seconds"])
	progress = share * work_seconds
	for good in recipe["inputs"]:
		recipe_in[good] = int(recipe["inputs"][good])
	for good in recipe["outputs"]:
		recipe_out[good] = int(recipe["outputs"][good])

## Upgrade (or initial) level data. Buffers and spots only ever grow, contents are kept.
func apply_level(level: Dictionary) -> void:
	spots = int(level["spots"])
	input_capacity = int(level["input_capacity"])
	output_capacity = int(level["output_capacity"])
	base_auto = float(level.get("auto", 0.0))
	_refresh_auto()
	if base_auto <= 0.0:
		special = ""
		spared = 0

## Share of the input buffer one good may fill, so a multi-input recipe can never be
## starved by one good filling the whole buffer.
func input_cap(good: String) -> int:
	if not recipe_in.has(good):
		return 0
	var need_total := 0
	for g in recipe_in:
		need_total += int(recipe_in[g])
	return maxi(int(recipe_in[good]), int(floor(float(input_capacity) * float(recipe_in[good]) / float(need_total))))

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

## One more of a fine good from every second batch (Fine works), and one more of anything from every n-th batch
## with a Fine gauge; `batch` counts from 0.
func _bonus(good: String, batch: int) -> int:
	var fine := 1 if extra and batch % 2 == 1 and FINE_GOODS.has(good) else 0
	return fine + (1 if part_every > 0 and batch % part_every == part_every - 1 else 0)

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
## work (`season` slows a self-running farm the way it slows its people).
## `treats`: the part of `operators` that comforts at home and a feast add. It counts even when every spot is taken.
func step(dt: float, operators: float, hero: float = 0.0, season: float = 1.0, treats: float = 0.0) -> void:
	var active := minf(operators - treats, float(spots)) + treats + own_rate() * season + hero
	if active <= 0.0:
		state = "no_operator"
	elif at_limit:
		state = "stock_reached"
	elif not has_inputs():
		state = "waiting_input"
	elif not output_fits():
		state = "output_full"
	else:
		state = "working"
		progress += dt * active * speed()
		var free_at := int(_rule("every", 0.0)) - 1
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
	if special != "" or spared > 0:
		out["special"] = special
		out["spared"] = spared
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
	var choice: Variant = data.get("special", "")
	var paid: Variant = data.get("spared", 0)
	if not choice is String or not paid is int or int(paid) < 0 or int(paid) > 100:
		return false
	if not set_special(choice):
		set_special("") # this machine no longer offers it: the town still loads
	# With Both ways a machine counts towards a free batch without a choice.
	var every := 0
	for offer in specials if can_specialise() else []:
		every = maxi(every, int(special_rules[offer].get("every", 0)))
	spared = mini(int(paid), maxi(0, every - 1))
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
	return true
