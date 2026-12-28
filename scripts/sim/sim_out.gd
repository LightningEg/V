extends RefCounted
## OUT ON THE LAND (owner, 2026-12-28: "Look at the engineers and settlers, they only do one thing"). Work of their own:
##  - SETTLERS live on a land of yours: they gather only there and bring one big load instead of many small ones.
##  - ENGINEERS raise a land: whatever its job gives, it gives more with every level, without an end.
##  - PIONEERS go ahead: they walk to the edge of a land that is not yours, look round there, and come back: it is seen,
##    costs less, and whoever lives in its nest is hurt already.
## All three happen by themselves with a switch on the People page (sim_chores: settle, raise, ahead) and by a tap on the
## card of a land. Everybody walks there for real. Engineers use goods only when the tap or the spare goods pay for it.
## Nobody dies of it. Never in land 0. Whoever goes along on a trip of the Guards walks by the same rules (go, there).
const Content = preload("res://scripts/core/content.gd")
const Valley = preload("res://scripts/core/valley.gd")
const PER_SQUARE := 1        # Settlers a square of land has room for
const LOADS := 4             # so many loads they bring at once
const OUT_OF := 3            # by itself at most every third Gatherer lives out there
const EVERY := 20
const THERE := 1.6
const PATIENCE := 900        # steps somebody may take to get there before it is given up
const LOOKING := 45.0        # seconds a Pioneer looks round
const PRICE := 0.7           # what the land costs then
const HURT := 0.75           # what the nest has left of its health
const PAUSE := 900           # steps between two lands Pioneers go to by themselves
const RAISE_SECONDS := 60.0
const LONGER := 1.12
const DEARER := 1.3
const MOST_LEVEL := 1000
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
## Land (sim: key()) -> ids of the Settlers who live there.
var homes := {}
## Lands whose number the player set: nothing is changed there by itself.
var mine := {}
## [{land, who, left}]: lands Engineers are raising; who -1 = nobody is on the way yet.
var works: Array = []
## [{land, who, left, away}]: Pioneers on the way or beyond the edge.
var scouts: Array = []
## Lands a Pioneer has been to.
var been := {}
var next_scout := 0
## Who is out: id -> {to, since}. They do nothing else until they are let go. Not saved: the lists above know.
var going := {}

func configure(world) -> void:
	_world_ref = weakref(world)
	homes = {}
	mine = {}
	works = []
	scouts = []
	been = {}
	next_scout = 0
	going = {}

func on() -> bool:
	return sim.settlement.land.number != 0

## One name for both squares of a land.
func key(s: Vector2i) -> Vector2i:
	var all: Array = sim.settlement.land.squares(s).duplicate()
	all.sort()
	return all[0]

func _mine(land: Vector2i) -> Array:
	return sim.settlement.land.squares(land).filter(func(s): return sim.settlement.owned.has(s))

func _rank(w) -> int:
	return Content.tier_rank(str(w.earned_tier))

# --- walking ----------------------------------------------------------------------------------------------------
## This person leaves what they do and walks there. What they carry they bring home first.
func go(w, to: Vector3) -> void:
	going[w.recruit_id] = {"to": to, "since": int(sim.clock.ticks), "down": false}

func there(id: int) -> bool:
	return going.has(id) and going[id].get("there", false)

func is_out(id: int) -> bool:
	return going.has(id)

func let_go(id: int) -> void:
	if not going.has(id):
		return
	var began: bool = going[id]["down"]
	going.erase(id)
	var w = sim.workers[id]
	w.away = false
	if began and w.health_status == "healthy":
		sim.combat._back_to_work(w)

