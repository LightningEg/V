extends RefCounted
## ATTACKS (owner, 2026-12-22: danger = "Real attacks", strength = "Time", "Break things kill people so i want
## guardtowers and gates"; after playing: "I want it to be random in smaller chunks. It does not have to be
## progressive, like 3 enemies comes from one side, 2 enemies comes from another, and then like one big wave that
## comes every like big interval of time").
## BANDS: one to three (sometimes on two sides at once), now and then, from anywhere, never more with time. One guard
## or one tower deals with them, they scratch buildings only lightly and walk off again after a while.
## GROWTH (owner, 2026-12-23: "I want the enemies to be a constant pressure on me not to expand too quickly or I will
## get eaten. So the enemy's goal in this game is to balance my growth"): the land you own is what makes a wave
## strong, land claimed a few minutes ago counts most, time only a little. Every claim also draws a group to the new
## land, and with more land the groups are larger and come more often. Who stays small is left nearly alone.
## The further out the land the more it draws (owner, 2026-12-23: "Bigger and more dangerous"): land in the rim
## (Valley.depth 2 and 3) counts as more than one, and more again while it is fresh. Home and the ring round it count
## as they always did.
## STRAYS: while the hero walks on wild rim land, one to three wander up to him now and then; away from there they
## lose him and turn back. They never come to the town.
## THE WAVE: rare, stronger with the land; side, strength and time are known long before. They come from one
## side of the player's land, go for the nearest building and break what is in their way (sim_combat). "Bring them
## now" calls it early for coins. Owner, 2026-12-23 ("Do all"): it comes in two or three pushes with a short breath
## between them, the quick ones first, a boss in the last.
## DANGER LEVELS (owner, 2026-12-27: "as time goes stronger stuff should happen", "fix all"): 1 to 10, one more every
## few minutes, in every run but land 0. Each makes everybody tougher, the waves larger and brings one new thing: new
## kinds, a thick hide (sim_hides.gd), a second side, a second boss. What the next level brings is told one level ahead;
## when a wave comes and from where stays a surprise. When the Warden falls it drops and climbs half as fast.
## WHAT THEY LEAVE (owner, 2026-12-28: "Attacks leave a prize", bigger for "A clean defence"): a beaten big attack leaves
## what beaten nests leave, and now and then gun parts or a machine part (sim_spoils.raid_leaves). Nothing broken: half
## as much again of everything. Paid off or walked away: nothing. Nobody gets stronger or comes more often for it.
## A bare SimWorld has attacks off; the game turns them on. Nothing happens while the game is closed.
const Unit = preload("res://scripts/sim/sim_unit.gd")
const Ledger = preload("res://scripts/core/slice_inventory.gd")
const Valley = preload("res://scripts/core/valley.gd")
const SIDES := {"north": Vector3(0, 0, -1), "east": Vector3(1, 0, 0), "south": Vector3(0, 0, 1), "west": Vector3(-1, 0, 0)}
const ID_BASE := 1000
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
var enabled := false
## Seconds of attacks-on play so far, and until the next one.
var clock := 0.0
var wait := 0.0
var side := "north"
## Attacks so far and how many were beaten.
var count := 0
var beaten := 0
## {} or {points, time, lost: buildings lost, pushes: how many of the queue belong to each push still to come,
## rest: seconds until the next push, calm: seconds since one of them was hit, leaves: what they leave when beaten} while they are here.
var raid: Dictionary = {}
var units: Array = []
## Still to walk in: kinds, first to last.
var queue: Array = []
var _gap := 0.0
## Seconds until the next band, and how many came so far. Their units stand in `units` with `band` set.
var band_wait := 0.0
var bands := 0
## Attacks paid off in a row: each makes the next one dearer, each one beaten takes one off.
var paid := 0
## Hired help called for the next (or this) attack.
var helped := 0
## Danger levels climbed so far (0 = level 1).
var danger := 0.0
var _seen_key := []
var _seen_each := 1
var _seen: Array = []

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]

func rules() -> Dictionary:
	return cfg["raids"]

func enable() -> void:
	if enabled:
		return
	enabled = true
	wait = float(rules()["first"]) + _luck_seconds()
	band_wait = float(rules()["bands"]["first"])
	side = _pick_side()
	sim.strategy.ammo_locker = maxi(sim.strategy.ammo_locker, mini(int(rules()["start_ammo"]), sim.strategy.locker_capacity()))

# --- danger levels --------------------------------------------------------------------------------------
func grows() -> bool:
	return sim.settlement.land.number != 0

func _climb(seconds: float) -> float:
	var rule: Dictionary = rules()["danger"]
	return seconds / float(rule["every"]) * (float(rule["slower"]) if sim.warden.beaten else 1.0)

## The level in so many seconds from now, 1 and more.
func level_in(seconds: float) -> int:
	return 1 + int(clampf(danger + _climb(seconds), 0.0, float(rules()["danger"]["top"]) - 1.0)) if grows() else 1

## Seconds until the next one, INF at the top.
func next_level_in() -> float:
	return (floorf(danger) + 1.0 - danger) / _climb(1.0) if grows() and level_in(0.0) < int(rules()["danger"]["top"]) else INF

## The level that brings a kind for the first time.
func comes_at(kind: String) -> int:
	return int(rules()["danger"]["kinds"].get(kind, 1))

func _known(kind: String, seconds: float) -> bool:
	return level_in(seconds - clock) >= comes_at(kind) if grows() else _minutes_at(seconds) >= float(cfg["enemies"][kind]["from"])

