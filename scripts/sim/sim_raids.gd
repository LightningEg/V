extends RefCounted
## ATTACKS (owner, 2026-12-22: danger = "Real attacks", strength = "Time", "Break things kill people so i want
## guardtowers and gates"). The first one comes about six minutes in, then one every few minutes, stronger with the
## time played. Side, strength and time are known long before. They come from one side of the player's land, go for
## the nearest building and break what is in their way (sim_combat). "Bring them now" calls the next one early for
## coins. A bare SimWorld has attacks off; the game turns them on. Nothing happens while the game is closed.
const Unit = preload("res://scripts/sim/sim_unit.gd")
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
## {} or {points, time, lost: buildings lost} while they are here.
var raid: Dictionary = {}
var units: Array = []
## Still to walk in: kinds, first to last.
var queue: Array = []
var _gap := 0.0

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["combat"]

func rules() -> Dictionary:
	return cfg["raids"]

func enable() -> void:
	if enabled:
		return
	enabled = true
	wait = float(rules()["first"])
	side = _pick_side()
	sim.strategy.ammo_locker = maxi(sim.strategy.ammo_locker, mini(int(rules()["start_ammo"]), sim.strategy.locker_capacity()))

func here() -> bool:
	return not raid.is_empty()

func alive() -> int:
	return queue.size() + units.filter(func(u): return u.is_alive()).size()

## Strength of an attack that comes when the clock stands at `seconds`.
func points_at(seconds: float) -> int:
	var m := maxf(0.0, seconds - float(rules()["first"])) / 60.0
	return maxi(1, int(float(rules()["base"]) + float(rules()["per_minute"]) * m + float(rules()["per_minute_2"]) * m * m))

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

## Kinds for so many points, mixed by the time played. Same seed, same attack.
func party(points: int, minutes: float) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, count, "party"])
	var kinds: Array = cfg["enemies"].keys().filter(func(k): return minutes >= float(cfg["enemies"][k]["from"]))
	var out: Array = []
	var left := points
	while left > 0 and out.size() < int(rules()["most_units"]):
		var total := 0.0
		for k in kinds:
			if int(cfg["enemies"][k]["points"]) <= left:
				total += float(cfg["enemies"][k]["weight"])
		var pick := rng.randf() * total
		for k in kinds:
			if int(cfg["enemies"][k]["points"]) > left:
				continue
			pick -= float(cfg["enemies"][k]["weight"])
			if pick <= 0.0:
				out.append(k)
				left -= int(cfg["enemies"][k]["points"])
				break
	return out

func step(delta: float) -> void:
	if not enabled:
		return
	clock += delta
	if not here():
		var before := wait
		wait -= delta
		if before > float(rules()["warn"]) and wait <= float(rules()["warn"]):
			sim.emit_event({"type": "raid_warning", "side": side, "points": next_points()})
		if wait <= 0.0:
			_arrive()
		return
	raid["time"] = float(raid["time"]) + delta
	_gap -= delta
	if not queue.is_empty() and _gap <= 0.0:
		_gap = float(rules()["spawn_gap"])
		_enter(str(queue.pop_front()))
	if alive() == 0:
		_end(true)
	elif float(raid["time"]) >= float(rules()["patience"]):
		_end(false)

func _arrive() -> void:
	var points := points_at(clock)
	raid = {"points": points, "time": 0.0, "lost": 0, "scale": _scale(points)}
	queue = party(points, maxf(0.0, clock - float(rules()["first"])) / 60.0)
	units = []
	_gap = 0.0
	sim.emit_event({"type": "raid_started", "side": side, "points": points, "count": queue.size(), "position": spawn_point()})

func _enter(kind: String) -> void:
	var u := Unit.new()
	u.kind = kind
	var k := queue.size() + count # by its place in the party, so a loaded game goes on the same
	var at := spawn_point() + Vector3(float((k * 5) % 7) - 3.0, 0, float((k * 3) % 5) - 2.0) * 0.8
	u.configure(ID_BASE + k, cfg["enemies"][kind], at if not sim.combat.blocked(at) else spawn_point())
	u.max_hp = int(float(u.max_hp) * float(raid["scale"]))
	u.hp = u.max_hp
	u.damage_out = int(float(u.damage_out) * sqrt(float(raid["scale"])))
	u.active = true
	u.state = "chase"
	units.append(u)