## One step of somebody who is out (sim_world.tick_workers). False: they still finish what they carry.
func step_person(w, delta: float) -> bool:
	var way: Dictionary = going[w.recruit_id]
	if w.cargo > 0:
		return false
	if not way["down"] or w.gather_node != "" or not w.job.is_empty(): # also after they hid, or got another job
		sim.combat._drop_work(w)
		w.sleeping = false
		w.trip_active = false
		way["down"] = true
	w.state = "waiting"
	if w.away:
		return true
	way["there"] = false # they may have run for cover in between
	if _gap(w.position, way["to"]) <= THERE:
		w.route.clear()
		way["there"] = true
		return true
	if w.route.is_empty() or w.route_revision != sim.settlement.revision:
		if (int(sim.clock.ticks) + w.recruit_id) % 5 != 0 and w.route.is_empty():
			return true
		w.route.assign(sim.settlement.worker_path(w.position, way["to"]))
		w.route_revision = sim.settlement.revision
	w._travel(delta)
	return true

func _late(id: int) -> bool:
	return not going.has(id) or (not there(id) and int(sim.clock.ticks) - int(going[id]["since"]) > PATIENCE)

static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Where somebody stands on this land: the middle of the first square they can walk to.
func _stand(land: Vector2i) -> Vector3:
	for s in _mine(land):
		var p: Vector3 = sim.settlement.open_point_near(Valley.section_center(s))
		if sim.settlement.people_reach(p):
			return p
	return Vector3.INF

func _can_go(w) -> bool:
	return w.health_status == "healthy" and not w.away and not going.has(w.recruit_id) and not sim.combat.hides(w)

## Free Engineers or better for work out there, whoever has least else to do first. `lent`: also those who only help at
## a machine; the Masters stay.
func hands(tier: String, lent: bool = true) -> Array:
	var free: Array = sim.masters.free_for("").map(func(w): return w.recruit_id)
	var masters: Array = sim.masters.masters.values()
	var out: Array = sim.workers.filter(func(w): return _can_go(w) and _rank(w) >= Content.tier_rank(tier) and w.requested_role != "trader" and w.workplace == "" and not lives_out(w) and not masters.has(w.recruit_id) and (lent or free.has(w.recruit_id)))
	out.sort_custom(func(a, b):
		var ka := [0 if free.has(a.recruit_id) else 1, _rank(a), 0 if a.cargo == 0 else 1, a.recruit_id]
		var kb := [0 if free.has(b.recruit_id) else 1, _rank(b), 0 if b.cargo == 0 else 1, b.recruit_id]
		return ka < kb)
	return out

# --- settlers ---------------------------------------------------------------------------------------------------
var _lives := {} # id -> squares of their land, kept until something changes
var _lives_of := []

func _homes() -> Dictionary:
	var now := [homes.hash(), sim.settlement.owned.size()]
	if now != _lives_of:
		_lives_of = now
		_lives = {}
		for land in homes:
			for id in homes[land]:
				_lives[id] = _mine(land)
	return _lives

func lives_out(w) -> bool:
	return not homes.is_empty() and _homes().has(w.recruit_id)

## The squares somebody gathers on ([] = anywhere).
func squares_of(id: int) -> Array:
	return _homes().get(id, []) if not homes.is_empty() else []

## The middle of their land and how far it goes, for the choice of what to gather: {} = anywhere.
func ring(id: int) -> Dictionary:
	var all := squares_of(id)
	if all.is_empty():
		return {}
	var middle := Vector3.ZERO
	for s in all:
		middle += Valley.section_center(s) / float(all.size())
	return {"center": middle, "radius": 6.0 if all.size() == 1 else 10.0}

func room(land: Vector2i) -> int:
	return _mine(land).size() * PER_SQUARE if type_good(land) != "" else 0

func type_good(land: Vector2i) -> String:
	return str(sim.settlement.land.LAND_GOOD.get(sim.settlement.land.type_of(land), "")) if land != sim.settlement.land.HQ else ""

func settlers(land: Vector2i) -> Array:
	return homes.get(key(land), [])

