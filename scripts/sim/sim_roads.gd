extends RefCounted
## TRADE ROADS (owner, 2026-12-23: "random enemies like the nests but they appear, so that I need to send someone
## securing my trading routes" ... "a mechanism that simplifies this for me" ... "trading is valuable but risky, further
## towns are more lucrative but more risky").
## Where people trade, raiders settle now and then on the way they walk: a camp, like a small nest that was not there
## before. Nobody says so. The first Trader who comes by loses his load and runs home, unharmed. Then the road is closed: nobody
## walks into them again, and nothing is sold there until they are gone. What they took lies in their camp: whoever
## beats them, hero or Guards, brings it back and gets a bounty on top.
## The one thing to decide is how many Guards keep a road. They walk up and down on it by themselves, go for a camp
## there, and go home to heal when they are badly hurt. Out there a Guard can die, and he does not stand at the wall.
## TOWERS KEEP A ROAD (owner, 2026-12-30: "Now link the roads and walls too"): raiders settle nowhere where a tower of
## yours reaches, and they come that much less often the more of the road is watched. A road watched along all of it
## needs no Guards. Towers stand on walls, so the walls you build, and where, decide which roads are yours.
## A village further out pays more (sim_neighbors.pay), and its raiders come sooner, are more and are stronger.
## Figures: data/trade.json "roads".
const Unit = preload("res://scripts/sim/sim_unit.gd")
const Settlement = preload("res://scripts/systems/settlement.gd")
const Valley = preload("res://scripts/core/valley.gd")
const Trader = preload("res://scripts/sim/sim_trader.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
## Ids between those of the nests and of the attacks: the fight treats them like the infected of a nest.
const ID_BASE := 700
const IDS_A_ROAD := 16
const LEASH := 11.0
## A point of the road every so many metres.
const STEP := 2.0
## Guards on a road walk a little slower than people, so that they are often where the Traders are.
const PATROL := 2.4
const APART := 5.0
const REST := 0.4
const RESTED := 0.95
## Raiders lie round the middle of their camp: so far (metres) out of the reach of a tower it has to be.
const OUT_OF_REACH := 4.0
## They leave the first and the last points of a road alone.
const FIRST := 3
const LAST := 4
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## Village -> {id, center, units, enemies (the same list), engaged, level, cleared, loot, robbed, seen, size, grow}
var camps: Dictionary = {}
## Village -> seconds of trade on its road until the next camp; how many were beaten there; how many came.
var waits: Dictionary = {}
var clears: Dictionary = {}
var came: Dictionary = {}
## Village -> clock (seconds) when a Trader was last on the way there.
var _used: Dictionary = {}
var _roads: Dictionary = {}
## Village -> [place on the road (index), direction] of its Guards.
var _walk: Dictionary = {}
var _resting: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["trade"]["roads"]
	camps = {}
	waits = {}
	clears = {}
	came = {}
	_used = {}
	_roads = {}
	_walk = {}
	_resting = {}

func _now() -> float:
	return sim.clock.seconds()

func villages() -> Array:
	return sim.neighbors.order.filter(func(id): return sim.neighbors.is_valley(id) and sim.neighbors.opened(id))

func _tier(id: String) -> int:
	return sim.neighbors.danger(id) - 1

# --- the way there ----------------------------------------------------------------------------------------
## The points of the road from the edge of your land to the stall, as people walk it. Looked up again now and then.
func points(id: String) -> Array:
	var town = sim.settlement
	var key := [town.get_instance_id(), town.owned.size()]
	var row: Dictionary = _roads.get(id, {})
	if not row.is_empty() and row["key"] == key and _now() - float(row["at"]) < 60.0:
		return row["points"]
	if sim.neighbors.trade_slots() == 0 and on_road(id).is_empty() and not camps.has(id):
		return [] # nobody goes there
	var way: Array = town.worker_path(Settlement.HQ, sim.neighbors.post(id))
	var out: Array = []
	var before: Vector3 = Settlement.HQ
	var left := 0.0
	for p: Vector3 in way:
		var long := _gap(before, p)
		while left < long:
			out.append(before.lerp(p, left / long))
			left += STEP
		left -= long
		before = p
	# The part on your own land is behind the wall.
	var first := 0
	for i in out.size():
		if town.owned.has(Valley.section_at(out[i])):
			first = i + 1
	var whole := out
	out = out.slice(first)
	_roads[id] = {"key": key, "at": _now(), "points": out, "whole": whole}
	return out

## The whole way from HQ to the stall, for the map.
func whole(id: String) -> Array:
	points(id)
	return _roads.get(id, {}).get("whole", [])

# --- what the towers watch ----------------------------------------------------------------------------------
## [middle, reach] of every tower that stands.
var _tops: Array = []
var _tops_of := []
func tops() -> Array:
	var town = sim.settlement
	var now := [town.get_instance_id(), town.revision, sim.land.reach_factor(), sim.skills.power("e_range"), sim.blasts.far()]
	if now != _tops_of:
		_tops_of = now
		_tops = []
		for b in town.buildings:
			var level: Dictionary = town.level_spec(b["kind"], int(b.get("level", 1)))
			if level.has("range"):
				_tops.append([Vector3(b["rect"].get_center().x, 0, b["rect"].get_center().y), sim.combat._tower_reach(b, level)])
	return _tops

static func _under(p: Vector3, towers: Array) -> bool:
	for t in towers:
		var far: float = t[1] + OUT_OF_REACH
		if (p.x - t[0].x) * (p.x - t[0].x) + (p.z - t[0].z) * (p.z - t[0].z) <= far * far:
			return true
	return false

## For each point of the road: does a tower keep raiders away from there?
func watched_points(id: String) -> Array:
	var way := points(id)
	if way.is_empty():
		return []
	var row: Dictionary = _roads[id]
	var towers := tops()
	if not is_same(row.get("tops"), towers):
		row["tops"] = towers
		row["watched"] = way.map(func(p): return _under(p, towers))
		row["share"] = _share(way, row["watched"], [])
	return row["watched"]

## No place for a camp between your land and the town at its end, towers or not.
func is_short(id: String) -> bool:
	var many := points(id).size()
	return many > 0 and many <= FIRST + LAST

func _share(way: Array, under: Array, more: Array) -> float:
	var all := maxi(0, way.size() - FIRST - LAST)
	var kept := 0
	for i in all:
		if under[i + FIRST] or not more.is_empty() and _under(way[i + FIRST], more):
			kept += 1
	return 1.0 if all == 0 else float(kept) / float(all)

## The part of the road where nobody can settle, 0 to 1. `more`: towers that do not stand yet.
func watched(id: String, more: Array = []) -> float:
	var way := points(id)
	if way.is_empty():
		return 0.0
	var under := watched_points(id)
	return float(_roads[id]["share"]) if more.is_empty() else _share(way, under, more)

## Traders use it now, or did a moment ago.
func active(id: String) -> bool:
	return _now() - float(_used.get(id, -9999.0)) <= float(cfg["used"])

## The road whose line passes nearest to this point, within `reach` metres ("" = none).
func at_point(p: Vector3, reach: float) -> String:
	var best := ""
	var near := reach
	for id in villages():
		for q in points(id):
			if _gap(p, q) <= near:
				near = _gap(p, q)
				best = id
	return best

static func _gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# --- camps ------------------------------------------------------------------------------------------------
func closed(id: String) -> bool:
	return camps.has(id) and camps[id]["seen"]

func alive(id: String) -> int:
	return camps[id]["enemies"].filter(func(e): return e.is_alive()).size() if camps.has(id) else 0

## Camps you know of.
func known() -> Array:
	return camps.values().filter(func(camp): return camp["seen"])

func step(delta: float) -> void:
	_step_guards(delta)
	if sim.clock.ticks % 3 == 0:
		_step_traders()
	for id in camps.keys():
		_step_camp(id, delta)
	if sim.raids.enabled and not sim.raids.here():
		for id in villages():
			_step_wait(id, delta)

## Only a road that is used draws them.
func _step_wait(id: String, delta: float) -> void:
	if camps.has(id) or not active(id):
		return
	if not waits.has(id):
		waits[id] = maxf(float(cfg["first"]), _next_wait(id))
	waits[id] = float(waits[id]) - delta * (1.0 - watched(id))
	if float(waits[id]) <= 0.0:
		waits[id] = 20.0 # no good place now: again in a moment
		_settle(id)

func _lot(id: String, what: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, "road", id, what, int(came.get(id, 0))])
	return rng