func _end(won: bool) -> void:
	var points := int(raid["points"])
	var lost := int(raid["lost"])
	var coins := points * int(rules()["coins_per_point"]) if won else 0
	sim.neighbors.coins += coins
	raid = {}
	units = []
	queue = []
	count += 1
	beaten += 1 if won else 0
	side = _pick_side()
	wait = float(rules()["every"])
	sim.combat.raid_over()
	sim.emit_event({"type": "raid_over", "won": won, "lost": lost, "coins": coins})

## They have what they came for (HQ fell): the rest walks off.
func leave() -> void:
	if here():
		_end(false)

func early_coins() -> int:
	return maxi(1, int(maxf(0.0, wait) * float(rules()["early_coins_per_second"])))

func bring() -> Dictionary:
	if not enabled or here():
		return {"ok": false, "reason": "They are here."}
	var coins := early_coins()
	sim.neighbors.coins += coins
	# The clock moves with them: calling early never makes an attack weaker than waiting would.
	clock += maxf(0.0, wait)
	wait = 0.0
	_arrive()
	return {"ok": true, "reason": "Here they come · +%d coins." % coins}

## For the screen: {on, here, wait, side, points, left, coins}
func view() -> Dictionary:
	return {"on": enabled, "here": here(), "wait": maxf(0.0, wait), "side": side, "points": int(raid["points"]) if here() else next_points(), "left": alive(), "coins": early_coins(), "count": count, "beaten": beaten, "soon": enabled and wait <= float(rules()["warn"])}

# --- save -------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	return {"enabled": enabled, "clock": clock, "wait": wait, "side": side, "count": count, "beaten": beaten, "raid": raid.duplicate(), "queue": queue.duplicate(),
		"units": units.filter(func(u): return u.is_alive()).map(func(u): return {"id": u.id, "kind": u.kind, "hp": u.hp, "max": u.max_hp, "out": u.damage_out, "position": u.position})}

static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary or not record.get("enabled") is bool or not SIDES.has(record.get("side")) or not record.get("raid") is Dictionary or not record.get("queue") is Array or not record.get("units") is Array:
		return false
	for key in ["clock", "wait"]:
		if not record.get(key) is float or not is_finite(record[key]) or absf(record[key]) > 1.0e8:
			return false
	for key in ["count", "beaten"]:
		if not record.get(key) is int or record[key] < 0:
			return false
	if record["queue"].size() + record["units"].size() > 200 or not record["queue"].all(func(k): return content["enemies"].has(k)):
		return false
	var r: Dictionary = record["raid"]
	if not r.is_empty() and (not r.get("points") is int or not r.get("time") is float or not is_finite(r["time"]) or not r.get("lost") is int or not r.get("scale") is float or not is_finite(r["scale"])):
		return false
	if r.is_empty() and record["queue"].size() + record["units"].size() > 0:
		return false
	for u in record["units"]:
		if not u is Dictionary or not content["enemies"].has(u.get("kind")) or not u.get("id") is int or u["id"] < ID_BASE or u["id"] > ID_BASE + 200 or not u.get("hp") is int or not u.get("max") is int or not u.get("out") is int or u["hp"] < 1 or u["hp"] > u["max"] or not u.get("position") is Vector3 or not u["position"].is_finite() or not Valley.inside(u["position"], -2.0):
			return false
	return true

func restore(record: Dictionary) -> void:
	enabled = record["enabled"]
	clock = record["clock"]
	wait = record["wait"]
	side = record["side"]
	count = record["count"]
	beaten = record["beaten"]
	raid = record["raid"].duplicate()
	queue = record["queue"].duplicate()
	_gap = 0.0
	units = []
	for row in record["units"]:
		var u := Unit.new()
		u.kind = row["kind"]
		u.configure(row["id"], cfg["enemies"][u.kind], row["position"])
		u.max_hp = row["max"]
		u.hp = row["hp"]
		u.damage_out = row["out"]
		u.active = true
		u.state = "chase"
		units.append(u)