## What a level brings: {level, kinds: [names], hides: [{name, weapon}], more: ""}.
func brings(level: int) -> Dictionary:
	var rule: Dictionary = rules()["danger"]
	var out := {"level": level, "kinds": rule["kinds"].keys().filter(func(k): return int(rule["kinds"][k]) == level).map(func(k): return str(cfg["enemies"][k]["name"])), "hides": [], "more": ""}
	for h in sim.hides.all():
		if int(h["from"]) == level:
			out["hides"].append({"kind": h["kind"], "name": str(cfg["enemies"][h["kind"]]["name"]), "figures": sim.hides.figures(h)})
	if level == int(rule["two_sides"]):
		out["more"] = "Waves come from two sides"
	elif level == int(rule["two_bosses"]):
		out["more"] = "Two bosses in one wave"
	elif level == int(rule["always_boss"]):
		out["more"] = "A boss in every wave"
	return out

func _step_danger(delta: float) -> void:
	if not grows():
		return
	var before := level_in(0.0)
	danger = minf(danger + _climb(delta), float(rules()["danger"]["top"]) - 1.0)
	if level_in(0.0) > before:
		sim.emit_event({"type": "danger_rose", "level": level_in(0.0), "now": brings(level_in(0.0)), "next": brings(level_in(0.0) + 1)})

## The Warden fell: they lose heart.
func relief() -> void:
	danger = maxf(0.0, danger - float(rules()["danger"]["relief"]))

func here() -> bool:
	return not raid.is_empty()

## Somebody of a band or a wave is about.
func about() -> bool:
	return here() or not units.is_empty()

## What is left of the wave.
func alive() -> int:
	return queue.size() + units.filter(func(u): return u.is_alive() and not u.band).size()

## When land was claimed lately, by this clock (land in the rim more than once).
var claims: Array = []

func town_grew(section: Vector2i) -> void:
	if not enabled:
		return
	for i in _fresh(section):
		claims.append(clock)
	claims = claims.filter(func(at): return clock - at < float(rules()["fresh_seconds"])).slice(-36)
	if clock < float(rules()["bands"]["first"]) - float(rules()["bands"]["after_claim"]):
		return
	band_wait = minf(band_wait, float(rules()["bands"]["after_claim"]))
	var way := Vector3(section.x - 1, 0, section.y - 1) # HQ stands in section (1, 1)
	band_side = ("east" if way.x > 0.0 else "west") if absf(way.x) > absf(way.z) else ("south" if way.z > 0.0 else "north")

## Where the next group comes from when a claim drew it, "" else.
var band_side := ""

## How many ordinary lands one counts for, and how many fresh ones in its first minutes.
func _weight(section: Vector2i) -> float:
	var deep := Valley.depth(section)
	# A claim takes two squares now (settlement.with_it): one square counts less.
	return (float(rules()["rim_land"][deep - 2]) if deep >= 2 else 1.0) * (float(sim.settlement.land.data["with_it"]["danger"]) if grows() else 1.0)

func _fresh(section: Vector2i) -> int:
	var deep := Valley.depth(section)
	return int(rules()["rim_fresh"][deep - 2]) if deep >= 2 else 1

## What the town draws at that time, before luck. `more`: lands claimed right now on top.
func drawn_at(seconds: float, more: Array = []) -> float:
	var m := maxf(0.0, seconds - float(rules()["first"])) / 60.0
	var lands := -1.0
	for s in sim.settlement.owned:
		lands += _weight(s)
	var fresh := 0.0
	for s in more:
		lands += _weight(s)
		fresh += _fresh(s) if s == more[0] or not grows() else 0
	for at in claims:
		fresh += clampf(1.0 - (seconds - float(at)) / float(rules()["fresh_seconds"]), 0.0, 1.0)
	return (float(rules()["base"]) + float(rules()["per_minute"]) * m + float(rules()["per_land"]) * lands + float(rules()["per_land_2"]) * lands * lands + float(rules()["fresh_land"]) * fresh) * (1.0 + float(rules()["danger"]["more"]) * float(level_in(seconds - clock) - 1))

## The same number taken apart, for Town -> Plan: {time, land, fresh} in attackers, and danger as a factor.
func parts_of_strength() -> Dictionary:
	var up := 1.0 + float(rules()["danger"]["more"]) * float(level_in(0.0) - 1)
	var fresh := 0.0
	for at in claims:
		fresh += clampf(1.0 - (clock - float(at)) / float(rules()["fresh_seconds"]), 0.0, 1.0)
	fresh *= float(rules()["fresh_land"])
	var time := float(rules()["base"]) + float(rules()["per_minute"]) * maxf(0.0, clock - float(rules()["first"])) / 60.0
	var land := drawn_at(clock) / up - time - fresh
	return {"time": time + minf(0.0, land), "fresh": fresh, "land": maxf(0.0, land), "danger": up}

## So much stronger they get for one land more, in ordinary attackers.
func price_of_land(section: Vector2i) -> int:
	var more := [section]
	var second: Vector2i = sim.settlement.with_it(section)
	if second != sim.settlement.NO_SQUARE:
		more.append(second)
	return maxi(1, roundi(drawn_at(clock, more) - drawn_at(clock)))

## Strength of an attack that comes when the clock stands at `seconds`.
func points_at(seconds: float) -> int:
	return maxi(1, roundi(drawn_at(seconds) * (1.0 + float(rules()["luck"]) * (_roll("size") * 2.0 - 1.0))))

func next_points() -> int:
	return points_at(clock + wait)

## How strong everyone is made when there would be too many to walk in.
func _scale(points: int) -> float:
	return maxf(1.0, float(points) / float(int(rules()["most_units"]) * 1.6))

func _roll(what: String) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, count, what])
	return rng.randf()

