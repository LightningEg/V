extends RefCounted
## SQUADS (owner, 2026-12-24: "I need to develop the mechanism of sending troops out for exploration or clearing").
## Guards you send to a land of the valley. What they do there follows from what is there: they look at land nobody has
## seen, clear a nest, or fetch what lies at a special place. They really walk and really fight, by the rules of
## sim_combat, and you may go along or stay at home. The hero is never needed.
## They meet a little way off, go in together, and come home by themselves when it is done or when they are badly hurt.
## Out there a Guard can die for good. Whoever comes back from a won fight earns stripes (sim_guards).
## Figures: data/squads.json. Design: logs/18 §4.
const Valley = preload("res://scripts/core/valley.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const TASKS := ["scout", "clear", "fetch"]
const STATES := ["out", "there", "home"]
## So close to the meeting point counts as there.
const THERE := 3.2
## How far from the middle of a nest they meet: out of reach of whoever sleeps in it.
const OFF_NEST := 12.0
const OFF_LOOK := 10.0
## On the way they only fight whoever is as near as this.
const AT_HAND := 6.0
const LOOK := 4.0
const MOST_SAVED := 16
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## [{id, task, section, state, members: [ids], crew, full: health they left with, goal: where they meet, time, won, hurt}]
var squads: Array = []
var next_id := 1

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["squads"]
	squads = []
	next_id = 1

func by_id(id: int) -> Dictionary:
	for q in squads:
		if q["id"] == id:
			return q
	return {}

func to(section: Vector2i) -> Dictionary:
	for q in squads:
		if q["section"] == section and q["state"] != "home":
			return q
	return {}

func members(q: Dictionary) -> Array:
	return q["members"].map(func(id): return sim.guards.by_id(id)).filter(func(g): return g != null)

# --- what the player sees before sending ----------------------------------------------------------------
## How many squads can be out at once: more with the Command skills.
func slots() -> int:
	return int(cfg["slots"]) + int(sim.skills.power("c_squads"))

## What Guards would do on that land ("" = nothing).
func task_for(s: Vector2i) -> String:
	var town = sim.settlement
	if not Valley.valid_section(s) or town.owned.has(s):
		return ""
	if not town.is_revealed(s):
		return "scout"
	if town.nest_sections.has(s):
		return "clear"
	return "fetch" if _find(s) else ""

func _find(s: Vector2i) -> bool:
	var p: Dictionary = sim.land.place_at(s)
	return not p.is_empty() and sim.land.on_map(sim.settlement, p) and str(sim.land.rule(p)["when"]) == "find" and not p["done"]

## Those who could go, the strongest first.
func ready() -> Array:
	var rows: Array = []
	for g in sim.roads.free_guards():
		var p := _power([g])
		rows.append([p[0] * p[1], g])
	rows.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1].id < b[1].id))
	return rows.map(func(row): return row[1])

func most() -> int:
	return mini(int(cfg["most"]) + int(sim.skills.power("c_size")), sim.roads.free_guards().size())

## [damage a second, health] of some Guards.
func _power(crew: Array, nest: Dictionary = {}) -> Array:
	var damage := 0.0
	var health := 0.0
	for g in crew:
		var gun: Dictionary = sim.combat.gun_of(g)
		damage += float(gun["damage"]) / (float(gun["weapon"]["windup"]) + float(gun["weapon"]["recover"])) * _suits(gun, nest)
		health += float(g.hp) * (1.0 + sim.skills.power("f_more"))
	return [damage, health]

## How well a gun does against those of a nest, by their health (sim_fits.gd).
func _suits(gun: Dictionary, nest: Dictionary) -> float:
	var all := 0.0
	var done := 0.0
	for e in nest.get("enemies", []):
		if e.is_alive() and sim.fits.counts(e):
			all += float(e.hp)
			done += float(e.hp) * sim.fits.through(e, gun["weapon"])
	return done / all if all > 0.0 else 1.0

