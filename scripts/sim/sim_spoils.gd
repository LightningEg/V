extends RefCounted
## WHAT NESTS ARE WORTH (owner, 2026-12-28: "Now do the nests next", "Always get how good games do this part"). Three
## things, all of them to be seen on the Map before anybody fights:
##  * PRIZE: every nest hides one of its own, drawn from the seed: a hoard of one good, coins, a machine part, a better
##    weapon, or people who were kept there and join as soon as there is a bed (Hades: the prize stands on the door;
##    Heroes III: the stronger the guard, the clearly bigger the prize).
##  * MATERIALS: what some infected leave behind makes the town's fighters better by itself, for good.
##  * POWERS: a Deadly nest, and in every land at least the three strongest, let the player pick one power of three, kept
##    for the whole run (Valheim: the great ones leave something that stays). The choice waits as long as it likes.
## On top of what a grade pays (sim_nests.gd). Figures: data/nests.json "prizes", "materials", "powers". Never in land 0.
const EVERY := 20
var _world_ref: WeakRef
var sim:
	get:
		return _world_ref.get_ref() if _world_ref != null else null
var data: Dictionary = {}
## material -> units brought home.
var have: Dictionary = {}
## material -> units spent on forms of weapons. The levels do not fall for it.
var spent: Dictionary = {}
## The powers picked, in order.
var powers: Array = []
## The lots of beaten nests whose power is not picked yet, the oldest first (a lot and not the land: the same three
## stand there in the other town too).
var open: Array = []
## People set free who wait for a bed.
var waiting := 0
## The day the second wind was used last.
var wind_day := -1
# Moments of a fight, not saved.
var _rush := 0.0
var _kills := 0
var _due: Array = []
var _great = null # sections of the strongest nests
var _great_of = null

func configure(world) -> void:
	_world_ref = weakref(world)
	data = world.config["content"]["nests"]
	have = {}
	spent = {}
	powers = []
	open = []
	waiting = 0
	wind_day = -1
	_rush = 0.0
	_kills = 0
	_due = []
	_great = null

func on() -> bool:
	return sim.settlement.land.number != 0

func has(id: String) -> bool:
	return powers.has(id)

## The figure of a power, 0.0 while it is not picked.
func power(id: String) -> float:
	return float(data["powers"][id]["gives"]) if powers.has(id) else 0.0

# --- the prize --------------------------------------------------------------------------------------
## {kind: "goods" | "coins" | "part" | "weapon" | "people", id, n, icon | good, text}. {} = none.
func prize_of(nest: Dictionary) -> Dictionary:
	if not on() or nest.has("pass"):
		return {}
	if not nest.has("prize"): # nothing it depends on changes
		nest["prize"] = _drawn(nest)
	return nest["prize"]

func _drawn(nest: Dictionary) -> Dictionary:
	var rules: Dictionary = data["prizes"]
	var grade: int = sim.nests.grade_of(nest)
	var rng: RandomNumberGenerator = sim.nests._lot(sim.seed_value, "nest prize", nest["section"])
	var kinds := {}
	var total := 0.0
	for kind in rules:
		if grade >= int(rules[kind]["from"]) and (kind != "part" or sim.settlement.land.city == ""):
			kinds[kind] = float(rules[kind]["weight"])
			total += kinds[kind]
	var pick := rng.randf() * total
	var kind: String = kinds.keys().back()
	for k in kinds:
		pick -= kinds[k]
		if pick < 0.0:
			kind = k
			break
	var rule: Dictionary = rules[kind]
	match kind:
		"goods":
			var list: Array = rule["goods"][grade]
			var good := str(list[rng.randi() % list.size()])
			var n := hoard(sim.config["content"], good, grade)
			return {"kind": kind, "id": good, "n": n, "good": good, "text": "%d %s" % [n, good.replace("_", " ")]}
		"coins":
			return {"kind": kind, "id": "", "n": int(rule["many"][grade]), "icon": "coins", "text": "%d coins" % int(rule["many"][grade])}
		"people":
			var n := int(rule["many"][grade])
			return {"kind": kind, "id": "", "n": n, "icon": "people", "text": "%d people to set free" % n if n > 1 else "1 person to set free"}
		"part":
			var ids: Array = sim.config["content"]["trips"]["parts"].keys()
			var id := str(ids[rng.randi() % ids.size()]) + ("_%d" % grade if grade > 1 else "")
			var part: Dictionary = sim.trips.part_rules()[id]
			return {"kind": kind, "id": id, "n": 1, "icon": part["icon"], "text": part["name"]}
	var arms: Array = rule["kinds"]
	var id := str(arms[rng.randi() % arms.size()])
	var mark := mini(grade + 1, sim.gear.MOST_MARK if sim.gear.cfg["marks_on"]["weapons"].has(id) else 3)
	return {"kind": "weapon", "id": id, "n": mark, "icon": str(sim.gear.rule(id).get("icon", "sword")), "text": "%s %s" % [sim.gear.rule(id)["name"], sim.gear.roman(mark)]}