func _next_wait(id: String) -> float:
	var span: Array = cfg["every"][_tier(id)]
	return _lot(id, "wait").randf_range(float(span[0]), float(span[1])) / maxf(0.1, 1.0 - sim.skills.power("f_roads"))

func _settle(id: String) -> bool:
	var way := points(id)
	var open: Array = []
	var under := watched_points(id)
	for i in range(FIRST, way.size() - LAST):
		var p: Vector3 = way[i]
		if under[i] or _gap(p, sim.hero.position) < 16.0 or sim.combat.blocked(p) or sim.nests.danger_at(p, 3.0) != "":
			continue
		if camps.values().any(func(camp): return _gap(camp["center"], p) < 14.0) or sim.guards.units.any(func(g): return g.is_alive() and _gap(g.position, p) < 8.0):
			continue
		open.append(p)
	if open.is_empty():
		return false
	var rng := _lot(id, "camp")
	var tier := _tier(id)
	var size: Array = cfg["sizes"][tier]
	var many := rng.randi_range(int(size[0]), int(size[1])) + mini(int(cfg["more_most"]), int(clears.get(id, 0)) / int(cfg["clears_per_more"]))
	camps[id] = _camp(id, open[rng.randi() % open.size()])
	for k in many:
		_add(id)
	came[id] = int(came.get(id, 0)) + 1
	return true