func _nest_power(nest: Dictionary) -> Array:
	var all: Dictionary = sim.combat.cfg["enemies"]
	var rule: Dictionary = cfg["guess"]
	var damage := 0.0
	var health := 0.0
	for e in nest["enemies"]:
		if not e.is_alive():
			continue
		var r: Dictionary = all[e.kind]
		damage += float(e.damage_out) / (float(r["windup"]) + float(r["recover"])) * float(rule["boss_hits"] if bool(r.get("boss", false)) else rule["foe_hits"])
		health += float(e.hp)
	return [damage, health]

## "safe", "risky" or "strong" for these Guards against the nest there ("" without one).
func guess(s: Vector2i, crew: Array) -> String:
	if task_for(s) != "clear":
		return ""
	var ours := _power(crew, sim.nests.nest_at(s))
	var theirs := _nest_power(sim.nests.nest_at(s))
	var even: float = sqrt(ours[0] * ours[1] / maxf(1.0, theirs[0] * theirs[1]))
	return "safe" if even >= float(cfg["guess"]["safe"]) else ("risky" if even >= float(cfg["guess"]["risky"]) else "strong")

## So many as the card offers first: one to look, two to fetch, enough to be safe in a fight.
func wanted(s: Vector2i) -> int:
	var all := most()
	match task_for(s):
		"scout":
			return mini(1, all)
		"fetch":
			return mini(2, all)
	var crew := ready()
	for many in range(1, all + 1):
		if guess(s, crew.slice(0, many)) == "safe":
			return many
	return all

## Food for the way: salted fish (worth three breads), bread, or more plain food while the town has neither.
func price(many: int) -> Dictionary:
	var eats: float = float(many) * (1.0 - sim.skills.power("c_food"))
	var bread := ceili(eats * float(cfg["bread"]) - 0.0001)
	var fish := ceili(float(bread) / sim.housing.FISH_WORTH)
	if sim.inventory.available(sim.housing.FISH) >= fish:
		return {sim.housing.FISH: fish}
	return {"bread": bread} if sim.inventory.available("bread") >= bread else {"food": ceili(eats * float(cfg["food"]) - 0.0001)}

func problem(s: Vector2i, many: int) -> String:
	if task_for(s) == "":
		return "Nothing to do there."
	if not sim.settlement.is_revealed(s) and not beside_known(s):
		return "Look at the land before it first."
	if not to(s).is_empty() and s != sim.settlement.land.pass_at(): # there one squad is not enough
		return "A squad is on its way."
	if squads.size() >= slots():
		return "Your squad is out already." if slots() == 1 else "All %d squads are out." % slots()
	if sim.raids.here():
		return "After the attack."
	if many < 1 or many > most():
		return "No free Guard."
	var cost := price(many)
	for good in cost:
		if sim.inventory.available(good) < int(cost[good]):
			return "Not enough food for the way."
	return ""

func beside_known(s: Vector2i) -> bool:
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			if sim.settlement.is_revealed(s + Vector2i(x, y)):
				return true
	return false

# --- sending ----------------------------------------------------------------------------------------------
func send(s: Vector2i, many: int) -> Dictionary:
	var reason := problem(s, many)
	if reason != "":
		return {"ok": false, "reason": reason}
	var goal := _meeting(s, task_for(s))
	if not goal.is_finite():
		return {"ok": false, "reason": "No way there."}
	if not sim.inventory.transact(price(many), {}):
		return {"ok": false, "reason": "Not enough food for the way."}
	var crew := ready().slice(0, many)
	var q := {"id": next_id, "task": task_for(s), "section": s, "state": "out", "members": crew.map(func(g): return g.id), "crew": crew.size(),
		"full": crew.reduce(func(sum, g): return sum + g.max_hp, 0), "goal": goal, "time": 0.0, "won": false, "hurt": false}
	next_id += 1
	squads.append(q)
	for g in crew:
		g.squad = q["id"]
	_turn(q)
	sim.emit_event({"type": "squad_sent", "id": q["id"], "task": q["task"], "guards": crew.size()})
	return {"ok": true, "reason": "", "id": q["id"]}

func call_back(id: int) -> Dictionary:
	var q := by_id(id)
	if q.is_empty() or q["state"] == "home":
		return {"ok": false, "reason": "They are on the way home."}
	_go_home(q, true)
	return {"ok": true, "reason": "They come home."}