static func hoard(content: Dictionary, good: String, grade: int) -> int:
	for row in content["goods"]["goods"]:
		if row["id"] == good:
			return maxi(1, roundi(float(content["nests"]["prizes"]["goods"]["worth"][grade]) / float(row["value"])))
	return 1

## The most goods one prize can be: a save may find that much more in the cache for each beaten nest.
static func most_goods(content: Dictionary) -> int:
	var most := FULL_GEAR
	var lists: Array = content["nests"]["prizes"]["goods"]["goods"]
	for grade in lists.size():
		for good in lists[grade]:
			most = maxi(most, hoard(content, str(good), grade))
	return most

const FULL_GEAR := 10

## Things brought home from anywhere, each to where it belongs: materials, machine parts, goods. Returns the materials that
## reached a new level.
func take_in(found: Dictionary) -> Array:
	var up: Array = []
	var goods := {}
	for id in found:
		if data["materials"].has(id):
			var before := level(id)
			have[id] = mini(int(have.get(id, 0)) + int(found[id]), MOST)
			if level(id) > before:
				up.append(id)
		elif sim.trips.part_rules().has(id):
			sim.trips.parts[id] = mini(int(sim.trips.parts.get(id, 0)) + int(found[id]), sim.trips.MAX_COUNT)
		else:
			goods[id] = int(found[id])
	if not goods.is_empty():
		sim.nests.give(goods) # what finds no room waits in the cache
	return up

## What the attackers of a big attack leave when they are beaten: the materials of those who came, and by the lot some
## gun parts or a machine part. Known from the moment they are here. Those hatched later leave nothing.
func raid_leaves(kinds: Array, points: int) -> Dictionary:
	var out := {}
	if not on():
		return out
	for kind in kinds:
		for id in data["materials"]:
			var n := int(data["materials"][id]["from"].get(kind, 0))
			if n > 0:
				out[id] = int(out.get(id, 0)) + n
	var rule: Dictionary = sim.raids.rules()["leaves"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sim.seed_value, sim.raids.count, "raid leaves"])
	var pick: float = rng.randf() * rule["lot"].values().reduce(func(sum, w): return sum + float(w), 0.0)
	for what in rule["lot"]:
		pick -= float(rule["lot"][what])
		if pick >= 0.0:
			continue
		if what == "part" and sim.settlement.land.city == "":
			var ids: Array = sim.config["content"]["trips"]["parts"].keys()
			var tier: int = 1 + (sim.raids.level_in(0.0) - 1) / int(rule["part_every"])
			out[str(ids[rng.randi() % ids.size()]) + ("_%d" % tier if tier > 1 else "")] = 1
		elif what != "nothing":
			out["gun_parts"] = int(rule["gun_parts"]) + points / int(rule["per_points"])
		break
	return out

