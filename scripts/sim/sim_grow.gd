extends RefCounted
## THE TOWN GROWS BY ITSELF (owner, 2026-12-28: "I want people to automate and just do smart decisions"; picked "The town
## grows by itself", "Also build new houses", "Off, I switch it on"). One of the chores (sim_chores.gd "grow"). At each look
## it does one thing, the way the buttons do it and at the same price, only with goods to spare and never with coins:
##  1. a bed is free and the town can feed one more: it hires
##  2. else a new House beside the others, or the next level for all Houses, whichever gives more for its price
## It never hires or builds what the town could not feed for a day, stops at the number the player set and while a good part
## of the people has nothing to do, and waits while an attack is here and behind everything the player has in line.
const Growth = preload("res://scripts/sim/sim_growth.gd")
const Placement = preload("res://scripts/sim/sim_placement.gd")
const KIND := "house"
const NEAR := 5 # cells round a home where a new one may stand
const LANDS := 4 # lands looked through for a far place at one look
const TRIES := 3 # places judged at one look: each asks for all ways through the town
const LIFTS := 0.5 # a level counts for all Houses and makes better people: it may cost twice as much as one more House
const NEW_GOOD_DAYS := 5.0 # days in store of a good homes never used before and no machine here makes
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## What it is doing or waiting for, in one line ("" = nothing to tell). Not saved.
var says := ""
## What it saves up for (sim_chores.gd lets the machines make that much).
var wants := {}
var _spots: Array = []
var _spots_of := []
var _far: Array = [] # lands not looked at yet, the farthest from HQ last
var _next := 0

func configure(world) -> void:
	_world_ref = weakref(world)
	rest()

func rest() -> void:
	says = ""
	wants = {}
	_spots_of = []

func look() -> void:
	wants = {}
	says = _turn()

func _turn() -> String:
	if sim.settlement.land.number == 0:
		return ""
	if sim.combat_active or sim.raids.here():
		return "Waits until the attack is over"
	var town = sim.settlement
	var full: bool = sim.faction.living_count() >= sim.chores.most
	var enough: bool = full or many_idle()
	var blocker := Growth.hire_blocker(sim)
	if not enough and blocker.is_empty():
		return _hire()
	if town.sites.any(func(s): return s["kind"] == KIND):
		return "A home is being built"
	if not town.plans.is_empty() or not town.raises.is_empty():
		return "Comes after your own plans"
	if not enough and blocker["act"] != "build":
		return blocker["text"]
	var home := _any_house()
	var level: int = town.kind_level(KIND)
	var ways: Array = [] # [worth, level (1 = a new one), cost]
	var short := ""
	var better := ""
	if not enough:
		short = _too_little(_need(level))
		if short == "":
			var cost: Dictionary = town.cost(KIND)
			short = _never(cost)
			if short == "":
				ways.append([sim.skills.worth(cost), 1, cost])
	if not home.is_empty() and level < town.max_level(KIND):
		var cost: Dictionary = town.price(KIND, home["anchor"], level + 1)
		var lacks := _never(cost)
		if lacks == "":
			lacks = _too_little(_more_at(level + 1))
		if lacks == "":
			ways.append([sim.skills.worth(cost) * LIFTS, level + 1, cost])
		else:
			better = "Houses of level %d need more %s" % [level + 1, lacks.replace("_", " ")]
	if ways.is_empty():
		var why := "Needs more %s first" % short.replace("_", " ") if short != "" else "As many people as you set" if full else "Enough people: many have nothing to do" if enough else ""
		return ". ".join([why, better].filter(func(line): return line != ""))
	ways.sort_custom(func(a, b): return a[0] < b[0])
	wants = {}
	for way in ways:
		var new: bool = way[1] == 1
		if new and _no_place():
			continue
		if not sim.chores.spare(way[2]):
			wants = way[2]
			return "Saves up for a new House" if new else "Saves up for Houses of level %d" % way[1]
		if new:
			return "A new home is being built" if _build() else "Looks for a place for a new House"
		return "Houses go to level %d" % way[1] if _raise(home["anchor"]) else ""
	return "No free place on your land"

func _hire() -> String:
	var home := Growth.free_home(sim.housing)
	var more: Dictionary = {} if not sim.housing.residents_of(home).is_empty() else _need(sim.housing.level_of(sim.housing.building_of(home)))
	var left: int = sim.inventory.available("food") - Growth.HIRE_FOOD
	var a_day := ceili(sim.job_board.home_use("food") + float(more.get("food", 0.0)))
	if left < maxi(sim.chores.leave, a_day):
		wants = {"food": Growth.HIRE_FOOD + a_day}
		return "Needs more food first"
	var short := _too_little(more)
	if short != "":
		return "Needs more %s first" % short.replace("_", " ")
	return "Somebody new is coming" if Growth.arrive(sim, sim.clock.day_index(), "hire") else ""

## Even in the job where most have work, many have none. Only known while jobs are automatic.
func many_idle() -> bool:
	var auto = sim.autostaff
	return auto.enabled and auto.looks >= auto.LOOKS and auto.idle.values().min() > auto.SPARE