func _pick_side() -> String:
	var open: Array = SIDES.keys().filter(func(s): return _spawn_point(s).is_finite())
	if open.is_empty():
		return "north"
	if open.size() > 1:
		open.erase(side if count > 0 else "")
	return open[int(_roll("side") * open.size()) % open.size()]

## Out there on that side: past the last owned section, free of walls and water. INF when there is no such place.
func _spawn_point(which: String) -> Vector3:
	if _spawn_seen.get("land") != [sim.settlement.get_instance_id(), sim.settlement.revision]:
		_spawn_seen = {"land": [sim.settlement.get_instance_id(), sim.settlement.revision]}
	if not _spawn_seen.has(which):
		_spawn_seen[which] = _find_spawn(which)
	return _spawn_seen[which]

var _spawn_seen := {}
func _find_spawn(which: String) -> Vector3:
	var dir: Vector3 = SIDES[which]
	var far := -INF
	var lane := 0.0
	for s in sim.settlement.owned:
		var c: Vector3 = Valley.section_center(s)
		var d := c.dot(dir) + 8.0
		var along := c.x if dir.x == 0.0 else c.z
		# Of the sections furthest out the middle one, whatever order they were claimed or loaded in.
		if d > far + 0.01 or (d > far - 0.01 and (absf(along) < absf(lane) - 0.01 or (absf(along) < absf(lane) + 0.01 and along < lane))):
			far = maxf(far, d)
			lane = along
	for step in range(0, 12):
		var out := far + float(rules()["distance"]) - float(step)
		for shift in [0.0, 4.0, -4.0, 8.0, -8.0]:
			var p: Vector3 = dir * out + (Vector3(lane + shift, 0, 0) if dir.x == 0.0 else Vector3(0, 0, lane + shift))
			if Valley.inside(p, 2.0) and not sim.combat.blocked(p):
				return p
	return Vector3.INF

func spawn_point() -> Vector3:
	var p := _spawn_point(side)
	return p if p.is_finite() else sim.settlement.HQ + SIDES[side] * 20.0

## Who comes for so many points, by the time played: small packs whose members help each other (raids.packs), until
## the points are used up. Same seed, same attack.
func party(points: int, minutes: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, count, "party"])
	var packs: Array = []
	for pack in rules()["packs"]:
		if pack["kinds"].all(func(k): return _known(k, minutes * 60.0)):
			# Those with a thick hide come in numbers: the right weapon has something to do.
			var thick: bool = pack["kinds"].any(func(k): return not sim.hides.of(k, level_in(minutes * 60.0 - clock)).is_empty())
			packs.append([pack["kinds"], float(pack["weight"]) * (float(cfg["hides"]["many"]) if thick else 1.0), pack["kinds"].reduce(func(sum, k): return sum + int(cfg["enemies"][k]["points"]), 0)])
	var out: Array = []
	var boss := boss_of(count)
	var left := points if boss == "" else int(float(points) * float(rules()["boss_escort"]))
	while left > 0 and out.size() < int(rules()["most_units"]):
		packs = packs.filter(func(pack): return pack[2] <= left)
		var pick: float = rng.randf() * packs.reduce(func(sum, pack): return sum + pack[1], 0.0)
		for pack in packs:
			pick -= pack[1]
			if pick <= 0.0 or pack == packs[-1]:
				out += pack[0]
				left -= pack[2]
				break
	out = out.slice(0, int(rules()["most_units"]))
	if boss != "":
		out.insert(out.size() / 2, boss)
		if level_in(minutes * 60.0 - clock) >= int(rules()["danger"]["two_bosses"]):
			var all := _bosses()
			out.insert(out.size() / 2, all[(all.find(boss) + 1) % all.size()])
	return out

## CROWDS (owner, 2026-12-28: "bigger crowds of weak monsters", for the strong moves that hit many, "without making it
## harder for me"): from some danger level on a Walker or Runner comes as two, three or four weak ones that together have
## less health and hit less hard than the one did. How many each one is, for this party: 1 = as before.
func crowd_of(kinds: Array, level: int) -> int:
	var c: Dictionary = rules()["crowd"]
	var small: int = kinds.filter(func(k): return c["of"].has(k)).size()
	var each: int = 1 + c["from"].filter(func(at): return level >= int(at)).size() if grows() else 1
	return clampi((int(c["most"]) - (kinds.size() - small)) / maxi(1, small), 1, each)

func in_crowd(kinds: Array, each: int) -> Array:
	var out: Array = []
	for k in kinds:
		for i in each if rules()["crowd"]["of"].has(k) else 1:
			out.append(k)
	return out

func _bosses() -> Array:
	return cfg["enemies"].keys().filter(func(k): return bool(cfg["enemies"][k].get("boss", false)) and not cfg["enemies"][k].has("only"))

## The boss that leads attack number `index` (0 = the first), "" for most of them.
func boss_of(index: int) -> String:
	if (index + 1) % int(rules()["boss_every"]) != 0 and level_in(0.0 if here() else wait) < int(rules()["danger"]["always_boss"]):
		return ""
	var all := _bosses()
	return all[(int(sim.seed_value) + (index + 1) / int(rules()["boss_every"])) % all.size()]

func _minutes_at(seconds: float) -> float:
	return seconds / 60.0