## The nest is beaten: everything it was worth, at once.
func beaten(nest: Dictionary) -> void:
	if not on() or nest.has("pass"):
		return
	var prize := prize_of(nest)
	match str(prize["kind"]):
		"goods":
			sim.nests.give({prize["id"]: int(prize["n"])})
		"coins":
			sim.neighbors.coins += int(prize["n"])
		"people":
			waiting += int(prize["n"])
		"part":
			sim.trips.parts[prize["id"]] = mini(int(sim.trips.parts.get(prize["id"], 0)) + 1, sim.trips.MAX_COUNT)
		"weapon":
			if sim.gear.items.size() < sim.gear.MOST:
				var id: int = sim.gear.add(prize["id"])
				if int(prize["n"]) > 1:
					sim.gear.items[id]["mark"] = int(prize["n"])
			else: # no hook left for it
				sim.nests.give({"gun_parts": FULL_GEAR})
	var left := remains(nest)
	var better: Array = []
	for id in left:
		var before := level(id)
		have[id] = mini(int(have.get(id, 0)) + int(left[id]), MOST)
		if level(id) > before:
			better.append(id)
	var gives := has_power(nest) and not offers(_lot_of(nest["section"])).is_empty()
	if gives:
		open.append(_lot_of(nest["section"]))
	sim.emit_event({"type": "nest_prize", "nest": int(nest["id"]), "prize": prize, "materials": left, "better": better, "power": gives, "at": nest["center"]})

# --- materials --------------------------------------------------------------------------------------
const MOST := 100000

## What those who live in a nest leave behind, the fallen too: {material: units}.
func remains(nest: Dictionary) -> Dictionary:
	var out := {}
	if not on() or nest.has("pass"):
		return out
	for e in nest["enemies"]:
		for id in data["materials"]:
			var n := int(data["materials"][id]["from"].get(e.kind, 0))
			if n > 0:
				out[id] = int(out.get(id, 0)) + n
	return out

## Level 1 after `step` units, each further one takes `step` more than the one before.
func level(id: String) -> int:
	var n := 0
	while int(have.get(id, 0)) >= needed(id, n + 1):
		n += 1
	return n

## All the units level `at` takes.
func needed(id: String, at: int) -> int:
	return int(data["materials"][id]["step"]) * at * (at + 1) / 2

## Units that can still be spent.
func unspent(id: String) -> int:
	return int(have.get(id, 0)) - int(spent.get(id, 0))

func spend(pays: Dictionary) -> void:
	for id in pays:
		if int(pays[id]) > 0:
			spent[id] = int(spent.get(id, 0)) + int(pays[id])

## `which`: some make two things better.
func better(id: String, which: int = 0) -> float:
	return float(data["materials"][id]["gives"][which]) * level(id) if not have.is_empty() else 0.0

# --- powers ----------------------------------------------------------------------------------------
## Deadly ones, and the strongest few of every land, so that no run is without.
func has_power(nest: Dictionary) -> bool:
	if not on() or nest.has("pass"):
		return false
	if sim.nests.grade_of(nest) >= data["grades"].size() - 1:
		return true
	if _great == null or not is_same(_great_of, sim.nests.nests):
		_great_of = sim.nests.nests
		var all: Array = sim.nests.nests.filter(func(n): return not n.has("pass"))
		var strong := {}
		for n in all:
			strong[n["section"]] = sim.nests.strength_of(n)
		all.sort_custom(func(a, b): return [strong[a["section"]], a["section"]] > [strong[b["section"]], b["section"]])
		_great = all.slice(0, int(data["great"])).map(func(n): return n["section"])
	return _great.has(nest["section"])