# --- can the town feed it -------------------------------------------------------------------------------------------
## What one House of this level uses a day.
func _need(level: int) -> Dictionary:
	var every: Dictionary = sim.config["content"]["tiers"].get("house_supply_every_days", {})
	var need: Dictionary = sim.housing._daily_need({"kind": KIND, "level": level})
	var out := {}
	for good in need:
		out[good] = float(need[good]) / float(maxi(1, int(every.get(good, 1))))
	return out

## What all Houses together use more a day once they have this level.
func _more_at(level: int) -> Dictionary:
	var now := _need(level - 1)
	var then := _need(level)
	var many := 0
	for id in sim.housing.house_ids():
		if sim.housing.building_of(id)["kind"] == KIND and not sim.housing.residents_of(id).is_empty():
			many += 1
	var out := {}
	for good in then:
		var each: float = then[good] - float(now.get(good, 0.0))
		if each > 0.0:
			out[good] = each * maxi(1, many)
	return out

## The first good the town could not give its homes for a day if they used that much more ("" = it can).
func _too_little(more: Dictionary) -> String:
	for good in more:
		var use: float = sim.job_board.home_use(good)
		var least: float = maxf(sim.chores.leave, use + float(more[good]))
		if use == 0.0 and not _made_here(good):
			least = maxf(least, float(more[good]) * NEW_GOOD_DAYS)
		if sim.inventory.available(good) < least:
			wants = {good: ceili(least)} # the town brings in or makes that much
			return good
	return ""

## A good of this price that is short and nobody here makes or gathers: waiting for it would be for nothing.
func _never(cost: Dictionary) -> String:
	for good in cost:
		if not sim.chores.spare({good: int(cost[good])}) and not _made_here(good):
			return good
	return ""

func _made_here(good: String) -> bool:
	return sim.job_board.RAW.has(good) or sim.stations.values().any(func(st): return st.recipe_out.has(good) and not st.paused)

func _any_house() -> Dictionary:
	for b in sim.settlement.buildings:
		if b["kind"] == KIND:
			return b
	return {}

# --- where it stands ------------------------------------------------------------------------------------------------
## Beside the Houses first: on land for homes (cheaper there), then the closest. With no room left there, or no House yet,
## the free place farthest from HQ (owner, 2026-12-28: "the farthest away from HQ is good enough"), so the middle stays
## free for machines; the next ones then stand beside that one. Nothing that grows is built over.
func _look_round() -> void:
	var town = sim.settlement
	var now := [sim.clock.day_index(), town.owned.size(), town.buildings.size(), town.sites.size()]
	if _spots_of == now:
		return
	_spots_of = now
	_next = 0
	var away := {}
	for b in town.buildings:
		if b["kind"] != KIND:
			continue
		for x in range(-NEAR, NEAR + 1):
			for y in range(-NEAR, NEAR + 1):
				var cell: Vector2i = b["anchor"] + Vector2i(x, y)
				away[cell] = mini(int(away.get(cell, 1000)), x * x + y * y)
	var rows: Array = []
	for cell in away:
		if _fits(cell):
			rows.append([0 if sim.land.more_beds(town.section_of(cell)) > 0 else 1, away[cell], cell.x, cell.y, cell])
	rows.sort()
	_spots = rows.map(func(row): return row[4])
	_far = town.owned.keys()
	_far.sort_custom(func(a, b): return _from_hq(a * 8 + Vector2i(4, 4)) < _from_hq(b * 8 + Vector2i(4, 4)))

func _fits(cell: Vector2i) -> bool:
	return sim.settlement._footprint_preview(KIND, cell, false)["ok"] and not Placement.grows_on(sim, KIND, cell, false)

func _from_hq(cell: Vector2i) -> float:
	return sim.settlement.cell_center(cell).distance_squared_to(sim.settlement.HQ)

## Is there nothing left to try? Goes on to the next far lands when it has to, a few at one look.
func _no_place() -> bool:
	_look_round()
	for i in LANDS:
		if _next < _spots.size() or _far.is_empty():
			break
		var land: Vector2i = _far.pop_back()
		var cells: Array = []
		for x in 8:
			for y in 8:
				var cell := land * 8 + Vector2i(x, y)
				if not _spots.has(cell) and _fits(cell):
					cells.append(cell)
		cells.sort_custom(func(a, b): return _from_hq(a) > _from_hq(b))
		_spots.append_array(cells)
	return _next >= _spots.size() and _far.is_empty()

func _build() -> bool:
	var town = sim.settlement
	var said: String = town.last_result
	var people: Array = sim.actor_points()
	var done := false
	for i in TRIES:
		if _no_place() or _next >= _spots.size(): # the rest at the next look
			break
		done = town.place_site(KIND, _spots[_next], false, people)
		if done:
			break
		_next += 1
	town.last_result = said
	if done:
		_begun()
	return done

func _raise(anchor: Vector2i) -> bool:
	var town = sim.settlement
	var said: String = town.last_result
	var done: bool = town.place_upgrade_site(anchor)
	town.last_result = said
	if done:
		_begun()
	return done

func _begun() -> void:
	sim.sync_sites()
	sim.emit_event({"type": "plan_started", "id": sim.settlement.sites.back()["id"], "kind": KIND})