## Who comes next (or who is still here): kind -> how many.
func coming() -> Dictionary:
	var list: Array = []
	if here():
		list = queue + units.filter(func(u): return u.is_alive() and not u.band).map(func(u): return u.kind)
	else:
		var key := [count, next_points(), int(_minutes_at(clock + wait) * 60.0)]
		if key != _seen_key:
			_seen_key = key
			_seen = party(next_points(), _minutes_at(clock + wait))
			_seen_each = crowd_of(_seen, level_in(wait))
			_seen = in_crowd(_seen, _seen_each)
		list = _seen
	var out := {}
	for kind in cfg["enemies"]:
		if list.has(kind):
			out[kind] = list.count(kind)
	return out

func step(delta: float) -> void:
	if not enabled:
		return
	clock += delta
	_step_danger(delta)
	_step_bands(delta)
	_step_strays(delta)
	if not here():
		wait -= delta
		if wait <= 0.0:
			_arrive()
		return
	raid["time"] = float(raid["time"]) + delta
	raid["calm"] = float(raid.get("calm", 0.0)) + delta
	if not queue.is_empty():
		_step_queue(delta)
	if alive() == 0:
		_end(true)
	elif float(raid["time"]) >= float(rules()["patience"]) or float(raid["calm"]) >= bored_after():
		_end(false)

## Lets them in one by one, push after push. When nobody of them stands any more the next ones come sooner.
func _step_queue(delta: float) -> void:
	_gap -= delta
	var rest := float(raid.get("rest", 0.0))
	if rest > 0.0:
		rest = maxf(0.0, (rest if units.any(func(u): return u.is_alive() and not u.band) else minf(rest, float(rules()["push_soon"]))) - delta)
		raid["rest"] = rest
		if rest > 0.0:
			return
		sim.emit_event({"type": "raid_push", "side": side, "left": raid["pushes"].size(), "position": spawn_point()})
	if _gap > 0.0:
		return
	_gap = float(rules()["spawn_gap"]) / float(raid.get("crowd", 1)) # a crowd comes as a crowd
	_enter(str(queue.pop_front()))
	var pushes: Array = raid.get("pushes", [])
	if not pushes.is_empty():
		pushes[0] = int(pushes[0]) - 1
		if int(pushes[0]) <= 0:
			pushes.pop_front()
			raid["rest"] = float(rules()["push_gap"]) if not pushes.is_empty() else 0.0

## Nobody hits them for so long: they have done enough and go. The stronger the wave, the longer it stays.
func bored_after() -> float:
	return float(rules()["bored"]) + float(rules()["bored_per_point"]) * float(raid["points"])

## One of them was hit: somebody stands up to them, so they stay.
func struck() -> void:
	if here():
		raid["calm"] = 0.0

## The party in the order it walks in, and how many belong to each push: the quickest first, the boss in the last.
func in_pushes(kinds: Array) -> Dictionary:
	var most := clampi(ceili(float(kinds.size()) / float(rules()["push_units"])), 1, int(rules()["pushes"]))
	var sizes: Array = []
	for i in most:
		sizes.append((kinds.size() + i) / most) # what does not divide goes to the later ones
	var rest := kinds.duplicate()
	var out: Array = []
	for i in int(sizes[0]) if most > 1 else 0:
		var best := 0
		for k in rest.size():
			if float(cfg["enemies"][rest[k]]["speed"]) > float(cfg["enemies"][rest[best]]["speed"]):
				best = k
		out.append(rest.pop_at(best))
	var bosses := rest.filter(func(k): return bool(cfg["enemies"][k].get("boss", false)))
	rest = rest.filter(func(k): return not bosses.has(k))
	for boss in bosses:
		rest.insert(rest.size() - (int(sizes[-1]) - 1) / 2, boss)
	return {"queue": out + rest, "pushes": sizes}

func _arrive() -> void:
	var points := points_at(clock)
	raid = {"points": points, "time": 0.0, "lost": 0, "scale": _scale(points), "boss": boss_of(count), "rest": 0.0, "calm": 0.0}
	if level_in(0.0) >= int(rules()["danger"]["two_sides"]):
		raid["side2"] = _other_side()
	var comes := party(points, _minutes_at(clock))
	var leaves: Dictionary = sim.spoils.raid_leaves(comes, points)
	if not leaves.is_empty():
		raid["leaves"] = leaves
	raid["crowd"] = crowd_of(comes, level_in(0.0))
	var order := in_pushes(in_crowd(comes, raid["crowd"]))
	queue = order["queue"]
	raid["pushes"] = order["pushes"]
	units = units.filter(func(u): return u.band)
	_gap = 0.0
	for village in rules()["friends"]:
		if sim.neighbors.found(village):
			for i in sim.neighbors.friend_level(village):
				sim.guards.lend(str(rules()["friends"][village]), "friend")
	sim.emit_event({"type": "raid_started", "side": side, "points": points, "count": queue.size(), "position": spawn_point()})

## A second way in, "" when there is none.
func _other_side() -> String:
	var open: Array = SIDES.keys().filter(func(s): return s != side and _spawn_point(s).is_finite())
	return open[int(_roll("side2") * open.size()) % open.size()] if not open.is_empty() else ""

func _enter(kind: String) -> void:
	var k := queue.size() + count % 7 # by its place in the party, so a loaded game goes on the same
	var from := spawn_point()
	if str(raid.get("side2", "")) != "" and queue.size() % 2 == 1 and _spawn_point(raid["side2"]).is_finite():
		from = _spawn_point(raid["side2"])
	var at := from + Vector3(float((k * 5) % 7) - 3.0, 0, float((k * 3) % 5) - 2.0) * 0.8
	var u = _make(ID_BASE + queue.size(), kind, at if not sim.combat.blocked(at) else from)
	var made := figures(kind, float(raid["scale"]), _minutes_at(clock), int(raid.get("crowd", 1)))
	u.max_hp = made[0]
	u.hp = u.max_hp
	if int(raid.get("crowd", 1)) > 1 and rules()["crowd"]["of"].has(kind):
		_make_small(u)
	u.damage_out = made[1]