func _could_settle() -> Array:
	var out := hands("settlers").filter(func(w): return w.requested_role in ["gatherer", "unassigned"])
	out.sort_custom(func(a, b): return [_rank(a), a.recruit_id] < [_rank(b), b.recruit_id])
	return out

func settle_problem(land: Vector2i) -> String:
	if not on() or _mine(land).is_empty():
		return "Pick a land of yours first."
	if room(land) == 0:
		return "Nothing to gather here."
	if settlers(land).size() >= room(land):
		return "No more room here."
	return "" if not _could_settle().is_empty() else "First: a Settler who gathers."

func settle(land: Vector2i, delta: int, by_hand: bool = true) -> Dictionary:
	land = key(land)
	if delta > 0:
		var why := settle_problem(land)
		if why != "":
			return {"ok": false, "reason": why}
		var w = _could_settle()[0]
		homes[land] = settlers(land) + [w.recruit_id]
		if w.requested_role != "gatherer":
			sim.faction.assign(w.recruit_id, "gatherer")
			w.request_role("gatherer")
		w.camp_id = ""
		sim.housing.apply_traits(w)
	else:
		if settlers(land).is_empty():
			return {"ok": false, "reason": "Nobody lives here."}
		_move_in(homes[land].back())
	if by_hand:
		mine[land] = true
	return {"ok": true, "reason": ""}

## They live in town again.
func _move_in(id: int) -> void:
	for land in homes.keys():
		homes[land].erase(id)
		if homes[land].is_empty():
			homes.erase(land)
	sim.housing.apply_traits(sim.workers[id])

func _settle_by_itself() -> void:
	var town = sim.settlement
	var gatherers: int = sim.workers.filter(func(w): return w.health_status == "healthy" and w.requested_role == "gatherer").size()
	var out_there := _homes().size()
	if out_there > gatherers / OUT_OF + 1: # fewer gather by now
		for land in homes.keys():
			if not mine.has(land):
				_move_in(homes[land].back())
				return
	if out_there >= gatherers / OUT_OF or _could_settle().is_empty():
		return
	var best := Vector2i.MAX
	var best_way := 0.0
	for s in town.owned:
		var land := key(s)
		if land != s and town.owned.has(land) or mine.has(land) or settlers(land).size() >= room(land) or not _grows(land):
			continue
		var way := _gap(Valley.section_center(s), town.HQ) / float(1 + settlers(land).size())
		if way > best_way: # the longest walks are saved first
			best = land
			best_way = way
	if best != Vector2i.MAX and best_way >= 10.0:
		settle(best, 1, false)

func _grows(land: Vector2i) -> bool:
	var all := _mine(land)
	return sim.fields._within(type_good(land)).any(func(node): return int(node["units"]) > 0 and all.has(Valley.section_at(node["point"])))

# --- raising a land ---------------------------------------------------------------------------------------------
func level(land: Vector2i) -> int:
	return sim.settlement.land.level_of(land)

func raise_cost(land: Vector2i) -> Dictionary:
	var town = sim.settlement
	var out := {}
	var job: String = town.land.job_of(land)
	var row: Dictionary = town.land.data["jobs"][job].get("raise", {}) if job != "" else {}
	for good in row:
		out[good] = ceili(float(row[good]) * pow(DEARER, level(land)))
	return out

func raise_seconds(land: Vector2i) -> float:
	return RAISE_SECONDS * pow(LONGER, level(land))

func work_at(land: Vector2i) -> Dictionary:
	for w in works:
		if w["land"] == key(land):
			return w
	return {}

func raise_problem(land: Vector2i, lent: bool = true) -> String:
	if not on() or _mine(land).is_empty() or land == sim.settlement.land.HQ:
		return "Pick a land of yours first."
	if raise_cost(land).is_empty():
		return "Pick a job for this land first."
	if not work_at(land).is_empty():
		return "Work is under way."
	if level(land) >= MOST_LEVEL:
		return "It cannot get any better."
	if hands("engineers", lent).is_empty():
		return "First: an Engineer who is not a Master."
	return "" if _stand(land).is_finite() else "Nobody can walk there."