func _camp(id: String, at: Vector3) -> Dictionary:
	return {"id": -1, "road": id, "name": "Raiders", "center": Vector3(at.x, 0, at.z), "enemies": [], "engaged": false, "level": 1, "cleared": false, "loot": {}, "robbed": false, "seen": false, "grown": 0, "grow": float(cfg["grow"])}

func _kinds(id: String) -> Array:
	var minutes := _now() / 60.0
	var all: Dictionary = sim.combat.cfg["enemies"]
	return cfg["kinds"][_tier(id)].filter(func(kind): return _tier(id) == 2 or kind == "looter" or minutes >= float(all[kind]["from"]))

## One more in the camp.
func _add(id: String) -> void:
	var camp: Dictionary = camps[id]
	var k: int = camp["enemies"].size()
	if k >= IDS_A_ROAD:
		return
	var open := _kinds(id)
	_place(camp, k, open[_lot(id, "kind%d" % k).randi() % open.size()])

func _place(camp: Dictionary, k: int, kind: String):
	var id: String = camp["road"]
	var body: Dictionary = sim.combat.cfg["enemies"][kind].duplicate()
	body["hp"] = roundi(float(body["hp"]) * float(cfg["hp"][_tier(id)]))
	body["damage"] = roundi(float(body["damage"]) * float(cfg["damage"][_tier(id)]))
	var c: Vector3 = camp["center"]
	var angle := TAU * float(k) / 5.0 + float(k / 5) * 0.6
	var at := c + Vector3(cos(angle), 0, sin(angle)) * (1.7 + 1.1 * float(k / 5))
	var e := Unit.new()
	e.kind = kind
	e.configure(ID_BASE + maxi(0, sim.neighbors.order.find(id)) * IDS_A_ROAD + k, body, at if not sim.combat.blocked(at) else c)
	e.think = 0.1 * k
	e.bounds = Rect2(c.x - LEASH, c.z - LEASH, 2.0 * LEASH, 2.0 * LEASH)
	camp["enemies"].append(e)
	return e

func _step_camp(id: String, delta: float) -> void:
	var camp: Dictionary = camps[id]
	if not sim.neighbors.opened(id) or sim.settlement.owned.has(Valley.section_at(camp["center"])):
		_open(id, false) # the land there was claimed: they are gone
		return
	if sim.clock.ticks % 10 == 0 and _under(camp["center"], tops()):
		_open(id, false, true) # a tower was built that reaches them
		return
	if alive(id) == 0:
		_open(id, true)
		return
	if not camp["seen"] and sim.clock.ticks % 5 == 0:
		var see := float(cfg["seen"])
		if sim.hero.hp > 0 and _gap(sim.hero.position, camp["center"]) <= see or sim.guards.units.any(func(g): return g.is_alive() and not g.away and _gap(g.position, camp["center"]) <= see):
			_find(id)
			sim.emit_event({"type": "raiders_seen", "id": id, "position": camp["center"]})
	if int(camp["grown"]) < int(cfg["grow_most"]) and not camp["engaged"]:
		camp["grow"] = float(camp["grow"]) - delta
		if float(camp["grow"]) <= 0.0:
			camp["grow"] = float(cfg["grow"])
			camp["grown"] = int(camp["grown"]) + 1
			_add(id)