## [health, damage] of one that comes in a wave of this scale at that time.
func figures(kind: String, scale: float, minutes: float, each: int = 1) -> Array:
	var tough := scale
	if bool(cfg["enemies"][kind].get("boss", false)):
		tough = 1.0 + float(rules()["boss_growth"]) * minutes
	var up := float(level_in(minutes * 60.0 - clock) - 1)
	if up > 0.0:
		tough = (1.0 if bool(cfg["enemies"][kind].get("boss", false)) else tough) * (1.0 + float(rules()["danger"]["tougher"]) * up)
	var hurts := sqrt(scale) * (1.0 + float(rules()["danger"]["hurts"]) * up)
	if each > 1 and rules()["crowd"]["of"].has(kind):
		tough *= float(rules()["crowd"]["hp"]) / float(each)
		hurts *= float(rules()["crowd"]["damage"]) / float(each)
	return [maxi(1, int(float(cfg["enemies"][kind]["hp"]) * tough)), maxi(1, int(float(cfg["enemies"][kind]["damage"]) * hurts))]

## One of a crowd is smaller, to see and to stand beside.
func _make_small(u) -> void:
	u.small = true
	u.radius *= SMALL
const SMALL := 0.8

## The small groups grow too, but slowly: a tower and two Guards stay enough for long.
func _harden(u) -> void:
	u.max_hp = roundi(float(u.max_hp) * (1.0 + float(rules()["danger"]["bands"]) * float(level_in(0.0) - 1)))
	u.hp = u.max_hp

## Some more beside one who is here (a Brood mother). They belong to the same wave.
func hatch(from, kind: String, many: int) -> void:
	var id := ID_BASE + 100 # apart from the ones of the wave, whose number is their place in it
	for u in units:
		id = maxi(id, u.id + 1)
	for i in many:
		if id > ID_BASE + 300:
			return
		var turn: float = TAU * float(i) / float(many) + from.facing.x
		var at: Vector3 = from.position + Vector3(cos(turn), 0, sin(turn)) * (from.radius + 0.5)
		var u = _make(id, kind, at if not sim.combat.blocked(at) else from.position)
		u.home = from.home
		u.band = from.band
		u.left = from.left
		var made := figures(kind, float(raid["scale"]) if here() else 1.0, _minutes_at(clock))
		u.max_hp = made[0]
		u.hp = u.max_hp
		u.damage_out = made[1]
		id += 1

func _make(id: int, kind: String, at: Vector3):
	var u := Unit.new()
	u.kind = kind
	u.configure(id, cfg["enemies"][kind], at)
	u.active = true
	u.state = "chase"
	units.append(u)
	return u

func _end(won: bool, bought: bool = false) -> void:
	var points := int(raid["points"])
	var lost := int(raid["lost"])
	var coins := points * int(rules()["coins_per_point"]) if won else 0
	var clean: bool = won and lost == 0 and sim.spoils.on()
	coins = _more(coins, clean)
	sim.neighbors.coins += coins
	var boss := str(raid.get("boss", ""))
	var found := {}
	if won and boss != "":
		for good in rules()["boss_reward"]:
			found[good] = _more(int(rules()["boss_reward"][good]), clean)
		sim.nests.give(found)
	var leaves := left_behind() if won else {}
	var better: Array = sim.spoils.take_in(leaves)
	raid = {}
	units = units.filter(func(u): return u.band)
	queue = []
	beaten += 1 if won else 0
	paid = paid + 1 if bought else maxi(0, paid - 1)
	_next(minf(float(lost) * float(rules()["breather"]), float(rules()["breather_most"])))
	sim.combat.raid_over()
	sim.guards.send_home()
	sim.emit_event({"type": "raid_over", "won": won, "paid": bought, "lost": lost, "coins": coins, "boss": boss, "goods": found, "leaves": leaves, "clean": clean, "better": better})

func _more(n: int, clean: bool) -> int:
	return ceili(float(n) * float(rules()["leaves"]["clean"])) if clean else n

## What they would leave as things stand now: {id: units}.
func left_behind() -> Dictionary:
	var out := {}
	for id in raid.get("leaves", {}):
		out[id] = _more(int(raid["leaves"][id]), int(raid["lost"]) == 0)
	return out

## The next one. A town that lost buildings gets more time to stand up again.
func _next(more: float) -> void:
	count += 1
	helped = 0
	side = _pick_side()
	wait = minf(float(rules()["every"]) + _luck_seconds() + more, float(rules()["every"]) + float(rules()["every_luck"]))
	band_wait = maxf(band_wait, float(rules()["bands"]["rest"]))

## Nobody is told when the next one comes (owner, 2026-12-23: "I want it to happen randomly in an interval").
func _luck_seconds() -> float:
	return float(rules()["every_luck"]) * (_roll("every") * 2.0 - 1.0)

# --- bands ----------------------------------------------------------------------------------------
func _step_bands(delta: float) -> void:
	for u in units.duplicate():
		if not u.band:
			continue
		if not u.is_alive():
			units.erase(u)
			sim.neighbors.coins += int(rules()["bands"]["coins"])
			sim.emit_event({"type": "band_beaten", "coins": int(rules()["bands"]["coins"]), "position": u.position})
			continue
		u.left -= delta
	# Not on top of a wave, nor right before one: then the town gets ready.
	if here() or wait < float(rules()["bands"]["rest"]):
		return
	band_wait -= delta
	if band_wait <= 0.0:
		_send_band()

