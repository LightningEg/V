extends RefCounted
## THE WARDEN: the boss at the pass out of the valley (owner, 2026-12-24: "a boss that is very hard to defeat early
## without good weapons and a team that unlocks a new city"). It stands there from the first minute and never comes to
## the town. Its shell lets little through and heals it; heavy blows and shots that go through shields break it for a
## while. Two holes beside it let out more until somebody stands on them. When everybody has left it is whole again.
## It lives in a nest of its own (sim_nests "pass"), so it wakes, fights and is seen like the others.
## Figures: data/warden.json and combat.json "warden". Design: logs/18 §6.
const Rules = preload("res://scripts/core/slice_rules.gd")
const Unit = preload("res://scripts/sim/sim_unit.gd")
const Nests = preload("res://scripts/sim/sim_nests.gd")
## Its number, and those of what comes out of the holes: between the nests and the raiders of the roads.
const ID := 600
const IDS := 90
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var cfg: Dictionary = {}
## Beaten: the pass stays open for the rest of the run.
var beaten := false
var boss: Unit = null
## Cracks in the shell, the seconds it stays broken (0 = whole), and since the last crack.
var cracks := 0
var open := 0.0
var _since := 0.0
var _chips := 0
var _alone := 0.0
var _heal := 0.0
var _holes: Array = []
var _made := 0
var _place: Dictionary = {}

func configure(world) -> void:
	_world_ref = weakref(world)
	cfg = world.config["content"]["warden"]
	beaten = false
	boss = null
	_whole()

func _whole() -> void:
	cracks = 0
	open = 0.0
	_chips = 0
	_since = 99.0
	_alone = 0.0
	_heal = 0.0
	_holes = cfg["holes"]["at"].map(func(_p): return float(cfg["holes"]["every"]) * 0.4)

## The nest it stands in ({} when the land is already yours or somebody lives there, as in some older games, and in the
## city beyond the pass: that way out is the way home).
func nest(index: int) -> Dictionary:
	var town = sim.settlement
	var s: Vector2i = town.land.pass_at()
	boss = null
	beaten = false
	_place = {}
	_whole()
	if town.land.city != "" or town.owned.has(s) or sim.neighbors.places.values().any(func(p): return p["section"] == s):
		return {}
	var body: Dictionary = sim.config["content"]["combat"]["enemies"][cfg["kind"]]
	boss = Unit.new()
	boss.kind = str(cfg["kind"])
	var center: Vector3 = Nests.Valley.section_center(s)
	boss.configure(ID, body, center)
	boss.face(Vector3(0, 0, -1) if center.z > 0.0 else Vector3(0, 0, 1))
	boss.bounds = _bounds(center)
	_place = {"id": index, "name": str(cfg["name"]), "section": s, "center": center, "cleared": false, "enemies": [boss], "engaged": false, "level": 3, "pass": true, "aggro": float(cfg["aggro"])}
	return _place

## Nobody bars the way any more.
func is_open() -> bool:
	return beaten or _place.is_empty()

func _bounds(center: Vector3) -> Rect2:
	var leash := float(sim.nests.data["leash"])
	return Rect2(center.x - leash, center.z - leash, 2.0 * leash, 2.0 * leash)

## Where the holes are.
func holes(center: Vector3) -> Array:
	return cfg["holes"]["at"].map(func(p): return center + Vector3(float(p[0]), 0, float(p[1])))

## Those that came out of the holes and are still there.
func brood() -> Array:
	var place := home()
	return place["enemies"].filter(func(e): return e != boss) if not place.is_empty() else []

func home() -> Dictionary:
	return _place

# --- its shell (asked by sim_combat.hit_enemy) ----------------------------------------------------------
## HIS WEAK SPOT (owner, 2026-12-27: every run its own): one of four ways to fight hurts him more, another one each run.
## It is known once somebody has seen him or a village trusts you. None in land 0.
func weak() -> String:
	var number: int = sim.settlement.land.number
	return str(cfg["weak"]["spots"].keys()[absi(hash([number, "weak"])) % cfg["weak"]["spots"].size()]) if number != 0 and not _place.is_empty() else ""

func weak_known() -> bool:
	return weak() != "" and (sim.settlement.is_revealed(_place["section"]) or sim.neighbors.order.any(func(id): return sim.neighbors.friend_level(id) >= 2))

func weak_words() -> String:
	return str(cfg["weak"]["spots"][weak()]) if weak() != "" else ""