## Beaten (or land of yours now): what they had comes back, and the road is free.
func _open(id: String, won: bool, tower: bool = false) -> void:
	var camp: Dictionary = camps[id]
	var coins := 0
	var goods := {}
	if won:
		var bonus: float = 1.0 + sim.skills.power("f_roads", 1)
		coins = roundi(float(cfg["bounty"][_tier(id)]) * float(camp["enemies"].size()) * bonus)
		for good in cfg["goods"][_tier(id)]:
			goods[good] = roundi(float(cfg["goods"][_tier(id)][good]) * bonus)
		clears[id] = int(clears.get(id, 0)) + 1
		sim.neighbors.coins += coins
		sim.neighbors.add_friendship(id, int(cfg["thanks"][_tier(id)]))
	var back: Dictionary = camp["loot"].duplicate()
	for good in back:
		sim.nests.lost[good] = maxi(0, int(sim.nests.lost.get(good, 0)) - int(back[good]))
	camps.erase(id)
	waits[id] = _next_wait(id)
	if not back.is_empty():
		sim.nests.give(back)
	if not goods.is_empty():
		sim.nests.give(goods)
	sim.emit_event({"type": "road_open", "id": id, "won": won, "tower": tower, "coins": coins, "goods": goods, "back": back, "position": camp["center"]})

# --- Traders ----------------------------------------------------------------------------------------------
func _step_traders() -> void:
	for w in sim.workers:
		var phase := str(w.trade_leg.get("phase", ""))
		if not phase in ["village", "deposit"] or w.health_status != "healthy":
			continue
		if phase == "village":
			_used[str(w.trade_leg["stops"][int(w.trade_leg["stop"])]["village"])] = _now()
		if w.cargo <= 0:
			continue
		for id in camps:
			var camp: Dictionary = camps[id]
			if not camp["robbed"] and _gap(w.position, camp["center"]) <= float(cfg["robs"]) and not _kept(camp):
				_rob(w, id)
				break

## With Guards beside them or the hero in their camp they have other things to do.
func _kept(camp: Dictionary) -> bool:
	return camp["engaged"] or sim.guards.units.any(func(g): return g.is_alive() and not g.away and _gap(g.position, camp["center"]) <= 10.0)

func _rob(w, id: String) -> void:
	var camp: Dictionary = camps[id]
	if sim.skills.has("x_grip"): # he runs home with everything; the road is closed all the same
		camp["robbed"] = true
		w.trade_leg["order"] = ""
		sim.emit_event({"type": "robbed", "id": id, "worker": w.recruit_id, "goods": {}, "position": w.position, "from": camp["center"]})
		if str(w.trade_leg["phase"]) == "village":
			Trader.turn_home(w, sim)
		_find(id)
		return
	var goods := {w.cargo_kind: int(w.cargo)}
	camp["loot"][w.cargo_kind] = int(camp["loot"].get(w.cargo_kind, 0)) + int(w.cargo)
	camp["robbed"] = true
	sim.combat._count_lost(goods)
	w.cargo = 0
	w.cargo_kind = ""
	w.trade_leg["order"] = ""
	sim.emit_event({"type": "robbed", "id": id, "worker": w.recruit_id, "goods": goods, "position": w.position, "from": camp["center"]})
	if str(w.trade_leg["phase"]) == "village":
		Trader.turn_home(w, sim)
	_find(id)

## Everybody knows now: whoever is on the way there turns round.
func _find(id: String) -> void:
	camps[id]["seen"] = true
	for w in sim.workers:
		var leg: Dictionary = w.trade_leg
		if leg.is_empty() or not str(leg.get("phase", "")) in ["load_home", "village"]:
			continue
		if leg.get("stops", []).any(func(st): return str(st["village"]) == id):
			Trader.turn_home(w, sim)

# --- Guards -----------------------------------------------------------------------------------------------
func on_road(id: String) -> Array:
	return sim.guards.units.filter(func(g): return g.road == id)

## Guards who could be sent: not lent, not on a trip, on no other road.
func free_guards() -> Array:
	return sim.guards.ready().filter(func(g): return g.road == "")