## Who comes now: [[side, kinds], …]. Same seed, same bands.
func _band_party() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, bands, "band"])
	var open: Array = SIDES.keys().filter(func(s): return _spawn_point(s).is_finite())
	var sizes: Array = rules()["bands"]["sizes"]
	var out: Array = []
	var lands: int = sim.settlement.owned.size() - 1
	var more := mini(lands / int(rules()["bands"]["lands_per_more"]), int(rules()["bands"]["more_most"]))
	for few in sizes[rng.randi() % sizes.size()]:
		if open.is_empty():
			break
		var size := int(few) + (more if out.is_empty() else 0)
		var from: String = band_side if out.is_empty() and open.has(band_side) else open[rng.randi() % open.size()]
		open.erase(from)
		var kinds: Array = []
		for i in int(size):
			var known: Array = rules()["bands"]["kinds"].filter(func(k): return _known(k, clock))
			kinds.append(known[rng.randi() % known.size()])
		out.append([from, kinds])
	return out

func _send_band() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, bands, "gap"])
	band_wait = rng.randf_range(float(rules()["bands"]["least"]), float(rules()["bands"]["most"])) / (1.0 + float(rules()["bands"]["sooner_per_land"]) * float(sim.settlement.owned.size() - 1))
	var k := 0
	var sent := {}
	for group in _band_party():
		for kind in group[1]:
			var from := _spawn_point(group[0])
			var at := from + Vector3(float((k * 5) % 7) - 3.0, 0, float((k * 3) % 5) - 2.0) * 0.5
			var u = _make(ID_BASE + 100 + (bands % 12) * 8 + k, kind, at if not sim.combat.blocked(at) else from)
			u.band = true
			_harden(u)
			u.left = float(rules()["bands"]["stay"])
			k += 1
		sent[group[0]] = group[1].size()
	bands += 1
	band_side = ""
	if not sent.is_empty():
		sim.emit_event({"type": "band_came", "sides": sent})

# --- strays ---------------------------------------------------------------------------------------
const STRAY_ID := ID_BASE + 200
## Seconds on wild rim land until the next ones, and how many groups came so far.
var stray_wait := 20.0
var strays := 0

func is_stray(u) -> bool:
	return u.band and u.id >= STRAY_ID and u.id < STRAY_ID + 48

func _step_strays(delta: float) -> void:
	var rule: Dictionary = rules()["strays"]
	var hero = sim.hero
	var some := false
	for u in units:
		if is_stray(u):
			some = true
			if hero.down or Vector2(u.position.x - hero.position.x, u.position.z - hero.position.z).length() > float(rule["lose"]):
				u.left = 0.0 # out of sight: back to where it came from
	var s := Valley.section_at(hero.position)
	var deep := Valley.depth(s)
	if some or here() or hero.down or deep < 2 or not Valley.valid_section(s) or sim.settlement.owned.has(s):
		return
	stray_wait -= delta
	if stray_wait > 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, strays, "stray"])
	strays += 1
	stray_wait = rng.randf_range(float(rule["least"]), float(rule["most"]))
	var turn := rng.randf() * TAU
	var from := Vector3.INF
	for i in 8:
		var angle := turn + TAU * float(i) / 8.0
		var p: Vector3 = Vector3(hero.position.x, 0, hero.position.z) + Vector3(cos(angle), 0, sin(angle)) * float(rule["distance"])
		if Valley.inside(p, 2.0) and not sim.settlement.owned.has(Valley.section_at(p)) and not sim.combat.blocked(p):
			from = p
			break
	if not from.is_finite():
		return
	var known: Array = rule["kinds"].filter(func(k): return deep == 3 or _known(k, clock))
	var level: Dictionary = sim.nests.level_rule(sim.nests.data, deep)
	var size: Array = rule["sizes"][deep - 2]
	for k in rng.randi_range(int(size[0]), int(size[1])):
		var kind: String = known[rng.randi() % known.size()]
		var at := from + Vector3(float(k % 2) * 1.2 - 0.6, 0, float(k / 2) * 1.2)
		var u = _make(STRAY_ID + (strays % 12) * 4 + k, kind, at if Valley.inside(at, 1.0) and not sim.combat.blocked(at) else from)
		u.max_hp = roundi(float(u.max_hp) * float(level["hp"]))
		u.hp = u.max_hp
		u.damage_out = roundi(float(u.damage_out) * float(level["damage"]))
		u.band = true
		u.left = float(rule["stay"])

## They have what they came for (HQ fell): the rest walks off.
func leave() -> void:
	for u in units:
		if u.band:
			u.left = 0.0
	if here():
		_end(false)

# --- coins instead of fighting --------------------------------------------------------------------
## Coins to make them turn round: before they come, or (dearer) while they are here.
func pay_coins() -> int:
	var points := int(raid["points"]) if here() else next_points()
	var each := float(rules()["pay_per_point"]) * (1.0 + float(rules()["danger"]["more"]) * float(level_in(0.0 if here() else wait) - 1)) * (1.0 + float(rules()["pay_again"]) * float(paid))
	if boss_of(count) != "":
		each *= float(rules()["pay_boss"])
	if here():
		each *= float(rules()["pay_here"])
	return maxi(1, ceili(float(points) * each))

func pay() -> Dictionary:
	var coins := pay_coins()
	if not enabled:
		return {"ok": false, "reason": "Nobody is coming."}
	if int(sim.neighbors.coins) < coins:
		return {"ok": false, "reason": "%d coins needed." % coins}
	sim.neighbors.coins -= coins
	if here():
		_end(false, true)
	else:
		paid += 1
		var left := maxf(0.0, wait)
		_next(left)
		sim.guards.send_home()
		sim.emit_event({"type": "raid_over", "won": false, "paid": true, "lost": 0, "coins": 0, "boss": "", "goods": {}})
	return {"ok": true, "reason": "Paid %d coins. They stay away." % coins}