func raise(land: Vector2i, lent: bool = true) -> Dictionary:
	var why := raise_problem(land, lent)
	if why != "":
		return {"ok": false, "reason": why}
	if not sim.inventory.transact(raise_cost(land), {}):
		return {"ok": false, "reason": "Not enough goods."}
	works.append({"land": key(land), "who": -1, "left": raise_seconds(land)})
	_send_engineer(works.back(), lent)
	return {"ok": true, "reason": "An Engineer is on the way."}

func _send_engineer(row: Dictionary, lent: bool = true) -> void:
	var who := hands("engineers", lent)
	var at := _stand(row["land"])
	if who.is_empty() or not at.is_finite():
		return
	row["who"] = who[0].recruit_id
	go(who[0], at)

func _step_works(delta: float) -> void:
	for row in works.duplicate():
		if _mine(row["land"]).is_empty():
			works.erase(row)
			let_go(int(row["who"]))
			continue
		var id := int(row["who"])
		if id >= 0 and (sim.workers[id].health_status != "healthy" or _late(id)):
			let_go(id)
			row["who"] = -1
		if int(row["who"]) < 0:
			if sim.clock.ticks % EVERY == 0:
				_send_engineer(row)
			continue
		if not there(id):
			continue
		row["left"] = float(row["left"]) - delta * sim.housing.work_bonus(sim.workers[id], "build")
		if float(row["left"]) <= 0.0:
			works.erase(row)
			sim.settlement.land.raise_level(row["land"], _mine(row["land"]))
			let_go(id)
			sim.settlement.land_changed(row["land"])
			sim.emit_event({"type": "land_raised", "section": row["land"], "level": level(row["land"])})

func _raise_by_itself() -> void:
	if not works.is_empty() or hands("engineers", false).is_empty():
		return
	var best := next_land(true)
	if best != Vector2i.MAX:
		raise(best, false)

## The goods the next land takes, for what the town keeps in store (sim_chores.wish).
func wants() -> Dictionary:
	if not works.is_empty() or hands("engineers", false).is_empty():
		return {}
	var best := next_land(false)
	return raise_cost(best) if best != Vector2i.MAX else {}

## The land raised the least, the nearest of them. `spare`: only those there are goods for.
func next_land(spare: bool) -> Vector2i:
	var town = sim.settlement
	var best := Vector2i.MAX
	for s in town.owned:
		var land := key(s)
		if s != land and town.owned.has(land) or s == town.land.HQ or town.land.job_of(s) == "" or (spare and not sim.chores.spare(raise_cost(land))):
			continue
		if best == Vector2i.MAX or [level(land), _gap(Valley.section_center(land), town.HQ), land] < [level(best), _gap(Valley.section_center(best), town.HQ), best]:
			best = land
	return best

# --- going ahead ------------------------------------------------------------------------------------------------
func scout_to(land: Vector2i) -> Dictionary:
	for row in scouts:
		if key(row["land"]) == key(land):
			return row
	return {}

func ahead_problem(s: Vector2i) -> String:
	var town = sim.settlement
	if not on() or not Valley.valid_section(s) or town.owned.has(s) or s == town.land.pass_at() or town.village_sections.has(s):
		return "Nothing to look at there."
	if been.has(key(s)):
		return "A Pioneer has been there."
	if not scout_to(s).is_empty():
		return "A Pioneer is on the way."
	if not town.land.squares(s).any(town.touches):
		return "It must touch land you own."
	if hands("pioneers").is_empty():
		return "First: a Pioneer who is not a Master."
	return "" if _edge(s).is_finite() else "Nobody can walk there."