## The one control: how many keep this road.
func set_guards(id: String, many: int) -> Dictionary:
	if not villages().has(id):
		return {"ok": false, "reason": "Find that village first."}
	many = clampi(many, 0, int(cfg["guards_most"]))
	var there := on_road(id)
	while there.size() > many:
		var g = there.pop_back()
		g.road = ""
		_turn(g)
	if there.size() < many:
		var free := free_guards()
		free.sort_custom(func(a, b): return [-a.hp, a.id] < [-b.hp, b.id])
		if free.is_empty():
			return {"ok": false, "reason": "No free Guard."}
		while there.size() < many and not free.is_empty():
			var g = free.pop_front()
			g.road = id
			_turn(g)
			there.append(g)
	return {"ok": true, "reason": ""}

func _turn(g) -> void:
	g.focus = {}
	g.route.clear()
	g.walk_timer = 0.0
	_resting.erase(g.id)

func _step_guards(delta: float) -> void:
	var here := {}
	for g in sim.guards.units:
		if g.road == "":
			continue
		if not sim.neighbors.places.has(g.road) or not sim.neighbors.opened(g.road):
			g.road = ""
			continue
		if not here.has(g.road):
			here[g.road] = []
		here[g.road].append(g)
		if _resting.has(g.id):
			if float(g.hp) >= float(g.max_hp) * RESTED:
				_resting.erase(g.id)
		elif float(g.hp) < float(g.max_hp) * REST:
			_resting[g.id] = true
	for id in here:
		var way := points(id)
		if way.is_empty():
			continue
		var walk: Array = _walk.get(id, [0.0, 1.0])
		var at: Vector3 = way[clampi(int(walk[0]), 0, way.size() - 1)]
		var up: Array = here[id].filter(func(g): return not _resting.has(g.id))
		# They go on once all who are well have come along.
		if not up.is_empty() and up.all(func(g): return _gap(g.position, at) <= APART):
			walk[0] = float(walk[0]) + float(walk[1]) * PATROL * delta / STEP
			if float(walk[0]) >= float(way.size() - 1):
				walk = [float(way.size() - 1), -1.0]
			elif float(walk[0]) <= 0.0:
				walk = [0.0, 1.0]
		_walk[id] = walk

## Where a Guard of a road belongs now.
func goal(g) -> Vector3:
	if _resting.has(g.id):
		return sim.guards.SPOT
	var id: String = g.road
	if closed(id):
		return camps[id]["center"]
	var way := points(id)
	if way.is_empty():
		return sim.guards.SPOT
	var at: Vector3 = way[clampi(int(_walk.get(id, [0.0, 1.0])[0]), 0, way.size() - 1)]
	var k := on_road(id).find(g)
	var beside := at + Vector3(cos(2.1 * k), 0, sin(2.1 * k)) * (0.0 if k <= 0 else 1.3)
	return beside if Valley.inside(beside, 1.0) and not sim.combat.blocked(beside) else at

func resting(g) -> bool:
	return _resting.has(g.id)

# --- for the screen ---------------------------------------------------------------------------------------
## 0 = nobody there, 1 = too few for what waits on such a road, 2 = enough. The part the towers watch needs nobody.
func kept(id: String) -> int:
	var there := on_road(id)
	var open := 1.0 - watched(id) if not points(id).is_empty() else 1.0
	if open <= 0.0 and not closed(id):
		return 2
	if there.is_empty():
		return 0
	var sum := 0
	for g in there:
		sum += sim.guards.strength(g)
	return 2 if float(sum) >= float(cfg["need"][_tier(id)]) * open else 1

func view() -> Array:
	var out: Array = villages().map(row)
	out.sort_custom(func(a, b): return a["danger"] < b["danger"] if a["danger"] != b["danger"] else sim.neighbors.order.find(a["id"]) < sim.neighbors.order.find(b["id"]))
	return out

func row(id: String) -> Dictionary:
	var free := free_guards().size()
	var many := on_road(id).size()
	return {"id": id, "name": sim.neighbors.stop_name(id), "danger": sim.neighbors.danger(id), "pay": snappedf(sim.neighbors.pay(id), 0.1), "guards": many, "kept": kept(id), "watched": watched(id), "short": is_short(id), "more": free > 0 and many < int(cfg["guards_most"]),
		"closed": closed(id), "raiders": alive(id) if closed(id) else 0, "loot": camps[id]["loot"].duplicate() if closed(id) else {}, "active": active(id), "camp": camps[id]["enemies"] if closed(id) else []}