## Fighters for coins, for one attack.
func help_coins() -> int:
	var points := int(raid["points"]) if here() else next_points()
	return ceili((float(rules()["help_coins"]) + float(rules()["help_per_point"]) * float(points)) * float(helped + 1))

func hire_help() -> Dictionary:
	if not enabled:
		return {"ok": false, "reason": "Nobody is coming."}
	if helped >= int(rules()["help_most"]):
		return {"ok": false, "reason": "No more help for this attack."}
	var coins := help_coins()
	if int(sim.neighbors.coins) < coins:
		return {"ok": false, "reason": "%d coins needed." % coins}
	sim.neighbors.coins -= coins
	helped += 1
	for kind in rules()["help"]:
		sim.guards.lend(str(kind), "hired")
	return {"ok": true, "reason": "%d fighters stay until the attack is over." % rules()["help"].size()}

func ammo_room() -> int:
	return maxi(0, sim.strategy.locker_capacity() - int(sim.strategy.ammo_locker))

## A lot of ammo, or what still fits, for its share of the price.
func ammo_lot() -> int:
	var lot := int(rules()["ammo_lot"])
	return clampi(ammo_room(), 1, lot)

func ammo_price() -> int:
	return ceili(float(rules()["ammo_coins"]) * float(ammo_lot()) / float(rules()["ammo_lot"]))

func buy_ammo() -> Dictionary:
	var lot := ammo_lot()
	var price := ammo_price()
	if ammo_room() < 1:
		return {"ok": false, "reason": "No room for more ammo."}
	if int(sim.neighbors.coins) < price:
		return {"ok": false, "reason": "%d coins needed." % price}
	sim.neighbors.coins -= price
	sim.strategy.ammo_locker += lot
	return {"ok": true, "reason": "+%d ammo." % lot}

func early_coins() -> int:
	return int(rules()["early_coins"])

func bring() -> Dictionary:
	if not enabled or here():
		return {"ok": false, "reason": "They are here."}
	var coins := early_coins()
	sim.neighbors.coins += coins
	# The clock moves with them: calling early never makes an attack weaker than waiting would.
	clock += maxf(0.0, wait)
	_step_danger(maxf(0.0, wait))
	wait = 0.0
	_arrive()
	return {"ok": true, "reason": "Here they come · +%d coins." % coins}

## What the page tells about each kind that comes: kind -> {name, text, hp, damage, boss}.
func faces(party_now: Dictionary) -> Dictionary:
	var out := {}
	var scale := float(raid["scale"]) if here() else _scale(next_points())
	for kind in party_now:
		var e: Dictionary = cfg["enemies"][kind]
		var made := figures(kind, scale, _minutes_at(clock if here() else clock + wait), int(raid.get("crowd", 1)) if here() else _seen_each)
		var hide: String = sim.hides.words(kind, level_in(0.0 if here() else wait))
		out[kind] = {"name": str(e["name"]), "text": (hide + ". " if hide != "" else "") + str(e.get("text", "")), "hp": made[0], "damage": made[1], "boss": bool(e.get("boss", false))}
	return out

## For the screen: {on, here, wait, side, points, left, coins}
func view() -> Dictionary:
	var party_now := coming() if enabled else {}
	return {"on": enabled, "here": here(), "wait": maxf(0.0, wait), "side": side, "points": int(raid["points"]) if here() else next_points(), "left": alive(), "coins": early_coins(), "count": count, "beaten": beaten,
		"leaves": left_behind(), "clean": here() and int(raid["lost"]) == 0, "party": party_now, "faces": faces(party_now), "boss": boss_of(count) if enabled else "", "pay": pay_coins() if enabled else 0, "help": help_coins() if enabled else 0, "helped": helped, "help_left": int(rules()["help_most"]) - helped, "purse": int(sim.neighbors.coins), "ammo": sim.strategy.ammo_total(), "ammo_room": ammo_room(),
		"danger": {"level": level_in(0.0), "part": danger - floorf(danger), "seconds": next_level_in(), "next": brings(level_in(0.0) + 1), "strength": roundi(drawn_at(clock))} if enabled and grows() else {},
		"help_size": rules()["help"].size(), "ammo_lot": ammo_lot(), "ammo_price": ammo_price()}

# --- save -------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"enabled": enabled, "clock": clock, "wait": wait, "side": side, "count": count, "beaten": beaten, "paid": paid, "helped": helped, "band_wait": band_wait, "bands": bands, "band_side": band_side, "claims": claims.duplicate(), "danger": danger, "stray_wait": stray_wait, "strays": strays, "raid": raid.duplicate(true), "queue": queue.duplicate(),
		"units": units.filter(func(u): return u.is_alive()).map(func(u): return {"id": u.id, "kind": u.kind, "hp": u.hp, "max": u.max_hp, "out": u.damage_out, "position": u.position, "home": u.home, "loot": u.loot.duplicate(), "band": u.band, "left": u.left, "broods": u.broods, "small": u.small, "crust": u.crust})}