## Where they meet: on the way there, a little before a nest.
func _meeting(s: Vector2i, task: String) -> Vector3:
	var town = sim.settlement
	var nest: Dictionary = sim.nests.nest_at(s)
	var guarded: bool = not nest.is_empty() and not nest["cleared"]
	var middle: Vector3 = nest["center"] if guarded else Valley.section_center(s)
	if not guarded:
		if task == "fetch":
			middle = sim.land.spot(town, sim.land.place_at(s))
		middle = town.open_point_near(Vector3(middle.x, 0, middle.z))
	var way: Array = town.path(Settlement.HQ, middle, town.nav)
	if way.is_empty():
		way = town.path_toward(Settlement.HQ, middle, town.nav)
	if way.is_empty():
		return Vector3.INF
	if not guarded:
		return way[-1]
	var off := OFF_NEST if task == "clear" else OFF_LOOK
	for i in range(way.size() - 1, -1, -1):
		if _gap(way[i], middle) >= off:
			return way[i]
	return way[0]

static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## They set out one after the other: nobody looks for a long way in the same step as somebody else.
func _turn(q: Dictionary) -> void:
	var k := 0
	for g in members(q):
		if g.state != "down":
			g.state = "idle"
		g.focus = {}
		g.route.clear()
		g.walk_goal = g.position
		g.walk_timer = 0.15 * float(k)
		k += 1

func _go_home(q: Dictionary, hurry: bool) -> void:
	q["state"] = "home"
	q["time"] = 0.0
	q["hurt"] = hurry
	_turn(q)

# --- on the way (asked by sim_combat) ---------------------------------------------------------------------
## Where one of them belongs now.
func goal(g) -> Vector3:
	var q := by_id(g.squad)
	if q.is_empty() or q["state"] == "home":
		return sim.guards.SPOT
	var at: Vector3 = q["goal"]
	if q["state"] == "there":
		at = sim.nests.nest_at(q["section"]).get("center", at)
		if keeps(q):
			at = sim.warden.post(q["id"])
	var k: int = q["members"].find(g.id)
	if k <= 0:
		return at
	var beside := at + Vector3(cos(2.1 * k), 0, sin(2.1 * k)) * (1.3 + 0.3 * float(k / 3))
	return beside if Valley.inside(beside, 1.0) and not sim.combat.blocked(beside) else at

## A nest wakes for those who came for it, and for nobody who only walks by.
func wakes(g, nest: Dictionary) -> bool:
	var q := by_id(g.squad)
	return not q.is_empty() and q["state"] == "there" and nest.has("section") and nest["section"] == q["section"]

## Badly hurt or called back: they run and do not stop to fight.
func runs(g) -> bool:
	var q := by_id(g.squad)
	return not q.is_empty() and q["state"] == "home" and q["hurt"]

## At the pass the first two squads stand on the holes (sim_warden.gd).
func keeps(q: Dictionary) -> bool:
	return q["state"] == "there" and q["section"] == sim.settlement.land.pass_at() and sim.warden.post(q["id"]).is_finite()

## Does it go for that one? At the nest for all of them, on the way only for whoever is at hand.
func goes_for(g, foe) -> bool:
	var q := by_id(g.squad)
	return not q.is_empty() and not keeps(q) and (q["state"] == "there" or _gap(foe.position, g.position) <= AT_HAND)

## How fast they walk.
func pace() -> float:
	return 1.0 + sim.skills.power("c_march")

## The Master of the Herb garden: once a trip somebody who falls is carried home instead of dying.
func carried(g) -> bool:
	var q := by_id(g.squad)
	if q.is_empty() or not sim.skills.has("x_carry") and (q.get("kit", false) or not sim.masters.gives("herb_garden")):
		return false
	q["kit"] = true
	q["members"].erase(g.id)
	q["back"] = int(q.get("back", 0)) + 1
	_let_go(g)
	g.position = sim.guards.SPOT
	return true

## The Master of the Farm: they eat well on the way and heal.
func _rations() -> void:
	if sim.clock.ticks % 10 != 0 or not sim.masters.gives("farm") and not sim.skills.has("x_rest"):
		return
	for q in squads:
		if q["state"] != "there":
			for g in members(q):
				g.hp = mini(g.max_hp, g.hp + int(sim.masters.cfg["crafts"]["farm"]["heals"]))