## How much a hit counts for that. `with`: the weapon in hand, {} for a tower, fire or a blast.
func weakness(by: Dictionary, with: Dictionary) -> float:
	var hit := false
	match weak():
		"guards":
			hit = str(by.get("type", "")) == "guard"
		"guns":
			hit = int(with.get("ammo", 0)) > 0
		"blades":
			hit = not with.is_empty() and int(with.get("ammo", 0)) == 0
		"blasts":
			hit = with.is_empty()
	return float(cfg["weak"]["more"]) if hit else 1.0

func whole() -> bool:
	return open <= 0.0

## What of a hit goes through. `heavy`: a hammer, a shotgun, a blast or a shot that goes through shields.
func through(amount: int, heavy: bool) -> int:
	if open > 0.0:
		return amount
	if heavy and _since >= float(cfg["shell"]["gap"]):
		_since = 0.0
		cracks += 1
		var broken: bool = cracks >= int(cfg["shell"]["blows"])
		if broken:
			open = float(cfg["shell"]["open"])
		sim.emit_event({"type": "shell_broken" if broken else "shell_cracked", "position": boss.position, "cracks": cracks})
		if broken:
			return amount
	return maxi(1, roundi(float(amount) * lerpf(float(cfg["shell"]["lets"]), 1.0, sim.skills.power("e_crack"))))

## The hero's guns (owner, 2026-12-24: "make guns work on the warden"; data "guns"): so many shots of one crack the
## shell once, and while it is broken they go deep.
func shot(kind: String, amount: int) -> int:
	return roundi(float(amount) * float(cfg["guns"][kind]["hurt"])) if open > 0.0 and cfg["guns"].has(kind) else amount

func chipped(kind: String) -> bool:
	if open > 0.0 or not cfg["guns"].has(kind):
		return false
	_chips += 1
	if _chips < int(cfg["guns"][kind]["shots"]):
		return false
	_chips = 0
	return true

# --- whom it fights (sim_combat) ----------------------------------------------------------------------------
## In the pass, as far as it goes after somebody. The hero counts a few steps further out ("follows"): it still reaches
## him there with a charge or a hook.
func minds(p: Vector3, hero: bool) -> bool:
	return Rules.planar_delta(p, _place["center"]).length() <= float(sim.nests.data["leash"]) + (float(cfg["follows"]) if hero else 0.0)

## The fight goes on wherever it stands now: the hero is still about, or comes close to it on its way home, or somebody
## it is angry at shoots from further away.
func keeps_on(place: Dictionary) -> bool:
	if boss == null or not boss.is_alive() or not boss.active:
		return false
	if not sim.combat._wants(boss, true).is_empty():
		return true
	return sim.hero.hp > 0 and minds(sim.hero.position, true) and (place["engaged"] or Rules.planar_delta(sim.hero.position, boss.position).length() <= float(cfg["aggro"]))

# --- a step (sim_nests) -----------------------------------------------------------------------------------
func step(place: Dictionary, delta: float) -> void:
	if boss == null:
		return
	if not boss.is_alive():
		_falls(place)
		return
	# The fallen, and those who are back in their hole after everybody has left.
	for e in place["enemies"].filter(func(one): return one != boss and not (one.is_alive() and (one.active or place["engaged"]))):
		place["enemies"].erase(e)
	if not place["engaged"]:
		_alone += delta
		if _alone >= float(cfg["forgets"]) and (boss.hp < boss.max_hp or cracks > 0 or place["enemies"].size() > 1):
			boss.hp = boss.max_hp
			_whole()
			_alone = 99.0
		return
	_alone = 0.0
	_since += delta
	if open > 0.0:
		open -= delta
		if open <= 0.0001:
			open = 0.0
			cracks = 0
			sim.emit_event({"type": "shell_whole", "position": boss.position})
	else:
		_heal += float(cfg["shell"]["heals"]) * delta
		boss.hp = mini(boss.max_hp, boss.hp + int(_heal))
		_heal -= floorf(_heal)
	_let_out(place, delta)

func _let_out(place: Dictionary, delta: float) -> void:
	var rule: Dictionary = cfg["holes"]
	var at := holes(place["center"])
	for i in at.size():
		if stood_on(at[i]):
			_holes[i] = float(rule["every"])
			continue
		_holes[i] -= delta
		if _holes[i] > 0.0 or place["enemies"].size() > int(rule["most"]):
			continue
		_holes[i] = float(rule["every"])
		var kinds: Array = rule["kinds"]
		var kind := str(kinds[_made % kinds.size()])
		_made += 1
		var all: Dictionary = sim.combat.cfg["enemies"]
		var body: Dictionary = all[kind].duplicate()
		var made := Nests.figures(sim.nests.data, all, int(sim.config["combat"]["walker_hp"]), kind, int(rule["level"]))
		body["hp"] = made[0]
		body["damage"] = made[1]
		var e := Unit.new()
		e.kind = kind
		e.configure(ID + 1 + _made % IDS, body, at[i])
		e.bounds = _bounds(place["center"])
		e.active = true
		e.state = "chase"
		place["enemies"].append(e)
		sim.emit_event({"type": "burst", "look": "brood", "at": at[i], "radius": 1.4, "from": at[i], "kind": kind})