static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary or not record.get("enabled") is bool or not SIDES.has(record.get("side")) or not record.get("raid") is Dictionary or not record.get("queue") is Array or not record.get("units") is Array:
		return false
	for key in ["clock", "wait"]:
		if not record.get(key) is float or not is_finite(record[key]) or absf(record[key]) > 1.0e8:
			return false
	for key in ["count", "beaten"]:
		if not record.get(key) is int or record[key] < 0:
			return false
	if not record.get("band_wait", 0.0) is float or not is_finite(record.get("band_wait", 0.0)) or absf(record.get("band_wait", 0.0)) > 1.0e6:
		return false
	if not record.get("stray_wait", 0.0) is float or not is_finite(record.get("stray_wait", 0.0)) or absf(record.get("stray_wait", 0.0)) > 1.0e6:
		return false
	if not record.get("danger", 0.0) is float or not is_finite(record.get("danger", 0.0)) or record.get("danger", 0.0) < 0.0 or record.get("danger", 0.0) > float(content["raids"]["danger"]["top"]):
		return false
	for key in ["paid", "helped", "bands", "strays"]:
		if not record.get(key, 0) is int or record.get(key, 0) < 0 or record.get(key, 0) > 100000:
			return false
	if not (record.get("band_side", "") is String and (record.get("band_side", "") == "" or SIDES.has(record["band_side"]))) or not record.get("claims", []) is Array or record.get("claims", []).size() > 36 or not record.get("claims", []).all(func(at): return at is float and is_finite(at) and absf(at) < 1.0e8):
		return false
	if record["queue"].size() + record["units"].size() > 200 or not record["queue"].all(func(k): return content["enemies"].has(k)):
		return false
	var r: Dictionary = record["raid"]
	if not r.is_empty() and (not r.get("points") is int or not r.get("time") is float or not is_finite(r["time"]) or not r.get("lost") is int or not r.get("scale") is float or not is_finite(r["scale"]) or not (r.get("boss", "") == "" or content["enemies"].has(r.get("boss", "")))):
		return false
	if not (r.get("side2", "") is String and (r.get("side2", "") == "" or SIDES.has(r["side2"]))):
		return false
	if r.is_empty() and (record["queue"].size() > 0 or record["units"].any(func(u): return not u is Dictionary or not u.get("band", false))):
		return false
	# Since the waves come in pushes; a save from before has none of these.
	for key in ["rest", "calm"]:
		if not r.get(key, 0.0) is float or not is_finite(r.get(key, 0.0)) or r.get(key, 0.0) < 0.0:
			return false
	if not r.get("leaves", {}) is Dictionary or not r.get("leaves", {}).keys().all(func(id): return id is String and r["leaves"][id] is int and r["leaves"][id] > 0 and r["leaves"][id] <= 10000):
		return false
	if not r.get("crowd", 1) is int or r.get("crowd", 1) < 1 or r.get("crowd", 1) > 10:
		return false
	if r.has("pushes") and (not r["pushes"] is Array or not r["pushes"].all(func(many): return many is int and many > 0) or r["pushes"].reduce(func(sum, many): return sum + many, 0) != record["queue"].size()):
		return false
	for u in record["units"]:
		if not u is Dictionary or not content["enemies"].has(u.get("kind")) or not u.get("id") is int or u["id"] < ID_BASE or u["id"] > ID_BASE + 300 or not u.get("hp") is int or not u.get("max") is int or not u.get("out") is int or u["hp"] < 1 or u["hp"] > u["max"] or not u.get("position") is Vector3 or not u["position"].is_finite() or not Valley.inside(u["position"], -2.0):
			return false
		if not u.get("band", false) is bool or not u.get("small", false) is bool or not u.get("left", 0.0) is float or not is_finite(u.get("left", 0.0)) or not u.get("broods", 0) is int or u.get("broods", 0) < 0 or u.get("broods", 0) > 5 or not u.get("crust", 0) is int or u.get("crust", 0) < 0 or u.get("crust", 0) > 20:
			return false
		if not u.get("home", Vector3.ZERO) is Vector3 or not u.get("home", Vector3.ZERO).is_finite() or not u.get("loot", {}) is Dictionary or not u.get("loot", {}).keys().all(func(good): return Ledger.KINDS.has(good) and u["loot"][good] is int and u["loot"][good] > 0 and u["loot"][good] <= 1000):
			return false
	return true

func restore(record: Dictionary) -> void:
	enabled = record["enabled"]
	clock = record["clock"]
	wait = record["wait"]
	side = record["side"]
	count = record["count"]
	beaten = record["beaten"]
	paid = record.get("paid", 0)
	helped = record.get("helped", 0)
	bands = record.get("bands", 0)
	band_side = record.get("band_side", "")
	stray_wait = record.get("stray_wait", 20.0)
	strays = record.get("strays", 0)
	claims = record.get("claims", []).duplicate()
	# A game from before begins low and climbs from there: nobody loads into a disaster.
	danger = record.get("danger", minf(clock / float(rules()["danger"]["every"]), float(rules()["danger"]["old_save"]) - 1.0))
	band_wait = record.get("band_wait", float(rules()["bands"]["least"]))
	raid = record["raid"].duplicate(true)
	for id in raid.get("leaves", {}).keys():
		if not Ledger.KINDS.has(id) and not sim.spoils.data["materials"].has(id) and not sim.trips.part_rules().has(id):
			raid["leaves"].erase(id)
	queue = record["queue"].duplicate()
	_gap = 0.0
	units = []
	for row in record["units"]:
		var u = _make(row["id"], row["kind"], row["position"])
		u.max_hp = row["max"]
		u.hp = row["hp"]
		u.damage_out = row["out"]
		u.home = row.get("home", row["position"])
		u.loot = row.get("loot", {}).duplicate()
		u.band = row.get("band", false)
		u.left = row.get("left", 0.0)
		if row.get("small", false):
			_make_small(u)
		u.broods = row.get("broods", 0)
		u.crust = mini(u.crust, int(row.get("crust", u.crust)))