func _over(q: Dictionary) -> void:
	squads.erase(q)
	sim.emit_event({"type": "squad_home", "id": q["id"], "task": q["task"], "section": q["section"], "won": q["won"], "hurt": q["hurt"], "back": int(q.get("back", 0)), "crew": q["crew"]})

func step(delta: float) -> void:
	if squads.is_empty():
		return
	_rations()
	for q in squads.duplicate():
		q["time"] = float(q["time"]) + delta
		var crew := members(q)
		if crew.is_empty():
			if int(q.get("back", 0)) > 0: # the last one was carried home
				_over(q)
				continue
			squads.erase(q)
			sim.emit_event({"type": "squad_lost", "id": q["id"], "task": q["task"], "section": q["section"]})
			continue
		q["members"] = crew.map(func(g): return g.id)
		match str(q["state"]):
			"out":
				_step_out(q, crew)
			"there":
				_step_there(q, crew)
			"home":
				_step_home(q, crew)

func _spent(q: Dictionary, crew: Array) -> bool:
	return float(crew.reduce(func(sum, g): return sum + g.hp, 0)) < float(q["full"]) * float(cfg["turn_back"])

func _step_out(q: Dictionary, crew: Array) -> void:
	if _spent(q, crew):
		_go_home(q, true)
		return
	if sim.clock.ticks % 5 == 0:
		_look(crew[0].position, LOOK)
	var there: int = crew.filter(func(g): return _gap(g.position, q["goal"]) <= THERE).size()
	if there == crew.size() or (there > 0 and float(q["time"]) > float(cfg["patience"])):
		_arrive(q)
	elif there == 0 and float(q["time"]) > float(cfg["patience"]) * 1.5:
		_go_home(q, false)
	elif there == 0:
		q.erase("since")
	else: # the first ones wait for the others, but not for ever
		q["since"] = q.get("since", q["time"])
		if float(q["time"]) - float(q["since"]) > float(cfg["waits"]):
			_arrive(q)

func _arrive(q: Dictionary) -> void:
	q.erase("since")
	var s: Vector2i = q["section"]
	match str(q["task"]):
		"scout":
			_look(Valley.section_center(s), float(cfg["scout_sees"]) * (1.0 + sim.skills.power("c_scout")))
			q["won"] = true
			if sim.skills.has("x_fetch"):
				sim.land.open_at(sim, s)
			_go_home(q, false)
		"fetch":
			q["won"] = sim.land.open_at(sim, s)
			_go_home(q, false)
		"clear":
			if sim.nests.nest_at(s).get("cleared", true): # somebody was quicker
				_go_home(q, false)
			else:
				q["state"] = "there"
				q["time"] = 0.0
				_turn(q)

func _step_there(q: Dictionary, crew: Array) -> void:
	if q["section"] == sim.settlement.land.pass_at() and sim.nests.nest_at(q["section"]).get("engaged", false):
		q["time"] = 0.0 # that is a long fight
	if sim.nests.nest_at(q["section"]).get("cleared", true):
		q["won"] = true
		for g in crew:
			sim.guards.fought(g)
		_go_home(q, false)
	elif _spent(q, crew) or float(q["time"]) > float(cfg["patience"]) * 1.5:
		_go_home(q, true)

## Whoever is on your land again goes back to the common order.
func _step_home(q: Dictionary, crew: Array) -> void:
	for g in crew:
		if sim.combat.inside(g.position) or float(q["time"]) > float(cfg["patience"]) * 2.0:
			q["members"].erase(g.id)
			_let_go(g)
			q["back"] = int(q.get("back", 0)) + 1
	if q["members"].is_empty():
		_over(q)

func _let_go(g) -> void:
	g.squad = 0
	g.route.clear()
	g.walk_goal = Vector3.INF

## What they see lifts the fog like the hero's own walk.
func _look(p: Vector3, radius: float) -> void:
	var fresh: Array = sim.settlement.reveal_around(p, radius)
	for section in fresh:
		sim.emit_event({"type": "revealed", "section": section})
	if not fresh.is_empty():
		sim.neighbors.on_revealed(fresh)