## The last point on your land on the way to that one.
func _edge(s: Vector2i) -> Vector3:
	var town = sim.settlement
	for q in town.land.squares(s):
		for d in town.land.STEPS:
			if not town.owned.has(q + d):
				continue
			var c: Vector3 = Valley.section_center(q + d)
			for step in [3.0, 1.5, 0.0]:
				var p: Vector3 = town.open_point_near(c - Vector3(d.x, 0, d.y) * step)
				if town.people_reach(p):
					return p
	return Vector3.INF

func ahead(s: Vector2i) -> Dictionary:
	var why := ahead_problem(s)
	if why != "":
		return {"ok": false, "reason": why}
	var who = hands("pioneers")[0]
	scouts.append({"land": s, "who": who.recruit_id, "left": LOOKING, "away": false})
	go(who, _edge(s))
	return {"ok": true, "reason": "A Pioneer is on the way."}

func _step_scouts(delta: float) -> void:
	for row in scouts.duplicate():
		var id := int(row["who"])
		var w = sim.workers[id]
		if w.health_status != "healthy" or sim.settlement.owned.has(row["land"]) or (not row["away"] and _late(id)):
			scouts.erase(row) # hurt on the way, or the land is yours by now
			let_go(id)
			continue
		if not row["away"]:
			if there(id):
				row["away"] = true
				w.away = true
			continue
		row["left"] = float(row["left"]) - delta
		if float(row["left"]) <= 0.0:
			scouts.erase(row)
			let_go(id)
			next_scout = int(sim.clock.ticks) + PAUSE
			_found(row["land"])

func _found(s: Vector2i) -> void:
	var town = sim.settlement
	been[key(s)] = true
	var fresh: Array = town.land.squares(s).filter(func(q): return not town.is_revealed(q))
	for q in fresh:
		town.reveal(q)
		sim.emit_event({"type": "revealed", "section": q})
	if not fresh.is_empty():
		sim.neighbors.on_revealed(fresh)
	town.land.cheapen(s, PRICE)
	var hurt := false
	for q in town.land.squares(s):
		var nest: Dictionary = sim.nests.nest_at(q)
		if nest.is_empty() or nest["cleared"] or nest.has("pass"):
			continue
		hurt = true
		for e in nest["enemies"]:
			if e.is_alive():
				e.hp = mini(e.hp, maxi(1, roundi(float(e.max_hp) * HURT)))
	sim.emit_event({"type": "went_ahead", "section": s, "nest": hurt})

func _ahead_by_itself() -> void:
	if not scouts.is_empty() or int(sim.clock.ticks) < next_scout or hands("pioneers").is_empty():
		return
	var town = sim.settlement
	var best := Vector2i.MAX
	var best_worth := []
	for s in town.owned:
		for d in town.land.STEPS:
			var q: Vector2i = s + d
			if not Valley.valid_section(q) or town.owned.has(q) or been.has(key(q)) or q == town.land.pass_at() or town.village_sections.has(q):
				continue
			var worth := [Valley.depth(q), _gap(Valley.section_center(q), town.HQ), q]
			if best == Vector2i.MAX or worth < best_worth:
				best = q
				best_worth = worth
	if best != Vector2i.MAX:
		ahead(best)
		next_scout = int(sim.clock.ticks) + 100 # nobody could go: not asked again at once

# --- every step -------------------------------------------------------------------------------------------------
func step(delta: float) -> void:
	if not on():
		return
	if not works.is_empty():
		_step_works(delta)
	if not scouts.is_empty():
		_step_scouts(delta)
	var turn: int = int(sim.clock.ticks) % (EVERY * 3)
	if turn == 7:
		_tidy()
		if sim.chores.does("settle"):
			_settle_by_itself()
	elif turn == 7 + EVERY and sim.chores.does("raise"):
		_raise_by_itself()
	elif turn == 7 + 2 * EVERY and sim.chores.does("ahead"):
		_ahead_by_itself()