# --- data and save (optional field) -----------------------------------------------------------------------
static func problem(content: Dictionary, goods: Dictionary) -> String:
	var data: Variant = content["trade"].get("roads")
	if not data is Dictionary:
		return "trade: missing roads"
	for key in ["pay", "every", "sizes", "hp", "damage", "kinds", "bounty", "goods", "thanks", "need"]:
		if not data.get(key) is Array or data[key].size() != 3:
			return "trade.roads.%s: one entry for each number of skulls" % key
	for key in ["first", "used", "clears_per_more", "more_most", "grow", "grow_most", "robs", "seen", "guards_most"]:
		if not (data.get(key) is int or data.get(key) is float) or float(data[key]) <= 0.0:
			return "trade.roads.%s: must be above 0" % key
	for i in 3:
		if data["every"][i].size() != 2 or float(data["every"][i][0]) > float(data["every"][i][1]) or data["sizes"][i].size() != 2 or int(data["sizes"][i][0]) > int(data["sizes"][i][1]) or int(data["sizes"][i][1]) + int(data["more_most"]) + int(data["grow_most"]) > IDS_A_ROAD:
			return "trade.roads: every and sizes are [least, most], a camp holds %d" % IDS_A_ROAD
		if data["kinds"][i].is_empty() or not data["kinds"][i].all(func(kind): return content["combat"]["enemies"].has(kind)) or not data["kinds"][i].has("looter"):
			return "trade.roads.kinds: known enemies, a looter among them"
		if not data["goods"][i].keys().all(func(good): return goods.has(good) and bool(goods[good].get("ledger", false))):
			return "trade.roads.goods: goods of the town"
	return ""

func snapshot() -> Dictionary:
	if waits.is_empty() and camps.is_empty() and came.is_empty():
		return {}
	var rows := {}
	for id in camps:
		var camp: Dictionary = camps[id]
		rows[id] = {"at": camp["center"], "loot": camp["loot"].duplicate(), "robbed": camp["robbed"], "seen": camp["seen"], "grown": camp["grown"], "grow": camp["grow"],
			"units": camp["enemies"].map(func(e): return [e.kind, e.hp])}
	return {"waits": waits.duplicate(), "clears": clears.duplicate(), "came": came.duplicate(), "camps": rows}

static func valid_data(data: Variant, places: Dictionary, enemies: Dictionary) -> bool:
	if not data is Dictionary:
		return false
	if data.is_empty():
		return true
	for key in ["waits", "clears", "came", "camps"]:
		if not data.get(key) is Dictionary or not data[key].keys().all(func(id): return places.has(id)):
			return false
	if not data["waits"].values().all(func(v): return v is float and is_finite(v) and absf(v) < 1.0e6):
		return false
	for key in ["clears", "came"]:
		if not data[key].values().all(func(v): return v is int and v >= 0 and v < 1000000):
			return false
	for id in data["camps"]:
		var row: Variant = data["camps"][id]
		if not row is Dictionary or not row.get("at") is Vector3 or not row["at"].is_finite() or not Valley.inside(row["at"], 0.5) or not row.get("loot") is Dictionary or not row.get("robbed") is bool or not row.get("seen") is bool:
			return false
		if not row.get("grown") is int or row["grown"] < 0 or row["grown"] > IDS_A_ROAD or not row.get("grow") is float or not is_finite(row["grow"]) or not row.get("units") is Array or row["units"].is_empty() or row["units"].size() > IDS_A_ROAD:
			return false
		if not row["loot"].keys().all(func(good): return Ledger.KINDS.has(good) and row["loot"][good] is int and row["loot"][good] > 0 and row["loot"][good] <= 10000):
			return false
		for u in row["units"]:
			if not u is Array or u.size() != 2 or not enemies.has(u[0]) or not u[1] is int or u[1] < 0 or u[1] > 5000:
				return false
	return true

func restore(data: Dictionary) -> void:
	camps = {}
	_used = {}
	_roads = {}
	_walk = {}
	_resting = {}
	waits = (data.get("waits", {}) as Dictionary).duplicate()
	clears = (data.get("clears", {}) as Dictionary).duplicate()
	came = (data.get("came", {}) as Dictionary).duplicate()
	for id in data.get("camps", {}):
		var row: Dictionary = data["camps"][id]
		var camp := _camp(id, row["at"])
		for key in ["robbed", "seen", "grown", "grow"]:
			camp[key] = row[key]
		camp["loot"] = row["loot"].duplicate()
		camps[id] = camp
		for k in row["units"].size():
			var e = _place(camp, k, row["units"][k][0])
			e.hp = mini(int(row["units"][k][1]), e.max_hp)
			if e.hp <= 0:
				e.state = "dead"