## Somebody who can fight keeps it shut.
func stood_on(at: Vector3) -> bool:
	var near := float(cfg["holes"]["stand"])
	if sim.hero.hp > 0 and Rules.planar_delta(sim.hero.position, at).length() <= near:
		return true
	return sim.guards.units.any(func(g): return g.hp > 0 and g.state != "down" and not g.away and Rules.planar_delta(g.position, at).length() <= near)

func _falls(place: Dictionary) -> void:
	for e in place["enemies"]:
		if e.is_alive():
			e.damage(99999)
	beaten = true
	place["cleared"] = true
	place["engaged"] = false
	sim.nests._sync_settlement()
	sim.raids.relief()
	sim.emit_event({"type": "pass_open", "position": boss.position})

# --- squads (sim_squads) ----------------------------------------------------------------------------------
## The first squad there keeps the left hole shut, the second the right one, all others fight. INF = no hole.
func post(id: int) -> Vector3:
	var place := home()
	if place.is_empty():
		return Vector3.INF
	var at := holes(place["center"])
	var k := 0
	for q in sim.squads.squads:
		if q["section"] != place["section"] or q["state"] != "there":
			continue
		if q["id"] == id:
			return at[k] if k < at.size() else Vector3.INF
		k += 1
	return Vector3.INF

# --- data and save (optional field) -------------------------------------------------------------------------
static func problem_in(content: Dictionary) -> String:
	var data: Variant = content.get("warden")
	var enemies: Dictionary = content["combat"]["enemies"]
	if not data is Dictionary or not enemies.has(data.get("kind")) or not bool(enemies[data["kind"]].get("boss", false)) or not enemies[data["kind"]].has("only") or not data.get("name") is String:
		return "warden: a boss that is only there, and its name"
	var above := func(row: Variant, keys: Array) -> bool:
		return row is Dictionary and keys.all(func(key): return (row.get(key) is float or row.get(key) is int) and float(row[key]) > 0.0)
	if not above.call(data, ["aggro", "follows", "forgets"]) or not above.call(data.get("shell"), ["lets", "blows", "gap", "open", "heals"]) or float(data["shell"]["lets"]) >= 1.0:
		return "warden: aggro, follows, forgets and shell"
	var guns: Variant = data.get("guns")
	if not guns is Dictionary or not guns.keys().all(func(id): return content["combat"]["weapons"].has(id) and above.call(guns[id], ["shots", "hurt"])):
		return "warden.guns: shots and hurt of a weapon"
	var soft: Variant = data.get("weak")
	if not soft is Dictionary or not above.call(soft, ["more"]) or float(soft["more"]) < 1.0 or not soft.get("spots") is Dictionary or soft["spots"].is_empty() or not soft["spots"].keys().all(func(k): return k in ["guards", "guns", "blades", "blasts"] and soft["spots"][k] is String):
		return "warden.weak: more and spots"
	var rule: Variant = data.get("holes")
	if not above.call(rule, ["every", "most", "stand", "level"]) or not int(rule["level"]) in [2, 3] or not rule.get("at") is Array or rule["at"].size() > 4 or not rule["at"].all(func(p): return p is Array and p.size() == 2 and absf(float(p[0])) < 11.0 and absf(float(p[1])) < 8.0):
		return "warden.holes: every, most, stand, level and at"
	if not rule.get("kinds") is Array or rule["kinds"].is_empty() or not rule["kinds"].all(func(k): return enemies.has(k) and not bool(enemies[k].get("boss", false))):
		return "warden.holes: kinds"
	return ""

## A fight is not saved: whoever loads finds it whole.
func snapshot() -> Dictionary:
	return {"beaten": true} if beaten else {}

static func valid_data(record: Variant) -> bool:
	return record is Dictionary and (record.is_empty() or (record.size() == 1 and record.get("beaten") is bool))

## After the nests.
func restore(record: Dictionary) -> void:
	beaten = bool(record.get("beaten", false))
	var place := home()
	if beaten and not place.is_empty():
		place["cleared"] = true
		place["enemies"] = []
		boss = null
		sim.nests._sync_settlement()