## Whoever is dead, has another job by now or lost the land lives there no more.
func _tidy() -> void:
	for land in homes.keys():
		for id in homes[land].duplicate():
			var w = sim.workers[id]
			if w.health_status == "dead" or w.requested_role != "gatherer" or w.workplace != "" or _mine(land).is_empty():
				_move_in(id)

## Somebody goes for good (the second city, sim_cities).
func leave(id: int) -> void:
	_move_in(id)
	for row in works:
		if row["who"] == id:
			row["who"] = -1
	scouts = scouts.filter(func(row): return row["who"] != id)
	let_go(id)

## What the card of a land draws.
func view(s: Vector2i) -> Dictionary:
	var now := work_at(s)
	var gone := scout_to(s)
	return {"settlers": settlers(s).size(), "room": room(s), "settle": settle_problem(s), "level": level(s), "cost": raise_cost(s), "raise": raise_problem(s), "working": {} if now.is_empty() else {"left": ceili(float(now["left"])), "there": there(int(now["who"]))}, "ahead": ahead_problem(s), "scout": {} if gone.is_empty() else {"away": gone["away"], "left": ceili(float(gone["left"]))}, "been": been.has(key(s))}

# --- save -------------------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if homes.is_empty() and mine.is_empty() and works.is_empty() and scouts.is_empty() and been.is_empty():
		return {}
	return {"homes": homes.duplicate(true), "mine": mine.keys(), "works": works.duplicate(true), "scouts": scouts.duplicate(true), "been": been.keys(), "next": next_scout}

static func valid_data(record: Variant, people: int) -> bool:
	if not record is Dictionary or record.is_empty():
		return record is Dictionary
	for name in ["mine", "been"]:
		if not record.get(name) is Array or not record[name].all(func(s): return s is Vector2i and Valley.valid_section(s)):
			return false
	if not record.get("homes") is Dictionary or not record.get("works") is Array or not record.get("scouts") is Array or not record.get("next") is int or int(record["next"]) < 0:
		return false
	var seen := {}
	for land in record["homes"]:
		if not land is Vector2i or not Valley.valid_section(land) or not record["homes"][land] is Array or record["homes"][land].is_empty() or record["homes"][land].size() > 8:
			return false
		for id in record["homes"][land]:
			if not id is int or id < 0 or id >= people or seen.has(id):
				return false
			seen[id] = true
	for row in record["works"] + record["scouts"]:
		if not row is Dictionary or not row.get("land") is Vector2i or not Valley.valid_section(row["land"]) or not row.get("who") is int or int(row["who"]) < -1 or int(row["who"]) >= people or not row.get("left") is float or not is_finite(row["left"]):
			return false
		if int(row["who"]) >= 0 and seen.has(row["who"]):
			return false
		seen[row["who"]] = true
	return record["scouts"].all(func(row): return row.get("away") is bool and int(row["who"]) >= 0)

## After the people.
func restore(record: Dictionary) -> void:
	configure(sim)
	homes = record.get("homes", {}).duplicate(true)
	for s in record.get("mine", []):
		mine[s] = true
	for s in record.get("been", []):
		been[s] = true
	works = record.get("works", []).duplicate(true)
	scouts = record.get("scouts", []).duplicate(true)
	next_scout = int(record.get("next", 0))
	for row in works:
		if int(row["who"]) >= 0:
			go(sim.workers[row["who"]], _stand(row["land"]))
	for row in scouts:
		go(sim.workers[row["who"]], _edge(row["land"]))
		if row["away"]:
			sim.workers[row["who"]].away = true
			going[row["who"]]["there"] = true
			going[row["who"]]["down"] = true
	sim.trips.people_again()
	for id in going:
		if _gap(sim.workers[id].position, going[id]["to"]) <= THERE:
			going[id]["there"] = true
	for land in homes:
		for id in homes[land]:
			sim.housing.apply_traits(sim.workers[id])