# --- for the screen -----------------------------------------------------------------------------------------
func health(q: Dictionary) -> float:
	return clampf(float(members(q).reduce(func(sum, g): return sum + g.hp, 0)) / maxf(1.0, float(q["full"])), 0.0, 1.0)

## Where the squad is: with its first one.
func place(q: Dictionary) -> Vector3:
	var crew := members(q)
	return crew[0].position if not crew.is_empty() else Settlement.HQ

# --- data and save (optional field) -------------------------------------------------------------------------
static func problem_in(content: Dictionary) -> String:
	var data: Variant = content.get("squads")
	if not data is Dictionary:
		return "squads: missing"
	for key in ["slots", "most", "bread", "food", "patience", "waits", "scout_sees", "stripe_gain", "turn_back"]:
		if not (data.get(key) is float or data.get(key) is int) or float(data[key]) <= 0.0:
			return "squads.%s: must be above 0" % key
	if int(data["most"]) > int(content["combat"]["guard_cap"]) or float(data["turn_back"]) >= 1.0 or float(data["scout_sees"]) > Valley.SECTION_SIZE.x:
		return "squads: most, turn_back or scout_sees too big"
	var guess_rule: Variant = data.get("guess")
	if not guess_rule is Dictionary or not ["safe", "risky", "foe_hits", "boss_hits"].all(func(key): return guess_rule.get(key) is float and guess_rule[key] > 0.0) or guess_rule["risky"] >= guess_rule["safe"]:
		return "squads.guess: safe above risky, foe_hits and boss_hits"
	if not data.get("stripes") is Array or data["stripes"].is_empty() or data["stripes"].size() > 5:
		return "squads.stripes: one to five"
	for i in data["stripes"].size():
		if int(data["stripes"][i]) <= (int(data["stripes"][i - 1]) if i > 0 else 0):
			return "squads.stripes: each needs more fights than the one before"
	return ""

func snapshot() -> Dictionary:
	if squads.is_empty() and next_id == 1:
		return {}
	return {"next": next_id, "squads": squads.map(func(q): return {"id": q["id"], "task": q["task"], "section": q["section"], "state": q["state"], "members": q["members"].duplicate(), "crew": q["crew"],
		"full": q["full"], "goal": q["goal"], "time": q["time"], "won": q["won"], "hurt": q["hurt"], "back": int(q.get("back", 0)), "kit": q.get("kit", false)})}

## `nests`: the sections that have one.
static func valid_data(record: Variant, guard_ids: Array, nests: Array) -> bool:
	if not record is Dictionary:
		return false
	if record.is_empty():
		return true
	if not record.get("next") is int or not record.get("squads") is Array or record["squads"].size() > MOST_SAVED:
		return false
	var ids := {}
	var used := {}
	for q in record["squads"]:
		if not q is Dictionary or not q.get("id") is int or ids.has(q["id"]) or q["id"] < 1 or q["id"] >= record["next"] or not q.get("task") in TASKS or not q.get("state") in STATES:
			return false
		ids[q["id"]] = true
		if not q.get("section") is Vector2i or not Valley.valid_section(q["section"]) or not q.get("goal") is Vector3 or not q["goal"].is_finite() or not q.get("time") is float or not is_finite(q["time"]) or q["time"] < 0.0:
			return false
		if (q["state"] == "there") and (q["task"] != "clear" or not nests.has(q["section"])):
			return false
		if not q.get("won") is bool or not q.get("kit", false) is bool or not q.get("hurt") is bool or not ["crew", "full", "back"].all(func(key): return q.get(key) is int and q[key] >= 0 and q[key] < 1000000):
			return false
		if not q.get("members") is Array or q["members"].is_empty() or q["members"].size() > int(q["crew"]):
			return false
		for id in q["members"]:
			if not id is int or not guard_ids.has(id) or used.has(id):
				return false
			used[id] = true
	return true

## After the guards and the nests.
func restore(record: Dictionary) -> void:
	next_id = int(record.get("next", 1))
	squads = record.get("squads", []).duplicate(true)
	for g in sim.guards.units:
		g.squad = 0
	for q in squads:
		for g in members(q):
			g.squad = q["id"]
		_turn(q)