## Three to pick from, one for the fight, one to stay alive and one for the town as long as there are some left.
func offers(lot: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = lot
	var out: Array = []
	var rest: Array = []
	for group in ["fight", "life", "town"]:
		var free: Array = data["powers"].keys().filter(func(id): return data["powers"][id]["group"] == group and not powers.has(id))
		var at := rng.randi()
		if not free.is_empty():
			out.append(free[at % free.size()])
		rest.append_array(free.filter(func(id): return not out.has(id)))
	while out.size() < 3 and not rest.is_empty():
		out.append(rest.pop_at(rng.randi() % rest.size()))
	return out

func _lot_of(s: Vector2i) -> int:
	return hash([sim.seed_value, "nest power", s])

## What can be picked now ([] = nothing waits).
func choice() -> Array:
	return offers(open[0]) if not open.is_empty() else []

func pick(id: String) -> Dictionary:
	if not choice().has(id):
		return {"ok": false, "reason": "Not to be picked now."}
	open.pop_front()
	powers.append(id)
	if choice().is_empty(): # all of them are the player's
		open = []
	sim.emit_event({"type": "power_picked", "id": id})
	return {"ok": true, "reason": ""}

# --- what they do ------------------------------------------------------------------------------------
func step(delta: float) -> void:
	if _rush > 0.0:
		_rush -= delta
	if not _due.is_empty():
		var now := _due
		_due = []
		for d in now:
			if d.has("unit"):
				if d["unit"].is_alive():
					sim.combat.hit_enemy(d["unit"], d["amount"], sim.hero.position, 0.0, true, {"type": "hero"})
			else:
				sim.combat.blast(d["at"], BURST_WIDE, d["amount"], 1.0, {"type": "burst"}, d["at"])
	if waiting > 0 and sim.clock.ticks % EVERY == 7 and Growth.arrive(sim, sim.clock.day_index(), "freed"):
		waiting -= 1

const Growth = preload("res://scripts/sim/sim_growth.gd")
const BURST_WIDE := 2.4
const BURST_EVERY := 3
const RUSH_SECONDS := 4.0
const NEAR_HERO := 10.0

## The hero has killed one.
func killed(e) -> void:
	if powers.is_empty():
		return
	if has("rush"):
		_rush = RUSH_SECONDS
	if has("leech") and sim.hero.hp > 0:
		sim.hero.hp = mini(sim.hero.max_hp, sim.hero.hp + int(power("leech")))
	if has("burst"):
		_kills += 1
		if _kills >= BURST_EVERY:
			_kills = 0
			_due.append({"at": Vector3(e.position.x, 0, e.position.z), "amount": maxi(1, roundi(float(sim.gear.weapon()["damage"]) * power("burst")))})

## Somebody has hurt the hero.
func struck_by(u, amount: int) -> void:
	if has("thorns") and u != null and amount > 0:
		_due.append({"unit": u, "amount": maxi(1, roundi(float(amount) * power("thorns")))})

## A blow of the hero that leaves so little life takes the rest too.
func finishes(e, amount: int) -> int:
	return maxi(amount, e.hp) if has("finish") and not sim.combat.is_boss(e) and e != sim.warden.boss and float(e.hp - amount) <= power("finish") * float(e.max_hp) else amount

## Once a day the hero stays on his feet.
func second_wind() -> bool:
	if not has("wind") or wind_day == sim.clock.day_index():
		return false
	wind_day = sim.clock.day_index()
	sim.hero.hp = maxi(1, int(float(sim.hero.max_hp) * power("wind")))
	sim.emit_event({"type": "second_wind"})
	return true

func walk() -> float:
	return (1.0 + better("sinew")) * (1.0 + (power("rush") if _rush > 0.0 else 0.0))

func quick() -> float:
	return (1.0 + better("sinew", 1)) * (1.0 + (power("rush") if _rush > 0.0 else 0.0))

## Guards round the hero hit harder.
func with_hero(at: Vector3) -> float:
	return 1.0 + power("pack") if has("pack") and sim.hero.hp > 0 and Vector2(at.x - sim.hero.position.x, at.z - sim.hero.position.z).length() <= NEAR_HERO else 1.0

# --- save --------------------------------------------------------------------------------------------
func snapshot() -> Dictionary:
	if have.is_empty() and powers.is_empty() and open.is_empty() and waiting == 0:
		return {}
	return {"have": have.duplicate(), "spent": spent.duplicate(), "powers": powers.duplicate(), "open": open.duplicate(), "waiting": waiting, "wind": wind_day}

static func valid_data(record: Variant, content: Dictionary) -> bool:
	if not record is Dictionary:
		return false
	if record.is_empty():
		return true
	var rules: Dictionary = content["nests"]
	if not record.get("have") is Dictionary or not record.get("powers") is Array or not record.get("open") is Array or not record.get("waiting") is int or not record.get("wind") is int:
		return false
	for id in record["have"]:
		if not rules["materials"].has(id) or not record["have"][id] is int or record["have"][id] < 1 or record["have"][id] > MOST:
			return false
	if not record.get("spent", {}) is Dictionary or not record.get("spent", {}).keys().all(func(id): return record["have"].has(id) and record["spent"][id] is int and record["spent"][id] >= 1 and record["spent"][id] <= record["have"][id]):
		return false
	var seen := {}
	for id in record["powers"]:
		if not id is String or not rules["powers"].has(id) or seen.has(id):
			return false
		seen[id] = true
	if not record["open"].all(func(lot): return lot is int):
		return false
	return record["open"].size() <= 200 and record["waiting"] >= 0 and record["waiting"] <= 1000 and record["wind"] >= -1

func restore(record: Dictionary) -> void:
	have = record.get("have", {}).duplicate()
	spent = record.get("spent", {}).duplicate()
	powers = record.get("powers", []).duplicate()
	open = record.get("open", []).duplicate()
	waiting = int(record.get("waiting", 0))
	wind_day = int(record.get("wind", -1))

## The hero walks to the other town: what he won goes along, those who wait for a bed stay.
static func carry(from: Dictionary, to: Dictionary) -> void:
	var mine: Dictionary = from.get("spoils", {})
	if mine.is_empty():
		return
	var all := mine.duplicate(true)
	all["waiting"] = int(to.get("spoils", {}).get("waiting", 0))
	to["spoils"] = all

# --- the file -----------------------------------------------------------------------------------------
## "" = the parts of nests.json for this are right.
static func problem(nests: Dictionary, content: Dictionary) -> String:
	for key in ["prizes", "materials", "powers"]:
		if not nests.get(key) is Dictionary or nests[key].is_empty():
			return "nests: needs %s" % key
	var known: Array = content["goods"]["goods"].map(func(g): return g["id"])
	var goods: Variant = nests["prizes"].get("goods")
	if not goods is Dictionary or not goods.get("goods") is Array or goods["goods"].size() != nests["grades"].size() or goods["worth"].size() != nests["grades"].size() or not goods["goods"].all(func(list): return list is Array and not list.is_empty() and list.all(func(g): return known.has(g))):
		return "nests: the hoards name unknown goods"
	for kind in nests["prizes"]:
		if not kind in ["goods", "coins", "people", "part", "weapon"] or float(nests["prizes"][kind].get("weight", 0)) <= 0.0:
			return "nests: unknown prize %s" % kind
	for id in nests["materials"]:
		var m: Dictionary = nests["materials"][id]
		if int(m.get("step", 0)) < 1 or not m.get("gives") is Array or not m.get("from") is Dictionary or not m["from"].keys().all(func(k): return content["combat"]["enemies"].has(k)):
			return "nests: material %s" % id
	for id in nests["powers"]:
		var p: Dictionary = nests["powers"][id]
		if not p.get("group") in ["fight", "life", "town"] or float(p.get("gives", 0)) <= 0.0 or str(p.get("name", "")) == "" or str(p.get("text", "")) == "":
			return "nests: power %s" % id
	return ""
